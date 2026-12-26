<!-- export-addons-octowow -->
# Forever Threat — OctoWoW Forever (private backup)

Unmodified copy of **Forever Threat 1.24** as installed on my OctoWoW Forever client (interface 16001).

**This addon is not mine.** It is published by its author on
[CurseForge](https://www.curseforge.com/wow/addons/forever-threat) under **All Rights Reserved**.
This repository is a private personal backup and must not be made public or redistributed without the author's permission.

It replaces the TWThreat port previously kept here (still available in the git history).

## How it works
- One window of bars, one per group member, sorted by threat on the mob you target, styled like the built-in damage meter.
- Reads the game's `UnitDetailedThreatSituation`. It sends nothing to other players or to the server,
  so it is not affected by the addon message lockdown during boss fights.
- When the client hides threat numbers in combat, bars and percentages still display but rows stay in roster order.
- Options: lock, show only in combat / group / instance, pets, class colours, aggro warning and sound, sizes, minimap button.

## Commands
`/threat` or `/fthreat` to show or hide, then `test`, `lock`, `reset`, `minimap`, `options`, `group`, `instance`, `class`, `me`, `hints`, `dock`.

## Install
Copy the `ForeverThreat` folder into `Interface\AddOns`. Disable TWThreat to avoid running two threat meters.
