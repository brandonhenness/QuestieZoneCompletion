# Release maintenance

The repository is configured for tag-triggered GitHub and CurseForge publishing,
with both release gates enabled and `CF_API_TOKEN` stored as an Actions secret.
The first-release record below preserves the observations from 2026-11-19,
including that upload's then-pending moderation status.

## v0.2.1-beta release record

On **2026-12-31** (Pacific time), [commit 4406149](https://github.com/brandonhenness/QuestieZoneCompletion/commit/440614997d4edaa2bb8f30131ea5c5cd115d0cf5)
switched Quest Chain to the installed QuestieDB. [Local validation](testing.md#questiedb-backed-chains)
passed 446 Lua tests and 26 Python tests. Both faction simulations covered
all 6,182 named quests in QuestieDB 1.1.20. [CurseForge preflight](https://github.com/brandonhenness/QuestieZoneCompletion/actions/runs/52945701374),
[main CI](https://github.com/brandonhenness/QuestieZoneCompletion/actions/runs/52946093491)
and [tagged publishing](https://github.com/brandonhenness/QuestieZoneCompletion/actions/runs/52946203058) passed.

The [GitHub prerelease](https://github.com/brandonhenness/QuestieZoneCompletion/releases/tag/v0.2.1-beta)
and [CurseForge beta](https://www.curseforge.com/wow/addons/questie-zone-completion/files/10765182)
target Forever 1.60.1. Both downloaded ZIPs and the upload receipt agree on
SHA-256 `b48145d7a0a33bb47777f36876010e62bf761830d572865647dc87de8fd2be29`.
All 27 files matched the tagged source and installed addon folders after
line-ending normalization. Both installed manifests were backed up before updating.

The [public project page](https://www.curseforge.com/wow/addons/questie-zone-completion)
displayed the revised QuestieDB and **Possible rewards** guidance. The author
portal showed file 10765182 as **Under Review** at the time of verification.

## v0.2.0-beta.17 release record

On **2026-12-30** (Pacific time), [commit c54fc76](https://github.com/brandonhenness/QuestieZoneCompletion/commit/c54fc767ed7dec3cc3e5e757a6bbaff07c6984b2)
added Quest Chain, quest browsing and DaylightUI Journal support.
[Local validation](testing.md#quest-chain-in-beta17) passed 432 Lua tests and 25
Python tests. [CurseForge preflight](https://github.com/brandonhenness/QuestieZoneCompletion/actions/runs/52922463251),
[main CI](https://github.com/brandonhenness/QuestieZoneCompletion/actions/runs/52922718562)
and [tagged publishing](https://github.com/brandonhenness/QuestieZoneCompletion/actions/runs/52922807715) passed.

The [GitHub prerelease](https://github.com/brandonhenness/QuestieZoneCompletion/releases/tag/v0.2.0-beta.17)
and [approved CurseForge beta](https://www.curseforge.com/wow/addons/questie-zone-completion/files/10762126)
target Forever 1.60.1. Both downloads, the checksum and the upload receipt
agree on SHA-256 `c9bfd30ad15236b4035e4af8ef124459d8061593a689cd2fb3b814d23dc09d20`.
All 23 files matched the tagged source and installed addon after line-ending
normalization. Both installed manifests were backed up before updating.

The public project page displayed the [updated description](curseforge-description.md)
and the following summary after saving through the author portal.

> Track zone completion in Questie's tracker and explore quest chains, prerequisites, rewards and pickup locations beside your quest log.

## v0.2.0-beta.16 release record

The **2026-12-20** release adds tracker-synced and independent text sizes
and an optional DaylightUI settings page. The [validation record](testing.md#daylightui-settings-page)
covers 355 Lua cases, 25 Python cases, syntax checks for 22 Lua files
and simulated DaylightUI 2.5.2 and 3.0.1 menus with and without Quests.
In-game menu, text layout and combat checks remain open.

| Item | Confirmed result |
| --- | --- |
| Release commit | [`52e2870`](https://github.com/brandonhenness/QuestieZoneCompletion/commit/52e28701ff9075704092ba9d27cc4f66c5366c12) on `main` |
| GitHub release | Published prerelease [v0.2.0-beta.16](https://github.com/brandonhenness/QuestieZoneCompletion/releases/tag/v0.2.0-beta.16) |
| GitHub Actions | [CurseForge preflight](https://github.com/brandonhenness/QuestieZoneCompletion/actions/runs/50613233592), [main CI](https://github.com/brandonhenness/QuestieZoneCompletion/actions/runs/50613414105) and [tag validation and publishing](https://github.com/brandonhenness/QuestieZoneCompletion/actions/runs/50613416751) passed |
| CurseForge file | [10465108](https://www.curseforge.com/wow/addons/questie-zone-completion/files/10465108), Beta for Forever `1.60.1`, version ID `17053`, type `88568` |
| Moderation | The author portal showed **Under Review** after upload. Public listing approval was still pending at the time of this check. |
| Dependencies | The author portal lists Questie and QuestieDB as required dependencies |

The GitHub ZIP, checksum, upload intent, receipt and downloaded CurseForge
ZIP agree on SHA-256
`2fd1ced731bc3e4bca6007793e0eecc2f39a69f61fa54ff0f44636e78831018a`.
All 14 archive members match the tagged source and installed addon folders
after normalizing line endings. Both installed manifests were backed up under
`.research/install-backups/beta16-manifests-20261220T102842Z/` and updated to
beta.16. SavedVariables and other addons were untouched.

## v0.2.0-beta.15 release record

The user confirmed the Questie 12.19 gray-bar repair in-game before requesting
publication. Local validation passed **296 Lua cases and 24 Python cases**, Lua
5.1 syntax checks for **20 project/test files**, package validation and **12
checks executing the installed Questie 12.19.1 classifier**. The
[authenticated CurseForge preflight](https://github.com/brandonhenness/QuestieZoneCompletion/actions/runs/48880503404)
passed before tagging. Wider client and DaylightUI verification remain open.

Publication verified on **2026-12-11 (America/Los_Angeles)**:

| Item | Confirmed result |
| --- | --- |
| Release commit | `c72fb35f5a7255442949690e885953d3ac9464f5`, pushed to `main` |
| GitHub release | Published prerelease [v0.2.0-beta.15](https://github.com/brandonhenness/QuestieZoneCompletion/releases/tag/v0.2.0-beta.15) |
| Main CI | [48880644438](https://github.com/brandonhenness/QuestieZoneCompletion/actions/runs/48880644438), succeeded |
| Tagged workflow | [48880645092](https://github.com/brandonhenness/QuestieZoneCompletion/actions/runs/48880645092), validation and publication succeeded |
| CurseForge file | Upload accepted as [10226570](https://www.curseforge.com/wow/addons/questie-zone-completion/files/10226570); Beta, Forever `1.60.1`, version ID `17053`, type `88568` |
| Artifact verification | GitHub ZIP, checksum, durable upload intent/receipt and downloadable CurseForge CDN ZIP agree; all thirteen members match the source and installed addon folders |

Published ZIP SHA-256:
`e5d567d97d265e23dca5c9f635fae2dd552aba7be93f14b33879ad4d1fde1545`.
The local Windows ZIP has different compressed bytes with identical normalized
members; use the published checksum as the distribution identity. Both
manifests contain `0.2.0-beta.15`; the installed manifests were updated after
backup. This record confirms API acceptance and CDN availability; author-portal
moderation status was not separately inspected. SavedVariables and upstream
addon files were not changed.

## v0.2.0-beta.14 release record

Local release validation on **2026-12-03** passed **285 Lua cases and 24 Python
cases**, Lua 5.1 syntax checks for all 19 project/test files, thirteen-file
package validation and the existing 9 DaylightUI / 11 Questie source-contract
checks. The [authenticated CurseForge preflight](https://github.com/brandonhenness/QuestieZoneCompletion/actions/runs/47232896549)
passed before tagging. The user reported the Separate window revision working before
requesting publication. This is limited client confirmation; DaylightUI and
the wider client matrix remain open, as disclosed in the release notes.

The release archive contains the main addon and optional DaylightUI companion
as sibling folders. No DaylightUI code, art or assets are bundled. Publication
completed through the tagged workflow after its validation job succeeded.

Publication verified on **2026-12-03 (America/Los_Angeles)**:

| Item | Confirmed result |
| --- | --- |
| Release commit | `377261a531fa63f15fc5de6e2ae20dd4570422fc`, pushed to `main` |
| GitHub release | Published prerelease [v0.2.0-beta.14](https://github.com/brandonhenness/QuestieZoneCompletion/releases/tag/v0.2.0-beta.14) |
| Main CI | [47233302712](https://github.com/brandonhenness/QuestieZoneCompletion/actions/runs/47233302712), succeeded |
| Tagged workflow | [47233343995](https://github.com/brandonhenness/QuestieZoneCompletion/actions/runs/47233343995), validation and publication succeeded |
| CurseForge file | Upload accepted as [10024316](https://www.curseforge.com/wow/addons/questie-zone-completion/files/10024316); Beta, Forever `1.60.1`, version ID `17053`, type `88568` |
| Artifact verification | GitHub ZIP, checksum, durable upload intent/receipt and downloadable CurseForge CDN ZIP agree; all thirteen members match the source and installed addon folders |

Published ZIP SHA-256:
`32a28a9f15f38d749337bd32bb0c951a9a921cdc4d5071a2599ed6eba6ebec70`.
The local Windows ZIP has a different compressed archive hash with identical
normalized members; use the published checksum as the distribution identity.
Both manifests contain `0.2.0-beta.14`. This record confirms API acceptance
and CDN availability; author-portal moderation status was not separately
inspected. The agent did not operate the game client or install DaylightUI.

## v0.2.0-beta.10 release record

Local release validation on **2026-11-30** passed **221 Lua cases and 16 Python
cases**, Lua 5.1 syntax checks for all 17 project/test files, and ten-file package
validation. The [authenticated CurseForge preflight](https://github.com/brandonhenness/QuestieZoneCompletion/actions/runs/46387144365)
passed before tagging. Both publishing gates were enabled for the requested
beta publication. The wider client matrix remains open and is disclosed in
the versioned release notes.

Publication verified on **2026-11-30**:

| Item | Confirmed result |
| --- | --- |
| Release commit | `36aa9aa73df8603dc83e3f394e9e066660758eef`, pushed to `main` |
| GitHub release | Published prerelease [v0.2.0-beta.10](https://github.com/brandonhenness/QuestieZoneCompletion/releases/tag/v0.2.0-beta.10) |
| Main CI | [46387428857](https://github.com/brandonhenness/QuestieZoneCompletion/actions/runs/46387428857), succeeded |
| Tagged workflow | [46387473587](https://github.com/brandonhenness/QuestieZoneCompletion/actions/runs/46387473587), validation and publication succeeded |
| CurseForge file | Upload accepted as [9928461](https://www.curseforge.com/wow/addons/questie-zone-completion/files/9928461); Beta, Forever `1.60.1`, version ID `17053`, type `88568` |
| Artifact verification | GitHub ZIP, checksum, durable CurseForge receipt and downloadable CurseForge CDN ZIP agree; all ten runtime/license members match the source and installed addon |

Published ZIP SHA-256:
`53423e9d0b0ad4920c5388232f62c05800cab8f1b4c1c9a6b14d0e4d02716db2`.
The local Windows archive has a different compressed ZIP hash; its normalized
members match the published archive. The workflow artifact and its checksum are
the distribution identity. The client was not restarted or operated by the
agent. This record verifies API acceptance and CDN availability; author-portal
moderation status was not separately inspected.

## First-release record

Observed on **2026-11-19**:

| Item | Confirmed result |
| --- | --- |
| GitHub release | Published prerelease `v0.2.0-beta.5` |
| Actions run | `44485001929`; validation and publish jobs succeeded |
| CurseForge project | [Questie Zone Completion](https://www.curseforge.com/wow/addons/questie-zone-completion), ID `1816201` |
| CurseForge uploaded file | ID `9697007`, Beta channel, game version `1.60.1` |
| File status | **Processing** in the author portal |
| Project status | New project awaiting moderator approval |
| File dependencies | Questie and QuestieDB both shown as Required Dependency |
| Artifact verification | GitHub and the CurseForge CDN serve identical ZIP bytes; all seven runtime/license members match the validated source |

Published ZIP SHA-256:
`1dc7d985e93dfae5df1b09038273829e7211e4ad428b6c1909f07da3f7210633`.
The checksum asset and durable upload receipt match this artifact.

API acceptance and a recorded file ID do not establish public availability.
Inspect the author portal for completed processing and moderator approval before
announcing CurseForge distribution as live. Main-branch CI and the
[authenticated version preflight](https://github.com/brandonhenness/QuestieZoneCompletion/actions/runs/44484301575)
passed; the latter verified Forever version `1.60.1`, file-version ID `17053`,
and game-version type `88568`. This game-version ID is distinct from the uploaded
file ID `9697007`. Review and record
the [manual test matrix](testing.md); initial local use has been reported successful,
but the full compatibility matrix remains outstanding. Beta publication must
describe that validation limit without claiming unperformed client tests.

## Pipeline

Ordinary branch pushes and pull requests run CI only. A pushed tag runs source,
Lua 5.1, behavior, package and publisher tests before preparing an installable ZIP.
Use `vMAJOR.MINOR.PATCH-beta` for beta releases. Keep the suffix fixed and
increment the patch for compatible fixes and maintenance. Increment the minor
version for new features and reserve the major version for breaking changes.
Numbered beta suffixes are historical and fail validation for new releases.
Alpha tags use `vMAJOR.MINOR.PATCH-alpha.N` (positive `N`). Alpha and beta tags
create GitHub prereleases and use the matching CurseForge channel. Stable tags
use `vMAJOR.MINOR.PATCH` and the `release` channel.

The release job uses [BigWigsMods/packager](https://github.com/BigWigsMods/packager)
at reviewed commit `01e8631a69c69d7654c788d152630d5fed9e3812`, with uploads disabled
and `-g forever`. The packager recognizes Forever and `16???` interface values.
The addon uses the ordinary `QuestieZoneCompletion.toc` fallback filename;
`_Forever.toc` is not recognized by the inspected packager. Its
[upload implementation](https://github.com/BigWigsMods/packager/blob/01e8631a69c69d7654c788d152630d5fed9e3812/release.sh#L2889)
maps Forever to game-version **type** `88568` but can substitute another version
if an exact match is absent and retries upload POSTs. Consequently this project
uses its packaging support and a small, separately tested strict publisher for
the authenticated upload. This deliberately goes beyond the brief's fallback
condition to preserve exact version matching and safe reruns.

`tools/package.py` verifies the resulting ZIP against the manifest and source,
normalizes line endings and ZIP metadata, and writes its SHA-256 checksum. Only
the TOC, its Lua files and this project's license are included beneath
`QuestieZoneCompletion/`. The archive also includes the optional
`QuestieZoneCompletion_DaylightUI/` companion with its own TOC, tracker and
settings Lua files and this project's license. BigWigs moves that folder beside
the main addon before archive validation. Both TOCs must have matching versions
and are stamped from the validated tag. The validator checks the plugin title,
category, group, dependencies and file order. Questie and QuestieDB remain
required external dependencies. The optional companion requires DaylightUI core
for settings. Only its tracker integration needs DaylightUI's Quests module.
Neither dependency is bundled.
The **same ZIP bytes** are stored in GitHub and uploaded to CurseForge.
Rebuilding with a different compression library can produce different ZIP bytes
despite identical members and normalized metadata; use the published checksum
to verify downloads and the same toolchain when comparing rebuilt archive hashes.

`tools/publish.py` creates a draft GitHub Release, stores immutable ZIP/checksum
assets, optionally uploads to CurseForge, and then publishes the GitHub Release.
Only this job gets `contents: write`; CI and packaging get read access. Per-tag
workflow concurrency prevents cancelled or overlapping uploads.

## One-time setup

1. The WoW addon project is already created as **Questie Zone Completion**,
   slug `questie-zone-completion`, project ID **`1816201`**. Monitor its moderation
   status in the CurseForge author portal; project creation is not confirmation
   of file acceptance or public availability. The TOC includes this project's
   `X-Curse-Project-ID` for CurseForge client identification.
2. Generate an upload token on the [CurseForge author token page](https://authors.curseforge.com/account/api-tokens).
   Add it as the repository Actions secret `CF_API_TOKEN`. It is sent only in the
   `X-Api-Token` header; never put it in command-line arguments or tracked files.
3. Set Actions repository variables:

   | Variable | Value |
   | --- | --- |
   | `CF_PROJECT_ID` | `1816201` |
   | `CF_GAME_VERSION_ID` | `17053`, authenticated mapping for Forever `1.60.1` |
   | `CF_PUBLISH_ENABLED` | `true` when CurseForge is ready; otherwise leave unset |
   | `RELEASE_ENABLED` | `true` after validation results and release notes are reviewed; otherwise leave unset |

4. Verify the current client with `select(4, GetBuildInfo())`, currently targeted
   as `16001`. Confirm the supported Questie/QuestieDB builds and run the manual
   matrix where available. Record actual results, versions and outstanding checks
   in `docs/testing.md`; use the beta channel while wider validation remains pending.
5. Run the **CurseForge preflight** workflow from the repository's GitHub Actions
   page using **Run workflow**. This manually dispatched workflow is read-only:
   it uses `CF_API_TOKEN` to verify the exact live Forever mapping and prints only
   the public version record. It does not create a release or upload a file.
   [The successful setup run](https://github.com/brandonhenness/QuestieZoneCompletion/actions/runs/44484301575)
   confirmed `id: 17053`, `name: "1.60.1"`, and `gameVersionTypeID: 88568`.

   For a local check with the token already in your process environment, run:

   ```powershell
   python tools/publish.py --list-versions
   ```

   After changing the target client interface, rerun preflight and review its
   unique matching record before updating `CF_GAME_VERSION_ID`. The upload job
   **rechecks the exact type, name and configured ID every time**, with no
   fallback to a different client or version. Keep the mapping separate from
   project ID `1816201`; these IDs identify different objects.
6. Ensure repository Actions can create releases. Restrict release-tag creation
   to maintainers using repository rules where available. No personal GitHub
   token is needed; the job uses `GITHUB_TOKEN`.

Leaving `RELEASE_ENABLED` unset still builds tagged workflow artifacts for
review. Leaving only `CF_PUBLISH_ENABLED` unset allows GitHub-only releases.
Enabling CurseForge with missing credentials/project/version configuration fails
before creating the GitHub draft, rather than silently skipping the upload.

## Release checklist

1. Update runtime source and the concise README; document integration changes,
   compatibility limitations and manual results. Review dependencies and licenses.
   For player-facing changes, update the [CurseForge project description](curseforge-description.md)
   and apply it through the author portal. The tag workflow publishes file notes separately.
2. Update both addon manifests and add a matching version heading to
   `CHANGELOG.md`, e.g. `## 0.2.1-beta`. The publisher sends that section to
   both services. Retain the beta channel while broader in-game validation remains outstanding.
3. Run local checks:

   ```powershell
   python tools/package.py
   lua5.1 tests/run.lua
   python -m unittest discover -s tests -p 'test_*.py' -v
   python tools/package.py --version v0.2.1-beta --output dist/QuestieZoneCompletion-v0.2.1-beta-forever.zip
   ```

   Lua executable names vary locally. CI additionally compiles every Lua file
   using `luac5.1 -p`. `python` must be 3.10 or newer; CI uses 3.14.
4. Commit the reviewed changes, then create and push the deliberate version tag:

   ```powershell
   git tag -a v0.2.1-beta -m 'Questie Zone Completion 0.2.1-beta'
   git push origin v0.2.1-beta
   ```

5. Inspect Actions validation, archive contents, SHA-256 and the GitHub Release.
   For CurseForge, inspect the returned file ID, moderation status, Forever
   version, release channel and required `questie` / `questiedb` relations.
   A returned file ID confirms API acceptance; moderation/public availability
   still needs inspection. Install the published artifact for a smoke test.

## Reruns and interrupted uploads

Published ZIP/checksum assets are immutable. A rerun reuses matching assets and
refuses to overwrite different bytes. Never move an existing release tag.

Immediately before the single CurseForge POST, the publisher creates the GitHub
asset `curseforge-upload-intent.json`. After a positive API file ID, it stores
`curseforge-upload-receipt.json`, containing that ID and the tag, artifact hash,
project, game-version mapping and channel. A matching receipt lets reruns finish
without another POST. POST requests are never automatically retried.

An intent without a receipt is deliberately an actionable failure: the API might
have accepted an upload before a response or receipt was lost. Inspect the
CurseForge project and Actions logs before changing anything:

- If no upload was accepted, delete **only** the orphaned intent asset from the
  GitHub draft and rerun the failed workflow. Confirm absence with CurseForge
  support if the API outcome remains uncertain.
- If the exact file was accepted, verify its artifact/hash, mapping and channel,
  then attach `curseforge-upload-receipt.json` manually. Copy the intent object
  unchanged as the `identity` value and use the confirmed numeric `fileID`:

  ```json
  {"identity": {"...": "exact object from the intent asset"}, "fileID": 123456}
  ```

  Replace the illustrated object and ID with the real verified values. Rerun the
  workflow; it validates the receipt before finishing. Do not delete the intent
  merely to bypass an uncertain upload.

If finalizing the GitHub Release fails after the receipt was stored, rerun
normally. The receipt prevents another CurseForge upload. Upload errors are
reported without dumping credentials or arbitrary server response bodies.

The upload contract follows the official
[CurseForge Upload API](https://support.curseforge.com/support/solutions/articles/9000197321-curseforge-upload-api).
The live WoW versions endpoint is `/api/game/wow/versions`, as used by the pinned
packager. The upload endpoint is `/api/projects/{projectId}/upload-file` with
`metadata` and `file` multipart fields. No project, token, or successful external
publication is assumed by the repository.
