# Questie Zone Completion

**See your zone's quest progress without navigating Questie's Journey menu.**

A compact companion addon for **World of Warcraft: Forever**, using Questie's existing zone groups and eligibility rules.

**Status:** Beta for WoW Forever. [GitHub release: v0.2.0-beta.10](https://github.com/brandonhenness/QuestieZoneCompletion/releases/tag/v0.2.0-beta.10) · [CurseForge project](https://www.curseforge.com/wow/addons/questie-zone-completion).

This beta adds progress inside Questie's tracked categories, optional overall character progress and simpler settings. Wider in-game compatibility checks remain open; see the [testing notes](docs/testing.md).

## Features

- Current-zone counts, percentage and separate completed, in-progress, available and missing-requirement segments.
- Automatic updates when zones, quests or eligibility change, with selectable **Available quests** and **All eligible quests** counts.
- A slim progress bar beneath Questie's matching zone heading, using its existing tracker style.
- Progress for all tracked zone, dungeon and profession categories that map to verified Questie groups, with a current-zone-only option.
- Overall progress across unique eligible known Questie quests for the current character, enabled by default.
- Optional above-tracker or independent placement; attached displays wait for Questie's tracker before appearing.
- Direct access to Journey's **Quests by Zone** tab, plus a settings button and collapsible header in the separate display.
- Per-character controls for placement, scale, opacity, visibility and hide-when-complete in Blizzard's **Options > AddOns** menu.

## Requirements and installation

Requires **Forever interface `16001`**, [Questie](https://www.curseforge.com/wow/addons/questie), and [QuestieDB](https://www.curseforge.com/wow/addons/questiedb) supporting contract 4. Install compatible Forever builds of both dependencies separately. See [integration details](docs/questie-integration.md) for inspected versions and internal interface requirements.

1. Install compatible Forever builds of both dependencies.
2. Download the ZIP from the [GitHub beta release](https://github.com/brandonhenness/QuestieZoneCompletion/releases/tag/v0.2.0-beta.10) or the CurseForge project when its file is available. CurseForge uploads can require processing before distribution.
3. Extract so the manifest is at `_forever_/Interface/AddOns/QuestieZoneCompletion/QuestieZoneCompletion.toc`.
4. Restart the client and enable the addon at character selection.

## Usage

The addon defaults to **Display: Inside Questie**, **Progress bars: All tracked categories**, **Quest count: Available quests**, and **Show overall progress** enabled. Compact counts and bars appear beneath Questie's matching native headings, with no second **Zone Completion** header. They follow Questie's visibility and collapse controls. Hold **Ctrl** and drag to reposition the group.

Resize with Questie's own handle, including its right-click reset. Progress layout waits until the move or resize settles, then fits every bar to the tracker's current content width. Questie keeps control of its manual size and position settings.

The settings update applies these bar defaults once to existing characters. A previously separate display keeps its saved placement, position, scale and opacity. A display attached above Questie moves inside its tracker. Valid quest-count, visibility and hide-complete preferences are preserved. Choices made after this migration persist across reloads, including separate or above-Questie placement, current-zone-only bars and hiding overall progress.

**Progress bars** chooses **All tracked categories** or **Current zone**. Inside Questie adds progress only to existing tracked native headings. The all-categories choice includes supported dungeon and profession headings such as **Cooking**; `/qzc sections all` selects it. Each count covers that full known group, including quests outside the quest log. Cooking counts quests in Questie's Cooking category, rather than profession skill points. Current zone narrows these existing headings to the player's zone; it adds nothing when that zone has no tracked heading. Unknown, ambiguous or generic sort headings receive no zone bar.

Traveling to **Orgrimmar** with only Cooking and Barrens quests tracked does not add Orgrimmar progress inside Questie. The optional overall summary can still appear. Turning overall progress off leaves only eligible bars under the existing tracked headings, with no extra summary space.

**Show overall progress** controls an additional summary across all known Journey categories and works in every display placement. Use `/qzc overall off` to hide it. Each quest ID counts once even if it appears in several groups. **Quest count** applies the same Available/All eligible choice to current-zone, category and overall bars. Overall progress excludes repeatables, unobtainable quests and unconfirmed exclusive alternatives; it measures the current character's known eligible quests, not achievement completion or guaranteed world coverage.

Overall data is calculated in bounded batches and refreshed when quest or eligibility state changes. A waiting or incomplete state shows no precise percentage. Changes to eligibility, exclusive branches or Questie's data can change the denominator and percentage.

**Display** is one choice: **Inside Questie**, **Above Questie**, or **Separate window**. Separate window uses its saved independent position; it and Above Questie show current-zone progress even without a tracked zone heading. The slash equivalents are `/qzc placement embedded`, `/qzc placement above`, and `/qzc attach off`; use `/qzc attach on` to reattach. Inside Questie and Above Questie stay hidden until a usable Questie tracker frame is available, then attach automatically. They remain hidden if that tracker is unavailable; choose Separate window for an independent display. An attached display never flashes at the saved standalone position while Questie loads.

An available but hidden/minimized Questie tracker keeps its attached progress hidden too. Incompatible embedded geometry can place an enabled overall summary above an available tracker, but does not invent a zone summary. A missing tracked heading does not change placement. Overall counting can still show a calculating state after Questie is ready, within the selected display.

Use `/qzc config` to open settings. Above-tracker and independent placement retain the **question mark** settings button and **Zone Completion** title; click that title to minimize/expand the separate display. Click the progress bar to open Journey's **Quests by Zone** tab. Navigation and movement respect combat restrictions; the selected Journey category/zone is preserved.

Hover for the color legend and counts. Narrow trackers omit the word “completed” to keep the count on one line. Embedded progress shares Questie's tracker background. In above-tracker or independent placement, background opacity applies when Questie's tracker background is enabled.

| Quest count | Denominator | Behavior |
| --- | --- | --- |
| **Available quests** (default) | Completed + in progress + available | Can reach 100% before higher-level or other requirements are met; unlocking more quests can lower the percentage. |
| **All eligible quests** | Completed + in progress + available + missing requirements | Includes eligible quests with unmet requirements; unlocking requirements transfers quests between segments. |

Only confirmed completions contribute to the percentage. Questie's **Available** category already includes in-progress quests; they are split into separate segments without being counted twice. Reset restores Inside Questie, All tracked categories, Available quests and overall progress on. **Hide completed bars** evaluates each bar against the selected quest count.

| Command | Action |
| --- | --- |
| `/qzc` | Toggle visibility |
| `/qzc show` / `hide` | Show or hide the widget |
| `/qzc config` | Open Blizzard's AddOns settings category |
| `/qzc scale 0.6–1.8` | Set scale, e.g. `/qzc scale 1.2` |
| `/qzc opacity 0–1` | Set background opacity |
| `/qzc mode total` / `available` | Select All eligible or Available quests for every bar |
| `/qzc attach on` / `off` | Attach to Questie's tracker or use standalone positioning |
| `/qzc placement embedded` / `above` | Choose inside-tracker or original above-tracker placement |
| `/qzc sections current` / `all` | Show current-zone or all eligible visible-section progress inside the tracker |
| `/qzc overall on` / `off` | Show or hide overall known-quest progress for this character |
| `/qzc complete on` / `off` | Hide or show fully completed lists in the selected mode |
| `/qzc refresh` / `open` | Refresh progress or open Journey |
| `/qzc reset` | Restore display defaults |

Display preferences are stored per character in **`QuestieZoneCompletionDB`** (`SavedVariablesPerCharacter`), including minimized state and standalone position. No completion history or account-wide settings are stored. Reset affects this addon's preferences only.

## Count scope and limitations

Counts use unique, non-repeatable quests in Journey's eligible groups. Available mode excludes unmet requirements; both modes exclude unobtainable quests and repeatable/daily/weekly/monthly quests. Breadcrumb and hidden overlays count once. Completed quests require the game's **character** completion flag; in-progress quests come from the character's quest log.

Journey credits some exclusive alternatives as completed. This addon excludes unconfirmed alternatives, so its counts can differ intentionally. Zone membership follows Journey's assignments rather than every quest physically touching the area. Database omissions and incomplete server history remain upstream limitations. Missing or incompatible data shows an incomplete/unavailable state.

Both dependencies are required for progress; optional TOC load ordering lets the addon report a missing dependency. Reload after database updates. Current-zone automatic selection inside Journey is not supported. See [integration details](docs/questie-integration.md) and the [manual test matrix](docs/testing.md).

Embedding uses Questie's internal tracker layout rather than a stable public extension API. Questie updates can require compatibility fixes. The companion addon remains separate: Questie files and quest data are not edited. The latest startup screenshot shows the preceding build's unwanted standalone loading display. The startup-display correction still requires in-game verification.

## Development and releases

Requires Python 3.10+ and Lua 5.1; CI uses Python 3.14. From the repository root:

```sh
lua tests/run.lua
python -m unittest discover -s tests -p 'test_*.py' -v
python tools/package.py --output dist/QuestieZoneCompletion-dev-forever.zip
```

CI checks Lua syntax/behavior, manifest safety and ZIP contents. Only version tags can publish, after validation and explicit repository setup. GitHub and CurseForge receive the same validated ZIP; upload receipts protect reruns. See [release setup and checklist](docs/releasing.md).

Report issues at [GitHub Issues](https://github.com/brandonhenness/QuestieZoneCompletion/issues), including client/addon versions, zone, progress basis and reproducible steps. Contributions are welcome.

## License

[GNU GPL v3](LICENSE). Questie and QuestieDB remain separate projects with their own licenses and are not modified or redistributed.
