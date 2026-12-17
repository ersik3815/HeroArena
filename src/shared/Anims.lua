-- Анимации для всех героев (без загрузки файлов анимаций).
-- Каждая анимация — ключевые кадры: { время, поза, сглаживание }.
-- Поза — повороты суставов персонажа R15 в градусах:
--   Плечо (RightShoulder/LeftShoulder): A(90) — рука вперёд, A(90, -30) — вперёд и вправо,
--     A(0, 0, 90) — правая рука в сторону (для левой z = -90).
--   Локоть: A(90) — согнуть. Колено: A(-90) — согнуть. Бедро: A(40) — нога вперёд.
--   Waist (пояс): A(0, 30) — корпус повернуть влево, A(-15) — наклон вперёд.
--   Neck (шея): A(20) — голову вверх, A(0, 20) — голову влево.
--   Root (всё тело): T(x, y, z, ...) — сдвиг тела: y < 0 — присесть, z < 0 — шаг вперёд.

local function A(x: number?, y: number?, z: number?): CFrame
	return CFrame.fromEulerAnglesYXZ(math.rad(x or 0), math.rad(y or 0), math.rad(z or 0))
end

local function T(px: number, py: number, pz: number, x: number?, y: number?, z: number?): CFrame
	return CFrame.new(px, py, pz) * A(x, y, z)
end

-- Склеивает несколько кусков позы в одну
local function P(...: { [string]: CFrame }): { [string]: CFrame }
	local out = {}
	for i = 1, select("#", ...) do
		for joint, cf in (select(i, ...)) do
			out[joint] = cf
		end
	end
	return out
end

local Anims = {}

---------------------------------------------------------------------
-- Базовые куски поз
---------------------------------------------------------------------
local GUARD = {
	RightShoulder = A(45, 0, 16),
	RightElbow = A(115),
	LeftShoulder = A(55, 0, -16),
	LeftElbow = A(120),
	Waist = A(0, -8),
	Neck = A(0, 6),
}
local STANCE = {
	Root = T(0, -0.12, 0),
	RightHip = A(-8, 0, 4),
	RightKnee = A(-12),
	LeftHip = A(14, 0, -4),
	LeftKnee = A(-14),
}
local LUNGE_L = {
	Root = T(0, -0.3, -0.5, -6),
	LeftHip = A(32),
	LeftKnee = A(-30),
	RightHip = A(-18),
	RightKnee = A(-14),
}
local LUNGE_R = {
	Root = T(0, -0.3, -0.5, -6),
	RightHip = A(32),
	RightKnee = A(-30),
	LeftHip = A(-18),
	LeftKnee = A(-14),
}
local CROUCH = {
	Root = T(0, -0.45, 0, -6),
	RightHip = A(40, 0, 6),
	RightKnee = A(-60),
	RightAnkle = A(20),
	LeftHip = A(40, 0, -6),
	LeftKnee = A(-60),
	LeftAnkle = A(20),
}
local GUARD_POSE = P(GUARD, STANCE)

---------------------------------------------------------------------
-- Удары рукой (ЛКМ)
---------------------------------------------------------------------
local JAB_WIND = P(STANCE, {
	Waist = A(0, -22),
	Neck = A(0, 18),
	RightShoulder = A(35, 15, 22),
	RightElbow = A(125),
	LeftShoulder = A(60, 0, -14),
	LeftElbow = A(118),
})
local JAB_HIT = P(LUNGE_L, {
	Waist = A(-4, 32),
	Neck = A(0, -28),
	RightShoulder = A(92, -30),
	RightElbow = A(2),
	LeftShoulder = A(48, 0, -24),
	LeftElbow = A(128),
})
Anims.Punch1 = {
	Duration = 0.36,
	FadeIn = 0.04,
	FadeOut = 0.12,
	Keys = {
		{ 0, GUARD_POSE },
		{ 0.05, JAB_WIND, "Out" },
		{ 0.11, JAB_HIT, "Out" },
		{ 0.2, JAB_HIT },
		{ 0.36, GUARD_POSE, "InOut" },
	},
}

local CROSS_WIND = P(STANCE, {
	Waist = A(0, 22),
	Neck = A(0, -18),
	LeftShoulder = A(35, -15, -22),
	LeftElbow = A(125),
	RightShoulder = A(60, 0, 14),
	RightElbow = A(118),
})
local CROSS_HIT = P(LUNGE_R, {
	Waist = A(-4, -34),
	Neck = A(0, 28),
	LeftShoulder = A(92, 30),
	LeftElbow = A(2),
	RightShoulder = A(48, 0, 24),
	RightElbow = A(128),
})
Anims.Punch2 = {
	Duration = 0.36,
	FadeIn = 0.04,
	FadeOut = 0.12,
	Keys = {
		{ 0, GUARD_POSE },
		{ 0.05, CROSS_WIND, "Out" },
		{ 0.11, CROSS_HIT, "Out" },
		{ 0.2, CROSS_HIT },
		{ 0.36, GUARD_POSE, "InOut" },
	},
}

local UPPER_WIND = P(CROUCH, {
	Waist = A(-12, -25),
	Neck = A(-5, 15),
	RightShoulder = A(-15, 0, 18),
	RightElbow = A(95),
	LeftShoulder = A(55, 0, -14),
	LeftElbow = A(120),
})
local UPPER_HIT = {
	Root = T(0, 0.25, -0.35, 6),
	RightHip = A(-12),
	RightKnee = A(-6),
	LeftHip = A(18),
	LeftKnee = A(-10),
	Waist = A(12, 30),
	Neck = A(18, -20),
	RightShoulder = A(155, -25),
	RightElbow = A(35),
	LeftShoulder = A(40, 0, -26),
	LeftElbow = A(122),
}
Anims.Punch3 = {
	Duration = 0.42,
	FadeIn = 0.04,
	FadeOut = 0.12,
	Keys = {
		{ 0, GUARD_POSE },
		{ 0.08, UPPER_WIND, "Out" },
		{ 0.15, UPPER_HIT, "Out" },
		{ 0.25, UPPER_HIT },
		{ 0.42, GUARD_POSE, "InOut" },
	},
}

local PALM_WIND = {
	Root = T(0, -0.45, 0.35, 10),
	RightHip = A(30, 0, 8),
	RightKnee = A(-50),
	RightAnkle = A(15),
	LeftHip = A(30, 0, -8),
	LeftKnee = A(-50),
	LeftAnkle = A(15),
	Waist = A(8, -20),
	Neck = A(-6, 12),
	RightShoulder = A(-25, 0, 20),
	RightElbow = A(100),
	LeftShoulder = A(-25, 0, -20),
	LeftElbow = A(100),
}
local PALM_HIT = {
	Root = T(0, -0.3, -0.9, -12),
	LeftHip = A(48),
	LeftKnee = A(-42),
	RightHip = A(-30),
	RightKnee = A(-12),
	Waist = A(-10),
	Neck = A(16),
	RightShoulder = A(92, -8),
	RightElbow = A(0),
	LeftShoulder = A(92, 8),
	LeftElbow = A(0),
}
Anims.Punch4 = {
	Duration = 0.55,
	FadeIn = 0.05,
	FadeOut = 0.15,
	Keys = {
		{ 0, GUARD_POSE },
		{ 0.1, PALM_WIND, "Out" },
		{ 0.18, PALM_HIT, "Out" },
		{ 0.34, PALM_HIT },
		{ 0.55, GUARD_POSE, "InOut" },
	},
}

---------------------------------------------------------------------
-- Рывок (Q)
---------------------------------------------------------------------
local DASH = {
	Root = T(0, -0.25, 0, -28),
	Waist = A(-8),
	Neck = A(30),
	RightShoulder = A(-55, 0, 12),
	RightElbow = A(12),
	LeftShoulder = A(-55, 0, -12),
	LeftElbow = A(12),
	RightHip = A(35),
	RightKnee = A(-75),
	LeftHip = A(-25),
	LeftKnee = A(-35),
}
Anims.Dash = {
	Duration = 0.36,
	FadeIn = 0.03,
	FadeOut = 0.14,
	Keys = { { 0, DASH }, { 0.24, DASH } },
}

---------------------------------------------------------------------
-- Навыки
---------------------------------------------------------------------
-- Бросок одной рукой (огненный шар)
local THROW_WIND = {
	Root = T(0, -0.2, 0.25, 6),
	Waist = A(0, -32),
	Neck = A(0, 25),
	RightShoulder = A(60, -95),
	RightElbow = A(70),
	LeftShoulder = A(70, 20, -10),
	LeftElbow = A(30),
	RightHip = A(10),
	RightKnee = A(-20),
	LeftHip = A(-5),
	LeftKnee = A(-10),
}
local THROW_HIT = P(LUNGE_L, {
	Waist = A(-4, 34),
	Neck = A(0, -30),
	RightShoulder = A(95, -30),
	RightElbow = A(0),
	LeftShoulder = A(40, 0, -30),
	LeftElbow = A(90),
})
Anims.Throw = {
	Duration = 0.55,
	FadeIn = 0.05,
	FadeOut = 0.15,
	Keys = {
		{ 0, {} },
		{ 0.14, THROW_WIND, "Out" },
		{ 0.21, THROW_HIT, "Out" },
		{ 0.36, THROW_HIT },
		{ 0.55, GUARD_POSE, "InOut" },
	},
}

-- Взмах рукой веером (ледяные осколки)
local FAN_WIND = P(STANCE, {
	Waist = A(0, 35),
	Neck = A(0, -30),
	RightShoulder = A(85, 75),
	RightElbow = A(30),
	LeftShoulder = A(20, 0, -25),
	LeftElbow = A(60),
})
local FAN_HIT = P(LUNGE_R, {
	Waist = A(0, -30),
	Neck = A(0, 28),
	RightShoulder = A(88, -70),
	RightElbow = A(0),
	LeftShoulder = A(30, 0, -35),
	LeftElbow = A(50),
})
Anims.Fan = {
	Duration = 0.55,
	FadeIn = 0.05,
	FadeOut = 0.15,
	Keys = {
		{ 0, {} },
		{ 0.13, FAN_WIND, "Out" },
		{ 0.24, FAN_HIT, "Out" },
		{ 0.38, FAN_HIT },
		{ 0.55, GUARD_POSE, "InOut" },
	},
}

-- Низкий выпад с рассекающим ударом (молниеносный рывок)
local IAI = {
	Root = T(0, -0.55, -0.3, -18),
	Waist = A(-6, -20),
	Neck = A(14, 18),
	RightShoulder = A(85, -80),
	RightElbow = A(0),
	LeftShoulder = A(-40, 0, -25),
	LeftElbow = A(20),
	RightHip = A(55),
	RightKnee = A(-60),
	RightAnkle = A(10),
	LeftHip = A(-35),
	LeftKnee = A(-40),
}
Anims.Iai = {
	Duration = 0.5,
	FadeIn = 0.04,
	FadeOut = 0.18,
	Keys = { { 0, IAI }, { 0.32, IAI } },
}

-- Накопление силы: присел, руки скрещены, дрожит
local CHARGE = P(CROUCH, {
	Waist = A(-15),
	Neck = A(-10),
	RightShoulder = A(60, 40),
	RightElbow = A(100),
	LeftShoulder = A(60, -40),
	LeftElbow = A(100),
})
local CHARGE_B = P(CHARGE, { Root = T(0.07, -0.47, 0, -6) })
local CHARGE_C = P(CHARGE, { Root = T(-0.07, -0.43, 0, -6) })
Anims.Charge = {
	Duration = 0.6,
	FadeIn = 0.08,
	FadeOut = 0.05,
	Keys = {
		{ 0, {} },
		{ 0.12, CHARGE, "Out" },
		{ 0.2, CHARGE_B },
		{ 0.28, CHARGE_C },
		{ 0.36, CHARGE_B },
		{ 0.44, CHARGE_C },
		{ 0.52, CHARGE_B },
		{ 0.6, CHARGE },
	},
}

-- Выброс силы: руки и голова вверх
local BURST = {
	Root = T(0, 0.3, 0, 10),
	Waist = A(15),
	Neck = A(20),
	RightShoulder = A(10, 0, 125),
	RightElbow = A(10),
	LeftShoulder = A(10, 0, -125),
	LeftElbow = A(10),
	RightHip = A(0, 0, 14),
	LeftHip = A(0, 0, -14),
}
Anims.Burst = {
	Duration = 0.7,
	FadeIn = 0.04,
	FadeOut = 0.2,
	Keys = { { 0, BURST, "Out" }, { 0.45, BURST } },
}

-- Призыв молнии: рука в небо, потом указать на цель
local SKY_UP = P(STANCE, {
	Waist = A(10, 10),
	Neck = A(28),
	RightShoulder = A(170, 0, 5),
	RightElbow = A(0),
	LeftShoulder = A(20, 0, -30),
	LeftElbow = A(40),
})
local SKY_DOWN = P(LUNGE_L, {
	Waist = A(-10, 25),
	Neck = A(-8, -20),
	RightShoulder = A(70, -25),
	RightElbow = A(0),
	LeftShoulder = A(-20, 0, -35),
	LeftElbow = A(30),
})
Anims.SkyCall = {
	Duration = 1.0,
	FadeIn = 0.06,
	FadeOut = 0.2,
	Keys = {
		{ 0, {} },
		{ 0.18, SKY_UP, "Out" },
		{ 0.62, SKY_UP },
		{ 0.72, SKY_DOWN, "In" },
		{ 0.85, SKY_DOWN },
		{ 1.0, GUARD_POSE, "InOut" },
	},
}

-- Прыжок и удар об землю (приземление "как супергерой")
local SLAM_UP = {
	Root = T(0, 0.5, 0.1, 10),
	Waist = A(12),
	Neck = A(20),
	RightShoulder = A(165, 0, 10),
	RightElbow = A(25),
	LeftShoulder = A(165, 0, -10),
	LeftElbow = A(25),
	RightHip = A(20),
	RightKnee = A(-40),
	LeftHip = A(10),
	LeftKnee = A(-30),
}
local SLAM_DOWN = {
	Root = T(0, -1.1, -0.3, -22),
	Waist = A(-18),
	Neck = A(25),
	RightShoulder = A(45, 0, 12),
	RightElbow = A(10),
	LeftShoulder = A(45, 0, -12),
	LeftElbow = A(10),
	RightHip = A(85),
	RightKnee = A(-95),
	RightAnkle = A(15),
	LeftHip = A(-15),
	LeftKnee = A(-100),
	LeftAnkle = A(-30),
}
Anims.Slam = {
	Duration = 0.9,
	FadeIn = 0.06,
	FadeOut = 0.22,
	Keys = {
		{ 0, {} },
		{ 0.16, SLAM_UP, "Out" },
		{ 0.26, SLAM_DOWN, "In" },
		{ 0.62, SLAM_DOWN },
		{ 0.9, GUARD_POSE, "InOut" },
	},
}

---------------------------------------------------------------------
-- Получение урона
---------------------------------------------------------------------
local HIT_A = {
	Root = T(0, -0.1, 0.35, 12),
	Waist = A(14, 12, 4),
	Neck = A(22, 0, 10),
	RightShoulder = A(25, 0, 35),
	RightElbow = A(45),
	LeftShoulder = A(30, 0, -40),
	LeftElbow = A(50),
}
local HIT_B = {
	Root = T(0, -0.1, 0.35, 12),
	Waist = A(14, -12, -4),
	Neck = A(20, 0, -12),
	RightShoulder = A(30, 0, 40),
	RightElbow = A(50),
	LeftShoulder = A(25, 0, -35),
	LeftElbow = A(45),
}
Anims.Hit1 = {
	Duration = 0.32,
	FadeIn = 0.02,
	FadeOut = 0.15,
	Keys = { { 0, HIT_A, "Out" }, { 0.08, HIT_A } },
}
Anims.Hit2 = {
	Duration = 0.32,
	FadeIn = 0.02,
	FadeOut = 0.15,
	Keys = { { 0, HIT_B, "Out" }, { 0.08, HIT_B } },
}

local HEAVY = {
	Root = T(0, 0, 0.6, 32),
	Waist = A(18),
	Neck = A(30),
	RightShoulder = A(110, 0, 40),
	RightElbow = A(20),
	LeftShoulder = A(110, 0, -40),
	LeftElbow = A(20),
	RightHip = A(35),
	RightKnee = A(-30),
	LeftHip = A(20),
	LeftKnee = A(-50),
}
Anims.HitHeavy = {
	Duration = 0.75,
	FadeIn = 0.03,
	FadeOut = 0.3,
	Keys = { { 0, HEAVY, "Out" }, { 0.4, HEAVY } },
}

-- Оглушение (крутится, пока не закончится)
local DAZE_A = {
	Waist = A(-8, 0, 6),
	Neck = A(-18, 10, 12),
	RightShoulder = A(15, 0, 8),
	RightElbow = A(20),
	LeftShoulder = A(15, 0, -8),
	LeftElbow = A(20),
}
local DAZE_B = {
	Waist = A(-8, 0, -6),
	Neck = A(-18, -10, -12),
	RightShoulder = A(15, 0, 8),
	RightElbow = A(20),
	LeftShoulder = A(15, 0, -8),
	LeftElbow = A(20),
}
Anims.Dazed = {
	Loop = true,
	Duration = 1.2,
	FadeIn = 0.15,
	FadeOut = 0.2,
	Keys = { { 0, DAZE_A }, { 0.6, DAZE_B, "InOut" }, { 1.2, DAZE_A, "InOut" } },
}

---------------------------------------------------------------------
-- Сбит с ног (рукопашка): лежит на спине, потом встаёт
---------------------------------------------------------------------
local DOWNED = {
	Root = T(0, -2.3, 0.6, 82),
	Neck = A(-12),
	Waist = A(4),
	RightShoulder = A(12, 0, 70),
	RightElbow = A(25),
	LeftShoulder = A(12, 0, -70),
	LeftElbow = A(25),
	RightHip = A(10, 0, 8),
	RightKnee = A(-20),
	LeftHip = A(-4, 0, -8),
	LeftKnee = A(-10),
}
Anims.Downed = {
	Loop = true,
	Duration = 1,
	FadeIn = 0.12,
	FadeOut = 0.1,
	Keys = { { 0, DOWNED }, { 1, DOWNED } },
}
Anims.GetUp = {
	Duration = 0.5,
	FadeIn = 0.02,
	FadeOut = 0.15,
	Keys = {
		{ 0, DOWNED },
		{ 0.22, P(CROUCH, { Root = T(0, -1.4, 0.2, 35), RightShoulder = A(-20, 0, 25), LeftShoulder = A(-20, 0, -25), Neck = A(10) }), "Out" },
		{ 0.5, GUARD_POSE, "InOut" },
	},
}

---------------------------------------------------------------------
-- Для файлов героев: помощники и базовые позы, чтобы герой мог описать
-- свои анимации у себя (таблица hero.Anims добавляется сюда при запуске)
---------------------------------------------------------------------
Anims.A = A :: any
Anims.T = T :: any
Anims.P = P :: any
Anims.Pose = {
	GUARD = GUARD,
	STANCE = STANCE,
	LUNGE_L = LUNGE_L,
	LUNGE_R = LUNGE_R,
	CROUCH = CROUCH,
	GUARD_POSE = GUARD_POSE,
} :: any

-- Добавить анимации героя (вызывает Controller при загрузке героев)
function Anims.Register(list: { [string]: any })
	for name, def in list do
		Anims[name] = def
	end
end

return Anims
