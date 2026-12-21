# AI Agent Guidelines & Operating Rules

> **Repository:** PlayTimeStats (World of Warcraft Forever 16001)
> **Target Audience:** All AI Coding Agents (Antigravity, Cursor, Claude Code, GitHub Copilot) & Pair Programmers
> **Status:** Mandatory / Enforced

---

## Core Architectural Principles

1. **Honest Visualization:** All charts use true zero-baseline scales and proportional geometry (part-to-whole engagement donuts, honest horizontal activity bars, and stacked 7-day daily columns). Never distort proportions or clip baselines.
2. **Zero-Taint Execution:** Never subscribe to `COMBAT_LOG_EVENT_UNFILTERED`, never use `UIDropDownMenuTemplate` or `MenuUtil`, and never hook `ChatFrame_DisplayTimePlayed` or `ChatFrame.AddMessage` to suppress `/played` output. Use public, unrestricted unit and UI events only.
3. **Single Source of Truth:** Technical architecture, module responsibilities, `PlayTimeStatsDB` schema, and invariants live in [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md). Do not create duplicate architecture files.
4. **No Activity in Battlegrounds or Arenas:** When `IsInInstance()` reports `instanceType == "pvp"` or `"arena"`, `Tracker.lua` must halt the 1-second ticker, ignore gameplay events, and skip automatic `RequestTimePlayed()` calls.
5. **Strict Blizzard API & Secret-Value Compliance:** Route dynamic unit, speed, spellcast, and instance checks through `Config.lua` safe guards (`IsSecretValue`, `CanAccessTable`, `SafeString`, `SafeNumber`, `SafeBool`, `SafeCall`). Never build fragile workarounds around restricted APIs.
6. **Fail-Safe Defaults & Debug Mode:** When `debugMode == false` (default), restricted API calls must fail silently without throwing Lua errors. When `debugMode == true`, allow real Lua errors to surface for troubleshooting.

---

## Mandatory Protocol: Investigate -> Propose -> Discuss -> Implement

Never jump straight into editing code or deploying on a bug report or ambiguous feature request:
1. **Investigate (Read-Only):** Inspect relevant Lua modules and WoW API constraints first.
2. **Propose Options & Trade-Offs:** Summarize the root cause and 1-3 concrete options with edge cases and maintenance trade-offs.
3. **Discuss:** Align with the user on the chosen approach before editing files.
4. **Implement:** Edit code, sync docs, run `lint.ps1` and `deploy.ps1`, and verify in-game.

---

## Specialist Agent Pipeline (`wow-addon-studio`)

1. **`wow-spec-architect`:** Use first for bug investigation, requirements discovery, and design specs.
2. **`wow-addon-engineer`:** Use after approval to implement Lua changes on a dedicated branch, enforce zero-taint/secret-value safety, sync `docs/ARCHITECTURE.md`, and run `lint.ps1` + `deploy.ps1`.
3. **`wow-release-engineer`:** Use after in-game testing to audit `.pkgmeta`, `deploy.ps1`, `README.md`, and `docs/ARCHITECTURE.md`, merge/prune branches, write player-facing `CHANGELOG.md` entries, and tag `vX.Y.Z` releases.

---

## Mandatory Rule: Architecture & Doc Sync

Every feature, bugfix, or refactor that changes schemas, events, modules, UI views, settings, or slash commands must update [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) and [`README.md`](README.md) before completion:

| If your code touched... | Update in `docs/ARCHITECTURE.md` & `README.md` |
| :--- | :--- |
| `Database.lua` | Schema fields, `schemaVersion` migrations, daily pruning rules, or projection helpers. |
| `Tracker.lua` | Registered events, idle/activity detection rules, or battleground/arena guards. |
| `Charts.lua` or `UI.lua` | Overview or Character Detail layout, chart types, sorting, or `Media/` textures. |
| `Minimap.lua` or `Options.lua` | Minimap click actions, Addon Compartment behavior, or Settings controls. |
| `Core.lua` or `Config.lua` | Slash commands, `ACTIVITY_KEYS`, `IDLE_PRESETS`, or default settings. |
| `PlayTimeStats.toc` / root files | Module load order, `.pkgmeta` `ignore:` rules, and `deploy.ps1` parity. |

---

## Non-Negotiable Coding Standards

1. **Module Load Order (`PlayTimeStats.toc`):**
   1. `Config.lua` (constants, category metadata, secret-value guards, formatters)
   2. `Database.lua` (`PlayTimeStatsDB` init, character mutators, 14-day pruning, projections)
   3. `Tracker.lua` (1-second ticker, `TIME_PLAYED_MSG` listener, activity/idle tracking, PvP pause)
   4. `Charts.lua` (donut chart, scrollable horizontal bar chart, 7-day stacked daily bars)
   5. `TestFixtures.lua` (read-only 6-character preview dataset for `/pts test`)
   6. `UI.lua` (`PlayTimeStatsFrame` Overview and Character Detail views)
   7. `Minimap.lua` (scale-aware minimap button and Addon Compartment handler)
   8. `Options.lua` (Blizzard Settings canvas and reset confirmation popups)
   9. `Core.lua` (combat deferral queue, lifecycle bootstrap, `/pts` slash command router)
2. **Database Mutations via Helpers Only:** Mutate `PlayTimeStatsDB` only through `Database.lua` helpers (`GetOrCreateCharacter`, `UpdateCurrentCharacterMeta`, `RecordPlayedSync`, `AddActivityTick`, `FlushLogoutPlayedEstimate`, `RemoveCharacter`, `ResetCurrentCharacter`, `ResetAllData`). `/pts test` must remain strictly read-only.
3. **Combat Safety & Anti-Drift Windows:** `OpenSettings()` must check `InCombatLockdown()` and refuse cleanly during combat. Use `addon.RunOutOfCombat` for deferred out-of-combat work. Keep `SetDontSavePosition(true)` and `SetUserPlaced(false)` on `PlayTimeStatsFrame`.
4. **Zero Absolute Paths:** Never commit local filesystem paths or `file:///` URIs in Lua or markdown files. Use repository-relative links only.
5. **Lint & Deploy Gate:** Run `powershell -ExecutionPolicy Bypass -File .\lint.ps1` (`0 warnings / 0 errors`) and `powershell -ExecutionPolicy Bypass -File .\deploy.ps1` before asking for in-game testing.

---

## Git & Branching Workflow

1. Never commit directly to `main`; work on dedicated branches (`feat/...`, `fix/...`, `docs/...`, `chore/...`).
2. Use Conventional Commits (`feat:`, `fix:`, `docs:`, `chore:`, `refactor:`).

---

## Player-Facing Documentation & CurseForge Tone Rules

All player-facing copy (`README.md`, `CHANGELOG.md`, `PlayTimeStats.toc` Notes, and CurseForge descriptions) must read like a concise human developer talking to fellow WoW players:
- No decorative emojis, em dashes, or exclamation marks.
- No marketing buzzwords or bold lead-in labels on `CHANGELOG.md` bullets; start each changelog bullet with a clear verb (`Added`, `Fixed`, `Improved`, `Removed`).
- No raw Lua error strings, issue numbers, PR numbers, branch names, or commit SHAs in `CHANGELOG.md`.
- Always update `CHANGELOG.md` and commit to `main` before creating an annotated release tag (`git tag -a vX.Y.Z`) so `BigWigsMods/packager@v2` publishes clean CurseForge release notes.
