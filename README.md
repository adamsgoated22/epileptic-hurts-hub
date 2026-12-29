# Epileptic Hurts Hub — Something Boss Fights

Made By Epileptic Hurts

Obsidian UI hub for **Something Boss Fights** (`Match`, place `15967321536`).

## Features

### Main
- **Godmode** — silently drops `Events.DamagePlayerClient` reports and local `Humanoid:TakeDamage` on your character so boss hits never reach the server. No i-frame stat edits.
- **Infinite Stamina** — keeps local `Stamina.Value = 100`; the game's own `RollAndStamina` loop syncs it normally.
- **Auto Parry (Deflect)** — hooks `Normal.Deflection`, detects a real incoming parry window and presses the real `E` input once. Skips fake `p8 == 3` deception windows.
- **Auto Perfect Parry** — faster exact-timing real `E` press, so required holds complete without `E2` cancelling them.
- **Auto Roll** — rolls with the real `Q` input when stamina/gate allows.
- **Buff** — scales local `DMGMultiplier`, `Defense`, `ShieldDMGMultiplier`, `ENUsage` and adds a capped speed boost. No `ApplyBuff` remote spam.
- **Damage Multiplier** — multiplies local `Character.DMGMultiplier` (capped at legitimate class ranges).
- **Auto M1 / Kill Aura / Aimbot (Raycast)** — face/aim at the nearest live enemy using workspace raycasts and fire real M1 inputs.
- **Hitbox Extender (M1 + all abilities)** — wraps `GameServices.ConvertToHitbox` for every `Enemies` hitbox and scales it; restores bases when disabled.
- **Kill Aura** — nearest-enemy targeting, real M1 hits, range/interval sliders.

### Movement
- **Speed Walk** — WalkSpeed slider capped at 180 studs/s.
- **Fly** — velocity-based fly (WASD / Space / LeftCtrl), capped at 170 studs/s, Adonis/Kronos remote blocking.
- **Roll Distance Extender** — scales the real roll `BodyVelocity` from 1x (vanilla default) to 3x, capped at 180 studs/s.
- **No Cooldowns (Abilities)** — clears client `UniversalCooldown`, `*_UnderCooldown` and refreshes `ParryAvailable`; M1 still keeps natural 0.3s pacing.

### Automation
- **Auto Ready Up** — fires `ToggleReady(true)` once per intermission.
- **Auto Retry** — fires `RetryEntry` when the result screen appears.
- **Auto Farm Selected Boss** — auto ready + auto retry + orbits the boss with native `Humanoid:MoveTo` (no teleports or extra movers), circles underneath jumping/flying bosses until they land, and attacks in range with real M1s. An orbit radius slider is in the Automation tab. Acts while the current match boss matches the selected dropdown entry (`Any Boss` farms every boss).
- **Staff/Mod/Owner/Admin Scanner** — scans game owner, player attributes, teams and group ranks, with a manual rescan button.

### Safety / Anticheat
- Client `Modules.Anticheat` only reports via `Events.Flag`. The hub blocks those calls and replaces them with bare clean `Events.Flag` heartbeats at the exact original cadence (`2 × 0.9s` random loops + `1 × 7.5s` main loop).
- Never writes `_G.f`, `_G.e` or `_G.g`.
- No positional teleports. Auto Farm uses the game's native Humanoid movement; Speed, Fly and RollBoost are capped under the client's 60 studs / 0.3s movement threshold.
- `sethiddenstack` is applied to hub loops when the executor supports it.
- Uses game-native BindableEvent inputs and existing remotes; never double-fires `SendClientStamina`.

## Boss Selection Note
`MainValues.SelectedBoss` in a Match server is server-owned and has no client selection remote — bosses are chosen in the separate lobby place (`15511184827`). The **Boss To Farm** dropdown selects which boss Auto Farm will act on; if the current match is a different boss, Auto Farm waits and notifies instead of wasting the run. Pick `Any Boss` to farm whatever the match uses.

## Usage
Execute `hub.lua` from your executor, or load it straight from GitHub:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/adamsgoated22/epileptic-hurts-hub/main/hub.lua"))()
```

Repo: https://github.com/adamsgoated22/epileptic-hurts-hub

The UI opens with **RightShift**. Re-executing the script cleanly unloads the previous copy first.
