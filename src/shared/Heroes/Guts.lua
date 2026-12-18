-- HERO: Guts (the Black Swordsman)
-- LMB: the Dragon Slayer: slow, huge, wide swings that also cut projectiles out of the air.
-- E: Arsenal: a fan of throwing knives. Press E again: point-blank shot from the cannon in his
-- iron arm; the recoil throws Guts himself back.
-- R: Berserker Armor: black armor with a wolf helmet for a while: hits harder and faster and
-- can't be knocked down. Press R again: Frenzy, 8 sword strikes in a row.
-- When the armor comes off he pays for it with health.
-- Passive: the Brand: the less health he has, the harder he hits.
-- All numbers are in Shared/Balance.lua (Balance.Guts).

local Shared = script.Parent.Parent
local Config = require(Shared.Config)
local Anims = require(Shared.Anims)
local B = require(Shared.Balance).Guts
local S = Config.Sounds
local A, T, P = Anims.A, Anims.T, Anims.P
local Pose = Anims.Pose

local COLOR = Color3.fromRGB(205, 45, 55) -- crimson (the Brand, the armor's eyes)
local STEEL = Color3.fromRGB(96, 98, 108) -- the Dragon Slayer
local IRON = Color3.fromRGB(58, 58, 66) -- the iron arm
local ARMOR = Color3.fromRGB(30, 29, 35) -- Berserker Armor
local LEATHER = Color3.fromRGB(70, 46, 34)
local FIRE = Color3.fromRGB(255, 150, 60)
local HOT = Color3.fromRGB(255, 225, 140)
local FORM = "Berserker"

---------------------------------------------------------------------
-- Animations
---------------------------------------------------------------------
local anims = {}
-- the big sweep, right to left
local WIND = { Root = T(0, -0.25, 0.2, 0, -25), Waist = A(0, -45), Neck = A(0, 30), RightShoulder = A(60, -70), RightElbow = A(45), LeftShoulder = A(75, -80), LeftElbow = A(70), LeftHip = A(25), LeftKnee = A(-35), RightHip = A(-15), RightKnee = A(-20) }
local SWEEP_L = { Root = T(0, -0.35, -0.6, -6, 35), Waist = A(-8, 50), Neck = A(0, -20), RightShoulder = A(95, 60), RightElbow = A(10), LeftShoulder = A(85, 45), LeftElbow = A(25), LeftHip = A(30), LeftKnee = A(-30), RightHip = A(-20), RightKnee = A(-15) }
local SWEEP_R = { Root = T(0, -0.35, -0.5, -6, -35), Waist = A(-8, -50), Neck = A(0, 20), RightShoulder = A(95, -60), RightElbow = A(10), LeftShoulder = A(85, -75), LeftElbow = A(40), LeftHip = A(30), LeftKnee = A(-30), RightHip = A(-20), RightKnee = A(-15) }
anims.GutsSlash = {
	Duration = 0.62,
	FadeIn = 0.05,
	FadeOut = 0.15,
	Keys = {
		{ 0, Pose.GUARD_POSE },
		{ 0.13, WIND, "Out" },
		{ 0.23, SWEEP_L, "Out" },
		{ 0.38, P(SWEEP_L, { Root = T(0, -0.35, -0.7, -8, 50), Waist = A(-10, 70), RightShoulder = A(70, 85), LeftShoulder = A(60, 75) }) },
		{ 0.62, Pose.GUARD_POSE, "InOut" },
	},
}
-- sidearm throw of the knives
anims.GutsThrow = {
	Duration = 0.36,
	FadeIn = 0.04,
	FadeOut = 0.12,
	Keys = {
		{ 0, Pose.GUARD_POSE },
		{ 0.1, P(Pose.STANCE, { Waist = A(0, -30), RightShoulder = A(40, -40, 70), RightElbow = A(90), LeftShoulder = A(60, 30) }), "Out" },
		{ 0.18, P(Pose.STANCE, { Root = T(0, -0.1, -0.3), Waist = A(-6, 30), RightShoulder = A(85, 40), RightElbow = A(5), LeftShoulder = A(20, 0, -30) }), "Out" },
		{ 0.36, Pose.GUARD_POSE, "InOut" },
	},
}
-- the iron arm points forward and kicks back
anims.GutsCannon = {
	Duration = 0.55,
	FadeIn = 0.04,
	FadeOut = 0.15,
	Keys = {
		{ 0, Pose.GUARD_POSE },
		{ 0.08, P(Pose.STANCE, { Root = T(0, -0.3, 0), Waist = A(0, -25), LeftShoulder = A(90, 15), LeftElbow = A(0), RightShoulder = A(30, 0, 20), RightElbow = A(60) }), "Out" },
		{ 0.18, P(Pose.STANCE, { Root = T(0, -0.2, 0.6, 10), Waist = A(12, -15), Neck = A(15), LeftShoulder = A(130, 10), LeftElbow = A(15), RightShoulder = A(20, 0, 35), RightElbow = A(50) }), "Out" },
		{ 0.55, Pose.GUARD_POSE, "InOut" },
	},
}
-- puts the armor on: hunched, then a roar
anims.GutsArmor = {
	Duration = 0.75,
	FadeIn = 0.05,
	FadeOut = 0.2,
	Keys = {
		{ 0, Pose.GUARD_POSE },
		{ 0.2, P(Pose.STANCE, { Root = T(0, -0.6, 0, 12), Neck = A(-25), RightShoulder = A(30, 0, 60), LeftShoulder = A(30, 0, -60), RightElbow = A(85), LeftElbow = A(85) }), "Out" },
		{ 0.45, P(Pose.STANCE, { Root = T(0, -0.3, 0, -8), Waist = A(15), Neck = A(35), RightShoulder = A(10, 0, 100), LeftShoulder = A(10, 0, -100), RightElbow = A(30), LeftElbow = A(30) }), "Out" },
		{ 0.75, Pose.GUARD_POSE, "InOut" },
	},
}
-- Frenzy: 8 sweeps, one every 0.2 s
do
	local keys = { { 0, Pose.GUARD_POSE } }
	for i = 1, 8 do
		local t = i * 0.2
		table.insert(keys, { t - 0.09, if i % 2 == 1 then WIND else SWEEP_L, "Out" })
		table.insert(keys, { t, if i % 2 == 1 then SWEEP_L else SWEEP_R, "Out" })
	end
	table.insert(keys, { 1.9, Pose.GUARD_POSE, "InOut" })
	anims.GutsFrenzy = { Duration = 1.9, FadeIn = 0.04, FadeOut = 0.15, Keys = keys }
end

---------------------------------------------------------------------
-- The Dragon Slayer rides on his back. While he swings, every client moves it to his hand.
---------------------------------------------------------------------
local BACK = CFrame.new(0.55, 1.45, 0.72) * CFrame.Angles(0, 0, math.rad(150))
local HAND = CFrame.new(0, -0.3, 0) * CFrame.Angles(math.pi, 0, 0)
local gripToken: { [Instance]: number } = {}

local function holdSword(char: Model?, duration: number)
	local grip = char and char:FindFirstChild("SwordGrip", true)
	local hand = char and char:FindFirstChild("RightHand")
	local torso = char and char:FindFirstChild("UpperTorso")
	if not grip or not grip:IsA("Weld") or not hand or not torso then
		return
	end
	local token = (gripToken[grip] or 0) + 1
	gripToken[grip] = token
	grip.Part0 = hand :: BasePart
	grip.C0 = HAND
	task.delay(duration, function()
		if gripToken[grip] == token then
			gripToken[grip] = nil
			if grip.Parent then
				grip.Part0 = torso :: BasePart
				grip.C0 = BACK
			end
		end
	end)
end

local function buildSword(C: any, torso: BasePart, folder: Instance)
	-- everything hangs on the handle; the handle is welded to the back (the grip switch moves it)
	local handle = C.MakePart({ Name = "Handle", Size = Vector3.new(0.3, 1.5, 0.3), Color = LEATHER, Material = Enum.Material.Fabric })
	C.Weld(handle, torso, BACK)
	handle:FindFirstChildOfClass("Weld").Name = "SwordGrip"
	handle.Parent = folder
	local function piece(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?, class: string?)
		local p = C.MakePart({ Class = class, Name = name, Size = size, Color = color, Material = material or Enum.Material.Metal })
		C.Weld(p, handle, offset)
		p.Parent = folder
		return p
	end
	piece("Pommel", Vector3.new(0.45, 0.3, 0.45), CFrame.new(0, -0.85, 0), IRON)
	piece("Guard", Vector3.new(1.7, 0.28, 0.42), CFrame.new(0, 0.86, 0), IRON)
	piece("Blade", Vector3.new(1.15, 5.2, 0.26), CFrame.new(0, 3.6, 0), STEEL)
	piece("Edge", Vector3.new(0.08, 5.2, 0.28), CFrame.new(0.58, 3.6, 0), Color3.fromRGB(150, 152, 160))
	piece("Edge2", Vector3.new(0.08, 5.2, 0.28), CFrame.new(-0.58, 3.6, 0), Color3.fromRGB(150, 152, 160))
	piece("Tip", Vector3.new(0.26, 0.55, 1.15), CFrame.new(0, 6.47, 0) * CFrame.Angles(0, math.rad(90), 0), STEEL, nil, "WedgePart")
end

-- black armor with a wolf helmet and red eyes (server side, removed when the form ends)
local function buildArmor(C: any, char: Model)
	local folder = C.FormProps(char)
	local function plate(on: string, size: Vector3, offset: CFrame, color: Color3?, class: string?, material: Enum.Material?)
		local part = char:FindFirstChild(on) :: BasePart?
		if not part then
			return nil
		end
		local p = C.MakePart({ Class = class, Name = "Armor" .. on, Size = size, Color = color or ARMOR, Material = material or Enum.Material.Metal })
		C.Weld(p, part, offset)
		p.Parent = folder
		return p
	end
	-- helmet: a wolf's head with a snout, ears and glowing eyes
	plate("Head", Vector3.new(1.35, 1.3, 1.35), CFrame.new(0, 0.05, 0))
	plate("Head", Vector3.new(0.8, 0.55, 0.7), CFrame.new(0, -0.22, -0.85))
	plate("Head", Vector3.new(0.3, 0.6, 0.5), CFrame.new(0.42, 0.85, 0.1), nil, "WedgePart")
	plate("Head", Vector3.new(0.3, 0.6, 0.5), CFrame.new(-0.42, 0.85, 0.1), nil, "WedgePart")
	plate("Head", Vector3.new(0.26, 0.09, 0.05), CFrame.new(0.27, 0.1, -0.69), COLOR, nil, Enum.Material.Neon)
	plate("Head", Vector3.new(0.26, 0.09, 0.05), CFrame.new(-0.27, 0.1, -0.69), COLOR, nil, Enum.Material.Neon)
	-- body, shoulders, arms and legs
	plate("UpperTorso", Vector3.new(2.15, 1.75, 1.25), CFrame.new(0, 0.05, 0))
	plate("LowerTorso", Vector3.new(2.1, 0.55, 1.2), CFrame.new(0, 0, 0))
	for _, side in { "Right", "Left" } do
		local x = if side == "Right" then 0.15 else -0.15
		plate(side .. "UpperArm", Vector3.new(1.3, 0.75, 1.3), CFrame.new(x, 0.38, 0))
		plate(side .. "UpperArm", Vector3.new(0.35, 0.6, 0.9), CFrame.new(x * 3, 0.85, 0) * CFrame.Angles(0, math.rad(90), 0), nil, "WedgePart")
		plate(side .. "LowerArm", Vector3.new(1.12, 1.05, 1.12), CFrame.new(0, 0, 0))
		plate(side .. "LowerLeg", Vector3.new(1.1, 1.2, 1.1), CFrame.new(0, 0.05, 0))
		plate(side .. "UpperLeg", Vector3.new(1.1, 0.9, 1.1), CFrame.new(0, 0.1, 0))
	end
	-- dark red haze rising off him
	local torso = char:FindFirstChild("UpperTorso") :: BasePart?
	if torso then
		local haze = Instance.new("ParticleEmitter")
		haze.Texture = "rbxasset://textures/particles/smoke_main.dds"
		haze.Color = ColorSequence.new(Color3.fromRGB(120, 20, 30), Color3.fromRGB(20, 10, 14))
		haze.Size = NumberSequence.new(1.6, 3.4)
		haze.Transparency = NumberSequence.new(0.55, 1)
		haze.Lifetime = NumberRange.new(0.6, 1.1)
		haze.Speed = NumberRange.new(2, 4)
		haze.Acceleration = Vector3.new(0, 4, 0)
		haze.Rate = 18
		haze.Parent = folder:FindFirstChild("ArmorUpperTorso") or torso
		local light = Instance.new("PointLight")
		light.Color = COLOR
		light.Range = 9
		light.Brightness = 1.4
		light.Parent = folder:FindFirstChild("ArmorUpperTorso") or torso
	end
end

-- hits in a box in front of Guts
local function sweep(ctx: any, reach: number, size: Vector3): { Humanoid }
	local cf = CFrame.lookAt(ctx.Root.Position, ctx.Root.Position + ctx.Aim) * CFrame.new(0, 0, -reach)
	return ctx.Combat.HitBox(cf, size, ctx.Character)
end

---------------------------------------------------------------------
return {
	Id = "Guts",
	Name = "Guts",
	Order = 3,
	New = true,
	Color = COLOR,
	Color2 = STEEL,
	Aura = "Embers",
	Description = "The Black Swordsman: a sword the size of a man, an iron arm with a cannon, and armor that eats him alive.",
	Anims = anims,

	-- the Dragon Slayer on his back, and the iron left arm
	Props = function(char: Model, folder: Instance, C: any)
		local torso = char:WaitForChild("UpperTorso", 5) :: BasePart?
		if torso then
			buildSword(C, torso, folder)
		end
		local arm = char:FindFirstChild("LeftLowerArm") :: BasePart?
		local hand = char:FindFirstChild("LeftHand") :: BasePart?
		if arm then
			local sleeve = C.MakePart({ Name = "IronArm", Size = Vector3.new(1.05, 1.15, 1.05), Color = IRON, Material = Enum.Material.Metal })
			C.Weld(sleeve, arm, CFrame.new(0, 0, 0))
			sleeve.Parent = folder
		end
		if hand then
			local fist = C.MakePart({ Name = "IronHand", Size = Vector3.new(0.85, 0.75, 0.85), Color = IRON, Material = Enum.Material.Metal })
			C.Weld(fist, hand, CFrame.new(0, 0, 0))
			fist.Parent = folder
		end
	end,

	-- LMB: the Dragon Slayer (damage, size and speed are in Balance.lua)
	M1 = {
		Name = "Dragon Slayer",
		Slash = true, -- weapon hits use the slash burst
		Anim = "GutsSlash",
		Color = COLOR,
		-- the swing cuts any projectile flying through it
		OnSwing = function(char: Model, cf: CFrame, box: Vector3, _index: number, C: any)
			if C.DestroyProjectilesNear(cf.Position, math.max(box.X, box.Z) * 0.6, char) > 0 then
				C.FX("Hero", { Hero = "Guts", Fx = "Deflect", Pos = cf.Position })
			end
		end,
	},

	Passive = {
		Name = "The Brand",
		Description = "The less health he has, the harder he hits (up to +50% when almost dead)",
		DamageMult = function(char: Model, _C: any): number
			local hum = char:FindFirstChildOfClass("Humanoid")
			if not hum or hum.MaxHealth <= 0 then
				return 1
			end
			local missing = 1 - math.clamp(hum.Health / hum.MaxHealth, 0, 1)
			return 1 + B.Passive.MaxBonus * missing
		end,
	},

	E = {
		Name = "Arsenal",
		Icon = "🗡",
		Cooldown = B.E.Cooldown,
		Anim = "GutsThrow",
		Lock = 0.3,
		Description = "A fan of throwing knives. Press E again: point-blank arm cannon that throws Guts back",
		Run = function(ctx)
			local C = ctx.Combat
			task.wait(0.15)
			if not ctx.CanContinue() then
				return
			end
			local origin = ctx.Root.Position + ctx.Aim * 2 + Vector3.new(0, 1, 0)
			for _, deg in { -11, 0, 11 } do
				local dir = CFrame.fromAxisAngle(Vector3.yAxis, math.rad(deg)):VectorToWorldSpace(ctx.Aim)
				C.Projectile(ctx, {
					Visual = "Knife",
					Origin = origin,
					Direction = dir,
					Speed = 150,
					Range = 60,
					Radius = 1.3,
					OnHit = function(hum: Humanoid)
						C.Damage(ctx.Player, hum, B.E.Knife, { Stun = 0.3, StunSpeed = 6, Color = STEEL })
					end,
				})
			end
		end,
		Recast = {
			Name = "Arm Cannon",
			Window = B.E.Window,
			Lock = 0.5,
			Anim = "GutsCannon",
			Run = function(ctx)
				local C = ctx.Combat
				task.wait(0.1)
				if not ctx.CanContinue() then
					return
				end
				local muzzle = ctx.Root.Position + ctx.Aim * 2.6 + Vector3.new(0, 0.9, 0)
				C.HeroFX(ctx, "Cannon", { Pos = muzzle, Dir = ctx.Aim })
				for _, hum in sweep(ctx, 5, Vector3.new(9, 7, 10)) do
					C.Damage(ctx.Player, hum, B.E.Cannon, {
						Knockback = ctx.Aim * 95 + Vector3.new(0, 30, 0),
						KnockTime = 0.2,
						Stun = 0.9,
						StunSpeed = 0,
						Heavy = true,
						Color = FIRE,
					})
				end
				-- the recoil throws Guts himself back
				C.Knockback(ctx.Root, -ctx.Aim * 70 + Vector3.new(0, 16, 0), 0.18)
			end,
		},
	},

	R = {
		Name = "Berserker Armor",
		Icon = "🐺",
		Cooldown = B.R.Cooldown,
		Anim = "GutsArmor",
		Lock = 0.7,
		Ultimate = true,
		Description = "Black armor: hits harder and faster, can't be knocked down. Press R again for an 8-hit Frenzy. Costs health when it ends",
		Run = function(ctx)
			local C = ctx.Combat
			local char = ctx.Character
			local hum = ctx.Humanoid
			C.HeroFX(ctx, "ArmorOn", { Char = char })
			task.wait(0.3)
			if not ctx.CanContinue() then
				return
			end
			ctx.Form(FORM, B.R.Time, {
				Armor = true,
				Damage = B.R.Damage,
				M1Speed = B.R.M1Speed,
				Speed = 20,
				-- the price of the armor
				OnEnd = function()
					if hum.Health > 0 and char.Parent then
						hum.Health = math.max(1, hum.Health - hum.MaxHealth * B.R.Price)
						C.FX("Hero", { Hero = "Guts", Fx = "ArmorOff", Char = char })
					end
				end,
			})
			buildArmor(C, char)
		end,
		Recast = {
			Name = "Frenzy",
			Window = B.R.Time,
			Lock = 1.75,
			Anim = "GutsFrenzy",
			Run = function(ctx)
				local C = ctx.Combat
				local form = C.GetForm(ctx.Character)
				if not form or form.Name ~= FORM then
					return
				end
				for i = 1, 8 do
					task.wait(if i == 1 then 0.05 else 0.2)
					if not ctx.Character.Parent or ctx.Humanoid.Health <= 0 then
						return
					end
					C.HeroFX(ctx, "FrenzySlash", { Char = ctx.Character, Index = i })
					local last = i == 8
					for _, hum in sweep(ctx, 5.5, Vector3.new(11, 7, 12)) do
						if last then
							C.Damage(ctx.Player, hum, B.R.Final, {
								Knockback = ctx.Aim * 90 + Vector3.new(0, 32, 0),
								KnockTime = 0.2,
								Stun = 1,
								StunSpeed = 0,
								Heavy = true,
								Color = COLOR,
							})
						else
							C.Damage(ctx.Player, hum, B.R.Hit, { Stun = 0.35, StunSpeed = 0, Color = COLOR })
						end
					end
				end
			end,
		},
	},

	-- Visuals (on every client)
	FX = {
		-- the big sweep: the sword jumps into his hand for a moment
		M1 = function(fx, d)
			local char = d.Char :: Model?
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then
				return
			end
			local speed = char:GetAttribute("Mod_M1Speed") or 1
			holdSword(char, 1.3 / speed)
			fx.Sound(S.Swing, root, 0.9, 0.55)
			task.delay(0.12 / speed, function()
				if root.Parent then
					fx.Slash(root.CFrame * CFrame.new(0, 0.3, -1.6) * CFrame.Angles(0, 0, math.rad(-8)), 7, Color3.fromRGB(235, 235, 245), 0.3, 210, 1.3, -1)
					fx.Emit(root.Position + root.CFrame.LookVector * 5, "Spark", 6, { Color = ColorSequence.new(HOT, Color3.new(1, 1, 1)), Scale = 0.6 })
				end
			end)
		end,

		-- a projectile cut in half by the sword
		Deflect = function(fx, d)
			local pos = d.Pos :: Vector3
			fx.Emit(pos, "Spark", 18, { Color = ColorSequence.new(HOT, Color3.new(1, 1, 1)), Scale = 0.9 })
			fx.Sound(S.IceBreak, pos, 0.6, 1.3)
		end,

		-- a throwing knife
		KnifeProj = function(fx, d)
			fx.Sound(S.Swing2, d.Origin, 0.4, 1.4)
			local knife = fx.Part({
				Size = Vector3.new(0.14, 0.14, 1.5),
				CFrame = CFrame.lookAt(d.Origin, d.Origin + d.Dir),
				Color = Color3.fromRGB(200, 202, 210),
				Material = Enum.Material.Metal,
			})
			fx.Attach(knife, "Spark", { Rate = 25, Color = ColorSequence.new(Color3.new(1, 1, 1)), Scale = 0.3 })
			return knife
		end,
		KnifeEnd = function(fx, d)
			if d.Hit then
				fx.Emit(d.Pos, "Spark", 8, { Color = ColorSequence.new(Color3.new(1, 1, 1), STEEL), Scale = 0.6 })
				fx.Sound(S.Punch, d.Pos, 0.4, 1.4)
			end
		end,

		-- the arm cannon: a cone of fire and smoke forward
		Cannon = function(fx, d)
			local pos = d.Pos :: Vector3
			local dir = d.Dir :: Vector3
			fx.Explosion(pos + dir * 3, FIRE, HOT, 9)
			fx.Puff(pos + dir * 1.5, 1.3)
			local nozzle = fx.Part({ Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1, CFrame = CFrame.lookAt(pos, pos + dir) * CFrame.Angles(math.rad(-90), 0, 0) })
			game:GetService("Debris"):AddItem(nozzle, 1.5)
			fx.Emit(nozzle, "Fire", 34, { SpreadAngle = Vector2.new(16, 16), Speed = NumberRange.new(45, 75), Lifetime = NumberRange.new(0.25, 0.45), Drag = 4 })
			fx.Emit(nozzle, "Smoke", 14, { SpreadAngle = Vector2.new(22, 22), Speed = NumberRange.new(20, 34), Drag = 5 })
			fx.Light(pos, FIRE, 26, 5, 0.3)
			fx.Sound(S.Explosion, pos, 1, 1.15)
			fx.Shake(0.85, 0.3, pos)
		end,

		-- putting the armor on
		ArmorOn = function(fx, d)
			local char = d.Char :: Model?
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then
				return
			end
			local pos = root.Position
			fx.Emit(pos, "Smoke", 30, { Color = ColorSequence.new(Color3.fromRGB(110, 18, 28), Color3.fromRGB(14, 10, 12)), Scale = 1.4 })
			fx.Ring(pos - Vector3.new(0, 2.8, 0), 2, 18, COLOR, 0.5, 1.5, 0.6)
			fx.Rocks(pos - Vector3.new(0, 3, 0), 7, 10)
			fx.Light(pos, COLOR, 24, 4, 0.6)
			fx.Sound(S.Thunder, pos, 0.7, 0.55)
			fx.Sound(S.PunchHeavy, pos, 1, 0.5)
			fx.Shake(0.8, 0.45, pos)
			fx.BigText("BERSERK", COLOR, 0.9)
		end,
		ArmorOff = function(fx, d)
			local char = d.Char :: Model?
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				fx.Emit(root.Position, "Smoke", 18, { Color = ColorSequence.new(Color3.fromRGB(60, 14, 20), Color3.fromRGB(20, 16, 18)) })
				fx.Sound(S.PunchHeavy, root, 0.6, 0.7)
			end
		end,

		-- Frenzy: red sweeps, left and right
		FrenzySlash = function(fx, d)
			local char = d.Char :: Model?
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then
				return
			end
			local i = d.Index or 1
			holdSword(char, 1.2)
			local tilt = if i % 2 == 1 then -10 else 10
			fx.Slash(root.CFrame * CFrame.new(0, 0.3, -1.6) * CFrame.Angles(0, 0, math.rad(tilt)), 7, Color3.fromRGB(255, 70, 80), 0.22, 200, 1.2, if i % 2 == 1 then -1 else 1)
			fx.Sound(S.Swing, root, 0.7, 0.65 + i * 0.04)
			if i == 8 then
				fx.Shake(0.6, 0.25, root.Position)
				fx.Emit(root.Position + root.CFrame.LookVector * 5, "Spark", 20, { Color = ColorSequence.new(HOT, COLOR), Scale = 1.1 })
			end
		end,
	},
}
