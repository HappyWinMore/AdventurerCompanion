# Adventurer Companion — developer testing

Copyright © 2026 HappyWinMore. All rights reserved.

## Batch 1: offline testing infrastructure

This is a development checkpoint based on v0.5.0, not a new public release.
No version number, SavedVariables names, artwork, library code, UI layout or
normal game behaviour has been changed. There are no new gameplay features
in this batch.

### Local checks (Windows / PowerShell)

From the project root in IntelliJ IDEA, with Lua for Windows 5.1 installed:

```powershell
.\tools\Validate-Lua.ps1
lua .\tests\RunTests.lua
git diff --check
git status --short
```

Check that the compiler and interpreter report Lua 5.1. A nonzero exit code
indicates a failure; do not ignore it. Expected baseline: 22 Lua files compile
and 84 Lua tests pass.

Optional local packaging checks require Python 3.9 or later (standard library
only; use `python` or `py -3`, depending on your Windows installation):

```powershell
python .\tests\PackageTest.py
python .\tools\Package-Addon.py
```

The five Python tests verify archive contents, tag/TOC version mismatches,
missing modules, missing nested XML dependencies and inclusion of future TOC
modules. The second command writes a local, verified ZIP under the ignored
`dist/` directory. It does not upload or publish anything.

### What the Lua tests cover

- Existing test runner assertions, SavedVariables initialisation, valid settings
  preservation, unrelated ADDON_LOADED events and invalid settings containers.
- Syndicator database access, invalid containers, reference identity and
  changes to the original or replaced database.
- Character identity (exact, realm/normalized realm and Forever split names),
  ambiguous identities and malformed character records.
- Forever trait-node talent point accounting, deduplication, no points, ties,
  incomplete data, legacy talent tabs/ranks and specialization fallback.
- Profession collection, sparse API returns, rank/max rank, missing APIs and
  malformed or incomplete entries.
- Main addon loaded in actual TOC order with simulated WoW globals, including
  collection events, alternate snapshots, slash commands, dropdown selection,
  equipment refresh, tooltip and shift-click link callbacks, settings
  navigation, minimap state, DataBroker registration and optional Ellesmere
  callback, keybinding capture/conflict/combat/cancel/clear and drag handlers.
- Regression checks for invalid character details and item quality.

The simulator is deliberately limited to the calls used by Adventurer
Companion. Unknown frame methods are not silently accepted.

### Corrections demonstrated by failing regression tests

1. Syndicator's invalid Characters container now returns an empty table.
   A valid character table is still returned by reference, without copying.
2. Identity matching ignores malformed character details rather than indexing
   a scalar value.
3. The viewer handles non-table character details and does not try to compare
   a nonnumeric item quality with a number.

The duplicate unreachable os.exit call in the test runner was also removed.

### Continuous integration

The Offline Tests workflow runs Lua 5.1 compilation, Lua regression tests and
Python packaging tests on branch pushes, pull requests and manual dispatches.
It has read-only permissions and does not publish anything.

The existing tag-triggered release workflow performs the same checks before
building and publishing. The packaging script includes runtime files listed in
the TOC, follows XML Script/Include references, preserves the bundled library
and licence files, and excludes tests, tools, screenshots and IDE configuration.
It checks each archived file against the source. A release tag must still
match the TOC version.

### Still requires actual game testing

Offline tests do not prove real UI appearance, template behaviour, secure
execution or taint, client API signatures, actual SavedVariables persistence,
interaction with installed third-party addons, or the behaviour of the
Forever client. Third-party library calls are mocked, not executed in the
simulated client. Actual compilation here used an embedded Lua 5.1 runtime;
the Windows PowerShell validator and GitHub Actions have not been executed
in their respective environments.

Before tagging or releasing, repeat the existing in-game regression checklist:
logged-in character and alt selection, correct class/race/level/talents/
professions, equipment and empty slots, tooltip and shift-click linking,
dropdown click area and single arrow, Ellesmere skin, broker and minimap clicks,
minimap preference, keybinding assignment/clear, Escape, dragging, /ac and
/acdebug, snapshot persistence after exit/restart, and zero Lua runtime errors.
Do not treat the simulated tests as a substitute for that final game check.

### Next development batch

Continue the modular architecture and integrations once this patch is reviewed.
Character Exchange, protected quest hand-ins, shared notes, gear and
craftable-upgrade discovery, manual mail preparation, and skills/trainer
navigation remain separate future work. Sending mail always requires the
player's final Send action.
