<!-- export-addons-octowow -->
# TWThreat — OctoWoW Forever

Turtle WoW's threat meter, rewritten for the modern client of OctoWoW Forever.

Target client: OctoWoW Forever (interface 16001).

## How it works

The server computes threat; the addon only asks for it and displays the answer.

1. While you are in a party or raid and target an **elite or boss in combat**, it sends the addon message `TWT_UDTSv4` (`TWT_UDTSv4_TM` in tank mode) to the group.
2. The server replies to you only, with each player's name, threat, percentage and tank/melee flags (prefix `TWT`). Long replies arrive in pieces and are joined.
3. The bars show name, TPS (threat per second), threat and percentage of the maximum.

It speaks the same protocol as TWThreat 1.3, so it works alongside players using the 1.12 version. No data is sent for normal enemies, when solo, or in GM mode.

### Display
- A **Pull Aggro at** bar: 110 % of the tank's threat in melee, 130 % at range.
- Your own row is always shown; a tank icon marks who has aggro.
- Warning sound and full-screen glow above configurable thresholds (off in tank mode).
- Threat percentage on the default target frame.
- **Tank mode**: the targets you are tanking and who is next.
- Show in combat, hide out of combat, scale, bar count and height, columns, lock and resize.

## Commands

`/twt` (or `/twtshow`) followed by `show`, `hide`, `toggle`, `tankmode`, `settings`, `who` (who else runs it) or `test` (preview bars).

## Installation

1. On GitHub, use **Code → Download ZIP** and unzip it.
2. Copy `twthreat` into `_forever_\Interface\AddOns` inside your game folder.
3. Restart the game completely (a `/reload` is not enough for new files).

## Credits

Original TWThreat by Xerron/Er, [MarcelineVQ fork](https://github.com/MarcelineVQ/TWThreat). OctoWoW Forever port, version 1.3.0-forever2.

## Licence

No licence file ships with the addon.

See [CHANGELOG.md](CHANGELOG.md) for the history of this repository.
