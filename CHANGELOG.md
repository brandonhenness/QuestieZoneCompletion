# Changelog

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
