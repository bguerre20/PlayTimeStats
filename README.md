# PlayTimeStats

Account-wide playtime and activity tracking for World of Warcraft Forever (`1.60.1`).

PlayTimeStats records official `/played` totals across your characters and breaks down how you spend your time in-game, including Active vs. Idle time, 10 activity categories, and a 7-day daily history. It uses standard WoW UI and unit events with zero combat taint and automatically pauses inside PvP battlegrounds and arenas.

## Features

### Account Overview & Character Detail
- **Account Summary:** View combined `/played` across all logged characters, total tracked time, overall Active percentage, and character count.
- **Engagement Donut Chart:** Compares Active vs. Idle time, with an optional slice for pre-addon `/played` time logged before installing PlayTimeStats.
- **Activity Breakdown Bars:** Scrollable horizontal bar chart comparing all 10 tracked activity categories against your total tracked time.
- **Sortable Character List:** Sort characters by Name, Level, Total `/played`, or Active percentage, with proportional class-colored playtime bars. Click any character row to open its detail view.
- **Character Detail View:** Inspect a single character's Total `/played`, time at current level, Engagement split, full 10-category breakdown, current session timer, last seen time, and a stacked 7-day daily playtime chart (Active vs. Idle). You can also remove inactive alts from saved data.
- **Preview Mode:** Run `/pts test` to view a read-only 6-character sample dataset without touching your saved data.

### What It Tracks
- **Engagement (Active vs. Idle):** Time counts as Active while you move, fight, cast, craft, fly on a taxi, or interact with NPCs, mail, quests, loot, banks, or the Auction House. Time switches to Idle immediately on `/afk`, or after standing still out of combat beyond your chosen soft-idle timeout (`60s`, `2m`, `3m`, `5m`, or `AFK Only`; default `2m`).
- **10 Activity Categories:** Tracked independently alongside Active/Idle time:
  - **Combat:** Actively in combat
  - **Raid:** Inside raid instances
  - **Dungeon:** Inside 5-player dungeons
  - **Grouped:** In a party or raid group
  - **Solo:** Outside any party or raid group
  - **City / Rested:** In major cities, inns, or rested sanctuaries
  - **Travel:** Flight paths, mounted riding, or sustained open-world running
  - **Crafting:** Profession window open or active crafting casts
  - **Auctioning:** Browsing or posting at the Auction House
  - **Dead / Corpse:** Dead or running back as a ghost

### Minimap & Settings
- **Minimap Button:**
  - **Left-Click:** Toggle the PlayTimeStats window
  - **Right-Click:** Open Settings
  - **Shift+Left-Click:** Pause or resume activity tracking (icon desaturates while paused)
  - **Left-Drag:** Move around the minimap border (works with round and square minimaps and Edit Mode)
- **Addon Compartment:** Left-Click toggles the window, Right-Click opens Settings.
- **Blizzard Settings (`Esc -> Options -> AddOns -> PlayTimeStats`):** Toggle activity tracking, show or hide the minimap button, toggle automatic `/played` sync on login, include or exclude untracked pre-addon `/played` in charts, pick a soft-idle timeout preset, toggle Debug Mode, or reset data for the current character or the whole account.

## Slash Commands

Use `/pts` or `/playtimestats`:

| Command | Action |
| :--- | :--- |
| `/pts` | Toggle the PlayTimeStats window (also `show` or `toggle`) |
| `/pts settings` | Open the Blizzard Settings panel (also `options` or `config`) |
| `/pts sync` | Request official `/played` from the server (also `played`) |
| `/pts pause` | Pause or resume activity tracking (also `resume`) |
| `/pts test` | Toggle the 6-character read-only preview dataset (also `preview`) |
| `/pts help` | Print available commands in chat |

## Technical Documentation

For module load order, `PlayTimeStatsDB` schema details, and contributor guidelines, see [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## More Addons by Kaelisk

Lightweight, zero-taint addons designed to look and feel native to World of Warcraft Classic and WoW Forever:

- **Azeroth Creature Compendium** - Personal bestiary recording creature loot, abilities, immunities, and research ranks as you play.
- **Better Roll Window** - Moveable bronze loot roll frames, live party roll results, and searchable roll history.
- **Classic Damage Meter Skin** - Classic WoW notched bronze frame styling for Blizzard's built-in Damage Meter.
- **Minimal Quest Tracker** - Lightweight 1-to-1 Quest Log tracker with Auto-Zone filtering and quest pinning.
