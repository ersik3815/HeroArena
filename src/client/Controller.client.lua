-- Controller: controls (LMB / Q / E / R), mouse aim, dash,
-- and everything the server sends: animations, effects, messages.
--
-- The player sees their own attacks instantly (no network delay),
-- and the server checks hits and sends effects to everyone else.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Balance = require(Shared:WaitForChild("Balance"))
local Ragdoll = require(Shared:WaitForChild("Ragdoll"))
local AnimPlayer = require(script.Parent:WaitForChild("AnimPlayer"))
local Effects = require(script.Parent:WaitForChild("Effects"))
local HUD = require(script.Parent:WaitForChild("HUD"))
local Emotes = require(script.Parent:WaitForChild("Emotes"))

Effects.Anim = AnimPlayer
local S = Config.Sounds
local WHITE = Color3.new(1, 1, 1)

local player = Players.LocalPlayer

-- All heroes (and their own animations)
local Anims = require(Shared:WaitForChild("Anims"))
local Heroes: { [string]: any } = {}
for _, m in Shared:WaitForChild("Heroes"):GetChildren() do
	if m:IsA("ModuleScript") then
		local ok, hero = pcall(require, m)
		if ok and type(hero) == "table" and hero.Id then
			Heroes[hero.Id] = hero
			if hero.Anims then
				Anims.Register(hero.Anims)
			end
		else
			warn("Hero failed to load:", m.Name, hero)
		end
	end
end
HUD.Init(Heroes)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local ActionRemote = Remotes:WaitForChild("Action") :: RemoteEvent
local CooldownRemote = Remotes:WaitForChild("Cooldown") :: RemoteEvent
local NotifyRemote = Remotes:WaitForChild("Notify") :: RemoteEvent
local FXRemote = Remotes:WaitForChild("FX") :: RemoteEvent
local MeleeHitRemote = Remotes:WaitForChild("MeleeHit") :: RemoteEvent

-- Hide the default health bar and backpack: we have our own
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
end)

---------------------------------------------------------------------
-- State
---------------------------------------------------------------------
local char: Model? = nil
local hum: Humanoid? = nil
local root: BasePart? = nil

local cd: { [string]: number } = { M1 = 0, Q = 0, E = 0, R = 0 }
local recastUntil: { [string]: number } = { E = 0, R = 0 } -- until when an ability can be pressed a second time
local busyUntil = 0
local faceUntil = 0
local holdingM1 = false
local BASE_FOV = 70

local function heroOf(model: Instance?): any
	return model and Heroes[model:GetAttribute("Hero") or ""]
end

local function myHero(): any
	return Heroes[player:GetAttribute("Hero") or ""]
end

---------------------------------------------------------------------
-- Aim: where the mouse points
---------------------------------------------------------------------
local aimParams = RaycastParams.new()
aimParams.FilterType = Enum.RaycastFilterType.Exclude

local function getAim(): Vector3
	local camera = workspace.CurrentCamera
	local mouse = UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
	local filter: { Instance } = { Effects.Folder }
	if char then
		table.insert(filter, char)
	end
	local spots = workspace:FindFirstChild("GameSpots")
	if spots then
		table.insert(filter, spots) -- invisible walls don't block aiming
	end
	aimParams.FilterDescendantsInstances = filter
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 600, aimParams)
	return if hit then hit.Position else ray.Origin + ray.Direction * 600
end

-- Turn the character toward the aim during an attack
local function faceAim(duration: number)
	faceUntil = math.max(faceUntil, os.clock() + duration)
end

---------------------------------------------------------------------
-- Movement and camera helpers
---------------------------------------------------------------------
local function push(velocity: Vector3, duration: number)
	if not root then
		return
	end
	local att = Instance.new("Attachment")
	att.Name = "PushAttachment"
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	lv.MaxAxesForce = Vector3.new(1e5, 0, 1e5) -- don't hold up/down: gravity keeps working
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VectorVelocity = velocity
	lv.Parent = root
	Debris:AddItem(lv, duration)
	Debris:AddItem(att, duration)
end

local fovTween: Tween? = nil
local function fovPunch(amount: number, time: number)
	local camera = workspace.CurrentCamera
	if fovTween then
		fovTween:Cancel()
	end
	camera.FieldOfView = BASE_FOV + amount
	fovTween = TweenService:Create(camera, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = BASE_FOV })
	fovTween:Play()
end

-- A form value sent by the server (Berserker Armor etc.)
local function formMod(key: string, default: any): any
	local v = char and char:GetAttribute("Mod_" .. key)
	if v == nil then
		return default
	end
	return v
end

local function canAct(): boolean
	if not char or not hum or not root or hum.Health <= 0 then
		return false
	end
	if root.Anchored then
		return false -- grabbed
	end
	if char:GetAttribute("Ragdoll") then
		return false -- knocked down and still lying
	end
	if not player:GetAttribute("InArena") then
		return false
	end
	if (hum:GetAttribute("StunUntil") or 0) > workspace:GetServerTimeNow() then
		return false
	end
	return os.clock() >= busyUntil
end

---------------------------------------------------------------------
-- LMB melee: one hit, whoever lands first knocks the other down (numbers in Shared/Balance.lua)
---------------------------------------------------------------------
---------------------------------------------------------------------
-- LMB hit: found on this screen at the strike moment and shown right away.
-- The server gets the list, checks it, and its confirmation brings the damage number and
-- the knockdown flight; FX.Hit then skips the look we already played (predictedHits).
---------------------------------------------------------------------
local predictedHits: { [Model]: number } = {}
local strikeOverlap = OverlapParams.new()
strikeOverlap.FilterType = Enum.RaycastFilterType.Exclude

local function playMeleeHit(victim: Model, attacker: Model, m: any)
	local vRoot = victim:FindFirstChild("HumanoidRootPart") :: BasePart?
	local aRoot = attacker:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not vRoot or not aRoot then
		return
	end
	local pos = vRoot.Position
	local contact = pos + Vector3.new(0, 0.6, 0)
	local toward = (aRoot.Position - pos) * Vector3.new(1, 0, 1)
	if toward.Magnitude > 0.1 then
		contact += toward.Unit * 1.2
	end
	AnimPlayer.Play(victim, "HitHeavy")
	AnimPlayer.Pause(victim, 0.12)
	AnimPlayer.Pause(attacker, 0.1)
	local color = if m and m.Color then m.Color else nil
	Effects.Impact(contact, color or Color3.fromRGB(255, 236, 160), true, m and m.Slash)
	Effects.Puff(contact, 1)
	Effects.Sound(S.PunchHeavy, pos, if color then 0.4 else 0.95)
	Effects.Shake(0.75, 0.3)
	Effects.ImpactFrame(0.045)
	fovPunch(-6, 0.3)
end

local function meleeStrike(swingChar: Model, b: any, m: any, dir: Vector3)
	local h, r = hum, root
	if swingChar ~= char or not h or not r or h.Health <= 0 then
		return
	end
	-- knocked down or grabbed during the wind-up: no hit
	if r.Anchored or swingChar:GetAttribute("Ragdoll") or (h:GetAttribute("StunUntil") or 0) > workspace:GetServerTimeNow() then
		return
	end
	local cf = CFrame.lookAt(r.Position, r.Position + dir) * CFrame.new(0, 0, -b.Reach)
	strikeOverlap.FilterDescendantsInstances = { swingChar }
	local victims: { Model } = {}
	local seen: { [Model]: boolean } = {}
	for _, part in workspace:GetPartBoundsInBox(cf, b.Box, strikeOverlap) do
		local model = part:FindFirstAncestorWhichIsA("Model")
		while model and not model:FindFirstChildOfClass("Humanoid") do
			model = model:FindFirstAncestorWhichIsA("Model")
		end
		local vh = model and model:FindFirstChildOfClass("Humanoid")
		if model and vh and vh.Health > 0 and not seen[model] then
			seen[model] = true
			table.insert(victims, model)
		end
	end
	if #victims == 0 then
		return
	end
	MeleeHitRemote:FireServer(victims)
	local serverNow = workspace:GetServerTimeNow()
	for _, v in victims do
		local vh = v:FindFirstChildOfClass("Humanoid") :: Humanoid
		-- the server will refuse these, so don't show a hit
		local protected = (vh:GetAttribute("ProtectedUntil") or 0) > serverNow or v:FindFirstChildOfClass("ForceField") ~= nil
		if not protected then
			predictedHits[v] = os.clock()
			playMeleeHit(v, swingChar, m)
		end
	end
end

local function tryM1()
	local now = os.clock()
	if now < cd.M1 or not canAct() then
		return
	end
	local hero = myHero()
	local m = hero and hero.M1 -- the hero's own hit look (saws, sword...) or a fist
	local b = Balance.MeleeFor(hero and hero.Id)
	local speed = formMod("M1Speed", 1)
	local gap = b.Cooldown / speed
	cd.M1 = now + gap
	busyUntil = now + b.Windup / speed + 0.12

	local aim = getAim()
	local flat = (aim - (root :: BasePart).Position) * Vector3.new(1, 0, 1)
	faceAim(0.4)
	AnimPlayer.Play(char, if m and m.Anim then m.Anim else "Punch1", speed)
	local fx = hero and hero.FX and hero.FX.M1
	if fx then
		task.spawn(pcall, fx, Effects, { Char = char, Hero = hero.Id, Index = 1, Mine = true })
	else
		Effects.Sound(S.Swing2, root, 0.55, 0.9)
	end
	if flat.Magnitude > 0.5 then
		push(flat.Unit * 16, 0.1) -- step forward with the hit
	end
	ActionRemote:FireServer("M1", aim)
	HUD.SetCooldown("M1", gap)
	HUD.Pressed("M1")
	-- the strike moment: look for the hit on this screen
	local dir = if flat.Magnitude > 0.5 then flat.Unit else ((root :: BasePart).CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	local swingChar = char :: Model
	task.delay(b.Windup / speed, meleeStrike, swingChar, b, m, dir)
end

---------------------------------------------------------------------
-- Dash (Q)
---------------------------------------------------------------------
local function tryDash()
	local now = os.clock()
	if now < cd.Q or not canAct() then
		return
	end
	local r = root :: BasePart
	local h = hum :: Humanoid
	cd.Q = now + Config.Dash.Cooldown

	-- direction: where WASD points, otherwise where the camera looks
	local dir = h.MoveDirection * Vector3.new(1, 0, 1)
	if dir.Magnitude < 0.1 then
		dir = workspace.CurrentCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
	end
	if dir.Magnitude < 0.1 then
		dir = r.CFrame.LookVector * Vector3.new(1, 0, 1)
	end
	dir = dir.Unit

	r.CFrame = CFrame.lookAt(r.Position, r.Position + dir)
	push(dir * formMod("DashSpeed", Config.Dash.Speed), Config.Dash.Time)
	AnimPlayer.Play(char, "Dash")

	local hero = myHero()
	-- the hero's own dash effect (for example Reze's explosion in bomb form)
	if hero and hero.FX and hero.FX.Dash then
		task.spawn(pcall, hero.FX.Dash, Effects, { Char = char, Hero = hero.Id, Mine = true })
	end
	local color = if hero then hero.Color else Color3.fromRGB(170, 220, 255)
	Effects.Afterimage(char :: Model, color, 0.35, 0.35)
	task.delay(Config.Dash.Time * 0.5, function()
		if char then
			Effects.Afterimage(char, color, 0.3, 0.55)
		end
	end)
	Effects.SpeedLines(Config.Dash.Time + 0.12)
	Effects.Sound(S.Dash, r, 0.7)
	Effects.Emit(r.Position - Vector3.new(0, 2.6, 0), "Smoke", 8, {
		Scale = 0.45,
		Speed = NumberRange.new(4, 10),
		Color = ColorSequence.new(Color3.fromRGB(200, 196, 190)),
	})
	fovPunch(9, 0.3)

	ActionRemote:FireServer("Q", r.Position + dir * 10)
	HUD.SetCooldown("Q", Config.Dash.Cooldown)
	HUD.Pressed("Q")
end

---------------------------------------------------------------------
-- Hero abilities (E and R)
---------------------------------------------------------------------
local function tryAbility(slot: string)
	local hero = myHero()
	local ability = hero and hero[slot]
	if not ability then
		return
	end
	local now = os.clock()
	-- second press (Recast): works even during the cooldown
	local r = ability.Recast
	if r and now < (recastUntil[slot] or 0) then
		if not canAct() then
			return
		end
		recastUntil[slot] = 0
		local lock = r.Lock or 0.3
		busyUntil = now + lock
		local aim = getAim()
		faceAim(lock + 0.2)
		if r.Anim then
			AnimPlayer.Play(char, r.Anim)
		end
		if r.Ultimate then
			HUD.CutIn(hero, r)
			Effects.SpeedLines(0.55, hero.Color)
			fovPunch(-6, 0.7)
		end
		ActionRemote:FireServer(slot, aim)
		HUD.SetRecast(slot, 0)
		HUD.Pressed(slot)
		return
	end
	if now < cd[slot] or not canAct() then
		return
	end
	local cooldown = ability.Cooldown * formMod("CooldownMult", 1)
	cd[slot] = now + cooldown
	local lock = ability.Lock or 0.3
	busyUntil = now + lock

	local aim = getAim()
	faceAim(lock + 0.2)
	if ability.Anim then
		AnimPlayer.Play(char, ability.Anim)
	end
	if ability.Ultimate then
		HUD.CutIn(hero, ability)
		Effects.SpeedLines(0.55, hero.Color)
		fovPunch(-6, 0.7)
	end
	ActionRemote:FireServer(slot, aim)
	HUD.SetCooldown(slot, cooldown)
	HUD.Pressed(slot)
	-- the second press opens by itself: show it now, don't wait for the server
	if r and not r.Manual then
		local w = r.Window or 3
		recastUntil[slot] = now + w
		HUD.SetRecast(slot, w, r.Name)
	end
end

---------------------------------------------------------------------
-- Input
---------------------------------------------------------------------
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	local key = input.KeyCode
	local m1 = input.UserInputType == Enum.UserInputType.MouseButton1
	if m1 or key == Enum.KeyCode.Q or key == Enum.KeyCode.E or key == Enum.KeyCode.R then
		-- fighting stops the emote and closes the wheel
		Emotes.Stop()
		HUD.CloseEmotes()
	end
	if m1 then
		holdingM1 = true
		tryM1()
	elseif key == Enum.KeyCode.Q then
		tryDash()
	elseif key == Enum.KeyCode.E then
		tryAbility("E")
	elseif key == Enum.KeyCode.R then
		tryAbility("R")
	elseif key == Enum.KeyCode.B then
		HUD.ToggleEmotes()
	elseif HUD.EmotesOpen() and key.Value >= Enum.KeyCode.One.Value and key.Value <= Enum.KeyCode.Nine.Value then
		HUD.PickEmote(key.Value - Enum.KeyCode.One.Value + 1)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		holdingM1 = false
	end
end)

RunService.RenderStepped:Connect(function()
	local h, r = hum, root
	if not h or not r or not r.Parent then
		return
	end
	-- during an attack, face where we aim
	if os.clock() < faceUntil and h.Health > 0 and not (char and char:GetAttribute("Ragdoll")) then
		h.AutoRotate = false
		local flat = (getAim() - r.Position) * Vector3.new(1, 0, 1)
		if flat.Magnitude > 1 then
			r.CFrame = r.CFrame:Lerp(CFrame.lookAt(r.Position, r.Position + flat.Unit), 0.45)
		end
	elseif not h.AutoRotate then
		h.AutoRotate = true
	end
	-- holding LMB keeps attacking
	if holdingM1 then
		tryM1()
	end
end)

---------------------------------------------------------------------
-- Character
---------------------------------------------------------------------
local function onCharacter(c: Model)
	char = c
	hum = c:WaitForChild("Humanoid") :: Humanoid
	root = c:WaitForChild("HumanoidRootPart") :: BasePart
	cd = { M1 = 0, Q = 0, E = 0, R = 0 }
	busyUntil = 0
	faceUntil = 0
	HUD.HideDeath()
	HUD.WatchCharacter(c)
	recastUntil.E, recastUntil.R = 0, 0
	local h = hum :: Humanoid
	h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	HUD.SetHealth(h.Health, h.MaxHealth)
	h.HealthChanged:Connect(function(value)
		HUD.SetHealth(value, h.MaxHealth)
	end)
	h.Died:Connect(function()
		holdingM1 = false
		HUD.ShowDeath(Config.RespawnTime)
		Effects.ScreenFlash(Color3.fromRGB(255, 40, 60), 0.35, 0.9)
		Effects.Shake(0.6, 0.4)
	end)
	-- knocked down by melee: the server makes our body loose; we own it, so we switch
	-- the Humanoid to Physics (it stops standing itself up) and later stand it back up
	c:GetAttributeChangedSignal("Ragdoll"):Connect(function()
		local r = c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not r or h.Health <= 0 then
			return
		end
		if c:GetAttribute("Ragdoll") then
			h:ChangeState(Enum.HumanoidStateType.Physics)
		else
			r.AssemblyLinearVelocity = Vector3.zero
			r.AssemblyAngularVelocity = Vector3.zero
			r.CFrame = Ragdoll.StandUpCFrame(r, h)
			h:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)
	workspace.CurrentCamera.FieldOfView = BASE_FOV
end

player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

local function updateMode()
	local inArena = player:GetAttribute("InArena")
	if not inArena then
		holdingM1 = false
	end
	HUD.SetMode(if inArena then "arena" else "lobby")
end
player:GetAttributeChangedSignal("InArena"):Connect(updateMode)
updateMode()

local function updateHero()
	local hero = myHero()
	if hero then
		HUD.SetHero(hero)
	end
end
player:GetAttributeChangedSignal("Hero"):Connect(updateHero)
updateHero()

---------------------------------------------------------------------
-- Effects from the server
---------------------------------------------------------------------
local FX = {}
local hitSide: { [Model]: boolean } = {}

function FX.Anim(d)
	if d.Char then
		AnimPlayer.Play(d.Char, d.Name, d.Speed)
	end
end

function FX.Hit(d)
	local victim: Model? = d.Char
	local attacker: Model? = d.Attacker
	local me = player.Character
	local pos: Vector3? = d.Pos or (victim and victim:GetPivot().Position)
	if not pos then
		return
	end
	local heavy = d.Heavy == true
	-- my own LMB hit was already shown when I swung: only add what the server knows
	local echo = attacker ~= nil and attacker == me and victim ~= nil and predictedHits[victim] ~= nil and os.clock() - predictedHits[victim] < 1.5
	if echo and victim then
		predictedHits[victim] = nil
	end

	-- the victim flinches (unless armored)
	if victim and not d.Armor then
		hitSide[victim] = not hitSide[victim]
		if not echo then
			AnimPlayer.Play(victim, if heavy then "HitHeavy" elseif hitSide[victim] then "Hit1" else "Hit2")
			AnimPlayer.Pause(victim, if heavy then 0.12 else 0.06)
		end
		if d.Down then
			-- knocked down: flies off as a ragdoll (or lies in a pose), then gets up
			local v = victim :: Model
			local stop = if d.Ragdoll then d.HitStop or 0 else 0
			if d.Ragdoll then
				Effects.KnockFlight(v, stop)
			else
				AnimPlayer.Loop(v, "Downed", d.Down)
			end
			task.delay(d.Down + stop, function()
				if v.Parent then
					AnimPlayer.Play(v, "GetUp")
				end
			end)
		elseif d.Stun then
			AnimPlayer.Loop(victim, "Dazed", d.Stun)
			Effects.StunStars(victim, d.Stun)
		end
		if d.Protect then
			Effects.Protect(victim, d.Protect)
		end
	end
	if attacker and not echo then
		AnimPlayer.Pause(attacker, if heavy then 0.1 else 0.05)
	end

	-- sparks at the impact point (between the fighters)
	local contact = pos + Vector3.new(0, 0.6, 0)
	local aRoot = attacker and attacker:FindFirstChild("HumanoidRootPart") :: BasePart?
	if aRoot then
		local toward = (aRoot.Position - pos) * Vector3.new(1, 0, 1)
		if toward.Magnitude > 0.1 then
			contact += toward.Unit * 1.2
		end
	end
	local aHero = heroOf(attacker)
	if not echo then
		Effects.Impact(contact, d.Color or Color3.fromRGB(255, 236, 160), heavy, aHero and aHero.M1 and aHero.M1.Slash)
		if d.Down then
			Effects.Puff(contact, 1)
		end
	end

	local mine = attacker ~= nil and attacker == me
	local hurtMe = victim ~= nil and victim == me
	local numberColor = if hurtMe
		then Color3.fromRGB(255, 80, 90)
		elseif mine then (if heavy then Color3.fromRGB(255, 150, 50) else Color3.fromRGB(255, 232, 100))
		else WHITE
	Effects.DamageNumber(pos, d.Amount or 0, numberColor, heavy)

	if echo then
		-- sound and shake were already played at the swing
	elseif d.Color then
		Effects.Sound(if heavy then S.PunchHeavy else S.Punch, pos, 0.4)
	else
		Effects.Sound(if heavy then S.PunchHeavy else S.Punch, pos, if heavy then 0.95 else 0.7)
	end

	if (mine or hurtMe) and not echo then
		Effects.Shake(if heavy then 0.75 else 0.28, if heavy then 0.3 else 0.12)
		if heavy then
			Effects.ImpactFrame(0.045)
		end
	end
	if mine then
		HUD.AddCombo()
		if d.Down and not echo then
			fovPunch(-6, 0.3)
		end
	end
	if hurtMe then
		HUD.DamageFlash(heavy)
	end
end

function FX.Proj(d)
	local hero = Heroes[d.Hero]
	local make = hero and hero.FX and hero.FX[d.Visual .. "Proj"]
	if not make then
		return
	end
	local visual = make(Effects, d)
	if visual then
		Effects.StartProjectile(d.Id, visual, d)
	end
end

FX.ProjTurn = Effects.RedirectProjectile

function FX.ProjEnd(d)
	local p = Effects.EndProjectile(d.Id)
	if not p then
		return
	end
	if d.Cancelled then
		-- the projectile was knocked out of the air: sparks only
		Effects.Impact(d.Pos, WHITE, false)
		Effects.Sound(S.Punch, d.Pos, 0.6, 1.4)
		return
	end
	local hero = Heroes[p.hero]
	local fn = hero and hero.FX and hero.FX[p.kind .. "End"]
	if fn then
		fn(Effects, d)
	end
end

function FX.Hero(d)
	local hero = Heroes[d.Hero]
	local fn = hero and hero.FX and hero.FX[d.Fx]
	if fn then
		fn(Effects, d)
	end
end

-- Another player's own LMB hit (sword swing etc.)
function FX.M1(d)
	local hero = Heroes[d.Hero]
	local fn = hero and hero.FX and hero.FX.M1
	if fn and d.Char ~= player.Character then
		fn(Effects, d)
	end
end

-- Grab cinematic camera: only for the grabber and the grabbed
local cineToken = 0
function FX.Cine(d)
	local me = player.Character
	local a: Model? = d.Char
	local b: Model? = d.Target
	if not a or (a ~= me and b ~= me) then
		return
	end
	local aRoot = a:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not aRoot then
		return
	end
	local bRoot = b and b:FindFirstChild("HumanoidRootPart") :: BasePart?
	cineToken += 1
	local my = cineToken
	local cam = workspace.CurrentCamera
	local t0 = os.clock()
	local duration = d.Time or 1.5
	local side = if d.Side then d.Side else (if math.random() < 0.5 then -1 else 1)
	cam.CameraType = Enum.CameraType.Scriptable
	RunService:BindToRenderStep("HeroCine", Enum.RenderPriority.Camera.Value - 1, function()
		if my ~= cineToken or not aRoot.Parent then
			return
		end
		local k = math.clamp((os.clock() - t0) / duration, 0, 1)
		local pa = aRoot.Position
		local pb = if bRoot and bRoot.Parent then bRoot.Position else pa + aRoot.CFrame.LookVector * 4
		local mid = (pa + pb) / 2
		local fwd = (pb - pa) * Vector3.new(1, 0, 1)
		fwd = if fwd.Magnitude > 0.1 then fwd.Unit else Vector3.new(0, 0, -1)
		local right = fwd:Cross(Vector3.yAxis)
		local dist = (d.Distance or 13) - 4 * k -- camera slowly pushes in
		local pos = mid + right * side * dist + Vector3.new(0, (d.Height or 3) + 1.5 * k, 0) - fwd * 2
		cam.CFrame = CFrame.lookAt(pos, mid + Vector3.new(0, 1.2, 0))
	end)
	fovPunch(-10, duration)
	task.delay(duration, function()
		if my == cineToken then
			RunService:UnbindFromRenderStep("HeroCine")
			cam.CameraType = Enum.CameraType.Custom
		end
	end)
end

function FX.Dash(d)
	local c: Model? = d.Char
	if not c or c == player.Character then
		return
	end
	AnimPlayer.Play(c, "Dash")
	local hero = heroOf(c)
	if hero and hero.FX and hero.FX.Dash then
		task.spawn(pcall, hero.FX.Dash, Effects, { Char = c, Hero = hero.Id })
	end
	Effects.Afterimage(c, if hero then hero.Color else Color3.fromRGB(170, 220, 255), 0.35, 0.4)
	local r = c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if r then
		Effects.Sound(S.Dash, r.Position, 0.6)
	end
end

function FX.Select(d)
	local hero = Heroes[d.Hero]
	local c: Model? = d.Char
	local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hero or not r then
		return
	end
	local pos = r.Position
	local c2 = hero.Color2 or WHITE
	Effects.Pillar(pos - Vector3.new(0, 3, 0), hero.Color, 0.8, 46, 8)
	Effects.Ring(pos - Vector3.new(0, 2.8, 0), 1, 14, c2, 0.55, 1.2, 0.3)
	Effects.Emit(pos, "Spark", 45, { Color = ColorSequence.new(c2, hero.Color), Scale = 1.3 })
	Effects.Light(pos, hero.Color, 28, 5, 0.8)
	Effects.Sound(S.Zap, pos, 0.55, 1.25)
	if c == player.Character then
		Effects.Shake(0.3, 0.25)
		Effects.ScreenFlash(hero.Color, 0.6, 0.5)
	end
end

function FX.Portal(d)
	local PURPLE = Color3.fromRGB(176, 112, 255)
	Effects.Sphere(d.Pos, 2, 13, PURPLE, 0.45, 0.2)
	Effects.Ring(d.Pos - Vector3.new(0, 2.6, 0), 1, 11, Color3.fromRGB(225, 205, 255), 0.5, 0.8, 0.3)
	Effects.Emit(d.Pos, "Spark", 35, { Color = ColorSequence.new(WHITE, PURPLE) })
	Effects.Light(d.Pos, PURPLE, 26, 4, 0.6)
	Effects.Sound(S.Zap, d.Pos, 0.5, 0.7)
end

FXRemote.OnClientEvent:Connect(function(name: string, data: any)
	local fn = FX[name]
	if fn and type(data) == "table" then
		local ok, err = pcall(fn, data)
		if not ok then
			warn("Effect error", name, err)
		end
	end
end)

---------------------------------------------------------------------
-- Messages and cooldowns from the server
---------------------------------------------------------------------
NotifyRemote.OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any, d: any)
	if kind == "text" then
		HUD.Notice(tostring(a), nil, Color3.fromRGB(255, 200, 120), true)
	elseif kind == "select" then
		local hero = Heroes[a]
		if hero then
			HUD.Notice(Config.Upper(hero.Name), "Press PLAY or enter the portal", hero.Color)
		end
	elseif kind == "arena" then
		HUD.SetMode("arena")
		HUD.Notice("FIGHT!", "LMB   Attack      Q   Dash      E   Skill      R   Ultimate")
		Effects.ScreenFlash(WHITE, 0.15, 0.7)
		fovPunch(16, 0.8)
	elseif kind == "kill" then
		HUD.KillFeed(a, Heroes[b or ""], c, Heroes[d or ""])
		if a and a == player.DisplayName and c ~= player.DisplayName then
			HUD.Notice("VICTORY!", "You defeated " .. tostring(c), Color3.fromRGB(255, 150, 60))
		end
	end
end)

CooldownRemote.OnClientEvent:Connect(function(action: string, duration: number | { [string]: number },
	recastWindow: number?, recastName: string?, recastEnd: number?)
	if action == "Sync" and type(duration) == "table" then
		local now = os.clock()
		busyUntil = 0
		recastUntil.E, recastUntil.R = 0, 0
		HUD.ResetCooldowns()
		for slot, left in duration do
			cd[slot] = now + left
			if left > 0 then
				HUD.SetCooldown(slot, left)
			end
		end
		return
	end
	if type(action) ~= "string" or type(duration) ~= "number" then
		return
	end
	-- the server is the boss: if it counted a longer cooldown, wait that long
	local serverReady = os.clock() + duration
	if serverReady > (cd[action] or 0) + 0.3 then
		cd[action] = serverReady
	end
	HUD.SyncCooldown(action, duration)
	-- second press opened (window > 0) or closed (0)
	if type(recastWindow) == "number" then
		if recastEnd then
			recastWindow = math.max(0, recastEnd - workspace:GetServerTimeNow())
		end
		recastUntil[action] = if recastWindow > 0 then os.clock() + recastWindow else 0
		HUD.SetRecast(action, recastWindow, recastName)
	end
end)
