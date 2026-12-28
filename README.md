# Epileptic Hurts Hub — Something Boss Fights

Made By Epileptic Hurts

Obsidian UI hub for **Something Boss Fights** (`15967321536`).

## Features
- Infinite Stamina
- Auto Parry (Deflect E tap/hold)
- Godmode (i-frame lock + `DamagePlayerClient.FireServer` block)
- Buff (auto class `ApplyBuff` remote + client DMG/Defense/Speed/ENUsage buffs)
- Auto Perfect Parry (precise full-hold Deflect + native class Parry skill if present)
- Auto M1
- Auto Roll

## Anticheat bypass
- Never writes `_G.f`, `_G.e`, or `_G.g`.
- Leaves the `Events.Flag` heartbeat and Anticheat module untouched.
- Never teleports; roll movement stays under the 60 studs / 0.3s threshold.
- Infinite stamina only sets local `Stamina.Value = 100`; the game's own `RollAndStamina` loop syncs it to the server. It does not double-fire `SendClientStamina`.
- Buff does not touch `UniversalCooldown`; game cooldowns remain intact to avoid remote-spam detection.
- Auto M1 / Auto Roll / Deflect use the game's real BindableEvent inputs.

## Usage
Execute `hub.lua` from your executor, or host it and load with:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/<user>/<repo>/main/hub.lua"))()
```

The UI opens with RightShift.

## GitHub push (not yet pushed; requires your GitHub login)
```bash
cd epileptic-hurts-hub
gh auth login
gh repo create epileptic-hurts-hub --public --source=. --push
```
