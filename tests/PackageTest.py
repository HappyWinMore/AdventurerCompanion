# Adventurer Companion
# Copyright (c) 2026 HappyWinMore
# All rights reserved.
"""Offline regression tests for release packaging (Python standard library)."""
from pathlib import Path
import runpy
import shutil
import tempfile
import unittest
import zipfile

ROOT = Path(__file__).resolve().parent.parent
package = runpy.run_path(str(ROOT / "tools" / "Package-Addon.py"))
build = package["build"]
runtime_files = package["runtime_files"]


class PackageTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.out = Path(self.temp.name) / "dist"

    def test_archive_contains_runtime_modules_and_excludes_dev_files(self):
        archive = build(ROOT, self.out)
        with zipfile.ZipFile(archive) as z:
            names = set(z.namelist())
            for path in (
                "Core/Settings.lua", "Data/Syndicator.lua", "Data/Characters.lua",
                "Data/Talents.lua", "Data/Professions.lua", "UI/SettingsWindow.lua",
                "UI/CharacterViewer.lua", "UI/Windows.lua", "UI/NoteEditor.lua", "AdventurerCompanion.lua",
                "Data/Metadata.lua", "Core/Collection.lua", "Core/Commands.lua",
                "Integrations/DataBroker.lua", "Integrations/Ellesmere.lua",
                "Data/Items.lua", "Data/Inventory.lua", "Data/ExchangeStore.lua",
                "Data/Exchange.lua", "UI/ExchangePanel.lua", "Integrations/ProtectedTooltips.lua",
                "Data/Training.lua", "Data/NoteScopes.lua", "Data/Gear.lua", "Data/Recipes.lua", "Data/Upgrades.lua", "UI/UpgradeSlots.lua",
                "Data/MailStore.lua", "Data/MailPlan.lua", "Data/MailDispatch.lua",
                "Integrations/MailClient.lua", "UI/MailPanel.lua",
                "Data/Destinations.lua", "Data/NoteAttachments.lua", "Data/WeaponTrainers.lua",
                "Data/AdventureRecipes.lua", "Integrations/Navigation.lua",
                "UI/TrainingPanel.lua", "UI/AdventureNotes.lua",
                "AdventurerCompanion.toc", "Bindings.xml", "assets/minimap-icon.tga",
                "libs/LibDBIcon-1.0/LibStub/LibStub.lua",
                "libs/LibDBIcon-1.0/CallbackHandler-1.0/CallbackHandler-1.0.lua",
                "libs/LibDBIcon-1.0/LibDataBroker-1.1/LibDataBroker-1.1.lua",
                "libs/LibDBIcon-1.0/LibDBIcon-1.0/LibDBIcon-1.0.lua",
                "LICENSE.txt", "LICENSE-WoWSims.txt", "THIRD-PARTY-LICENSES.md",
            ):
                self.assertIn("AdventurerCompanion/" + path, names)
            for path in names:
                self.assertNotIn(path.split("/")[1], (
                    "tests", "tools", ".git", ".github", ".idea", ".emmyrc.json",
                    "screenshots", "AC_DATA.lua", "AC_SETTINGS.lua", "AC_EXCHANGE.lua", "AC_MAIL_DISPATCH.lua",
                ))
            self.assertIsNone(z.testzip())

    def test_mismatching_version_fails(self):
        with self.assertRaises(ValueError):
            build(ROOT, self.out, "999.0.0")

    def copy_runtime(self):
        root = Path(self.temp.name) / "project"
        _, files = runtime_files(ROOT)
        for path in files:
            target = root / path
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT / path, target)
        return root

    def test_missing_module_fails(self):
        root = self.copy_runtime()
        (root / "Data" / "Characters.lua").unlink()
        with self.assertRaises(FileNotFoundError):
            build(root, self.out)

    def test_missing_integration_module_fails(self):
        root = self.copy_runtime()
        (root / "Integrations" / "DataBroker.lua").unlink()
        with self.assertRaises(FileNotFoundError):
            build(root, self.out)

    def test_missing_exchange_module_fails(self):
        root = self.copy_runtime()
        (root / "Data" / "Exchange.lua").unlink()
        with self.assertRaises(FileNotFoundError):
            build(root, self.out)

    def test_missing_upgrade_module_fails(self):
        root = self.copy_runtime()
        (root / "Data" / "Upgrades.lua").unlink()
        with self.assertRaises(FileNotFoundError):
            build(root, self.out)

    def test_missing_mail_module_fails(self):
        root = self.copy_runtime()
        (root / "Data" / "MailDispatch.lua").unlink()
        with self.assertRaises(FileNotFoundError):
            build(root, self.out)

    def test_missing_adventure_module_fails(self):
        root = self.copy_runtime()
        (root / "Integrations" / "Navigation.lua").unlink()
        with self.assertRaises(FileNotFoundError):
            build(root, self.out)

    def test_missing_xml_dependency_fails(self):
        root = self.copy_runtime()
        (root / "libs" / "LibDBIcon-1.0" / "LibStub" / "LibStub.lua").unlink()
        with self.assertRaises(FileNotFoundError):
            build(root, self.out)

    def test_new_toc_module_is_included(self):
        root = self.copy_runtime()
        (root / "Data" / "Future.lua").write_text("return true\n", encoding="utf-8")
        with (root / "AdventurerCompanion.toc").open("a", encoding="utf-8") as toc:
            toc.write("\nData\\Future.lua\n")
        archive = build(root, self.out)
        with zipfile.ZipFile(archive) as z:
            self.assertIn("AdventurerCompanion/Data/Future.lua", z.namelist())


if __name__ == "__main__":
    unittest.main(verbosity=2)
