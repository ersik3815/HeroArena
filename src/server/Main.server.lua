-- Главный серверный скрипт: игроки, удары, навыки, убийства.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Combat = require(script.Parent.Combat)
local Lobby = require(script.Parent.Lobby)

-- Загружаем всех героев из папки Heroes
local Heroes: { [string]: any } = {}
for _, module in Shared:WaitForChild("Heroes"):GetChildren() do
	if module:IsA("ModuleScript") then
		local ok, hero = pcall(require, module)
		if ok and type(hero) == "table" and hero.Id then
			Heroes[hero.Id] = hero
		else
			warn("Герой не загрузился:", module.Name, hero)
		end
	end
end

-- Связь между клиентом и сервером
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local function newRemote(name: string): RemoteEvent
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotes
	return r
end
local ActionRemote = newRemote("Action") -- клиент -> сервер: нажал удар/навык
local CooldownRemote = newRemote("Cooldown") -- сервер -> клиент: перезарядка
local NotifyRemote = newRemote("Notify") -- сервер -> клиент: сообщения, килфид
local FXRemote = newRemote("FX") -- сервер -> все: эффекты и анимации
local MenuRemote = newRemote("Menu") -- клиент -> сервер: кнопки меню (в бой, в лобби, выбрать героя)
remotes.Parent = ReplicatedStorage

Players.RespawnTime = Config.RespawnTime

Combat.Init(FXRemote)
Combat.SetHeroes(Heroes)
Lobby.Setup(Heroes, Combat, NotifyRemote, MenuRemote)

---------------------------------------------------------------------
-- Состояние каждого игрока
---------------------------------------------------------------------
type Recast = { Until: number, Data: any }
type State = {
	combo: number,
	lastHit: number,
	cd: { [string]: number },
	busyUntil: number,
	recast: { [string]: Recast },
}
local states: { [Player]: State } = {}

local function getState(player: Player): State
	local s = states[player]
	if not s then
		s = { combo = 0, lastHit = 0, cd = {}, busyUntil = 0, recast = {} }
		states[player] = s
	end
	return s
end

---------------------------------------------------------------------
-- ЛКМ: у героя может быть свой удар (hero.M1 — например, меч),
-- иначе — кулаки: комбо из 4 ударов, последний отбрасывает
---------------------------------------------------------------------
local function doM1(player: Player, state: State, char: Model, root: BasePart, aim: Vector3): number
	local hero = Heroes[player:GetAttribute("Hero") or ""]
	local m = hero and hero.M1
	local hits = if m then m.Hits else Config.Combo.Hits
	local t = os.clock()
	if t - state.lastHit > Config.Combo.Reset then
		state.combo = 0
	end
	state.combo = state.combo % hits + 1
	state.lastHit = t
	local index = state.combo
	local final = index == hits
	local speed = Combat.Mod(char, "M1Speed", 1)

	Combat.PlayAnim(char, if m then m.Anims[index] else "Punch" .. index, player)
	if m then
		Combat.FX("M1", { Char = char, Hero = hero.Id, Index = index }, player)
	end

	-- удар попадает в момент, когда рука (или меч) вытянута
	task.delay((if m then m.HitDelay or 0.1 else 0.08) / speed, function()
		local hum = char:FindFirstChildOfClass("Humanoid")
		if not root.Parent or not hum or hum.Health <= 0 or Combat.IsStunned(hum) then
			return
		end
		local reach = if m then m.Reach or 4 else 3.6
		local box = if m then m.Box or Vector3.new(6, 6, 6) else Vector3.new(5.5, 6, 5.5)
		local cf = CFrame.lookAt(root.Position, root.Position + aim) * CFrame.new(0, 0, -reach)
		-- герой может сделать что-то своё в момент удара (например, сбить мечом снаряды)
		if m and m.OnSwing then
			task.spawn(pcall, m.OnSwing, char, cf, box, index, Combat)
		end
		for _, target in Combat.HitBox(cf, box, char) do
			if m then
				local kb = if m.Knockback then m.Knockback[index] else (if final then 60 else 10)
				local lift = if m.Lift then m.Lift[index] else (if final then 30 else 0)
				local stun = if m.Stun then m.Stun[index] else (if final then 0.8 else 0.45)
				Combat.Damage(player, target, m.Damage[index] or 6, {
					Knockback = aim * (kb or 10) + Vector3.new(0, lift or 0, 0),
					KnockTime = if final then 0.22 else 0.15,
					Stun = stun,
					StunSpeed = if final then 0 else 4,
					Heavy = final or m.Heavy == true,
					Color = m.Color,
				})
				if m.OnHit then
					task.spawn(pcall, m.OnHit, char, target, index, Combat)
				end
			elseif final then
				Combat.Damage(player, target, Config.Combo.Damage[index] or 5, {
					Knockback = aim * 65 + Vector3.new(0, 32, 0),
					KnockTime = 0.22,
					Stun = 0.8,
					StunSpeed = 0,
					Heavy = true,
				})
			else
				Combat.Damage(player, target, Config.Combo.Damage[index] or 5, { Knockback = aim * 10, Stun = 0.45, StunSpeed = 4 })
			end
		end
	end)
	local gap = if final
		then (if m then m.FinisherGap or Config.Combo.FinisherGap else Config.Combo.FinisherGap)
		else (if m then m.Gap or Config.Combo.Gap else Config.Combo.Gap)
	return gap / speed
end

---------------------------------------------------------------------
-- Всё, что навык получает в ctx (см. README и героев в Shared/Heroes)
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
	-- можно ли продолжать навык (не умер, не оглушили во время замаха)
	function ctx.CanContinue(): boolean
		return char.Parent ~= nil
			and hum.Health > 0
			and player:GetAttribute("InArena") == true
			and not Combat.IsStunned(hum)
	end
	-- открыть «второе нажатие» этого навыка (если у навыка есть Recast)
	function ctx.OpenRecast(window: number?, data: any?)
		local r = hero[slot] and hero[slot].Recast
		if not r then
			return
		end
		local w = window or r.Window or 3
		state.recast[slot] = { Until = os.clock() + w, Data = data }
		CooldownRemote:FireClient(player, slot, math.max(0, (state.cd[slot] or 0) - os.clock()), w, r.Name)
	end
	function ctx.CloseRecast()
		if state.recast[slot] then
			state.recast[slot] = nil
			CooldownRemote:FireClient(player, slot, math.max(0, (state.cd[slot] or 0) - os.clock()), 0)
		end
	end
	-- превращение / усиление на время (см. Combat.SetForm)
	function ctx.Form(name: string, duration: number, mods: { [string]: any })
		Combat.SetForm(char, name, duration, mods)
	end
	-- захват врага с катсценой (см. Combat.Grab)
	function ctx.Grab(target: Humanoid, duration: number, offset: CFrame?, cine: { [string]: any }?)
		return Combat.Grab(ctx, target, duration, offset, cine)
	end
	-- ближайший враг перед героем (для захватов и добиваний)
	function ctx.TargetInFront(range: number, width: number?): Humanoid?
		local cf = CFrame.lookAt(root.Position, root.Position + aim) * CFrame.new(0, 0, -range / 2)
		local best, bestDist = nil, math.huge
		for _, h in Combat.HitBox(cf, Vector3.new(width or 8, 8, range), char) do
			local r = (h.Parent :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
			if r then
				local d = (r.Position - root.Position).Magnitude
				if d < bestDist then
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
			warn("Ошибка в навыке", heroName, slot, err)
		end
	end)
end

---------------------------------------------------------------------
-- Нажатия от клиента
---------------------------------------------------------------------
local VALID = { M1 = true, Q = true, E = true, R = true }

ActionRemote.OnServerEvent:Connect(function(player: Player, action: any, aimPos: any)
	-- проверяем, что клиент прислал нормальные данные
	if type(action) ~= "string" or not VALID[action] then
		return
	end
	if typeof(aimPos) ~= "Vector3" or aimPos ~= aimPos then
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
		return -- в захвате ничего нельзя
	end

	local state = getState(player)
	local t = os.clock()
	-- небольшой запас на задержку интернета, чтобы быстрые удары не терялись
	if state.busyUntil - 0.05 > t then
		return
	end

	-- направление прицела (только по горизонтали)
	local flat = Vector3.new(aimPos.X - root.Position.X, 0, aimPos.Z - root.Position.Z)
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local aim = if flat.Magnitude > 0.1 then flat.Unit elseif look.Magnitude > 0.1 then look.Unit else Vector3.new(0, 0, -1)
	local hero = Heroes[player:GetAttribute("Hero") or ""]

	-- второе нажатие навыка (Recast): работает и во время перезарядки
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
		-- форма может ускорять перезарядку (Mods.CooldownMult = 0.6 — на 40% быстрее)
		cooldown = ability.Cooldown * Combat.Mod(char, "CooldownMult", 1)
		state.busyUntil = t + (ability.Lock or 0.3)
		if ability.Anim then
			Combat.PlayAnim(char, ability.Anim, player)
		end
		local ctx = makeCtx(player, state, action, hero, char, root, hum, aim, aimPos)
		state.cd[action] = t + cooldown
		CooldownRemote:FireClient(player, action, cooldown)
		-- второе нажатие открывается само (если навык не просит открыть его вручную)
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
-- Игроки: статистика, смерти, убийства
---------------------------------------------------------------------
local function onCharacter(player: Player, char: Model)
	player:SetAttribute("InArena", false)
	local st = getState(player)
	st.cd = {}
	st.recast = {}
	st.busyUntil = 0
	st.combo = 0

	local hum = char:WaitForChild("Humanoid") :: Humanoid
	hum.WalkSpeed = Config.BaseSpeed
	hum.UseJumpPower = false
	hum.JumpHeight = Config.BaseJump
	hum.BreakJointsOnDeath = false -- при смерти не разваливаемся, а падаем куклой
	Lobby.ApplyHero(player, char)

	hum.Died:Connect(function()
		Combat.Ragdoll(char)
		if not player:GetAttribute("InArena") then
			return
		end
		local stats = player:FindFirstChild("leaderstats")
		if stats then
			(stats:FindFirstChild("Смерти") :: IntValue).Value += 1
		end
		local victimHero = player:GetAttribute("Hero")
		local killerId = hum:GetAttribute("LastAttacker")
		local lastTime = hum:GetAttribute("LastAttackTime") or 0
		local killer = killerId and Players:GetPlayerByUserId(killerId)
		if killer and killer ~= player and workspace:GetServerTimeNow() - lastTime < 10 then
			local ks = killer:FindFirstChild("leaderstats")
			if ks then
				(ks:FindFirstChild("Убийства") :: IntValue).Value += 1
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
	kills.Name = "Убийства"
	kills.Parent = stats
	local deaths = Instance.new("IntValue")
	deaths.Name = "Смерти"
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
	states[player] = nil
end)

-- Только в Studio: урон для проверки пассивок из тестов (в опубликованной игре этого нет)
if game:GetService("RunService"):IsStudio() then
	local dbg = Instance.new("BindableFunction")
	dbg.Name = "DebugDamage"
	dbg.OnInvoke = function(hum: Humanoid, amount: number, opts: any)
		return Combat.Damage(nil, hum, amount, opts)
	end
	dbg.Parent = game:GetService("ServerStorage")
end
