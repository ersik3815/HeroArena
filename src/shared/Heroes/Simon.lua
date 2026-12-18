-- HERO: Simon (the Digger)
-- LMB: jabs with a spinning drill.
-- E: Ground Drills: drills burst out of the ground in a line and toss enemies up.
-- Press E again: he dives underground and pops out at the end of the line.
-- R: Giga Drill Break: a leap, a giant drill grows on his hand and he falls on the enemy.
-- On a hit: a drilling scene with "GIGA DRILL BREAK!!".
-- Passive: Spiral Power: hits fill the Spiral bar; when it's full the drill turns huge for a
-- while and everything hits harder.
-- All numbers are in Shared/Balance.lua (Balance.Simon).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = script.Parent.Parent
local Config = require(Shared.Config)
local Anims = require(Shared.Anims)
local B = require(Shared.Balance).Simon
local S = Config.Sounds
local A, T, P = Anims.A, Anims.T, Anims.P
local Pose = Anims.Pose

local COLOR = Color3.fromRGB(70, 235, 120) -- Spiral green
local GOLD = Color3.fromRGB(235, 190, 80) -- the drill's collar and the Core Drill
local STEEL = Color3.fromRGB(165, 170, 182)
local SPIRAL = "Spiral"

---------------------------------------------------------------------
-- Animations
---------------------------------------------------------------------
local anims = {}
-- quick jab with the drill hand
anims.SimonJab = {
	Duration = 0.4,
	FadeIn = 0.04,
	FadeOut = 0.12,
	Keys = {
		{ 0, Pose.GUARD_POSE },
		{ 0.07, P(Pose.STANCE, { Root = T(0, -0.15, 0.15, 0, -15), Waist = A(0, -25), RightShoulder = A(35, -20, 20), RightElbow = A(100), LeftShoulder = A(50, 20), LeftElbow = A(90) }), "Out" },
		{ 0.13, P(Pose.STANCE, { Root = T(0, -0.2, -0.6, -4, 20), Waist = A(-5, 25), RightShoulder = A(92, 8), RightElbow = A(0), LeftShoulder = A(20, 0, -25), LeftElbow = A(60), LeftHip = A(30), LeftKnee = A(-30) }), "Out" },
		{ 0.24, P(Pose.STANCE, { Root = T(0, -0.2, -0.6, -4, 20), Waist = A(-5, 25), RightShoulder = A(92, 8), RightElbow = A(0), LeftShoulder = A(20, 0, -25), LeftElbow = A(60), LeftHip = A(30), LeftKnee = A(-30) }) },
		{ 0.4, Pose.GUARD_POSE, "InOut" },
	},
}
-- drives the drill into the ground
anims.SimonStomp = {
	Duration = 0.5,
	FadeIn = 0.04,
	FadeOut = 0.15,
	Keys = {
		{ 0, Pose.GUARD_POSE },
		{ 0.1, P(Pose.STANCE, { Root = T(0, 0.1, 0, -5), RightShoulder = A(165, 0, 10), RightElbow = A(30), LeftShoulder = A(40, 0, -30) }), "Out" },
		{ 0.2, P(Pose.STANCE, { Root = T(0, -1, -0.3, 25), Waist = A(-25), RightShoulder = A(55), RightElbow = A(5), LeftShoulder = A(30, 0, -45), RightHip = A(-10), RightKnee = A(-70), LeftHip = A(70), LeftKnee = A(-80) }), "Out" },
		{ 0.5, Pose.GUARD_POSE, "InOut" },
	},
}
-- dives into the ground (Burrow)
anims.SimonBurrow = {
	Duration = 0.4,
	FadeIn = 0.03,
	FadeOut = 0.1,
	Keys = {
		{ 0, Pose.GUARD_POSE },
		{ 0.15, P(Pose.STANCE, { Root = T(0, -1.2, 0, 40), Waist = A(-20), RightShoulder = A(150), LeftShoulder = A(150), RightElbow = A(0), LeftElbow = A(0), RightKnee = A(-80), LeftKnee = A(-80), RightHip = A(60), LeftHip = A(60) }), "Out" },
		{ 0.4, P(Pose.STANCE, { Root = T(0, -1.2, 0, 40), Waist = A(-20), RightShoulder = A(150), LeftShoulder = A(150), RightKnee = A(-80), LeftKnee = A(-80), RightHip = A(60), LeftHip = A(60) }) },
	},
}
-- bursts out of the ground with an uppercut
anims.SimonPop = {
	Duration = 0.5,
	FadeIn = 0.02,
	FadeOut = 0.15,
	Keys = {
		{ 0, P(Pose.STANCE, { Root = T(0, -0.8, 0, 15), RightShoulder = A(40), RightElbow = A(90) }) },
		{ 0.12, P(Pose.STANCE, { Root = T(0, 0.2, 0, -8), Waist = A(8, 15), RightShoulder = A(170, 0, 10), RightElbow = A(5), LeftShoulder = A(30, 0, -40), Neck = A(20) }), "Out" },
		{ 0.5, Pose.GUARD_POSE, "InOut" },
	},
}
-- the leap of Giga Drill Break: crouch, then up with the drill raised
anims.SimonLeap = {
	Duration = 0.75,
	FadeIn = 0.04,
	FadeOut = 0.1,
	Keys = {
		{ 0, Pose.GUARD_POSE },
		{ 0.15, P(Pose.STANCE, { Root = T(0, -1, 0, 15), Waist = A(-15), RightShoulder = A(40, 0, 20), RightElbow = A(90), LeftShoulder = A(40, 0, -20), LeftElbow = A(90), RightHip = A(50), LeftHip = A(50), RightKnee = A(-90), LeftKnee = A(-90) }), "Out" },
		{ 0.35, P(Pose.STANCE, { Root = T(0, 0, 0, -10), Waist = A(10), Neck = A(25), RightShoulder = A(175, 0, 5), RightElbow = A(0), LeftShoulder = A(20, 0, -50), RightHip = A(-10), LeftHip = A(30), LeftKnee = A(-60) }), "Out" },
		{ 0.75, P(Pose.STANCE, { Root = T(0, 0, 0, -10), Waist = A(10), Neck = A(25), RightShoulder = A(175, 0, 5), RightElbow = A(0), LeftShoulder = A(20, 0, -50), RightHip = A(-10), LeftHip = A(30), LeftKnee = A(-60) }) },
	},
}
-- falling onto the enemy, drill first
anims.SimonDive = {
	Duration = 0.45,
	FadeIn = 0.05,
	FadeOut = 0.15,
	Keys = {
		{ 0, P(Pose.STANCE, { Root = T(0, 0, 0, -40), Waist = A(-15), RightShoulder = A(100), RightElbow = A(0), LeftShoulder = A(-30, 0, -20), RightHip = A(-20), LeftHip = A(-10), LeftKnee = A(-40) }) },
		{ 0.45, P(Pose.STANCE, { Root = T(0, 0, 0, -40), Waist = A(-15), RightShoulder = A(100), RightElbow = A(0), LeftShoulder = A(-30, 0, -20), RightHip = A(-20), LeftHip = A(-10), LeftKnee = A(-40) }) },
	},
}
-- the drilling scene: braced, drill forward, shaking
do
	local base = P(Pose.STANCE, { Root = T(0, -0.35, -0.2, -10), Waist = A(-5, 10), RightShoulder = A(90, 5), RightElbow = A(5), LeftShoulder = A(75, -35), LeftElbow = A(40), LeftHip = A(30), LeftKnee = A(-35), RightHip = A(-15) })
	local shake = P(base, { Root = T(0, -0.3, -0.15, -12), RightShoulder = A(94, 2) })
	local keys = { { 0, base } }
	for i = 1, 26 do
		table.insert(keys, { i * 0.1, if i % 2 == 1 then shake else base })
	end
	anims.SimonDrilling = { Duration = 2.7, FadeIn = 0.05, FadeOut = 0.15, Keys = keys }
end

---------------------------------------------------------------------
-- The drill: a cone along -Y of a hub (spinning the hub spins the drill),
-- with a gold collar and glowing green spiral teeth
---------------------------------------------------------------------
local ALONG_Y = CFrame.Angles(0, 0, math.rad(90)) -- a cylinder's axis is X; this turns it to Y

local function drillPieces(s: number): { { [string]: any } }
	local list = {}
	local length, radius, top = 1.9 * s, 0.46 * s, -0.3 * s
	table.insert(list, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3 * s, 1.05 * s, 1.05 * s), CF = CFrame.new(0, -0.15 * s, 0) * ALONG_Y, Color = GOLD })
	for k = 0, 4 do
		local r = radius * (1 - k / 5)
		table.insert(list, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(length / 5 + 0.02 * s, 2 * r, 2 * r), CF = CFrame.new(0, top - (k + 0.5) * length / 5, 0) * ALONG_Y, Color = STEEL })
	end
	table.insert(list, { Shape = Enum.PartType.Ball, Size = Vector3.one * (0.14 * s), CF = CFrame.new(0, top - length, 0), Color = STEEL })
	for k = 0, 5 do
		local y = top - (k + 0.6) * length / 6.6
		local r = radius * (1 - (top - y) / length)
		table.insert(list, {
			Size = Vector3.new(0.12 * s, 0.32 * s, 0.22 * s),
			CF = CFrame.Angles(0, k * math.rad(70), 0) * CFrame.new(r, y, 0) * CFrame.Angles(0, 0, math.rad(25)),
			Color = COLOR,
			Material = Enum.Material.Neon,
		})
	end
	return list
end

-- server: a drill welded to the hand; the hub's weld is named gripName (clients spin it)
local function buildDrill(C: any, hand: BasePart, folder: Instance, scale: number, gripName: string)
	local hub = C.MakePart({ Name = gripName .. "Hub", Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1 })
	C.Weld(hub, hand, CFrame.new(0, -0.5, 0))
	hub:FindFirstChildOfClass("Weld").Name = gripName
	hub.Parent = folder
	for _, p in drillPieces(scale) do
		local part = C.MakePart({ Shape = p.Shape, Size = p.Size, Color = p.Color, Material = p.Material or Enum.Material.Metal })
		C.Weld(part, hub, p.CF)
		part.Parent = folder
	end
end

-- client: the same drill as a free model (for the giant drill and the drills from the ground)
local function drillModel(fx: any, scale: number): Model
	local model = Instance.new("Model")
	model.Name = "SimonDrill"
	local hub = fx.Part({ Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1, CFrame = CFrame.new(), Parent = model })
	model.PrimaryPart = hub
	for _, p in drillPieces(scale) do
		fx.Part({ Shape = p.Shape, Size = p.Size, CFrame = p.CF, Color = p.Color, Material = p.Material or Enum.Material.Metal, Parent = model })
	end
	model.Parent = workspace
	return model
end

-- client: spin the drills on a character for a moment
local spinning: { [Instance]: number } = {}
local spinConn: RBXScriptConnection? = nil
local function spinDrill(char: Model?, duration: number)
	if not char then
		return
	end
	for _, name in { "DrillGrip", "BigDrillGrip" } do
		local grip = char:FindFirstChild(name, true)
		if grip and grip:IsA("Weld") then
			spinning[grip] = os.clock() + duration
		end
	end
	if spinConn then
		return
	end
	spinConn = RunService.RenderStepped:Connect(function(dt)
		local now = os.clock()
		local any = false
		for grip, untilTime in spinning do
			if not (grip :: Weld).Parent or now > untilTime then
				spinning[grip] = nil
			else
				any = true
				local w = grip :: Weld
				w.C0 = w.C0 * CFrame.Angles(0, dt * 32, 0)
			end
		end
		if not any and spinConn then
			spinConn:Disconnect()
			spinConn = nil
		end
	end)
end

---------------------------------------------------------------------
-- Server helpers
---------------------------------------------------------------------
-- every body in the game (so rays hit the ground, not people)
local function bodies(): { Instance }
	local list = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	local dummies = workspace:FindFirstChild("Dummies")
	if dummies then
		table.insert(list, dummies)
	end
	return list
end

local function groundBelow(pos: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = bodies()
	local hit = workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -26, 0), params)
	return if hit then hit.Position else pos - Vector3.new(0, 3, 0)
end

local function flat(v: Vector3, fallback: Vector3): Vector3
	local f = v * Vector3.new(1, 0, 1)
	return if f.Magnitude > 0.05 then f.Unit else fallback
end

-- hides a character (Burrow) and brings it back exactly as it was
local function setHidden(char: Model, hidden: boolean)
	for _, d in char:GetDescendants() do
		if (d:IsA("BasePart") and d.Name ~= "HumanoidRootPart") or d:IsA("Decal") then
			local item = d :: any
			if hidden then
				if item:GetAttribute("BurrowT") == nil then
					item:SetAttribute("BurrowT", item.Transparency)
				end
				item.Transparency = 1
			elseif item:GetAttribute("BurrowT") ~= nil then
				item.Transparency = item:GetAttribute("BurrowT")
				item:SetAttribute("BurrowT", nil)
			end
		end
	end
end

-- moves an anchored root in a straight line, every frame
local function glide(root: BasePart, from: Vector3, to: Vector3, time: number, look: Vector3, ease: (number) -> number)
	local t0 = os.clock()
	while root.Parent do
		local a = math.min((os.clock() - t0) / time, 1)
		local p = from:Lerp(to, ease(a))
		root.CFrame = CFrame.lookAt(p, p + look)
		if a >= 1 then
			break
		end
		RunService.Heartbeat:Wait()
	end
end
local function easeOut(a: number): number
	return 1 - (1 - a) * (1 - a)
end
local function easeIn(a: number): number
	return a * a
end

-- nearest enemy within range inside a cone around the aim
local function pickTarget(ctx: any, range: number, coneDeg: number): BasePart?
	local best, bestAngle = nil, math.rad(coneDeg) / 2
	for _, hum in ctx.Combat.HitRadius(ctx.Root.Position, range, ctx.Character) do
		local r = (hum.Parent :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
		if r then
			local to = (r.Position - ctx.Root.Position) * Vector3.new(1, 0, 1)
			if to.Magnitude > 0.1 then
				local angle = math.acos(math.clamp(to.Unit:Dot(ctx.Aim), -1, 1))
				if angle < bestAngle then
					best, bestAngle = r, angle
				end
			end
		end
	end
	return best
end

-- the Spiral bar is full: the drill turns huge for a while
local function startSpiral(char: Model, C: any)
	C.SetForm(char, SPIRAL, B.Passive.Time, {
		Damage = B.Passive.Damage,
		M1Speed = 1.15,
		OnEnd = function()
			char:SetAttribute("Meter", 0)
		end,
	})
	local hand = char:FindFirstChild("RightHand") :: BasePart?
	if hand then
		buildDrill(C, hand, C.FormProps(char), 2.2, "BigDrillGrip")
	end
	C.FX("Hero", { Hero = "Simon", Fx = "SpiralBurst", Char = char })
	-- the bar runs down while the huge drill lasts
	task.spawn(function()
		local t0 = os.clock()
		while char.Parent do
			local f = C.GetForm(char)
			if not f or f.Name ~= SPIRAL then
				break
			end
			char:SetAttribute("Meter", math.max(0, 1 - (os.clock() - t0) / B.Passive.Time))
			task.wait(0.2)
		end
		char:SetAttribute("Meter", 0)
	end)
end

---------------------------------------------------------------------
return {
	Id = "Simon",
	Name = "Simon",
	Order = 4,
	New = true,
	Color = COLOR,
	Color2 = GOLD,
	Aura = "Spark",
	Description = "The Digger: a drill that breaks through anything, and Spiral Power that keeps growing.",
	Anims = anims,
	Meter = { Name = "Spiral", Color = COLOR },

	-- the drill on his right hand and the Core Drill on his chest
	Props = function(char: Model, folder: Instance, C: any)
		local hand = char:WaitForChild("RightHand", 5) :: BasePart?
		if hand then
			buildDrill(C, hand, folder, 1, "DrillGrip")
		end
		local torso = char:FindFirstChild("UpperTorso") :: BasePart?
		if torso then
			local cord = C.MakePart({ Name = "CoreCord", Size = Vector3.new(0.05, 0.7, 0.05), Color = Color3.fromRGB(40, 40, 46) })
			C.Weld(cord, torso, CFrame.new(0, 0.55, -0.56))
			cord.Parent = folder
			local core = C.MakePart({ Name = "CoreDrill", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 0.22, 0.22), Color = GOLD, Material = Enum.Material.Metal })
			C.Weld(core, torso, CFrame.new(0, 0.1, -0.6) * ALONG_Y)
			core.Parent = folder
			local tip = C.MakePart({ Name = "CoreDrillTip", Class = "WedgePart", Size = Vector3.new(0.12, 0.25, 0.14), Color = GOLD, Material = Enum.Material.Metal })
			C.Weld(tip, torso, CFrame.new(0, -0.2, -0.6) * CFrame.Angles(math.pi, 0, 0))
			tip.Parent = folder
		end
	end,

	-- LMB: drill jab (damage and cooldown are in Balance.lua)
	M1 = {
		Name = "Drill",
		Anim = "SimonJab",
		Color = COLOR,
	},

	Passive = {
		Name = "Spiral Power",
		Description = "Hits fill the Spiral bar. When it's full the drill turns huge for 8 s and everything hits 30% harder",
		OnDealt = function(char: Model, _hum: Humanoid, amount: number, C: any)
			if C.GetForm(char) then
				return -- the huge drill is already out (or another form)
			end
			if C.AddMeter(char, amount * B.Passive.PerDamage) >= 1 then
				startSpiral(char, C)
			end
		end,
	},

	E = {
		Name = "Ground Drills",
		Icon = "⛏",
		Cooldown = B.E.Cooldown,
		Anim = "SimonStomp",
		Lock = 0.45,
		Description = "Drills burst out of the ground in a line and toss enemies up. Press E again: dive underground and pop out at the end",
		Run = function(ctx)
			local C = ctx.Combat
			task.wait(0.18) -- the drill hits the ground
			if not ctx.CanContinue() then
				return
			end
			local start = ctx.Root.Position
			local dir = flat(ctx.Aim, Vector3.new(0, 0, -1))
			-- the line stops at a wall
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = bodies()
			local wall = workspace:Raycast(start, dir * B.E.Length, params)
			local length = if wall then math.max(5, (wall.Position - start).Magnitude - 2.5) else B.E.Length
			local hitAlready: { [Humanoid]: boolean } = {}
			local last: Vector3? = nil
			for i = 1, math.max(1, math.floor(length / 5)) do
				local ground = groundBelow(start + dir * (i * 5))
				last = ground
				C.HeroFX(ctx, "GroundDrill", { Pos = ground })
				for _, hum in C.HitRadius(ground + Vector3.new(0, 2.5, 0), 4.5, ctx.Character) do
					if not hitAlready[hum] then
						hitAlready[hum] = true
						C.Damage(ctx.Player, hum, B.E.Hit, {
							Knockback = Vector3.new(0, 58, 0) + dir * 6,
							KnockTime = 0.15,
							Stun = 0.9,
							StunSpeed = 0,
							Color = COLOR,
						})
					end
				end
				task.wait(0.06)
			end
			if last then
				ctx.OpenRecast(B.E.Window, last)
			end
		end,
		Recast = {
			Name = "Burrow",
			Manual = true,
			Window = B.E.Window,
			Lock = 0.75,
			Anim = "SimonBurrow",
			Run = function(ctx)
				local C = ctx.Combat
				local target = ctx.Data
				local char, root = ctx.Character, ctx.Root
				if typeof(target) ~= "Vector3" or root.Anchored then
					return
				end
				task.wait(0.12)
				C.HeroFX(ctx, "Dive", { Pos = groundBelow(root.Position) })
				-- under the ground
				root.Anchored = true
				setHidden(char, true)
				task.wait(0.4)
				local look = flat(target - root.Position, ctx.Aim)
				local up = target + Vector3.new(0, 3, 0)
				root.CFrame = CFrame.lookAt(up, up + look)
				setHidden(char, false)
				root.Anchored = false
				if char.Parent == nil or ctx.Humanoid.Health <= 0 then
					return
				end
				-- out of the ground with an uppercut
				C.PlayAnim(char, "SimonPop")
				C.HeroFX(ctx, "GroundDrill", { Pos = target, Big = true })
				for _, hum in C.HitRadius(target + Vector3.new(0, 2.5, 0), 6.5, char) do
					C.Damage(ctx.Player, hum, B.E.Pop, {
						Knockback = Vector3.new(0, 72, 0) + look * 12,
						KnockTime = 0.18,
						Stun = 1,
						StunSpeed = 0,
						Heavy = true,
						Color = COLOR,
					})
				end
				C.Knockback(root, Vector3.new(0, 38, 0), 0.12)
			end,
		},
	},

	R = {
		Name = "Giga Drill Break",
		Icon = "🌀",
		Cooldown = B.R.Cooldown,
		Anim = "SimonLeap",
		Lock = 1.3,
		Ultimate = true,
		Description = "Leaps up, a giant drill grows on his hand, and he falls on the enemy. A hit starts the drilling",
		Run = function(ctx)
			-- whatever happens in the air, Simon must not stay frozen
			local function body()
				local C = ctx.Combat
				local char, root = ctx.Character, ctx.Root
				local look = flat(ctx.Aim, Vector3.new(0, 0, -1))
				local target = pickTarget(ctx, B.R.Range, 80)
				local function landSpot(): Vector3
					if target and target.Parent then
						return groundBelow(target.Position)
					end
					local toAim = (ctx.AimPos - root.Position) * Vector3.new(1, 0, 1)
					local dist = math.clamp(toAim.Magnitude, 8, B.R.Range * 0.6)
					return groundBelow(root.Position + flat(toAim, look) * dist)
				end
				task.wait(0.15)
				if not ctx.CanContinue() or root.Anchored then
					C.HeroFX(ctx, "GigaEnd", { Char = char })
					return
				end
				-- up into the air
				root.Anchored = true
				-- the giant drill grows while he rises (his arm is up by then)
				C.HeroFX(ctx, "GigaGrow", { Char = char, Time = 4.2 })
				local start = root.Position
				local land = landSpot()
				look = flat(land - start, look)
				local apex = start:Lerp(land, 0.4) + Vector3.new(0, 24, 0)
				glide(root, start, apex, 0.42, look, easeOut)
				task.wait(0.18)
				if not ctx.CanContinue() then
					root.Anchored = false
					C.HeroFX(ctx, "GigaEnd", { Char = char })
					return
				end
				-- and down, drill first (the target may have moved)
				C.PlayAnim(char, "SimonDive")
				land = landSpot()
				look = flat(land - apex, look)
				glide(root, apex, land + Vector3.new(0, 3, 0), 0.2, look, easeIn)
				C.HeroFX(ctx, "GigaSlam", { Pos = land })
	
				-- who is under the drill
				local victim: Humanoid? = nil
				local best = math.huge
				for _, hum in C.HitRadius(land + Vector3.new(0, 2.5, 0), 7, char) do
					local r = (hum.Parent :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
					local d = if r then (r.Position - land).Magnitude else math.huge
					if d < best then
						victim, best = hum, d
					end
				end
				local g = victim and ctx.Grab(victim, 2.7, CFrame.new(0, 0, -4.5) * CFrame.Angles(0, math.pi, 0), { Distance = 18, Height = 5 })
				if not g or not victim then
					-- nobody: a shockwave around the landing spot
					root.Anchored = false
					for _, hum in C.HitRadius(land + Vector3.new(0, 2.5, 0), 9, char) do
						C.Damage(ctx.Player, hum, B.R.Miss, {
							Knockback = C.Away(land, hum, look) * 55 + Vector3.new(0, 25, 0),
							KnockTime = 0.2,
							Stun = 0.6,
							StunSpeed = 0,
							Color = COLOR,
						})
					end
					C.HeroFX(ctx, "GigaEnd", { Char = char })
					return
				end
				-- the drilling scene
				local vRoot = g.VictimChar:FindFirstChild("HumanoidRootPart") :: BasePart
				C.HeroFX(ctx, "GigaText", { Char = char })
				C.PlayAnim(char, "SimonDrilling")
				for _ = 1, B.R.Ticks do
					task.wait(0.3)
					if not g.Active or victim.Health <= 0 or not char.Parent then
						break
					end
					C.HeroFX(ctx, "Drilling", { Pos = vRoot.Position })
					C.Damage(ctx.Player, victim, B.R.Tick, { Color = COLOR })
				end
				if g.Active and victim.Health > 0 then
					task.wait(0.15)
					C.HeroFX(ctx, "GigaFinal", { Pos = vRoot.Position })
					C.Damage(ctx.Player, victim, B.R.Final, { Stun = 1.2, StunSpeed = 0, Heavy = true, Color = COLOR })
				end
				g.Release(look * 95 + Vector3.new(0, 45, 0), 0.25)
				C.HeroFX(ctx, "GigaEnd", { Char = char })
			end
			local ok, err = pcall(body)
			if not ok then
				if ctx.Root.Parent then
					ctx.Root.Anchored = false
				end
				ctx.Combat.HeroFX(ctx, "GigaEnd", { Char = ctx.Character })
				error(err, 0)
			end
		end,
	},

	-- Visuals (on every client)
	FX = {
		-- drill jab: the drill spins, sparks fly off the tip
		M1 = function(fx, d)
			local char = d.Char :: Model?
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then
				return
			end
			local speed = char:GetAttribute("Mod_M1Speed") or 1
			spinDrill(char, 0.45 / speed)
			fx.Sound(S.SawSwing, root, 0.45, 1.5)
			task.delay(0.1 / speed, function()
				if root.Parent then
					local tip = root.Position + root.CFrame.LookVector * 3.6 + Vector3.new(0, 0.6, 0)
					fx.Emit(tip, "Spark", 10, { Color = ColorSequence.new(Color3.new(1, 1, 1), COLOR), Scale = 0.6 })
				end
			end)
		end,

		-- a drill bursts out of the ground and sinks back
		GroundDrill = function(fx, d)
			local pos = d.Pos :: Vector3
			local scale = if d.Big then 3.4 else 2.2
			local height = 2.4 * scale
			local model = drillModel(fx, scale)
			local spin = math.random() * 6
			fx.Animate(0.75, function(a)
				local rise = math.min(a / 0.15, 1)
				local sink = math.clamp((a - 0.65) / 0.35, 0, 1)
				local y = -height + (height + 0.2) * (1 - (1 - rise) ^ 3) - (height + 0.4) * sink * sink
				spin += 0.4
				model:PivotTo(CFrame.new(pos + Vector3.new(0, y, 0)) * CFrame.Angles(math.pi, spin, 0))
			end, function()
				model:Destroy()
			end)
			fx.Rocks(pos, if d.Big then 4 else 2.6, if d.Big then 9 else 6, 1)
			fx.Emit(pos + Vector3.new(0, 0.5, 0), "Smoke", if d.Big then 14 else 8, { Color = ColorSequence.new(Color3.fromRGB(190, 175, 150)), Scale = 0.8 })
			fx.Ring(pos + Vector3.new(0, 0.2, 0), 1, if d.Big then 9 else 5, COLOR, 0.35, 0.5, 0.2)
			fx.Sound(S.IceBreak, pos, if d.Big then 0.9 else 0.6, 0.7)
			if d.Big then
				fx.Shake(0.5, 0.25, pos)
			end
		end,

		-- diving into the ground
		Dive = function(fx, d)
			local pos = d.Pos :: Vector3
			fx.Rocks(pos, 3, 8, 1)
			fx.Emit(pos + Vector3.new(0, 0.5, 0), "Smoke", 14, { Color = ColorSequence.new(Color3.fromRGB(190, 175, 150)) })
			fx.Ring(pos + Vector3.new(0, 0.2, 0), 1, 6, COLOR, 0.3, 0.4, 0.2)
			fx.Sound(S.PunchHeavy, pos, 0.7, 0.6)
		end,

		-- the giant drill grows on his hand, spins, and shrinks when it's over
		GigaGrow = function(fx, d)
			local char = d.Char :: Model?
			local hand = char and char:FindFirstChild("RightHand") :: BasePart?
			if not char or not hand then
				return
			end
			char:SetAttribute("GigaUntil", os.clock() + (d.Time or 4))
			local model = drillModel(fx, 1)
			local born = os.clock()
			local spin = 0
			fx.Sound(S.SawStart, hand, 0.8, 0.8)
			local conn: RBXScriptConnection
			conn = RunService.RenderStepped:Connect(function(dt)
				local untilTime = char:GetAttribute("GigaUntil") or 0
				local now = os.clock()
				if not hand.Parent or now > untilTime then
					conn:Disconnect()
					model:Destroy()
					return
				end
				local grow = math.clamp((now - born) / 0.4, 0, 1)
				local shrink = math.clamp((untilTime - now) / 0.25, 0, 1)
				model:ScaleTo(math.max(0.05, 5.5 * (1 - (1 - grow) ^ 3) * shrink))
				spin += dt * 20
				model:PivotTo(hand.CFrame * CFrame.new(0, -0.5, 0) * CFrame.Angles(0, spin, 0))
			end)
		end,
		GigaEnd = function(_fx, d)
			local char = d.Char :: Model?
			if char then
				char:SetAttribute("GigaUntil", os.clock() + 0.25)
			end
		end,

		-- landing
		GigaSlam = function(fx, d)
			local pos = d.Pos :: Vector3
			fx.Explosion(pos + Vector3.new(0, 1.5, 0), COLOR, GOLD, 14)
			fx.Ring(pos + Vector3.new(0, 0.2, 0), 2, 16, COLOR, 0.45, 1.2, 0.4)
			fx.Rocks(pos, 6, 12, 1.4)
			fx.Sound(S.Explosion, pos, 0.9, 1.1)
			fx.Shake(0.9, 0.35, pos)
		end,
		GigaText = function(fx, _d)
			fx.BigText("GIGA DRILL BREAK!!", COLOR, 1.4)
			fx.SpeedLines(1.2, COLOR)
		end,
		-- each turn of the drill in the enemy
		Drilling = function(fx, d)
			local pos = d.Pos :: Vector3
			fx.Emit(pos, "Spark", 16, { Color = ColorSequence.new(Color3.new(1, 1, 1), COLOR), Scale = 0.9 })
			fx.Sound(S.SawHit, pos, 0.7, 1.25)
			fx.Shake(0.35, 0.12, pos)
		end,
		GigaFinal = function(fx, d)
			local pos = d.Pos :: Vector3
			fx.Explosion(pos, COLOR, GOLD, 28)
			fx.Pillar(pos - Vector3.new(0, 4, 0), COLOR, 1, 36, 8)
			fx.Ring(pos, 4, 24, GOLD, 0.6, 2.5, 1)
			fx.Light(pos, COLOR, 40, 6, 0.8)
			fx.Sound(S.Explosion, pos, 1.3, 0.85)
			fx.Shake(1.2, 0.6, pos)
		end,

		-- the Spiral bar filled up: the huge drill comes out
		SpiralBurst = function(fx, d)
			local char = d.Char :: Model?
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then
				return
			end
			local pos = root.Position
			fx.Emit(pos, "Spark", 40, { Color = ColorSequence.new(Color3.new(1, 1, 1), COLOR), Scale = 1.3 })
			fx.Ring(pos - Vector3.new(0, 2.8, 0), 2, 16, COLOR, 0.5, 1.5, 0.6)
			fx.Light(pos, COLOR, 24, 4, 0.6)
			fx.Sound(S.SawStart, root, 1, 1.1)
			fx.BigText("SPIRAL POWER!", COLOR, 0.9)
		end,
	},
}
