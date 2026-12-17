-- AnimPlayer: проигрывает анимации из Shared.Anims на любых персонажах.
-- Каждый кадр (перед физикой) поворачивает суставы через joint.Transform.
-- Работает и со старыми суставами (Motor6D), и с новыми (AnimationConstraint).

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Anims = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Anims"))

local AnimPlayer = {}

local IDENTITY = CFrame.identity
local JOINT_NAMES = {
	Root = true,
	Waist = true,
	Neck = true,
	RightShoulder = true,
	RightElbow = true,
	RightWrist = true,
	LeftShoulder = true,
	LeftElbow = true,
	LeftWrist = true,
	RightHip = true,
	RightKnee = true,
	RightAnkle = true,
	LeftHip = true,
	LeftKnee = true,
	LeftAnkle = true,
}

local EASE = {
	Out = function(a: number): number
		return 1 - (1 - a) * (1 - a)
	end,
	In = function(a: number): number
		return a * a
	end,
	InOut = function(a: number): number
		if a < 0.5 then
			return 2 * a * a
		end
		return 1 - ((-2 * a + 2) ^ 2) / 2
	end,
}

type Track = { def: any, t: number, elapsed: number, speed: number }
type State = {
	joints: { [string]: any },
	jointCount: number,
	animator: Animator?,
	action: Track?,
	loop: Track?,
	loopUntil: number,
	from: { [string]: CFrame },
	fromT: number,
	fromDur: number,
	prev: { [string]: CFrame },
	freezePose: { [string]: CFrame }?,
	freezeUntil: number,
	pauseUntil: number,
}

local states: { [Model]: State } = {}

local function findJoints(char: Model): ({ [string]: any }, number)
	local joints = {}
	local count = 0
	for _, d in char:GetDescendants() do
		if not JOINT_NAMES[d.Name] then
			continue
		end
		-- новые суставы (AnimationConstraint) важнее старых (Motor6D)
		if d:IsA("AnimationConstraint") or (d:IsA("Motor6D") and joints[d.Name] == nil) then
			if joints[d.Name] == nil then
				count += 1
			end
			joints[d.Name] = d
		end
	end
	return joints, count
end

local function getState(char: Model?): State?
	if not char or not char.Parent then
		return nil
	end
	local s = states[char]
	if s then
		if s.jointCount < 10 then
			s.joints, s.jointCount = findJoints(char)
		end
		return s
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local joints, count = findJoints(char)
	local newState: State = {
		joints = joints,
		jointCount = count,
		animator = hum and hum:FindFirstChildOfClass("Animator"),
		action = nil,
		loop = nil,
		loopUntil = 0,
		from = {},
		fromT = 1,
		fromDur = 0,
		prev = {},
		freezePose = nil,
		freezeUntil = 0,
		pauseUntil = 0,
	}
	states[char] = newState
	char.AncestryChanged:Connect(function(_, parent)
		if not parent then
			states[char] = nil
		end
	end)
	return newState
end

-- Все суставы, которые двигает анимация
local function jointsOf(def: any): { string }
	if def._joints then
		return def._joints
	end
	local set = {}
	for _, key in def.Keys do
		for j in key[2] do
			set[j] = true
		end
	end
	local list = {}
	for j in set do
		table.insert(list, j)
	end
	def._joints = list
	return list
end

-- Поза одного сустава в момент t (если сустав не указан — остаётся как был)
local function sampleJoint(def: any, t: number, j: string, base: CFrame): CFrame
	local keys = def.Keys
	local n = #keys
	if t <= keys[1][1] then
		return keys[1][2][j] or base
	end
	if t >= keys[n][1] then
		return keys[n][2][j] or base
	end
	for i = 1, n - 1 do
		local k1 = keys[i + 1]
		if t <= k1[1] then
			local k0 = keys[i]
			local span = k1[1] - k0[1]
			local a = if span > 0 then (t - k0[1]) / span else 1
			local ease = k1[3] and EASE[k1[3]]
			if ease then
				a = ease(a)
			end
			return (k0[2][j] or base):Lerp(k1[2][j] or base, a)
		end
	end
	return base
end

-- снимок текущей позы для плавного перехода
local function snapshot(s: State)
	local from = {}
	for j, cf in s.prev do
		from[j] = cf
	end
	s.from = from
	s.fromT = 0
end

---------------------------------------------------------------------
-- API
---------------------------------------------------------------------
function AnimPlayer.Play(char: Model?, name: string, speed: number?)
	local def = Anims[name]
	local s = getState(char)
	if not def or not s then
		return
	end
	snapshot(s)
	s.fromDur = def.FadeIn or 0.05
	s.action = { def = def, t = 0, elapsed = 0, speed = speed or 1 }
end

function AnimPlayer.Loop(char: Model?, name: string, duration: number)
	local def = Anims[name]
	local s = getState(char)
	if not def or not s then
		return
	end
	if not s.loop or s.loop.def ~= def then
		s.loop = { def = def, t = 0, elapsed = 0, speed = 1 }
	end
	s.loopUntil = math.max(s.loopUntil, os.clock() + duration)
end

function AnimPlayer.StopLoop(char: Model?)
	local s = char and states[char]
	if s then
		s.loopUntil = math.min(s.loopUntil, os.clock())
	end
end

-- Застыть в текущей позе (заморозка)
function AnimPlayer.Freeze(char: Model?, duration: number)
	local s = getState(char)
	if not s then
		return
	end
	local pose = {}
	for name, joint in s.joints do
		pose[name] = s.prev[name] or joint.Transform
	end
	s.freezePose = pose
	s.freezeUntil = os.clock() + duration
end

-- Короткая пауза анимации при сильном ударе ("стоп-кадр")
function AnimPlayer.Pause(char: Model?, duration: number)
	local s = getState(char)
	if s then
		s.pauseUntil = math.max(s.pauseUntil, os.clock() + duration)
	end
end

function AnimPlayer.IsPlaying(char: Model?, name: string?): boolean
	local s = char and states[char]
	if not s or not s.action then
		return false
	end
	return name == nil or s.action.def == Anims[name]
end

---------------------------------------------------------------------
-- Каждый кадр
---------------------------------------------------------------------
local work: { [string]: boolean } = {}

local function update(dt: number)
	local now = os.clock()
	for char, s in states do
		if not char.Parent then
			states[char] = nil
			continue
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health <= 0 then
			states[char] = nil
			continue
		end
		local animator = s.animator
		if animator then
			local ok, throttled = pcall(function()
				return (animator :: any).EvaluationThrottled
			end)
			if ok and throttled then
				continue
			end
		end

		-- время анимаций
		local action = s.action
		if action then
			if now >= s.pauseUntil then
				action.t += dt * action.speed
			end
			if action.t >= action.def.Duration then
				s.action = nil
				action = nil
			end
		end
		local loop = s.loop
		if loop then
			loop.elapsed += dt
			loop.t = (loop.t + dt) % loop.def.Duration
			if now > s.loopUntil then
				s.loop = nil
				loop = nil
			end
		end
		if s.fromT < s.fromDur then
			s.fromT += dt
		end
		local frozen = s.freezePose ~= nil and now < s.freezeUntil
		if s.freezePose and not frozen then
			-- оттаяли: плавно возвращаемся
			s.from = s.freezePose :: any
			s.fromT = 0
			s.fromDur = 0.15
			s.freezePose = nil
		end
		local blending = s.fromT < s.fromDur

		if not action and not loop and not blending and not frozen and next(s.prev) == nil then
			continue
		end

		-- какие суставы трогаем в этот кадр
		table.clear(work)
		if action then
			for _, j in jointsOf(action.def) do
				work[j] = true
			end
		end
		if loop then
			for _, j in jointsOf(loop.def) do
				work[j] = true
			end
		end
		for j in s.prev do
			work[j] = true
		end
		if blending then
			for j in s.from do
				work[j] = true
			end
		end
		if frozen and s.freezePose then
			for j in s.freezePose do
				work[j] = true
			end
		end

		local loopW = 0
		if loop then
			local fadeIn = loop.def.FadeIn or 0.1
			local fadeOut = loop.def.FadeOut or 0.1
			loopW = math.clamp(loop.elapsed / fadeIn, 0, 1) * math.clamp((s.loopUntil - now) / fadeOut, 0, 1)
		end
		local actionW = 0
		if action then
			local fadeOut = action.def.FadeOut or 0.1
			actionW = math.clamp((action.def.Duration - action.t) / fadeOut, 0, 1)
		end

		local active = action ~= nil or loop ~= nil or blending or frozen
		for j in work do
			local joint = s.joints[j]
			if not joint or not joint.Parent then
				s.prev[j] = nil
				continue
			end
			-- поза от обычных анимаций Roblox (ходьба, прыжок). Если её никто не обновил — стоим ровно.
			local base = joint.Transform
			local last = s.prev[j]
			if last and base == last then
				base = IDENTITY
			end

			local target = base
			if loop and loopW > 0 then
				target = base:Lerp(sampleJoint(loop.def, loop.t, j, base), loopW)
			end
			if action and actionW > 0 then
				target = target:Lerp(sampleJoint(action.def, action.t, j, target), actionW)
			end
			if blending then
				local from = s.from[j] or base
				target = from:Lerp(target, math.clamp(s.fromT / s.fromDur, 0, 1))
			end
			if frozen and s.freezePose and s.freezePose[j] then
				target = s.freezePose[j]
			end

			joint.Transform = target
			if active then
				s.prev[j] = target
			else
				s.prev[j] = nil
			end
		end
	end
end

RunService.PreSimulation:Connect(update)

return AnimPlayer
