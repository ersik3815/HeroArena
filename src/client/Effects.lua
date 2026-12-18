-- Effects: everything pretty: particles, flashes, rings, lightning, rocks from the ground,
-- camera shake, damage numbers, projectile flight.
-- Runs only on clients, so effects are smooth and cost the server nothing.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Settings = require(script.Parent:WaitForChild("Settings"))

local player = Players.LocalPlayer

local Effects = {}
Effects.Anim = nil :: any -- Controller puts AnimPlayer here

local folder = Instance.new("Folder")
folder.Name = "ClientFX"
folder.Parent = workspace
Effects.Folder = folder

local NS = NumberSequence.new
local KP = NumberSequenceKeypoint.new
local WHITE = Color3.new(1, 1, 1)

local TEX = {
	Fire = "rbxasset://textures/particles/fire_main.dds",
	FireSparks = "rbxasset://textures/particles/fire_sparks_main.dds",
	Spark = "rbxasset://textures/particles/sparkles_main.dds",
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
	Core = "rbxasset://textures/particles/explosion01_core_main.dds",
	Shock = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	Glow = "rbxasset://textures/particles/forcefield_glow_main.dds",
}

---------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------
local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	if not props.Parent then
		p.Parent = folder
	end
	return p
end

local function tween(inst: Instance, time: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local t = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end
Effects.Tween = tween

local function randomUnit(): Vector3
	local v = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
	return if v.Magnitude > 0.01 then v.Unit else Vector3.yAxis
end

local function holderAt(pos: Vector3, life: number): Part
	local h = part({ Size = Vector3.one * 0.2, Transparency = 1, CFrame = CFrame.new(pos) })
	Debris:AddItem(h, life)
	return h
end

-- Per-frame animation for effects made of many parts
type Job = { start: number, duration: number, fn: (number) -> (), done: (() -> ())? }
local jobs: { Job } = {}
function Effects.Animate(duration: number, fn: (number) -> (), done: (() -> ())?)
	table.insert(jobs, { start = os.clock(), duration = math.max(duration, 0.001), fn = fn, done = done })
end

-- A part for a hero's own effect (glowing, no collisions, lives in the FX folder)
Effects.Part = part

-- Swing arc, like from a sword or a chainsaw.
-- cf = arc center; the arc lies in the XZ plane of this CFrame and goes from the right (+X) through the front (-Z) to the left.
-- Roll cf around Z (CFrame.Angles(0, 0, angle)) for a diagonal swing; dir = -1 goes left to right.
function Effects.Slash(cf: CFrame, radius: number, color: Color3, duration: number?, arcDeg: number?, width: number?, dir: number?)
	local life = duration or 0.3
	local arc = math.rad(arcDeg or 150)
	local w = width or 0.55
	local n = 14
	local list: { { p: Part, i: number, w: number } } = {}
	for layer = 1, 2 do
		local r = if layer == 1 then radius else radius - w * 0.25
		for i = 1, n do
			local k = if (dir or 1) > 0 then i else n + 1 - i
			local t0 = math.pi / 2 - arc / 2 + arc * (k - 1) / n
			local t1 = math.pi / 2 - arc / 2 + arc * k / n
			local tm = (t0 + t1) / 2
			local pos = Vector3.new(r * math.cos(tm), (layer - 1) * 0.04, -r * math.sin(tm))
			local tangent = Vector3.new(-math.sin(tm), 0, -math.cos(tm))
			local len = 2 * r * math.sin((t1 - t0) / 2) + 0.08
			local taper = 0.3 + 0.7 * math.sin(math.pi * i / (n + 1))
			local segW = (if layer == 1 then w else w * 0.42) * taper
			local p = part({
				Size = Vector3.new(segW, 0.1, len),
				CFrame = cf * CFrame.lookAt(pos, pos + tangent),
				Color = if layer == 1 then color else WHITE,
				Transparency = 1,
			})
			table.insert(list, { p = p, i = i, w = segW })
		end
	end
	Effects.Animate(life, function(a)
		for _, s in list do
			local appear = (s.i - 1) / n * 0.3
			if a < appear then
				s.p.Transparency = 1
			else
				local k = (a - appear) / (1 - appear)
				s.p.Transparency = 0.05 + 0.95 * k * k
				s.p.Size = Vector3.new(s.w * (1 - 0.6 * k), 0.1, s.p.Size.Z)
			end
		end
	end, function()
		for _, s in list do
			s.p:Destroy()
		end
	end)
end

---------------------------------------------------------------------
-- Sound
---------------------------------------------------------------------
function Effects.Sound(id: string?, at: any, volume: number?, pitch: number?): Sound?
	if not id or id == "" then
		return nil
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 0.7
	s.PlaybackSpeed = (pitch or 1) * (0.94 + math.random() * 0.12)
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 15
	s.RollOffMaxDistance = 260
	if typeof(at) == "Vector3" then
		s.Parent = holderAt(at, 8)
	elseif typeof(at) == "Instance" then
		s.Parent = at
	else
		s.Parent = folder
	end
	s:Play()
	Debris:AddItem(s, 8)
	return s
end

---------------------------------------------------------------------
-- Particles
---------------------------------------------------------------------
local PRESETS: { [string]: { [string]: any } } = {
	Fire = {
		Texture = TEX.Fire,
		Size = NS({ KP(0, 2.2), KP(1, 0.3) }),
		Transparency = NS({ KP(0, 0.1), KP(1, 1) }),
		Lifetime = NumberRange.new(0.35, 0.65),
		Speed = NumberRange.new(6, 16),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 4,
		Acceleration = Vector3.new(0, 10, 0),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-200, 200),
		LightEmission = 1,
		Color = ColorSequence.new(Color3.fromRGB(255, 220, 90), Color3.fromRGB(255, 90, 20)),
	},
	Embers = {
		Texture = TEX.FireSparks,
		Size = NS({ KP(0, 0.6), KP(1, 0) }),
		Lifetime = NumberRange.new(0.5, 1),
		Speed = NumberRange.new(4, 12),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 2,
		Acceleration = Vector3.new(0, 6, 0),
		LightEmission = 1,
		Color = ColorSequence.new(Color3.fromRGB(255, 200, 80)),
	},
	Spark = {
		Texture = TEX.Spark,
		Size = NS({ KP(0, 0.8), KP(1, 0) }),
		Lifetime = NumberRange.new(0.25, 0.5),
		Speed = NumberRange.new(22, 45),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 7,
		LightEmission = 1,
		Rotation = NumberRange.new(0, 360),
		Color = ColorSequence.new(WHITE),
	},
	Smoke = {
		Texture = TEX.Smoke,
		Size = NS({ KP(0, 2.5), KP(1, 7) }),
		Transparency = NS({ KP(0, 0.45), KP(1, 1) }),
		Lifetime = NumberRange.new(0.9, 1.6),
		Speed = NumberRange.new(5, 12),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 3,
		Acceleration = Vector3.new(0, 3, 0),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-40, 40),
		LightEmission = 0,
		Color = ColorSequence.new(Color3.fromRGB(70, 66, 72)),
	},
	Mist = {
		Texture = TEX.Smoke,
		Size = NS({ KP(0, 2), KP(1, 5) }),
		Transparency = NS({ KP(0, 0.5), KP(1, 1) }),
		Lifetime = NumberRange.new(0.8, 1.4),
		Speed = NumberRange.new(3, 9),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 3,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-40, 40),
		LightEmission = 0.5,
		Color = ColorSequence.new(Color3.fromRGB(225, 248, 255), Color3.fromRGB(140, 210, 255)),
	},
	Snow = {
		Texture = TEX.Spark,
		Size = NS({ KP(0, 0.5), KP(1, 0) }),
		Lifetime = NumberRange.new(0.8, 1.6),
		Speed = NumberRange.new(8, 22),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 3,
		Acceleration = Vector3.new(0, -6, 0),
		LightEmission = 1,
		Color = ColorSequence.new(WHITE),
	},
	Core = {
		Texture = TEX.Core,
		Size = NS({ KP(0, 3), KP(1, 12) }),
		Transparency = NS({ KP(0, 0), KP(1, 1) }),
		Lifetime = NumberRange.new(0.25, 0.35),
		Speed = NumberRange.new(0, 0),
		LightEmission = 1,
		Rotation = NumberRange.new(0, 360),
	},
	Shock = {
		Texture = TEX.Shock,
		Size = NS({ KP(0, 2), KP(1, 16) }),
		Transparency = NS({ KP(0, 0.1), KP(1, 1) }),
		Lifetime = NumberRange.new(0.3, 0.4),
		Speed = NumberRange.new(0, 0),
		LightEmission = 1,
	},
}

local function scaleNS(ns: NumberSequence, k: number): NumberSequence
	local kps = {}
	for _, kp in ns.Keypoints do
		table.insert(kps, KP(kp.Time, kp.Value * k, kp.Envelope * k))
	end
	return NS(kps)
end

local function makeEmitter(preset: string, overrides: { [string]: any }?): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	for k, v in PRESETS[preset] or PRESETS.Spark do
		(e :: any)[k] = v
	end
	if overrides then
		for k, v in overrides do
			if k == "Scale" then
				e.Size = scaleNS(e.Size, v)
			elseif k == "Color" and typeof(v) == "Color3" then
				e.Color = ColorSequence.new(v)
			else
				(e :: any)[k] = v
			end
		end
	end
	return e
end

-- One-time particle burst
function Effects.Emit(at: any, preset: string, count: number, overrides: { [string]: any }?)
	local e = makeEmitter(preset, overrides)
	local life = e.Lifetime.Max + 0.3
	if typeof(at) == "Vector3" then
		e.Parent = holderAt(at, life)
	else
		e.Parent = at
		Debris:AddItem(e, life)
	end
	e:Emit(count)
	return e
end

-- Continuous particle stream on a part (projectiles, auras)
function Effects.Attach(target: Instance, preset: string, overrides: { [string]: any }?): ParticleEmitter
	local e = makeEmitter(preset, overrides)
	e.Enabled = true
	e.Parent = target
	return e
end

---------------------------------------------------------------------
-- Simple shapes
---------------------------------------------------------------------
function Effects.Light(pos: Vector3, color: Color3, range: number, brightness: number, duration: number)
	local h = holderAt(pos, duration + 0.1)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Parent = h
	tween(l, duration, { Brightness = 0 })
end

function Effects.Sphere(pos: Vector3, s0: number, s1: number, color: Color3, duration: number, tr0: number?): Part
	local p = part({
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * s0,
		CFrame = CFrame.new(pos),
		Color = color,
		Transparency = tr0 or 0.2,
	})
	tween(p, duration, { Size = Vector3.one * s1, Transparency = 1 })
	Debris:AddItem(p, duration + 0.05)
	return p
end

-- Glowing ball projectile (core + shell + light + trail)
function Effects.Ball(pos: Vector3, size: number, color: Color3, opts: { [string]: any }?): Part
	local o = opts or {}
	local core = part({
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * size * 0.62,
		CFrame = CFrame.new(pos),
		Color = o.Glow or color,
	})
	local shell = part({
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * size,
		CFrame = CFrame.new(pos),
		Color = color,
		Transparency = 0.45,
		Anchored = false,
		Massless = true,
		Parent = core,
	})
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = core
	weld.Part1 = shell
	weld.Parent = core
	if o.Light then
		local l = Instance.new("PointLight")
		l.Color = color
		l.Range = o.Light
		l.Brightness = 3
		l.Parent = core
	end
	if o.Trail then
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, size * 0.35, 0)
		a0.Parent = core
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -size * 0.35, 0)
		a1.Parent = core
		local tr = Instance.new("Trail")
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.Lifetime = 0.22
		tr.LightEmission = 1
		tr.FaceCamera = true
		tr.Color = ColorSequence.new(o.Trail)
		tr.Transparency = NS({ KP(0, 0.15), KP(1, 1) })
		tr.WidthScale = NS({ KP(0, 1), KP(1, 0.1) })
		tr.Parent = core
	end
	return core
end

-- Ice crystal projectile, stretched along the flight direction
function Effects.Shard(pos: Vector3, dir: Vector3, color: Color3, length: number): Part
	local cf = CFrame.lookAt(pos, pos + dir) * CFrame.Angles(0, 0, math.rad(45))
	local core = part({ Size = Vector3.new(0.35, 0.35, length * 0.9), CFrame = cf, Color = WHITE })
	local shell = part({
		Size = Vector3.new(0.85, 0.85, length),
		CFrame = cf,
		Color = color,
		Material = Enum.Material.Glass,
		Transparency = 0.25,
		Anchored = false,
		Massless = true,
		Parent = core,
	})
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = core
	weld.Part1 = shell
	weld.Parent = core
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = 8
	l.Brightness = 2
	l.Parent = core
	return core
end

-- Ring of glowing pieces (shockwave on the ground)
function Effects.Ring(pos: Vector3, r0: number, r1: number, color: Color3, duration: number, thickness: number?, height: number?)
	local th0 = thickness or 1
	local h = height or 0.4
	local n = 28
	local segs = {}
	for i = 1, n do
		segs[i] = part({ Color = color, Size = Vector3.one * 0.1, CFrame = CFrame.new(pos) })
	end
	local base = CFrame.new(pos)
	Effects.Animate(duration, function(a)
		local e = 1 - (1 - a) ^ 3
		local r = r0 + (r1 - r0) * e
		local len = 2 * math.pi * math.max(r, 0.2) / n * 1.15
		local th = th0 * (1 - a * 0.7)
		for i, s in segs do
			local ang = (i / n) * math.pi * 2
			s.Size = Vector3.new(len, h, th)
			s.CFrame = base * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, -r)
			s.Transparency = 0.05 + 0.95 * a ^ 1.5
		end
	end, function()
		for _, s in segs do
			s:Destroy()
		end
	end)
end

-- Lightning from jagged segments (white core + colored glow)
function Effects.Bolt(from: Vector3, to: Vector3, color: Color3, width: number, duration: number, branches: number?)
	local parts: { Part } = {}
	local function chain(a: Vector3, b: Vector3, w: number, jitter: number, segments: number?)
		local dir = b - a
		local len = dir.Magnitude
		if len < 0.1 then
			return
		end
		local n = segments or math.clamp(math.floor(len / 5), 3, 14)
		local up = if math.abs(dir.Unit.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
		local side1 = dir:Cross(up).Unit
		local side2 = dir:Cross(side1).Unit
		local prev = a
		for i = 1, n do
			local p = b
			if i < n then
				p = a + dir * (i / n) + side1 * (math.random() - 0.5) * 2 * jitter + side2 * (math.random() - 0.5) * 2 * jitter
			end
			local seg = p - prev
			local cf = CFrame.lookAt((prev + p) / 2, p)
			table.insert(parts, part({ Size = Vector3.new(w, w, seg.Magnitude + w * 0.5), CFrame = cf, Color = WHITE }))
			table.insert(parts, part({ Size = Vector3.new(w * 2.6, w * 2.6, seg.Magnitude + w), CFrame = cf, Color = color, Transparency = 0.55 }))
			prev = p
		end
	end
	local total = (to - from).Magnitude
	chain(from, to, width, math.min(total * 0.08, 4))
	for _ = 1, branches or 0 do
		local start = from:Lerp(to, 0.2 + math.random() * 0.6)
		local dir = ((to - from).Unit + randomUnit() * 1.2).Unit
		chain(start, start + dir * total * (0.12 + math.random() * 0.18), width * 0.5, 1.5, 4)
	end
	Effects.Animate(duration, function(a)
		local flick = if a < 0.6 and math.random() < 0.3 then 0.6 else 0
		for i, p in parts do
			local base = if i % 2 == 0 then 0.55 else 0
			p.Transparency = math.min(1, base + flick + a * a * (1 - base))
		end
	end, function()
		for _, p in parts do
			p:Destroy()
		end
	end)
end

---------------------------------------------------------------------
-- Big effects
---------------------------------------------------------------------
function Effects.Explosion(pos: Vector3, color: Color3, color2: Color3, size: number)
	Effects.Burst("HeavyHit", pos, math.clamp(size / 12, 0.8, 2.5))
	Effects.Sphere(pos, size * 0.2, size, color2, 0.3, 0)
	Effects.Sphere(pos, size * 0.3, size * 1.25, color, 0.45, 0.35)
	Effects.Emit(pos, "Fire", math.floor(size * 1.5), {
		Color = ColorSequence.new(color2, color),
		Scale = size / 10,
		Speed = NumberRange.new(size * 0.6, size * 1.4),
	})
	Effects.Emit(pos, "Smoke", math.floor(size * 0.6), { Scale = size / 12, Speed = NumberRange.new(size * 0.3, size * 0.8) })
	Effects.Emit(pos, "Spark", math.floor(size * 1.2), {
		Color = ColorSequence.new(color2),
		Speed = NumberRange.new(size * 1.5, size * 3),
	})
	Effects.Emit(pos, "Core", 2, { Color = ColorSequence.new(color2, color), Scale = size / 8 })
	Effects.Light(pos, color, size * 2, 6, 0.4)
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true

local function groundAt(pos: Vector3): (Vector3, Color3, Enum.Material)
	groundParams.FilterDescendantsInstances = { folder }
	local ray = workspace:Raycast(pos + Vector3.new(0, 5, 0), Vector3.new(0, -14, 0), groundParams)
	if not ray then
		return pos, Color3.fromRGB(140, 120, 100), Enum.Material.Slate
	end
	local color
	if ray.Instance:IsA("Terrain") then
		color = workspace.Terrain:GetMaterialColor(ray.Material)
	else
		color = (ray.Instance :: BasePart).Color
	end
	return ray.Position, color, ray.Material
end

-- Rocks bursting out of the ground in a circle
function Effects.Rocks(pos: Vector3, radius: number, count: number, duration: number?)
	local life = duration or 1.4
	local ground, color, material = groundAt(pos)
	for i = 1, count do
		local ang = (i / count) * math.pi * 2 + math.random() * 0.3
		local r = radius * (0.85 + math.random() * 0.3)
		local s = 1.2 + math.random() * 1.6
		local rock = part({
			Material = Enum.Material.Slate,
			Color = color,
			Size = Vector3.new(s, s * 0.8, s),
			CastShadow = true,
			CFrame = CFrame.new(ground + Vector3.new(math.cos(ang) * r, -s, math.sin(ang) * r))
				* CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
		})
		pcall(function()
			rock.Material = material
		end)
		local up = rock.CFrame + Vector3.new(0, s * 0.9, 0)
		tween(rock, 0.12, { CFrame = up }, Enum.EasingStyle.Back)
		task.delay(life, function()
			tween(rock, 0.5, { CFrame = up - Vector3.new(0, s * 1.6, 0), Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
		Debris:AddItem(rock, life + 0.6)
	end
	Effects.Emit(ground, "Smoke", count, { Color = ColorSequence.new(color), Scale = 0.8, Speed = NumberRange.new(6, 14) })
end

-- Ice spikes growing out of the ground in a circle
function Effects.Spikes(pos: Vector3, r0: number, r1: number, count: number, color: Color3, duration: number?)
	local life = duration or 1.5
	for _ = 1, count do
		local ang = math.random() * math.pi * 2
		local r = r0 + (r1 - r0) * math.random()
		local delay = (r - r0) / math.max(r1 - r0, 0.1) * 0.3
		task.delay(delay, function()
			local h = 3 + math.random() * 4
			local w = 0.8 + math.random() * 0.9
			local base = pos + Vector3.new(math.cos(ang) * r, 0, math.sin(ang) * r)
			local cf = CFrame.new(base)
				* CFrame.Angles(math.rad(math.random(-25, 25)), math.random() * 6, math.rad(math.random(-25, 25)))
			local final = cf * CFrame.new(0, h * 0.35, 0)
			local spike = part({
				Material = Enum.Material.Glass,
				Color = color,
				Transparency = 0.15,
				Reflectance = 0.2,
				Size = Vector3.new(w, h, w),
				CFrame = cf * CFrame.new(0, -h * 0.6, 0),
				CastShadow = true,
			})
			local inner = part({
				Color = WHITE,
				Transparency = 0.4,
				Size = Vector3.new(w * 0.4, h * 0.9, w * 0.4),
				CFrame = spike.CFrame,
			})
			tween(spike, 0.12, { CFrame = final }, Enum.EasingStyle.Back)
			tween(inner, 0.12, { CFrame = final }, Enum.EasingStyle.Back)
			task.delay(life - delay, function()
				Effects.Shards(final.Position, color, 3, 14)
				spike:Destroy()
				inner:Destroy()
			end)
		end)
	end
end

-- Shards flying in every direction
function Effects.Shards(pos: Vector3, color: Color3, count: number, speed: number?)
	local sp = speed or 20
	for _ = 1, count do
		local s = part({
			Material = Enum.Material.Glass,
			Color = color,
			Transparency = 0.2,
			Size = Vector3.new(0.3 + math.random() * 0.4, 0.3 + math.random() * 0.4, 0.6 + math.random() * 0.8),
			CFrame = CFrame.new(pos) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
			Anchored = false,
		})
		s.AssemblyLinearVelocity = randomUnit() * sp * (0.5 + math.random()) + Vector3.new(0, sp * 0.5, 0)
		s.AssemblyAngularVelocity = randomUnit() * 12
		tween(s, 1.1, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		Debris:AddItem(s, 1.15)
	end
end

-- Ghost copy of a character (after a dash)
function Effects.Afterimage(char: Model, color: Color3, duration: number?, transparency: number?)
	local life = duration or 0.4
	for _, d in char:GetDescendants() do
		if not d:IsA("BasePart") or d.Name == "HumanoidRootPart" or d.Transparency > 0.9 then
			continue
		end
		local ok, c = pcall(function()
			local was = d.Archivable
			d.Archivable = true
			local copy = d:Clone()
			d.Archivable = was
			return copy
		end)
		if not ok or not c then
			continue
		end
		for _, ch in c:GetChildren() do
			if ch:IsA("SpecialMesh") then
				ch.TextureId = ""
			elseif not ch:IsA("DataModelMesh") then
				ch:Destroy()
			end
		end
		c.Anchored = true
		c.CanCollide = false
		c.CanQuery = false
		c.CanTouch = false
		c.CastShadow = false
		c.Material = Enum.Material.Neon
		c.Color = color
		c.Transparency = transparency or 0.4
		if c:IsA("MeshPart") then
			pcall(function()
				c.TextureID = ""
			end)
		end
		c.Parent = folder
		tween(c, life, { Transparency = 1 })
		Debris:AddItem(c, life + 0.05)
	end
end

-- Particles pulled into a point (charging up)
function Effects.Gather(pos: Vector3, color: Color3, duration: number, radius: number?)
	local r = radius or 10
	local holder = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * r * 2, CFrame = CFrame.new(pos), Transparency = 1 })
	local e = Instance.new("ParticleEmitter")
	e.Texture = TEX.Spark
	e.Shape = Enum.ParticleEmitterShape.Sphere
	e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	e.Speed = NumberRange.new(r * 1.8, r * 2.3)
	e.Lifetime = NumberRange.new(0.35, 0.45)
	e.Rate = 140
	e.LightEmission = 1
	e.Color = ColorSequence.new(color)
	e.Size = NS({ KP(0, 0.2), KP(0.5, 0.9), KP(1, 0.1) })
	e.Parent = holder
	local glow = part({ Shape = Enum.PartType.Ball, Size = Vector3.one, CFrame = CFrame.new(pos), Color = color, Transparency = 0.6 })
	tween(glow, duration, { Size = Vector3.one * 6, Transparency = 0.25 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(duration, function()
		e.Enabled = false
		glow:Destroy()
	end)
	Debris:AddItem(holder, duration + 0.6)
end

-- Storm cloud
function Effects.Cloud(pos: Vector3, color: Color3, duration: number)
	local holder = part({ Size = Vector3.new(18, 2, 18), CFrame = CFrame.new(pos), Transparency = 1 })
	local e = makeEmitter("Smoke", {
		Color = ColorSequence.new(color),
		Scale = 2.4,
		Speed = NumberRange.new(1, 3),
		Lifetime = NumberRange.new(duration * 0.7, duration),
		Transparency = NS({ KP(0, 1), KP(0.2, 0.25), KP(0.8, 0.35), KP(1, 1) }),
		Acceleration = Vector3.zero,
	})
	e.Parent = holder
	e:Emit(28)
	Debris:AddItem(holder, duration + 0.3)
end

-- Ice block around a frozen character
function Effects.IceBlock(char: Model, color: Color3, duration: number)
	local cf, size = char:GetBoundingBox()
	local block = part({
		Material = Enum.Material.Ice,
		Color = color,
		Transparency = 1,
		Reflectance = 0.15,
		Size = size + Vector3.new(1.2, 0.6, 1.2),
		CFrame = cf,
		CastShadow = true,
	})
	tween(block, 0.15, { Transparency = 0.35 })
	task.delay(duration, function()
		if block.Parent then
			Effects.Shards(block.Position, color, 14, 22)
			block:Destroy()
		end
	end)
end

-- Hit spark
-- Artist-made burst from ReplicatedStorage.VFX (Hit / HeavyHit / SlashHit):
-- clones its particle emitters at a point and emits each one EmitCount times.
local vfxLib: Instance? = ReplicatedStorage:WaitForChild("VFX", 10)
function Effects.Burst(name: string, at: Vector3, scale: number?)
	local src = vfxLib and vfxLib:FindFirstChild(name)
	if not src then
		return
	end
	local att = Instance.new("Attachment")
	att.Parent = holderAt(at, 2)
	for _, e in src:GetChildren() do
		if e:IsA("ParticleEmitter") then
			local c = e:Clone()
			if scale and scale ~= 1 then
				c.Size = scaleNS(c.Size, scale)
			end
			c.Parent = att
			c:Emit(c:GetAttribute("EmitCount") or 5)
		end
	end
end

-- White smoke puff where a knockdown hit lands
function Effects.Puff(pos: Vector3, scale: number?)
	local k = scale or 1
	Effects.Emit(pos, "Smoke", math.floor(14 * k), {
		Color = ColorSequence.new(WHITE, Color3.fromRGB(215, 215, 225)),
		Size = NS({ KP(0, 1.4 * k), KP(1, 4.4 * k) }),
		Transparency = NS({ KP(0, 0.05), KP(0.5, 0.45), KP(1, 1) }),
		Lifetime = NumberRange.new(0.22, 0.45),
		Speed = NumberRange.new(20 * k, 36 * k),
		Drag = 9,
		Acceleration = Vector3.zero,
		LightEmission = 0.25,
	})
end

-- A knocked-down body flying away: a white wind streak behind it, then a dust burst,
-- a ring and a thud where it first hits the ground
function Effects.KnockFlight(char: Model, delay: number?)
	task.delay(delay or 0, function()
		local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
		if not torso or not torso:IsA("BasePart") then
			return
		end
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, 0.55, 0)
		a0.Parent = torso
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -0.55, 0)
		a1.Parent = torso
		local trail = Instance.new("Trail")
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.FaceCamera = true
		trail.Lifetime = 0.22
		trail.MinLength = 0.1
		trail.LightEmission = 0.5
		trail.Color = ColorSequence.new(WHITE)
		trail.Transparency = NS({ KP(0, 0.3), KP(1, 1) })
		trail.WidthScale = NS({ KP(0, 1), KP(1, 0.3) })
		trail.Parent = torso
		Debris:AddItem(trail, 0.75)
		Debris:AddItem(a0, 0.75)
		Debris:AddItem(a1, 0.75)
		Effects.Sound(Config.Sounds.Swing, torso, 0.55, 0.65)

		-- the first time the body comes down to the ground
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { char, folder }
		local start = os.clock()
		local conn: RBXScriptConnection
		conn = RunService.Heartbeat:Connect(function()
			local age = os.clock() - start
			if not torso.Parent or age > 1.6 then
				conn:Disconnect()
				return
			end
			if age < 0.15 then
				return
			end
			local hit = workspace:Raycast(torso.Position, Vector3.new(0, -2.4, 0), params)
			if not hit then
				return
			end
			conn:Disconnect()
			local p, groundColor = groundAt(hit.Position)
			local dust = groundColor:Lerp(WHITE, 0.4)
			Effects.Emit(p + Vector3.new(0, 0.5, 0), "Smoke", 12, {
				Color = ColorSequence.new(dust),
				Size = NS({ KP(0, 1.6), KP(1, 5.5) }),
				Transparency = NS({ KP(0, 0.25), KP(1, 1) }),
				Lifetime = NumberRange.new(0.5, 0.9),
				Speed = NumberRange.new(10, 20),
				SpreadAngle = Vector2.new(180, 20),
				Drag = 5,
				Acceleration = Vector3.new(0, 2, 0),
			})
			Effects.Ring(p + Vector3.new(0, 0.2, 0), 1, 7, dust, 0.35, 0.4, 0.2)
			Effects.Rocks(p, 2.6, 6, 1.2)
			Effects.Sound(Config.Sounds.PunchHeavy, p, 0.55, 0.6)
			Effects.Shake(0.3, 0.15, p)
		end)
	end)
end

-- Hit spark: an anime-style star burst, heavier on knockdowns
function Effects.Impact(pos: Vector3, color: Color3?, heavy: boolean?, slash: boolean?)
	local c = color or WHITE
	Effects.Burst(if slash then "SlashHit" elseif heavy then "HeavyHit" else "Hit", pos, if heavy then 1.2 else 1)
	Effects.Light(pos, c, if heavy then 16 else 10, if heavy then 4 else 2.5, 0.12)
	if heavy then
		Effects.Ring(pos, 1, 9, c, 0.3, 0.5, 0.3)
	end
end

-- Pillar of light (hero picked)
function Effects.Pillar(pos: Vector3, color: Color3, duration: number, height: number?, width: number?)
	local h = height or 40
	local w = width or 7
	local cf = CFrame.new(pos + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	local outer = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, w, w), CFrame = cf, Color = color, Transparency = 0.3 })
	local inner = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, w * 0.4, w * 0.4), CFrame = cf, Color = WHITE, Transparency = 0.1 })
	tween(outer, duration, { Size = Vector3.new(h, 0.2, 0.2), Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tween(inner, duration, { Size = Vector3.new(h, 0.1, 0.1), Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Debris:AddItem(outer, duration + 0.05)
	Debris:AddItem(inner, duration + 0.05)
end

-- Stars spinning above a stunned head
local starState: { [Model]: { untilT: number } } = {}
function Effects.StunStars(char: Model, duration: number)
	local head = char:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local existing = starState[char]
	if existing then
		existing.untilT = math.max(existing.untilT, os.clock() + duration)
		return
	end
	local st = { untilT = os.clock() + duration }
	starState[char] = st
	local stars = {}
	for i = 1, 3 do
		stars[i] = part({
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 0.5,
			Color = Color3.fromRGB(255, 232, 90),
			CFrame = head.CFrame,
		})
	end
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local hum = char:FindFirstChildOfClass("Humanoid")
		if now > st.untilT or not head.Parent or not hum or hum.Health <= 0 then
			conn:Disconnect()
			starState[char] = nil
			for _, s in stars do
				s:Destroy()
			end
			return
		end
		local t = now * 6
		local center = head.Position + Vector3.new(0, 1.4, 0)
		for i, s in stars do
			local ang = t + i * (math.pi * 2 / 3)
			s.CFrame = CFrame.new(center + Vector3.new(math.cos(ang) * 1.3, math.sin(t * 2 + i) * 0.15, math.sin(ang) * 1.3))
		end
	end)
end

-- Floating damage number
function Effects.DamageNumber(pos: Vector3, amount: number, color: Color3?, big: boolean?)
	if not Settings.DamageNumbers then
		return
	end
	local offset = Vector3.new((math.random() - 0.5) * 2.4, 2.2 + math.random() * 0.6, (math.random() - 0.5) * 2.4)
	local h = holderAt(pos + offset, 1.1)
	local gui = Instance.new("BillboardGui")
	gui.Size = if big then UDim2.fromOffset(150, 74) else UDim2.fromOffset(104, 52)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 140
	gui.Parent = h
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = Config.Fonts.Comic
	label.TextScaled = true
	label.Text = tostring(math.floor(amount + 0.5))
	label.TextColor3 = color or Color3.fromRGB(255, 236, 120)
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = if big then 4 else 3
	stroke.Color = Color3.fromRGB(30, 8, 12)
	stroke.Parent = label
	local scale = Instance.new("UIScale")
	scale.Scale = 0.2
	scale.Parent = label
	tween(scale, 0.12, { Scale = if big then 1.35 else 1.15 }, Enum.EasingStyle.Back)
	task.delay(0.14, function()
		tween(scale, 0.2, { Scale = 1 })
	end)
	tween(gui, 0.9, { StudsOffsetWorldSpace = Vector3.new(0, 2.5, 0) })
	task.delay(0.5, function()
		tween(label, 0.45, { TextTransparency = 1 })
		tween(stroke, 0.45, { Transparency = 1 })
	end)
end

---------------------------------------------------------------------
-- Screen: shake, freeze frame, flashes, speed lines
---------------------------------------------------------------------
local shakeAmp, shakeEnd, shakeDur = 0, 0, 0.001

function Effects.Shake(amp: number, duration: number, pos: Vector3?)
	if not Settings.Shake then
		return
	end
	local a = amp
	if pos then
		local cam = workspace.CurrentCamera
		local d = (cam.Focus.Position - pos).Magnitude
		a *= math.clamp(1 - d / 90, 0, 1)
	end
	if a <= 0.02 then
		return
	end
	local now = os.clock()
	local current = if now < shakeEnd then shakeAmp * (shakeEnd - now) / shakeDur else 0
	if a >= current then
		shakeAmp = a
		shakeDur = duration
		shakeEnd = now + duration
	end
end

RunService:BindToRenderStep("HeroArenaShake", Enum.RenderPriority.Camera.Value + 1, function()
	local now = os.clock()
	if now < shakeEnd then
		local k = (shakeEnd - now) / shakeDur
		local a = shakeAmp * k * k
		local t = now * 38
		local cam = workspace.CurrentCamera
		cam.CFrame = cam.CFrame
			* CFrame.new(math.noise(t, 0.3) * a, math.noise(0.7, t) * a, 0)
			* CFrame.Angles(0, 0, math.noise(t, t * 0.5) * a * 0.03)
	end
end)

local impactCC = Instance.new("ColorCorrectionEffect")
impactCC.Name = "ImpactFrame"
impactCC.Enabled = false
impactCC.Saturation = -1
impactCC.Contrast = 1.8
impactCC.Brightness = -0.05
impactCC.Parent = Lighting
local impactToken = 0

-- Black-and-white anime freeze frame on a heavy hit
function Effects.ImpactFrame(duration: number?)
	if not Settings.Flashes then
		return
	end
	impactToken += 1
	local my = impactToken
	impactCC.Enabled = true
	task.delay(duration or 0.06, function()
		if impactToken == my then
			impactCC.Enabled = false
		end
	end)
end

local screen = Instance.new("ScreenGui")
screen.Name = "FXScreen"
screen.IgnoreGuiInset = true
screen.ResetOnSpawn = false
screen.DisplayOrder = 3
screen.Parent = player:WaitForChild("PlayerGui")

function Effects.ScreenFlash(color: Color3, transparency: number, duration: number)
	if not Settings.Flashes then
		return
	end
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency
	f.BorderSizePixel = 0
	f.Parent = screen
	tween(f, duration, { BackgroundTransparency = 1 })
	Debris:AddItem(f, duration + 0.05)
end

-- Anime speed lines from the screen center
function Effects.SpeedLines(duration: number, color: Color3?)
	local holder = Instance.new("Frame")
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundTransparency = 1
	holder.Parent = screen
	local diag = workspace.CurrentCamera.ViewportSize.Magnitude
	local stop = os.clock() + duration
	task.spawn(function()
		while os.clock() < stop do
			for _ = 1, 7 do
				local ang = math.random() * math.pi * 2
				local len = diag * (0.1 + math.random() * 0.16)
				local r0 = diag * 0.3
				local line = Instance.new("Frame")
				line.AnchorPoint = Vector2.new(0.5, 0.5)
				line.BorderSizePixel = 0
				line.BackgroundColor3 = color or WHITE
				line.BackgroundTransparency = 0.2
				line.Size = UDim2.fromOffset(len, math.random(2, 4))
				line.Rotation = math.deg(ang)
				local function at(r: number): UDim2
					return UDim2.new(0.5, math.cos(ang) * r, 0.5, math.sin(ang) * r)
				end
				line.Position = at(r0 + len / 2)
				line.Parent = holder
				tween(line, 0.22, { Position = at(r0 + len / 2 + diag * 0.14), BackgroundTransparency = 1 })
				Debris:AddItem(line, 0.25)
			end
			task.wait(0.03)
		end
		task.wait(0.3)
		holder:Destroy()
	end)
end

-- Protection after a knockdown: the character flickers white while it can't be hit
function Effects.Protect(char: Model, duration: number)
	local old = char:FindFirstChild("ProtectGlow")
	if old then
		old:Destroy()
	end
	local h = Instance.new("Highlight")
	h.Name = "ProtectGlow"
	h.FillColor = Color3.fromRGB(200, 230, 255)
	h.OutlineColor = WHITE
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = char
	Effects.Animate(duration, function(a)
		local pulse = 0.5 + 0.5 * math.sin(a * duration * 14)
		h.FillTransparency = 0.55 + 0.35 * pulse
		h.OutlineTransparency = 0.2 + 0.5 * pulse
	end, function()
		h:Destroy()
	end)
end

-- Huge full-screen text (ultimate names like "GIGA DRILL BREAK!!")
function Effects.BigText(text: string, color: Color3?, duration: number?)
	local life = duration or 1.1
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.36)
	label.Size = UDim2.fromScale(0.9, 0.16)
	label.BackgroundTransparency = 1
	label.FontFace = Config.Fonts.Title
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = WHITE
	label.Rotation = -6
	label.Parent = screen
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(WHITE, color or Color3.fromRGB(255, 210, 80))
	grad.Parent = label
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 6
	stroke.Color = Color3.fromRGB(20, 10, 30)
	stroke.Parent = label
	local scale = Instance.new("UIScale")
	scale.Scale = 2.2
	scale.Parent = label
	tween(scale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(life * 0.7, function()
		tween(label, life * 0.3, { TextTransparency = 1 })
		tween(stroke, life * 0.3, { Transparency = 1 })
	end)
	Debris:AddItem(label, life + 0.1)
end

---------------------------------------------------------------------
-- Projectiles: fly on each client in sync with the server
---------------------------------------------------------------------
type Proj = { visual: Instance, rot: CFrame, origin: Vector3, dir: Vector3, speed: number, range: number, t0: number, hero: string, kind: string }
local projectiles: { [number]: Proj } = {}

local function retire(visual: Instance)
	for _, d in visual:GetDescendants() do
		if d:IsA("ParticleEmitter") then
			d.Enabled = false
		elseif d:IsA("PointLight") then
			d.Enabled = false
		elseif d:IsA("BasePart") then
			d.Transparency = 1
		end
	end
	if visual:IsA("BasePart") then
		visual.Transparency = 1
	end
	Debris:AddItem(visual, 0.8)
end

function Effects.StartProjectile(id: number, visual: Instance, d: any)
	local rot = if visual:IsA("BasePart") then visual.CFrame.Rotation else (visual :: Model):GetPivot().Rotation
	projectiles[id] = {
		visual = visual,
		rot = rot,
		origin = d.Origin,
		dir = d.Dir,
		speed = d.Speed,
		range = d.Range,
		t0 = d.T0,
		hero = d.Hero,
		kind = d.Visual,
	}
end

function Effects.RedirectProjectile(d: any)
	local p = projectiles[d.Id]
	if p then
		p.origin, p.dir, p.range, p.t0 = d.Origin, d.Dir, d.Range, d.T0
	end
end

function Effects.EndProjectile(id: number): Proj?
	local p = projectiles[id]
	if p then
		projectiles[id] = nil
		retire(p.visual)
	end
	return p
end

RunService.RenderStepped:Connect(function()
	-- projectile flight
	local serverNow = workspace:GetServerTimeNow()
	for id, p in projectiles do
		local elapsed = serverNow - p.t0
		local dist = math.clamp(elapsed * p.speed, 0, p.range + 2)
		local cf = CFrame.new(p.origin + p.dir * dist) * p.rot
		if p.visual:IsA("BasePart") then
			(p.visual :: BasePart).CFrame = cf
		else
			(p.visual :: Model):PivotTo(cf)
		end
		if elapsed > p.range / p.speed + 1.5 then
			Effects.EndProjectile(id)
		end
	end
	-- per-frame effects
	local t = os.clock()
	for i = #jobs, 1, -1 do
		local j = jobs[i]
		local a = math.clamp((t - j.start) / j.duration, 0, 1)
		local ok, err = pcall(j.fn, a)
		if a >= 1 or not ok then
			table.remove(jobs, i)
			if not ok then
				warn("Effect error:", err)
			end
			if j.done then
				pcall(j.done)
			end
		end
	end
end)

return Effects
