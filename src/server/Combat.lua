-- Combat: shared fighting tools for all heroes (server side).
-- Hitboxes, damage, knockback, stuns, projectiles.
-- Everything pretty (fire, sparks, damage numbers) is drawn by each client: the server sends them FX.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Ragdoll = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ragdoll"))

local Rules = require(ReplicatedStorage.Shared.Balance).Arena

local Combat = {}

local FXRemote: RemoteEvent? = nil

function Combat.Init(fxRemote: RemoteEvent)
	FXRemote = fxRemote
end

local function now(): number
	return workspace:GetServerTimeNow()
end

---------------------------------------------------------------------
-- Sending effects to players
---------------------------------------------------------------------
function Combat.FX(name: string, data: { [string]: any }, except: Player?)
	local remote = FXRemote
	if not remote then
		return
	end
	if except then
		for _, p in Players:GetPlayers() do
			if p ~= except then
				remote:FireClient(p, name, data)
			end
		end
	else
		remote:FireAllClients(name, data)
	end
end

-- Play an animation on a character (for every player except `except`). speed: 1 = normal
function Combat.PlayAnim(char: Model, name: string, except: Player?, speed: number?)
	Combat.FX("Anim", { Char = char, Name = name, Speed = speed }, except)
end

-- An effect of a specific hero (a function from its FX table)
function Combat.HeroFX(ctx: any, fxName: string, data: { [string]: any })
	data.Hero = ctx.HeroId
	data.Fx = fxName
	Combat.FX("Hero", data)
end

---------------------------------------------------------------------
-- Finding targets
---------------------------------------------------------------------
-- Finds a living Humanoid from any part of a character
function Combat.GetHumanoid(part: Instance): Humanoid?
	local model = part:FindFirstAncestorWhichIsA("Model")
	while model do
		local hum = model:FindFirstChildOfClass("Humanoid")
		if hum then
			return if hum.Health > 0 then hum else nil
		end
		model = model:FindFirstAncestorWhichIsA("Model")
	end
	return nil
end

local function collect(parts: { BasePart }, exclude: Instance?): { Humanoid }
	local found = {}
	local list = {}
	for _, p in parts do
		if exclude and p:IsDescendantOf(exclude) then
			continue
		end
		local hum = Combat.GetHumanoid(p)
		if hum and not found[hum] then
			found[hum] = true
			table.insert(list, hum)
		end
	end
	return list
end

-- All living enemies inside a box
function Combat.HitBox(cframe: CFrame, size: Vector3, exclude: Instance?): { Humanoid }
	return collect(workspace:GetPartBoundsInBox(cframe, size), exclude)
end

-- All living enemies within a radius
function Combat.HitRadius(position: Vector3, radius: number, exclude: Instance?): { Humanoid }
	return collect(workspace:GetPartBoundsInRadius(position, radius), exclude)
end

-- Direction from the center to the target, flat on the ground
function Combat.Away(center: Vector3, hum: Humanoid, fallback: Vector3): Vector3
	local root = (hum.Parent :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
	local away = if root then (root.Position - center) * Vector3.new(1, 0, 1) else Vector3.zero
	return if away.Magnitude > 0.1 then away.Unit else fallback
end

---------------------------------------------------------------------
-- Stuns, slows, knockback
---------------------------------------------------------------------
function Combat.IsStunned(hum: Humanoid): boolean
	local char = hum.Parent
	if char and char:GetAttribute("Ragdoll") == true then
		return true -- knocked down and still lying
	end
	return (hum:GetAttribute("StunUntil") or 0) > now()
end

---------------------------------------------------------------------
-- Forms (transformations): Berserker Armor, bomb form, etc.
-- While a form is active the character gets different numbers (Mods):
--   Damage = 1.3       hits harder            DamageTaken = 0.8  takes less damage
--   Armor = true       can't be knocked down  M1Speed = 1.4      faster LMB
--   Lifesteal = 0.15   heals from damage      Speed = 22         runs faster
--   OnEnd = function() what happens when the form ends
-- Numbers and true/false are visible to clients as character attributes "Mod_<name>".
---------------------------------------------------------------------
type Form = { Name: string, Until: number, Mods: { [string]: any }, Token: number }
local forms: { [Model]: Form } = {}
local formToken = 0

function Combat.GetForm(char: Model?): Form?
	local f = char and forms[char]
	if f and f.Until > now() then
		return f
	end
	return nil
end

-- A value from the character's current form (or default when there is no form)
function Combat.Mod(char: Model?, key: string, default: any): any
	local f = Combat.GetForm(char)
	local v = f and f.Mods[key]
	if v == nil then
		return default
	end
	return v
end

local function clearModAttributes(char: Model)
	for name in char:GetAttributes() do
		if string.sub(name, 1, 4) == "Mod_" then
			char:SetAttribute(name, nil)
		end
	end
end

-- End a form. silent = true skips OnEnd (for example when the hero died)
function Combat.EndForm(char: Model, silent: boolean?)
	local f = forms[char]
	if not f then
		return
	end
	forms[char] = nil
	char:SetAttribute("FormName", nil)
	char:SetAttribute("FormEnd", nil)
	clearModAttributes(char)
	local folder = char:FindFirstChild("FormProps")
	if folder then
		folder:Destroy()
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 and f.Mods.Speed and not Combat.IsStunned(hum) then
		hum.WalkSpeed = Config.BaseSpeed
	end
	if not silent and f.Mods.OnEnd then
		task.spawn(f.Mods.OnEnd)
	end
end

function Combat.SetForm(char: Model, name: string, duration: number, mods: { [string]: any })
	if forms[char] then
		Combat.EndForm(char, true)
	end
	formToken += 1
	local token = formToken
	forms[char] = { Name = name, Until = now() + duration, Mods = mods, Token = token }
	char:SetAttribute("FormName", name)
	char:SetAttribute("FormEnd", now() + duration)
	for k, v in mods do
		if type(v) == "number" or type(v) == "boolean" then
			char:SetAttribute("Mod_" .. k, v)
		end
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and mods.Speed and not Combat.IsStunned(hum) then
		hum.WalkSpeed = mods.Speed
	end
	if hum then
		hum.Died:Once(function()
			local f = forms[char]
			if f and f.Token == token then
				Combat.EndForm(char, true)
			end
		end)
	end
	task.delay(duration, function()
		local f = forms[char]
		if f and f.Token == token then
			Combat.EndForm(char)
		end
	end)
end

-- Folder for form parts (armor etc.): destroyed when the form ends
function Combat.FormProps(char: Model): Model
	local folder = char:FindFirstChild("FormProps") :: Model?
	if not folder then
		folder = Instance.new("Model")
		folder.Name = "FormProps"
		folder.Parent = char
	end
	return folder :: Model
end

local function setSpeed(hum: Humanoid, duration: number, speed: number)
	local token = (hum:GetAttribute("SlowToken") or 0) + 1
	hum:SetAttribute("SlowToken", token)
	hum.WalkSpeed = speed
	hum.JumpHeight = if speed <= 4 then 0 else Config.BaseJump
	task.delay(duration, function()
		if hum.Parent and hum:GetAttribute("SlowToken") == token then
			hum.WalkSpeed = Combat.Mod(hum.Parent :: Model, "Speed", Config.BaseSpeed)
			hum.JumpHeight = Config.BaseJump
		end
	end)
end

-- Stun/slow. Speed <= 4 means no attacks and no abilities.
function Combat.Stun(hum: Humanoid, duration: number, speed: number?)
	local s = speed or 2
	if s <= 4 then
		hum:SetAttribute("StunUntil", math.max(hum:GetAttribute("StunUntil") or 0, now() + duration))
	end
	setSpeed(hum, duration, s)
end

-- Stop your own hero during a cast (this is not a stun)
function Combat.Root(hum: Humanoid, duration: number)
	setSpeed(hum, duration, 0)
end

-- Pushes a character (works for players and dummies)
function Combat.Knockback(root: BasePart, velocity: Vector3, duration: number?)
	if root.Anchored then
		return
	end
	local att = Instance.new("Attachment")
	att.Name = "KnockbackAttachment"
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.MaxForce = 1e6
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VectorVelocity = velocity
	lv.Parent = root
	Debris:AddItem(lv, duration or 0.2)
	Debris:AddItem(att, duration or 0.2)
end

---------------------------------------------------------------------
-- Damage
---------------------------------------------------------------------
export type DamageOptions = {
	Knockback: Vector3?,
	KnockTime: number?,
	Stun: number?,
	StunSpeed: number?,
	Heavy: boolean?,
	Color: Color3?,
	Freeze: boolean?,
	Down: number?, -- knocked down by melee: how long they lie
	Protect: number?, -- seconds of protection after a knockdown
	Ragdoll: boolean?, -- melee knockdown: the body goes loose and flies (Combat.RagdollKnock)
	HitStop: number?, -- the hit freezes both fighters this long before the body flies
}

-- All heroes (Main passes the list at startup): needed for passives
local Heroes: { [string]: any } = {}
function Combat.SetHeroes(list: { [string]: any })
	Heroes = list
end
function Combat.HeroOf(char: Instance?): any
	return char and Heroes[char:GetAttribute("Hero") or ""]
end

-- Damage, target locks and grabs respect the same immunity rules.
function Combat.CanTarget(hum: Humanoid): boolean
	local char = hum.Parent :: Model?
	if not char or hum.Health <= 0 or char:FindFirstChildOfClass("ForceField") or Combat.IsProtected(hum) then
		return false
	end
	local player = Players:GetPlayerFromCharacter(char)
	return not player or player:GetAttribute("InArena") == true
end

-- Aim limits eligibility. Distance decides between eligible targets.
function Combat.NearestInCone(ctx: any, range: number, coneDeg: number): BasePart?
	local best, distance = nil, math.huge
	local minDot = math.cos(math.rad(coneDeg) / 2)
	for _, hum in Combat.HitRadius(ctx.Root.Position, range, ctx.Character) do
		local r = (hum.Parent :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
		if r and Combat.CanTarget(hum) then
			local delta = r.Position - ctx.Root.Position
			local flat = delta * Vector3.new(1, 0, 1)
			if flat.Magnitude > 0 and flat.Unit:Dot(ctx.Aim) >= minDot
				and delta.Magnitude <= range and delta.Magnitude < distance then
				best, distance = r, delta.Magnitude
			end
		end
	end
	return best
end

-- Deals damage. Returns true if it landed.
-- Applies hero passives (Passive.DamageMult / OnDealt / OnLethal) and forms (Mods).
function Combat.Damage(attacker: Player?, hum: Humanoid, amount: number, opts: DamageOptions?): boolean
	local o: DamageOptions = opts or {}
	if not Combat.CanTarget(hum) then
		return false
	end
	local char = hum.Parent :: Model
	local attackerChar = attacker and attacker.Character
	if attacker then
		local aHum = attackerChar and attackerChar:FindFirstChildOfClass("Humanoid")
		if attackerChar == char or not attacker:GetAttribute("InArena") or not aHum or aHum.Health <= 0 then
			return false
		end
		local t = now()
		hum:SetAttribute("LastAttacker", attacker.UserId)
		hum:SetAttribute("LastAttackTime", t)
		hum:SetAttribute("LastCombatTime", t)
		aHum:SetAttribute("LastCombatTime", t)
	end

	-- hit strength: attacker's form and passive, victim's defense
	local mult = Combat.Mod(attackerChar, "Damage", 1) * Combat.Mod(char, "DamageTaken", 1)
	local aHero = Combat.HeroOf(attackerChar)
	if aHero and aHero.Passive and aHero.Passive.DamageMult then
		local ok, m = pcall(aHero.Passive.DamageMult, attackerChar, Combat)
		if ok and type(m) == "number" then
			mult *= m
		end
	end
	amount = math.max(1, math.floor(amount * mult + 0.5))
	local armor = Combat.Mod(char, "Armor", false) == true and not o.Freeze

	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local saved = false
	if amount >= hum.Health then
		-- lethal hit: some heroes get a second chance
		local vHero = Combat.HeroOf(char)
		local p = vHero and vHero.Passive
		if p and p.OnLethal then
			local ok, res = pcall(p.OnLethal, char, hum, Combat)
			saved = ok and res == true
		end
	end
	local before = hum.Health
	if saved then
		hum.Health = 1
	else
		hum:TakeDamage(amount)
	end

	-- Overkill and second chances do not grant extra healing or meter.
	amount = math.max(0, before - hum.Health)
	if attackerChar then
		local aHum = attackerChar:FindFirstChildOfClass("Humanoid")
		local steal = Combat.Mod(attackerChar, "Lifesteal", 0)
		if aHero and aHero.Passive and aHero.Passive.Lifesteal then
			steal += aHero.Passive.Lifesteal
		end
		if steal > 0 and aHum and aHum.Health > 0 then
			aHum.Health = math.min(aHum.MaxHealth, aHum.Health + amount * steal)
		end
		if aHero and aHero.Passive and aHero.Passive.OnDealt then
			task.spawn(pcall, aHero.Passive.OnDealt, attackerChar, hum, amount, Combat)
		end
	end

	if saved then
		return true -- the passive shows its own effect
	end
	if root and o.Knockback and not armor then
		Combat.Knockback(root, o.Knockback, o.KnockTime or 0.2)
	end
	local hardStun = nil
	if o.Stun and not armor then
		Combat.Stun(hum, o.Stun, o.StunSpeed)
		if (o.StunSpeed or 2) <= 4 and not o.Freeze and o.Stun >= 0.9 then
			hardStun = o.Stun
		end
	end
	Combat.FX("Hit", {
		Char = char,
		Attacker = attackerChar,
		Amount = amount,
		Heavy = o.Heavy,
		Color = o.Color,
		Pos = root and root.Position,
		Stun = if o.Down then nil else hardStun,
		Down = if armor then nil else o.Down,
		Protect = if armor then nil else o.Protect,
		Ragdoll = if armor then nil else o.Ragdoll,
		HitStop = o.HitStop,
		Armor = armor or nil,
	})
	return true
end

---------------------------------------------------------------------
-- Melee: whoever lands first knocks the other down.
-- The victim lies b.DownTime seconds; while down and b.ProtectAfter after, nothing hurts them.
-- A knocked-down hero drops the ability they were using (they are stunned, so ctx.CanContinue() is false).
---------------------------------------------------------------------
function Combat.IsProtected(hum: Humanoid): boolean
	return (hum:GetAttribute("ProtectedUntil") or 0) > now()
		or (hum.Parent ~= nil and hum.Parent:GetAttribute("Ragdoll") == true)
end

function Combat.KnockDown(attacker: Player?, hum: Humanoid, b: { [string]: any }, dir: Vector3): boolean
	local char = hum.Parent :: Model
	local ok = Combat.Damage(attacker, hum, b.Damage, {
		Stun = b.DownTime,
		StunSpeed = 0,
		Heavy = true,
		Color = b.Color,
		Down = b.DownTime,
		Protect = b.HitStop + b.DownTime + b.ProtectAfter,
		Ragdoll = true,
		HitStop = b.HitStop,
	})
	if not ok then
		return ok
	end
	-- armored heroes (Berserker Armor etc.) can't be knocked down and get no protection
	if Combat.Mod(char, "Armor", false) == true then
		return true
	end
	-- the hit freezes both for a moment, then the body flies off tumbling
	local velocity = dir * b.Knockback + Vector3.new(0, b.Lift, 0)
	task.delay(b.HitStop or 0, function()
		if char.Parent then
			Combat.RagdollKnock(char, hum, velocity, b.Spin or 0, b.DownTime, b.ProtectAfter)
		end
	end)
	if hum.Health <= 0 then
		return ok
	end
	hum:SetAttribute("ProtectedUntil", now() + b.HitStop + b.DownTime + b.ProtectAfter)
	-- if they were holding someone in a grab, let go
	Combat.BreakGrabsBy(char)
	return true
end

---------------------------------------------------------------------
-- Grab: the enemy hangs in front of the hero, both stand still, and both get a cinematic camera.
-- Returns an object: g.Place(cf) moves both, g.Release(velocity) lets go.
---------------------------------------------------------------------
export type Grab = {
	Victim: Humanoid,
	VictimChar: Model,
	Active: boolean,
	Place: (cf: CFrame) -> (),
	Release: (velocity: Vector3?, time: number?) -> (),
}

-- Who is grabbing whom (a knocked-down grabber lets go)
local activeGrabs: { [Model]: any } = {}
function Combat.BreakGrabsBy(char: Model)
	local g = activeGrabs[char]
	if g then
		g.Release()
	end
end

-- Place a model so its HumanoidRootPart ends up at cf (model pivots differ)
local function placeRoot(model: Model, root: BasePart, cf: CFrame)
	model:PivotTo(cf * root.CFrame:ToObjectSpace(model:GetPivot()))
end

function Combat.Grab(ctx: any, victim: Humanoid, duration: number, offset: CFrame?, cine: { [string]: any }?): Grab?
	local vChar = victim.Parent :: Model
	local vRoot = vChar and vChar:FindFirstChild("HumanoidRootPart") :: BasePart?
	local aRoot = ctx.Root :: BasePart
	if not vRoot or not aRoot or victim:GetAttribute("Grabbed") or not Combat.CanTarget(victim)
		or not ctx.CanContinue() or activeGrabs[ctx.Character] then
		return nil
	end
	local off = offset or CFrame.new(0, 0, -3.6) * CFrame.Angles(0, math.pi, 0)
	aRoot.AssemblyLinearVelocity = Vector3.zero
	vRoot.AssemblyLinearVelocity = Vector3.zero
	aRoot.Anchored = true
	vRoot.Anchored = true
	placeRoot(vChar, vRoot, aRoot.CFrame * off)
	Combat.Stun(victim, duration + 0.25, 0)
	victim:SetAttribute("Grabbed", true)

	local data = { Char = ctx.Character, Target = vChar, Time = duration }
	for k, v in cine or {} do
		data[k] = v
	end
	Combat.FX("Cine", data)

	local g = {} :: any
	g.Victim = victim
	g.VictimChar = vChar
	g.Active = true
	function g.Place(cf: CFrame)
		if not g.Active then
			return
		end
		if aRoot.Parent then
			placeRoot(ctx.Character, aRoot, cf)
		end
		if vRoot.Parent then
			placeRoot(vChar, vRoot, cf * off)
		end
	end
	function g.Release(velocity: Vector3?, time: number?)
		if not g.Active then
			return
		end
		g.Active = false
		if activeGrabs[ctx.Character] == g then
			activeGrabs[ctx.Character] = nil
		end
		victim:SetAttribute("Grabbed", nil)
		if aRoot.Parent then
			aRoot.Anchored = false
		end
		if vRoot.Parent then
			vRoot.Anchored = false
			if velocity and victim.Health > 0 then
				Combat.Knockback(vRoot, velocity, time or 0.25)
			end
		end
	end
	activeGrabs[ctx.Character] = g
	-- safety: always let go eventually
	task.delay(duration + 0.6, function()
		g.Release()
	end)
	return g
end

---------------------------------------------------------------------
-- Dash of the hero itself.
--   Target = an enemy part: flies straight at it and brakes Stop studs before it.
--   Otherwise flies along Dir (or the aim) and brakes as soon as an enemy is right in front (Reach).
-- Returns the caught enemy (Humanoid) or nil.
---------------------------------------------------------------------
export type DashOptions = { Dir: Vector3?, Target: BasePart?, Speed: number, Time: number, Stop: number?, Reach: number? }

function Combat.Dash(ctx: any, o: DashOptions): Humanoid?
	local root = ctx.Root :: BasePart
	if root.Anchored then
		return nil
	end
	local att = Instance.new("Attachment")
	att.Name = "DashAttachment"
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.MaxForce = 1e6
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VectorVelocity = (o.Dir or ctx.Aim) * o.Speed
	lv.Parent = root
	local t0 = os.clock()
	local found: Humanoid? = nil
	while os.clock() - t0 < o.Time and root.Parent and lv.Parent do
		if not ctx.CanContinue() or root.Anchored then
			break
		end
		if o.Target then
			if not o.Target.Parent then
				break
			end
			local to = o.Target.Position - root.Position
			if to.Magnitude <= (o.Stop or 3.5) then
				found = Combat.GetHumanoid(o.Target)
				break
			end
			lv.VectorVelocity = to.Unit * o.Speed
		else
			found = ctx.TargetInFront(o.Reach or 5.5, 7)
			if found then
				break
			end
		end
		RunService.Heartbeat:Wait()
	end
	-- brake so we don't fly past
	lv.VectorVelocity = Vector3.zero
	task.wait(0.06)
	lv:Destroy()
	att:Destroy()
	return found
end

---------------------------------------------------------------------
-- Parts on a character (weapons, armor): massless, ignored by hitboxes
---------------------------------------------------------------------
function Combat.Weld(part: BasePart, to: BasePart, offset: CFrame)
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	part.CFrame = to.CFrame * offset
	local w = Instance.new("Weld")
	w.Part0 = to
	w.Part1 = part
	w.C0 = offset
	w.Parent = part
end

-- A new part with sane defaults (Shape, Size, Color, Material, ...)
function Combat.MakePart(props: { [string]: any }): BasePart
	local class = props.Class or "Part"
	local p = Instance.new(class) :: BasePart
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		if k ~= "Class" then
			(p :: any)[k] = v
		end
	end
	return p
end

-- Hero meter (for example Simon's Spiral): 0..1 in the character attribute "Meter"
function Combat.AddMeter(char: Model, amount: number): number
	local v = math.clamp((char:GetAttribute("Meter") or 0) + amount, 0, 1)
	char:SetAttribute("Meter", v)
	return v
end

-- Area damage around a point (except the caster and `except`)
function Combat.Splash(ctx: any, position: Vector3, radius: number, amount: number, except: Humanoid?)
	for _, hum in Combat.HitRadius(position, radius, ctx.Character) do
		if hum ~= except then
			Combat.Damage(ctx.Player, hum, amount, {
				Knockback = Combat.Away(position, hum, ctx.Aim) * 30 + Vector3.new(0, 15, 0),
				Stun = 0.3,
				StunSpeed = 4,
				Color = ctx.Color,
			})
		end
	end
end

---------------------------------------------------------------------
-- Death: the body falls like a ragdoll
---------------------------------------------------------------------
function Combat.Ragdoll(char: Model)
	for _, d in char:GetDescendants() do
		if d:IsA("AnimationConstraint") then
			d.Enabled = false
		elseif d:IsA("BallSocketConstraint") then
			d.Enabled = true
		elseif d:IsA("Motor6D") and d.Name ~= "Root" and d.Name ~= "RootJoint" then
			local p0, p1 = d.Part0, d.Part1
			if p0 and p1 then
				local a0 = Instance.new("Attachment")
				a0.CFrame = d.C0
				a0.Parent = p0
				local a1 = Instance.new("Attachment")
				a1.CFrame = d.C1
				a1.Parent = p1
				local bs = Instance.new("BallSocketConstraint")
				bs.Attachment0 = a0
				bs.Attachment1 = a1
				bs.Parent = p1
				d.Enabled = false
			end
		end
	end
end

---------------------------------------------------------------------
-- Knockdown ragdoll: the joints go loose so the body tumbles through the air and
-- flops on the ground, then they snap back and the hero stands up. Whoever owns the
-- body (the player's own client, or the server for dummies) switches the Humanoid to
-- the Physics state while the character's "Ragdoll" attribute is on.
---------------------------------------------------------------------
local ragdollToken: { [Model]: number } = {}

-- loose: joints become ball joints and body parts collide; not loose puts it all back
local function setLoose(char: Model, loose: boolean)
	for _, d in char:GetDescendants() do
		if d:IsA("AnimationConstraint") then
			if d.Name ~= "Root" then
				d.Enabled = not loose
			end
		elseif d:IsA("BallSocketConstraint") then
			-- remember how the rig had it, and put it back exactly like that
			if loose then
				if d:GetAttribute("KnockWasOn") == nil then
					d:SetAttribute("KnockWasOn", d.Enabled)
				end
				d.Enabled = true
			else
				local was = d:GetAttribute("KnockWasOn")
				d.Enabled = if was ~= nil then was else false
				d:SetAttribute("KnockWasOn", nil)
			end
		elseif d:IsA("Motor6D") then
			if d.Name ~= "Root" and d.Name ~= "RootJoint" and d.Part0 and d.Part1 then
				-- old-style joints get a ball joint the first time
				local name = "KnockSocket_" .. d.Name
				if loose and not d.Part1:FindFirstChild(name) then
					local a0 = Instance.new("Attachment")
					a0.Name = name .. "_A0"
					a0.CFrame = d.C0
					a0.Parent = d.Part0
					local a1 = Instance.new("Attachment")
					a1.Name = name .. "_A1"
					a1.CFrame = d.C1
					a1.Parent = d.Part1
					local bs = Instance.new("BallSocketConstraint")
					bs.Name = name
					bs.Attachment0 = a0
					bs.Attachment1 = a1
					bs.Parent = d.Part1
				end
				d.Enabled = not loose
			end
		elseif d:IsA("BasePart") and d.Parent == char and d.Name ~= "HumanoidRootPart" then
			-- body parts collide while loose, so they land on the ground instead of sinking in
			if loose then
				if d:GetAttribute("KnockCollide") == nil then
					d:SetAttribute("KnockCollide", d.CanCollide)
				end
				d.CanCollide = true
			elseif d:GetAttribute("KnockCollide") ~= nil then
				d.CanCollide = d:GetAttribute("KnockCollide")
				d:SetAttribute("KnockCollide", nil)
			end
		end
	end
end

-- Throws a body: pushes its root for `time` seconds and spins it head over heels
local function launch(root: BasePart, velocity: Vector3, spin: number, time: number)
	local att = Instance.new("Attachment")
	att.Name = "LaunchAttachment"
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.MaxForce = 1e6
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VectorVelocity = velocity
	lv.Parent = root
	local flat = velocity * Vector3.new(1, 0, 1)
	if spin ~= 0 and flat.Magnitude > 0.1 then
		local av = Instance.new("AngularVelocity")
		av.Attachment0 = att
		av.MaxTorque = 1e6
		av.RelativeTo = Enum.ActuatorRelativeTo.World
		-- the head leads the flight: the body goes over backwards
		av.AngularVelocity = -flat.Unit:Cross(Vector3.yAxis) * spin
		av.Parent = root
		Debris:AddItem(av, time)
	end
	Debris:AddItem(lv, time)
	Debris:AddItem(att, time)
end

-- Melee knockdown: the body goes loose, flies off with `velocity`, lies there
-- `duration` seconds, then stands up where it landed
function Combat.RagdollKnock(char: Model, hum: Humanoid, velocity: Vector3, spin: number, duration: number, protectAfter: number)
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or root.Anchored then
		return
	end
	local token = (ragdollToken[char] or 0) + 1
	ragdollToken[char] = token
	local owner = Players:GetPlayerFromCharacter(char)
	setLoose(char, true)
	-- the whole loose body is simulated by one machine: the player's client, or the server
	for _, p in char:GetChildren() do
		if p:IsA("BasePart") then
			pcall(p.SetNetworkOwner, p, owner)
		end
	end
	char:SetAttribute("Ragdoll", true)
	if not owner then
		hum:ChangeState(Enum.HumanoidStateType.Physics)
	end
	launch(root, velocity, spin, 0.15)
	task.delay(duration, function()
		if ragdollToken[char] ~= token then
			return
		end
		ragdollToken[char] = nil
		if not char.Parent or hum.Health <= 0 then
			return -- a dead body stays loose
		end
		setLoose(char, false)
		hum:SetAttribute("ProtectedUntil", now() + protectAfter)
		char:SetAttribute("Ragdoll", nil)
		if not owner then
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
			root.CFrame = Ragdoll.StandUpCFrame(root, hum)
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)
end

---------------------------------------------------------------------
-- Projectiles: the server checks hits, clients draw the flight
---------------------------------------------------------------------
export type ProjectileParams = {
	Visual: string,
	Origin: Vector3,
	Direction: Vector3,
	Target: BasePart?,
	TurnRate: number?,
	Speed: number,
	Range: number,
	Radius: number,
	OnHit: (hum: Humanoid, position: Vector3) -> (),
	OnEnd: ((position: Vector3) -> ())?,
}

local projectileId = 0
type ActiveProjectile = { Owner: Model?, Pos: () -> Vector3, Cancel: () -> () }
local activeProjectiles: { [number]: ActiveProjectile } = {}

function Combat.Projectile(ctx: any, p: ProjectileParams)
	projectileId += 1
	local id = projectileId
	local dir = p.Direction.Unit
	Combat.FX("Proj", {
		Id = id,
		Hero = ctx.HeroId,
		Char = ctx.Character,
		Visual = p.Visual,
		Origin = p.Origin,
		Dir = dir,
		Speed = p.Speed,
		Range = p.Range,
		T0 = now(),
	})

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { ctx.Character }
	params.RespectCanCollide = true

	local target = p.Target
	local nextUpdate = 0
	local pos = p.Origin
	local traveled = 0
	local conn: RBXScriptConnection
	local done = false
	-- cancelled = the projectile was knocked out of the air (no explosion, no damage)
	local function finish(at: Vector3, hum: Humanoid?, cancelled: boolean?)
		if done then
			return
		end
		done = true
		conn:Disconnect()
		activeProjectiles[id] = nil
		Combat.FX("ProjEnd", { Id = id, Pos = at, Hit = hum ~= nil, Cancelled = cancelled })
		if cancelled then
			return
		end
		task.spawn(function()
			if not ctx.IsCurrent() then
				return
			end
			if hum then
				p.OnHit(hum, at)
			elseif p.OnEnd then
				p.OnEnd(at)
			end
		end)
	end
	activeProjectiles[id] = {
		Owner = ctx.Character,
		Pos = function()
			return pos
		end,
		Cancel = function()
			finish(pos, nil, true)
		end,
	}

	conn = RunService.Heartbeat:Connect(function(dt)
		if not ctx.IsCurrent() then
			finish(pos, nil, true)
			return
		end
		local targets = Combat.HitRadius(pos, p.Radius + 1.5, ctx.Character)
		if #targets > 0 then
			finish(pos, targets[1])
			return
		end
		-- Steer on the server. Clients only extrapolate between course updates.
		if target and p.TurnRate then
			local hum = target.Parent and target.Parent:FindFirstChildOfClass("Humanoid")
			local delta = target.Position - pos
			if not hum or not Combat.CanTarget(hum) or delta:Dot(dir) <= 0 then
				target = nil
			else
				local desired = delta.Unit
				local angle = math.acos(math.clamp(dir:Dot(desired), -1, 1))
				local limit = math.rad(p.TurnRate) * dt
				if angle <= limit then
					dir = desired
				else
					local axis = dir:Cross(desired)
					if axis.Magnitude > 0 then
						dir = CFrame.fromAxisAngle(axis.Unit, limit):VectorToWorldSpace(dir)
					end
				end
			end
			local t = now()
			if not target or t >= nextUpdate then
				Combat.FX("ProjTurn", { Id = id, Origin = pos, Dir = dir, Range = p.Range - traveled, T0 = t })
				nextUpdate = t + Rules.ProjectileUpdate
			end
		end
		local distance = math.min(p.Speed * dt, p.Range - traveled)
		local step = dir * distance
		local ray = workspace:Raycast(pos, step, params)
		if ray then
			finish(ray.Position, Combat.GetHumanoid(ray.Instance))
			return
		end
		pos += step
		traveled += distance
		if traveled >= p.Range then
			finish(pos, nil)
		end
	end)
end

-- Knock enemy projectiles out of the air near a point (for example with a sword swing). Returns how many.
function Combat.DestroyProjectilesNear(position: Vector3, radius: number, except: Model?): number
	local count = 0
	for _, pr in activeProjectiles do
		if pr.Owner ~= except and (pr.Pos() - position).Magnitude <= radius then
			pr.Cancel()
			count += 1
		end
	end
	return count
end

return Combat
