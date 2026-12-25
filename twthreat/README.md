# TWThreat for OctoWoW Forever

Turtle WoW's own threat meter for the OctoWoW **Forever** client (modern client on the Turtle server).
A rewrite of [TWThreat](https://github.com/MarcelineVQ/TWThreat) 1.3 by Xerron/Er for the modern client API,
speaking the same server protocol, so it works alongside players who still use the 1.12 version.

Needs: a party or raid, and an elite or boss target that is in combat. The server only sends threat for those
(and not while you are in GM mode).

## Install
Download the repository zip and unpack it so you have `Interface\AddOns\TWThreat\TWThreat.toc`.

## Features
- Threat bars: name, TPS, threat, % of max; a "Pull Aggro at" bar (110% melee / 130% ranged of the tank's threat)
- Your own row is always shown; tank icon on whoever has aggro
- Aggro warning sound and full-screen glow at configurable thresholds (off in tank mode)
- Threat % on the default target frame
- Tank mode: the targets you are tanking and who is next on threat
- Show on combat start / hide out of combat, scale, bar count and height, columns, lock, resize

## Commands
`/twt show | hide | toggle | tankmode | settings | who | test` (`/twtshow` also works)

## Credits
Original TWThreat by Xerron/Er; MarcelineVQ fork. Forever port: OctoWoW.
