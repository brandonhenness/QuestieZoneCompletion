# Validation and manual test matrix

## Automated checks

Run from the repository root with Lua 5.1 and Python 3.10+:

```sh
lua tests/run.lua
python -m unittest discover -s tests -p 'test_*.py' -v
python tools/package.py --output dist/QuestieZoneCompletion-dev-forever.zip
```

CI additionally compiles every project Lua file with `luac5.1 -p`. The Lua harness
uses isolated WoW/Questie fixtures; it tests real project modules, not a game client.
Python tests use temporary packages and fake API transports and never publish.

Previous runtime-embedding development results on **2026-11-29**: **115 Lua cases and 16 Python cases
passed**. Lua 5.1 syntax validation passed for all 13 project/test Lua files.
The runtime embedding suite covers interior spacing, top/bottom/headerless
anchors, native height limits, unchanged scroll content, relative scaling,
minimize/re-expand, empty trackers, combat deferral, fallback and restoration
after partial frame-operation failures. A combined UI/integration fixture also
checks parent visibility and cleanup. These are fixture results, not client tests.

That runtime-embedding package at `dist/QuestieZoneCompletion-dev-forever.zip` passed
manifest and byte-for-byte ZIP validation. It contains eight runtime/license
files under `QuestieZoneCompletion/`, including `TrackerIntegration.lua`.
SHA-256: `e6fa2c574cc18f77f140d304f3c028c9c688dba5000d400da72c5927dd9a6509`.
At the user's request, this package was installed locally for testing on
2026-11-29. No release was published.

The native-section redesign passed **152 Lua cases and 16 Python cases** on
2026-11-29. Lua 5.1 syntax checks passed for all 15 project/test Lua files, and
the nine-file development ZIP passed manifest/content validation. It adds
`SectionIntegration.lua` for native-header progress, with signed profession
groups, full-group counting, pooled-row cleanup, native scrolling, compact
fallback coexistence and fractional geometry checks.
SHA-256: `1973cbabaaafbb77d1fb2bca44a491532d2252bca70a2e806b809dd8b9e8684f`.
The prior eight installed files were backed up in
`.research/install-backups/before-runtime-embedding-20261130T004549666044Z/`;
all nine replacement files were verified byte-for-byte against this package.
SavedVariables and dependency files were not edited. The client was not
restarted or operated by the agent; visual verification remains pending.

The optional overall-character summary passed **191 Lua cases and 16 Python
cases** on 2026-11-29. Lua 5.1 syntax checks passed for all 17 project/test Lua
files. Its asynchronous union/classification path uses fixed-total semantics
and schema-6 preferences, with explicit cancellation and stale-result checks.
The ten-file development package passed manifest and byte-for-byte ZIP validation.
SHA-256: `8ad7b2fc677f3a0b29927bedb55d96bbb9a57146f4e64381bb6bfb21178a3ac4`.
The prior nine installed files were backed up in
`.research/install-backups/before-runtime-embedding-20261130T044915363232Z/`;
all ten replacement files were verified byte-for-byte against this package.
SavedVariables and dependency files were not edited. The game was not restarted
or operated by the agent. Overall counts, visual layout and performance still
require client verification; no release was published.

The unreleased `0.2.0-beta.6` update adds schema-7 default migration, one Display
control, a shared Quest count choice and changed-value-only native settings
synchronization. Attached older displays move inside Questie once; separate
windows keep their placement and position. All tracked categories and overall
progress are enabled once for upgrades, and later choices persist. This build's
validation on 2026-11-29 passed **202 Lua cases and 16 Python cases**, plus Lua 5.1
syntax checks for all 17 project/test files. Regression fixtures reproduce
Blizzard's sound-on-checkbox-notification behavior: unchanged or layout-only
refreshes make no notifications, and native changes make no duplicate updates.
Mode-change tests cancel stale overall results and calculate the selected basis;
UI fixtures verify native fonts, colors and physical alignment at custom scales.

The ten-file beta.6 package passed manifest and byte-for-byte ZIP validation.
SHA-256: `8f04551365e261390357e1182e575f94becf26412825f6e41467b3f70c423e5e`.
All ten installed files were backed up in
`.research/install-backups/before-runtime-embedding-20261130T053625762400Z/`,
then replaced and verified byte-for-byte against this package. SavedVariables
and dependency files were not edited. Migration runs on the user's next addon
load. No client restart, live sound/layout verification or publication was
performed by the agent. The 191-case result above remains historical evidence
for the preceding fixed-total/schema-6 build.

The subsequent `0.2.0-beta.7` correction removes automatic current-zone summaries
from Inside Questie whenever a usable tracker frame exists. It adds progress
only to existing tracked native headings, plus optional overall progress.
Separate window, Above Questie and the missing-tracker standalone fallback keep
their current-zone display. Validation on 2026-11-29 passed **204 Lua cases and
16 Python cases**, plus Lua 5.1 syntax checks for all 17 project/test files.
Regressions cover Orgrimmar without tracked city quests while Cooking/Barrens
remain visible, overall on/off, placement transitions, unavailable section
capabilities and restoration of obsolete summary spacing.

The ten-file package passed manifest/content validation. SHA-256:
`b4d57d97c9d4b631f63567fdc3eb11206d9cba4d1ad41d2549d22d8103a5cae8`.
All ten prior installed files were backed up under
`.research/install-backups/before-runtime-embedding-20261130T055258428967Z/`,
then replaced and verified byte-for-byte against the package. SavedVariables
and dependency files were not edited. The client was not restarted or operated
by the agent; live verification remains pending. No release was published.

The subsequent `0.2.0-beta.8` correction uses live base-frame content width for
every bar and defers companion geometry throughout native sizing/movement plus
the short post-stop settle interval. Validation on 2026-11-29 passed **218 Lua
cases and 16 Python cases**, plus Lua 5.1 syntax checks for all 17 project/test
files. Fixtures cover native resize ticks and persisted dimensions, captured
mouse handlers, right-click size reset, movement with overall progress off,
settled refreshes and consistent bar widths despite stale native heading widths.

The ten-file package passed manifest/content validation. SHA-256:
`924adcc432f46ab0019039ec2472b26f50a93edc0812fa2952679b088ec8e350`.
All ten prior installed files were backed up under
`.research/install-backups/before-runtime-embedding-20261130T061406421907Z/`,
then replaced and verified byte-for-byte against the package. SavedVariables
and dependency files were not edited. The client was not restarted or operated
by the agent; live resize/reset verification remains pending. No release was
published. The 204-case beta.7 result above remains historical evidence.

The `0.2.0-beta.9` settings-order update places **Show overall progress** directly
below **Show progress**. All **218 Lua cases passed**, including the updated
native settings order checks; diff and package validation passed. Its ten-file
package was installed and verified byte-for-byte, with the previous files backed
up in `.research/install-backups/before-runtime-embedding-20261130T063559256552Z/`.
SHA-256: `600a041c83434155971a6d1e4b7aaeedd31fd6210108cd2e177d954ce1d85d6b`.
SavedVariables and dependency files were not edited. The client was not operated
by the agent and no release was published.

The subsequent `0.2.0-beta.10` startup-display correction keeps Inside Questie
and Above Questie hidden until a usable tracker anchor is available, rather
than showing a temporary standalone display. Explicit Separate window remains
independent. Validation on 2026-11-30 passed **221 Lua cases**, plus Lua 5.1
syntax checks for all 17 project/test files, diff checks and package validation.
Fixtures cover startup with overall progress on/off in both attached modes,
recovery using cached data, hidden-parent visibility, anchor loss during combat,
tooltip cleanup, preserved standalone position and explicit Separate placement.

The ten-file package was installed and verified byte-for-byte, with the prior
files backed up in
`.research/install-backups/before-runtime-embedding-20261130T082405783159Z/`.
SHA-256: `c179a9d06fe8a677bc54f5830e01a2994b28b3ab7e65366cd873f53ecdb218d3`.
SavedVariables and dependency files were not edited. The client was not operated
by the agent; live startup verification remains pending. No release was
published. The beta.9 record above belongs to the preceding settings-order build.

The requested **v0.2.0-beta.10 publication** completed on 2026-11-30 from commit
`36aa9aa73df8603dc83e3f394e9e066660758eef`. Release validation again passed all
**221 Lua cases and 16 Python cases**, plus Lua 5.1 syntax checks for 17 files,
and source/package validation. Main CI and the tagged validation/publish workflow
also succeeded. GitHub published the beta and CurseForge accepted file `9928461`
for Forever `1.60.1` on the Beta channel. The downloaded GitHub and CurseForge
CDN ZIPs have identical SHA-256:
`53423e9d0b0ad4920c5388232f62c05800cab8f1b4c1c9a6b14d0e4d02716db2`.
The checksum and durable upload receipt agree; all ten members match the source
and installed addon. These are package/distribution checks, not client smoke
tests. The local Windows ZIP hashes above remain historical build records.
See the [release record](releasing.md#v020-beta10-release-record).

Local results for `0.2.0-beta.3` on 2026-11-18: **86 Lua cases and 16 Python cases passed**, using
Lua 5.1.5 from the ignored QuestieDB research checkout and Python 3.14. The
interpreter is not bundled with this project. Manifest validation and the beta
ZIP build passed. The beta artifact contains exactly seven runtime/license files
under `QuestieZoneCompletion/`.

During the initial implementation, the pinned BigWigs script was also run against
an isolated temporary repository and beta tag, with publishing and ZIP creation disabled. Its real Forever staging
was archived locally with Python (no native ZIP executable was available), then
normalized and compared byte-for-byte with the local beta build. This passed;
the GitHub-hosted workflow and the services themselves have not been exercised.

Coverage includes confirmed history versus quest-log readiness, exclusive alternatives,
duplicate breadcrumb/hidden entries, reset quests, unknown data, empty zones, missing
dependencies, changed API shapes, saved-settings migration, native Settings registration,
disjoint colored segments, both denominator modes, Ctrl-drag, tracker attachment,
combined movement and native position-saving delegation, modifier-release cleanup,
Questie typography/backdrop styling, measured single-line count fitting, concise
tooltip budgets, header/settings click routing, saved minimization, zone-tab
navigation, layout-only refreshes, UI visibility, combat
guards, timer coalescing, immutable artifacts, exact version mapping, failed
uploads and reruns. It cannot establish client loading, visual layout or server timing.

## Current manual status

**2026-11-29: runtime embedding is an unreleased development change.** At the
user's request, the development package was installed in the running Forever
client's `Interface/AddOns/QuestieZoneCompletion` directory. The seven previous
files were backed up under
`.research/install-backups/before-runtime-embedding-20261130T001713509700Z/`,
including an `install-record.json` with before/after hashes. All eight installed
files were verified byte-for-byte against the validated ZIP. SavedVariables,
Questie and QuestieDB files were not edited. Installed Questie `12.16.0` was
checked for the required tracker surfaces and layout behavior. The client was
not restarted or operated by the agent; no in-game test or publication occurred.
Earlier installation reports below apply to their named beta builds and the
original above-tracker display. They do not establish correctness of embedding.

The user supplied screenshots showing the first runtime-embedded display and,
later, the installed native category bars and overall summary. These are limited
user-reported observations of the preceding development build. The latest
feedback identifies confusing controls, repeated settings sounds and mismatched
summary styling. Those screenshots do not verify the `0.2.0-beta.6` migration,
sound fix, shared count choice, new alignment or the full manual matrix.

The latest user screenshot, taken in Orgrimmar with other categories tracked,
shows an unwanted Orgrimmar summary even though no Orgrimmar quest heading is
tracked. This establishes the reported placement problem in that prior build.
The beta.7 tracked-heading-only behavior and cleanup still require client checks.

The user's later beta.7 screenshot shows early bars (Overall progress, Cooking
and Barrens) narrower than later sections, and the user reports the resize handle
repeatedly snapping back. Installed Questie source explains the stale header
widths and competing geometry writes. This is source analysis plus limited
user-reported evidence of the old behavior, not an in-game test of beta.8.

The latest user startup screenshot shows calculating/current-zone progress at
the standalone position while attached placement is selected and Questie is
loading. That is limited evidence of the preceding behavior. The beta.10
visibility gate and automatic attachment after readiness still need client tests.

**2026-11-18: no agent-performed in-game tests.** Source inspection verified interface
`16001` in current Questie/QuestieDB manifests and the installed Questie manifest.
A local Forever process was discovered, but computer-use could not capture/target
its game window; recovery found no unique targetable window. At the user's subsequent
request, the validated `0.1.0-beta.1` build was installed under the local Forever
`Interface/AddOns/QuestieZoneCompletion` directory. All seven installed files were
verified against the package. Installed Questie `12.11.0` and QuestieDB `1.1.3`
expose the required source interfaces. The user subsequently reported that the
original widget loads and shows progress after enabling the old totals option.
That is limited user-reported evidence for the original build, not verification
of the redesigned bar, native settings, Shift-drag or tracker attachment. No quest
or character state was changed by the agent.

The `0.2.0-beta.1` redesign was then installed over that copy. All seven existing
addon files were backed up under the workspace's ignored `.research/install-backups/`
directory and the replacement files were verified byte-for-byte against the
validated package. SavedVariables were not edited; schema migration runs when the
client next loads the addon. This installation does not establish in-game behavior.

The user later supplied a screenshot showing the segmented Barrens widget above
Questie's tracker: 15/50 completed (30%), 15 completed, 22 in progress, 13 available
and 50 later. This establishes the displayed result in that supplied snapshot; it
does not verify the new `0.2.0-beta.2` matching appearance or combined Ctrl-drag.

`0.2.0-beta.2` was installed with the same seven-file backup and byte-verification
procedure. Its current archive SHA-256 is
`73b19bd06befa92bcd8d11519cc0da701226a2827595ba09a5cd27b3795d2c19`.
The agent did not reload the game, exercise movement or edit either addon's
SavedVariables files. Questie's own position-saving handler runs when the user
Ctrl-drags the attached widget after reload.

The latest header, minimized state and zone-tab navigation are validated by
automated fixtures only. They still require the client checks below.

`0.2.0-beta.3` was installed using the same seven-file backup and verification
procedure. Its archive SHA-256 is
`fffb8d6ac7980dba0e580a29d01cf46ba8789597fa4519c0777cd986a237eb01`.
The game was not reloaded by the agent; the new header and saved minimized state
take effect on the user's next addon load.

`0.2.0-beta.4` corrects the header alignment using the installed Questie source:
the icon starts 6px from the header edge and the title is anchored 2px to its right,
with natural font height. The existing 86 Lua cases passed; the seven installed
files were backed up and verified against the new package. Visual alignment after
reload remains a client check. Archive SHA-256:
`d710bfc0ca27488b8dd6c9a88e94e189bb2e5714f9dd4011389ec33319432378`.

`0.2.0-beta.5` sets new/reset preferences to attached placement and Available quests
mode while preserving explicit saved choices. All 86 existing Lua cases passed,
including the updated default/reset and saved-preference checks. The seven addon
files were backed up and verified after installation; SavedVariables were not edited.
Archive SHA-256:
`d8ba2c733ebeaf2fe56bd1bb3d51cfa386da4bb58cb887cffd7477e8f0c03691`.

All rows below are **pending**. Before publishing, record the tag/commit, client build
and `select(4, GetBuildInfo())`, Questie/QuestieDB versions, character faction/class/race,
zone/area ID and relevant quest IDs. Capture Lua errors and compare Journey categories
with `C_QuestLog.IsQuestFlaggedCompleted(id)`, which is a character completion check.

| Scenario | Procedure and expected result | Status |
| --- | --- | --- |
| Fresh character | Install and restart; verify Display Inside Questie, Progress bars All tracked categories, Quest count Available quests and Show overall progress on. Compare unique primary-category IDs and progress segments; verify All eligible quests remains selectable. | Pending |
| Startup attachment visibility | With Inside Questie and then Above Questie selected, reload through slow Questie initialization. No standalone frame, current-zone/loading card or saved-position flash appears. Delay readiness past the five bounded retries: remain hidden, then attach automatically after the public ready callback and coalesced refresh. Repeat with overall on/off. | Pending |
| Independent versus unavailable tracker | During the same loading interval, choose Separate window: keep its independent position and usual waiting state. Missing/disabled/incompatible tracker frames leave attached modes hidden. A ready but hidden/minimized tracker still owns its children and must not trigger standalone placement or be forced visible. Re-enable compatible tracking, refresh and verify attachment recovers without resetting preferences. | Pending |
| One-time display migration | Upgrade an old attached/above save: switch inside and enable all categories/overall once. Upgrade an old separate window: retain separation, position, scale, opacity, visibility, hide-complete and valid quest-count preferences while enabling the new bar defaults. Change the migrated choices and reload: preserve them, including Current zone, overall off and Above Questie. | Pending |
| Progressed character | Verify previously turned-in quests match character flags. An objective-complete active quest must not increase completed count. | Pending |
| Two zones/subzones | Travel between two outdoor zones, a subzone and a dungeon; verify title, Journey grouping and refresh without reload. Unmapped zones remain incomplete. | Pending |
| Accept/abandon/turn in | Accept, complete objectives, abandon, retake and turn in a quest; verify flags and denominator settle. Include Forever's delayed/missing turn-in event behavior. | Pending |
| Repeatables/resets | Inspect repeatable and daily/weekly/monthly quests; exclude them even when marked completed. | Pending |
| Exclusive branches | Compare Journey's virtual completion against actual character flags. Record IDs and the intentional difference in numerator and denominator. | Pending |
| Breadcrumbs/chains | Inspect breadcrumb/hidden duplicates, unmet prerequisites and future-level steps. Overlays count once; unknown classifications suppress percentage. | Pending |
| Faction/class/race | Compare appropriate quests across characters, including a Forever race; reuse Journey filtering without adding incompatible quests. | Pending |
| Events/professions/reputation | Change eligibility where available; compare Journey after event refresh. Seasonal quests retain Journey's separate groups. | Pending |
| Quest count | Compare Available quests and All eligible quests across current-zone, category and overall bars. Available already includes quests in progress; All eligible also includes unmet requirements. Change the mode during an overall batch: reject the old-mode result and recompute consistently. Unlock a requirement: only available population gains that quest, subject to other eligibility changes. | Pending |
| Move/settings | Verify ordinary/Shift dragging does nothing and Ctrl-drag moves; no lock control or Move label. Use native AddOns settings to adjust scale, opacity, visibility and hide-complete. Verify clamping at common UI scales. | Pending |
| Tracker attachment | Ctrl-drag the attached widget: both move, attachment stays enabled, standalone position stays unchanged, and Questie saves its new location. Release Ctrl before the mouse, hide mid-drag and enter combat mid-drag; no stuck movement. Detach through settings, then reload/relog to check both positions. | Pending |
| Embedded native headings | With quests tracked, test Questie's header at the top, at the bottom and disabled; include top- and bottom-anchored headerless trackers. Add progress only beneath existing tracked native headings, with no extra Zone Completion header, synthetic current-zone heading or duplicate zone title. Subsequent quest rows never overlap progress. | Pending |
| Section scope and totals | Switch Progress bars and `/qzc sections current` / `all`. Verify All tracked categories defaults, saved scope, reset and no mutation for invalid values. In all scope test outdoor zones, Shadowfang Keep and Cooking; compare every total against its full Journey group, including quests outside the quest log. | Pending |
| Overall scope and controls | Disable Show overall progress or `/qzc overall off`, then enable it. Verify all placements, saved booleans, reset-on behavior and no mutation for invalid commands. Compare the unique union of all known Journey groups for this character, including outdoor, dungeon and Cooking quests. Repeated IDs count once. | Pending |
| Overall denominator and incomplete data | Verify overall follows the same Available/All eligible Quest count selection as the other bars. Exclude repeatables, unobtainable quests and unconfirmed alternatives. Objective-complete accepted quests remain in progress. Inject a missing/malformed entry: overall shows an incomplete state with no precise percentage; no partial result appears as ready. | Pending |
| Native settings and sound | Verify eight clear native controls and one Display choice for Inside Questie, Above Questie and Separate window. Open/close settings, hover bars, update quest data and resize repeatedly: no repeated checkbox sounds, control reset or extra data requests. Native changes apply once; unchanged values do nothing; slash/reset updates notify only changed controls. | Pending |
| Overall batch lifecycle | Enable overall on a large inventory, then complete/abandon a quest or change eligibility while a calculation is running. Cancel stale work immediately and publish only a replacement result. Disable overall, reload, change zones and repeatedly resize/style the tracker; no stale timer result, unbounded backlog or layout-triggered rescan. Check responsiveness in and out of combat. | Pending |
| Section mapping without invented zones | Test native quest-log heading overrides, dungeon aliases, unknown/mixed database groups, generic non-zone sorting and missing section capabilities while a usable tracker frame exists. Add no synthetic zone bar or current-zone summary inside Questie. Optional overall progress remains independent. Travel to another zone and verify no stale section progress. | Pending |
| Orgrimmar without tracked zone quests | Travel to Orgrimmar with only Cooking/Barrens quests tracked. Inside Questie shows only eligible bars beneath those existing headings, plus Overall progress when enabled. Test both Current zone and All tracked categories. Disable overall: no Orgrimmar title, current-zone bar, empty summary container or reserved gap remains. | Pending |
| Inside/separate zone transitions | In Orgrimmar without tracked Orgrimmar quests, switch to Separate window and Above Questie: current-zone progress still appears there. Switch back inside: remove that zone summary and release its space. Repeat with overall on/off, profile changes and combat transitions; settle safely after combat with no stale frame, blank gap or lost section scope. | Pending |
| Embedded minimization and visibility | Minimize/restore Questie's tracker and each native zone heading, hide/show progress, and enable hide-when-complete. Reserved space follows the visible section. Embedded controls do not change the saved collapsed preference for separate placement. Enter instances/combat where Questie hides its tracker; progress must stay with it. | Pending |
| Pool reuse and final heading | Collapse the last visible zone so its heading is the final active pool row. Refresh repeatedly, change sort order, remove tracked quests and reuse rows for other sections. Count each section reservation once; no orphan bar, stale count or extra height may survive on a reused row. | Pending |
| Embedded empty tracker | Remove all tracked quests with `alwaysShowTracker` off and on. Follow Questie's native visibility policy; a visible empty tracker may show enabled Overall progress, with no invented current-zone bar. Disable overall and release summary space. Accept a quest and verify normal tracked-section progress returns without nil-coordinate errors. | Pending |
| Embedded height and scrolling | Fill the tracker past its screen-ratio height limit, then set a manual height and resize repeatedly. The progress section stays within the limit, all quest objectives remain reachable by scrolling, and repeated refreshes do not grow the tracker. Test very short limits and the resize handle in both header directions. | Pending |
| Mixed header widths | Track short early categories such as Cooking/Barrens and a later category with long quest text, such as Thunder Bluff/Wailing Caverns. Let the late content widen the tracker. Compare Overall progress and every early/late bar: all use the same live content width even if native pooled header widths differ. Repeat after shrinking and growing. | Pending |
| Native resize ownership and reset | Exercise the real sizer's captured MouseDown/MouseUp scripts, not only direct module method calls. Drag to smaller and larger manual sizes; release, wait for native update plus settle, then verify the chosen size remains. Right-click reset must return native automatic sizing. Test manual/screen-ratio modes, top/bottom/hidden headers, overall on/off, moving and modifier release. No companion geometry writes during the gesture or post-stop interval, no snapping back, no lost scope and one coalesced settled layout. | Pending |
| Embedded scale and fonts | Test widget scale 0.6, 1 and 1.8 alongside several Questie/UI scales, body fonts and narrow widths. The scaled section fits the tracker, its reserved height matches its visible size, and count/percent remain readable without overlap. | Pending |
| Placement transitions and unavailable tracker | Switch `/qzc placement embedded` and `above`, then `/qzc attach off` and `on`; repeat while changing visibility and completion state. Check native anchors/heights recover without drift. Incompatible overall geometry may fall above a usable tracker, without adding a zone summary while Inside Questie remains selected. With no usable tracker frame, attached modes stay hidden; explicit Separate window retains current-zone progress. Re-enable compatibility and verify attachment recovers without a standalone flash or changed saved position. | Pending |
| Embedded combat and profile changes | Enter combat while embedded, change display preferences, then leave combat; layout changes settle without protected-action errors or duplicate space. Change Questie profiles, header options, width and height; use the active profile and avoid stale frame references or repeating refresh timers. | Pending |
| Matching style | Compare native section bars with embedded Overall progress: gray native zone headings, aligned physical insets, bar width and normalized font size. Keep the separate gold header and current-zone display in Above Questie/Separate window. Change tracker font, width and background settings while idle; layout refreshes without quest scans or checkbox sounds. Check hover fading, custom fonts and common UI scales, including minimized/narrow tracker states. | Pending |
| Narrow display and tooltip | Narrow Questie and change body font size. “Completed” disappears when needed; count and percent stay on one line above the bar. No legend appears on screen. Hover shows the four counts and a short mode/click hint, without long explanatory paragraphs. | Pending |
| Header controls | In above-tracker/standalone placement, the question mark opens native settings and the Zone Completion title minimizes/expands only this display; state survives reload/relog. Embedded progress uses native Questie headings and `/qzc config`. Ctrl-drag progress and separate header controls without an accidental collapse, Journey or settings click. | Pending |
| Reload/relog/reset | Save changes, reload and relog; confirm character-specific persistence. Reset restores defaults without touching Questie data. | Pending |
| Navigation/combat | Click zone/counts/bar and use `/qzc open` with Journey hidden, on My Journey and already on Quests by Zone. Always select Quests by Zone without closing it; retain its selected category/zone. In combat show a concise message; retry after combat. | Pending |
| Missing/outdated dependency | Disable Questie, QuestieDB and incompatible builds in turn; verify useful warning and no gameplay Lua errors. Restore and reload. | Pending |
| Unknown database entry | Test a missing/malformed entry and unsupported classification on a development build; no exact percentage or false 100%. | Pending |
| Database update | Update Questie/QuestieDB, reload, recheck zone/parent index and category shape. No cached progress survives independently. | Pending |
| Idle/performance | Observe addon CPU/memory over 10 idle minutes and a questing session. No periodic database scans, growing timer backlog or repeated chat errors. Record measurements. | Pending |
| Packaging/install | Install the generated ZIP on a clean AddOns tree; confirm one top-level folder, standard TOC loading and no development/third-party files. | Pending |

## Acceptance boundaries

Automated passes are reproducible evidence for counting, defensive behavior and release
tooling only. Acceptance criteria involving loading, actual event timing, appearance,
relogging, Questie navigation and CPU/memory in Forever remain outstanding until the
matrix is executed. Beta release notes must state these limits; do not describe
automated checks or installation verification as completed client tests.
