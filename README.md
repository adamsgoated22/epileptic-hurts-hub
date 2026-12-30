# Epileptic Hurts Hub v3.1 — Something Boss Fights

Made By Epileptic Hurts

Obsidian UI hub for **Something Boss Fights** (`Match`, place `15967321536`; Lobby `15511184827`).

## Features

### Main
- **Godmode** — silently drops `Events.DamagePlayerClient` reports and local `Humanoid:TakeDamage` on your character so boss hits never reach the server. No i-frame stat edits.
- **Infinite Stamina** — keeps local `Stamina.Value = 100`; the game's own `RollAndStamina` loop syncs it normally.
- **Auto Parry (Deflect)** — hooks `Normal.Deflection`, detects a real incoming parry window and presses the real `E` input once. Skips fake `p8 == 3` deception windows.
- **Auto Perfect Parry** — faster exact-timing real `E` press, so required holds complete without `E2` cancelling them.
- **Auto Roll** — rolls with the real `Q` input when stamina/gate allows.
- **Buff** — scales local `DMGMultiplier`, `Defense`, `ShieldDMGMultiplier`, `ENUsage` and adds a capped speed boost. No `ApplyBuff` remote spam.
- **Damage Multiplier** — multiplies local `Character.DMGMultiplier` (capped at legitimate class ranges).
- **Auto M1 / Aimbot (Raycast)** — fires real M1s and raycast line-of-sight aim with optional auto-fire.

### Combat — Hitbox & Kill Aura
- **Hitbox Extender (M1 + all abilities)** — wraps `GameServices.ConvertToHitbox` for every `Enemies` hitbox. Modes:
  - **Multiplier** — slider from 1x to 15x.
  - **50x** — fixed 50x multiplier.
  - **500x** — fixed 500x multiplier (clamped to Roblox's 2048-stud part limit).
  - Base sizes are cached once and restored when disabled. Old `15x`/`Infinite` config values auto-upgrade to `50x`/`500x`.
- **Kill Aura** — real M1 hits with **0–1000 hit budget** (`0 = unlimited`, auto-stops when reached), range/interval sliders, **Nearest / Lowest HP** priority, and **always-on Bypass Pacing** (`>= 0.30s + jitter` so `DamageEnemy` is never spammed faster than the game allows). Every M1 source (Auto M1, Kill Aura, Aimbot Fire, Auto Farm) shares the same `0.30s` gate.

### ESP (Players + Boss)
- Master switch, separate **Players ESP** and **Boss ESP**, **Team Check**, max distance slider.
- Toggles for **Boxes**, **Names**, **Health Bars**, **Distance + HP text**, and **Tracers**.
- Sliders for box/tracer thickness, text size and transparency.
- Color pickers for Player ESP, Boss ESP, Text and Tracers.

### Abilities
- **Auto Use Abilities** — reads your current class/weapon ability keys from `DataInMatch` (falls back to the current weapon's `ClassModule` map), checks each ability's `*_UnderCooldown` flag and `UniversalCooldown`, and presses the real key inputs with a **global throttle of at most one ability per interval**.
- Toggles for combat-only usage and respecting `UniversalCooldown`, plus press interval, combat range and an editable ability-key filter.
- Live status label showing your current class abilities and cooldown state.

### Movement
- **Speed Walk** — WalkSpeed slider capped at 180 studs/s.
- **Fly** — velocity-based fly (WASD / Space / LeftCtrl), capped at 170 studs/s, Adonis/Kronos remote blocking.
- **Roll Distance Extender** — scales the real roll `BodyVelocity` from 1x (vanilla default) to 3x, capped at 180 studs/s.
- **No Cooldowns (Abilities)** — clears client `UniversalCooldown`, `*_UnderCooldown` and refreshes `ParryAvailable`; shared M1 gate keeps natural 0.3s pacing.

### Automation
- **Auto Ready Up** — fires `ToggleReady(true)` once per intermission.
- **Auto Retry** — fires `RetryEntry` when the result screen appears.
- **Auto Farm Selected Boss** — auto ready + auto retry + native `Humanoid:MoveTo` orbit (no teleports or extra movers) + real M1 attacks. Orbit radius and attack range sliders. Works with Auto Use Abilities. Acts while the current match boss matches the dropdown pick (`Any Boss` farms every boss).
- **Staff/Mod/Owner/Admin Scanner** — scans game owner, player attributes, teams and group ranks, with a manual rescan button.

### Config
- **Named profiles** saved to `workspace/EpilepticHurtsHub/configs.json` using executor `writefile`/`readfile`.
- Saves every toggle, slider, dropdown, input and ESP color.
- **Save / Load / Delete / Reset To Defaults** buttons.
- **Auto Save** (writes changes within seconds and flushes pending changes on unload) and **Auto Load** (loads your last profile on execute).

### Utility & Info
- **Anti-AFK** — resets the idle timer using VirtualUser when Roblox fires the idle warning.
- **FPS Boost** — disables particles/smoke/fire/sparks/trails/beams and GlobalShadows while on; restores originals when off.
- **Anti-Knockback (Velocity Guard)** — clamps velocity to 185 studs/s so boss knockback stays under the 60 studs/0.3s anticheat threshold.
- **Show Game Hitboxes** — toggles `MainValues.DisplayHitbox`.
- **Fullbright (Night Vision)** — client-only lighting and fog override with a brightness slider; originals restored when off/unloaded.
- Info tab: live HP/class/lives/DPS/damage, boss HP, selected boss, match timer, and hub stats (flags sent/blocked, M1s, Kill Aura hits, abilities used, ESP entities, staff flagged).

## Safety / Anticheat (always on, not toggleable)
- Client `Modules.Anticheat` (221 lines, fully scanned) reports only through `Events.Flag`. Its real heartbeat loops are `1 × 0.25s` + `2 × 0.9s` + `1 × 7.5s`, all forever, plus one extra Flag only if 0.3s displacement exceeds 60 studs. The hub swallows every original `Events.Flag` call and substitutes bare clean heartbeats at that exact cadence forever.
- Profile loading can never disable the bypass, Adonis block, or `sethiddenstack` stealth — they are enforced on regardless of saved config.
- Never writes `_G.f`, `_G.e` or `_G.g`.
- No positional teleports. Speed (`180`), Fly (`170`), RollBoost (`180`) and Anti-Knockback (`185`) are capped under the client's `60 studs / 0.3s` displacement threshold.
- `sethiddenstack` is applied to hub loops when the executor supports it.
- Uses game-native BindableEvent inputs and existing remotes; never double-fires `SendClientStamina`; all M1 sources share a `0.30s` gate, Auto Use Abilities is globally throttled, and Retry has a 3s guard.

## Boss Selection Note
`MainValues.SelectedBoss` in a Match server is server-owned and bosses are chosen in the separate lobby place (`15511184827`). The **Boss To Farm** dropdown selects which boss Auto Farm will act on; if the current match is a different boss, Auto Farm waits and notifies instead of wasting the run. Pick `Any Boss` to farm whatever the match uses.

## Usage
Execute `hub.lua` from your executor, or load it straight from GitHub:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/adamsgoated22/epileptic-hurts-hub/main/hub.lua"))()
```

Repo: https://github.com/adamsgoated22/epileptic-hurts-hub

The UI opens with **RightShift**. Re-executing the script cleanly unloads the previous copy first.
