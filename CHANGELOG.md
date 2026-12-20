# Changelog

## Unreleased

- Open the full settings page from **DaylightUI → General → Plugins → Questie Zone Completion → Open**. It shares per-character preferences with WoW's AddOns menu and works without DaylightUI's Quests module.
- Add **Sync text size with tracker**, enabled by default. Progress numbers follow the live **zone-name** size in Questie or DaylightUI; the addon's header retains Questie's header size.
- Add a per-character **Text size** slider from 8 to 32 points, enabled when sync is off. Keep the saved manual size when toggling sync and apply it to this addon's text in every placement.
- Recommend changing Questie's zone-name size before disabling sync, with **Questie settings**, **Keep syncing** and **Use custom size** choices in a native warning dialog.
- Reserve space for larger counts so they clear progress bars and following quest rows; keep geometry changes deferred during combat or tracker interaction.
- Keep Overall progress inline when its heading and counts fit, including when toggling text-size sync without changing the effective size.
- Keep larger synced progress numbers visible using the same measured count rows and wrapping as manual text.

## 0.2.0-beta.15

Fixes gray progress bars after updating to Questie 12.19. Requires compatible **Questie** and **QuestieDB** builds for **World of Warcraft: Forever**.

- Restore zone, tracked-category and overall percentages with Questie 12.19's new Journey classifier. Keep support for the older category tree, confirmed character completions and both quest-count modes.
- Restore clicking progress bars and `/qzc open` with Questie's new Journey window.
- Preserve saved preferences and the existing Questie and optional DaylightUI layouts.

Validation: **296 Lua cases and 24 release-tool cases passed**, plus Lua 5.1 syntax checks for 20 project/test files, package validation and **12 checks against the installed Questie 12.19.1 classifier**. The user confirmed the patch fixed the reported issue in-game. This remains a **beta**: wider client and DaylightUI verification are still pending.

## 0.2.0-beta.14

Adds optional DaylightUI support, restores category bars with Questie 12.18, and refreshes the separate display. Requires compatible **Questie** and **QuestieDB** builds for **World of Warcraft: Forever**.

- Add **Questie Zone Completion (DaylightUI Plugin)** as an optional companion. Install both included addon folders to use it; it loads automatically with DaylightUI and its Quests module. The main addon continues to work without DaylightUI.
- Show full eligible Questie group counts beneath existing DaylightUI zone/category headings, with optional Overall progress under its Quests header. Above DaylightUI shows current-zone and overall summaries. Display labels follow the selected tracker; use `/dui unlock` to move DaylightUI.
- Make **Scale** resize companion text and bars inside and above DaylightUI while keeping native headings and tracker width unchanged. Reserve space for scaled content and defer geometry changes during combat or zone dragging.
- Restore native category bars after Questie 12.18 split zone sorting from quest sorting. Keep compatibility with the older 12.16 grouping path.
- Rebuild **Separate window** as a compact card with consistent padding, a gold settings/collapse header, matching zone/overall blocks and slim bars. It has its own width, sizes only visible content and collapses to the padded header.
- Show **Background opacity** only for Separate window. Its charcoal fill and muted border follow the saved value independently of Questie's background/fader; zero hides both surfaces. Attached displays retain the active tracker's styling.
- Preserve saved display preferences, scale, opacity and position without a reset or migration. Upstream addon files and settings are not changed.

Validation: **285 Lua cases and 24 release-tool cases passed**, plus Lua 5.1 syntax checks for 19 project/test files, package validation, **9 DaylightUI layout checks and 11 Questie 12.18 sorting checks** against upstream source. A user has confirmed the separate display works locally. This remains a **beta**: DaylightUI in-game verification and the wider client compatibility matrix are still pending.

## 0.2.0-beta.10

Quest progress now integrates directly into Questie's tracker, with compact bars beneath its existing tracked headings. Requires compatible **Questie** and **QuestieDB** builds for **World of Warcraft: Forever**.

- Show progress for tracked zone, dungeon and profession categories, including Cooking. Counts cover each full eligible known Questie group, rather than only quests in the quest log. Inside Questie never adds an untracked current-zone heading.
- Add an optional **Overall progress** summary across all known Questie categories for the current character, counting each quest once. Calculation runs in small batches to keep the UI responsive.
- Use one **Quest count** choice for every bar: **Available quests**, or **All eligible quests** including unmet requirements. Repeatable, unobtainable and unconfirmed alternative quests are excluded; incomplete data shows no exact percentage.
- Simplify settings with **Inside Questie**, **Above Questie** and **Separate window** display choices. Place **Show overall progress** directly below **Show progress**. Above Questie and Separate window retain current-zone progress.
- Enable **All tracked categories** and overall progress by default. A one-time upgrade moves attached displays inside Questie while preserving separate-window positions and valid count, scale, opacity and visibility preferences. Later choices persist across reloads.
- Match Questie's fonts, colors, visibility and collapse behavior. Align every bar to the tracker's current width and respect native height limits and scrolling.
- Fix resize bouncing by leaving movement, resizing and right-click reset under Questie's control until the gesture settles. Attached displays stay hidden while Questie loads instead of flashing at the standalone position.
- Stop repeated settings checkbox sounds and unnecessary refreshes when values have not changed.

Validation: **221 Lua cases and 16 release-tool cases passed**, with Lua 5.1 syntax checks for all 17 project/test files and package validation. This remains a **beta** pending the wider in-game compatibility matrix. Counts reflect Questie's known data and available character history; see the [testing notes](https://github.com/brandonhenness/QuestieZoneCompletion/blob/v0.2.0-beta.10/docs/testing.md).

## 0.2.0-beta.5

Initial public beta for **World of Warcraft: Forever**. Requires compatible **Questie** and **QuestieDB** installations.

- Show current-zone counts, completion percentage and a segmented progress bar using Questie's zone groups and eligibility rules.
- Separate confirmed completions, in-progress quests, available quests and missing requirements without double counting. Exclude repeatable and unobtainable quests; count breadcrumb/hidden overlays once.
- Default to **Available quests** progress attached above Questie's tracker, with **Total zone** progress and independent placement available in settings.
- Match Questie's tracker fonts, colors, width and background preferences. Ctrl-drag moves the attached group through Questie's own movement and position-saving handlers.
- Open native AddOns settings from the question mark, minimize from the header, and open Journey's **Quests by Zone** tab from the progress area.
- Save display preferences per character, keep narrow count text on one line, and show the legend in a concise hover tooltip.
- Add Lua behavior tests, strict manifest/ZIP validation, reproducible packaging and tag-driven GitHub/CurseForge publishing with upload receipts for safe reruns.

Validation: **86 Lua checks and 16 release-tool checks passed locally**. Initial operation in Forever has been reported successful. The full manual compatibility matrix remains outstanding. Database omissions, incomplete server history and unconfirmed exclusive alternatives remain documented limitations.
