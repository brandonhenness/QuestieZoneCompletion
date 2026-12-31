# Validation and manual test matrix

## QuestieDB-backed chains

On 2026-12-31, **446 Lua tests** and **26 Python tests** passed for
**v0.2.1-beta**. Lua 5.1 compiled all 48 project, test and tool files.

From a QuestieDB checkout containing its Lua 5.1 emulator, set `QZC` to this repository and `DB` to the installed Forever QuestieDB addon directory. Run both faction checks after changing the database reader.

```sh
lua5.1 "$QZC/tools/questiedb_chain_fixture.lua" "$QZC" "$DB" Alliance
lua5.1 "$QZC/tools/questiedb_chain_fixture.lua" "$QZC" "$DB" Horde
```

The installed QuestieDB 1.1.20 supplied 6,182 named quests and three unnamed records. Both runs checked that every named quest appears exactly once in its own chain. The checks also cover the 13-step Videre Elixir chain, Gregan's helper, Aquementas pickup and turn-in zones, a newly discoverable quest, the zone picker and Gear. These checks simulate the game client. In WoW, check loading immediately after login, step labels after indexing, localized zone names and rewards that appear after the client loads item information.

## Quest Chain in beta.17

On 2026-12-30, **432 Lua tests** and **25 Python tests** passed. Lua 5.1 compiled 39 files including the two DaylightUI fixtures. Separate mock runs loaded the installed Spoken 3.19.0 parchment and scrollbar helpers and opened all 5,734 records. A simulated map ran 64 combinations against the installed Spoken Places map script, covering initial visibility, outer tabs, load order, independent tabs, border styles and input mode changes. The simulation checked panel positions on the click frame and after deferred layout. Additional tests exercised four registered panels, a crowded column and a narrow screen. The installed Questie 12.23.0 focus button and tracker passed a simulated switch, failed focus, stale redraw, reopen and return to the log.

Simulated layouts checked every completed quest at three widths, including quests with item-only rewards and those with no additional details. Aquementas covered live objectives, wrapping and a change to completed status. Browse tests covered compact Tanaris results, scrolling to the last row, global search, dungeon pickup zones and the cached Forever search and clear handlers.

The toolbar checks used Spoken's round buttons at three panel widths with and without Blizzard's quest log strip and search artwork. They covered the 90 × 22 Back button, spacing, hover, press, Tips, Browse and the zone picker. The DaylightUI fixture also switched themes while Tips was open and checked that Back restored the expanded quest.

DaylightUI **2.5.2, 3.0.1, 3.1, 3.2 and 3.3** passed the settings fixture with and without the Quests module. The chain fixture loaded each version's real widgets with simulated WoW frames and checked Journal selection, a single 4/13 label, the quest menu action, expanded details, colors, opacity, searches, filters, Back, live style changes and reopening the map.

The cached Forever click handler and action dispatch ran with simulated quest buttons. The DaylightUI fixture also checked that two chain clicks opened the matching Journal details and maps, including a collapsed quest panel.

Quest 86577 covered an unaccepted Felwood preview, a live acceptance before the log list refresh, the five-second marker at the giver, zoom scaling and simulated OpenMap centering. Other cases checked that the title lookup used the rebuilt pool after changing maps, the active step in a zone search, reward-icon clicks, and Back from a directly opened quest.

Live Forever checks remain open.

- Expand **Aquementas** or another accepted quest with a long objective. Check the status below its name, the gaps around headings, wrapped text and clickable locations. Compare an earlier completed step and a future step with several reward choices.
- In **Browse**, confirm **Zones** and **Gear** sit between **Back** and the book icon. Check the full-width search and its clear button. Compare the level and reward columns in a single zone, a global search and a dungeon. Toggle each filter using both its box and label. Check that the labels stay still, the empty boxes remain visible and saved choices survive a reload. Pick multiple zones and gear rarities, then return to the list and check for stray checkboxes on quest rows.
- Open each tab and verify that only the active tab disappears and the panel sits beside the log. Switch via the tab at the far right, then close either panel to restore both tabs. Repeat after expanding or collapsing the log, maximizing and restoring the map, and closing and reopening it.
- Compare the brown toolbar and plain **Back** button with an open Blizzard quest detail. Check that the controls clear the frame border and the quest title starts below them. Hover over **?**, then click it and scroll through the guide. Try both **?** and **Back** to return. Open **Browse** and repeat from a search, a zone or gear selection and an expanded quest. Check the icons and scroll position with and without Spoken and the DaylightUI Journal.
- Leave one quest's details visible. Focus a different quest in Questie, wait for an objective update and check that the new chain remains selected. Repeat with the map closed, then pick the original quest from the log. Confirm that a waypoint alone leaves a search or pinned quest in place.
- Click an accepted quest in the chain panel with the log visible, folded and hidden. Check the details and map against a direct log click. Repeat from search results, use Back and check that Shift-click only links the quest. Verify map pins still work in combat afterward.
- Open **A Sampling of Putrescence** directly. Verify that **Back** is visible and returns to **My quests**. Before accepting it, click the title or step from another map and look for Kelek Skykeeper at 51.1, 81.8 in Felwood. Check that the temporary marker disappears and leaves an existing waypoint in place.
- For quest 3909 with the first three quests complete, verify step 4 of 13, 45,450 XP remaining and the distinct helper quest 4041. Confirm that turning in a quest updates progress.
- Test a long chain, a quest without known data, chat links, gear comparison, waypoint actions, global search, multiple zones, map pins and Back.
- Check the tab and step-label settings with Spoken and standalone QuestChain enabled and disabled. Verify that map navigation and combat actions remain available with mouse and gamepad controls.
- In DaylightUI, toggle the Journal with a search or quest detail open. Check that navigation survives the switch to parchment and back. Try **Show Quest Chain** from both the tracker and Journal, and check step labels with long titles, party badges and narrow map widths.

## DaylightUI settings page

On **2026-12-20**, the development build passed **355 Lua cases**, **25 Python
release-tool cases** and Lua 5.1 syntax checks for 22 files. The tests cover
optional and late loading, combat deferral, shared controls and saved values,
the sync warning, dependent sliders, menu refreshes and isolated host failures.

The settings fixture also passed against DaylightUI **2.5.2** (API 1.17) and
**3.0.1** (API 1.32). Each version ran once with core alone after login and once
with Quests enabled before login. With simulated WoW frames, the fixture clicked
**Open** on the single plugin listing, checked the page and its controls,
changed placement, edited opacity, refreshed from a slash command and exercised
individual, page and display resets. The text-size warning used simulated
Blizzard popup callbacks.

To repeat both settings paths and the chain fixture, run these commands from a trusted DaylightUI checkout
containing its `tests/stub.lua` and `tests/questworld.lua` files. Set `QZC` to
the absolute path of this repository.

```sh
lua5.1 "$QZC/tools/daylight_settings_fixture.lua" "$QZC"
lua5.1 "$QZC/tools/daylight_settings_fixture.lua" "$QZC" quests
lua5.1 "$QZC/tools/daylight_chain_fixture.lua" "$QZC"
```

The development package is `dist/QuestieZoneCompletion-daylight-settings-dev-forever.zip`.
All 14 installed files matched the validated ZIP after line-ending normalization.
Previous copies and the install receipt are under
`.research/install-backups/daylight-menu-20261220T102155Z/`. SavedVariables and
other addons were untouched. Both manifests reported beta.15 at this stage.

DaylightUI is absent from the local client. In-game checks remain open.

- With DaylightUI core alone, use **General → Plugins → Questie Zone Completion → Open**.
  Confirm that placement refers to Questie and that changes persist in `/qzc config` after reload.
- Enable the Quests module and select its tracker. Check for a single listing,
  DaylightUI placement labels and the same saved settings after switching profiles.
- Check the sync warning's visibility, all three choices and Escape, including
  opening Questie settings. Verify that no protected-action errors occur.

## Beta.16 text-size controls

On **2026-12-20**, the tracker font controls in installed Questie **12.21.0**
and Forever's native Settings implementation were inspected. Questie's header
and zone-name size setters call its existing tracker update path, which
the addon already observes. This change adds a synced-by-default text-size
setting and an independent 8–32 point slider using the native inverse parent
dependency. Existing per-character preferences are preserved without a schema
migration; reset restores sync and a saved manual size of 12 points.

Validation passed **348 Lua cases and 24 Python release-tool cases**. New cases
cover native slider enable/disable updates, corrupt saves and reset, live
role-based typography, manual-size retention, every placement, scale limits,
large totals, wrapped rows in narrow trackers, calculating Overall text before
its first snapshot, and combat/drag/resize layout deferral. Optional DaylightUI
cases include its global font scaling and measured native layout contracts.

The font-source follow-up makes progress numbers use the final resolved native
zone-name size, rather than objective size, in Questie and DaylightUI. Dedicated
regressions distinguish zone/objective changes, rendered overrides and fallbacks.
Larger synced values receive the same measured count-row/wrapping treatment as
manual values instead of disappearing beside long headings.

Disabling sync now waits for a native recommendation dialog. **Use custom size**
confirms; **Keep syncing**, Escape and dismissal preserve sync. **Questie settings**
keeps sync on and resolves the exact native Tracker category by canvas identity.
Tests cover confirmation lifecycle, dependency updates, duplicate/stale/reset
callbacks, unavailable dialogs, active Daylight wording, combat, failed navigation
and ambiguous or missing native categories. Popup callbacks and category APIs
were checked against pinned Forever source; navigation was checked against
installed Questie **12.21.0** source, not operated in-game.

User screenshots then revealed that switching sync off forced Overall progress
onto another row even at the same effective text size. The correction compares
the actual heading, current count and percentage widths before reserving an
extra row. Six regression cases cover the reported `255 / 581 43%` values,
same-size toggles, width/value changes, custom font metrics, display scales,
combat/resize deferral, and Separate-window preservation. The corrected
`UI.lua` was installed with its previous copy and hash receipt backed up under
`.research/install-backups/text-sync-row-20261220T094721Z/`. The correction has
not been verified in-game.

These are source/fixture checks, not in-game verification. The development ZIP
is `dist/QuestieZoneCompletion-text-size-dev-forever.zip`; no new release tag or
CurseForge publication is part of this change. Lua 5.1 syntax compilation passed
for all 20 project/test files, and the thirteen-member package was validated.

The three changed runtime files (`Config.lua`, `UI.lua` and the optional
companion's `DaylightIntegration.lua`) were installed locally on the same date.
Each previous installed file matched the committed beta.15 source before the
update, was backed up under
`.research/install-backups/text-size-20261220T093802Z/`, and was verified against
the new source after copying. The installation receipt records the old/new
hashes. This is an unreleased local build; the installed manifests remain at
beta.15. SavedVariables and upstream addon files were not changed.

The zone-font/warning follow-up updated the four changed runtime files locally,
including `QuestieAdapter.lua`, with verified previous copies and an installation
receipt in `.research/install-backups/text-zone-sync-20261220T100657Z/`. All four
installed files were checked against the new source. No new release tag was
created; client verification of the new dialog and direct navigation is pending.

Client checks still needed:

- Change Questie's zone-name size with objective size held constant; counts and
  percentages should follow zone names. Then change only objective size; progress
  number size should stay unchanged. Check the addon's header independently.
- Disable sync and verify all three warning choices, Escape, and direct navigation
  to Questie's Tracker options. Confirm custom size unlocks only after acceptance,
  then resize text, re-enable sync and confirm the saved manual choice.
- Check larger counts and Overall progress in narrow trackers and all placements.
- Confirm native slider disabled styling, font rendering and deferred combat/
  tracker-interaction updates, including the optional DaylightUI companion.

## Questie 12.19 compatibility

On **2026-12-11**, installed Questie **12.19.1** was checked after gray bars were
reported. Its Journey rewrite removed the private zone classifier required by
the previous adapter. Running that adapter against the installed new classifier
reproduced unavailable progress; the compatibility patch restored exact fixture
counts and percentages without changing tracker layout.

Validation passed **296 Lua cases**, **24 Python release-tool cases**, and Lua
5.1 syntax checks for **20 project/test files**. Twelve additional read-only
checks executed the installed `JourneyQuestCategories.lua` with fictional data:
total/available denominators, accepted quests and repeatables, prerequisite and
exclusive-parent handling, completed-parent children, reputation exclusions,
unknown categories, manual hiding, internal listing exclusions, map-only hiding
and event exceptions. The old adapter fails the exact-count check; the patched
adapter passes all twelve. New regression cases also cover modern Journey
navigation and retain legacy category/navigation coverage. A runtime-only ZIP
is available at `dist/QuestieZoneCompletion-questie-12.19-fix.zip`.

The tested adapter was installed into the existing Forever addon on the same
date. Only `QuestieZoneCompletion/QuestieAdapter.lua` was replaced and its bytes
were verified against the source. The original is backed up under
`.research/install-backups/questie-1219-fix-20261211/QuestieAdapter.lua`.
Installed adapter SHA-256:
`3b2bd2c4932d2264e8e6a6114e5e334eabe344d4b918401eb9241cc93654999c`.

The user confirmed the patch fixed the reported issue in-game before requesting
**v0.2.0-beta.15** publication. This is limited confirmation of the gray-bar
repair; individual count comparisons, accept/turn-in transitions, `/qzc open`,
both Quest count modes, Overall progress and DaylightUI still need the wider
manual matrix. SavedVariables and upstream addon files are not part of the patch.

Publication completed on **2026-12-11** from commit
`c72fb35f5a7255442949690e885953d3ac9464f5`. Main CI and the tagged validation
and publication jobs succeeded. GitHub published **v0.2.0-beta.15** and
CurseForge accepted file **10226570** on the Beta channel for Forever `1.60.1`.
The GitHub ZIP, checksum, upload intent/receipt and downloaded CurseForge CDN
ZIP agree on SHA-256
`e5d567d97d265e23dca5c9f635fae2dd552aba7be93f14b33879ad4d1fde1545`.
All thirteen members match the validated source and installed addon folders,
including both beta.15 manifests. The original installed manifests were backed
up under `.research/install-backups/beta15-manifests-20261211/`. Author-portal
moderation status was not separately inspected. See the
[release record](releasing.md#v020-beta15-release-record).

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

## Separate card development status

Version **`0.2.0-beta.14`** replaces the previous flat Separate window
background/layout with a compact card. It starts at 280 local units wide,
independent of Questie's width, with 12-unit padding, a gold settings/collapse
header, matching zone/overall blocks, 4-unit bars and a 14-unit block gap.
Only visible blocks contribute height; collapse retains the padded header.
Large-font width uses the widest header state so collapse keeps its width and
saved center stable.

The built-in tooltip textures use charcoal fill and a thin muted border. Saved
opacity applies directly to the fill and proportionally to the border; zero
hides both. Existing opacity values/defaults, scale, position and schema-7
preferences are preserved. All attached styling, DaylightUI Scale behavior and
Questie 12.18 sort compatibility remain included.

An actual-Lua geometry preview at its ordinary fixture fonts measured
`280 × 93` for current-zone only, `280 × 150` with overall too, and `280 × 40`
collapsed, before the saved scale. This describes computed rectangles, not an
in-game screenshot or proof of client font rendering. Six preview states were
visually checked: current only, overall/current, overall only, collapsed, scale
1.30 and larger fonts. The approximate glyphs and flat texture fills are labelled
as a code-layout preview; no visible computed bounds exceeded the card.

Validation on **2026-12-03** passed **285 Lua cases and 24 Python cases**, Lua 5.1
syntax checks for all 19 project/test files, and diff/package validation. All
9 upstream DaylightUI layout checks and 11 installed Questie 12.18 section/sort
checks also passed. The thirteen-file package SHA-256 is
`4eee810b11f127d96eb08ca5b273db1f555cc7d043816f9c54aedd426ff8d02a`.
All thirteen prior installed files were backed up under
`.research/install-backups/before-daylight-support-20261203T235122980804Z/`,
then replaced and verified byte-for-byte against that package. SavedVariables,
Questie, QuestieDB and DaylightUI were not changed. The client has not been
operated for this change, and live font/texture confirmation remains pending.
DaylightUI remains absent from the actual test client. These validation/install
records were produced before beta.14 publication. The beta.13/12/11 records
below remain historical.

Before requesting beta.14 publication on **2026-12-03**, the user reported the
revised Separate window working. This confirms their observed use only; it
does not complete every card scenario below or establish live DaylightUI
validation. The same 285 Lua / 24 Python suite, 19-file syntax check and both
source-contract harnesses passed again during release preparation.

The requested **v0.2.0-beta.14 publication** completed from commit
`377261a531fa63f15fc5de6e2ae20dd4570422fc` on 2026-12-03 in the user's timezone.
Main CI and the tagged validation/publish workflow succeeded. GitHub published
the beta, and CurseForge accepted file `10024316` for Forever `1.60.1` on the
Beta channel. Downloaded GitHub and CurseForge CDN ZIP bytes are identical:
`32a28a9f15f38d749337bd32bb0c951a9a921cdc4d5071a2599ed6eba6ebec70`.
The published checksum and durable intent/receipt agree; all thirteen members
and both stamped manifests match the validated source and installed folders.
These package/distribution checks do not replace the remaining client matrix.
See the [release record](releasing.md#v020-beta14-release-record).

| Separate card scenario | Procedure and expected result | Status |
| --- | --- | --- |
| Card geometry and width independence | Select Separate window at ordinary fonts, then vary Questie's width/background settings. Keep a compact card with equal padding, gold header, readable title and count/percentage rows, 4-unit bars and consistent block gap. Card width does not follow the tracker. Check waiting/calculating/incomplete states without stale percentages or clipped text. | Pending |
| Visible blocks and collapse | Test current-only, current plus overall, overall-only after hiding a completed zone, and both complete/hidden. No unused block gap remains; both hidden hides the card. Collapse retains only the padded header and expands back to the correct visible blocks. Header/settings clicks and progress navigation remain distinct. | Pending |
| Large fonts, scale and position | Test ordinary and 32-unit bounded font sizes at scale 0.6, 1 and 1.8, with long zone names/counts. All text/bar rectangles fit; header width accommodates its longest collapsed/expanded text and stays stable through collapse. Preserve the saved position and normal screen clamping. | Pending |
| Card opacity and preference preservation | Test saved opacity 0, 0.25, 0.85 and 1 with Questie's background disabled/enabled/faded. Fill follows that exact saved value; the muted border follows 0.65 times it. Zero has no visible card surface. Upgrade, reload, switch placement and return: no forced opacity/default reset or schema migration. | Pending |
| Attached round trips | Move between Separate, Inside/Above Questie and Inside/Above DaylightUI. Restore the card's own geometry/background only in Separate; retain native attached appearance, earlier scale and sort fixes, proper parent/visibility and released reservations. Ctrl-drag, tooltip, settings, collapse and combat guards still work. | Pending |

## Beta.13 scale and opacity record

Development **`0.2.0-beta.13`** makes the saved Scale setting affect companion
progress inside and above DaylightUI. Only companion-owned views scale; widths
and offsets remain normalized to the native tracker, with measured space for
scaled text/bars. Combat, native in-place painting and zone dragging hold the
previous geometry until a settled refresh.

Background opacity is shown only for Separate window and controls that display's
own black background directly. Questie's disabled background or zero-alpha
fader state no longer makes the separate slider ineffective. Inside remains
frameless; Above Questie mirrors native background/border alpha without the
separate opacity multiplier. Schema-7 saved values, the optional DaylightUI
companion and the Questie 12.18 sorting fix remain intact.

Validation on **2026-12-03** passed **279 Lua cases and 24 Python cases**, Lua 5.1
syntax checks for all 19 project/test files, and diff/package validation. The
suite includes 40 focused DaylightUI cases and 25 native settings cases. All
**9 upstream DaylightUI layout checks** and **11 installed Questie 12.18 sorting
and section contract checks** also passed. These are source/fixture checks;
no game client was operated by the agent.

The thirteen-file package passed manifest/content validation. SHA-256:
`20a026f32a3dcd881e1af7350ffc6795fd686ed14d6af290a5d971993d365a06`.
All thirteen previously installed files were backed up under
`.research/install-backups/before-daylight-support-20261203T231853108085Z/`,
then replaced and verified byte-for-byte against the package. Questie,
QuestieDB, DaylightUI and SavedVariables were not edited. A shareable test ZIP
is available at `dist/QuestieZoneCompletion-v0.2.0-beta.13-DaylightUI-test.zip`.
DaylightUI is still not installed in the actual test client, and live
scale/layout/combat confirmation remains pending. Earlier beta.11 and beta.12
records below describe those historical builds. The public release remains
beta.10; beta.13 has not been published.

| Scale/opacity scenario | Procedure and expected result | Status |
| --- | --- | --- |
| DaylightUI Inside scale | Test Scale 0.6, 1 and 1.8 with category and overall bars. Companion text and bar thickness change; native headings and tracker width stay unchanged. Bars remain within native content edges and clear both the native heading and scaled count, without overlap or accumulated space. | Pending |
| DaylightUI Above scale | Test both current-zone and overall summaries above DaylightUI at all three scales. Scale child views once; keep physical width bounded and row stacking correct. Hide each summary independently and verify container height/position. | Pending |
| Native typography and narrow widths | Combine Scale with DaylightUI global font scaling, custom quest fonts and narrow tracker widths. Synced counts follow zone-name size. When heading and counts cannot fit inline, reserve an additional row and all wrapped count lines above the bar, in both font-size modes. Restore scale 1 without geometry drift. | Pending |
| Combat and native zone dragging | Change Scale while in combat and during a native zone drag, with full and in-place native paints. Values update while prior scale and reservation remain fixed. End combat/drag: apply pending scale and request at most one deferred Above repaint, with no native-frame writes or repeating queue. | Pending |
| Conditional opacity control | With settings open, switch Inside/Above Questie, Inside/Above DaylightUI and Separate window. Background opacity appears only in Separate, with no blank row. Repeat slash/reset/reopen; retain the hidden saved value and avoid unchanged checkbox notifications, sounds or extra data refreshes. | Pending |
| Independent separate background | Disable Questie's background, enable it, and exercise fader alpha 0/intermediate/1. In Separate window, opacity 0/0.25/1 gives a transparent/partly opaque/opaque black background independently of that native state. Switching modes restyles immediately and preserves saved opacity. | Pending |
| Attached native background | With the saved separate opacity set to 0 and then 1, compare Above Questie's background/border RGBA and native hover fading: both settings produce the same native result. Inside has no second backdrop; DaylightUI keeps ownership of its background. Repeated refreshes never write upstream settings. | Pending |

## Questie 12.18 compatibility development status

On **2026-12-03**, the user reported that tracked-category bars were absent with
the published beta.10 while overall progress and the current-zone display in
other placements still worked. DaylightUI was not in use. Inspection of the
installed Questie `12.18.0` source found migration `58` clears the legacy
`trackerSortObjectives` field after splitting zone and quest sorting; the old
adapter's legacy-field gate therefore rejected real native zone headings.

Development **`0.2.0-beta.12`** reads the resolved zone-sort definition returned
second by `Sorter.GetSorts()`, with the legacy path retained only when that
function is absent. It leaves count classification and native row/layout
contracts unchanged, preserves schema-7 display preferences and does not write
Questie's settings or SavedVariables. This fix can be checked with Questie
alone; the optional companion introduced in beta.11 remains included.

Validation on **2026-12-03** passed **260 Lua cases and 24 Python cases**, Lua 5.1
syntax checks for all 19 project/test Lua files, and diff/package validation.
An additional harness loaded the installed Questie 12.18 `Sorter` and `ZoneSort`
source and passed **11 contract checks**. These covered migrated settings,
independent sorts/directions, generic headings, profile changes, Fishing and
Riverglades group mapping, collapsed headers and repeated scanner/layout hooks
without height drift. Frames, quest/progress records and native draw operations
were fixtures; the agent did not operate the game client.

The thirteen-file package passed manifest and byte validation. SHA-256:
`8c7baeaab3bae5c7fc3d0bd6921bb123001f5901707d6efaacc6c8e6edfee757`.
All thirteen previously installed files were backed up under
`.research/install-backups/before-daylight-support-20261203T225647494981Z/`,
then replaced and verified byte-for-byte against the package. Questie,
QuestieDB and SavedVariables were not changed. Client confirmation of this fix
is still pending. The public release remains beta.10; no beta.12 publication
has occurred. The beta.11 records below remain historical evidence.

| Sorting compatibility scenario | Procedure and expected result | Status |
| --- | --- | --- |
| Migrated 12.18 profile without DaylightUI | Use Questie 12.18 with native zone/category grouping and no legacy `trackerSortObjectives` value. Select Inside Questie and All tracked categories, then reload/refresh. Bars return beneath existing eligible zone, dungeon and Cooking headings; full Journey totals remain unchanged. Repeat overall on/off and Current zone scope without resetting preferences. | Pending |
| Independent zone/quest sorts | Choose alphabetical and proximity zone ordering in both directions. Combine each with several quest sorts and direction flags. The native order remains Questie's, and real category headings retain matching bars regardless of quest order. Switch profiles and refresh; do not keep a stale grouping decision. | Pending |
| No zone grouping and defensive modern results | Choose no zone grouping: add no category bar or synthetic zone summary inside Questie, while optional overall remains independent and Above/Separate current-zone display still works. In fixtures test nil, malformed and throwing modern results alongside a stale legacy zone-sort value: never fall back to that old value. | Pending |
| Older Questie compatibility | Check the legacy 12.16-style Sorter module with no `GetSorts` function. All three supported legacy zone-sort names retain native-section progress; legacy non-zone sorts remain unextended. Merely having an older Sorter module must not disable the legacy path. | Pending |
| Native layout and preference preservation | Fold/unfold headings, reorder quests, change profile, resize and reload after upgrading. No orphan view or duplicate reservation appears. Keep section scope, overall, placement/count and saved independent position unchanged; neither Questie files nor its SavedVariables are edited by this addon. | Pending |

## DaylightUI development status

The earlier development `0.2.0-beta.11` introduced the optional
`QuestieZoneCompletion_DaylightUI` companion. Source inspection used DaylightUI
`2.5.2` at `56692985dd8c22f4e4fcbff29830f45384f72de5`; see the
[integration contract](questie-integration.md#optional-daylightui-companion).
DaylightUI is not installed in the actual test client. There has been no live
DaylightUI loading, layout or combat test, no DaylightUI installation, and no
beta.11 publication. The beta.10 release and installation records below remain
historical evidence for the Questie-only build.

Validation on **2026-11-30** passed **255 Lua cases and 24 Python cases**, Lua 5.1
syntax checks for all 19 project/test Lua files, and diff/package validation.
An additional local harness loaded the inspected upstream `Layout.Build` and
passed **9 contract checks** for repeated layout, zone/main collapse, current
scope, empty-header policies and provider/separate transitions. These source
contract checks do not render the DaylightUI client.

The development ZIP contains **13 runtime/license files in two addon folders**.
SHA-256: `807f59cfdd24287b5c013cba0aad6ae3d07d7f7580a93373ea234101a9a67baa`.
An isolated local run of the pinned BigWigs packager also moved the companion
to its sibling addon folder. Its staged output normalized to exactly the same
ZIP bytes as the local builder; both TOCs and all thirteen members matched.
Uploads were disabled and the network-blocking shim recorded no requests.
The ten previously installed main-addon files were backed up under
`.research/install-backups/before-daylight-support-20261130T100246615605Z/`.
Both addon folders were then installed and all thirteen files verified
byte-for-byte against the validated package. The DaylightUI suite, Questie,
QuestieDB and SavedVariables were not edited. The agent did not restart or
operate the client; discovery of the new companion folder and live DaylightUI
behavior still require client testing.

Companion automation must cover optional/late loading, safe API capability and
hook failures, quest-ID group intersection, full-group counts, plain descriptor
height/position reservations, pooled view cleanup, no native-frame mutations,
combat/drag deferral, tracker selection and unchanged separate placement.
Package validation must stamp both TOCs consistently, permit exactly the main
and companion addon roots and exclude research sources, upstream media and
other unlisted files. Automated fixtures cannot establish actual DaylightUI
appearance, event timing or protected-frame safety in the client.

| DaylightUI scenario | Procedure and expected result | Status |
| --- | --- | --- |
| Optional installation and loading | Start with DaylightUI absent: the main addon works with Questie. Install both matching Questie Zone Completion folders alongside DaylightUI/DaylightUI_Quests, enable the companion and reload. Load the Quests module late too: the companion connects once without duplicate hooks or a standalone flash. Omit the companion and verify a useful bounded diagnostic rather than errors; intentionally disabling it must not produce repeated warnings. | Pending |
| Tracker choice and settings | Choose DaylightUI's tracker, then Questie's through DaylightUI's native choice/settings; repeat across profiles and module enable/disable. Display options name the active tracker, attached progress follows that owner and old reservations/views disappear. Keep schema-7 placement, scope, count and overall preferences unchanged. A chosen tracker that is still loading or incompatible stays hidden. | Pending |
| Mapping and full totals | Track outdoor, dungeon and Cooking quests. Compare each bar with its complete eligible Journey group, including quests outside the log; test renamed/localized headings and overlapping candidate groups. Unknown, mixed or ambiguous membership gets no invented exact total. Current zone/All tracked categories and Available/All eligible affect the same counts as Questie placement. | Pending |
| Existing headings and empty policy | Toggle native zone names, zone/Quests folds, filters, ready-last grouping and the empty-header setting. Add bars only under present unfolded zone headings; never manufacture a current-zone heading or add a bar to achievements/ready headings. Overall appears only under an existing Quests header; an omitted empty header remains absent, with no orphan view or gap. | Pending |
| Placement and movement | Switch Inside DaylightUI, Above DaylightUI and Separate window with overall on/off and hide-complete. Inside has only matching native sections plus eligible overall space; Above shows current-zone/overall summaries, and Separate retains its saved location. Use `/dui unlock` to move the native tracker: companion children follow without calling Questie drag handlers or changing native geometry/settings. | Pending |
| Layout, scrolling and pool reuse | Change native width, font sizes, scale, style and height cap, then add/remove/reorder/fold quests. Every reservation shifts later blocks once, all content remains scrollable and native row labels/click targets work. Reuse freed rows for unrelated zones/achievements: no stale bar, count, tooltip or repeated height growth. Hide progress and release all companion space. | Pending |
| Combat and zone dragging | Enter combat with bars present, change data/preferences, and exercise native in-place paints. Retain established geometry until a settled safe render; no protected-action errors or fresh reservations. Drag/reorder native zone groups, then release; cleanup and resumed layout leave no overlap, extra gap or repeating queue. | Pending |
| API failure and recovery | On a development build, remove a required internal function or refuse a named hook. Install no partial hook set and keep the selected attached display hidden without touching native frames. Restore capabilities/reload and recover once. Recheck after every DaylightUI update; public Hook/Wrap infrastructure does not guarantee stable tracker internals. | Pending |

## Earlier automated and package records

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
| Native settings and sound | Verify seven always-visible native controls, with Background opacity shown only for Separate window, and one Display choice for Inside, Above and Separate. Open/close settings, switch placement, hover bars, update quest data and resize repeatedly: no repeated checkbox sounds, empty control gap, control reset or extra data requests. Native changes apply once; unchanged values do nothing; slash/reset updates notify only changed controls. | Pending |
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
| Packaging/install | Install the development ZIP on a clean AddOns tree; confirm the main and optional DaylightUI companion folders, matching versions, correct TOC loading/dependencies and no research or third-party files. The main addon must load independently when DaylightUI is absent. | Pending |

## Acceptance boundaries

Automated passes are reproducible evidence for counting, defensive behavior and release
tooling only. Acceptance criteria involving loading, actual event timing, appearance,
relogging, Questie navigation and CPU/memory in Forever remain outstanding until the
matrix is executed. Beta release notes must state these limits; do not describe
automated checks or installation verification as completed client tests.
