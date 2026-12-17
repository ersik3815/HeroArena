-- Emotes: the list for the emote wheel (B) and playing them on your own character.
-- Gestures and dances are Roblox's free default R15 emotes. They play on the character's
-- own Animator, so everyone else sees them too. Moving, jumping, taking damage or
-- attacking stops the emote.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local Emotes = {}

export type Emote = { Id: string, Name: string, Icon: string, Color: Color3, Loop: boolean? }

Emotes.List = {
	{ Id = "wave", Name = "Wave", Icon = "👋", Color = Color3.fromRGB(70, 150, 255) },
	{ Id = "point", Name = "Point", Icon = "👉", Color = Color3.fromRGB(40, 190, 170) },
	{ Id = "cheer", Name = "Cheer", Icon = "🙌", Color = Color3.fromRGB(240, 180, 40) },
	{ Id = "laugh", Name = "Laugh", Icon = "😂", Color = Color3.fromRGB(250, 120, 50) },
	{ Id = "dance", Name = "Dance", Icon = "💃", Color = Color3.fromRGB(240, 70, 150), Loop = true },
	{ Id = "dance2", Name = "Groove", Icon = "🕺", Color = Color3.fromRGB(150, 80, 240), Loop = true },
	{ Id = "dance3", Name = "Party", Icon = "🎶", Color = Color3.fromRGB(60, 200, 100), Loop = true },
	{ Id = "sit", Name = "Sit", Icon = "💺", Color = Color3.fromRGB(110, 120, 150) },
} :: { Emote }

-- Roblox's default emote animations, used only if the character's Animate script has none
local FALLBACK: { [string]: { number } } = {
	wave = { 507770239 },
	point = { 507770453 },
	cheer = { 507770677 },
	laugh = { 507770818 },
	dance = { 507771019, 507771955, 507772104 },
	dance2 = { 507776043, 507776720, 507776879 },
	dance3 = { 507777268, 507777451, 507777623 },
}

local track: AnimationTrack? = nil
local watch: RBXScriptConnection? = nil
local sitting = false
local playId = 0 -- bumps on every start and stop, so old callbacks know they are stale
local tracks: { [string]: AnimationTrack } = {}
local tracksFor: Instance? = nil

local function aliveHumanoid(): Humanoid?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		return hum
	end
	return nil
end

-- the animations of an emote: from the character's Animate script, else Roblox's defaults
local function animationsFor(char: Model, id: string): { Animation }
	local list = {}
	local animate = char:FindFirstChild("Animate")
	local set = animate and animate:FindFirstChild(id)
	if set then
		for _, a in set:GetChildren() do
			if a:IsA("Animation") and a.AnimationId ~= "" then
				table.insert(list, a)
			end
		end
	end
	if #list == 0 then
		for _, n in FALLBACK[id] or {} do
			local a = Instance.new("Animation")
			a.AnimationId = "rbxassetid://" .. n
			table.insert(list, a)
		end
	end
	return list
end

-- one track per animation per character (an Animator allows only so many)
local function loadTrack(hum: Humanoid, anim: Animation): AnimationTrack?
	if tracksFor ~= hum.Parent then
		table.clear(tracks)
		tracksFor = hum.Parent
	end
	local t = tracks[anim.AnimationId]
	if not t then
		local animator = hum:FindFirstChildOfClass("Animator")
		if not animator then
			return nil
		end
		t = animator:LoadAnimation(anim)
		tracks[anim.AnimationId] = t
	end
	return t
end

function Emotes.Stop()
	playId += 1
	if watch then
		watch:Disconnect()
		watch = nil
	end
	if track then
		local t = track
		track = nil
		t:Stop(0.25)
	end
	if sitting then
		sitting = false
		local hum = aliveHumanoid()
		if hum and hum.Sit then
			hum.Sit = false
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end
end

-- Starts an emote. Returns true, or false and why not: "moving" or "busy".
function Emotes.Play(e: Emote): (boolean, string?)
	local hum = aliveHumanoid()
	local char = hum and hum.Parent
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not char or not root or not root:IsA("BasePart") then
		return false, "busy"
	end
	if root.Anchored or (hum:GetAttribute("StunUntil") or 0) > workspace:GetServerTimeNow() then
		return false, "busy"
	end
	if hum.MoveDirection.Magnitude > 0.05 or hum.FloorMaterial == Enum.Material.Air then
		return false, "moving"
	end
	Emotes.Stop()
	if e.Id == "sit" then
		hum.Sit = true
		sitting = true
		return true
	end
	local anims = animationsFor(char :: Model, e.Id)
	local t = #anims > 0 and loadTrack(hum, anims[math.random(#anims)]) or nil
	if not t then
		return false, "busy"
	end
	t.Priority = Enum.AnimationPriority.Action
	t.Looped = e.Loop == true
	t:Play(0.25)
	track = t
	playId += 1
	local my = playId
	-- a gesture that finished by itself
	t.Stopped:Once(function()
		if playId == my then
			Emotes.Stop()
		end
	end)
	local health = hum.Health
	watch = RunService.Heartbeat:Connect(function()
		if playId ~= my then
			return
		end
		if
			hum.Health <= 0
			or hum.Health < health
			or hum.MoveDirection.Magnitude > 0.05
			or hum.FloorMaterial == Enum.Material.Air
		then
			Emotes.Stop()
			return
		end
		health = hum.Health
	end)
	return true
end

return Emotes
