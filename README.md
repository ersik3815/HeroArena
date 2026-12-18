# Hero Arena

A Roblox PvP arena for playing with a friend. You spawn in a sky-temple lobby, equip a hero at its statue (or in the **Heroes** menu), press **PLAY!** or run into the portal, and fight in the arena or the open fields around it.

## Controls

| Key | What it does |
|---|---|
| **E** at a statue, or the **Heroes** menu | equip a hero |
| **PLAY!** or the portal | go to the arena |
| **LMB** | punch (each hero hits with their own weapon) |
| **Q** | dash |
| **E** | first ability |
| **R** | ultimate |
| **E/R again** while the diamond glows gold | second part of the ability |
| **Lobby** (in the arena) | go back to the lobby (not mid-fight) |
| **B**, or the **Emotes** tile | emote wheel: click an emote or press 1-8 (stand still; moving or attacking stops it) |
| **Settings** | turn off screen shake, damage numbers, flashes |
| **F** at the portal (lobby) | switch the map for everybody: Colosseum or Neon City |

**Melee rule:** whoever lands the first hit knocks the other player down: the hit freezes both for a split second, then the victim flies off tumbling like a rag doll (white streak behind, dust where they land). They lie on the ground for ~2 seconds, and while down (plus 1 second after getting up) nothing can damage them, so nobody can spam-combo. The hit also cancels the ability the victim was using.

## Heroes

| Hero | E | R (ultimate) | Passive |
|---|---|---|---|
| Denji | Chain (press again: ride the chain) | Meat Grinder (grab) | Hits heal; once per life gets back up after dying |
| Reze | Pin Pull: blast around her, then bomb form | Carpet Bombing: homing bomb, chases the enemy up into the sky | — |
| Guts | Arsenal: fan of throwing knives (press again: point-blank arm cannon that throws him back) | Berserker Armor: 12 s, harder and faster hits, can’t be knocked down (press again: 8-hit Frenzy); costs 15% health when it ends | The Brand: the less health, the harder he hits (up to +50%) |
| Simon | Ground Drills: drills burst up in a line and toss enemies (press again: dive underground and pop out at the end) | Giga Drill Break: leaps, grows a giant drill and falls on the enemy; a hit starts a drilling scene | Spiral Power: hits fill the Spiral bar; full bar = huge drill for 8 s, +30% damage |

Guts’ LMB is the Dragon Slayer: slow, wide swings that also cut projectiles out of the air. Simon’s LMB is a spinning drill jab. Coming next: Kamina (his lobby statue is already in the place).

**Maps:** the Colosseum (day) and Neon City (a night street crossing with neon signs). One map is active for everybody so friends always meet; switch it with **F** at the portal, and the portal sign shows which one is on. Each map has its own spawn points and dummy spots in `GameSpots` (`ArenaSpawns`/`DummySpots`, `CitySpawns`/`CityDummySpots`); the list of maps is `MAPS` in `src/server/Lobby.lua`, and `src/client/MapMood.client.lua` switches the lighting to night while you are in the city.

There are two training dummies in the arena. They refill their health after 5 seconds without being hit and walk back home if knocked away. The arena has no invisible walls; the old walls are kept in `ServerStorage → ArenaBoundsOff` if you ever want them back.

Working on the code (or giving it to an AI)? Read **AGENTS.md** first: architecture, names other code depends on, and the rules that keep things from breaking.

## Running it

1. Open `HeroArena.rbxl` in Roblox Studio.
2. Get the code into Studio, either way:
   - **Rojo:** run `tools\rojo.exe serve` in the project folder, then in Studio **Plugins → Rojo → Connect**.
   - **Without Rojo:** `node tools\push.js` (needs Studio's MCP server enabled).
3. Press **Play**.

To test two players on one computer: in Studio's test-mode dropdown pick **Server & Clients**, set 2 clients, press **Play**.

## Working together (git)

The project lives on GitHub (private repo). Each person works on their own branch and opens a pull request, so every change can be reviewed before it lands in `main`.

- Before starting: `git pull`
- When done: `git add -A`, `git commit -m "what you changed"`, `git push`
- Don't edit the same file at the same time as someone else.
- `HeroArena.rbxl` (the map) can't be merged: only one person changes the map at a time.

## Where things are

- `src/shared/Heroes/`: **heroes**, one file each. `Denji.lua` is the full example (weapon, own hit look, second press, grab, passive).
- `src/shared/Balance.lua`: **balance table**: damage and cooldowns of every hero and the melee rules.
- `src/shared/Config.lua`: run speed, dash, sounds, fonts.
- `src/shared/Anims.lua`: animation poses (punches, dash, getting hit, knockdown).
- `src/server/Main.server.lua`: input, cooldowns, deaths and respawns.
- `src/server/Combat.lua`: damage, projectiles, stuns, knockback, knockdowns, grabs, forms, ragdoll.
- `src/server/Lobby.lua`: statues, portal, dummies, menu buttons.
- `src/client/Controller.client.lua`: controls and reactions to server events.
- `src/client/AnimPlayer.lua`: plays the animations.
- `src/shared/Clips/`: animations made with Roblox Studio’s AI animation generator (`generate_animation`), cut, retimed and baked into joint rotations; `Anims.FromClip` turns one into a normal animation. The original generated clips stay in `ServerStorage → RBX_ASSISTANT_ANIMGEN`.
- `src/client/Emotes.lua`: the emote list and playing Roblox’s default R15 emotes on your character. The kill counter (top right) and the wheel are drawn in `HUD.lua`.
- `src/client/Effects.lua`: fire, lightning, slashes, screen shake, flashes. `Effects.Burst(name, pos, scale)` plays an artist-made particle burst from `ReplicatedStorage → VFX` (`Hit`, `HeavyHit`, `SlashHit`; taken from the Creator Store "Anime VFX Pack" 13295712552 with all its scripts removed). A hero with `M1.Slash = true` gets the slash burst on its hits.
- `src/client/HUD.lua`: the whole interface.
- `src/client/Settings.lua`: player settings (shake, damage numbers, flashes).
- `tools/push.js`: pushes `src` into the open Studio without Rojo.
- `tools/check-lua.js`: checks that `.lua` files compile (`node tools\check-lua.js file.lua`).
- The map (lobby and arena) and the hero statues live in `HeroArena.rbxl`; statues are in `ReplicatedStorage → HeroStatues`.

## Adding a hero

1. Copy `src/shared/Heroes/Denji.lua` and rename it.
2. Change `Id` (unique, Latin letters), `Name`, `Order` (place in the lobby), `Color`, `Description`, then:
   - `Props`: weapons and gear on the character;
   - `M1`: how the LMB hit looks (animation and effect);
   - `E` and `R`: name, icon, animation and what the ability does; `Recast` inside an ability is its second press;
   - `Passive`: the passive;
   - `Anims` and `FX`: the hero's animations and how everything looks.
3. Add the hero's numbers (damage, cooldowns) to `src/shared/Balance.lua`, like Denji's.
4. Statue: put a model named exactly like the hero's `Name` into `ReplicatedStorage → HeroStatues`. Without one, a glowing crystal stands in.
