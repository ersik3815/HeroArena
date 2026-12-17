-- HERO: Reze (the Bomb girl)
-- LMB: roundhouse kick. E: Pin Pull — explodes and turns into a bomb for a while
-- (explosive kicks and dash, bomb head). R: Carpet Bombing — a bomb flies at the nearest
-- enemy in front; on hit she chases them up into the sky with explosions and slams them down.
-- All numbers are in Shared/Balance.lua (Balance.Reze).

local Shared = script.Parent.Parent
local Config = require(Shared.Config)
local Anims = require(Shared.Anims)
local B = require(Shared.Balance).Reze
local S = Config.Sounds
local A, T, P = Anims.A, Anims.T, Anims.P
local Pose = Anims.Pose

local COLOR = Color3.fromRGB(176, 96, 255) -- purple (her hair)
local BLAST = Color3.fromRGB(255, 140, 40) -- explosion orange
local HOT = Color3.fromRGB(255, 226, 120)
local BLACK = Color3.fromRGB(28, 26, 32)
local FORM = "Bomb"

---------------------------------------------------------------------
-- Animations
---------------------------------------------------------------------
local anims = {}
-- roundhouse kick with the right leg
anims.RezeKick = {
	Duration = 0.42,
	FadeIn = 0.04,
	FadeOut = 0.12,
	Keys = {
		{ 0, Pose.GUARD_POSE },
		{ 0.08, P(Pose.GUARD, { Root = T(0, -0.1, 0, 0, -35), Waist = A(0, -20), RightHip = A(-25, 0, 10), RightKnee = A(-70), LeftKnee = A(-15) }), "Out" },
		{ 0.17, P(Pose.GUARD, { Root = T(0, 0.1, -0.3, -8, 40), Waist = A(-6, 35), RightHip = A(85, 0, 35), RightKnee = A(-5), RightAnkle = A(-20), LeftKnee = A(-10), Neck = A(0, -25) }), "Out" },
		{ 0.26, P(Pose.GUARD, { Root = T(0, 0.1, -0.3, -8, 40), Waist = A(-6, 35), RightHip = A(85, 0, 35), RightKnee = A(-5), LeftKnee = A(-10), Neck = A(0, -25) }) },
		{ 0.42, Pose.GUARD_POSE, "InOut" },
	},
}
-- mid-air kick barrage for Carpet Bombing, made with the AI animation generator
anims.RezeBarrage = Anims.FromClip(require(Shared.Clips.RezeBarrage))
-- pulls the pin on her choker
anims.RezePin = {
	Duration = 0.5,
	FadeIn = 0.05,
	FadeOut = 0.15,
	Keys = {
		{ 0, Pose.GUARD_POSE },
		{ 0.15, P(Pose.STANCE, { LeftShoulder = A(150, 40), LeftElbow = A(140), RightShoulder = A(20, 0, 15), Neck = A(-10), Waist = A(0, 10) }), "Out" },
		{ 0.3, P(Pose.STANCE, { LeftShoulder = A(100, -50, -60), LeftElbow = A(10), RightShoulder = A(40, 0, 40), Neck = A(20), Waist = A(8, -15) }), "Out" },
		{ 0.5, Pose.GUARD_POSE, "InOut" },
	},
}

---------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------
local function inBombForm(char: Instance?): boolean
	return char ~= nil and char:GetAttribute("FormName") == FORM
end

-- nearest enemy within range inside a cone around the aim (for the homing bomb)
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

-- bomb head with a lit fuse (built on the server, removed when the form ends)
local function buildBombHead(C: any, char: Model)
	local head = char:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local folder = C.FormProps(char)
	local bomb = C.MakePart({ Name = "BombHead", Shape = Enum.PartType.Ball, Size = Vector3.new(2.1, 2.1, 2.1), Color = BLACK, Material = Enum.Material.SmoothPlastic })
	C.Weld(bomb, head, CFrame.new(0, 0.15, 0))
	bomb.Parent = folder
	local fuse = C.MakePart({ Name = "Fuse", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.7, 0.2, 0.2), Color = Color3.fromRGB(110, 80, 50) })
	C.Weld(fuse, head, CFrame.new(0.2, 1.45, 0) * CFrame.Angles(0, 0, math.rad(70)))
	fuse.Parent = folder
	local tip = C.MakePart({ Name = "FuseSpark", Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1 })
	C.Weld(tip, head, CFrame.new(0.32, 1.78, 0))
	tip.Parent = folder
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(HOT, BLAST)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(0.5, 0)
	sparks.Lifetime = NumberRange.new(0.2, 0.45)
	sparks.Speed = NumberRange.new(4, 9)
	sparks.SpreadAngle = Vector2.new(60, 60)
	sparks.Rate = 45
	sparks.Parent = tip
	local light = Instance.new("PointLight")
	light.Color = BLAST
	light.Range = 8
	light.Brightness = 2
	light.Parent = tip
end

---------------------------------------------------------------------
return {
	Id = "Reze",
	Name = "Reze",
	Order = 2,
	New = true,
	Color = COLOR,
	Color2 = BLAST,
	Aura = "Spark",
	Description = "The Bomb girl: blows up everything around her and chases enemies into the sky.",
	Anims = anims,

	-- black choker with a metal ring "pin" at the throat
	Props = function(char: Model, folder: Instance, C: any)
		local head = char:WaitForChild("Head", 5) :: BasePart?
		if not head then
			return
		end
		local choker = C.MakePart({ Name = "Choker", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.22, 1.02, 1.02), Color = BLACK, Material = Enum.Material.Fabric })
		C.Weld(choker, head, CFrame.new(0, -0.66, 0) * CFrame.Angles(0, 0, math.rad(90)))
		choker.Parent = folder
		local ring = C.MakePart({ Name = "Pin", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.06, 0.32, 0.32), Color = Color3.fromRGB(200, 200, 210), Material = Enum.Material.Metal })
		C.Weld(ring, head, CFrame.new(0, -0.78, -0.5) * CFrame.Angles(0, math.rad(90), 0))
		ring.Parent = folder
	end,

	-- LMB: roundhouse kick (damage and cooldown are in Balance.lua)
	M1 = {
		Name = "Kick",
		Anim = "RezeKick",
		Color = BLAST,
	},

	E = {
		Name = "Pin Pull",
		Icon = "💣",
		Cooldown = B.E.Cooldown,
		Anim = "RezePin",
		Lock = 0.45,
		Description = "Pulls the pin: blows up around her and becomes a bomb for a while",
		Run = function(ctx)
			local C = ctx.Combat
			task.wait(0.28)
			if not ctx.CanContinue() then
				return
			end
			local center = ctx.Root.Position
			C.PlayAnim(ctx.Character, "Burst")
			C.HeroFX(ctx, "PinBlast", { Pos = center })
			for _, hum in C.HitRadius(center, B.E.Radius, ctx.Character) do
				C.Damage(ctx.Player, hum, B.E.Blast, {
					Knockback = C.Away(center, hum, ctx.Aim) * 60 + Vector3.new(0, 30, 0),
					Stun = 0.6,
					StunSpeed = 0,
					Heavy = true,
					Color = BLAST,
				})
			end
			-- bomb form: harder hits, explosive dash, bomb head
			ctx.Form(FORM, B.E.FormTime, { Damage = B.E.FormDamage, DashSpeed = 135, Speed = 21 })
			buildBombHead(C, ctx.Character)
		end,
	},

	R = {
		Name = "Carpet Bombing",
		Icon = "🧨",
		Cooldown = B.R.Cooldown,
		Anim = "Throw",
		Lock = 0.5,
		Ultimate = true,
		Description = "A bomb flies at the nearest enemy; she chases them into the sky with explosions",
		Run = function(ctx)
			local C = ctx.Combat
			task.wait(0.2)
			if not ctx.CanContinue() then
				return
			end
			local origin = ctx.Root.Position + ctx.Aim * 2.5 + Vector3.new(0, 1.2, 0)
			local target = pickTarget(ctx, 60, 60)
			local dir = if target then (target.Position - origin).Unit else ctx.Aim
			C.Projectile(ctx, {
				Visual = "Bomb",
				Origin = origin,
				Direction = dir,
				Speed = 115,
				Range = 70,
				Radius = 2.2,
				OnHit = function(hum: Humanoid)
					if not C.Damage(ctx.Player, hum, B.R.Bomb, { Color = BLAST }) then
						return
					end
					if not ctx.CanContinue() or hum.Health <= 0 then
						return
					end
					local g = ctx.Grab(hum, 2.6, CFrame.new(0, 0, -5) * CFrame.Angles(0, math.pi, 0), { Distance = 16, Height = 4 })
					if not g then
						return
					end
					local vRoot = g.VictimChar:FindFirstChild("HumanoidRootPart") :: BasePart
					local base = ctx.Root.CFrame
					-- chase them up into the sky with explosions
					for i = 1, B.R.Steps do
						if not g.Active or hum.Health <= 0 or not ctx.Character.Parent then
							break
						end
						g.Place(base + Vector3.new(0, i * 6, 0))
						if i == 1 then
							C.PlayAnim(ctx.Character, "RezeBarrage")
						end
						C.HeroFX(ctx, "AirBlast", { Pos = vRoot.Position })
						C.Damage(ctx.Player, hum, B.R.Step, { Color = BLAST })
						task.wait(0.32)
					end
					if g.Active and hum.Health > 0 then
						C.HeroFX(ctx, "Mushroom", { Pos = vRoot.Position })
						C.Damage(ctx.Player, hum, B.R.Final, { Stun = 1.2, StunSpeed = 0, Heavy = true, Color = BLAST })
					end
					-- slam them down
					g.Release(ctx.Aim * 20 + Vector3.new(0, -90, 0), 0.25)
				end,
				OnEnd = function(pos: Vector3)
					C.HeroFX(ctx, "AirBlast", { Pos = pos, Big = true })
					C.Splash(ctx, pos, 10, B.R.Miss)
				end,
			})
		end,
	},

	-- Visuals (on every client)
	FX = {
		-- kick; in bomb form the kick explodes
		M1 = function(fx, d)
			local char = d.Char :: Model?
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then
				return
			end
			fx.Sound(S.Swing2, root, 0.6, 1.05)
			fx.Slash(root.CFrame * CFrame.new(0, -0.6, -0.8) * CFrame.Angles(0, 0, math.rad(-15)), 4.2, COLOR, 0.24, 150, 0.45, 1)
			if inBombForm(char) then
				task.delay(0.15, function()
					if root.Parent then
						local pos = (root.CFrame * CFrame.new(0, 0, -4)).Position
						fx.Explosion(pos, BLAST, HOT, 6)
						fx.Sound(S.FireBoom, pos, 0.6, 1.2)
						fx.Shake(0.25, 0.15, pos)
					end
				end)
			end
		end,

		-- explosive dash in bomb form
		Dash = function(fx, d)
			local char = d.Char :: Model?
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root or not inBombForm(char) then
				return
			end
			local pos = root.Position - Vector3.new(0, 1.5, 0)
			fx.Explosion(pos, BLAST, HOT, 7)
			fx.Sound(S.FireBoom, pos, 0.55, 1.15)
			fx.Shake(0.3, 0.15, pos)
		end,

		-- the big blast of Pin Pull
		PinBlast = function(fx, d)
			local pos = d.Pos :: Vector3
			fx.Explosion(pos, BLAST, HOT, 26)
			fx.Ring(pos - Vector3.new(0, 2.8, 0), 3, 20, HOT, 0.5, 2, 1)
			fx.Rocks(pos - Vector3.new(0, 3, 0), 10, 12)
			fx.Light(pos, BLAST, 30, 5, 0.5)
			fx.Sound(S.Explosion, pos, 1.1)
			fx.Shake(0.9, 0.4, pos)
		end,

		-- black bomb with a lit fuse
		BombProj = function(fx, d)
			fx.Sound(S.Swing, d.Origin, 0.6, 0.8)
			local bomb = fx.Part({
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(1.7, 1.7, 1.7),
				CFrame = CFrame.new(d.Origin),
				Color = BLACK,
				Material = Enum.Material.SmoothPlastic,
			})
			fx.Attach(bomb, "Spark", { Rate = 60, Color = ColorSequence.new(HOT, BLAST), Scale = 0.8 })
			fx.Attach(bomb, "Smoke", { Rate = 20, Scale = 0.4 })
			return bomb
		end,
		BombEnd = function(fx, d)
			if d.Hit then
				fx.Explosion(d.Pos, BLAST, HOT, 9)
				fx.Sound(S.FireBoom, d.Pos, 0.9)
			end
		end,

		-- explosion in the air (each step of the chase, or the bomb missing)
		AirBlast = function(fx, d)
			local pos = d.Pos :: Vector3
			fx.Explosion(pos, BLAST, HOT, if d.Big then 16 else 10)
			fx.Sound(S.FireBoom, pos, if d.Big then 1 else 0.8, 0.9 + math.random() * 0.2)
			fx.Shake(if d.Big then 0.7 else 0.4, 0.25, pos)
		end,

		-- the finisher: huge mushroom explosion
		Mushroom = function(fx, d)
			local pos = d.Pos :: Vector3
			fx.Explosion(pos, BLAST, HOT, 34)
			fx.Pillar(pos - Vector3.new(0, 4, 0), BLAST, 1, 40, 9)
			fx.Ring(pos, 4, 26, HOT, 0.6, 2.5, 1)
			fx.Light(pos, BLAST, 40, 6, 0.8)
			fx.Sound(S.Explosion, pos, 1.3, 0.8)
			fx.Shake(1.2, 0.6, pos)
			fx.BigText("BOOM!", BLAST, 1)
		end,
	},
}
