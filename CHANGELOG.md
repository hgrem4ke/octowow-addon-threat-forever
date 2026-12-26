# Changelog

## 2026-12-26 — Switched to Forever Threat

- Removed the TWThreat port: it asks the server for threat through addon messages, which the client blocks during boss fights.
- Added an unmodified copy of Forever Threat 1.24, which reads the game's own threat API.

## 1.3.0-forever3 — 2026-12-26

- Fixed a Lua error when targeting an enemy in combat: the client hides the target name ("secret value"), which the addon tried to compare.
- Applied the same guard to unit names, target classification, combat state and addon messages.

## 2026-12-25 — Import

- Files imported as installed on OctoWoW Forever.
- Added an English README describing how the addon works.
