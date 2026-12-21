# PlayTimeStats Architecture

Account-wide playtime and activity analytics addon for World of Warcraft Forever (`16001`).

## Target Interface & Addon Archetype
- **Interface:** `16001` (WoW Forever)
- **Archetype:** Archetype C (Stateful Collector / Multi-Pane Browser)
- **SavedVariables:** `PlayTimeStatsDB` (account-wide; no per-character SavedVariables)
- **Media Assets:**
  - `Media\Icon.tga` (`64x64` uncompressed 32-bit BGRA TGA)
  - `Media\NotchedBorder.tga` (`128x128` 9-slice sculpted metallic-bronze border with concave circle-cutout corners)
  - `Media\DonutBezel.tga` (`256x256` anti-aliased circular metallic-bronze bezel, subtle band shading, and recessed center medallion)

## Module Load Order (`PlayTimeStats.toc`)

| Order | File | Responsibility |
| :--- | :--- | :--- |
| 1 | `Config.lua` | Palette constants, category metadata, Kit 1 secret-value/safe-type guards, duration/percent formatters. |
| 2 | `Database.lua` | `PlayTimeStatsDB` schema initialization (`schemaVersion = 1`), character factory mutators, 14-day rolling daily-history pruning, account/character projections. |
| 3 | `Tracker.lua` | 1-second `C_Timer.NewTicker` activity accumulator, passive `TIME_PLAYED_MSG` listener, soft-idle and overlapping activity detection, full pause in battlegrounds/arenas. |
| 4 | `Charts.lua` | Sculpted Damage-Meter-style chart widgets (`CreateNotchedBorder` 9-slice concave-corner helper, `CreateFramedSwatch`): `CreateDonutChart` (90-segment radial ring framed by `DonutBezel.tga`), `CreateHorizontalBarChart` (shaded `UI-StatusBar` Damage-Meter bars with overlaid labels), and `CreateDailySparkbars` (7-day stacked shaded columns). |
| 5 | `TestFixtures.lua` | Read-only 6-character showcase dataset toggled by `/pts test` without mutating `PlayTimeStatsDB`. |
| 6 | `UI.lua` | `PlayTimeStatsFrame` (`ButtonFrameTemplate`) with Account Overview (`FauxScrollFrameTemplate` list + inline proportional bars) and Character Detail sub-page drill-down. |
| 7 | `Minimap.lua` | Kit 3 scale-aware minimap button (`MINIMAP_SHAPES`, `EditMode.Exit`, disabled desaturation) and `PlayTimeStats_OnAddonCompartmentClick`. |
| 8 | `Options.lua` | Kit 2 single-screen Blizzard Settings canvas (`Settings.RegisterCanvasLayoutCategory` using numeric `category:GetID()`), `UIPanelButtonTemplate` idle presets, and `StaticPopupDialogs` reset confirmations. |
| 9 | `Core.lua` | Kit 4 `PLAYER_REGEN_ENABLED` combat deferral queue, addon lifecycle bootstrap (`ADDON_LOADED`, `PLAYER_LOGIN`), and `/pts` slash command router. |

## Two-Tier Data & Tufte Visualization Model

1. **Tier 1 — Engagement (Mutually Exclusive, sums to 100%):**
   - `active` vs. `idle` (plus optional `untracked` pre-addon `/played` when `includeUntrackedInCharts` is enabled).
   - Rendered with part-to-whole **Donut Charts** (`Charts.lua`) so angular area strictly equals proportional share (lie factor = 1.0).
2. **Tier 2 — Activity Breakdown (10 Independent Counters):**
   - `combat`, `raid`, `dungeon`, `grouped`, `solo`, `rested` (City / Rested), `travel`, `crafting`, `auction` (Auctioning), and `dead` (Dead / Corpse) accrue alongside `active` / `idle`.
   - Rendered with a scrollable zero-baseline **Damage-Meter Bar Chart** (`Charts.lua`, `FauxScrollFrameTemplate`) showing top 4 rows on Overview and top 5 on Character Detail, scaled honestly across all 10 categories (`20%`/`40%`/`60%`/`80%`/`100%`).

## `PlayTimeStatsDB` Schema (`schemaVersion = 1`)

```lua
PlayTimeStatsDB = {
    schemaVersion = 1,
    settings = {
        enabled = true,
        showMinimap = true,
        minimapAngle = 220,
        autoRequestPlayed = true,
        includeUntrackedInCharts = false,
        idleThresholdSec = 120,
        sortBy = "totalPlayed",
        sortAsc = false,
        debugMode = false,
    },
    windowPos = nil, -- { x, y } relative to UIParent TOPLEFT
    characters = {
        ["Name-Realm"] = {
            name = "Name",
            realm = "Realm",
            classFile = "WARRIOR",
            className = "Warrior",
            level = 60,
            totalPlayed = 0,
            levelPlayed = 0,
            lastPlayedSync = 0,
            lastSeen = 0,
            tracked = {
                active = 0, idle = 0, combat = 0, raid = 0, dungeon = 0,
                grouped = 0, solo = 0, rested = 0, travel = 0, crafting = 0,
                auction = 0, dead = 0,
            },
            daily = { ["YYYY-MM-DD"] = { active = 0, idle = 0 } }, -- Pruned to 14 most recent days
        },
    },
}
```

## Taint, Combat & Battleground Invariants
- **Battleground / Arena Inactivity:** When `IsInInstance()` returns `instanceType == "pvp"` or `"arena"`, `Tracker.lua` halts the 1-second accumulator, ignores gameplay events, and suppresses automatic `RequestTimePlayed()`.
- **Zero Forbidden APIs:** Never subscribes to `COMBAT_LOG_EVENT_UNFILTERED`, never uses `UIDropDownMenuTemplate` or `MenuUtil`, and never hooks `ChatFrame_DisplayTimePlayed` or `ChatFrame.AddMessage`.
- **Secret-Value Guards:** Dynamic unit, speed, spellcast, and instance checks pass through `IsSecretValue` / `SafeString` / `SafeNumber` / `SafeBool` / `SafeCall`, with fail-safe behavior when `debugMode == false`.
- **Combat Safety:** `OpenSettings()` checks `InCombatLockdown()` and refuses gracefully during combat; `Core.lua` exposes `RunOutOfCombat` for deferred updates.
- **Anti-Drift Positioning:** `PlayTimeStatsFrame` calls `SetDontSavePosition(true)` and `SetUserPlaced(false)` after every drag and restore.
