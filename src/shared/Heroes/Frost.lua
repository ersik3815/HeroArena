-- ГЕРОЙ: Мороз
-- E: три ледяных осколка веером (замедляют), R: ледяная волна — замораживает всех рядом.

local Config = require(script.Parent.Parent.Config)
local S = Config.Sounds

local COLOR = Color3.fromRGB(120, 210, 255)
local PALE = Color3.fromRGB(225, 248, 255)

return {
	Id = "Frost",
	Name = "Мороз",
	Order = 3,
	Color = COLOR,
	Color2 = PALE,
	Aura = "Frost",
	Description = "Ледяной маг: замедляет и замораживает врагов.",

	E = {
		Name = "Ледяные осколки",
		Icon = "❄",
		Cooldown = 4,
		Anim = "Fan",
		Lock = 0.3,
		Description = "Три осколка веером, замедляют",
		Run = function(ctx)
			local C = ctx.Combat
			task.wait(0.2)
			if not ctx.CanContinue() then
				return
			end
			for _, angle in { -12, 0, 12 } do
				local dir = CFrame.Angles(0, math.rad(angle), 0) * ctx.Aim
				C.Projectile(ctx, {
					Visual = "Shard",
					Origin = ctx.Root.Position + dir * 3 + Vector3.new(0, 0.8, 0),
					Direction = dir,
					Speed = 115,
					Range = 95,
					Radius = 1.2,
					OnHit = function(hum)
						C.Damage(ctx.Player, hum, 8, { Knockback = dir * 15, Stun = 1.5, StunSpeed = 7, Color = COLOR })
					end,
				})
			end
		end,
	},

	R = {
		Name = "Ледяная волна",
		Icon = "🧊",
		Cooldown = 14,
		Anim = "Slam",
		Lock = 0.9,
		Ultimate = true,
		Description = "Удар об землю замораживает всех рядом",
		Run = function(ctx)
			local C = ctx.Combat
			C.Root(ctx.Humanoid, 0.6)
			task.wait(0.26) -- прыжок и удар об землю
			if not ctx.CanContinue() then
				return
			end
			local center = ctx.Root.Position
			C.HeroFX(ctx, "Wave", { Pos = center })
			for _, hum in C.HitRadius(center, 19, ctx.Character) do
				if C.Damage(ctx.Player, hum, 15, { Stun = 2, StunSpeed = 0, Color = COLOR, Freeze = true }) then
					C.HeroFX(ctx, "Freeze", { Char = hum.Parent, Time = 2 })
				end
			end
		end,
	},

	FX = {
		ShardProj = function(fx, d)
			fx.Sound(S.Ice, d.Origin, 0.5, 1.3)
			local shard = fx.Shard(d.Origin, d.Dir, COLOR, 3.2)
			fx.Attach(shard, "Mist", { Rate = 30, Scale = 0.5 })
			return shard
		end,
		ShardEnd = function(fx, d)
			fx.Shards(d.Pos, PALE, 6, 22)
			fx.Emit(d.Pos, "Mist", 6, { Scale = 0.7 })
			fx.Sphere(d.Pos, 1, 5, PALE, 0.2, 0.3)
		end,
		Wave = function(fx, d)
			local ground = d.Pos - Vector3.new(0, 2.8, 0)
			fx.Spikes(ground, 4, 18, 30, COLOR, 1.6)
			fx.Ring(ground + Vector3.new(0, 0.2, 0), 2, 21, PALE, 0.6, 2, 0.6)
			fx.Emit(d.Pos, "Mist", 30, { Scale = 2.2 })
			fx.Emit(d.Pos, "Snow", 40)
			fx.Sphere(d.Pos, 2, 18, PALE, 0.4, 0.4)
			fx.Light(d.Pos, COLOR, 40, 5, 0.5)
			fx.Shake(0.9, 0.45, d.Pos)
			fx.Sound(S.Ice, d.Pos, 1.2)
		end,
		Freeze = function(fx, d)
			if d.Char then
				fx.IceBlock(d.Char, COLOR, d.Time)
				fx.Anim.Freeze(d.Char, d.Time)
				task.delay(d.Time, function()
					local root = d.Char:FindFirstChild("HumanoidRootPart")
					if root then
						fx.Sound(S.IceBreak, root.Position, 0.8)
					end
				end)
			end
		end,
	},
}
