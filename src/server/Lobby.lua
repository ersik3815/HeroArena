-- Lobby: hero statues on pedestals, picking a hero, the portal to the arena,
-- training dummies and the fall safety net.
-- The map (lobby, arena, GameSpots points) lives in the place file; this code only reads it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Rules = require(ReplicatedStorage.Shared.Balance).Arena
local Lobby = {}
local enterArena: (Player) -> ()
local leaveArena: (Player) -> boolean

local heroes: { [string]: any } = {}
local Combat: any
local notify: RemoteEvent

local spots = workspace:WaitForChild("GameSpots")

local MARBLE = Color3.fromRGB(236, 232, 246)

---------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------
local function newPart(props: { [string]: any }, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

-- Upright cylinder
local function disc(cf: CFrame, diameter: number, height: number, props: { [string]: any }, parent: Instance): Part
	props.Shape = Enum.PartType.Cylinder
	props.Size = Vector3.new(height, diameter, diameter)
	props.CFrame = cf * CFrame.Angles(0, 0, math.rad(90))
	return newPart(props, parent)
end

local function sortedHeroes(): { any }
	local list = {}
	for _, h in heroes do
		table.insert(list, h)
	end
	table.sort(list, function(a, b)
		return (a.Order or 99) < (b.Order or 99)
	end)
	return list
end

-- Spot for statue number i (if there are not enough spots, extend the row toward the portal)
local function heroSpot(i: number): CFrame
	local spot = spots.HeroSpots:FindFirstChild(tostring(i)) :: BasePart?
	if spot then
		return spot.CFrame
	end
	local side = if i % 2 == 1 then -1 else 1
	local row = math.ceil(i / 2) - 1
	local pos = Vector3.new(side * 40, 310, -404 - (row - 4) * 18)
	return CFrame.lookAt(pos, pos + Vector3.new(-side, 0, 0.5))
end

---------------------------------------------------------------------
-- Hero aura on the character
---------------------------------------------------------------------
local TEX = {
	Fire = "rbxasset://textures/particles/fire_main.dds",
	Spark = "rbxasset://textures/particles/sparkles_main.dds",
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
}

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "HeroAura"
	e.LightEmission = 1
	e.LockedToPart = false
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

local function auraSet(kind: string, color: Color3, color2: Color3): ({ [string]: any }, { [string]: any })
	local NS = NumberSequence.new
	local KP = NumberSequenceKeypoint.new
	if kind == "Fire" then
		return {
			Texture = TEX.Fire,
			Rate = 14,
			Lifetime = NumberRange.new(0.45, 0.8),
			Speed = NumberRange.new(1.5, 3),
			SpreadAngle = Vector2.new(25, 25),
			Acceleration = Vector3.new(0, 6, 0),
			Size = NS({ KP(0, 0.9), KP(1, 0) }),
			Transparency = NS({ KP(0, 0.35), KP(1, 1) }),
			Color = ColorSequence.new(color2, color),
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-90, 90),
		}, {
			Texture = TEX.Fire,
			Rate = 30,
			Lifetime = NumberRange.new(0.25, 0.4),
			Speed = NumberRange.new(1, 2),
			Acceleration = Vector3.new(0, 5, 0),
			Size = NS({ KP(0, 0.7), KP(1, 0) }),
			Transparency = NS({ KP(0, 0.1), KP(1, 1) }),
			Color = ColorSequence.new(color2, color),
		}
	elseif kind == "Spark" then
		return {
			Texture = TEX.Spark,
			Rate = 12,
			Lifetime = NumberRange.new(0.15, 0.3),
			Speed = NumberRange.new(2, 6),
			SpreadAngle = Vector2.new(180, 180),
			Size = NS({ KP(0, 0.5), KP(1, 0) }),
			Color = ColorSequence.new(color2, color),
			Rotation = NumberRange.new(0, 360),
		}, {
			Texture = TEX.Spark,
			Rate = 22,
			Lifetime = NumberRange.new(0.1, 0.2),
			Speed = NumberRange.new(3, 8),
			SpreadAngle = Vector2.new(180, 180),
			Size = NS({ KP(0, 0.45), KP(1, 0) }),
			Color = ColorSequence.new(color2, color),
		}
	else
		return {
			Texture = TEX.Smoke,
			Rate = 8,
			Lifetime = NumberRange.new(0.8, 1.3),
			Speed = NumberRange.new(0.5, 1.5),
			SpreadAngle = Vector2.new(180, 180),
			Acceleration = Vector3.new(0, -1, 0),
			Size = NS({ KP(0, 1), KP(1, 2.4) }),
			Transparency = NS({ KP(0, 0.75), KP(1, 1) }),
			Color = ColorSequence.new(color2, color),
			LightEmission = 0.6,
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-30, 30),
		}, {
			Texture = TEX.Spark,
			Rate = 14,
			Lifetime = NumberRange.new(0.3, 0.6),
			Speed = NumberRange.new(0.5, 2),
			SpreadAngle = Vector2.new(180, 180),
			Size = NS({ KP(0, 0.4), KP(1, 0) }),
			Color = ColorSequence.new(color2, color),
		}
	end
end

local function clearAura(char: Model)
	for _, d in char:GetDescendants() do
		if d.Name == "HeroAura" then
			d:Destroy()
		end
	end
end

function Lobby.ApplyHero(player: Player, char: Model)
	local hero = heroes[player:GetAttribute("Hero") or ""]
	clearAura(char)
	local oldProps = char:FindFirstChild("HeroProps")
	if oldProps then
		oldProps:Destroy()
	end
	Combat.EndForm(char, true)
	char:SetAttribute("Meter", nil)
	char:SetAttribute("Hero", if hero then hero.Id else nil)
	if not hero then
		return
	end
	-- the hero's weapon and gear (sword, saws, drill...) seen by every player
	if hero.Props then
		local folder = Instance.new("Model")
		folder.Name = "HeroProps"
		folder.Parent = char
		task.spawn(function()
			local ok, err = pcall(hero.Props, char, folder, Combat)
			if not ok then
				warn("Could not attach hero gear", hero.Name, err)
			end
		end)
	end
	local root = char:WaitForChild("HumanoidRootPart", 5)
	if not root then
		return
	end
	local body, hand = auraSet(hero.Aura or "Spark", hero.Color, hero.Color2 or hero.Color)
	emitter(root, body)
	for _, handName in { "RightHand", "LeftHand" } do
		local h = char:FindFirstChild(handName)
		if h then
			emitter(h, hand)
		end
	end
	local light = Instance.new("PointLight")
	light.Name = "HeroAura"
	light.Color = hero.Color
	light.Range = 9
	light.Brightness = 1.2
	light.Parent = root
end

---------------------------------------------------------------------
-- Hero statues
---------------------------------------------------------------------
-- Label above a statue. Sized in studs, so it shrinks with distance like a sign.
local function billboard(parent: BasePart, base: CFrame, hero: any)
	local point = Instance.new("Attachment")
	point.Name = "LabelPoint"
	point.Parent = parent
	point.WorldPosition = (base * CFrame.new(0, 13.6, 0)).Position

	local gui = Instance.new("BillboardGui")
	gui.Name = "HeroName"
	gui.Size = UDim2.fromScale(13, 5.6)
	gui.MaxDistance = 90
	gui.LightInfluence = 0
	gui.Parent = point

	local ink = Color3.fromRGB(20, 10, 30)
	local function text(name: string, y: number, h: number, value: string, color: Color3, font: Font, strokeSize: number): TextLabel
		local l = Instance.new("TextLabel")
		l.Name = name
		l.Size = UDim2.fromScale(1, h)
		l.Position = UDim2.fromScale(0, y)
		l.BackgroundTransparency = 1
		l.FontFace = font
		l.Text = value
		l.TextScaled = true
		l.TextColor3 = color
		l.Parent = gui
		local s = Instance.new("UIStroke")
		s.Thickness = strokeSize
		s.Color = ink
		s.Parent = l
		return l
	end

	if hero.New then
		text("New", 0, 0.14, "NEW", Color3.fromRGB(255, 222, 60), Config.Fonts.Title, 2)
	end
	-- name: white with a dark outline, tinted with the hero color at the bottom
	local name = text("Title", 0.13, 0.42, Config.Upper(hero.Name), Color3.new(1, 1, 1), Config.Fonts.Title, 4)
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(Color3.new(1, 1, 1), hero.Color:Lerp(Color3.new(1, 1, 1), 0.35))
	grad.Parent = name
	-- "EQUIP": for the player who picked this hero, their HUD changes it to "EQUIPPED" locally
	text("Select", 0.55, 0.19, "EQUIP", Color3.fromRGB(90, 170, 255), Config.Fonts.Title, 3)
	text(
		"Skills",
		0.76,
		0.24,
		string.format("E  %s %s\nR  %s %s", hero.E.Icon or "", hero.E.Name, hero.R.Icon or "", hero.R.Name),
		Color3.new(1, 1, 1),
		Config.Fonts.Label,
		2
	)
end

local function buildStatue(hero: any, base: CFrame, parent: Instance): ProximityPrompt
	local model = Instance.new("Model")
	model.Name = "Hero_" .. hero.Id
	model:SetAttribute("Statue", true)
	model:SetAttribute("HeroId", hero.Id)

	-- pedestal: marble + a glowing rim in the hero color
	local ped = disc(base * CFrame.new(0, 0.55, 0), 10, 1.1, { Name = "Pedestal", Color = MARBLE, Material = Enum.Material.Marble }, model)
	disc(base * CFrame.new(0, 1.05, 0), 10.5, 0.3, {
		Name = "Rim",
		Color = hero.Color,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
	}, model)
	disc(base * CFrame.new(0, 1.3, 0), 9.6, 0.3, { Name = "Top", Color = MARBLE, Material = Enum.Material.Marble }, model)
	disc(base * CFrame.new(0, 1.47, 0), 7, 0.05, {
		Name = "Glow",
		Color = hero.Color,
		Material = Enum.Material.Neon,
		Transparency = 0.55,
		CanCollide = false,
		CastShadow = false,
	}, model)

	-- the statue itself (AI-made). If it is missing, a glowing crystal instead.
	local source = ReplicatedStorage:FindFirstChild("HeroStatues")
	local statue = source and source:FindFirstChild(hero.Name)
	if statue then
		local s = statue:Clone()
		s:PivotTo(base * CFrame.new(0, 1.45, 0))
		s.Parent = model
	else
		newPart({
			Name = "Crystal",
			Size = Vector3.new(3, 7, 3),
			CFrame = base * CFrame.new(0, 5.5, 0) * CFrame.Angles(0, math.rad(45), 0),
			Color = hero.Color,
			Material = Enum.Material.Neon,
			Transparency = 0.2,
		}, model)
	end

	-- light and sparkles around it
	local lightPart = newPart({
		Name = "Light",
		Size = Vector3.new(1, 1, 1),
		CFrame = base * CFrame.new(0, 4, -3),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	}, model)
	local light = Instance.new("PointLight")
	light.Color = hero.Color
	light.Range = 16
	light.Brightness = 2
	light.Parent = lightPart
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Texture = TEX.Spark
	sparkle.Rate = 5
	sparkle.Lifetime = NumberRange.new(1.5, 2.5)
	sparkle.Speed = NumberRange.new(1, 2)
	sparkle.SpreadAngle = Vector2.new(60, 60)
	sparkle.Acceleration = Vector3.new(0, 1.5, 0)
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Color = ColorSequence.new(hero.Color2 or hero.Color, hero.Color)
	local zone = newPart({
		Name = "SparkleZone",
		Size = Vector3.new(7, 0.2, 7),
		CFrame = base * CFrame.new(0, 1.6, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	}, model)
	sparkle.Parent = zone

	billboard(ped, base, hero)

	-- pick button (the client draws its own nice look)
	local att = Instance.new("Attachment")
	att.Name = "PromptPoint"
	att.Parent = ped
	att.WorldPosition = (base * CFrame.new(0, 3.2, -5.6)).Position
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SelectHero"
	prompt.ActionText = "Equip"
	prompt.ObjectText = hero.Name
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt:SetAttribute("HeroId", hero.Id)
	prompt:SetAttribute("HeroColor", hero.Color)
	prompt.Parent = att

	model.Parent = parent
	return prompt
end

---------------------------------------------------------------------
-- Maps: one is active for everybody (switched at the portal in the lobby), so friends
-- always land on the same one. Each map has its own spawn points and dummy spots in
-- GameSpots, and an area: whoever falls below FallY or wanders past Radius from Center
-- gets brought back to a spawn.
---------------------------------------------------------------------
type MapInfo = {
	Id: string,
	Name: string,
	Spawns: string,
	Dummies: string,
	Center: Vector3,
	Radius: number,
	FallY: number,
}
local MAPS: { MapInfo } = {
	{ Id = "Colosseum", Name = "Colosseum", Spawns = "ArenaSpawns", Dummies = "DummySpots", Center = Vector3.zero, Radius = 1500, FallY = -60 },
	{ Id = "City", Name = "Neon City", Spawns = "CitySpawns", Dummies = "CityDummySpots", Center = Vector3.new(2000, 0, 2000), Radius = 300, FallY = -40 },
}
local function mapById(id: any): MapInfo
	for _, m in MAPS do
		if m.Id == id then
			return m
		end
	end
	return MAPS[1]
end
-- the map the portal and the PLAY button send players to
local function currentMap(): MapInfo
	return mapById(workspace:GetAttribute("Map"))
end

-- Arena: pick a spawn point on a map (far from other players there)
local function pickArenaSpawn(map: MapInfo): CFrame
	local folder = spots:FindFirstChild(map.Spawns) or spots.ArenaSpawns
	local list = folder:GetChildren()
	local best, bestScore = nil, -1
	for _, s in list do
		local score = 1000
		for _, p in Players:GetPlayers() do
			local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and p:GetAttribute("InArena") and p:GetAttribute("Map") == map.Id then
				score = math.min(score, (root.Position - (s :: BasePart).Position).Magnitude)
			end
		end
		score += math.random() * 10
		if score > bestScore then
			best, bestScore = s, score
		end
	end
	return (best :: BasePart).CFrame
end

function Lobby.SendToArena(player: Player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not root or not hum or hum.Health <= 0 or player:GetAttribute("InArena") then
		return
	end
	Combat.FX("Portal", { Pos = root.Position })
	local map = currentMap()
	local cf = pickArenaSpawn(map) + Vector3.new(0, 3, 0)
	char:PivotTo(cf)
	player:SetAttribute("Map", map.Id)
	player:SetAttribute("InArena", true)
	enterArena(player)
	local ff = Instance.new("ForceField")
	ff.Name = "SpawnShield"
	ff.Parent = char
	Debris:AddItem(ff, Rules.SpawnShield)
	Combat.FX("Portal", { Pos = cf.Position, Arrive = true })
	notify:FireClient(player, "arena")
end

---------------------------------------------------------------------
-- Training dummies
---------------------------------------------------------------------
local dummyFolder: Folder

local function spawnDummy(home: CFrame)
	local desc = Instance.new("HumanoidDescription")
	local wood = Color3.fromRGB(190, 142, 92)
	desc.HeadColor = wood
	desc.TorsoColor = Color3.fromRGB(150, 105, 64)
	desc.LeftArmColor = wood
	desc.RightArmColor = wood
	desc.LeftLegColor = Color3.fromRGB(150, 105, 64)
	desc.RightLegColor = Color3.fromRGB(150, 105, 64)

	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn("Could not create a dummy:", model)
		return
	end
	model.Name = "Dummy"
	local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum.DisplayName = "Dummy"
	hum.MaxHealth = 150
	hum.Health = 150
	hum.WalkSpeed = 0
	hum.UseJumpPower = false
	hum.JumpHeight = 0
	hum.BreakJointsOnDeath = false
	model:SetAttribute("Dummy", true)
	model:PivotTo(home + Vector3.new(0, 3.2, 0))
	model.Parent = dummyFolder

	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	pcall(function()
		root:SetNetworkOwner(nil)
	end)

	hum.Died:Connect(function()
		Combat.Ragdoll(model)
		task.wait(3)
		model:Destroy()
		spawnDummy(home)
	end)

	-- if a dummy got knocked away it returns home after a couple of seconds,
	-- and if nobody hit it for 5 seconds its health refills
	task.spawn(function()
		while model.Parent and hum.Health > 0 do
			task.wait(1)
			local last = hum:GetAttribute("LastAttackTime") or 0
			local idle = workspace:GetServerTimeNow() - last
			local away = (root.Position - home.Position).Magnitude
			if away > 6 and idle > 2.5 then
				root.AssemblyLinearVelocity = Vector3.zero
				model:PivotTo(home + Vector3.new(0, 3.2, 0))
			end
			if idle > 5 and hum.Health > 0 and hum.Health < hum.MaxHealth then
				hum.Health = hum.MaxHealth
			end
		end
	end)
end

---------------------------------------------------------------------
-- Startup
---------------------------------------------------------------------
-- Pick a hero (at a statue or in the Heroes menu)
function Lobby.PickHero(player: Player, hero: any)
	if player:GetAttribute("InArena") then
		return
	end
	player:SetAttribute("Hero", hero.Id)
	local char = player.Character
	if char then
		Lobby.ApplyHero(player, char)
		Combat.PlayAnim(char, "Burst")
	end
	Combat.FX("Select", { Char = char, Hero = hero.Id })
	notify:FireClient(player, "select", hero.Id)
end

-- Send a player from the arena back to the lobby (Lobby button)
local lobbySpawn: BasePart
function Lobby.SendToLobby(player: Player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not root or not hum or hum.Health <= 0 or not player:GetAttribute("InArena") then
		return
	end
	local last = hum:GetAttribute("LastCombatTime") or 0
	if root.Anchored or hum:GetAttribute("Grabbed") or Combat.IsStunned(hum)
		or workspace:GetServerTimeNow() - last < Rules.CombatLock or not leaveArena(player) then
		notify:FireClient(player, "text", "Finish your fight before leaving")
		return
	end
	-- End the form normally so switching heroes cannot waive its health cost.
	Combat.EndForm(char)
	local shield = char:FindFirstChild("SpawnShield")
	if shield then
		shield:Destroy()
	end
	Combat.FX("Portal", { Pos = root.Position })
	root.AssemblyLinearVelocity = Vector3.zero
	local cf = lobbySpawn.CFrame + Vector3.new(0, 4, 0)
	char:PivotTo(cf)
	player:SetAttribute("InArena", false)
	Combat.FX("Portal", { Pos = cf.Position, Arrive = true })
end

function Lobby.Setup(heroList: { [string]: any }, combat: any, notifyRemote: RemoteEvent, menuRemote: RemoteEvent,
	onEnter: (Player) -> (), onLeave: (Player) -> boolean)
	enterArena, leaveArena = onEnter, onLeave
	heroes = heroList
	Combat = combat
	notify = notifyRemote
	lobbySpawn = spots:WaitForChild("LobbySpawn") :: BasePart

	-- statues
	local statues = workspace:FindFirstChild("LobbyHeroes") or Instance.new("Folder")
	statues.Name = "LobbyHeroes"
	statues.Parent = workspace
	for i, hero in sortedHeroes() do
		local prompt = buildStatue(hero, heroSpot(i), statues)
		prompt.Triggered:Connect(function(player)
			Lobby.PickHero(player, hero)
		end)
	end

	-- menu buttons
	local lastMenu: { [Player]: { [string]: number } } = {}
	menuRemote.OnServerEvent:Connect(function(player: Player, action: any, arg: any)
		if action ~= "pick" and action ~= "play" and action ~= "lobby" then
			return
		end
		local t = os.clock()
		local times = lastMenu[player] or {}
		if times[action] and t - times[action] < Rules.MenuDebounce then
			return
		end
		times[action] = t
		lastMenu[player] = times
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then
			return
		end
		if action == "pick" then
			local hero = if type(arg) == "string" then heroes[arg] else nil
			if hero then
				Lobby.PickHero(player, hero)
			end
		elseif action == "play" then
			if player:GetAttribute("InArena") then
				return
			end
			if not player:GetAttribute("Hero") then
				notify:FireClient(player, "text", "Pick a hero first!")
				return
			end
			Lobby.SendToArena(player)
		elseif action == "lobby" then
			Lobby.SendToLobby(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		lastMenu[p] = nil
	end)

	-- portal
	local trigger = spots:WaitForChild("PortalTrigger") :: BasePart
	local lastTouch: { [Player]: number } = {}
	trigger.Touched:Connect(function(hit)
		local char = hit:FindFirstAncestorWhichIsA("Model")
		local player = char and Players:GetPlayerFromCharacter(char)
		if not player or player:GetAttribute("InArena") then
			return
		end
		local t = os.clock()
		if lastTouch[player] and t - lastTouch[player] < 1.5 then
			return
		end
		lastTouch[player] = t
		if not player:GetAttribute("Hero") then
			notify:FireClient(player, "text", "Pick a hero at a statue first!")
			return
		end
		Lobby.SendToArena(player)
	end)
	Players.PlayerRemoving:Connect(function(p)
		lastTouch[p] = nil
	end)

	-- map switch next to the portal: changes the map for everybody
	if workspace:GetAttribute("Map") == nil then
		workspace:SetAttribute("Map", MAPS[1].Id)
	end
	local signLabel: TextLabel? = nil
	local visual = spots:FindFirstChild("PortalVisual")
	if visual then
		for _, d in visual:GetDescendants() do
			if d:IsA("TextLabel") and d.Name == "PortalSign" then
				signLabel = d
			end
		end
	end
	local switchPoint = Instance.new("Attachment")
	switchPoint.Name = "MapSwitchPoint"
	switchPoint.Position = Vector3.new(-10, -5, 9)
	switchPoint.Parent = trigger
	local mapPrompt = Instance.new("ProximityPrompt")
	mapPrompt.Name = "MapSwitch"
	mapPrompt.ActionText = "Change map"
	mapPrompt.KeyboardKeyCode = Enum.KeyCode.F
	mapPrompt.HoldDuration = 0
	mapPrompt.MaxActivationDistance = 12
	mapPrompt.RequiresLineOfSight = false
	mapPrompt.Style = Enum.ProximityPromptStyle.Custom
	mapPrompt:SetAttribute("HeroColor", Color3.fromRGB(80, 220, 255))
	mapPrompt.Parent = switchPoint
	local function showMap()
		local map = currentMap()
		mapPrompt.ObjectText = "Map: " .. map.Name
		if signLabel then
			signLabel.Text = "⚔ " .. string.upper(map.Name) .. " ⚔"
		end
	end
	showMap()
	local lastSwitch = 0
	mapPrompt.Triggered:Connect(function(player)
		if player:GetAttribute("InArena") or os.clock() - lastSwitch < Rules.MapDebounce then
			return
		end
		for _, other in Players:GetPlayers() do
			if other:GetAttribute("InArena") then
				notify:FireClient(player, "text", "Map locked until everyone returns to the lobby")
				return
			end
		end
		lastSwitch = os.clock()
		local i = table.find(MAPS, currentMap()) or 1
		local nextMap = MAPS[i % #MAPS + 1]
		workspace:SetAttribute("Map", nextMap.Id)
		showMap()
		notify:FireAllClients("text", "Map: " .. nextMap.Name .. " (" .. player.DisplayName .. " switched it)")
	end)

	-- dummies
	dummyFolder = workspace:FindFirstChild("Dummies") or Instance.new("Folder")
	dummyFolder.Name = "Dummies"
	dummyFolder.Parent = workspace
	for _, map in MAPS do
		local folder = spots:FindFirstChild(map.Dummies)
		if folder then
			for _, spot in folder:GetChildren() do
				task.spawn(spawnDummy, (spot :: BasePart).CFrame)
			end
		end
	end

	-- safety net: fell off the island or through the ground -> bring them back.
	-- Fighting outside the arena is fine (fields all around); only players lost past the map's area get returned.
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, player in Players:GetPlayers() do
				local char = player.Character
				local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if not root or not hum or hum.Health <= 0 then
					continue
				end
				local pos = root.Position
				if player:GetAttribute("InArena") then
					local map = mapById(player:GetAttribute("Map"))
					local off = pos - map.Center
					if pos.Y < map.FallY or Vector2.new(off.X, off.Z).Magnitude > map.Radius then
						root.AssemblyLinearVelocity = Vector3.zero
						char:PivotTo(pickArenaSpawn(map) + Vector3.new(0, 3, 0))
					end
				elseif pos.Y < 285 then
					root.AssemblyLinearVelocity = Vector3.zero
					char:PivotTo(lobbySpawn.CFrame + Vector3.new(0, 4, 0))
				end
			end
		end
	end)
end

return Lobby
