-- Общие настройки игры. Меняй цифры тут, чтобы подкрутить баланс.

local Config = {}

Config.BaseSpeed = 18
Config.BaseJump = 7.5
Config.RespawnTime = 3

-- Обычные удары (ЛКМ): комбо из 4 ударов
Config.Combo = {
	Hits = 4,
	Reset = 1.1, -- через сколько секунд без ударов комбо начинается заново
	Gap = 0.32, -- пауза между ударами
	FinisherGap = 0.95, -- пауза после последнего (сильного) удара
	Damage = { 5, 5, 6, 10 },
}

-- Рывок (Q)
Config.Dash = {
	Cooldown = 1.6,
	Speed = 95,
	Time = 0.18,
}

-- Звуки из бесплатной библиотеки Roblox (Creator Store)
Config.Sounds = {
	Swing = "rbxassetid://76909623649227",
	Swing2 = "rbxassetid://130071482231047",
	Dash = "rbxassetid://94968354721789",
	Punch = "rbxassetid://132504023010884",
	PunchHeavy = "rbxassetid://79476956608476",
	Fireball = "rbxassetid://113831670560719",
	FireBoom = "rbxassetid://130565967505452",
	Explosion = "rbxassetid://139900006476219",
	Thunder = "rbxassetid://6994934244",
	Zap = "rbxassetid://15110260312",
	Ice = "rbxassetid://9125611419",
	IceBreak = "rbxassetid://15749927835",
	-- бензопила (Денджи)
	SawSwing = "rbxassetid://117604846087301",
	SawSwing2 = "rbxassetid://129972325154662",
	SawHit = "rbxassetid://133850299035625",
	SawDouble = "rbxassetid://136265411986997",
	SawStart = "rbxassetid://134980896944089",
	SawLoop = "rbxassetid://115269891686710",
}

-- Шрифты с русскими буквами (Bangers — только для цифр и латиницы)
Config.Fonts = {
	Title = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic),
	Label = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold, Enum.FontStyle.Italic),
	Body = Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.Bold),
	Comic = Font.new("rbxasset://fonts/families/Bangers.json"),
}

-- ЗАГЛАВНЫЕ буквы, включая русские (string.upper умеет только английские)
function Config.Upper(s: string): string
	local out = {}
	for _, cp in utf8.codes(s) do
		if cp >= 0x61 and cp <= 0x7A then
			cp -= 0x20 -- a-z
		elseif cp >= 0x430 and cp <= 0x44F then
			cp -= 0x20 -- а-я
		elseif cp >= 0x450 and cp <= 0x45F then
			cp -= 0x50 -- ё и др.
		end
		table.insert(out, utf8.char(cp))
	end
	return table.concat(out)
end

return Config
