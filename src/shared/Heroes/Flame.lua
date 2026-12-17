-- ГЕРОЙ: Пламя
-- E: огненный шар (взрывается при попадании), R: огненный взрыв вокруг себя.
--
-- Как устроен герой:
--   E.Run / R.Run — что навык делает (урон, движение). Работает на сервере.
--   FX — как это выглядит (огонь, взрывы, звуки). Работает у каждого игрока.

local Config = require(script.Parent.Parent.Config)
local S = Config.Sounds

local COLOR = Color3.fromRGB(255, 110, 30)
local HOT = Color3.fromRGB(255, 214, 90)

return {
	Id = "Flame",
	Name = "Пламя",
	Order = 1,
	Color = COLOR,
	Color2 = HOT,
	Aura = "Fire",
	Description = "Горячий боец: жжёт издалека и взрывается вблизи.",

	E = {
		Name = "Огненный шар",
		Icon = "🔥",
		Cooldown = 4,
		Anim = "Throw",
		Lock = 0.3,
		Description = "Шар огня летит вперёд и взрывается",
		Run = function(ctx)
			local C = ctx.Combat
			task.wait(0.2) -- рука замахивается
			if not ctx.CanContinue() then
				return
			end
			C.Projectile(ctx, {
				Visual = "Fireball",
				Origin = ctx.Root.Position + ctx.Aim * 3 + Vector3.new(0, 0.8, 0),
				Direction = ctx.Aim,
				Speed = 95,
				Range = 130,
				Radius = 2,
				OnHit = function(hum, pos)
					C.Damage(ctx.Player, hum, 16, {
						Knockback = ctx.Aim * 55 + Vector3.new(0, 30, 0),
						Stun = 0.6,
						Heavy = true,
						Color = COLOR,
					})
					C.Splash(ctx, pos, 8, 6, hum)
				end,
				OnEnd = function(pos)
					C.Splash(ctx, pos, 8, 6)
				end,
			})
		end,
	},

	R = {
		Name = "Огненный взрыв",
		Icon = "💥",
		Cooldown = 12,
		Anim = "Charge",
		Lock = 1.0,
		Ultimate = true,
		Description = "Копит огонь и взрывается, раскидывая всех",
		Run = function(ctx)
			local C = ctx.Combat
			C.Root(ctx.Humanoid, 0.65)
			C.HeroFX(ctx, "Charge", { Char = ctx.Character })
			task.wait(0.55)
			if not ctx.CanContinue() then
				return
			end
			C.PlayAnim(ctx.Character, "Burst")
			local center = ctx.Root.Position
			C.HeroFX(ctx, "Explosion", { Pos = center })
			for _, hum in C.HitRadius(center, 17, ctx.Character) do
				local away = C.Away(center, hum, ctx.Aim)
				C.Damage(ctx.Player, hum, 25, {
					Knockback = away * 75 + Vector3.new(0, 48, 0),
					Stun = 1,
					Heavy = true,
					Color = COLOR,
				})
			end
		end,
	},

	-- Визуал (у каждого игрока)
	FX = {
		FireballProj = function(fx, d)
			fx.Sound(S.Fireball, d.Origin, 0.9)
			local ball = fx.Ball(d.Origin, 2.4, COLOR, { Glow = HOT, Light = 14, Trail = COLOR })
			fx.Attach(ball, "Fire", { Rate = 70, Color = ColorSequence.new(HOT, COLOR), Scale = 1.1 })
			fx.Attach(ball, "Embers", { Rate = 25 })
			return ball
		end,
		FireballEnd = function(fx, d)
			fx.Explosion(d.Pos, COLOR, HOT, 10)
			fx.Sound(S.FireBoom, d.Pos, 0.9)
			fx.Shake(0.35, 0.25, d.Pos)
		end,
		Charge = function(fx, d)
			local root = d.Char and d.Char:FindFirstChild("HumanoidRootPart")
			if not root then
				return
			end
			fx.Gather(root.Position, COLOR, 0.55, 12)
			fx.Light(root.Position, COLOR, 18, 3, 0.6)
			fx.Sound(S.Fireball, root.Position, 0.7, 0.7)
		end,
		Explosion = function(fx, d)
			fx.Explosion(d.Pos, COLOR, HOT, 34)
			fx.Ring(d.Pos - Vector3.new(0, 2.8, 0), 3, 22, HOT, 0.55, 2.2, 1)
			fx.Ring(d.Pos - Vector3.new(0, 2.8, 0), 2, 16, COLOR, 0.45, 1.5, 3)
			fx.Rocks(d.Pos - Vector3.new(0, 3, 0), 12, 14)
			fx.Shake(1.1, 0.5, d.Pos)
			fx.Sound(S.Explosion, d.Pos, 1.2)
		end,
	},
}
