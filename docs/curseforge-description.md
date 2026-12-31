**Questie Zone Completion** adds progress bars to Questie's tracker and a **Quest Chain** tab beside your quest log. See how much of a zone you've finished, what unlocks next and where to pick up the next quest.

**Requires** [Questie](https://www.curseforge.com/wow/addons/questie) and [QuestieDB](https://www.curseforge.com/wow/addons/questiedb) for **World of Warcraft: Forever**.

### Follow a quest chain

Open the **windowed world map** and click the **book tab** beside the quest log, or type `/qzc chain`. Select a quest in your log or focus it in Questie's tracker to see the chain.

- See completed steps, prerequisites, objectives and rewards. Click an accepted quest to open its log entry and move the map to it. Click a future step to preview its known pickup location.
- Click a start or finish location to set a waypoint. Hover over an item to see its stats or hold **Shift** to compare gear.
- Open **Browse** to find quests in your zone. Type a quest or zone name to search everywhere. Use **Zones** and **Gear** to pick dungeons and rewards, or narrow the list with **Near level**, **Unfinished** and **Chains**.
- With Spoken installed, switch between **Quest Chain** and **Place Story** using the tabs on the outer edge of the open panel.

The browser uses your installed QuestieDB. Update QuestieDB and reload the UI to see new quests, corrections and translations. **Possible rewards** lists items whose reward rules are unknown. Some requirements and rewards may be incomplete. Supplemental data and chain logic are adapted from [QuestChain](https://www.curseforge.com/wow/addons/questchain) by Tom (ridasak). QuestChain and Spoken are optional.

### Read your progress

Each bar counts quests in Questie's zone list, including those outside your quest log. Supported dungeons and professions get their own bars too. **Overall progress** counts each quest once across all categories for your character.

- **Hover** over a bar to see how many quests are completed, in progress, available or missing requirements.
- **Click** a bar to open **Quests by Zone** in Questie's Journey window.

### How the percentage works

**Available quests** is the default. If you've completed 15 quests, have 22 in progress and can pick up 13 more, you're at **15 / 50 (30%)**. As more quests unlock, your percentage can go down.

**All eligible quests** also counts quests with unmet requirements. If 50 more quests require a higher level or a prerequisite, the same progress becomes **15 / 100 (15%)**.

Both modes exclude repeatable and unobtainable quests.

### Display and text size

Type `/qzc config` or open **Options → AddOns → Questie Zone Completion**. Settings are saved per character.

- Show all tracked categories or just your current zone. Hide completed bars or turn off overall progress.
- Choose **Above Questie** or **Separate window** to see your current zone even when you have no tracked quests there. Hold **Ctrl** and drag to reposition Questie or the separate window.
- Adjust the scale in any layout and the background opacity in **Separate window**.
- Counts and percentages follow the tracker's zone-name size by default. To resize the progress text independently, uncheck **Sync text size with tracker**, choose **Use custom size** and adjust **Text size** from 8 to 32 points.

### DaylightUI support

Enable the included **Questie Zone Completion (DaylightUI Plugin)**, then go to **DaylightUI → General → Plugins → Questie Zone Completion → Open**. The settings work with DaylightUI core alone. Enable its **Quests** module to use its tracker and type `/dui unlock` to reposition it.

With the **DaylightUI Journal** enabled, Quest Chain matches its colors and fonts. Right-click a quest in the Journal or tracker and choose **Show Quest Chain**. Turn the Journal off to return to parchment.

[Source and documentation](https://github.com/brandonhenness/QuestieZoneCompletion) · [Report an issue](https://github.com/brandonhenness/QuestieZoneCompletion/issues)
