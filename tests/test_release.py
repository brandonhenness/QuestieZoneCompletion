"""Offline regression tests for release integrity and ambiguous upload recovery."""

import copy
import contextlib
import hashlib
import io
import json
import tempfile
import unittest
import zipfile
from pathlib import Path
from unittest.mock import patch

from tools import package, publish


# Keep this fixture independent of the packager's load-order contract.
COMPANION_FILES = {
    "DaylightIntegration.lua": b"local bridge = {}\n",
    "DaylightSettings.lua": b"local settings = {}\n",
    "DaylightJournal.lua": b"local journal = {}\n",
    "DaylightStyle.lua": b"local style = {}\n",
}


def source(root: Path):
    (root / package.TOC).write_text("\n".join([
        "## Interface: 16001", "## Title: Questie Zone Completion", "## Version: 0.1.0",
        "## OptionalDeps: Questie, QuestieDB, DaylightUI, DaylightUI_Quests",
        "## SavedVariablesPerCharacter: QuestieZoneCompletionDB",
        "Config.lua", "Core.lua", "",
    ]), encoding="utf-8")
    (root / "Config.lua").write_text("local config = {}\n", encoding="utf-8")
    (root / "Core.lua").write_text("local core = {}\n", encoding="utf-8")
    (root / "LICENSE").write_text("Test license\n", encoding="utf-8")
    (root / "secret.env").write_text("never packaged", encoding="utf-8")


def companion_source(root: Path):
    companion = root / package.COMPANION
    companion.mkdir()
    (companion / f"{package.COMPANION}.toc").write_text("\n".join([
        "## Interface: 16001", "## Title: Questie Zone Completion (DaylightUI Plugin)", "## Version: 0.1.0",
        "## Dependencies: QuestieZoneCompletion, DaylightUI", "## LoadOnDemand: 1",
        "## Category: DaylightUI Plugins", f"## Group: {package.COMPANION}",
        *COMPANION_FILES, "",
    ]), encoding="utf-8")
    for name, data in COMPANION_FILES.items():
        (companion / name).write_bytes(data)
    (companion / "LICENSE").write_bytes((root / "LICENSE").read_bytes())
    return companion


class PackageTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        source(self.root)

    def test_channels_are_deliberate(self):
        for tag, channel in [("v1.2.3", "release"), ("v0.1.0-alpha.1", "alpha"), ("v0.2.1-beta", "beta"), ("0.2.1-beta", "beta")]:
            self.assertEqual(package.release_type(tag), channel)
        for tag in ("v01.0.0", "v1.0.0-rc.1", "v1.0.0-alpha.0", "v0.2.1-beta.1",
                    "v0.2.1-beta.", "v1.0.0; echo token", "main"):
            with self.assertRaises(ValueError):
                package.release_type(tag)

    def test_zip_is_runtime_only_and_reproducible_across_line_endings(self):
        first = self.root / "a.zip"
        second = self.root / "b.zip"
        package.build(self.root, first, "v0.1.1-beta")
        (self.root / "Config.lua").write_bytes(b"local config = {}\r\n")
        package.build(self.root, second, "v0.1.1-beta")
        self.assertEqual(first.read_bytes(), second.read_bytes())
        contents = package.validate_zip(first, self.root, "v0.1.1-beta")
        self.assertEqual(len(contents), 4)
        self.assertIn(b"## Version: 0.1.1-beta", contents[package.ADDON + "/" + package.TOC])
        self.assertNotIn(package.ADDON + "/secret.env", contents)

    def test_extra_and_missing_archive_files_fail_closed(self):
        archive = self.root / "extra.zip"
        package.build(self.root, archive)
        with zipfile.ZipFile(archive, "a") as zipped:
            zipped.writestr(package.ADDON + "/secret.env", "no")
        with self.assertRaisesRegex(ValueError, "unexpected"):
            package.validate_zip(archive, self.root)
        with zipfile.ZipFile(archive, "w") as zipped:
            zipped.writestr(package.ADDON + "/Core.lua", "local core = {}\n")
        with self.assertRaisesRegex(ValueError, "Missing archive entries"):
            package.validate_zip(archive, self.root)

    def test_modified_runtime_file_is_rejected(self):
        archive = self.root / "modified.zip"
        package.build(self.root, archive)
        (self.root / "Core.lua").write_text("error('changed')\n", encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "differs"):
            package.validate_zip(archive, self.root)

    def test_source_rejects_unverified_interface_missing_dependency_and_traversal(self):
        toc = self.root / package.TOC
        original = toc.read_text(encoding="utf-8")
        for old, new in [("16001", "11508"), ("Questie, QuestieDB", "Questie"),
                         ("Config.lua", "../Config.lua"), ("Config.lua", "./Config.lua")]:
            toc.write_text(original.replace(old, new), encoding="utf-8")
            with self.assertRaises(ValueError):
                package.validate_source(self.root)
        toc.write_text(original, encoding="utf-8")

    def test_bigwigs_zip_normalization_produces_local_build_bytes(self):
        original, normalized, local = [self.root / name for name in ("original.zip", "normal.zip", "local.zip")]
        # BigWigs leaves a literal playable-source version unchanged on beta
        # tags; normalization must stamp it before comparison and ZIP writing.
        package.build(self.root, original)
        with zipfile.ZipFile(original) as zipped:
            self.assertIn(b"## Version: 0.1.0\n", zipped.read(package.ADDON + "/" + package.TOC))
        with self.assertRaisesRegex(ValueError, "differs"):
            package.validate_zip(original, self.root, "v0.1.1-beta")
        package.build(self.root, normalized, "v0.1.1-beta", source_zip=original)
        package.build(self.root, local, "v0.1.1-beta")
        self.assertEqual(normalized.read_bytes(), local.read_bytes())
        with zipfile.ZipFile(normalized) as zipped:
            self.assertIn(b"## Version: 0.1.1-beta\n", zipped.read(package.ADDON + "/" + package.TOC))
        package.validate_zip(normalized, self.root, "v0.1.1-beta")

    def test_optional_companion_installs_as_a_sibling_and_both_versions_are_stamped(self):
        companion = companion_source(self.root)
        (companion / "secret.env").write_text("never packaged either", encoding="utf-8")
        archive = self.root / "companion.zip"
        package.build(self.root, archive, "v0.1.2-beta")
        contents = package.validate_zip(archive, self.root, "v0.1.2-beta")
        self.assertEqual(len(contents), 10)
        for name, data in COMPANION_FILES.items():
            self.assertEqual(contents[f"{package.COMPANION}/{name}"], data)
        self.assertEqual({name.split("/")[0] for name in contents}, {package.ADDON, package.COMPANION})
        for name in [f"{package.ADDON}/{package.TOC}", package.COMPANION_TOC]:
            self.assertIn(b"## Version: 0.1.2-beta\n", contents[name])
        self.assertEqual(contents[f"{package.ADDON}/LICENSE"], contents[f"{package.COMPANION}/LICENSE"])
        self.assertNotIn(f"{package.COMPANION}/secret.env", contents)
        self.assertFalse(any(name.startswith(f"{package.ADDON}/{package.COMPANION}/") for name in contents))

    def test_companion_manifest_contract_rejects_wrong_dependencies_interface_version_and_load_order(self):
        companion_source(self.root)
        toc = self.root / package.COMPANION_TOC
        original = toc.read_text(encoding="utf-8")
        changes = [
            ("16001", "11508"), ("## Version: 0.1.0", "## Version: 0.1.1"),
            (" (DaylightUI Plugin)", ""), ("## Dependencies:", "## OptionalDeps:"),
            ("QuestieZoneCompletion, DaylightUI", "QuestieZoneCompletion"),
            ("QuestieZoneCompletion, DaylightUI", "DaylightUI"),
            ("QuestieZoneCompletion, DaylightUI", "QuestieZoneCompletion, DaylightUI, DaylightUI_Quests"),
            ("## LoadOnDemand:", "## RequiredDeps: UnrelatedDependency\n## LoadOnDemand:"),
            ("## LoadOnDemand: 1", "## LoadOnDemand: 0"),
            *((name, "") for name in COMPANION_FILES),
            ("DaylightIntegration.lua\nDaylightSettings.lua", "DaylightSettings.lua\nDaylightIntegration.lua"),
            ("DaylightSettings.lua\nDaylightJournal.lua", "DaylightJournal.lua\nDaylightSettings.lua"),
            ("DaylightJournal.lua\nDaylightStyle.lua", "DaylightStyle.lua\nDaylightJournal.lua"),
            ("DaylightIntegration.lua", "Core.lua\nDaylightIntegration.lua"),
            ("DaylightIntegration.lua", "../DaylightIntegration.lua"),
            ("DaylightIntegration.lua", "./DaylightIntegration.lua"),
            ("## Category: DaylightUI Plugins", "## Category: Unrelated"),
            ("## Category: DaylightUI Plugins", ""),
            (f"## Group: {package.COMPANION}", "## Group: DaylightUI"),
            (f"## Group: {package.COMPANION}", ""),
        ]
        for before, after in changes:
            with self.subTest(change=(before, after)):
                toc.write_text(original.replace(before, after), encoding="utf-8")
                with self.assertRaises(ValueError):
                    package.validate_source(self.root)
        toc.write_text(original, encoding="utf-8")

    def test_companion_directory_requires_all_runtime_files_and_our_license(self):
        companion = companion_source(self.root)
        for name in [f"{package.COMPANION}.toc", *COMPANION_FILES, "LICENSE"]:
            with self.subTest(missing=name):
                path = companion / name
                original = path.read_bytes()
                path.unlink()
                with self.assertRaises(ValueError):
                    package.validate_source(self.root)
                path.write_bytes(original)
        (companion / "LICENSE").write_text("A third-party license", encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "project's license"):
            package.validate_source(self.root)

    def test_existing_non_directory_companion_path_fails_closed(self):
        (self.root / package.COMPANION).write_text("not an addon folder", encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "companion directory"):
            package.validate_source(self.root)

    def test_main_addon_cannot_require_daylightui_or_its_quests_module(self):
        toc = self.root / package.TOC
        original = toc.read_text(encoding="utf-8")
        for name in ["DaylightUI", "DaylightUI_Quests"]:
            with self.subTest(name=name):
                toc.write_text(original + f"## Dependencies: {name}\n", encoding="utf-8")
                with self.assertRaisesRegex(ValueError, "must remain optional"):
                    package.validate_source(self.root)

    def test_main_addon_cannot_create_a_dependency_cycle_or_load_the_optional_bridge_directly(self):
        companion_source(self.root)
        toc = self.root / package.TOC
        original = toc.read_text(encoding="utf-8")
        for text in [original.replace("Questie, QuestieDB", f"Questie, QuestieDB, {package.COMPANION}"),
                     original.replace("Config.lua", f"{package.COMPANION}/DaylightIntegration.lua")]:
            with self.subTest(manifest=text):
                toc.write_text(text, encoding="utf-8")
                with self.assertRaisesRegex(ValueError, "optional companion"):
                    package.validate_source(self.root)
        toc.write_text(original, encoding="utf-8")

    def test_companion_archive_rejects_nested_install_traversal_and_unrelated_addons(self):
        companion_source(self.root)
        valid = self.root / "valid.zip"
        package.build(self.root, valid)
        for entry in [f"{package.ADDON}/{package.COMPANION}/DaylightIntegration.lua",
                      f"{package.COMPANION}/../LICENSE", "DaylightUI/API.lua", f"{package.COMPANION}/secret.env"]:
            with self.subTest(entry=entry):
                archive = self.root / "invalid.zip"
                archive.write_bytes(valid.read_bytes())
                with zipfile.ZipFile(archive, "a") as zipped:
                    zipped.writestr(entry, "not authorized runtime")
                with self.assertRaisesRegex(ValueError, "unexpected archive entry"):
                    package.validate_zip(archive, self.root)

    def test_missing_or_modified_companion_archive_runtime_is_rejected(self):
        companion_source(self.root)
        original = self.root / "original.zip"
        package.build(self.root, original)
        contents = package.validate_zip(original, self.root)
        for name in COMPANION_FILES:
            entry = f"{package.COMPANION}/{name}"
            for missing in [True, False]:
                with self.subTest(entry=entry, missing=missing):
                    archive = self.root / "changed.zip"
                    altered = dict(contents)
                    if missing:
                        altered.pop(entry)
                    else:
                        altered[entry] = b"error('modified plugin')\n"
                    package.write_zip(archive, altered)
                    with self.assertRaisesRegex(ValueError, "Missing archive entries" if missing else "differs"):
                        package.validate_zip(archive, self.root)

    def test_bigwigs_sibling_companion_normalization_matches_local_build(self):
        companion = companion_source(self.root)
        original, normalized, local = [self.root / name for name in ("original.zip", "normal.zip", "local.zip")]
        package.build(self.root, original)
        with self.assertRaisesRegex(ValueError, "differs"):
            package.validate_zip(original, self.root, "v0.1.3-beta")
        package.build(self.root, normalized, "v0.1.3-beta", source_zip=original)
        for name, data in COMPANION_FILES.items():
            (companion / name).write_bytes(data.replace(b"\n", b"\r\n"))
        package.build(self.root, local, "v0.1.3-beta")
        self.assertEqual(normalized.read_bytes(), local.read_bytes())
        package.validate_zip(normalized, self.root, "v0.1.3-beta")


class FakeGitHub:
    def __init__(self):
        self.stored = {}
        self.created = False
        self.finished = False
        self.fail_receipt = False
        self.fail_finish = False

    def release(self, tag, changelog, channel):
        self.created = True
        return {"id": 1, "tag_name": tag}

    def find_asset(self, release, name):
        return {"name": name} if name in self.stored else None

    def read_asset(self, asset):
        return self.stored[asset["name"]]

    def put_asset(self, release, name, data, content_type="application/json", *, exclusive=False):
        if self.fail_receipt and name.endswith("receipt.json"):
            raise RuntimeError("Simulated GitHub interruption")
        if name in self.stored and (exclusive or self.stored[name] != data):
            raise RuntimeError("Immutable asset collision")
        self.stored[name] = data

    def finish(self, release, channel):
        if self.fail_finish:
            raise RuntimeError("Simulated GitHub finalize interruption")
        self.finished = True


class PublisherTests(unittest.TestCase):
    VERSIONS = [{"id": 17053, "gameVersionTypeID": 88568, "name": "1.60.1"}]

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.archive = Path(self.temp.name) / "QuestieZoneCompletion-v0.1.0-forever.zip"
        self.archive.write_bytes(b"exact validated zip bytes")
        self.github = FakeGitHub()
        self.posts = []
        self.response = {"id": 42}
        self.output = contextlib.redirect_stdout(io.StringIO())
        self.output.__enter__()
        self.addCleanup(self.output.__exit__, None, None, None)

    def transport(self, url, **kwargs):
        if kwargs.get("method", "GET") == "POST":
            self.posts.append((url, kwargs))
            return self.response
        return copy.deepcopy(self.VERSIONS)

    def run_publish(self, **kwargs):
        with patch("tools.publish.request", side_effect=self.transport):
            publish.publish(self.github, "v0.1.0", self.archive, "Release notes", cf_token="secret",
                            cf_project=123, cf_version=17053, **kwargs)

    def test_beta_upload_uses_the_tag_and_only_its_release_notes(self):
        tag = "v0.2.1-beta"
        changelog = "# Changelog\n\n## 0.2.1-beta\n\nCurrent notes.\n\n## 0.2.0-beta.17\n\nPrevious notes."
        notes = publish.release_notes(changelog, tag)
        self.assertEqual(notes, "Current notes.")
        with patch("tools.publish.request", side_effect=self.transport):
            publish.publish(self.github, tag, self.archive, notes, cf_token="secret", cf_project=123, cf_version=17053)
        self.assertIn(b'"releaseType": "beta"', self.posts[0][1]["data"])
        self.assertIn(b"Current notes.", self.posts[0][1]["data"])
        self.assertNotIn(b"Previous notes.", self.posts[0][1]["data"])
        receipt = json.loads(self.github.stored["curseforge-upload-receipt.json"])
        self.assertEqual(receipt["identity"]["tag"], tag)
        self.assertEqual(receipt["identity"]["releaseType"], "beta")

    def test_exact_artifact_upload_and_confirmed_rerun_skips_post(self):
        self.run_publish()
        self.run_publish()
        self.assertEqual(len(self.posts), 1)
        self.assertIn(self.archive.read_bytes(), self.posts[0][1]["data"])
        self.assertIn(b'"gameVersions": [\n    17053', self.posts[0][1]["data"])
        self.assertEqual(self.github.stored[self.archive.name], self.archive.read_bytes())
        receipt = json.loads(self.github.stored["curseforge-upload-receipt.json"])
        self.assertEqual(receipt["fileID"], 42)
        self.assertEqual(receipt["identity"]["sha256"], hashlib.sha256(self.archive.read_bytes()).hexdigest())
        self.assertTrue(self.github.finished)

    def test_ambiguous_response_creates_intent_and_prevents_reupload(self):
        self.response = {}
        with self.assertRaisesRegex(RuntimeError, "did not confirm"):
            self.run_publish()
        with self.assertRaisesRegex(RuntimeError, "intent exists"):
            self.run_publish()
        self.assertEqual(len(self.posts), 1)
        self.assertFalse(self.github.finished)

    def test_receipt_persistence_failure_prevents_duplicate(self):
        self.github.fail_receipt = True
        with self.assertRaisesRegex(RuntimeError, "interruption"):
            self.run_publish()
        self.github.fail_receipt = False
        with self.assertRaisesRegex(RuntimeError, "intent exists"):
            self.run_publish()
        self.assertEqual(len(self.posts), 1)

    def test_finalize_failure_can_resume_without_uploading_twice(self):
        self.github.fail_finish = True
        with self.assertRaisesRegex(RuntimeError, "interruption"):
            self.run_publish()
        self.github.fail_finish = False
        self.run_publish()
        self.assertEqual(len(self.posts), 1)
        self.assertTrue(self.github.finished)

    def test_changed_artifact_is_never_overwritten(self):
        self.run_publish()
        self.archive.write_bytes(b"different artifact")
        with self.assertRaisesRegex(RuntimeError, "collision"):
            self.run_publish()
        self.assertEqual(len(self.posts), 1)

    def test_forever_mapping_must_be_exact_unique_and_approved(self):
        for versions, approved in [([], 17053), (self.VERSIONS * 2, 17053), (self.VERSIONS, 999),
                                   ([{"id": 17053, "gameVersionTypeID": 517, "name": "1.60.1"}], 17053)]:
            with self.assertRaises(ValueError):
                publish.forever_version(versions, approved)
        self.assertEqual(publish.forever_version(self.VERSIONS, 17053)["id"], 17053)

    def test_disabled_curseforge_uses_no_network(self):
        with patch("tools.publish.request") as network:
            publish.publish(self.github, "v0.1.1-beta", self.archive, "Notes")
            network.assert_not_called()
        self.assertNotIn("curseforge-upload-intent.json", self.github.stored)

    def test_incomplete_cf_configuration_fails_before_github_mutation(self):
        with self.assertRaises(ValueError):
            publish.publish(self.github, "v0.1.0", self.archive, "Notes", cf_project=0)
        self.assertFalse(self.github.created)

    def test_exclusive_intent_creation_never_reuses_existing_intent(self):
        github = publish.GitHub("owner/repository", "secret")
        with patch.object(github, "find_asset") as find, patch("tools.publish.request", side_effect=RuntimeError("HTTP 422")):
            with self.assertRaisesRegex(RuntimeError, "422"):
                github.put_asset({"id": 1}, "curseforge-upload-intent.json", b"{}", exclusive=True)
            find.assert_not_called()

    def test_invalid_version_response_fails_before_any_publication(self):
        with patch("tools.publish.request", return_value={"errorMessage": "not a version list"}):
            with self.assertRaisesRegex(ValueError, "game-version list"):
                publish.publish(self.github, "v0.1.0", self.archive, "Notes", cf_token="secret", cf_project=123, cf_version=17053)
        self.assertFalse(self.github.created)


if __name__ == "__main__":
    unittest.main()
