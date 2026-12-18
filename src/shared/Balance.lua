-- BALANCE TABLE: every hero number in one place.
-- Change numbers here and heroes pick them up. Everyone has 100 HP.
--   Cooldown = seconds between uses. Everything else is damage unless noted.

local Balance = {}

Balance.Arena = {
	CombatLock = 5,
	SpawnShield = 3,
	MenuDebounce = 0.4,
	MapDebounce = 1,
	ProjectileUpdate = 0.05,
}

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
	M1 = { Damage = 8, Cooldown = 1.0 },
	E = {
		Cooldown = 7,
		Hit = 6, -- chainsaw on the chain hits
		Uppercut = 8, -- launches them with the saw
		RecastRange = 7,
		Recast = 8, -- "Ride the Chain!": flies in and slams them down
	},
	R = {
		Cooldown = 17,
		Tick = 4, -- each saw hit during the grab
		Ticks = 6, -- how many saw hits
		Final = 12, -- finisher
		Miss = 12, -- spin attack if nobody was caught
	},
	Passive = {
		Lifesteal = 0.08, -- heals 8% of damage dealt
		ReviveHealth = 0.22, -- "Pochita's Cord": gets back up with 22% HP (once per life)
	},
}

Balance.Reze = {
	M1 = { Damage = 9, Cooldown = 0.9 },
	E = {
		Cooldown = 10,
		Blast = 16, -- explosion around her when she pulls the pin
		Radius = 12, -- size of that explosion
		FormTime = 7, -- how long the bomb form lasts
		FormDamage = 1.2, -- in bomb form every hit deals 20% more
	},
	R = {
		Cooldown = 18,
		LockRange = 60,
		Cone = 60,
		TurnRate = 150, -- maximum homing turn in degrees per second
		Speed = 115,
		Range = 70,
		Radius = 2.2,
		Bomb = 6, -- the bomb hits
		Step = 5, -- each explosion in the air
		Steps = 4, -- how many explosions in the air
		Final = 10, -- the mushroom finisher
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
		Cannon = 13, -- the arm cannon (second press)
		Window = 2.5, -- time to press E again for the cannon
	},
	R = {
		Cooldown = 22,
		Time = 8, -- how long the Berserker Armor lasts
		Damage = 1.1, -- in the armor every hit deals 10% more
		M1Speed = 1.2, -- and the sword swings 20% faster
		Hit = 4, -- each of the first 7 strikes of the Frenzy (second press)
		Final = 10, -- the 8th strike
		Price = 0.15, -- share of max health lost when the armor comes off
	},
	Passive = { MaxBonus = 0.25 }, -- the Brand: up to +25% damage when almost dead
}

Balance.Simon = {
	-- the spinning drill: quick jabs
	M1 = { Damage = 9, Cooldown = 0.9, Windup = 0.12, Reach = 4.6 },
	E = {
		Cooldown = 8,
		Hit = 10, -- each enemy tossed up by the drills from the ground
		Length = 32, -- how far the line of drills goes
		Pop = 12, -- popping out of the ground at the end of the line (second press)
		Window = 2.5, -- time to press E again
	},
	R = {
		Cooldown = 19,
		Cone = 80,
		Range = 45, -- how far he can leap at an enemy
		Tick = 4, -- each turn of the giant drill in the drilling scene
		Ticks = 6,
		Final = 14, -- the last, explosive turn
		Miss = 12, -- landing with nobody under the drill
	},
	Passive = {
		PerDamage = 1 / 60, -- Spiral earned per point of damage
		Time = 8, -- how long the huge drill lasts once the Spiral is full
		Damage = 1.25, -- everything hits 25% harder while it lasts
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
