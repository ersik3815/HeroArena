-- Main server script: players, attacks, abilities, kills.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Balance = require(Shared:WaitForChild("Balance"))
local Combat = require(script.Parent.Combat)
local Lobby = require(script.Parent.Lobby)

-- Load every hero from the Heroes folder
local Heroes: { [string]: any } = {}
for _, module in Shared:WaitForChild("Heroes"):GetChildren() do
	if module:IsA("ModuleScript") then
		local ok, hero = pcall(require, module)
		if ok and type(hero) == "table" and hero.Id then
			Heroes[hero.Id] = hero
		else
			warn("Hero failed to load:", module.Name, hero)
		end
	end
end

-- Client/server communication
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local function newRemote(name: string): RemoteEvent
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotes
	return r
end
local ActionRemote = newRemote("Action") -- client -> server: pressed an attack/ability
local CooldownRemote = newRemote("Cooldown") -- server -> client: cooldowns
local NotifyRemote = newRemote("Notify") -- server -> client: messages, kill feed
local FXRemote = newRemote("FX") -- server -> everyone: effects and animations
local MenuRemote = newRemote("Menu") -- client -> server: menu buttons (play, lobby, pick hero)
local MeleeHitRemote = newRemote("MeleeHit") -- client -> server: who my LMB swing hit (the server checks it)
remotes.Parent = ReplicatedStorage

Players.RespawnTime = Config.RespawnTime

Combat.Init(FXRemote)
Combat.SetHeroes(Heroes)

---------------------------------------------------------------------
-- Per-player state
---------------------------------------------------------------------
type Recast = { Until: number, Data: any }
type State = {
	generation: number,
	abilities: { [string]: { [string]: number } },
	cd: { [string]: number },
	busyUntil: number,
	recast: { [string]: Recast },
	-- the LMB swing waiting for its hit report from the attacker's client
	swing: { At: number, Windup: number, Aim: Vector3, B: { [string]: any }, Done: boolean }?,
}
local states: { [Player]: State } = {}

local function getState(player: Player): State
	local s = states[player]
	if not s then
		s = { generation = 0, abilities = {}, cd = {}, busyUntil = 0, recast = {} }
		states[player] = s
	end
	return s
end

-- Keep dash and melee global. Store E and R deadlines per hero for this life.
local function enterArena(player: Player)
	local state = getState(player)
	local heroId = player:GetAttribute("Hero")
	local saved = state.abilities[heroId] or {}
	local t = os.clock()
	local remaining = {}
	for _, slot in { "E", "R" } do
		state.cd[slot] = saved[slot] or 0
	end
	for slot, deadline in state.cd do
		remaining[slot] = math.max(0, deadline - t)
	end
	CooldownRemote:FireClient(player, "Sync", remaining)
end

local function tryLeaveArena(player: Player): boolean
	local state = getState(player)
	if state.busyUntil > os.clock() then
		return false
	end
	state.abilities[player:GetAttribute("Hero")] = { E = state.cd.E, R = state.cd.R }
	state.generation += 1
	state.swing = nil
	table.clear(state.recast)
	return true
end

Lobby.Setup(Heroes, Combat, NotifyRemote, MenuRemote, enterArena, tryLeaveArena)

---------------------------------------------------------------------
-- LMB melee (rules and numbers in Shared/Balance.lua):
-- one hit; whoever lands first knocks the other down (they lie protected).
-- If the attacker is knocked down during the wind-up, their hit is cancelled.
-- A hero can have its own look for the hit: hero.M1 = { Name, Anim, OnSwing } and hero.FX.M1.
---------------------------------------------------------------------
local function doM1(player: Player, state: State, char: Model, root: BasePart, aim: Vector3): number
	local hero = Heroes[player:GetAttribute("Hero") or ""]
	local m = hero and hero.M1
	local b = Balance.MeleeFor(hero and hero.Id)
	b.Color = if m then m.Color else nil
	local speed = Combat.Mod(char, "M1Speed", 1)

	Combat.PlayAnim(char, if m and m.Anim then m.Anim else "Punch1", player, speed)
	if m then
		Combat.FX("M1", { Char = char, Hero = hero.Id, Index = 1 }, player)
	end

	local generation = state.generation
	task.delay(b.Windup / speed, function()
		if generation ~= state.generation then
			return
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		if not root.Parent or not hum or hum.Health <= 0 or Combat.IsStunned(hum) or root.Anchored then
			return -- knocked down during the wind-up
		end
		local cf = CFrame.lookAt(root.Position, root.Position + aim) * CFrame.new(0, 0, -b.Reach)
		if m and m.OnSwing then
			task.spawn(pcall, m.OnSwing, char, cf, b.Box, 1, Combat)
		end
	end)
	-- who got hit is reported by the attacker's own client (see MeleeHit below)
	state.swing = { At = os.clock(), Windup = b.Windup / speed, Aim = aim, B = b, Done = false }
	return b.Cooldown / speed
end

-- The LMB hit is found on the attacker's own screen at the strike moment, so it lands where
-- they saw it whatever their ping. The server only takes it if it is plausible: one report per
-- swing, at about the right time, the attacker still standing, targets close enough.
local MELEE_SLACK = 8 -- extra studs allowed for what the attacker saw versus where the server has it
MeleeHitRemote.OnServerEvent:Connect(function(player: Player, targets: any)
	if type(targets) ~= "table" then
		return
	end
	local state = getState(player)
	local swing = state.swing
	if not swing or swing.Done then
		return
	end
	local age = os.clock() - swing.At
	if age < swing.Windup - 0.12 or age > swing.Windup + 1 then
		return
	end
	swing.Done = true
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not hum or not root or hum.Health <= 0 or not player:GetAttribute("InArena") then
		return
	end
	if Combat.IsStunned(hum) or root.Anchored then
		return -- knocked down or grabbed before the hit landed
	end
	local b = swing.B
	local maxDist = b.Reach + math.max(b.Box.X, b.Box.Z) / 2 + MELEE_SLACK
	local done: { [Instance]: boolean } = {}
	local count = 0
	for _, target in targets do
		if count >= 4 then
			break
		end
		if typeof(target) ~= "Instance" or not target:IsA("Model") or target == char or done[target] then
			continue
		end
		done[target] = true
		local tHum = target:FindFirstChildOfClass("Humanoid")
		local tRoot = target:FindFirstChild("HumanoidRootPart")
		if not tHum or tHum.Health <= 0 or not tRoot or not tRoot:IsA("BasePart") then
			continue
		end
		local offset = tRoot.Position - root.Position
		if offset.Magnitude > maxDist or math.abs(offset.Y) > 10 then
			continue
		end
		count += 1
		Combat.KnockDown(player, tHum, b, swing.Aim)
	end
end)

---------------------------------------------------------------------
-- Everything an ability gets in ctx (see README and the heroes in Shared/Heroes)
---------------------------------------------------------------------
local function makeCtx(player: Player, state: State, slot: string, hero: any, char: Model, root: BasePart, hum: Humanoid, aim: Vector3, aimPos: Vector3)
	local ctx = {
		Player = player,
		Character = char,
		Root = root,
		Humanoid = hum,
		Aim = aim,
		AimPos = aimPos,
		Combat = Combat,
		Hero = hero,
		HeroId = hero.Id,
		Color = hero.Color,
		Slot = slot,
		Data = nil :: any,
	}
	local generation = state.generation
	function ctx.IsCurrent(): boolean
		return state.generation == generation and player.Character == char
			and char.Parent ~= nil and hum.Health > 0 and player:GetAttribute("InArena") == true
	end
	-- can the ability continue (not dead, not stunned during the wind-up)
	function ctx.CanContinue(): boolean
		return ctx.IsCurrent() and not Combat.IsStunned(hum)
	end
	-- open the second press of this ability (if it has a Recast)
	function ctx.OpenRecast(window: number?, data: any?)
		local r = hero[slot] and hero[slot].Recast
		if not r or not ctx.CanContinue() then
			return
		end
		local w = window or r.Window or 3
		state.recast[slot] = { Until = os.clock() + w, Data = data }
		CooldownRemote:FireClient(player, slot, math.max(0, (state.cd[slot] or 0) - os.clock()), w, r.Name,
			workspace:GetServerTimeNow() + w)
	end
	function ctx.CloseRecast()
		if state.recast[slot] then
			state.recast[slot] = nil
			CooldownRemote:FireClient(player, slot, math.max(0, (state.cd[slot] or 0) - os.clock()), 0)
		end
	end
	-- transformation / timed buff (see Combat.SetForm)
	function ctx.Form(name: string, duration: number, mods: { [string]: any })
		Combat.SetForm(char, name, duration, mods)
	end
	-- grab an enemy with a cinematic (see Combat.Grab)
	function ctx.Grab(target: Humanoid, duration: number, offset: CFrame?, cine: { [string]: any }?)
		return Combat.Grab(ctx, target, duration, offset, cine)
	end
	-- nearest enemy in front of the hero (for grabs and finishers)
	function ctx.TargetInFront(range: number, width: number?): Humanoid?
		local cf = CFrame.lookAt(root.Position, root.Position + aim) * CFrame.new(0, 0, -range / 2)
		local best, bestDist = nil, math.huge
		for _, h in Combat.HitBox(cf, Vector3.new(width or 8, 8, range), char) do
			local r = (h.Parent :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
			if r then
				local d = (r.Position - root.Position).Magnitude
				if d < bestDist and Combat.CanTarget(h) then
					best, bestDist = h, d
				end
			end
		end
		return best
	end
	return ctx
end

local function runAbility(fn: (any) -> (), ctx: any, heroName: string, slot: string)
	task.spawn(function()
		local ok, err = pcall(fn, ctx)
		if not ok then
			warn("Ability error", heroName, slot, err)
		end
	end)
end

---------------------------------------------------------------------
-- Input from clients
---------------------------------------------------------------------
local VALID = { M1 = true, Q = true, E = true, R = true }

ActionRemote.OnServerEvent:Connect(function(player: Player, action: any, aimPos: any)
	-- make sure the client sent sane data
	if type(action) ~= "string" or not VALID[action] then
		return
	end
	if typeof(aimPos) ~= "Vector3" or not (aimPos.Magnitude < math.huge) then
		return
	end
	if not player:GetAttribute("InArena") then
		return
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not hum or not root or hum.Health <= 0 or Combat.IsStunned(hum) then
		return
	end

	if root.Anchored then
		return -- can't do anything while grabbed
	end

	local state = getState(player)
	local t = os.clock()
	-- small leeway for network lag so fast inputs are not lost
	if state.busyUntil - 0.05 > t then
		return
	end

	-- aim direction (horizontal only)
	local flat = Vector3.new(aimPos.X - root.Position.X, 0, aimPos.Z - root.Position.Z)
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local aim = if flat.Magnitude > 0.1 then flat.Unit elseif look.Magnitude > 0.1 then look.Unit else Vector3.new(0, 0, -1)
	local hero = Heroes[player:GetAttribute("Hero") or ""]

	-- second press (Recast): works even during the cooldown
	if (action == "E" or action == "R") and hero and hero[action] and hero[action].Recast then
		local rc = state.recast[action]
		if rc and rc.Until >= t then
			state.recast[action] = nil
			CooldownRemote:FireClient(player, action, math.max(0, (state.cd[action] or 0) - t), 0)
			local r = hero[action].Recast
			state.busyUntil = t + (r.Lock or 0.3)
			if r.Anim then
				Combat.PlayAnim(char, r.Anim, player)
			end
			local ctx = makeCtx(player, state, action, hero, char, root, hum, aim, aimPos)
			ctx.Data = rc.Data
			runAbility(r.Run, ctx, hero.Name, action .. "2")
			return
		end
	end

	if (state.cd[action] or 0) - 0.08 > t then
		return
	end

	-- Attacking gives up the spawn shield. Other ForceFields belong to passives.
	if action ~= "Q" then
		local shield = char:FindFirstChild("SpawnShield")
		if shield then
			shield:Destroy()
		end
	end
	local cooldown: number
	if action == "M1" then
		cooldown = doM1(player, state, char, root, aim)
		state.busyUntil = t + 0.15
	elseif action == "Q" then
		cooldown = Config.Dash.Cooldown
		Combat.FX("Dash", { Char = char }, player)
	else
		local ability = hero and hero[action]
		if not ability then
			return
		end
		-- a form can speed up cooldowns (Mods.CooldownMult = 0.6 means 40% faster)
		cooldown = ability.Cooldown * Combat.Mod(char, "CooldownMult", 1)
		state.busyUntil = t + (ability.Lock or 0.3)
		if ability.Anim then
			Combat.PlayAnim(char, ability.Anim, player)
		end
		local ctx = makeCtx(player, state, action, hero, char, root, hum, aim, aimPos)
		state.cd[action] = t + cooldown
		CooldownRemote:FireClient(player, action, cooldown)
		-- the second press opens by itself (unless the ability opens it manually)
		if ability.Recast and not ability.Recast.Manual then
			ctx.OpenRecast()
		end
		runAbility(ability.Run, ctx, hero.Name, action)
		return
	end

	state.cd[action] = t + cooldown
	CooldownRemote:FireClient(player, action, cooldown)
end)

---------------------------------------------------------------------
-- Players: stats, deaths, kills
---------------------------------------------------------------------
local function onCharacter(player: Player, char: Model)
	player:SetAttribute("InArena", false)
	local st = getState(player)
	st.cd = {}
	st.recast = {}
	st.busyUntil = 0
	st.generation += 1
	st.abilities = {}
	st.swing = nil

	local hum = char:WaitForChild("Humanoid") :: Humanoid
	hum.WalkSpeed = Config.BaseSpeed
	hum.UseJumpPower = false
	hum.JumpHeight = Config.BaseJump
	hum.BreakJointsOnDeath = false -- on death, fall like a ragdoll instead of breaking apart
	Lobby.ApplyHero(player, char)

	hum.Died:Connect(function()
		Combat.BreakGrabsBy(char)
		Combat.Ragdoll(char)
		if not player:GetAttribute("InArena") then
			return
		end
		local stats = player:FindFirstChild("leaderstats")
		if stats then
			(stats:FindFirstChild("Deaths") :: IntValue).Value += 1
		end
		local victimHero = player:GetAttribute("Hero")
		local killerId = hum:GetAttribute("LastAttacker")
		local lastTime = hum:GetAttribute("LastAttackTime") or 0
		local killer = killerId and Players:GetPlayerByUserId(killerId)
		if killer and killer ~= player and workspace:GetServerTimeNow() - lastTime < 10 then
			local ks = killer:FindFirstChild("leaderstats")
			if ks then
				(ks:FindFirstChild("Kills") :: IntValue).Value += 1
			end
			NotifyRemote:FireAllClients("kill", killer.DisplayName, killer:GetAttribute("Hero"), player.DisplayName, victimHero)
		else
			NotifyRemote:FireAllClients("kill", nil, nil, player.DisplayName, victimHero)
		end
	end)
end

local function onPlayer(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local kills = Instance.new("IntValue")
	kills.Name = "Kills"
	kills.Parent = stats
	local deaths = Instance.new("IntValue")
	deaths.Name = "Deaths"
	deaths.Parent = stats
	stats.Parent = player

	player.CharacterAdded:Connect(function(char)
		onCharacter(player, char)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do
	task.spawn(onPlayer, p)
end

Players.PlayerRemoving:Connect(function(player)
	if player.Character then
		Combat.BreakGrabsBy(player.Character)
	end
	states[player] = nil
end)

-- Studio only: debug hooks for testing passives (not in the published game)
if game:GetService("RunService"):IsStudio() then
	local dbg = Instance.new("BindableFunction")
	dbg.Name = "DebugDamage"
	dbg.OnInvoke = function(hum: Humanoid, amount: number, opts: any)
		return Combat.Damage(nil, hum, amount, opts)
	end
	dbg.Parent = game:GetService("ServerStorage")
	local dbgDown = Instance.new("BindableFunction")
	dbgDown.Name = "DebugKnockDown"
	dbgDown.OnInvoke = function(hum: Humanoid)
		return Combat.KnockDown(nil, hum, Balance.MeleeFor(nil), Vector3.new(0, 0, -1))
	end
	dbgDown.Parent = game:GetService("ServerStorage")
end
