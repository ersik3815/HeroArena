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
