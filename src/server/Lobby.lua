-- Lobby: статуи героев на постаментах, выбор героя, портал на арену,
-- манекены для тренировки и страховка от падений.
-- Карта (лобби, арена, точки GameSpots) лежит прямо в месте, код её только читает.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Lobby = {}

local heroes: { [string]: any } = {}
local Combat: any
local notify: RemoteEvent

local spots = workspace:WaitForChild("GameSpots")

local MARBLE = Color3.fromRGB(236, 232, 246)

---------------------------------------------------------------------
-- Помощники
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

-- Цилиндр, стоящий вертикально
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

-- Место для статуи номер i (если точек не хватает — продолжаем аллею к порталу)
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
-- Аура героя на персонаже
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
	-- оружие и детали героя (меч, пилы, бур...) — видят все игроки
	if hero.Props then
		local folder = Instance.new("Model")
		folder.Name = "HeroProps"
		folder.Parent = char
		task.spawn(function()
			local ok, err = pcall(hero.Props, char, folder, Combat)
			if not ok then
				warn("Не получилось надеть оружие героя", hero.Name, err)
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
-- Статуи героев
---------------------------------------------------------------------
-- Надпись над статуей. Размер в метрах игры, поэтому вдали она уменьшается, как вывеска.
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
		text("New", 0, 0.14, "НОВЫЙ", Color3.fromRGB(255, 222, 60), Config.Fonts.Title, 2)
	end
	-- имя: белое с тёмной обводкой, снизу подкрашено цветом героя
	local name = text("Title", 0.13, 0.42, Config.Upper(hero.Name), Color3.new(1, 1, 1), Config.Fonts.Title, 4)
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(Color3.new(1, 1, 1), hero.Color:Lerp(Color3.new(1, 1, 1), 0.35))
	grad.Parent = name
	-- «ВЫБРАТЬ» — у игрока, который выбрал этого героя, интерфейс сам меняет надпись на «ВЫБРАН»
	text("Select", 0.55, 0.19, "ВЫБРАТЬ", Color3.fromRGB(90, 170, 255), Config.Fonts.Title, 3)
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

	-- постамент: мрамор + светящийся ободок цвета героя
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

	-- сама статуя (сделана ИИ). Если её нет — светящийся кристалл.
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

	-- свет и искры вокруг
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

	-- кнопка выбора (свой красивый вид рисует клиент)
	local att = Instance.new("Attachment")
	att.Name = "PromptPoint"
	att.Parent = ped
	att.WorldPosition = (base * CFrame.new(0, 3.2, -5.6)).Position
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SelectHero"
	prompt.ActionText = "Выбрать"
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
-- Арена: выбор точки появления (подальше от других игроков)
---------------------------------------------------------------------
local function pickArenaSpawn(): CFrame
	local list = spots.ArenaSpawns:GetChildren()
	local best, bestScore = nil, -1
	for _, s in list do
		local score = 1000
		for _, p in Players:GetPlayers() do
			local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and p:GetAttribute("InArena") then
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
	if not char or not root then
		return
	end
	Combat.FX("Portal", { Pos = root.Position })
	local cf = pickArenaSpawn() + Vector3.new(0, 3, 0)
	char:PivotTo(cf)
	player:SetAttribute("InArena", true)
	local ff = Instance.new("ForceField")
	ff.Parent = char
	Debris:AddItem(ff, 3)
	Combat.FX("Portal", { Pos = cf.Position, Arrive = true })
	notify:FireClient(player, "arena")
end

---------------------------------------------------------------------
-- Манекены для тренировки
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
		warn("Не получилось создать манекен:", model)
		return
	end
	model.Name = "Манекен"
	local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum.DisplayName = "Манекен"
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

	-- если манекен улетел — через пару секунд возвращается на место,
	-- а если его 5 секунд не били — здоровье снова полное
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
-- Запуск
---------------------------------------------------------------------
-- Выбрать героя (у статуи или в меню «Герои»)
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

-- Вернуть игрока из арены в лобби (кнопка «Лобби»)
local lobbySpawn: BasePart
function Lobby.SendToLobby(player: Player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not root then
		return
	end
	Combat.FX("Portal", { Pos = root.Position })
	root.AssemblyLinearVelocity = Vector3.zero
	local cf = lobbySpawn.CFrame + Vector3.new(0, 4, 0)
	char:PivotTo(cf)
	player:SetAttribute("InArena", false)
	Combat.FX("Portal", { Pos = cf.Position, Arrive = true })
end

function Lobby.Setup(heroList: { [string]: any }, combat: any, notifyRemote: RemoteEvent, menuRemote: RemoteEvent)
	heroes = heroList
	Combat = combat
	notify = notifyRemote
	lobbySpawn = spots:WaitForChild("LobbySpawn") :: BasePart

	-- статуи
	local statues = workspace:FindFirstChild("LobbyHeroes") or Instance.new("Folder")
	statues.Name = "LobbyHeroes"
	statues.Parent = workspace
	for i, hero in sortedHeroes() do
		local prompt = buildStatue(hero, heroSpot(i), statues)
		prompt.Triggered:Connect(function(player)
			Lobby.PickHero(player, hero)
		end)
	end

	-- кнопки меню
	local lastMenu: { [Player]: number } = {}
	menuRemote.OnServerEvent:Connect(function(player: Player, action: any, arg: any)
		if type(action) ~= "string" then
			return
		end
		local t = os.clock()
		if lastMenu[player] and t - lastMenu[player] < 0.4 then
			return
		end
		lastMenu[player] = t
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
				notify:FireClient(player, "text", "Сначала выбери героя!")
				return
			end
			Lobby.SendToArena(player)
		elseif action == "lobby" then
			if not player:GetAttribute("InArena") then
				return
			end
			local lastHit = hum:GetAttribute("LastAttackTime") or 0
			if workspace:GetServerTimeNow() - lastHit < 5 then
				notify:FireClient(player, "text", "Посреди боя уйти нельзя — подожди пару секунд")
				return
			end
			Lobby.SendToLobby(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		lastMenu[p] = nil
	end)

	-- портал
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
			notify:FireClient(player, "text", "Сначала выбери героя у статуи!")
			return
		end
		Lobby.SendToArena(player)
	end)
	Players.PlayerRemoving:Connect(function(p)
		lastTouch[p] = nil
	end)

	-- манекены
	dummyFolder = workspace:FindFirstChild("Dummies") or Instance.new("Folder")
	dummyFolder.Name = "Dummies"
	dummyFolder.Parent = workspace
	for _, spot in spots.DummySpots:GetChildren() do
		task.spawn(spawnDummy, (spot :: BasePart).CFrame)
	end

	-- страховка: упал с острова или провалился под землю — возвращаем.
	-- За пределами арены драться можно: вокруг поля, возвращаем только совсем потерявшихся (дальше ARENA_LIMIT).
	local ARENA_LIMIT = 1500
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
					if pos.Y < -60 or Vector2.new(pos.X, pos.Z).Magnitude > ARENA_LIMIT then
						root.AssemblyLinearVelocity = Vector3.zero
						char:PivotTo(pickArenaSpawn() + Vector3.new(0, 3, 0))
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
