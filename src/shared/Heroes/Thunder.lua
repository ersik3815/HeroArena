-- ГЕРОЙ: Гром
-- E: молниеносный рывок сквозь врагов, R: удар молнии с неба в точку под мышкой.

local Config = require(script.Parent.Parent.Config)
local S = Config.Sounds

local COLOR = Color3.fromRGB(255, 226, 60)
local WHITE = Color3.fromRGB(255, 255, 225)
local DARK = Color3.fromRGB(60, 50, 90)

return {
	Id = "Thunder",
	Name = "Гром",
	Order = 2,
	Color = COLOR,
	Color2 = WHITE,
	Aura = "Spark",
	Description = "Быстрый как молния: прорезает врагов и бьёт с неба.",

	E = {
		Name = "Молниеносный рывок",
		Icon = "⚡",
		Cooldown = 5,
		Anim = "Iai",
		Lock = 0.25,
		Description = "Прорезает всех на пути молнией",
		Run = function(ctx)
			local C = ctx.Combat
			local start = ctx.Root.Position
			local distance = 30

			-- не пролетаем сквозь стены
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { ctx.Character }
			params.RespectCanCollide = true
			local ray = workspace:Raycast(start, ctx.Aim * distance, params)
			if ray and not C.GetHumanoid(ray.Instance) then
				distance = math.max(0, (ray.Position - start).Magnitude - 3)
			end
			local finish = start + ctx.Aim * distance

			-- бьём всех, через кого пролетели
			local mid = (start + finish) / 2
			for _, hum in C.HitBox(CFrame.lookAt(mid, finish), Vector3.new(7, 7, distance + 4), ctx.Character) do
				C.Damage(ctx.Player, hum, 13, { Stun = 0.8, StunSpeed = 0, Color = COLOR })
			end

			ctx.Character:PivotTo(CFrame.lookAt(finish, finish + ctx.Aim))
			C.HeroFX(ctx, "DashTrail", { From = start, To = finish, Char = ctx.Character })
		end,
	},

	R = {
		Name = "Удар молнии",
		Icon = "🌩",
		Cooldown = 12,
		Anim = "SkyCall",
		Lock = 0.8,
		Ultimate = true,
		Description = "Молния бьёт в точку под мышкой",
		Run = function(ctx)
			local C = ctx.Combat
			-- точка удара: куда смотришь мышкой, но не дальше 50
			local offset = (ctx.AimPos - ctx.Root.Position) * Vector3.new(1, 0, 1)
			if offset.Magnitude > 50 then
				offset = offset.Unit * 50
			end
			local target = ctx.Root.Position + offset

			-- находим землю под точкой
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { ctx.Character }
			params.RespectCanCollide = true
			local ground = workspace:Raycast(target + Vector3.new(0, 40, 0), Vector3.new(0, -100, 0), params)
			local pos = if ground then ground.Position else target

			-- предупреждение: враг может успеть убежать
			C.HeroFX(ctx, "Warning", { Pos = pos, Time = 0.75 })
			task.wait(0.75)

			C.HeroFX(ctx, "Strike", { Pos = pos })
			for _, hum in C.HitRadius(pos, 12, ctx.Character) do
				C.Damage(ctx.Player, hum, 30, {
					Knockback = Vector3.new(0, 45, 0),
					Stun = 1.5,
					StunSpeed = 0,
					Heavy = true,
					Color = COLOR,
				})
			end
		end,
	},

	FX = {
		DashTrail = function(fx, d)
			local up = Vector3.new(0, 0.5, 0)
			fx.Bolt(d.From + up, d.To + up, COLOR, 0.9, 0.4, 2)
			fx.Bolt(d.From + up * 2, d.To + up * 2, WHITE, 0.35, 0.3)
			fx.Emit(d.To, "Spark", 25, { Color = ColorSequence.new(WHITE, COLOR) })
			fx.Emit(d.From, "Spark", 15, { Color = ColorSequence.new(WHITE, COLOR) })
			fx.Sphere(d.To, 1, 9, WHITE, 0.2, 0.2)
			fx.Light(d.To, COLOR, 20, 4, 0.25)
			fx.Sound(S.Zap, d.To, 1)
			-- призрачные копии вдоль пути
			if d.Char then
				fx.Afterimage(d.Char, COLOR, 0.35, 0.45)
			end
		end,
		Warning = function(fx, d)
			fx.Cloud(d.Pos + Vector3.new(0, 45, 0), DARK, d.Time + 0.6)
			for i = 0, 2 do
				task.delay(i * 0.25, function()
					fx.Ring(d.Pos + Vector3.new(0, 0.3, 0), 14, 6, COLOR, 0.25, 0.8, 0.4)
				end)
			end
			fx.Sound(S.Zap, d.Pos, 0.6, 0.8)
		end,
		Strike = function(fx, d)
			local top = d.Pos + Vector3.new(0, 110, 0)
			fx.Bolt(top, d.Pos, WHITE, 2.6, 0.5, 4)
			fx.Bolt(top + Vector3.new(4, 0, 2), d.Pos, COLOR, 1.4, 0.45, 2)
			fx.Sphere(d.Pos, 3, 26, WHITE, 0.35, 0)
			fx.Ring(d.Pos + Vector3.new(0, 0.3, 0), 2, 20, COLOR, 0.5, 2, 1)
			fx.Emit(d.Pos, "Spark", 60, { Color = ColorSequence.new(WHITE, COLOR), Scale = 1.6 })
			fx.Emit(d.Pos, "Smoke", 14, { Color = ColorSequence.new(Color3.fromRGB(90, 90, 110)) })
			fx.Rocks(d.Pos, 9, 12)
			fx.Light(d.Pos, WHITE, 60, 8, 0.4)
			fx.Shake(1.3, 0.5, d.Pos)
			fx.Sound(S.Thunder, d.Pos, 1.4)
		end,
	},
}
