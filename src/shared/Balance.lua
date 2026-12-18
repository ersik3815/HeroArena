-- BALANCE TABLE: every hero number in one place.
-- Change numbers here and heroes pick them up. Everyone has 100 HP.
--   Cooldown = seconds between uses. Everything else is damage unless noted.

local Balance = {}

---------------------------------------------------------------------
-- Melee (LMB) uses the same rules for everyone:
-- one hit; whoever lands first knocks the other down for DownTime seconds,
-- and while down plus ProtectAfter seconds after, they cannot be hit (by punches or abilities).
-- The hit also cancels the ability the victim was using.
---------------------------------------------------------------------
Balance.Melee = {
	Damage = 8,
	Cooldown = 1.0,
	Windup = 0.14, -- wind-up: time from click to hit
	Reach = 4.2, -- how far in front of the hero the hit reaches
	Box = Vector3.new(6, 6, 6), -- size of the hit zone
	Knockback = 62, -- how hard the body flies away
	Lift = 26, -- and upward
	Spin = 9, -- how fast the body tumbles head over heels while flying
	HitStop = 0.08, -- both fighters freeze this long on the hit, then the body flies
	DownTime = 1.8, -- how long the victim lies down
	ProtectAfter = 1.0, -- protection lasts this long after standing up
}

---------------------------------------------------------------------
-- Heroes. M1 = their own punch numbers (anything missing comes from Melee above).
---------------------------------------------------------------------
Balance.Denji = {
	M1 = { Damage = 9, Cooldown = 1.0 },
	E = {
		Cooldown = 7,
		Hit = 6, -- chainsaw on the chain hits
		Uppercut = 8, -- launches them with the saw
		Recast = 11, -- "Ride the Chain!": flies in and slams them down
	},
	R = {
		Cooldown = 15,
		Tick = 4, -- each saw hit during the grab
		Ticks = 7, -- how many saw hits
		Final = 14, -- finisher
		Miss = 12, -- spin attack if nobody was caught
	},
	Passive = {
		Lifesteal = 0.12, -- heals 12% of damage dealt
		ReviveHealth = 0.35, -- "Pochita's Cord": gets back up with 35% HP (once per life)
	},
}

Balance.Reze = {
	M1 = { Damage = 8, Cooldown = 0.9 },
	E = {
		Cooldown = 10,
		Blast = 14, -- explosion around her when she pulls the pin
		Radius = 12, -- size of that explosion
		FormTime = 10, -- how long the bomb form lasts
		FormDamage = 1.2, -- in bomb form every hit deals 20% more
	},
	R = {
		Cooldown = 16,
		Bomb = 6, -- the bomb hits
		Step = 5, -- each explosion in the air
		Steps = 4, -- how many explosions in the air
		Final = 16, -- the mushroom finisher
		Miss = 10, -- the bomb missed and blew up on its own
	},
}

Balance.Guts = {
	-- the Dragon Slayer: slow, heavy and wide; it also cuts projectiles out of the air
	M1 = {
		Damage = 12,
		Cooldown = 1.3,
		Windup = 0.22,
		Reach = 5.5,
		Box = Vector3.new(10, 6, 8),
		Knockback = 74,
		Lift = 28,
	},
	E = {
		Cooldown = 9,
		Knife = 4, -- each of the 3 throwing knives
		Cannon = 15, -- the arm cannon (second press)
		Window = 2.5, -- time to press E again for the cannon
	},
	R = {
		Cooldown = 24,
		Time = 12, -- how long the Berserker Armor lasts
		Damage = 1.15, -- in the armor every hit deals 15% more
		M1Speed = 1.35, -- and the sword swings 35% faster
		Hit = 4, -- each of the first 7 strikes of the Frenzy (second press)
		Final = 14, -- the 8th strike
		Price = 0.15, -- share of max health lost when the armor comes off
	},
	Passive = { MaxBonus = 0.5 }, -- the Brand: up to +50% damage when almost dead
}

Balance.Simon = {
	-- the spinning drill: quick jabs
	M1 = { Damage = 9, Cooldown = 0.9, Windup = 0.12, Reach = 4.6 },
	E = {
		Cooldown = 8,
		Hit = 8, -- each enemy tossed up by the drills from the ground
		Length = 32, -- how far the line of drills goes
		Pop = 10, -- popping out of the ground at the end of the line (second press)
		Window = 2.5, -- time to press E again
	},
	R = {
		Cooldown = 20,
		Range = 45, -- how far he can leap at an enemy
		Tick = 4, -- each turn of the giant drill in the drilling scene
		Ticks = 6,
		Final = 18, -- the last, explosive turn
		Miss = 12, -- landing with nobody under the drill
	},
	Passive = {
		PerDamage = 0.012, -- Spiral gained per point of damage dealt (about 80 damage fills it)
		Time = 8, -- how long the huge drill lasts once the Spiral is full
		Damage = 1.3, -- everything hits 30% harder while it lasts
	},
}

-- LMB settings for a hero (shared rules + the hero's own numbers)
function Balance.MeleeFor(heroId: string?): { [string]: any }
	local out = table.clone(Balance.Melee)
	local hero = heroId and (Balance :: any)[heroId]
	if type(hero) == "table" and type(hero.M1) == "table" then
		for k, v in hero.M1 do
			out[k] = v
		end
	end
	return out
end

return Balance
