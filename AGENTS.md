# AGENTS.md: read this before changing anything

This file is for AI coding assistants (ChatGPT, Codex, Claude) and for the people working on Hero Arena. It explains how the game is built and the rules that keep it from breaking. `README.md` has the player-facing overview, the controls and how to run it.

## What this is

- A private Roblox PvP game for two friends (not published to the public). Anime heroes fight in an arena.
- The loop: lobby (sky temple) → equip a hero at its statue or in the **Heroes** menu → **PLAY!** or the portal → arena (Colosseum or Neon City) → fight → **Lobby** button or death → back to the lobby.
- **F** at the portal switches the map for everybody, so both players always land on the same one.
- Everything a player sees is in English (UI text, hero and ability names). Code comments, commit messages and docs are in English too. Keep it that way.

## Status

Done:

- **Heroes:** Denji (Chainsaw Man, Pochita form), Reze (the Bomb girl), Guts (Berserk), Simon (Gurren Lagann). Each has LMB, E (with a second press), R ultimate (some with a second press) and a passive.
- **Melee rule (LMB):** whoever hits first knocks the other down. The hit freezes both for 0.08 s, then the victim's body goes loose (ragdoll) and flies 20–30 studs. They lie 1.8 s and nothing can damage them while down and for 1 s after getting up.
- **Maps:** the Colosseum (day) and Neon City (night).
- **HUD:** lobby title, hero cards with 3D statues, ability diamonds with cooldowns and second presses, health bar, combo counter, kill feed, kill counter (top right), emote wheel (**B**), settings, death screen, ultimate cut-ins.
- **Effects:** client-side particles, artist-made hit bursts (`ReplicatedStorage.VFX`), screen shake, impact frames, damage numbers.
- **Training dummies:** two on each map.

Planned: Kamina (Gurren Lagann; his statue is already in the lobby), more ability animations, a lifetime kill counter saved with DataStore (needs the game published).

## Repository layout

| Folder or file | In Roblox | Runs on |
|---|---|---|
| `src/shared` | `ReplicatedStorage.Shared` | server and clients (ModuleScripts) |
| `src/server` | `ServerScriptService.Server` | server only |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` | each player's client |
| `default.project.json` | the Rojo project that maps the folders above | |
| `tools/rojo.exe` | Rojo, syncs `src` into Studio | |
| `tools/push.js`, `tools/studio-mcp.js`, `tools/check-lua.js` | push `src` into Studio and compile-check files through Studio's MCP server (used by Claude) | |
| `HeroArena.rbxl` | the place file: maps, statues, effects library, lighting | |

File names follow Rojo: `X.server.lua` is a Script, `X.client.lua` is a LocalScript, `X.lua` is a ModuleScript.

These live **only in `HeroArena.rbxl`**, not in `src`:

- the lobby and the maps (Workspace folders `Celestial Blossom Sky Temple`, `Solaris Colosseum Ruins`, `Neon City`);
- `Workspace.GameSpots`: spawn points, dummy spots, hero statue spots, portal trigger and portal sign;
- `ReplicatedStorage.HeroStatues` (one statue per hero, named exactly like the hero's `Name`);
- `ReplicatedStorage.VFX` (artist particle bursts `Hit`, `HeavyHit`, `SlashHit`);
- `ServerStorage.ArenaBoundsOff` (old arena walls), `ServerStorage.RBX_ASSISTANT_ANIMGEN` (AI-generated animation sources);
- `Lighting` (daytime; Neon City switches to night on each client).

## How it works

**The server decides, the clients draw.**

1. You press a key. Your client checks the cooldown, plays your animation and effect right away, and sends the action to the server.
2. The server checks it (cooldown, stun, valid data) and runs the ability: hitboxes, damage, knockback, stuns, forms, grabs, projectile hits.
3. The server sends `FX` events to every client, and each client draws effects and animations.

Only welded gear (weapons, armor) is made on the server; every visual effect is client-side.

**The LMB hit is the one exception to "the server decides".** The attacker’s own client looks for the hit at the strike moment (after the windup) and shows it right away, so it lands where the attacker saw it whatever their ping. It sends the list to the server over `MeleeHit`. The server takes it only if it is plausible: one report per swing, at about the right time, the attacker not knocked down or grabbed, targets within reach plus 8 studs of slack. Then it applies the knockdown. When the confirmation comes back, `FX.Hit` skips the look the attacker already played (`predictedHits` in `Controller.client.lua`). Abilities stay fully server-side.

Remotes are created by `Main.server.lua` in `ReplicatedStorage.Remotes`:

| Remote | Direction | What |
|---|---|---|
| `Action` | client → server | ability slot (`M1`, `Q`, `E`, `R`) and aim position |
| `Cooldown` | server → client | cooldowns and second-press windows |
| `Notify` | server → client | notices, kill feed, arena/lobby changes |
| `FX` | server → all clients | effects and animations |
| `Menu` | client → server | pick a hero, play, back to lobby |
| `MeleeHit` | client → server | who your LMB swing hit (see below) |

### Server (`src/server`)

- `Main.server.lua`: remotes, player setup (leaderstats Kills/Deaths, respawn in the lobby, death ragdoll, kill credit), input checks, cooldowns, the LMB hit (`doM1`), running abilities with a `ctx` object, second presses, Studio-only debug hooks.
- `Combat.lua`: the toolbox every hero uses: `Damage`, `KnockDown` (melee rule), `RagdollKnock`, `Knockback`, `Stun`, `HitBox`, `HitRadius`, `Projectile`, `Dash`, `Grab`, `Splash`, forms (`SetForm`, `GetForm`, `Mod`), effect broadcast (`FX`, `HeroFX`, `PlayAnim`), gear helpers (`MakePart`, `Weld`, `FormProps`).
- `Lobby.lua`: hero picking, statues and their prompts, the portal, `MAPS` (spawns, dummies and safety area per map), the map switch, dummies, menu actions, the fall-off safety net.

### Client (`src/client`)

- `Controller.client.lua`: input (LMB, Q, E, R, B, 1–8), instant local feedback, handlers for server `FX` events (hits, animations, projectiles, hero effects), FOV punch, your own ragdoll state.
- `HUD.lua`: the whole interface in one file, designed for a 1080-pixel-tall screen and scaled.
- `Effects.lua`: every visual effect (particles, slashes, explosions, shake, damage numbers, projectile flight, knockdown streak and dust).
- `AnimPlayer.lua`: plays the pose animations from `Shared.Anims` by writing joint `Transform`s (works with Motor6D and AnimationConstraint joints).
- `Emotes.lua` (emote list and playing), `MapMood.client.lua` (per-map lighting), `Settings.lua` (player settings).

### Shared (`src/shared`)

- `Balance.lua`: **every number**: damage, cooldowns, melee rules. `Balance.MeleeFor(heroId)` merges a hero's LMB overrides.
- `Config.lua`: speeds, dash, sound asset ids, fonts, `Config.Upper`.
- `Anims.lua`: pose animations (`A`, `T`, `P` helpers, base poses), `Anims.Register`, `Anims.FromClip`.
- `Ragdoll.lua`: where a knocked-down body stands back up.
- `Clips/`: AI-generated animations baked into joint rotations.
- `Heroes/*.lua`: one hero per file. Both `Main` and `Controller` load every module in this folder.

## Hero module

```lua
return {
	Id = "Guts", -- unique, Latin letters; also the key in Balance.lua
	Name = "Guts", -- shown in the UI; the statue must have exactly this name
	Order = 3, -- place in the lobby and the Heroes menu
	Color = Color3.fromRGB(205, 45, 55),
	Description = "...",
	Anims = { --[[ name = { Duration, FadeIn, FadeOut, Keys = { { time, pose, easing? } } } ]] },
	Props = function(char, folder, C) end, -- server: weld weapons and gear into folder
	M1 = { Name = "...", Anim = "...", Color = ..., Slash = true, OnSwing = function(char, cf, box, index, C) end },
	Passive = { Name = "...", Description = "...", DamageMult = function(char, C) return 1 end }, -- or OnDealt, OnLethal, Lifesteal
	E = {
		Name = "...", Icon = "🗡", Cooldown = B.E.Cooldown, Anim = "...", Lock = 0.3, Description = "...",
		Run = function(ctx) end, -- server
		Recast = { Name = "...", Window = 2.5, Manual = false, Lock = 0.4, Anim = "...", Run = function(ctx) end },
	},
	R = { --[[ same as E, plus ]] Ultimate = true },
	FX = { -- client: function(fx, d) where fx is Effects
		M1 = function(fx, d) end,
		-- C.HeroFX(ctx, "Cannon", data) on the server calls FX.Cannon on every client;
		-- C.Projectile with Visual = "Knife" uses FX.KnifeProj (returns the part) and FX.KnifeEnd
	},
}
```

The `ctx` an ability gets: `Player`, `Character`, `Root`, `Humanoid`, `Aim`, `AimPos`, `Combat` (C), `Hero`, `HeroId`, `Color`, `Slot`, `Data`, and `ctx.CanContinue()`, `ctx.OpenRecast(window, data)`, `ctx.CloseRecast()`, `ctx.Form(name, duration, mods)`, `ctx.Grab(humanoid, duration, offset, cine)`, `ctx.TargetInFront(range, width)`.

Form mods: `Damage`, `DamageTaken`, `Armor`, `M1Speed`, `Lifesteal`, `Speed`, `CooldownMult`, `DashSpeed`, `OnEnd`. Clients see them as character attributes `Mod_<name>` and `FormName`.

## Names other code depends on (don't rename)

- **Player attributes:** `Hero`, `InArena`, `Map`.
- **Character attributes:** `Hero`, `FormName`, `Mod_*`, `Meter`, `Ragdoll`, `Dummy` (dummies), `CordUsed` (Denji).
- **Humanoid attributes:** `StunUntil`, `ProtectedUntil`, `LastAttacker`, `LastAttackTime`, `SlowToken`.
- **Workspace attribute:** `Map`.
- **Instances:**
  - `ReplicatedStorage.Remotes` and its remotes;
  - `ReplicatedStorage.Shared`, `VFX`, `HeroStatues`;
  - `Workspace.GameSpots` and its folders, `Workspace.Dummies`;
  - the `PortalSign` label, Guts' `SwordGrip` weld.

## Rules

1. **Edit scripts only in `src/`**, never in Studio's script editor: Rojo and `push.js` overwrite Studio's copies with `src`. If something was changed in Studio by accident, copy it back into `src`.
2. **Every number goes in `Balance.lua`.** Heroes read it with `local B = require(Shared.Balance).<HeroId>`.
3. **Server decides, client draws.** Never deal damage, change health or move other players from a client script. Check everything a RemoteEvent receives (types, NaN, ranges, cooldowns).
4. **English only**: player-visible text and code comments.
5. **One hero = one file.** Don't put hero-specific code into `Combat`, `Main` or `Controller` unless it is a general mechanic every hero can use.
6. **Effects only on the client** (`Effects.lua` or a hero's `FX` table). Gear on the server via `Props` or `FormProps` with `C.MakePart` and `C.Weld`.
7. **Lighting belongs to the place** (daytime). A map that needs other lighting changes it on the client in `MapMood.client.lua`.
8. **Creator Store assets:** delete every Script, LocalScript and ModuleScript inside before using one. Free models often hide malicious scripts.
9. **`HeroArena.rbxl` is binary and can't be merged.**
   - Say so in chat before changing maps, statues or effects in the place; only one person at a time.
   - Pull right before you start, and commit the place on its own.
10. **Test before pushing.**
    - Studio Play: check the Output window for red errors.
    - Fights: test with **Server & Clients**, 2 players.
    - For the hero you changed, test LMB, E and its second press, R and its second press, and the passive.
11. **Small changes, clear commit messages**, a branch per feature and a pull request into `main`. Never force-push `main`.
12. **Modern Luau:**
    - use `task.wait`, `task.delay`, `task.spawn` (not `wait`, `delay`, `spawn`);
    - use `game:GetService`;
    - don't use deprecated APIs;
    - keep the type annotations.
13. **Don't commit** secrets, `*.rbxl.lock`, screenshots or local tool settings (`.claude/`).

## Common tasks

- **Balance:** change numbers in `src/shared/Balance.lua`.
- **New hero:** follow "Adding a hero" in `README.md`, add its `Balance` entry, put a statue named like the hero in `ReplicatedStorage.HeroStatues`, then test every button.
- **New map:**
  - build it in the place;
  - add `<Map>Spawns` and `<Map>DummySpots` folders with invisible parts to `GameSpots`;
  - add an entry to `MAPS` in `src/server/Lobby.lua` (`Center`, `Radius`, `FallY`);
  - add a lighting mood to `MapMood.client.lua` if it needs one.
- **New effect for an ability:** add a function to the hero's `FX` table and call `C.HeroFX(ctx, "Name", data)` from the server code.

## Testing helpers

- Every map has two dummies. They refill their health after 5 seconds without hits and return home if knocked away.
- Studio only, during Play, from the server command bar:
  - `game.ServerStorage.DebugDamage:Invoke(humanoid, amount, options)`
  - `game.ServerStorage.DebugKnockDown:Invoke(humanoid)`
