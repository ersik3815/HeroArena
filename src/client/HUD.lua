-- HUD: the whole game interface.
-- Lobby: title, card of the picked hero with its 3D statue, "Equipped: ..." and the PLAY button.
-- Arena: bottom-left health and the M1 / Q / E / R ability diamonds, combo counter.
-- Everywhere: menu tiles (Heroes / Lobby / Emotes / Settings), ping, kill counter, kill feed,
-- emote wheel (B), big notices, ultimate banner, death screen, the pick button at statues.
-- Overhead health bars are the default Roblox ones.
--
-- Everything is designed for a 1080-pixel-tall screen and scaled to any screen.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")
local GuiService = game:GetService("GuiService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Settings = require(script.Parent:WaitForChild("Settings"))
local Emotes = require(script.Parent:WaitForChild("Emotes"))
local F = Config.Fonts

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local HUD = {}

local heroes: { [string]: any } = {}
local mode = ""
local currentHero: any = nil

local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(20, 10, 34)
local PANEL = Color3.fromRGB(18, 14, 32)
local GOLD = Color3.fromRGB(255, 216, 102)
local FLAME = Color3.fromRGB(255, 128, 48)
local PINK = Color3.fromRGB(255, 80, 120)
local SOFT = Color3.fromRGB(226, 222, 240)
local KP = NumberSequenceKeypoint.new
local CK = ColorSequenceKeypoint.new


---------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------
local function new(class: string, props: { [string]: any }?, children: { Instance }?): any
	local inst = Instance.new(class)
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
	end
	local parent = nil
	if props then
		for k, v in props do
			if k == "Parent" then
				parent = v
			else
				(inst :: any)[k] = v
			end
		end
	end
	if children then
		for _, c in children do
			c.Parent = inst
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function label(props: { [string]: any }, children: { Instance }?): TextLabel
	local p: { [string]: any } = {
		BackgroundTransparency = 1,
		TextColor3 = WHITE,
		FontFace = F.Label,
		TextSize = 20,
	}
	for k, v in props do
		p[k] = v
	end
	return new("TextLabel", p, children)
end

local function corner(r: number?): UICorner
	return new("UICorner", { CornerRadius = if r then UDim.new(0, r) else UDim.new(1, 0) })
end

-- text outline
local function stroke(color: Color3, thickness: number, transparency: number?): UIStroke
	return new("UIStroke", {
		Color = color,
		Thickness = thickness,
		Transparency = transparency or 0,
		LineJoinMode = Enum.LineJoinMode.Round,
	})
end

-- frame outline
local function border(color: Color3, thickness: number, transparency: number?): UIStroke
	local s = stroke(color, thickness, transparency)
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	return s
end

local function gradient(c0: Color3, c1: Color3, c2: Color3?): UIGradient
	local seq = if c2 then ColorSequence.new({ CK(0, c0), CK(0.5, c1), CK(1, c2) }) else ColorSequence.new(c0, c1)
	return new("UIGradient", { Color = seq, Rotation = 90 })
end

local function padding(x: number, y: number?): UIPadding
	return new("UIPadding", {
		PaddingLeft = UDim.new(0, x),
		PaddingRight = UDim.new(0, x),
		PaddingTop = UDim.new(0, y or 0),
		PaddingBottom = UDim.new(0, y or 0),
	})
end

local function tween(inst: Instance, time: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local t = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

-- pop (bounce) an element
local function pop(scale: UIScale, from: number?, time: number?)
	scale.Scale = from or 1.2
	tween(scale, time or 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
end

local function esc(s: string): string
	return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

-- key badge
local function keyBadge(key: string, color: Color3, size: number): Frame
	local chars = utf8.len(key) or #key
	local w = if chars > 1 then size + (chars - 1) * size * 0.42 else size
	return new("Frame", { Name = "Key", Size = UDim2.fromOffset(w, size), BackgroundColor3 = color }, {
		corner(math.floor(size * 0.3)),
		border(INK, math.max(2, size * 0.07)),
		label({
			Name = "Text",
			Size = UDim2.fromScale(1, 1),
			FontFace = F.Title,
			TextSize = math.floor(size * (if chars > 1 then 0.46 else 0.62)),
			TextColor3 = INK,
			Text = key,
		}),
	})
end

---------------------------------------------------------------------
-- Base: screen and scale
---------------------------------------------------------------------
local gui = new("ScreenGui", {
	Name = "HUD",
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 2,
	Parent = playerGui,
})
local root = new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
local rootScale = new("UIScale", { Parent = root })

local function rescale()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local s = math.clamp(camera.ViewportSize.Y / 1080, 0.4, 2)
	rootScale.Scale = s
	root.Size = UDim2.fromScale(1 / s, 1 / s)
end
local cameraConn: RBXScriptConnection? = nil
local function hookCamera()
	if cameraConn then
		cameraConn:Disconnect()
	end
	local camera = workspace.CurrentCamera
	if camera then
		cameraConn = camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	end
	rescale()
end
hookCamera()
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hookCamera)

local function layer(name: string, z: number): Frame
	return new("Frame", { Name = name, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = z, Parent = root })
end
local lobbyLayer = layer("Lobby", 1)
local arenaLayer = layer("Arena", 2)
local overLayer = layer("Overlay", 3)
lobbyLayer.Visible = false
arenaLayer.Visible = false

---------------------------------------------------------------------
-- LOBBY: title
---------------------------------------------------------------------
local titleBox = new("Frame", {
	Name = "Title",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 64),
	Size = UDim2.fromOffset(1100, 170),
	BackgroundTransparency = 1,
	Parent = lobbyLayer,
})
local titleScale = new("UIScale", { Parent = titleBox })
label({
	Name = "Shadow",
	Position = UDim2.fromOffset(6, 8),
	Size = UDim2.new(1, 0, 0, 104),
	FontFace = F.Title,
	TextSize = 92,
	Text = "HERO ARENA",
	TextColor3 = INK,
	TextTransparency = 0.3,
	Parent = titleBox,
})
label({
	Name = "Main",
	Size = UDim2.new(1, 0, 0, 104),
	FontFace = F.Title,
	TextSize = 92,
	Text = "HERO ARENA",
	Parent = titleBox,
}, {
	gradient(Color3.fromRGB(255, 246, 175), FLAME, PINK),
	stroke(INK, 6),
})
local titlePill = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 110),
	Size = UDim2.fromOffset(0, 42),
	AutomaticSize = Enum.AutomaticSize.X,
	BackgroundColor3 = PANEL,
	BackgroundTransparency = 0.25,
	Parent = titleBox,
}, {
	corner(21),
	border(GOLD, 1.5, 0.45),
	padding(24),
	label({
		Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		TextSize = 22,
		Text = "PICK A HERO   •   ENTER THE PORTAL   •   BEAT YOUR FRIEND",
		TextColor3 = Color3.fromRGB(255, 236, 200),
	}),
})

---------------------------------------------------------------------
-- Menu buttons send a request to the server
---------------------------------------------------------------------
local function menu(action: string, arg: any?)
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local r = remotes and remotes:FindFirstChild("Menu")
	if r and r:IsA("RemoteEvent") then
		r:FireServer(action, arg)
	end
end

-- button with hover and click
local function hoverButton(b: GuiButton, sc: UIScale, onClick: () -> ())
	b.MouseEnter:Connect(function()
		tween(sc, 0.12, { Scale = 1.07 })
	end)
	b.MouseLeave:Connect(function()
		tween(sc, 0.12, { Scale = 1 })
	end)
	b.Activated:Connect(function()
		pop(sc, 0.88, 0.22)
		onClick()
	end)
end

---------------------------------------------------------------------
-- LOBBY: bottom center, the equipped hero and the PLAY button
---------------------------------------------------------------------
local playArea = new("Frame", {
	Name = "Play",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -36),
	Size = UDim2.fromOffset(560, 150),
	BackgroundTransparency = 1,
	Parent = lobbyLayer,
})
local hint = new("Frame", {
	Name = "Hint",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 0),
	Size = UDim2.fromOffset(0, 46),
	AutomaticSize = Enum.AutomaticSize.X,
	BackgroundTransparency = 1,
	Parent = playArea,
}, {
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
local hintScale = new("UIScale", { Parent = hint })

-- line above the button: text (colors via <font> work) and key badges
local function setHint(parts: { any })
	for _, c in hint:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	for i, p in parts do
		if type(p) == "string" then
			label({
				LayoutOrder = i,
				Size = UDim2.fromOffset(0, 44),
				AutomaticSize = Enum.AutomaticSize.X,
				FontFace = F.Title,
				TextSize = 28,
				RichText = true,
				Text = p,
				Parent = hint,
			}, { stroke(INK, 3) })
		else
			local b = keyBadge(p.Key, p.Color or WHITE, 38)
			b.LayoutOrder = i
			b.Parent = hint
		end
	end
	pop(hintScale, 1.12)
end
setHint({ "Walk up to a statue and press", { Key = "E" } })

local PLAY_GREEN = ColorSequence.new(Color3.fromRGB(86, 232, 128), Color3.fromRGB(18, 138, 66))
local PLAY_BLUE = ColorSequence.new(Color3.fromRGB(110, 190, 255), Color3.fromRGB(30, 92, 210))
local playBtn = new("TextButton", {
	Name = "PlayButton",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 20, 1, 0),
	Size = UDim2.fromOffset(420, 86),
	BackgroundColor3 = WHITE,
	AutoButtonColor = false,
	Text = "",
	Parent = playArea,
}, { corner(14), border(Color3.fromRGB(6, 40, 22), 4) })
local playGrad = new("UIGradient", { Rotation = 90, Color = PLAY_BLUE, Parent = playBtn })
local playScale = new("UIScale", { Parent = playBtn })
new("Frame", {
	Position = UDim2.fromOffset(12, 7),
	Size = UDim2.new(1, -24, 0, 20),
	BackgroundColor3 = WHITE,
	BackgroundTransparency = 0.74,
	Parent = playBtn,
}, { corner(10) })
local playText = label({
	Position = UDim2.fromOffset(20, 0),
	Size = UDim2.new(1, -20, 1, 0),
	FontFace = F.Title,
	TextSize = 44,
	Text = "PICK A HERO",
	Parent = playBtn,
}, { stroke(INK, 4) })
-- sparkle diamond on the left of the button
local playGem = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0, -2, 0.5, 0),
	Size = UDim2.fromOffset(58, 58),
	Rotation = 45,
	BackgroundColor3 = WHITE,
	Parent = playBtn,
}, {
	corner(8),
	border(INK, 3),
	new("UIGradient", { Rotation = 45, Color = ColorSequence.new(Color3.fromRGB(230, 255, 235), Color3.fromRGB(60, 210, 120)) }),
})
label({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0, -2, 0.5, 0),
	Size = UDim2.fromOffset(50, 50),
	FontFace = F.Body,
	TextSize = 32,
	Text = "✨",
	Parent = playBtn,
})

local heroPanel: Frame -- created below
local showPanel: (Frame) -> ()

hoverButton(playBtn, playScale, function()
	if currentHero then
		menu("play")
	else
		showPanel(heroPanel)
	end
end)

---------------------------------------------------------------------
-- LOBBY: card of the picked hero
---------------------------------------------------------------------
local cardHolder = new("Frame", {
	Name = "HeroCard",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 44, 0.47, 0),
	Size = UDim2.fromOffset(380, 566),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = lobbyLayer,
})
local cardScale = new("UIScale", { Parent = cardHolder })
local card = new("CanvasGroup", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = PANEL,
	BackgroundTransparency = 0.1,
	Parent = cardHolder,
}, { corner(24) })
local cardBorder = border(FLAME, 3)
new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5, Parent = cardHolder }, {
	corner(24),
	cardBorder,
})

local previewBg = new("Frame", { Size = UDim2.new(1, 0, 0, 300), BackgroundColor3 = FLAME, Parent = card }, {
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ KP(0, 0.3), KP(1, 1) }) }),
})
-- rays behind the statue (anime style)
local rays = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0, 150),
	Size = UDim2.fromOffset(10, 10),
	BackgroundTransparency = 1,
	Parent = card,
})
for i = 1, 8 do
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(26, 560),
		Rotation = i * 22.5,
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.86,
		Parent = rays,
	}, {
		new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ KP(0, 1), KP(0.5, 0), KP(1, 1) }) }),
	})
end

local viewport = new("ViewportFrame", {
	Size = UDim2.new(1, 0, 0, 300),
	BackgroundTransparency = 1,
	Ambient = Color3.fromRGB(150, 150, 170),
	LightColor = Color3.fromRGB(255, 246, 230),
	LightDirection = Vector3.new(-0.4, -1, 0.7),
	Parent = card,
})
local vpCam = new("Camera", { FieldOfView = 32, Parent = viewport })
viewport.CurrentCamera = vpCam

label({
	Position = UDim2.fromOffset(24, 304),
	Size = UDim2.fromOffset(332, 22),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextSize = 18,
	Text = "YOUR HERO",
	TextColor3 = GOLD,
	Parent = card,
})
local cardName = label({
	Position = UDim2.fromOffset(22, 324),
	Size = UDim2.fromOffset(340, 58),
	TextXAlignment = Enum.TextXAlignment.Left,
	FontFace = F.Title,
	TextSize = 50,
	Text = "",
	Parent = card,
}, { stroke(INK, 4) })
local cardDesc = label({
	Position = UDim2.fromOffset(24, 384),
	Size = UDim2.fromOffset(332, 46),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	TextWrapped = true,
	FontFace = F.Body,
	TextSize = 17,
	TextColor3 = SOFT,
	Text = "",
	Parent = card,
})

local function skillRow(y: number, key: string)
	local row = new("Frame", {
		Position = UDim2.fromOffset(18, y),
		Size = UDim2.fromOffset(344, 58),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.93,
		Parent = card,
	}, { corner(12) })
	local badge = keyBadge(key, WHITE, 34)
	badge.Position = UDim2.fromOffset(10, 12)
	badge.Parent = row
	local icon = label({ Position = UDim2.fromOffset(50, 9), Size = UDim2.fromOffset(40, 40), FontFace = F.Body, TextSize = 30, Text = "", Parent = row })
	local name = label({
		Position = UDim2.fromOffset(94, 6),
		Size = UDim2.fromOffset(240, 24),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = 20,
		Text = "",
		Parent = row,
	})
	local desc = label({
		Position = UDim2.fromOffset(94, 30),
		Size = UDim2.fromOffset(244, 20),
		TextXAlignment = Enum.TextXAlignment.Left,
		FontFace = F.Body,
		TextSize = 14,
		TextColor3 = Color3.fromRGB(196, 190, 216),
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "",
		Parent = row,
	})
	return { badge = badge, icon = icon, name = name, desc = desc }
end
local cardRows = { E = skillRow(438, "E"), R = skillRow(502, "R") }

local previewModel: PVInstance? = nil
local function setPreview(hero: any)
	if previewModel then
		previewModel:Destroy()
		previewModel = nil
	end
	local src = ReplicatedStorage:FindFirstChild("HeroStatues")
	local statue = src and src:FindFirstChild(hero.Name)
	if not statue or not statue:IsA("PVInstance") then
		return
	end
	local m = statue:Clone() :: PVInstance
	m:PivotTo(CFrame.identity)
	m.Parent = viewport
	local cf, size
	if m:IsA("Model") then
		cf, size = m:GetBoundingBox()
	else
		cf, size = (m :: BasePart).CFrame, (m :: BasePart).Size
	end
	local center = cf.Position
	local dist = (size.Y * 0.5 + 0.7) / math.tan(math.rad(vpCam.FieldOfView) / 2)
	-- the statue faces -Z, so the camera goes in front of it
	vpCam.CFrame = CFrame.lookAt(center + Vector3.new(0, size.Y * 0.05, -dist), center)
	previewModel = m
end

---------------------------------------------------------------------
-- ARENA: bottom left, health and abilities
---------------------------------------------------------------------
local STACK_POS = UDim2.new(0, 36, 1, -150)
local stack = new("Frame", {
	Name = "Abilities",
	AnchorPoint = Vector2.new(0, 1),
	Position = STACK_POS,
	Size = UDim2.fromOffset(560, 264),
	BackgroundTransparency = 1,
	Parent = arenaLayer,
})

-- health bar with a heart in a diamond
local HP_SEQ = ColorSequence.new(Color3.fromRGB(255, 96, 104), Color3.fromRGB(196, 18, 44))
local HP_LOW_SEQ = ColorSequence.new(Color3.fromRGB(255, 160, 90), Color3.fromRGB(220, 60, 20))
local hpBar = new("Frame", {
	Position = UDim2.fromOffset(30, 6),
	Size = UDim2.fromOffset(430, 40),
	BackgroundColor3 = Color3.fromRGB(44, 8, 14),
	Parent = stack,
}, { corner(8), border(INK, 3) })
local hpLag = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(255, 226, 205), Parent = hpBar }, { corner(8) })
local hpFill = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, Parent = hpBar }, { corner(8) })
local hpGrad = new("UIGradient", { Rotation = 90, Color = HP_SEQ, Parent = hpFill })
new("Frame", {
	Position = UDim2.fromOffset(6, 4),
	Size = UDim2.new(1, -12, 0, 10),
	BackgroundColor3 = WHITE,
	BackgroundTransparency = 0.72,
	Parent = hpFill,
}, { corner(5) })
local hpText = label({
	Size = UDim2.fromScale(1, 1),
	FontFace = F.Title,
	TextSize = 28,
	Text = "100",
	ZIndex = 3,
	Parent = hpBar,
}, { stroke(INK, 3) })
new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromOffset(30, 26),
	Size = UDim2.fromOffset(48, 48),
	Rotation = 45,
	BackgroundColor3 = WHITE,
	ZIndex = 4,
	Parent = stack,
}, {
	corner(8),
	border(INK, 3),
	new("UIGradient", { Rotation = 45, Color = ColorSequence.new(Color3.fromRGB(255, 120, 130), Color3.fromRGB(160, 8, 36)) }),
})
label({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromOffset(30, 27),
	Size = UDim2.fromOffset(44, 44),
	FontFace = F.Title,
	TextSize = 30,
	Text = "♥",
	ZIndex = 5,
	Parent = stack,
}, { stroke(INK, 2.5) })

-- "Abilities:" and the hero name
local abilLabel = label({
	Position = UDim2.fromOffset(4, 56),
	Size = UDim2.fromOffset(540, 38),
	TextXAlignment = Enum.TextXAlignment.Left,
	FontFace = F.Title,
	TextSize = 30,
	RichText = true,
	Text = "Abilities:",
	Parent = stack,
}, { stroke(INK, 3) })

-- M1 / Q / E / R diamonds with names
local abilRow = new("Frame", {
	Position = UDim2.fromOffset(0, 96),
	Size = UDim2.fromOffset(560, 168),
	BackgroundTransparency = 1,
	Parent = stack,
}, {
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 4),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})

type Slot = {
	scale: UIScale,
	fill: UIGradient,
	shade: Frame,
	shadeGrad: UIGradient,
	key: TextLabel,
	keyStroke: UIStroke,
	cdText: TextLabel,
	flash: Frame,
	glow: Frame,
	border: UIStroke,
	borderGrad: UIGradient?,
	name: TextLabel,
	baseName: string,
	readyAt: number,
	total: number,
	ready: boolean,
}
local slots: { [string]: Slot } = {}
local DARK_SEQ = ColorSequence.new(Color3.fromRGB(70, 70, 92), Color3.fromRGB(18, 16, 30))

local function makeSlot(key: string, keyText: string, order: number, ult: boolean)
	local size = if ult then 88 else 78
	local holder = new("Frame", {
		Name = key,
		LayoutOrder = order,
		Size = UDim2.fromOffset(132, 168),
		BackgroundTransparency = 1,
		Parent = abilRow,
	})
	-- unrotated frame holding the diamond and the letter; this is what pops on press
	local box = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(66, 64),
		Size = UDim2.fromOffset(size * 1.42, size * 1.42),
		BackgroundTransparency = 1,
		Parent = holder,
	})
	local scale = new("UIScale", { Parent = box })
	-- gold glow: the ability can be pressed again
	local glow = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size + 18, size + 18),
		Rotation = 45,
		BackgroundColor3 = GOLD,
		BackgroundTransparency = 0.3,
		Visible = false,
		Parent = box,
	}, { corner(13) })
	local diamond = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		Rotation = 45,
		BackgroundColor3 = WHITE,
		Parent = box,
	}, { corner(10) })
	local fill = new("UIGradient", { Rotation = 45, Color = DARK_SEQ, Parent = diamond })
	-- shine on top
	new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.55,
		Parent = diamond,
	}, {
		corner(10),
		new("UIGradient", { Rotation = 45, Transparency = NumberSequence.new({ KP(0, 0.2), KP(0.45, 1), KP(1, 1) }) }),
	})
	-- cooldown shade: melts from top to bottom
	local shade = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.3,
		Visible = false,
		Parent = diamond,
	}, { corner(10) })
	local shadeGrad = new("UIGradient", { Rotation = 45, Parent = shade })
	local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 1, Parent = diamond }, { corner(10) })
	local borderStroke = border(WHITE, if ult then 4 else 3)
	borderStroke.Parent = diamond
	local borderGrad = nil
	if ult then
		borderGrad = new("UIGradient", { Parent = borderStroke })
	end
	local keyStroke = stroke(INK, 3.5)
	local keyLabel = label({
		Size = UDim2.fromScale(1, 1),
		FontFace = F.Title,
		TextSize = if ult then 44 else 38,
		Text = keyText,
		Parent = box,
	}, { keyStroke })
	local cdText = label({
		Size = UDim2.fromScale(1, 1),
		FontFace = F.Title,
		TextSize = if ult then 42 else 38,
		Text = "",
		TextColor3 = Color3.fromRGB(255, 236, 160),
		Parent = box,
	}, { stroke(INK, 3.5) })
	local name = label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 126),
		Size = UDim2.fromOffset(138, 44),
		FontFace = F.Title,
		TextSize = 18,
		LineHeight = 0.9,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = "",
		Parent = holder,
	}, { stroke(INK, 2.5) })
	slots[key] = {
		scale = scale,
		fill = fill,
		shade = shade,
		shadeGrad = shadeGrad,
		key = keyLabel,
		keyStroke = keyStroke,
		cdText = cdText,
		flash = flash,
		glow = glow,
		border = borderStroke,
		borderGrad = borderGrad,
		name = name,
		baseName = "",
		readyAt = 0,
		total = 0,
		ready = true,
	}
end

makeSlot("M1", "M1", 1, false)
makeSlot("Q", "Q", 2, false)
makeSlot("E", "E", 3, false)
makeSlot("R", "R", 4, true)

local function styleSlot(key: string, name: string, color: Color3?)
	local s = slots[key]
	s.name.Text = name
	s.baseName = name
	if color then
		s.fill.Color = ColorSequence.new(color:Lerp(WHITE, 0.1), color:Lerp(Color3.new(0, 0, 0), 0.62))
	else
		s.fill.Color = DARK_SEQ
	end
	if s.borderGrad then
		local c = color or WHITE
		s.borderGrad.Color = ColorSequence.new({ CK(0, c), CK(0.5, WHITE), CK(1, c) })
	end
end
styleSlot("M1", "Punch")
styleSlot("Q", "Dash")
styleSlot("E", "—")
styleSlot("R", "—")

-- how much shade is left: the top is clear (p passed), the bottom is still dark
local function shadeSeq(p: number): NumberSequence
	if p <= 0.002 then
		return NumberSequence.new(0)
	elseif p >= 0.998 then
		return NumberSequence.new(1)
	end
	return NumberSequence.new({ KP(0, 1), KP(p, 1), KP(math.min(p + 0.002, 0.999), 0), KP(1, 0) })
end

---------------------------------------------------------------------
-- ARENA: transformation timer and hero meter, above the health bar
---------------------------------------------------------------------
local formPill = new("Frame", {
	Name = "Form",
	Position = UDim2.fromOffset(2, -46),
	Size = UDim2.fromOffset(0, 38),
	AutomaticSize = Enum.AutomaticSize.X,
	BackgroundColor3 = PANEL,
	BackgroundTransparency = 0.12,
	Visible = false,
	Parent = stack,
}, { corner(19), padding(16) })
local formBorder = border(GOLD, 2.5)
formBorder.Parent = formPill
local formScale = new("UIScale", { Parent = formPill })
local formText = label({
	Size = UDim2.fromScale(0, 1),
	AutomaticSize = Enum.AutomaticSize.X,
	FontFace = F.Title,
	TextSize = 22,
	RichText = true,
	Text = "",
	Parent = formPill,
}, { stroke(INK, 2.5) })
local formEnd, formName = 0, ""

local meterHolder = new("Frame", {
	Name = "Meter",
	Position = UDim2.fromOffset(250, -48),
	Size = UDim2.fromOffset(210, 40),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = stack,
})
local meterLabel = label({
	Size = UDim2.fromOffset(210, 20),
	TextXAlignment = Enum.TextXAlignment.Left,
	FontFace = F.Title,
	TextSize = 18,
	Text = "",
	Parent = meterHolder,
}, { stroke(INK, 2) })
local meterBar = new("Frame", {
	Position = UDim2.fromOffset(0, 22),
	Size = UDim2.fromOffset(210, 14),
	BackgroundColor3 = Color3.fromRGB(16, 12, 26),
	Parent = meterHolder,
}, { corner(7), border(INK, 2) })
local meterFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = WHITE, Parent = meterBar }, { corner(7) })
local meterGrad = new("UIGradient", { Rotation = 90, Parent = meterFill })

---------------------------------------------------------------------
-- Menu tiles at the bottom left (Heroes / Lobby / Settings)
---------------------------------------------------------------------
local tiles = new("Frame", {
	Name = "Menu",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 36, 1, -30),
	Size = UDim2.fromOffset(0, 104),
	AutomaticSize = Enum.AutomaticSize.X,
	BackgroundTransparency = 1,
	ZIndex = 2,
	Parent = root,
}, {
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		Padding = UDim.new(0, 14),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})

local function tile(id: string, title: string, icon: string, color: Color3, order: number, onClick: () -> ()): TextButton
	local b = new("TextButton", {
		Name = id,
		LayoutOrder = order,
		Size = UDim2.fromOffset(104, 104),
		BackgroundColor3 = WHITE,
		AutoButtonColor = false,
		Text = "",
		Parent = tiles,
	}, { corner(10), border(INK, 3) })
	new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(color:Lerp(WHITE, 0.12), color:Lerp(Color3.new(0, 0, 0), 0.5)),
		Parent = b,
	})
	new("Frame", {
		Position = UDim2.fromOffset(6, 6),
		Size = UDim2.new(1, -12, 1, -12),
		BackgroundTransparency = 1,
		Parent = b,
	}, { corner(7), border(WHITE, 2, 0.6) })
	label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(70, 64),
		FontFace = F.Body,
		TextSize = 50,
		Text = icon,
		Parent = b,
	})
	label({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -3),
		Size = UDim2.fromOffset(98, 28),
		FontFace = F.Title,
		TextScaled = true,
		Text = title,
		Parent = b,
	}, { stroke(INK, 3), new("UITextSizeConstraint", { MaxTextSize = 21 }) })
	local sc = new("UIScale", { Parent = b })
	hoverButton(b, sc, onClick)
	return b
end

---------------------------------------------------------------------
-- Windows: Heroes and Settings
---------------------------------------------------------------------
local openPanel: Frame? = nil
local panelScales: { [Frame]: UIScale } = {}

local function hidePanel(p: Frame)
	p.Visible = false
	if openPanel == p then
		openPanel = nil
	end
end
showPanel = function(p: Frame)
	if openPanel and openPanel ~= p then
		openPanel.Visible = false
	end
	openPanel = p
	p.Visible = true
	pop(panelScales[p], 0.75, 0.28)
end
local function togglePanel(p: Frame)
	if p.Visible then
		hidePanel(p)
	else
		showPanel(p)
	end
end

local function makePanel(id: string, title: string, w: number, h: number): (Frame, Frame)
	local p = new("Frame", {
		Name = id,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.05,
		Visible = false,
		ZIndex = 20,
		Parent = overLayer,
	}, { corner(22), border(WHITE, 2, 0.55) })
	panelScales[p] = new("UIScale", { Parent = p })
	label({
		Position = UDim2.fromOffset(0, 16),
		Size = UDim2.new(1, 0, 0, 56),
		FontFace = F.Title,
		TextSize = 46,
		Text = Config.Upper(title),
		Parent = p,
	}, { gradient(WHITE, GOLD), stroke(INK, 4) })
	local close = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 16),
		Size = UDim2.fromOffset(52, 52),
		BackgroundColor3 = Color3.fromRGB(225, 60, 72),
		AutoButtonColor = false,
		Text = "",
		Parent = p,
	}, { corner(12), border(INK, 3) })
	label({ Size = UDim2.fromScale(1, 1), FontFace = F.Title, TextSize = 30, Text = "X", Parent = close }, { stroke(INK, 2.5) })
	hoverButton(close, new("UIScale", { Parent = close }), function()
		hidePanel(p)
	end)
	local content = new("Frame", {
		Position = UDim2.fromOffset(24, 90),
		Size = UDim2.new(1, -48, 1, -110),
		BackgroundTransparency = 1,
		Parent = p,
	})
	return p, content
end

-- heroes window: round medallions with the 3D statue
local heroContent: Frame
heroPanel, heroContent = makePanel("HeroesPanel", "Heroes", 900, 650)
local heroGrid = new("ScrollingFrame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	Parent = heroContent,
}, {
	new("UIGridLayout", {
		CellSize = UDim2.fromOffset(190, 262),
		CellPadding = UDim2.fromOffset(18, 18),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
	new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }),
})
local heroCards: { [string]: { text: TextLabel, grad: UIGradient } } = {}
local SELECT_BLUE = ColorSequence.new(Color3.fromRGB(110, 190, 255), Color3.fromRGB(30, 92, 210))
local SELECT_GREEN = ColorSequence.new(Color3.fromRGB(110, 240, 140), Color3.fromRGB(20, 150, 70))

-- put the hero statue into a ViewportFrame (bust = upper body only, for medallions)
local function statueInto(vp: ViewportFrame, cam: Camera, hero: any, bust: boolean): PVInstance?
	local src = ReplicatedStorage:FindFirstChild("HeroStatues")
	local statue = src and src:FindFirstChild(hero.Name)
	if not statue or not statue:IsA("PVInstance") then
		return nil
	end
	local m = statue:Clone() :: PVInstance
	m:PivotTo(CFrame.identity)
	m.Parent = vp
	local cf, size
	if m:IsA("Model") then
		cf, size = m:GetBoundingBox()
	else
		cf, size = (m :: BasePart).CFrame, (m :: BasePart).Size
	end
	local center = cf.Position
	local half = math.tan(math.rad(cam.FieldOfView) / 2)
	if bust then
		-- upper ~45% of the figure: head and shoulders
		local focus = center + Vector3.new(0, size.Y * 0.28, 0)
		local dist = (size.Y * 0.27) / half
		cam.CFrame = CFrame.lookAt(focus + Vector3.new(0, size.Y * 0.03, -dist), focus)
	else
		local dist = (size.Y * 0.5 + 0.7) / half
		cam.CFrame = CFrame.lookAt(center + Vector3.new(0, size.Y * 0.05, -dist), center)
	end
	return m
end

local function buildHeroCards()
	for _, c in heroGrid:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	table.clear(heroCards)
	for _, hero in heroes do
		local cardF = new("Frame", {
			Name = hero.Id,
			LayoutOrder = hero.Order or 99,
			BackgroundColor3 = WHITE,
			BackgroundTransparency = 0.93,
			Parent = heroGrid,
		}, { corner(16) })
		local medal = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 12),
			Size = UDim2.fromOffset(150, 150),
			BackgroundColor3 = WHITE,
			Parent = cardF,
		}, {
			corner(),
			new("UIGradient", {
				Rotation = 90,
				Color = ColorSequence.new(hero.Color:Lerp(WHITE, 0.35), hero.Color:Lerp(Color3.new(0, 0, 0), 0.4)),
			}),
		})
		local vp = new("ViewportFrame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Ambient = Color3.fromRGB(160, 160, 175),
			LightColor = Color3.fromRGB(255, 246, 230),
			LightDirection = Vector3.new(-0.4, -1, 0.7),
			Parent = medal,
		})
		local cam = new("Camera", { FieldOfView = 30, Parent = vp })
		vp.CurrentCamera = cam
		if not statueInto(vp, cam, hero, true) then
			label({ Size = UDim2.fromScale(1, 1), FontFace = F.Body, TextSize = 70, Text = hero.E.Icon or "❔", Parent = medal })
		end
		new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = medal }, { corner(), border(WHITE, 4) })
		if hero.New then
			label({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0, 14),
				Size = UDim2.fromOffset(120, 26),
				FontFace = F.Title,
				TextSize = 22,
				Text = "NEW",
				TextColor3 = Color3.fromRGB(255, 222, 60),
				Parent = cardF,
			}, { stroke(INK, 2.5) })
		end
		label({
			Position = UDim2.fromOffset(0, 166),
			Size = UDim2.new(1, 0, 0, 36),
			FontFace = F.Title,
			TextScaled = true,
			Text = Config.Upper(hero.Name),
			Parent = cardF,
		}, { stroke(INK, 3), new("UITextSizeConstraint", { MaxTextSize = 28 }) })
		local btn = new("TextButton", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -10),
			Size = UDim2.fromOffset(164, 44),
			BackgroundColor3 = WHITE,
			AutoButtonColor = false,
			Text = "",
			Parent = cardF,
		}, { corner(10), border(INK, 3) })
		local grad = new("UIGradient", { Rotation = 90, Color = SELECT_BLUE, Parent = btn })
		local bt = label({ Size = UDim2.fromScale(1, 1), FontFace = F.Title, TextSize = 24, Text = "EQUIP", Parent = btn }, { stroke(INK, 2.5) })
		hoverButton(btn, new("UIScale", { Parent = btn }), function()
			menu("pick", hero.Id)
			hidePanel(heroPanel)
		end)
		heroCards[hero.Id] = { text = bt, grad = grad }
	end
end

local function refreshHeroCards()
	for id, c in heroCards do
		local mine = currentHero ~= nil and currentHero.Id == id
		c.text.Text = if mine then "EQUIPPED ✓" else "EQUIP"
		c.grad.Color = if mine then SELECT_GREEN else SELECT_BLUE
	end
end

-- settings window
local settingsPanel, settingsContent = makePanel("SettingsPanel", "Settings", 620, 380)
new("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = settingsContent })
local OFF_SEQ = ColorSequence.new(Color3.fromRGB(150, 150, 165), Color3.fromRGB(80, 80, 96))
local function toggleRow(order: number, text: string, key: string)
	local row = new("Frame", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 68),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.93,
		Parent = settingsContent,
	}, { corner(14) })
	label({
		Position = UDim2.fromOffset(20, 0),
		Size = UDim2.new(1, -170, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		FontFace = F.Title,
		TextSize = 28,
		Text = text,
		Parent = row,
	}, { stroke(INK, 2.5) })
	local sw = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -16, 0.5, 0),
		Size = UDim2.fromOffset(120, 46),
		BackgroundColor3 = WHITE,
		AutoButtonColor = false,
		Text = "",
		Parent = row,
	}, { corner(23), border(INK, 3) })
	local g = new("UIGradient", { Rotation = 90, Parent = sw })
	local t = label({ Size = UDim2.fromScale(1, 1), FontFace = F.Title, TextSize = 24, Parent = sw }, { stroke(INK, 2.5) })
	local function refresh()
		local on = Settings[key]
		g.Color = if on then SELECT_GREEN else OFF_SEQ
		t.Text = if on then "ON" else "OFF"
	end
	hoverButton(sw, new("UIScale", { Parent = sw }), function()
		Settings[key] = not Settings[key]
		refresh()
	end)
	refresh()
end
toggleRow(1, "Screen shake", "Shake")
toggleRow(2, "Damage numbers", "DamageNumbers")
toggleRow(3, "Hit flashes", "Flashes")

local heroesTile = tile("Heroes", "Heroes", "🦸", Color3.fromRGB(240, 170, 40), 1, function()
	togglePanel(heroPanel)
end)
local lobbyTile = tile("Lobby", "Lobby", "🏠", Color3.fromRGB(225, 70, 70), 1, function()
	menu("lobby")
end)
local emotesTile = tile("Emotes", "Emotes", "💃", Color3.fromRGB(230, 80, 160), 2, function()
	HUD.ToggleEmotes()
end)
local emotesKey = keyBadge("B", GOLD, 30)
emotesKey.AnchorPoint = Vector2.new(1, 0)
emotesKey.Position = UDim2.new(1, 8, 0, -8)
emotesKey.Parent = emotesTile
tile("Settings", "Settings", "⚙️", Color3.fromRGB(140, 80, 230), 3, function()
	togglePanel(settingsPanel)
end)
heroesTile.Visible = false
lobbyTile.Visible = false

---------------------------------------------------------------------
-- Ping at the top, next to the Roblox buttons
---------------------------------------------------------------------
local pingPill = new("Frame", {
	Name = "Ping",
	Size = UDim2.fromOffset(0, 44),
	AutomaticSize = Enum.AutomaticSize.X,
	BackgroundColor3 = Color3.fromRGB(12, 12, 20),
	BackgroundTransparency = 0.3,
	ZIndex = 2,
	Parent = root,
}, { corner(22), padding(18) })
local pingText = label({
	Size = UDim2.fromScale(0, 1),
	AutomaticSize = Enum.AutomaticSize.X,
	FontFace = F.Label,
	TextSize = 24,
	RichText = true,
	Text = "📶  — ms",
	Parent = pingPill,
})
local function placePing()
	local inset = GuiService.TopbarInset
	local s = rootScale.Scale
	if inset.Width > 0 then
		local y = inset.Min.Y + (inset.Height - 44 * s) / 2
		pingPill.Position = UDim2.fromOffset((inset.Min.X + 8) / s, math.max(y, 4) / s)
	else
		pingPill.Position = UDim2.fromOffset(12, 12)
	end
end
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(placePing)
rootScale:GetPropertyChangedSignal("Scale"):Connect(placePing)
placePing()
task.spawn(function()
	while true do
		local ms = math.floor(player:GetNetworkPing() * 1000 + 0.5)
		local color = if ms < 90 then "#7CFF9B" elseif ms < 180 then "#FFE27A" else "#FF7A7A"
		pingText.Text = string.format('📶  <font color="%s">%d ms</font>', color, ms)
		task.wait(1)
	end
end)

---------------------------------------------------------------------
-- Kill counter at the top right: your kills, pops on every new one
---------------------------------------------------------------------
local killPill = new("Frame", {
	Name = "Kills",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -12, 0, 12),
	Size = UDim2.fromOffset(0, 48),
	AutomaticSize = Enum.AutomaticSize.X,
	BackgroundColor3 = Color3.fromRGB(12, 12, 20),
	BackgroundTransparency = 0.3,
	ZIndex = 2,
	Parent = root,
}, {
	corner(24),
	padding(18),
	border(GOLD, 2, 0.5),
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
local killScale = new("UIScale", { Parent = killPill })
label({
	LayoutOrder = 1,
	Size = UDim2.fromOffset(0, 48),
	AutomaticSize = Enum.AutomaticSize.X,
	FontFace = F.Body,
	TextSize = 26,
	Text = "💀",
	Parent = killPill,
})
label({
	LayoutOrder = 2,
	Size = UDim2.fromOffset(0, 48),
	AutomaticSize = Enum.AutomaticSize.X,
	FontFace = F.Title,
	TextSize = 22,
	Text = "KILLS",
	TextColor3 = Color3.fromRGB(255, 236, 200),
	Parent = killPill,
}, { stroke(INK, 2.5) })
local killNum = label({
	LayoutOrder = 3,
	Size = UDim2.fromOffset(0, 48),
	AutomaticSize = Enum.AutomaticSize.X,
	FontFace = F.Title,
	TextSize = 34,
	Text = "0",
	Parent = killPill,
}, { stroke(INK, 3) })
local KILL_SEQ = ColorSequence.new(WHITE, GOLD)
local KILL_FLASH = ColorSequence.new(WHITE, Color3.fromRGB(255, 110, 90))
local killGrad = new("UIGradient", { Rotation = 90, Color = KILL_SEQ, Parent = killNum })

-- in the top bar row, on the right (the ping sits on the left)
local function placeKills()
	local inset = GuiService.TopbarInset
	local s = rootScale.Scale
	if inset.Width > 0 then
		local y = inset.Min.Y + (inset.Height - 48 * s) / 2
		killPill.Position = UDim2.fromOffset((inset.Max.X - 8) / s, math.max(y, 4) / s)
	else
		killPill.Position = UDim2.new(1, -12, 0, 12)
	end
end
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(placeKills)
rootScale:GetPropertyChangedSignal("Scale"):Connect(placeKills)
placeKills()

local killToken = 0
local function setKills(n: number, fresh: boolean)
	killNum.Text = tostring(n)
	if not fresh then
		return
	end
	killToken += 1
	local my = killToken
	pop(killScale, 1.45, 0.4)
	killGrad.Color = KILL_FLASH
	task.delay(0.45, function()
		if my == killToken then
			killGrad.Color = KILL_SEQ
		end
	end)
	-- "+1" drops out of the counter and fades
	local plusStroke = stroke(INK, 3)
	local plus = label({
		AnchorPoint = Vector2.new(1, 0),
		Position = killPill.Position + UDim2.fromOffset(-14, 40),
		Size = UDim2.fromOffset(90, 44),
		TextXAlignment = Enum.TextXAlignment.Right,
		FontFace = F.Comic,
		TextSize = 44,
		Text = "+1",
		ZIndex = 3,
		Parent = root,
	}, { plusStroke, gradient(WHITE, GOLD) })
	tween(plus, 0.9, { Position = plus.Position + UDim2.fromOffset(0, 36), TextTransparency = 1 })
	tween(plusStroke, 0.9, { Transparency = 1 })
	task.delay(0.95, function()
		plus:Destroy()
	end)
end
task.spawn(function()
	local stats = player:WaitForChild("leaderstats")
	local kills = stats:WaitForChild("Kills") :: IntValue
	local last = kills.Value
	setKills(last, false)
	kills.Changed:Connect(function(v: number)
		setKills(v, v > last)
		last = v
	end)
end)

---------------------------------------------------------------------
-- Emote wheel (B): emotes around a circle, the picked one in the middle
---------------------------------------------------------------------
local WHEEL_R = 205 -- from the wheel's center to each emote
local wheel = new("Frame", {
	Name = "EmoteWheel",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(600, 600),
	BackgroundColor3 = PANEL,
	BackgroundTransparency = 0.35,
	Visible = false,
	ZIndex = 25,
	Parent = overLayer,
}, { corner(), border(GOLD, 2, 0.5) })
local wheelScale = new("UIScale", { Parent = wheel })

local hub = new("Frame", {
	Name = "Hub",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(220, 220),
	BackgroundColor3 = INK,
	BackgroundTransparency = 0.1,
	Parent = wheel,
}, { corner(), border(GOLD, 3, 0.2) })
local hubScale = new("UIScale", { Parent = hub })
local hubIcon = label({
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 24),
	Size = UDim2.fromOffset(120, 74),
	FontFace = F.Body,
	TextSize = 62,
	Parent = hub,
})
local hubTitle = label({
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 100),
	Size = UDim2.fromOffset(200, 40),
	FontFace = F.Title,
	TextSize = 30,
	Parent = hub,
}, { stroke(INK, 3) })
local hubGrad = new("UIGradient", { Rotation = 90, Parent = hubTitle })
local hubSub = label({
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 142),
	Size = UDim2.fromOffset(190, 44),
	TextSize = 18,
	TextWrapped = true,
	TextColor3 = SOFT,
	Parent = hub,
})

local function setHub(icon: string, title: string, sub: string, color: Color3?)
	hubIcon.Text = icon
	hubTitle.Text = title
	hubSub.Text = sub
	hubGrad.Color = ColorSequence.new(WHITE, color or GOLD)
end
local function resetHub()
	setHub("😎", "EMOTES", "Click one or press 1-8\nB to close")
end
resetHub()

local wheelOpen = false
local wheelToken = 0
local slotScales: { UIScale } = {}

local function closeWheel()
	if not wheelOpen then
		return
	end
	wheelOpen = false
	wheelToken += 1
	local my = wheelToken
	tween(wheelScale, 0.12, { Scale = 0.6 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(0.12, function()
		if my == wheelToken then
			wheel.Visible = false
		end
	end)
end

local function openWheel()
	if wheelOpen then
		return
	end
	wheelOpen = true
	wheelToken += 1
	local my = wheelToken
	resetHub()
	wheel.Visible = true
	pop(wheelScale, 0.6, 0.28)
	for i, sc in slotScales do
		sc.Scale = 0
		task.delay(0.025 * i, function()
			if my == wheelToken then
				tween(sc, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
			end
		end)
	end
end

local WHY: { [string]: { string } } = {
	moving = { "STAND STILL!", "Stop moving, then pick again" },
	busy = { "NOT NOW!", "You can't emote right now" },
}
local function pickEmote(i: number)
	local e = Emotes.List[i]
	if not e or not wheelOpen then
		return
	end
	local ok, why = Emotes.Play(e)
	if ok then
		closeWheel()
	else
		local text = WHY[why or "busy"] or WHY.busy
		setHub("✋", text[1], text[2], PINK)
		pop(hubScale, 1.15, 0.25)
	end
end

for i, e in Emotes.List do
	local a = math.rad(-90 + (i - 1) * 360 / #Emotes.List)
	local dir = Vector2.new(math.cos(a), math.sin(a))
	local b = new("TextButton", {
		Name = e.Id,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, dir.X * WHEEL_R, 0.5, dir.Y * WHEEL_R),
		Size = UDim2.fromOffset(134, 134),
		BackgroundColor3 = WHITE,
		AutoButtonColor = false,
		Text = "",
		Parent = wheel,
	}, { corner(), border(INK, 3) })
	new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(e.Color:Lerp(WHITE, 0.15), e.Color:Lerp(Color3.new(0, 0, 0), 0.5)),
		Parent = b,
	})
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -12, 1, -12),
		BackgroundTransparency = 1,
		Parent = b,
	}, { corner(), border(WHITE, 2, 0.6) })
	label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(80, 64),
		FontFace = F.Body,
		TextSize = 52,
		Text = e.Icon,
		Parent = b,
	})
	label({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.fromOffset(112, 26),
		FontFace = F.Title,
		TextSize = 21,
		Text = Config.Upper(e.Name),
		Parent = b,
	}, { stroke(INK, 3) })
	-- number key on the top-left rim, clear of the name
	local kb = keyBadge(tostring(i), GOLD, 32)
	kb.AnchorPoint = Vector2.new(0.5, 0.5)
	kb.Position = UDim2.fromScale(0.15, 0.15)
	kb.Parent = b
	local sc = new("UIScale", { Parent = b })
	table.insert(slotScales, sc)
	b.MouseEnter:Connect(function()
		tween(sc, 0.12, { Scale = 1.12 })
		setHub(e.Icon, Config.Upper(e.Name), "Click to play", e.Color:Lerp(WHITE, 0.25))
	end)
	b.MouseLeave:Connect(function()
		tween(sc, 0.12, { Scale = 1 })
		resetHub()
	end)
	b.Activated:Connect(function()
		pickEmote(i)
	end)
end

function HUD.ToggleEmotes()
	if wheelOpen then
		closeWheel()
	else
		openWheel()
	end
end

function HUD.CloseEmotes()
	closeWheel()
end

function HUD.EmotesOpen(): boolean
	return wheelOpen
end

function HUD.PickEmote(i: number)
	pickEmote(i)
end

---------------------------------------------------------------------
-- ARENA: combo counter
---------------------------------------------------------------------
local comboHolder = new("Frame", {
	Name = "Combo",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -80, 0.42, 0),
	Size = UDim2.fromOffset(320, 176),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = arenaLayer,
})
local comboScale = new("UIScale", { Parent = comboHolder })
local comboNum = label({
	Size = UDim2.new(1, 0, 0, 124),
	TextXAlignment = Enum.TextXAlignment.Right,
	FontFace = F.Comic,
	TextSize = 132,
	Rotation = -6,
	Text = "0",
	Parent = comboHolder,
}, { stroke(INK, 5) })
local comboGrad = new("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, GOLD), Parent = comboNum })
label({
	Position = UDim2.fromOffset(0, 116),
	Size = UDim2.new(1, 0, 0, 42),
	TextXAlignment = Enum.TextXAlignment.Right,
	FontFace = F.Title,
	TextSize = 36,
	Rotation = -6,
	Text = "COMBO!",
	Parent = comboHolder,
}, { gradient(GOLD, FLAME), stroke(INK, 3.5) })

local comboCount, comboLast = 0, 0

---------------------------------------------------------------------
-- On top of everything: red screen edges when hurt
---------------------------------------------------------------------
local edges: { Frame } = {}
local function edge(size: UDim2, pos: UDim2, anchor: Vector2, rotation: number)
	table.insert(
		edges,
		new("Frame", {
			AnchorPoint = anchor,
			Position = pos,
			Size = size,
			BackgroundColor3 = Color3.fromRGB(225, 20, 45),
			BackgroundTransparency = 1,
			Parent = overLayer,
		}, {
			new("UIGradient", { Rotation = rotation, Transparency = NumberSequence.new({ KP(0, 0), KP(1, 1) }) }),
		})
	)
end
edge(UDim2.fromScale(1, 0.28), UDim2.fromScale(0, 0), Vector2.zero, 90)
edge(UDim2.fromScale(1, 0.28), UDim2.fromScale(0, 1), Vector2.new(0, 1), -90)
edge(UDim2.fromScale(0.2, 1), UDim2.fromScale(0, 0), Vector2.zero, 0)
edge(UDim2.fromScale(0.2, 1), UDim2.fromScale(1, 0), Vector2.new(1, 0), 180)

local vignetteFlash = 0
local lowHp = false

---------------------------------------------------------------------
-- On top of everything: kill feed
---------------------------------------------------------------------
local feed = new("Frame", {
	Name = "KillFeed",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -26, 0, 80),
	Size = UDim2.fromOffset(560, 340),
	BackgroundTransparency = 1,
	Parent = overLayer,
}, {
	new("UIListLayout", {
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
local feedOrder = 0

---------------------------------------------------------------------
-- On top of everything: big notice in the center
---------------------------------------------------------------------
local notice = new("Frame", {
	Name = "Notice",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.3),
	Size = UDim2.fromOffset(1500, 180),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = overLayer,
})
local noticeScale = new("UIScale", { Parent = notice })
local noticeText = label({ Size = UDim2.new(1, 0, 0, 118), FontFace = F.Title, TextSize = 100, Text = "", Parent = notice })
local noticeGrad = new("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, GOLD), Parent = noticeText })
local noticeStroke = stroke(INK, 6)
noticeStroke.Parent = noticeText
local noticeSub = label({ Position = UDim2.fromOffset(0, 118), Size = UDim2.new(1, 0, 0, 44), TextSize = 30, Text = "", Parent = notice })
local noticeSubStroke = stroke(INK, 3)
noticeSubStroke.Parent = noticeSub
local noticeToken = 0

---------------------------------------------------------------------
-- On top of everything: ultimate banner
---------------------------------------------------------------------
local cutDim = new("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 7,
	Parent = overLayer,
})
-- the banner runs across the top of the screen so it doesn't hide the ultimate itself
local CUT_Y = 0.2
local CUT_IN = UDim2.new(1, 1800, CUT_Y, 0)
local cut = new("Frame", {
	Name = "CutIn",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = CUT_IN,
	Size = UDim2.fromOffset(3400, 176),
	Rotation = -7,
	BackgroundColor3 = INK,
	BackgroundTransparency = 0.04,
	Visible = false,
	ZIndex = 8,
	Parent = overLayer,
})
local cutTop = new("Frame", { AnchorPoint = Vector2.new(0, 1), Size = UDim2.new(1, 0, 0, 14), BackgroundColor3 = FLAME, Parent = cut })
local cutBottom = new("Frame", { Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 14), BackgroundColor3 = FLAME, Parent = cut })
new("Frame", { Position = UDim2.new(0, 0, 1, 24), Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = WHITE, Parent = cut })
new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 0, -24), Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = WHITE, Parent = cut })
local cutName = label({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, -60, 0.4, 0),
	Size = UDim2.fromOffset(1400, 106),
	FontFace = F.Title,
	TextSize = 96,
	Text = "",
	Parent = cut,
})
local cutNameStroke = stroke(FLAME, 6)
cutNameStroke.Parent = cutName
local cutAbility = label({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 160, 0.83, 0),
	Size = UDim2.fromOffset(1200, 46),
	TextSize = 38,
	Text = "",
	Parent = cut,
}, { stroke(INK, 3) })
local cutToken = 0

---------------------------------------------------------------------
-- On top of everything: death screen
---------------------------------------------------------------------
local death = new("Frame", {
	Name = "Death",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(14, 0, 8),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 10,
	Parent = overLayer,
})
local deathText = label({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.42),
	Size = UDim2.fromOffset(1400, 130),
	FontFace = F.Title,
	TextSize = 116,
	Text = "DEFEATED",
	Parent = death,
}, {
	gradient(Color3.fromRGB(255, 215, 215), Color3.fromRGB(230, 30, 60)),
	stroke(INK, 6),
})
local deathScale = new("UIScale", { Parent = deathText })
local deathSub = label({
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0.42, 76),
	Size = UDim2.fromOffset(900, 44),
	TextSize = 32,
	Text = "",
	Parent = death,
}, { stroke(INK, 3) })
local deathToken = 0

---------------------------------------------------------------------
-- API
---------------------------------------------------------------------
local titleToken = 0
local titleTweens: { Tween } = {}
local refreshMeter: () -> () -- assigned below (hero meter)
local TITLE_BIG = UDim2.new(0.5, 0, 0, 64)
local TITLE_SMALL = UDim2.new(0.5, 0, 0, 12)

-- "EQUIP / EQUIPPED" labels above statues (changed only on this player's screen)
local function refreshStatueLabels()
	local folder = workspace:FindFirstChild("LobbyHeroes")
	if not folder then
		return
	end
	for _, m in folder:GetChildren() do
		local gui = m:FindFirstChild("HeroName", true)
		local sel = gui and gui:FindFirstChild("Select")
		if sel and sel:IsA("TextLabel") then
			local mine = currentHero ~= nil and m.Name == "Hero_" .. currentHero.Id
			sel.Text = if mine then "EQUIPPED ✓" else "EQUIP"
			sel.TextColor3 = if mine then Color3.fromRGB(110, 235, 120) else Color3.fromRGB(90, 170, 255)
		end
	end
end
task.spawn(function()
	local folder = workspace:WaitForChild("LobbyHeroes", 120)
	if folder then
		folder.DescendantAdded:Connect(function(d)
			if d.Name == "Select" then
				task.defer(refreshStatueLabels)
			end
		end)
		refreshStatueLabels()
	end
end)

-- PLAY button and the line above it
local function refreshPlay()
	if currentHero then
		playText.Text = "PLAY!"
		playGrad.Color = PLAY_GREEN
		setHint({ string.format('Equipped: <font color="#%s">%s</font>', currentHero.Color:Lerp(WHITE, 0.2):ToHex(), Config.Upper(currentHero.Name)) })
	else
		playText.Text = "PICK A HERO"
		playGrad.Color = PLAY_BLUE
		setHint({ "Walk up to a statue and press", { Key = "E" } })
	end
end

function HUD.Init(heroList: { [string]: any })
	heroes = heroList
	buildHeroCards()
	refreshHeroCards()
end

function HUD.SetMode(m: string)
	if m == mode then
		return
	end
	mode = m
	lobbyLayer.Visible = m == "lobby"
	arenaLayer.Visible = m == "arena"
	heroesTile.Visible = m == "lobby"
	lobbyTile.Visible = m == "arena"
	if openPanel and m == "arena" then
		hidePanel(openPanel)
	end
	if m == "arena" then
		stack.Position = STACK_POS - UDim2.fromOffset(640, 0)
		tween(stack, 0.5, { Position = STACK_POS }, Enum.EasingStyle.Back)
	else
		-- big title when entering the lobby, then it slides up and
		-- shrinks so it doesn't cover the labels above the statues
		titleToken += 1
		local myTitle = titleToken
		for _, t in titleTweens do
			t:Cancel()
		end
		table.clear(titleTweens)
		titleBox.Position = TITLE_BIG
		titlePill.Visible = true
		pop(titleScale, 0.6, 0.45)
		task.delay(5, function()
			if myTitle ~= titleToken or mode ~= "lobby" then
				return
			end
			titlePill.Visible = false
			table.insert(titleTweens, tween(titleScale, 0.5, { Scale = 0.5 }, Enum.EasingStyle.Quint))
			table.insert(titleTweens, tween(titleBox, 0.5, { Position = TITLE_SMALL }, Enum.EasingStyle.Quint))
		end)
		cardHolder.Visible = currentHero ~= nil
		if currentHero then
			pop(cardScale, 0.7, 0.4)
		end
		pop(playScale, 0.6, 0.4)
		refreshPlay()
	end
end

function HUD.SetHero(hero: any)
	if not hero then
		return
	end
	currentHero = hero
	local c = hero.Color
	local c2 = hero.Color2 or WHITE
	-- lobby card
	cardBorder.Color = c
	previewBg.BackgroundColor3 = c
	cardName.Text = Config.Upper(hero.Name)
	cardName.TextColor3 = c
	cardDesc.Text = hero.Description or ""
	for slot, row in cardRows do
		local ab = hero[slot]
		row.badge.BackgroundColor3 = c
		row.icon.Text = ab.Icon or ""
		row.name.Text = ab.Name
		row.desc.Text = ab.Description or ""
	end
	setPreview(hero)
	if mode == "lobby" then
		cardHolder.Visible = true
		pop(cardScale, 0.6, 0.4)
		pop(playScale, 0.7, 0.35)
		refreshPlay()
	end
	refreshHeroCards()
	refreshStatueLabels()
	-- arena
	abilLabel.Text = string.format('Abilities:  <font color="#%s">%s</font>', c:Lerp(WHITE, 0.2):ToHex(), Config.Upper(hero.Name))
	styleSlot("E", hero.E.Name, c)
	styleSlot("R", hero.R.Name, c2:Lerp(c, 0.4))
	styleSlot("M1", if hero.M1 and hero.M1.Name then hero.M1.Name else "Punch", if hero.M1 then c:Lerp(Color3.fromRGB(60, 60, 80), 0.6) else nil)
	refreshMeter()
end

function HUD.SetHealth(h: number, max: number)
	local frac = if max > 0 then math.clamp(h / max, 0, 1) else 0
	local before = hpFill.Size.X.Scale
	tween(hpFill, 0.12, { Size = UDim2.fromScale(frac, 1) })
	if frac < before then
		task.delay(0.4, function()
			if hpFill.Size.X.Scale <= frac + 0.001 then
				tween(hpLag, 0.45, { Size = UDim2.fromScale(frac, 1) })
			end
		end)
	else
		hpLag.Size = UDim2.fromScale(frac, 1)
	end
	hpText.Text = tostring(math.ceil(math.max(h, 0)))
	hpGrad.Color = if frac > 0.3 then HP_SEQ else HP_LOW_SEQ
	lowHp = frac > 0 and frac <= 0.3
end

-- Start a slot cooldown (M1, Q, E, R). The diamond itself updates every frame.
function HUD.SetCooldown(key: string, duration: number)
	local s = slots[key]
	if not s then
		return
	end
	s.readyAt = os.clock() + duration
	s.total = duration
	s.ready = false
end

-- The ability can be pressed again (window seconds): the diamond glows and the name changes
local recastInfo: { [string]: { untilT: number } } = {}
function HUD.SetRecast(key: string, window: number?, name: string?)
	local s = slots[key]
	if not s then
		return
	end
	if window and window > 0 then
		recastInfo[key] = { untilT = os.clock() + window }
		s.glow.Visible = true
		s.name.Text = name or s.baseName
		s.name.TextColor3 = GOLD
		pop(s.scale, 1.25, 0.3)
	else
		recastInfo[key] = nil
		s.glow.Visible = false
		s.name.Text = s.baseName
		s.name.TextColor3 = WHITE
	end
end

-- Watch our own character: transformation (FormName/FormEnd) and meter (Meter)
local watchConns: { RBXScriptConnection } = {}
local watchedChar: Model? = nil
refreshMeter = function()
	local c = watchedChar
	local hero = currentHero
	local show = c ~= nil and hero ~= nil and hero.Meter ~= nil
	meterHolder.Visible = show
	if show then
		local color = hero.Meter.Color or hero.Color
		meterLabel.Text = Config.Upper(hero.Meter.Name or "Meter")
		meterLabel.TextColor3 = color:Lerp(WHITE, 0.35)
		meterGrad.Color = ColorSequence.new(color:Lerp(WHITE, 0.3), color:Lerp(Color3.new(0, 0, 0), 0.3))
		local v = (c :: Model):GetAttribute("Meter")
		tween(meterFill, 0.15, { Size = UDim2.fromScale(math.clamp(if type(v) == "number" then v else 0, 0, 1), 1) })
	end
end
local function refreshForm()
	local c = watchedChar
	local name = c and c:GetAttribute("FormName")
	formName = if type(name) == "string" then name else ""
	local fe = c and c:GetAttribute("FormEnd")
	formEnd = if type(fe) == "number" then fe else 0
	local was = formPill.Visible
	formPill.Visible = formName ~= ""
	if formName ~= "" and not was then
		formBorder.Color = if currentHero then currentHero.Color else GOLD
		pop(formScale, 1.4, 0.3)
	end
end
function HUD.WatchCharacter(c: Model)
	for _, conn in watchConns do
		conn:Disconnect()
	end
	table.clear(watchConns)
	watchedChar = c
	table.insert(watchConns, c:GetAttributeChangedSignal("FormName"):Connect(refreshForm))
	table.insert(watchConns, c:GetAttributeChangedSignal("FormEnd"):Connect(refreshForm))
	table.insert(watchConns, c:GetAttributeChangedSignal("Meter"):Connect(refreshMeter))
	refreshForm()
	refreshMeter()
	for key in recastInfo do
		HUD.SetRecast(key, 0)
	end
end

-- Cooldown from the server: correct it only if it differs a lot
function HUD.SyncCooldown(key: string, duration: number)
	local s = slots[key]
	if s and math.abs(s.readyAt - (os.clock() + duration)) > 0.3 then
		HUD.SetCooldown(key, duration)
	end
end

function HUD.Pressed(key: string)
	local s = slots[key]
	if s then
		pop(s.scale, 0.84, 0.25)
	end
end

function HUD.AddCombo()
	comboCount += 1
	comboLast = os.clock()
	comboNum.Text = tostring(comboCount)
	local hot = if comboCount >= 10 then PINK elseif comboCount >= 6 then FLAME elseif comboCount >= 3 then GOLD else WHITE
	comboGrad.Color = ColorSequence.new(WHITE, hot)
	comboHolder.Visible = true
	pop(comboScale, 1.5, 0.3)
end

function HUD.DamageFlash(heavy: boolean?)
	vignetteFlash = math.max(vignetteFlash, if heavy then 0.9 else 0.6)
end

function HUD.Notice(text: string, sub: string?, color: Color3?, small: boolean?)
	noticeToken += 1
	local my = noticeToken
	noticeText.Text = text
	noticeText.TextSize = if small then 54 else 100
	noticeSub.Text = sub or ""
	noticeGrad.Color = ColorSequence.new(WHITE, color or GOLD)
	noticeText.TextTransparency = 0
	noticeSub.TextTransparency = 0
	noticeStroke.Transparency = 0
	noticeSubStroke.Transparency = 0
	notice.Visible = true
	pop(noticeScale, 2, 0.3)
	task.delay(2.4, function()
		if my ~= noticeToken then
			return
		end
		tween(noticeText, 0.35, { TextTransparency = 1 })
		tween(noticeSub, 0.35, { TextTransparency = 1 })
		tween(noticeStroke, 0.35, { Transparency = 1 })
		tween(noticeSubStroke, 0.35, { Transparency = 1 })
		task.delay(0.36, function()
			if my == noticeToken then
				notice.Visible = false
			end
		end)
	end)
end

function HUD.KillFeed(killer: string?, killerHero: any?, victim: string, victimHero: any?)
	feedOrder += 1
	local function tag(name: string, hero: any?): string
		local hex = if hero then hero.Color:ToHex() else "ffffff"
		return string.format('<font color="#%s">%s</font>', hex, esc(name))
	end
	local text = if killer then tag(killer, killerHero) .. "   ⚔   " .. tag(victim, victimHero) else "💀   " .. tag(victim, victimHero)
	local entry = new("Frame", {
		LayoutOrder = feedOrder,
		Size = UDim2.fromOffset(0, 44),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.15,
		Parent = feed,
	}, {
		corner(12),
		padding(16),
		border(if killerHero then killerHero.Color else WHITE, 2, 0.3),
		label({ Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, RichText = true, TextSize = 23, Text = text }, {
			stroke(INK, 2),
		}),
	})
	local sc = new("UIScale", { Parent = entry })
	pop(sc, 0.4, 0.3)
	-- at most 5 lines
	local entries = {}
	for _, c in feed:GetChildren() do
		if c:IsA("Frame") then
			table.insert(entries, c)
		end
	end
	table.sort(entries, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = 1, #entries - 5 do
		entries[i]:Destroy()
	end
	task.delay(6, function()
		if entry.Parent then
			tween(sc, 0.25, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
			task.delay(0.26, function()
				entry:Destroy()
			end)
		end
	end)
end

function HUD.CutIn(hero: any, ability: any)
	cutToken += 1
	local my = cutToken
	local c = hero.Color
	cutTop.BackgroundColor3 = c
	cutBottom.BackgroundColor3 = c
	cutNameStroke.Color = c
	cutName.Text = Config.Upper(hero.Name)
	cutAbility.Text = (ability.Icon or "") .. "   " .. Config.Upper(ability.Name)
	cutAbility.TextColor3 = (hero.Color2 or WHITE):Lerp(c, 0.3)
	cut.Visible = true
	cutDim.Visible = true
	cutDim.BackgroundTransparency = 0.72
	cut.Position = CUT_IN
	tween(cut, 0.13, { Position = UDim2.new(0.5, 0, CUT_Y, 0) }, Enum.EasingStyle.Quint)
	cutName.Position = UDim2.new(0.5, 220, 0.4, 0)
	tween(cutName, 0.7, { Position = UDim2.new(0.5, -100, 0.4, 0) }, Enum.EasingStyle.Linear)
	task.delay(0.55, function()
		if my ~= cutToken then
			return
		end
		tween(cut, 0.15, { Position = UDim2.new(0, -1800, CUT_Y, 0) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
		tween(cutDim, 0.2, { BackgroundTransparency = 1 })
		task.delay(0.27, function()
			if my == cutToken then
				cut.Visible = false
				cutDim.Visible = false
			end
		end)
	end)
end

function HUD.ShowDeath(seconds: number)
	closeWheel()
	deathToken += 1
	local my = deathToken
	death.Visible = true
	death.BackgroundTransparency = 1
	tween(death, 0.6, { BackgroundTransparency = 0.4 })
	pop(deathScale, 1.7, 0.45)
	task.spawn(function()
		for i = math.ceil(seconds), 1, -1 do
			if my ~= deathToken then
				return
			end
			deathSub.Text = "Respawning in " .. i .. "..."
			task.wait(1)
		end
	end)
end

function HUD.HideDeath()
	deathToken += 1
	death.Visible = false
end

---------------------------------------------------------------------
-- Pick button at statues (instead of the default one)
---------------------------------------------------------------------
ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt)
	if prompt.Style ~= Enum.ProximityPromptStyle.Custom then
		return
	end
	local colorAttr = prompt:GetAttribute("HeroColor")
	local color: Color3 = if typeof(colorAttr) == "Color3" then colorAttr else GOLD
	local bb = new("BillboardGui", {
		Name = "Prompt",
		Adornee = prompt.Parent,
		Size = UDim2.fromOffset(330, 92),
		AlwaysOnTop = true,
		LightInfluence = 0,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = playerGui,
	})
	local holder = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = bb })
	local sc = new("UIScale", { Scale = 0, Parent = holder })
	local plate = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 42, 0.5, 0),
		Size = UDim2.fromOffset(282, 68),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.1,
		Parent = holder,
	}, { corner(16), border(color, 2.5) })
	local btn = new("TextButton", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(84, 84),
		BackgroundColor3 = color,
		AutoButtonColor = false,
		FontFace = F.Title,
		TextSize = 48,
		TextColor3 = INK,
		Text = prompt.KeyboardKeyCode.Name,
		ZIndex = 2,
		Parent = holder,
	}, { corner(22), border(WHITE, 4) })
	local btnScale = new("UIScale", { Parent = btn })
	label({
		Position = UDim2.fromOffset(58, 7),
		Size = UDim2.fromOffset(210, 20),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = 17,
		TextColor3 = Color3.fromRGB(200, 196, 222),
		Text = Config.Upper(prompt.ActionText),
		Parent = plate,
	})
	label({
		Position = UDim2.fromOffset(56, 25),
		Size = UDim2.fromOffset(220, 38),
		TextXAlignment = Enum.TextXAlignment.Left,
		FontFace = F.Title,
		TextSize = 34,
		TextColor3 = color,
		Text = Config.Upper(prompt.ObjectText),
		Parent = plate,
	}, { stroke(INK, 3) })
	tween(sc, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)

	local conns = {}
	table.insert(
		conns,
		btn.Activated:Connect(function()
			prompt:InputHoldBegin()
			task.wait()
			prompt:InputHoldEnd()
		end)
	)
	table.insert(
		conns,
		prompt.Triggered:Connect(function()
			pop(btnScale, 1.35, 0.3)
			btn.BackgroundColor3 = WHITE
			tween(btn, 0.35, { BackgroundColor3 = color })
		end)
	)
	prompt.PromptHidden:Once(function()
		for _, c in conns do
			c:Disconnect()
		end
		tween(sc, 0.15, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		task.delay(0.16, function()
			bb:Destroy()
		end)
	end)
end)

---------------------------------------------------------------------
-- Every frame: cooldown numbers, combo, screen edges, card statue
---------------------------------------------------------------------
RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()

	for key, s in slots do
		local rc = recastInfo[key]
		if rc and now >= rc.untilT then
			HUD.SetRecast(key, 0)
			rc = nil
		end
		local left = s.readyAt - now
		if not s.ready and left <= 0 then
			s.ready = true
			if s.total >= 1 then
				s.flash.BackgroundTransparency = 0.15
				tween(s.flash, 0.4, { BackgroundTransparency = 1 })
				pop(s.scale, 1.25, 0.35)
			end
		end
		-- on cooldown: the shade melts from top to bottom and seconds tick;
		-- if the ability can be pressed again, the diamond glows and shows its letter
		local cooling = not s.ready and rc == nil
		local number = cooling and s.total >= 1
		s.shade.Visible = cooling
		if cooling then
			s.shadeGrad.Transparency = shadeSeq(1 - left / math.max(s.total, 0.01))
		end
		s.cdText.Text = if number then (if left >= 1 then tostring(math.ceil(left)) else string.format("%.1f", left)) else ""
		s.key.TextTransparency = if number then 1 else 0
		s.keyStroke.Transparency = if number then 1 else 0
		s.border.Transparency = if cooling then 0.5 else 0
		if rc then
			s.glow.BackgroundTransparency = 0.3 + 0.25 * math.sin(now * 9)
		end
		if s.borderGrad then
			s.borderGrad.Rotation = (now * 140) % 360
		end
	end

	-- transformation timer
	if formPill.Visible then
		local leftForm = math.max(formEnd - workspace:GetServerTimeNow(), 0)
		formText.Text = string.format('⚡ %s  <font color="#FFE27A">%.1f</font>', Config.Upper(formName), leftForm)
	end

	if comboCount > 0 and now - comboLast > 2.2 then
		comboCount = 0
		tween(comboScale, 0.2, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		task.delay(0.21, function()
			if comboCount == 0 then
				comboHolder.Visible = false
			end
		end)
	end

	vignetteFlash = math.max(0, vignetteFlash - dt * 2.2)
	local pulse = if lowHp then 0.3 + 0.14 * math.sin(now * 5) else 0
	local a = math.max(vignetteFlash, pulse)
	for _, e in edges do
		e.BackgroundTransparency = 1 - a
	end

	if cardHolder.Visible and lobbyLayer.Visible then
		rays.Rotation = (now * 12) % 360
		if previewModel then
			previewModel:PivotTo(CFrame.Angles(0, math.sin(now * 0.9) * 0.6, 0))
		end
	end
end)

return HUD
