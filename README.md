# Questie Zone Completion

**Track zone completion and find the next quest in a chain.**

Questie Zone Completion adds progress bars to your quest tracker and a **Quest Chain** tab to the world map in **World of Warcraft: Forever**. See how much of a zone you've finished, which quests unlock the next step and where to pick it up.

**WoW Forever beta** · [GitHub release v0.2.1-beta](https://github.com/brandonhenness/QuestieZoneCompletion/releases/tag/v0.2.1-beta) · [CurseForge project](https://www.curseforge.com/wow/addons/questie-zone-completion)

**New in 0.2.1-beta** — Quest Chain and Browse now use your installed QuestieDB. Update QuestieDB and reload the UI to see new quests, corrections and translations. Open the book tab on the windowed world map or type `/qzc chain`. [Quest Chain guide](#using-quest-chain) · [Testing notes](docs/testing.md)

## Features

- **Quest Chain** shows completed steps, prerequisites, objectives, rewards and pickup locations. It shares the map edge with Spoken's **Place Story** and matches DaylightUI when its Journal is enabled. The separate QuestChain addon is optional.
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
2. Download the ZIP from the [GitHub beta release](https://github.com/brandonhenness/QuestieZoneCompletion/releases/tag/v0.2.1-beta) or [CurseForge Files](https://www.curseforge.com/wow/addons/questie-zone-completion/files/all).
3. Extract the addon folders into `_forever_/Interface/AddOns/`. The main manifest belongs at `QuestieZoneCompletion/QuestieZoneCompletion.toc`; keep the sibling `QuestieZoneCompletion_DaylightUI` folder too if using DaylightUI.
4. Restart the client and enable the addon at character selection.

### Optional DaylightUI companion

If you use [DaylightUI](https://github.com/dayightt/DaylightUI), install both addon folders and enable **Questie Zone Completion (DaylightUI Plugin)** in the AddOns list. DaylightUI is optional.

Open **DaylightUI → General → Plugins → Questie Zone Completion → Open**. This page and `/qzc config` share the same per-character settings. The page works with DaylightUI core alone, even when you use Questie's tracker. Enable DaylightUI's **Quests** module to use its tracker.

With **DaylightUI's Journal** enabled, Quest Chain uses DaylightUI's window, fonts, colors, search box and buttons. It follows the Journal's opacity. Turn the Journal off to return to parchment. Your current quest, expanded details, search and Back history carry over when you switch. You can use the Journal with either tracker.

Click a quest in the Journal to update an open chain, or right-click a quest in DaylightUI's Journal or tracker and choose **Show Quest Chain** to open it directly. The action is available for quests with chain data while the tab is enabled. Under **Quest chains** in the plugin settings, you can turn the tab and step counts on or off independently. When a count won't fit beside a title, hover the quest to see it.

When DaylightUI's own tracker is selected, **Display** reads **Inside DaylightUI** or **Above DaylightUI**. Inside adds bars only to existing, reliably mapped zone/category headings, plus optional Overall progress beneath the existing Quests header. Hiding zone names does not create replacement headings, and an empty tracker with its Quests header omitted has no overall bar. Above shows the current-zone and optional overall summaries above DaylightUI; Separate window keeps its existing behavior. Selecting Questie's tracker in DaylightUI returns attached progress to Questie; accept DaylightUI's reload prompt when requested so Questie can initialize its tracker.

Counts still use Questie's full eligible groups and the shared Quest count setting, rather than only DaylightUI's displayed quests. Move the DaylightUI tracker with **`/dui unlock`**. Existing per-character display choices are retained without a new settings migration. See the [DaylightUI integration contract](docs/questie-integration.md#optional-daylightui-companion) and pending [client checks](docs/testing.md#daylightui-development-status).

With **Sync text size with tracker** enabled, DaylightUI progress follows its native typography. Turn sync off to use this addon's **Text size** slider. **Scale** changes companion text and bar thickness inside or above DaylightUI while keeping the bars within the tracker's width. Native headings and tracker size are unchanged; extra space is reserved for the progress. Geometry changes wait until combat or a native zone drag ends.

## Using Quest Chain

Open the **windowed world map** and click the **book tab** on its right edge, or type `/qzc chain`. Focus a quest in the Questie tracker or click one in the quest log. Quest Chain follows the most recent choice, even if you made it while the panel was closed. With no selection, choose a quest from **My quests** or click **Browse**.

When you open **Quest Chain** or Spoken's **Place Story**, its tab disappears. The other tabs move to the far right of the open panel. Click any of them to switch, or click the red **X** to return the tabs to the quest log. If the screen edge leaves too little space, the tabs can sit below or above the panel. The chain panel follows the map's position, height, scale and fade. Maximizing the map temporarily hides the panel and tabs.

The toolbar below the window title matches the quest log. Click **?** on the right for a scrollable guide. Click it again or use **Back** on the left to return to the same step or search. **Back** on a directly opened quest takes you to **My quests**. It stays visible and dims at the start of the list. The icon beside **?** opens **Browse**. While browsing, that icon takes you back to **My log**. When choosing zones or gear, it becomes a check mark that applies your choices.

- Green checks mark completed steps. Question marks show quests in your log and turn gold when ready to turn in. Gold exclamation marks indicate possible pickups. Hover a gray one to see the prerequisites. Expand optional lead-ins to see how a chain started.
- Click an accepted quest in Quest Chain, **My quests** or **Browse** to open it in Blizzard's log or DaylightUI's Journal and move the map to the quest. The chain stays open. You can also click the title at the top of the chain. Quests you haven't accepted have no log entry. Clicking one previews its details and briefly marks its known pickup location on the map without changing your waypoint.
- Expand a step to see its status under the quest name. Live objectives, instructions, requirements, locations and rewards have separate sections when available. Click a location to set a waypoint. TomTom is optional. Click a follow-up to open its chain and use **Back** to return. During combat and in Blizzard's controller UI, use the log directly for map navigation.
- Hover an item to see its tooltip, hold **Shift** to compare gear, or **Shift-click** a quest or reward to link it in chat. Class picks are leveling suggestions. The summary estimates remaining XP and money from known rewards.
- **Browse** starts in your zone. When all pickups match the zone in the heading, each quest fits on one row. A fraction shows how many steps you've completed. Type a quest or zone name to search everywhere. Click **Zones** or **Gear** in the toolbar to choose areas, dungeons or gear rarities. Zone counts estimate pickups that still give experience.
- Click a checkbox or its label to toggle **Near level**, **Unfinished** or **Chains**. These three filters and the gear selection persist per character. Click quest or dungeon pins while the panel is open to inspect them.

You can disable the separate **QuestChain** addon. If enabled, it still manages its labels in Blizzard's log. Questie Zone Completion supplies the DaylightUI Journal labels, hides QuestChain's default map panel while the new tab is enabled and leaves manually moved windows alone. Use `/qzc chain off` to return to the original panel. Spoken and QuestChain are optional.

Quest Chain reads your installed QuestieDB after Questie finishes loading. Update QuestieDB and reload the UI to pick up new quests, corrections and translations. The first time you open the panel after login, you may briefly see a loading message. Completion flags and log progress still come from your character.

The addon supplements missing XP, money, reward choices, gear stats and some optional introductions. **Possible rewards** lists items QuestieDB links to a quest without specifying how they're awarded. Reward totals and gear suggestions can be incomplete.

## Usage

The addon defaults to **Display: Inside Questie**, **Progress bars: All tracked categories**, **Quest count: Available quests**, and **Show overall progress** enabled. Compact counts and bars appear beneath Questie's matching native headings, with no second **Zone Completion** header. They follow Questie's visibility and collapse controls. Hold **Ctrl** and drag to reposition the group.

**Sync text size with tracker** is enabled by default. To resize Questie's zone names and progress numbers together, change **Questie → Tracker → Font Size for Zone Names**. The addon header follows Questie's header size. DaylightUI's tracker uses its own zone-name size.

To resize just the progress text, type `/qzc config`, uncheck **Sync text size with tracker**, choose **Use custom size** and adjust the **Text size** slider (8–32 points). Your character remembers that size even if you turn sync back on. Choosing **Questie settings** opens Questie's Tracker options and keeps sync on.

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
| `/qzc chain` | Open or close the chain panel |
| `/qzc chain on` / `off` | Enable or disable the map tab |
| `/qzc tags on` / `off` | Show or hide step numbers in the quest log when Questie Zone Completion manages them |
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

CI checks Lua syntax and behavior, manifest safety and ZIP contents. Only version tags can publish. Beta tags use `vMAJOR.MINOR.PATCH-beta`. Increment the patch for compatible fixes, the minor version for new features and the major version for breaking changes. GitHub and CurseForge receive the same validated ZIP. See the [release checklist](docs/releasing.md).

Report issues at [GitHub Issues](https://github.com/brandonhenness/QuestieZoneCompletion/issues), including client/addon versions, zone, progress basis and reproducible steps. Contributions are welcome.

## License

The chain modules adapt logic and supplemental data from [QuestChain 1.0.7](https://www.curseforge.com/wow/addons/questchain) by Tom (ridasak), GPL-3.0. Questie and QuestieDB supply the quest catalog at runtime. The supplemental data credits Completao!! Forever by BakalaoStudios / LechuckThePirate and Blizzard's quest and item data. Spoken provides optional UI helpers at runtime. No Spoken files or textures are bundled.

[GNU GPL v3](LICENSE), including the independently written optional companion. Questie, QuestieDB and DaylightUI remain separate projects with their own licenses and are not modified or redistributed. The companion includes no DaylightUI code, art or media; DaylightUI's [license](https://github.com/dayightt/DaylightUI/blob/56692985dd8c22f4e4fcbff29830f45384f72de5/LICENSE) permits free plugins and requires the **(DaylightUI Plugin)** title suffix.
