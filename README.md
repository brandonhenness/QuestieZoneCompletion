# Questie Zone Completion

**See your zone's quest progress without navigating Questie's Journey menu.**

A compact companion addon for **World of Warcraft: Forever**, using Questie's existing zone groups and eligibility rules.

**Status:** Beta for WoW Forever. [GitHub release: v0.2.0-beta.15](https://github.com/brandonhenness/QuestieZoneCompletion/releases/tag/v0.2.0-beta.15) · [CurseForge project](https://www.curseforge.com/wow/addons/questie-zone-completion).

This beta restores percentages and colored bars after Questie 12.19's Journey rewrite, including opening Journey from a progress bar. It retains older Questie support, optional DaylightUI integration, the compact Separate window and saved preferences. The user confirmed the gray-bar issue is fixed in-game; wider client and DaylightUI checks remain open. See the [testing notes](docs/testing.md).

The **DaylightUI settings page**, tracker text-size sync and independent text-size slider are available in the development build. They are not included in the published beta.15 package.

## Features

- Current-zone counts, percentage and separate completed, in-progress, available and missing-requirement segments.
- Automatic updates when zones, quests or eligibility change, with selectable **Available quests** and **All eligible quests** counts.
- A slim progress bar beneath Questie's matching zone heading, using its existing tracker style.
- Progress for all tracked zone, dungeon and profession categories that map to verified Questie groups, with a current-zone-only option.
- Overall progress across unique eligible known Questie quests for the current character, enabled by default.
- Optional above-tracker or independent placement; attached displays wait for Questie's tracker before appearing.
- Direct access to Journey's **Quests by Zone** tab, plus a settings button and collapsible header in the separate display.
- Per-character controls for text size, placement, scale, opacity, visibility and hide-when-complete in Blizzard's **Options > AddOns** menu.

## Requirements and installation

Requires **Forever interface `16001`**, [Questie](https://www.curseforge.com/wow/addons/questie), and [QuestieDB](https://www.curseforge.com/wow/addons/questiedb) supporting contract 4. Install compatible Forever builds of both dependencies separately. See [integration details](docs/questie-integration.md) for inspected versions and internal interface requirements.

1. Install compatible Forever builds of both dependencies.
2. Download the ZIP from the [GitHub beta release](https://github.com/brandonhenness/QuestieZoneCompletion/releases/tag/v0.2.0-beta.15) or the CurseForge project when its file is available. CurseForge uploads can require processing before distribution.
3. Extract the addon folders into `_forever_/Interface/AddOns/`. The main manifest belongs at `QuestieZoneCompletion/QuestieZoneCompletion.toc`; keep the sibling `QuestieZoneCompletion_DaylightUI` folder too if using DaylightUI.
4. Restart the client and enable the addon at character selection.

### Optional DaylightUI companion

If you use [DaylightUI](https://github.com/dayightt/DaylightUI), install both addon folders and enable **Questie Zone Completion (DaylightUI Plugin)** in the AddOns list. DaylightUI is optional.

In the development build, open **DaylightUI → General → Plugins → Questie Zone Completion → Open**. This page and `/qzc config` share the same per-character settings. The page works with DaylightUI core alone, even when you use Questie's tracker. Enable DaylightUI's **Quests** module to use its tracker.

When DaylightUI's own tracker is selected, **Display** reads **Inside DaylightUI** or **Above DaylightUI**. Inside adds bars only to existing, reliably mapped zone/category headings, plus optional Overall progress beneath the existing Quests header. Hiding zone names does not create replacement headings, and an empty tracker with its Quests header omitted has no overall bar. Above shows the current-zone and optional overall summaries above DaylightUI; Separate window keeps its existing behavior. Selecting Questie's tracker in DaylightUI returns attached progress to Questie; accept DaylightUI's reload prompt when requested so Questie can initialize its tracker.

Counts still use Questie's full eligible groups and the shared Quest count setting, rather than only DaylightUI's displayed quests. Move the DaylightUI tracker with **`/dui unlock`**. Existing per-character display choices are retained without a new settings migration. See the [DaylightUI integration contract](docs/questie-integration.md#optional-daylightui-companion) and pending [client checks](docs/testing.md#daylightui-development-status).

With **Sync text size with tracker** enabled, DaylightUI progress follows its native typography. Turn sync off to use this addon's **Text size** slider. **Scale** changes companion text and bar thickness inside or above DaylightUI while keeping the bars within the tracker's width. Native headings and tracker size are unchanged; extra space is reserved for the progress. Geometry changes wait until combat or a native zone drag ends.

## Usage

The addon defaults to **Display: Inside Questie**, **Progress bars: All tracked categories**, **Quest count: Available quests**, and **Show overall progress** enabled. Compact counts and bars appear beneath Questie's matching native headings, with no second **Zone Completion** header. They follow Questie's visibility and collapse controls. Hold **Ctrl** and drag to reposition the group.

**Sync text size with tracker** is enabled by default. Counts, percentages and zone/Overall titles follow Questie's **Font Size for Zone Names**; this addon's header follows its header size. When DaylightUI's tracker is active, progress follows DaylightUI's zone-name size instead. Changes apply automatically.

To choose an independent size, open `/qzc config` and turn sync off. A warning recommends changing the tracker setting instead: **Questie settings** opens Questie's Tracker options while keeping sync on, **Keep syncing** cancels, and **Use custom size** unlocks the **8–32 point Text size** slider. Your manual choice is preserved when sync is re-enabled.

Counts stay beside the heading when they fit and use their own row when needed, for both synced and manual sizes. Wrapped numbers receive enough space above the progress bar, including at larger sizes and in narrow trackers. Attached font and layout changes wait until combat or tracker dragging/resizing ends.

Resize with Questie's own handle, including its right-click reset. Progress layout waits until the move or resize settles, then fits every bar to the tracker's current content width. Questie keeps control of its manual size and position settings.

The settings update applies these bar defaults once to existing characters. A previously separate display keeps its saved placement, position, scale and opacity. A display attached above Questie moves inside its tracker. Valid quest-count, visibility and hide-complete preferences are preserved. Choices made after this migration persist across reloads, including separate or above-Questie placement, current-zone-only bars and hiding overall progress.

**Progress bars** chooses **All tracked categories** or **Current zone**. Inside Questie adds progress only to existing tracked native headings. The all-categories choice includes supported dungeon and profession headings such as **Cooking**; `/qzc sections all` selects it. Each count covers that full known group, including quests outside the quest log. Cooking counts quests in Questie's Cooking category, rather than profession skill points. Current zone narrows these existing headings to the player's zone; it adds nothing when that zone has no tracked heading. Unknown, ambiguous or generic sort headings receive no zone bar.

Questie 12.18 separates the order of zone/category groups from the order of quests within them. Category bars follow the active zone grouping with any quest order; choosing no zone grouping leaves no category headings to extend. The compatibility fix requires no reset of this addon's preferences or edits to Questie's saved settings.

Traveling to **Orgrimmar** with only Cooking and Barrens quests tracked does not add Orgrimmar progress inside Questie. The optional overall summary can still appear. Turning overall progress off leaves only eligible bars under the existing tracked headings, with no extra summary space.

**Show overall progress** controls an additional summary across all known Journey categories and works in every display placement. Use `/qzc overall off` to hide it. Each quest ID counts once even if it appears in several groups. **Quest count** applies the same Available/All eligible choice to current-zone, category and overall bars. Overall progress excludes repeatables, unobtainable quests and unconfirmed exclusive alternatives; it measures the current character's known eligible quests, not achievement completion or guaranteed world coverage.

Overall data is calculated in bounded batches and refreshed when quest or eligibility state changes. A waiting or incomplete state shows no precise percentage. Changes to eligibility, exclusive branches or Questie's data can change the denominator and percentage.

**Display** is one choice: **Inside Questie**, **Above Questie**, or **Separate window**. Separate window uses its saved independent position; it and Above Questie show current-zone progress even without a tracked zone heading. The slash equivalents are `/qzc placement embedded`, `/qzc placement above`, and `/qzc attach off`; use `/qzc attach on` to reattach. Inside Questie and Above Questie stay hidden until a usable Questie tracker frame is available, then attach automatically. They remain hidden if that tracker is unavailable; choose Separate window for an independent display. An attached display never flashes at the saved standalone position while Questie loads.

**Separate window** uses a 280-wide card at ordinary font sizes, independent of Questie's tracker width. Its gold header contains the settings icon and collapse action; each visible progress block has a title, count/percentage row and slim bar with consistent padding. Overall progress uses the same layout when enabled. Collapse keeps only the padded header, and hidden/completed blocks leave no extra space. Your saved scale, opacity and position are retained.

An available but hidden/minimized Questie tracker keeps its attached progress hidden too. Incompatible embedded geometry can place an enabled overall summary above an available tracker, but does not invent a zone summary. A missing tracked heading does not change placement. Overall counting can still show a calculating state after Questie is ready, within the selected display.

Use `/qzc config` to open settings. Above-tracker and independent placement retain the **question mark** settings button and **Zone Completion** title; click that title to minimize/expand the separate display. Click the progress bar to open Journey's **Quests by Zone** tab. Navigation and movement respect combat restrictions; the selected Journey category/zone is preserved.

Hover for the color legend and counts. Narrow displays omit the word “completed” first; larger numeric counts can wrap within their reserved row. Attached progress follows the active tracker's background and fading. **Background opacity** appears only for **Separate window** and controls its charcoal background and muted border, even when Questie's background is disabled or faded out. Zero hides both card surfaces; switching placement preserves the saved opacity.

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
| `/qzc opacity 0–1` | Set the saved Separate window background opacity |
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

Embedding uses Questie's internal tracker layout rather than a stable public extension API. Questie updates can require compatibility fixes. The optional DaylightUI companion also depends on checked tracker internals; its public plugin hooks do not make those internals stable. Both upstream addons remain separate, and their files and quest data are not edited. Wider DaylightUI, combat and profile-transition verification remains open in the manual test matrix.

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

[GNU GPL v3](LICENSE), including the independently written optional companion. Questie, QuestieDB and DaylightUI remain separate projects with their own licenses and are not modified or redistributed. The companion includes no DaylightUI code, art or media; DaylightUI's [license](https://github.com/dayightt/DaylightUI/blob/56692985dd8c22f4e4fcbff29830f45384f72de5/LICENSE) permits free plugins and requires the **(DaylightUI Plugin)** title suffix.
