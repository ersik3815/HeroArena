-- HERO: Denji (Chainsaw Man)
-- LMB: chainsaw hit. E: chainsaw on a chain (press E again to fly to the enemy). R: Meat Grinder grab.
-- Passive Pochita's Cord: hits heal him, and once per life he doesn't die: he pulls the cord and gets back up.
--
-- How a hero is built:
--   Props: saws on the arms and head (everyone sees them).
--   M1: the look of the LMB hit.  E / R: abilities (Run runs on the server).
--   Recast: second press of an ability.  Passive: passive.
--   Anims: the hero's own animations.  FX: how everything looks (runs on every client).

local Shared = script.Parent.Parent
local Config = require(Shared.Config)
local Anims = require(Shared.Anims)
local S = Config.Sounds
local B = require(Shared.Balance).Denji -- the hero's numbers (damage, cooldowns)
local A, T, P = Anims.A, Anims.T, Anims.P
local Pose = Anims.Pose

local COLOR = Color3.fromRGB(255, 112, 36) -- orange, like Pochita
local BLOOD = Color3.fromRGB(225, 34, 46)
local STEEL = Color3.fromRGB(198, 200, 210)
local DARK = Color3.fromRGB(36, 36, 42)

---------------------------------------------------------------------
-- Animations (the saws stick out along the arms, so the arm direction = the saw direction)
---------------------------------------------------------------------
local GUARD = P(Pose.STANCE, {
	RightShoulder = A(60, -10, 12),
	RightElbow = A(70),
	LeftShoulder = A(60, 10, -12),
	LeftElbow = A(70),
	Waist = A(-6),
	Neck = A(-4),
})

local function swing(wind, hit, duration: number?)
	local d = duration or 0.36
	return {
		Duration = d,
		FadeIn = 0.04,
		FadeOut = 0.12,
		Keys = {
			{ 0, GUARD },
			{ d * 0.16, wind, "Out" },
			{ d * 0.36, hit, "Out" },
			{ d * 0.6, hit },
			{ d, GUARD, "InOut" },
		},
	}
end

local anims = {}
-- right saw from upper right to lower left
anims.DenjiSaw1 = swing(
	P(Pose.STANCE, {
		RightShoulder = A(150, -45),
		RightElbow = A(35),
		LeftShoulder = A(50, 10, -14),
		LeftElbow = A(80),
		Waist = A(4, -28),
		Neck = A(0, 20),
	}),
	P(Pose.LUNGE_L, {
		RightShoulder = A(55, 50),
		RightElbow = A(8),
		LeftShoulder = A(40, 0, -30),
		LeftElbow = A(70),
		Waist = A(-10, 34),
		Neck = A(0, -24),
	})
)
-- left saw, mirrored
anims.DenjiSaw2 = swing(
	P(Pose.STANCE, {
		LeftShoulder = A(150, 45),
		LeftElbow = A(35),
		RightShoulder = A(50, -10, 14),
		RightElbow = A(80),
		Waist = A(4, 28),
		Neck = A(0, -20),
	}),
	P(Pose.LUNGE_R, {
		LeftShoulder = A(55, -50),
		LeftElbow = A(8),
		RightShoulder = A(40, 0, 30),
		RightElbow = A(70),
		Waist = A(-10, -34),
		Neck = A(0, 24),
	})
)
-- both saws crossing in an X
anims.DenjiSaw3 = swing(
	P(Pose.STANCE, {
		RightShoulder = A(145, -35),
		LeftShoulder = A(145, 35),
		RightElbow = A(30),
		LeftElbow = A(30),
		Waist = A(10),
		Neck = A(12),
	}),
	P(Pose.CROUCH, {
		RightShoulder = A(75, 42),
		LeftShoulder = A(75, -42),
		RightElbow = A(5),
		LeftElbow = A(5),
		Waist = A(-16),
		Neck = A(-10),
	})
)
-- finisher: both saws downward
anims.DenjiSaw4 = swing(
	P(Pose.STANCE, {
		RightShoulder = A(178, -8),
		LeftShoulder = A(178, 8),
		RightElbow = A(20),
		LeftElbow = A(20),
		Waist = A(14),
		Neck = A(18),
		Root = T(0, 0.15, 0.2),
	}),
	P(Pose.LUNGE_L, {
		RightShoulder = A(40, 8),
		LeftShoulder = A(40, -8),
		RightElbow = A(0),
		LeftElbow = A(0),
		Waist = A(-28),
		Neck = A(-16),
		Root = T(0, -0.55, -0.8, -12),
	}),
	0.46
)
-- throwing the saw on a chain
anims.DenjiChainThrow = {
	Duration = 0.45,
	FadeIn = 0.04,
	FadeOut = 0.15,
	Keys = {
		{ 0, GUARD },
		{ 0.08, P(Pose.STANCE, { RightShoulder = A(110, -75), RightElbow = A(40), Waist = A(0, -35), Neck = A(0, 25) }), "Out" },
		{ 0.18, P(Pose.LUNGE_L, { RightShoulder = A(95, 10), RightElbow = A(0), LeftShoulder = A(30, 0, -35), Waist = A(-6, 30), Neck = A(0, -20) }), "Out" },
		{ 0.3, P(Pose.LUNGE_L, { RightShoulder = A(92, 6), RightElbow = A(0), LeftShoulder = A(30, 0, -35), Waist = A(-6, 26) }) },
		{ 0.45, GUARD, "InOut" },
	},
}
-- flying along the chain / dashing forward with the saws
anims.DenjiChainDash = {
	Duration = 0.4,
	FadeIn = 0.05,
	FadeOut = 0.15,
	Keys = {
		{ 0, GUARD },
		{ 0.08, {
			Root = T(0, 0, -0.3, -38),
			RightShoulder = A(165, -10),
			LeftShoulder = A(165, 10),
			RightElbow = A(0),
			LeftElbow = A(0),
			RightHip = A(-30),
			LeftHip = A(-10),
			RightKnee = A(-60),
			LeftKnee = A(-30),
			Neck = A(30),
		}, "Out" },
		{ 0.3, {
			Root = T(0, 0, -0.3, -38),
			RightShoulder = A(165, -10),
			LeftShoulder = A(165, 10),
			RightHip = A(-30),
			LeftHip = A(-10),
			RightKnee = A(-60),
			LeftKnee = A(-30),
			Neck = A(30),
		} },
		{ 0.4, GUARD, "InOut" },
	},
}
-- uppercut with the saw from below
anims.DenjiUpper = swing(
	P(Pose.CROUCH, { RightShoulder = A(-35, -10), RightElbow = A(20), Waist = A(-12, -20) }),
	P(Pose.STANCE, { RightShoulder = A(172, 5), RightElbow = A(5), Waist = A(12, 15), Neck = A(20), Root = T(0, 0.35, -0.3) }),
	0.42
)
-- engine roar before the ultimate
local REV = P(Pose.STANCE, {
	RightShoulder = A(160, -10, 25),
	LeftShoulder = A(160, 10, -25),
	RightElbow = A(25),
	LeftElbow = A(25),
	Waist = A(12),
	Neck = A(28),
	Root = T(0, -0.15, 0),
})
anims.DenjiRev = {
	Duration = 0.6,
	FadeIn = 0.06,
	FadeOut = 0.15,
	Keys = {
		{ 0, GUARD },
		{ 0.12, REV, "Out" },
		{ 0.2, P(REV, { Root = T(0.06, -0.18, 0) }) },
		{ 0.28, P(REV, { Root = T(-0.06, -0.12, 0) }) },
		{ 0.36, REV },
		{ 0.6, GUARD, "InOut" },
	},
}
-- spinning saws (if the ultimate missed)
local SPIN_ARMS = { RightShoulder = A(0, 0, 95), LeftShoulder = A(0, 0, -95), RightElbow = A(0), LeftElbow = A(0) }
anims.DenjiSpin = {
	Duration = 0.5,
	FadeIn = 0.04,
	FadeOut = 0.12,
	Keys = {
		{ 0, P(Pose.CROUCH, SPIN_ARMS) },
		{ 0.1, P(Pose.CROUCH, SPIN_ARMS, { Root = T(0, -0.3, 0, 0, 120) }) },
		{ 0.2, P(Pose.CROUCH, SPIN_ARMS, { Root = T(0, -0.3, 0, 0, 240) }) },
		{ 0.3, P(Pose.CROUCH, SPIN_ARMS, { Root = T(0, -0.3, 0, 0, 359) }) },
		{ 0.5, GUARD, "InOut" },
	},
}
-- pulls the cord on his chest and gets up
anims.DenjiCord = {
	Duration = 1.0,
	FadeIn = 0.05,
	FadeOut = 0.2,
	Keys = {
		{ 0, P(Pose.CROUCH, { Waist = A(-28), Neck = A(-22), RightShoulder = A(10, 0, 10), LeftShoulder = A(10, 0, -10) }) },
		{ 0.22, P(Pose.CROUCH, { Waist = A(-24), Neck = A(-15), LeftShoulder = A(65, 55), LeftElbow = A(105), RightShoulder = A(10, 0, 10) }), "Out" },
		{ 0.36, P(Pose.CROUCH, { Waist = A(-10), Neck = A(10), LeftShoulder = A(35, -35, -75), LeftElbow = A(15), RightShoulder = A(20, 0, 25) }), "Out" },
		{ 0.6, P(Pose.STANCE, REV), "Out" },
		{ 0.8, REV },
		{ 1.0, GUARD, "InOut" },
	},
}

---------------------------------------------------------------------
-- A saw on a part (hand or head). The saw axis is the part's Y; the far end is on the minus side.
---------------------------------------------------------------------
local function saw(C: any, folder: Instance, to: BasePart, offset: CFrame, length: number)
	-- shiny blade
	local bar = C.MakePart({ Name = "SawBar", Size = Vector3.new(0.18, length, 0.66), Color = STEEL, Material = Enum.Material.Metal, Reflectance = 0.15 })
	C.Weld(bar, to, offset)
	bar.Parent = folder
	-- chain on the edges and teeth
	for _, z in { -0.36, 0.36 } do
		local edge = C.MakePart({ Name = "SawChain", Size = Vector3.new(0.2, length + 0.06, 0.08), Color = DARK, Material = Enum.Material.Metal })
		C.Weld(edge, to, offset * CFrame.new(0, 0, z))
		edge.Parent = folder
		for k = 1, 6 do
			local y = length / 2 - length * (k - 0.5) / 6
			local tooth = C.MakePart({
				Name = "SawTooth",
				Class = "WedgePart",
				Size = Vector3.new(0.14, 0.2, 0.16),
				Color = DARK,
				Material = Enum.Material.Metal,
			})
			-- a small wedge sticking out of the edge
			local outward = if z > 0 then CFrame.new(0, 0, 0.12) else CFrame.new(0, 0, -0.12) * CFrame.Angles(0, math.pi, 0)
			C.Weld(tooth, to, offset * CFrame.new(0, y, z) * outward)
			tooth.Parent = folder
		end
	end
	local tip = C.MakePart({
		Name = "SawTip",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.2, 0.8, 0.8),
		Color = DARK,
		Material = Enum.Material.Metal,
	})
	C.Weld(tip, to, offset * CFrame.new(0, -length / 2, 0))
	tip.Parent = folder
end

---------------------------------------------------------------------
-- Chain between Denji's hand and the target (redrawn every frame)
---------------------------------------------------------------------
local function chainLine(fx: any, from: BasePart, toPos: () -> Vector3?, duration: number)
	local links = {}
	for i = 1, 14 do
		links[i] = fx.Part({
			Size = Vector3.new(0.16, 0.34, 0.55),
			Color = Color3.fromRGB(80, 80, 90),
			Material = Enum.Material.Metal,
			Transparency = 1,
		})
	end
	fx.Animate(duration, function()
		local b = toPos()
		if not b or not from.Parent then
			for _, l in links do
				l.Transparency = 1
			end
			return
		end
		local a = from.Position
		local dir = b - a
		local len = dir.Magnitude
		if len < 0.1 then
			return
		end
		local cf = CFrame.lookAt(a, b)
		for i, l in links do
			local t = (i - 0.5) / #links
			l.Transparency = 0
			l.CFrame = cf * CFrame.new(0, 0, -len * t) * CFrame.Angles(0, 0, if i % 2 == 0 then math.rad(90) else 0)
		end
	end, function()
		for _, l in links do
			l:Destroy()
		end
	end)
end

local function sparks(fx: any, pos: Vector3, count: number)
	fx.Emit(pos, "Spark", count, { Color = ColorSequence.new(Color3.fromRGB(255, 236, 150), COLOR), Scale = 1.1 })
end

---------------------------------------------------------------------
return {
	Id = "Denji",
	Name = "Denji",
	Order = 1,
	New = true,
	Color = COLOR,
	Color2 = BLOOD,
	Aura = "Spark",
	Description = "Chainsaw Man: saws nonstop, heals from his hits and doesn't die on the first try.",
	Anims = anims,

	-- saws from the arms and the forehead, the starter cord on the chest
	Props = function(char: Model, folder: Instance, C: any)
		local rh = char:WaitForChild("RightHand", 5) :: BasePart?
		local lh = char:WaitForChild("LeftHand", 5) :: BasePart?
		local head = char:WaitForChild("Head", 5) :: BasePart?
		local torso = char:WaitForChild("UpperTorso", 5) :: BasePart?
		for _, hand in { rh, lh } do
			if hand then
				saw(C, folder, hand, CFrame.new(0, -1.35, 0), 2.4)
				local motor = C.MakePart({ Name = "SawMotor", Size = Vector3.new(0.56, 0.42, 0.66), Color = COLOR, Material = Enum.Material.SmoothPlastic })
				C.Weld(motor, hand, CFrame.new(0, 0.12, 0))
				motor.Parent = folder
			end
		end
		if head then
			-- the saw grows from the forehead forward and up (50 degrees) so the face stays visible
			saw(C, folder, head, CFrame.new(0, 1.05, -1.05) * CFrame.Angles(math.rad(140), 0, 0), 1.7)
		end
		if torso then
			local cord = C.MakePart({ Name = "Cord", Size = Vector3.new(0.06, 0.4, 0.06), Color = DARK })
			C.Weld(cord, torso, CFrame.new(0, -0.1, -0.62))
			cord.Parent = folder
			local handle = C.MakePart({ Name = "CordHandle", Size = Vector3.new(0.62, 0.14, 0.16), Color = COLOR, Material = Enum.Material.SmoothPlastic })
			C.Weld(handle, torso, CFrame.new(0, -0.34, -0.64))
			handle.Parent = folder
		end
	end,

	-- LMB: both saws crossing in an X (damage and cooldown are in Balance.lua)
	M1 = {
		Name = "Saws",
		Slash = true, -- weapon hits use the slash burst
		Anim = "DenjiSaw3",
		Color = COLOR,
	},

	Passive = {
		Name = "Pochita's Cord",
		Description = "Heal on hit. Survive one lethal hit per life.",
		Lifesteal = B.Passive.Lifesteal,
		OnLethal = function(char: Model, hum: Humanoid, C: any): boolean
			if char:GetAttribute("CordUsed") then
				return false
			end
			char:SetAttribute("CordUsed", true)
			local ff = Instance.new("ForceField")
			ff.Visible = false
			ff.Parent = char
			game:GetService("Debris"):AddItem(ff, 1.3)
			C.Stun(hum, 0.9, 0)
			C.PlayAnim(char, "DenjiCord")
			C.FX("Hero", { Hero = "Denji", Fx = "Cord", Char = char })
			task.delay(0.45, function()
				if hum.Health > 0 then
					hum.Health = math.max(hum.Health, hum.MaxHealth * B.Passive.ReviveHealth)
				end
			end)
			C.SetForm(char, "Engine Rage", 6, { Damage = 1.2, Speed = 22, M1Speed = 1.25 })
			return true
		end,
	},

	E = {
		Name = "Chain",
		Icon = "⛓",
		Cooldown = B.E.Cooldown,
		Anim = "DenjiChainThrow",
		Lock = 0.35,
		Description = "Pull a target in and launch them. Press E again to dash in and slam them.",
		Run = function(ctx)
			local C = ctx.Combat
			task.wait(0.12)
			if not ctx.CanContinue() then
				return
			end
			C.Projectile(ctx, {
				Visual = "Chain",
				Origin = ctx.Root.Position + ctx.Aim * 2.5 + Vector3.new(0, 0.6, 0),
				Direction = ctx.Aim,
				Speed = 150,
				Range = 65,
				Radius = 2.2,
				OnHit = function(hum: Humanoid)
					local vChar = hum.Parent :: Model
					local vRoot = vChar and vChar:FindFirstChild("HumanoidRootPart") :: BasePart?
					if not ctx.CanContinue() or not C.Damage(ctx.Player, hum, B.E.Hit, { Stun = 1.1, StunSpeed = 0, Color = COLOR }) then
						return
					end
					if not vRoot or not ctx.Root.Parent then
						return
					end
					-- pull them in: they arrive in ~0.25 s and stop in front of Denji
					C.HeroFX(ctx, "ChainPull", { Char = ctx.Character, Target = vChar, Time = 0.3 })
					local toMe = ctx.Root.Position - vRoot.Position
					local speed = math.clamp((toMe.Magnitude - 4) / 0.25, 20, 170)
					C.Knockback(vRoot, toMe.Unit * speed + Vector3.new(0, 6, 0), 0.25)
					task.wait(0.27)
					if not ctx.CanContinue() or hum.Health <= 0 then
						return
					end
					-- and launch them with the saw
					C.PlayAnim(ctx.Character, "DenjiUpper")
					task.wait(0.12)
					if not ctx.CanContinue() or not vRoot.Parent then
						return
					end
					C.HeroFX(ctx, "SawSparks", { Pos = vRoot.Position })
					C.Damage(ctx.Player, hum, B.E.Uppercut, {
						Knockback = Vector3.new(0, 54, 0) + ctx.Aim * 6,
						KnockTime = 0.2,
						Stun = 1.1,
						StunSpeed = 0,
						Heavy = true,
						Color = COLOR,
					})
					ctx.OpenRecast(2.5, hum)
				end,
			})
		end,
		Recast = {
			Name = "Ride the Chain!",
			Manual = true,
			Window = 2.5,
			Lock = 0.45,
			Anim = "DenjiChainDash",
			Run = function(ctx)
				local C = ctx.Combat
				local hum = ctx.Data :: Humanoid?
				local vChar = hum and hum.Parent :: Model?
				local vRoot = vChar and vChar:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not hum or not vRoot or hum.Health <= 0 then
					return
				end
				C.HeroFX(ctx, "ChainPull", { Char = ctx.Character, Target = vChar, Time = 0.3 })
				C.HeroFX(ctx, "Rev", { Char = ctx.Character, Quiet = true })
				-- fly along the chain straight at the enemy and brake next to them
				local contact = C.Dash(ctx, { Target = vRoot, Speed = 120, Time = 0.45, Stop = 4 })
				if contact ~= hum or not ctx.CanContinue() or hum.Health <= 0 then
					return
				end
				C.PlayAnim(ctx.Character, "DenjiSaw4", nil, 1.4)
				task.wait(0.12)
				if not ctx.CanContinue() or not vRoot.Parent or (vRoot.Position - ctx.Root.Position).Magnitude > B.E.RecastRange then
					return
				end
				C.HeroFX(ctx, "SawSparks", { Pos = vRoot.Position })
				local away = (vRoot.Position - ctx.Root.Position) * Vector3.new(1, 0, 1)
				away = if away.Magnitude > 0.1 then away.Unit else ctx.Aim
				-- slam them into the ground
				C.Damage(ctx.Player, hum, B.E.Recast, {
					Knockback = away * 40 + Vector3.new(0, -70, 0),
					KnockTime = 0.22,
					Stun = 1,
					StunSpeed = 0,
					Heavy = true,
					Color = BLOOD,
				})
			end,
		},
	},

	R = {
		Name = "Meat Grinder",
		Icon = "🪚",
		Cooldown = B.R.Cooldown,
		Anim = "DenjiRev",
		Lock = 0.7,
		Ultimate = true,
		Description = "Dash forward and grab an enemy. Spin to hit nearby targets on a miss.",
		Run = function(ctx)
			local C = ctx.Combat
			C.HeroFX(ctx, "Rev", { Char = ctx.Character })
			C.Root(ctx.Humanoid, 0.32)
			task.wait(0.32)
			if not ctx.CanContinue() then
				return
			end
			-- dash forward with the saws: brakes as soon as an enemy is right in front
			C.PlayAnim(ctx.Character, "DenjiChainDash")
			local target = C.Dash(ctx, { Speed = 90, Time = 0.24, Reach = 5.5 })
			if not ctx.CanContinue() then
				return
			end
			target = target or ctx.TargetInFront(7, 10)
			local g = target and ctx.Grab(target, 2.2, nil, { Distance = 12, Height = 2.5 })
			if not target or not g then
				-- missed: spin with the saws
				C.PlayAnim(ctx.Character, "DenjiSpin")
				C.HeroFX(ctx, "Spin", { Char = ctx.Character })
				for _, hum in C.HitRadius(ctx.Root.Position, 10, ctx.Character) do
					C.Damage(ctx.Player, hum, B.R.Miss, {
						Knockback = C.Away(ctx.Root.Position, hum, ctx.Aim) * 60 + Vector3.new(0, 25, 0),
						Stun = 0.7,
						StunSpeed = 0,
						Heavy = true,
						Color = COLOR,
					})
				end
				return
			end
			local victim = target :: Humanoid
			local vRoot = g.VictimChar:FindFirstChild("HumanoidRootPart") :: BasePart
			C.HeroFX(ctx, "Grind", { Char = ctx.Character, Time = 1.6 })
			for i = 1, B.R.Ticks do
				if not g.Active or victim.Health <= 0 or not ctx.Character.Parent then
					break
				end
				C.PlayAnim(ctx.Character, if i % 2 == 1 then "DenjiSaw1" else "DenjiSaw2", nil, 1.8)
				task.wait(0.09)
				if not g.Active or not ctx.CanContinue() then
					g.Release()
					return
				end
				C.Damage(ctx.Player, victim, B.R.Tick, { Color = COLOR })
				C.HeroFX(ctx, "SawSparks", { Pos = vRoot.Position, Small = true })
				task.wait(0.13)
			end
			if g.Active and victim.Health > 0 then
				C.PlayAnim(ctx.Character, "DenjiSaw4", nil, 1.2)
				task.wait(0.2)
				if not g.Active or not ctx.CanContinue() then
					g.Release()
					return
				end
				C.HeroFX(ctx, "SawSparks", { Pos = vRoot.Position })
				C.Damage(ctx.Player, victim, B.R.Final, { Stun = 1.2, StunSpeed = 0, Heavy = true, Color = BLOOD })
			end
			g.Release(ctx.Aim * 95 + Vector3.new(0, 45, 0), 0.25)
		end,
	},

	-- Visuals (on every client)
	FX = {
		-- saw swing on LMB
		M1 = function(fx, d)
			local char = d.Char :: Model?
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then
				return
			end
			local i = 3 -- one X-shaped hit
			fx.Sound(if i == 4 then S.SawDouble elseif i % 2 == 0 then S.SawSwing2 else S.SawSwing, root, 0.55, 0.95 + math.random() * 0.1)
			local base = root.CFrame * CFrame.new(0, 0.4, -1.2)
			if i == 1 then
				fx.Slash(base * CFrame.Angles(0, 0, math.rad(35)), 4.6, COLOR, 0.26, 140, 0.55, 1)
			elseif i == 2 then
				fx.Slash(base * CFrame.Angles(0, 0, math.rad(-35)), 4.6, COLOR, 0.26, 140, 0.55, -1)
			elseif i == 3 then
				fx.Slash(base * CFrame.Angles(0, 0, math.rad(40)), 4.4, COLOR, 0.28, 130, 0.5, 1)
				fx.Slash(base * CFrame.Angles(0, 0, math.rad(-40)), 4.4, COLOR, 0.28, 130, 0.5, -1)
			else
				fx.Slash(base * CFrame.Angles(0, 0, math.rad(90)), 5.2, BLOOD, 0.32, 150, 0.7, 1)
			end
			for _, handName in { "RightHand", "LeftHand" } do
				local h = char:FindFirstChild(handName) :: BasePart?
				if h then
					sparks(fx, (h.CFrame * CFrame.new(0, -1.6, 0)).Position, 6)
				end
			end
		end,

		-- flying saw on a chain
		ChainProj = function(fx, d)
			fx.Sound(S.SawSwing2, d.Origin, 0.7, 1.1)
			local head = fx.Part({
				Size = Vector3.new(0.3, 0.6, 1.6),
				CFrame = CFrame.lookAt(d.Origin, d.Origin + d.Dir),
				Color = STEEL,
				Material = Enum.Material.Metal,
			})
			fx.Attach(head, "Spark", { Rate = 40, Color = ColorSequence.new(COLOR), Scale = 0.7 })
			local char = d.Char :: Model?
			local hand = char and char:FindFirstChild("RightHand") :: BasePart?
			if hand then
				chainLine(fx, hand, function()
					return if head.Parent then head.Position else nil
				end, (d.Range or 65) / (d.Speed or 150) + 0.15)
			end
			return head
		end,
		ChainEnd = function(fx, d)
			sparks(fx, d.Pos, 14)
			fx.Sound(S.SawHit, d.Pos, 0.6)
		end,

		-- the chain stretched between Denji and the target
		ChainPull = function(fx, d)
			local char = d.Char :: Model?
			local target = d.Target :: Model?
			local hand = char and char:FindFirstChild("RightHand") :: BasePart?
			local tRoot = target and target:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not hand or not tRoot then
				return
			end
			fx.Sound(S.Swing2, tRoot, 0.6, 0.8)
			chainLine(fx, hand, function()
				return if tRoot.Parent then tRoot.Position else nil
			end, d.Time or 0.3)
		end,

		-- sparks and spray from the saw hitting the enemy
		SawSparks = function(fx, d)
			local pos = d.Pos :: Vector3
			sparks(fx, pos, if d.Small then 10 else 24)
			fx.Emit(pos, "Mist", if d.Small then 3 else 7, { Color = ColorSequence.new(BLOOD), Scale = 0.6 })
			fx.Sound(S.SawHit, pos, if d.Small then 0.45 else 0.8, 0.9 + math.random() * 0.2)
			fx.Light(pos, COLOR, 12, 3, 0.15)
			if not d.Small then
				fx.Shake(0.35, 0.18, pos)
			end
		end,

		-- engine roar
		Rev = function(fx, d)
			local char = d.Char :: Model?
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then
				return
			end
			fx.Sound(S.SawStart, root, if d.Quiet then 0.4 else 0.85)
			for _, handName in { "RightHand", "LeftHand" } do
				local h = char:FindFirstChild(handName) :: BasePart?
				if h then
					sparks(fx, (h.CFrame * CFrame.new(0, -1.6, 0)).Position, if d.Quiet then 6 else 16)
				end
			end
			if not d.Quiet then
				fx.Emit(root.Position - Vector3.new(0, 2.5, 0), "Smoke", 10, { Scale = 0.6, Color = ColorSequence.new(Color3.fromRGB(70, 70, 76)) })
				fx.Light(root.Position, COLOR, 16, 3, 0.5)
				fx.Shake(0.4, 0.4, root.Position)
			end
		end,

		-- sawing the grabbed enemy: engine hum
		Grind = function(fx, d)
			local char = d.Char :: Model?
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				fx.Sound(S.SawLoop, root, 0.7)
			end
		end,

		-- spinning saws
		Spin = function(fx, d)
			local char = d.Char :: Model?
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then
				return
			end
			for k = 0, 2 do
				fx.Slash(root.CFrame * CFrame.new(0, -0.2, 0) * CFrame.Angles(0, math.rad(k * 120), 0), 7, COLOR, 0.35, 170, 0.6, 1)
			end
			fx.Ring(root.Position - Vector3.new(0, 2.7, 0), 2, 12, COLOR, 0.4, 0.8, 1)
			fx.Sound(S.SawDouble, root, 0.9)
			fx.Shake(0.5, 0.3, root.Position)
		end,

		-- second chance: pulled the cord
		Cord = function(fx, d)
			local char = d.Char :: Model?
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then
				return
			end
			local pos = root.Position
			task.delay(0.35, function()
				fx.Sound(S.SawStart, pos, 1)
				fx.Explosion(pos, COLOR, BLOOD, 16)
				fx.Pillar(pos - Vector3.new(0, 3, 0), BLOOD, 0.8, 30, 7)
				fx.Ring(pos - Vector3.new(0, 2.7, 0), 2, 16, COLOR, 0.5, 1, 1)
				sparks(fx, pos, 40)
				fx.Shake(0.8, 0.5, pos)
				if char == game:GetService("Players").LocalPlayer.Character then
					fx.ScreenFlash(COLOR, 0.5, 0.6)
				end
			end)
		end,
	},
}
