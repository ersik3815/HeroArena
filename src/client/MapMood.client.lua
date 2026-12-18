-- MapMood: each map's lighting, on this client only.
-- The lobby and the Colosseum use the place's own daytime lighting; Neon City is at night.
-- Lighting is shared by the whole place, so every player switches it for themselves
-- when they arrive on a map, and back when they leave.

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")

-- what each map changes; anything not listed stays as the place has it
local MOODS: { [string]: { Lighting: { [string]: any }, Atmosphere: { [string]: any } } } = {
	City = {
		Lighting = {
			ClockTime = 21,
			Brightness = 1.5,
			Ambient = Color3.new(0.21, 0.19, 0.33),
			OutdoorAmbient = Color3.new(0.28, 0.3, 0.46),
		},
		Atmosphere = {
			Density = 0.07,
			Color = Color3.new(0.149, 0.157, 0.275),
		},
	},
}

-- the place's own values (daytime), to come back to
local base: { Lighting: { [string]: any }, Atmosphere: { [string]: any } } = { Lighting = {}, Atmosphere = {} }
for _, mood in MOODS do
	for k in mood.Lighting do
		base.Lighting[k] = (Lighting :: any)[k]
	end
	if atmosphere then
		for k in mood.Atmosphere do
			base.Atmosphere[k] = (atmosphere :: any)[k]
		end
	end
end

local current = ""
local function apply()
	local id = if player:GetAttribute("InArena") then player:GetAttribute("Map") or "" else ""
	if id == current then
		return
	end
	current = id
	local mood = MOODS[id]
	for k, v in base.Lighting do
		local want = if mood and mood.Lighting[k] ~= nil then mood.Lighting[k] else v
		;(Lighting :: any)[k] = want
	end
	if atmosphere then
		for k, v in base.Atmosphere do
			local want = if mood and mood.Atmosphere[k] ~= nil then mood.Atmosphere[k] else v
			;(atmosphere :: any)[k] = want
		end
	end
end

player:GetAttributeChangedSignal("InArena"):Connect(apply)
player:GetAttributeChangedSignal("Map"):Connect(apply)
apply()
