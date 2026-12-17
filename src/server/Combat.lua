-- Combat: общие боевые штуки для всех героев (работает на сервере).
-- Хитбоксы, урон, отбрасывание, оглушение, снаряды.
-- Всё красивое (огонь, искры, цифры урона) рисуют игроки у себя: сервер шлёт им FX.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Combat = {}

local FXRemote: RemoteEvent? = nil

function Combat.Init(fxRemote: RemoteEvent)
	FXRemote = fxRemote
end

local function now(): number
	return workspace:GetServerTimeNow()
end

---------------------------------------------------------------------
-- Отправка эффектов игрокам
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

-- Проиграть анимацию у персонажа (у всех игроков, кроме except). speed — скорость (1 = обычная)
function Combat.PlayAnim(char: Model, name: string, except: Player?, speed: number?)
	Combat.FX("Anim", { Char = char, Name = name, Speed = speed }, except)
end

-- Эффект конкретного героя (функция из его таблицы FX)
function Combat.HeroFX(ctx: any, fxName: string, data: { [string]: any })
	data.Hero = ctx.HeroId
	data.Fx = fxName
	Combat.FX("Hero", data)
end

---------------------------------------------------------------------
-- Поиск целей
---------------------------------------------------------------------
-- Находит живой Humanoid по любой детали персонажа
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

-- Все живые противники в коробке
function Combat.HitBox(cframe: CFrame, size: Vector3, exclude: Instance?): { Humanoid }
	return collect(workspace:GetPartBoundsInBox(cframe, size), exclude)
end

-- Все живые противники в радиусе
function Combat.HitRadius(position: Vector3, radius: number, exclude: Instance?): { Humanoid }
	return collect(workspace:GetPartBoundsInRadius(position, radius), exclude)
end

-- Направление "от центра к цели" по земле
function Combat.Away(center: Vector3, hum: Humanoid, fallback: Vector3): Vector3
	local root = (hum.Parent :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
	local away = if root then (root.Position - center) * Vector3.new(1, 0, 1) else Vector3.zero
	return if away.Magnitude > 0.1 then away.Unit else fallback
end

---------------------------------------------------------------------
-- Оглушение, замедление, отбрасывание
---------------------------------------------------------------------
function Combat.IsStunned(hum: Humanoid): boolean
	return (hum:GetAttribute("StunUntil") or 0) > now()
end

---------------------------------------------------------------------
-- Формы (превращения): Доспех Берсерка, форма бомбы и т.п.
-- Пока форма идёт, у персонажа другие цифры (Mods):
--   Damage = 1.3       — бьёт сильнее          DamageTaken = 0.8 — получает меньше
--   Armor = true       — не сбивают с ног      M1Speed = 1.4     — ЛКМ быстрее
--   Lifesteal = 0.15   — лечится от урона      Speed = 22        — бегает быстрее
--   OnEnd = function() — что случится, когда форма закончится
-- Числа и true/false видны и игрокам: атрибуты персонажа "Mod_<имя>".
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

-- Значение из текущей формы персонажа (или default, если формы нет)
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

-- Закончить форму. silent = true — без OnEnd (например, если герой умер)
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

-- Папка для деталей формы (броня и т.п.): удаляется, когда форма кончится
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

-- Оглушение/замедление. Скорость <= 4 — нельзя бить и юзать навыки.
function Combat.Stun(hum: Humanoid, duration: number, speed: number?)
	local s = speed or 2
	if s <= 4 then
		hum:SetAttribute("StunUntil", math.max(hum:GetAttribute("StunUntil") or 0, now() + duration))
	end
	setSpeed(hum, duration, s)
end

-- Остановить своего героя на время каста (это не оглушение)
function Combat.Root(hum: Humanoid, duration: number)
	setSpeed(hum, duration, 0)
end

-- Толкает персонажа (работает и для игроков, и для манекенов)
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
-- Урон
---------------------------------------------------------------------
export type DamageOptions = {
	Knockback: Vector3?,
	KnockTime: number?,
	Stun: number?,
	StunSpeed: number?,
	Heavy: boolean?,
	Color: Color3?,
	Freeze: boolean?,
	Down: number?, -- сбит с ног (рукопашка): сколько лежит
	Protect: number?, -- сколько секунд защита после сбивания
}

-- Все герои (Main передаёт список при запуске): нужны для пассивок
local Heroes: { [string]: any } = {}
function Combat.SetHeroes(list: { [string]: any })
	Heroes = list
end
function Combat.HeroOf(char: Instance?): any
	return char and Heroes[char:GetAttribute("Hero") or ""]
end

-- Наносит урон. Возвращает true, если попали.
-- Учитывает пассивки героев (Passive.DamageMult / OnDealt / OnLethal) и формы (Mods).
function Combat.Damage(attacker: Player?, hum: Humanoid, amount: number, opts: DamageOptions?): boolean
	local o: DamageOptions = opts or {}
	if hum.Health <= 0 then
		return false
	end
	local char = hum.Parent :: Model
	if not char or char:FindFirstChildOfClass("ForceField") then
		return false
	end
	local victim = Players:GetPlayerFromCharacter(char)
	if victim and not victim:GetAttribute("InArena") then
		return false -- в лобби бить нельзя
	end
	if Combat.IsProtected(hum) then
		return false -- лежит после рукопашки или только что встал: защита
	end
	local attackerChar = attacker and attacker.Character
	if attacker then
		if attackerChar == char then
			return false
		end
		hum:SetAttribute("LastAttacker", attacker.UserId)
		hum:SetAttribute("LastAttackTime", now())
	end

	-- сила удара: форма и пассивка того, кто бьёт; защита того, кого бьют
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
		-- смертельный удар: у некоторых героев есть «второй шанс»
		local vHero = Combat.HeroOf(char)
		local p = vHero and vHero.Passive
		if p and p.OnLethal then
			local ok, res = pcall(p.OnLethal, char, hum, Combat)
			saved = ok and res == true
		end
	end
	if saved then
		hum.Health = 1
	else
		hum:TakeDamage(amount)
	end

	-- вампиризм и «после удара» у атакующего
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
		return true -- пассивка сама покажет эффект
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
		Armor = armor or nil,
	})
	return true
end

---------------------------------------------------------------------
-- Рукопашка: кто первый попал — сбивает с ног.
-- Соперник лежит b.DownTime секунд, пока лежит и ещё b.ProtectAfter — по нему ничего не проходит.
-- Сбитый герой бросает навык, который делал (он оглушён — ctx.CanContinue() даёт false).
---------------------------------------------------------------------
function Combat.IsProtected(hum: Humanoid): boolean
	return (hum:GetAttribute("ProtectedUntil") or 0) > now()
end

function Combat.KnockDown(attacker: Player?, hum: Humanoid, b: { [string]: any }, dir: Vector3): boolean
	local char = hum.Parent :: Model
	local ok = Combat.Damage(attacker, hum, b.Damage, {
		Knockback = dir * b.Knockback + Vector3.new(0, b.Lift, 0),
		KnockTime = 0.2,
		Stun = b.DownTime,
		StunSpeed = 0,
		Heavy = true,
		Color = b.Color,
		Down = b.DownTime,
		Protect = b.DownTime + b.ProtectAfter,
	})
	if not ok or hum.Health <= 0 then
		return ok
	end
	-- в броне (Доспех Берсерка и т.п.) с ног не сбить и защиты не даём
	if Combat.Mod(char, "Armor", false) == true then
		return true
	end
	hum:SetAttribute("ProtectedUntil", now() + b.DownTime + b.ProtectAfter)
	-- если он кого-то держал в захвате — отпускает
	Combat.BreakGrabsBy(char)
	return true
end

---------------------------------------------------------------------
-- Захват: враг висит перед героем, оба стоят на месте, у них двоих — камера-катсцена.
-- Возвращает объект: g.Place(cf) — переставить обоих, g.Release(скорость) — отпустить.
---------------------------------------------------------------------
export type Grab = {
	Victim: Humanoid,
	VictimChar: Model,
	Active: boolean,
	Place: (cf: CFrame) -> (),
	Release: (velocity: Vector3?, time: number?) -> (),
}

-- Кто кого сейчас держит (чтобы сбитый с ног отпускал захват)
local activeGrabs: { [Model]: any } = {}
function Combat.BreakGrabsBy(char: Model)
	local g = activeGrabs[char]
	if g then
		g.Release()
	end
end

-- Поставить модель так, чтобы её HumanoidRootPart оказался в cf (точка опоры у моделей бывает разной)
local function placeRoot(model: Model, root: BasePart, cf: CFrame)
	model:PivotTo(cf * root.CFrame:ToObjectSpace(model:GetPivot()))
end

function Combat.Grab(ctx: any, victim: Humanoid, duration: number, offset: CFrame?, cine: { [string]: any }?): Grab?
	local vChar = victim.Parent :: Model
	local vRoot = vChar and vChar:FindFirstChild("HumanoidRootPart") :: BasePart?
	local aRoot = ctx.Root :: BasePart
	if not vRoot or not aRoot or victim.Health <= 0 or victim:GetAttribute("Grabbed") or Combat.IsProtected(victim) then
		return nil
	end
	local vPlayer = Players:GetPlayerFromCharacter(vChar)
	if vPlayer and not vPlayer:GetAttribute("InArena") then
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
	-- страховка: отпустить в любом случае
	task.delay(duration + 0.6, function()
		g.Release()
	end)
	return g
end

---------------------------------------------------------------------
-- Рывок самого героя.
--   Target = деталь врага: летит прямо к ней и тормозит за Stop метров до неё.
--   Иначе летит по Dir (или прицелу) и тормозит, как только враг оказался прямо перед ним (Reach).
-- Возвращает пойманного врага (Humanoid) или nil.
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
	-- тормоз, чтобы не пролететь мимо
	lv.VectorVelocity = Vector3.zero
	task.wait(0.06)
	lv:Destroy()
	att:Destroy()
	return found
end

---------------------------------------------------------------------
-- Детали на персонаже (оружие, броня): без массы, не мешают хитбоксам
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

-- Новая деталь с готовыми настройками (Shape, Size, Color, Material, ...)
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

-- Шкала героя (например, «Спираль» у Симона): 0..1 в атрибуте персонажа "Meter"
function Combat.AddMeter(char: Model, amount: number): number
	local v = math.clamp((char:GetAttribute("Meter") or 0) + amount, 0, 1)
	char:SetAttribute("Meter", v)
	return v
end

-- Урон по площади вокруг точки (кроме кастующего и except)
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
-- Смерть: тело падает как тряпичная кукла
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
-- Снаряды: сервер считает попадания, игроки рисуют полёт у себя
---------------------------------------------------------------------
export type ProjectileParams = {
	Visual: string,
	Origin: Vector3,
	Direction: Vector3,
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

	local pos = p.Origin
	local traveled = 0
	local conn: RBXScriptConnection
	local done = false
	-- cancelled = снаряд сбили (без взрыва и урона)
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
		local targets = Combat.HitRadius(pos, p.Radius + 1.5, ctx.Character)
		if #targets > 0 then
			finish(pos, targets[1])
			return
		end
		local step = dir * p.Speed * dt
		local ray = workspace:Raycast(pos, step, params)
		if ray then
			finish(ray.Position, Combat.GetHumanoid(ray.Instance))
			return
		end
		pos += step
		traveled += step.Magnitude
		if traveled >= p.Range then
			finish(pos, nil)
		end
	end)
end

-- Сбить чужие снаряды рядом с точкой (например, взмахом меча). Возвращает, сколько сбито.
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
