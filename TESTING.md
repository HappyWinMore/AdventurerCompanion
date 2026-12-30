# Adventurer Companion — developer testing

Copyright © 2026 HappyWinMore. All rights reserved.

## Development checkpoint: Batch 7e AC-005 implemented

The latest baseline is 61 Lua files, 334 Lua tests and 10 Python packaging
tests. Older batch sections below document historical behaviours; the
Batch 7e checklist supersedes independent Bookmarks window checks.

### Earlier Batch 4 baseline

This is a development checkpoint based on v0.5.0, not a new public release.
Batch 1 introduced the offline testing infrastructure and fixed release
packaging. Batch 2 separated the remaining core responsibilities. Batch 3
implements the collapsible Character Exchange drawer, account-wide ledger,
protected quest items, shared notes and DataBroker summary. AC_EXCHANGE is
a new SavedVariables table; the existing AC_DATA and AC_SETTINGS layouts,
version, artwork and bundled library code remain unchanged. Batch 4 adds
positive learned weapon/armor skill metadata, slot-level bag/craft upgrade
recommendations and explicit queue/material-request actions. The recipe
catalogue is transient only. No automatic mailing or crafting is performed.

See ARCHITECTURE.md for module boundaries and EXCHANGE.md and UPGRADES.md
for usage and specific live-client acceptance tests.

### Local checks (Windows / PowerShell)

From the project root in IntelliJ IDEA, with Lua for Windows 5.1 installed:

```powershell
.\tools\Validate-Lua.ps1
lua .\tests\RunTests.lua
git diff --check
git status --short
```

Check that the compiler and interpreter report Lua 5.1. A nonzero exit code
indicates a failure; do not ignore it. Expected Batch 4 baseline: 44 Lua files compile
and 203 Lua tests pass.

Optional local packaging checks require Python 3.9 or later (standard library
only; use `python` or `py -3`, depending on your Windows installation):

```powershell
python .\tests\PackageTest.py
python .\tools\Package-Addon.py
```

The eight Python tests verify archive contents, tag/TOC version mismatches,
missing data/integration/Exchange/upgrade modules, missing nested XML dependencies and
inclusion of future TOC modules. The second command writes a local, verified ZIP under the ignored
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
- Batch 2: isolated metadata collection, preservation of existing SavedVariables
  record identity, invalid player levels, incomplete reads, event registration,
  missing timer/event APIs and collection without UI refresh at logout.
- Controller selection notifications, unsubscribe behaviour, vanished
  characters, current/selected-alt separation, native slash and binding names,
  settings initialization timing, independent late LDB/LibDBIcon availability,
  tooltip/click semantics and idempotent optional skin registration.
- Batch 3: account-wide schema initialization and reload, corrupted/unknown
  schema preservation, identity/quantity checks, live and saved stock,
  duplicate requests, cross-sender/recipient reservations, exact variants and
  generic allocation, partial manual reconciliation, fail-closed protection,
  shared notes, drawer geometry, grid expansion, input/drag paths, explicit
  confirmations, current-versus-selected alt routing and modern/legacy
  protected-item tooltip callbacks. Broker summaries use the existing launcher.
- Batch 4: 42 additional tests for training collection, conservative armor
  progression, weapon/dual-wield compatibility, paired slots, exact random
  variants, unknown item/alt data, weighted stats and weapon DPS, tooltip
  restrictions, protected/bound/reserved stock and stale queue actions.
  Recipe tests cover current-player/own-profession identity, deterministic
  recipes, linked/guild exclusion, session cache, material aggregation,
  protection, reservation accounting and duplicate-safe material requests.
  UI tests cover selection, slot attachment, mode toggling, tooltips,
  modifier clicks, protection refresh and coalesced bag events.

The simulator is deliberately limited to the calls used by Adventurer
Companion. Unknown frame methods are not silently accepted.

### Batch 1 corrections demonstrated by failing regression tests

1. Syndicator's invalid Characters container now returns an empty table.
   A valid character table is still returned by reference, without copying.
2. Identity matching ignores malformed character details rather than indexing
   a scalar value.
3. The viewer handles non-table character details and does not try to compare
   a nonnumeric item quality with a number.

The duplicate unreachable os.exit call in the test runner was also removed.

### Batch 2 defensive behaviour

A selected character whose Syndicator record disappears is cleared on refresh,
so a future transaction panel cannot retain an invalid recipient. The
metadata collector ignores invalid levels and invalid collector results.
Minimap registration waits for the actual settings table, and the settings
window no longer needs to use the third-party LibDBIcon API directly.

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

Batch 5 implements mailbox preparation and explicit reconciliation.
Batch 5 CI is green; Batch 6 adds training and Adventure Notes. Manual final Send remains mandatory. The skills/trainer navigation and Adventure Notes now have their own live checklist. In-game
verification of Batch 3 and Batch 4 UI and client APIs is mandatory;
see EXCHANGE.md and UPGRADES.md.


### Batch 5 mailbox regression coverage

`tests/MailDispatchTest.lua` uses simulated native draft fields, actual slot
reads, stack splitting and attachment readback. It tests preservation of
existing drafts, protection, reservations, capacity, postage, unsupported
APIs, explicit confirmation, cancellation, reload and partial/unverified
attachment failure. No test invokes a live game client. The fake SendMail
function fails if called by the addon. Package tests require the new runtime
mail modules. See MAIL.md for live verification requirements.

### Batch 6 training and Adventure Notes

`tests/AdventureTest.lua` exercises real TOC module loading, legacy notes,
malformed saved data, position validity, observed-NPC labeling, navigation
provider priority and failures, native waypoint preservation, skill
observations, scope filtering, recipe selection readiness/cancellation,
cross-profession vendor discovery and explicit non-purchase reminder
actions. Package tests require the new modules. Repeat ADVENTURE.md live
acceptance checklist on the authorized test characters; simulated APIs do
not prove client behavior or visual appearance. Batch 6 is not a release.

### Batch 7a — optional window skin and foreground focus

Expected offline baseline after the mouse-input hotfix: 276 Lua tests and
10 Python packaging tests.
Ellesmere's existing AdventurerCompanion registration now applies the same
shell, inset, close-button and title-font helpers to Character Exchange,
Skills & Training, Character Mail and Adventure Notes. Native widget controls,
equipment rarity borders and the original dropdown remain intact.

At Batch 7a, AC-owned windows and attached drawers used DIALOG strata and raised
on show, not on mouse clicks. This deliberately trades auto-raise-on-click
for predictable input and avoids SetToplevel/recursive mouse hooks.
The Forever client rejected SetFrameStrata('PARENT'); that XML layout value
is rejected by the offline mock. The mock also models implicit mouse
enablement via mouse-script registration. Regression tests ensure decorative
insets remain non-interactive and original controls retain their input hooks.
No external frames are modified.

Live checks with Ellesmere enabled: open the viewer and Exchange, then
Training, Notes and Mail when available. Verify consistent panel shells and
no clipping; move the viewer over an existing unit frame and click the viewer
and a drawer control. Verify dropdown menus, tooltips, game confirmation
dialogs, drag, close, and multi-window focus still work. Repeat with Ellesmere
disabled. Offline tests cannot prove actual rendering or cross-addon layering.


### Batch 7b — one-click and bulk upgrade queue review

Expected offline baseline: 286 Lua tests and 10 Python packaging tests.
Ordinary click (or legacy Ctrl-click) on a green bag upgrade queues one
unit and opens the selected recipient's Send to alt view, unless that
would discard an unsaved note. Shift-click
continues to link; craft candidates remain informational except for
Ctrl-click material requests. Add suggested items uses the currently
displayed bag recommendations (not an unseen replacement), independently
revalidating each against the live inventory and existing exchange guards.
An optional outgoing upgradeSlot field records the agreed equipment slot;
old records remain valid, and removal releases the slot. Repeated bulk
clicks cannot increase quantity or create substitutes for reserved slots.

Live check: with two or more displayed suggestions, click one and inspect
the outgoing recipient and quantity. Bulk-add the remainder, repeat the
button, remove one unwanted recommendation, and verify that suggestion
returns. Test a different alt, protected/bound gear, Crafts mode, bag
changes, tooltip links, dragging and actual mailbox review separately.
No physical item should move, and no mail should be sent.


### AC-001 — linked window dragging and positioning

Expected offline baseline: 291 Lua tests and 10 Python packaging tests.
Only the main viewer moves; Exchange and Skills & Training use their
existing relative anchors. Either shell accepts a left-button drag, and
the open drawer chooses its side again on release. A temporary non-mouse
watcher checks the actual left button during active drags: moving the
parent from a child drag can lose its native OnDragStop event. Hiding the
source or viewer cleans up movement; there are no recursive mouse hooks.
Standalone Settings, Mail and Adventure Notes keep independent dragging.

Live acceptance (with Ellesmere enabled, and without if feasible):

- Open Exchange. Left-drag its title bar or unused background; both windows
  should move together. Release normally, then repeat from the viewer.
- Drag towards the right and left screen edges. Check the drawer remains
  attached and chooses an appropriate side after release. A narrow screen
  may still require overlap.
- Repeat for Skills & Training, including a release outside the window.
- Close the drawer or viewer, reopen, and verify no frame follows the cursor.
- Test the character dropdown, Exchange tabs, quantities, item drops, note
  edits, training buttons, tooltips, close buttons and upgrade queue actions.
- Verify independent Settings, Mail and Adventure Notes dragging and BugSack.
- The mock checks registration, movement target, reanchoring, missing/early
  OnDragStop, cancellation and input preservation; real mouse events and
  client rendering still need live verification.

API references:
- https://warcraft.wiki.gg/wiki/API:Frame_RegisterForDrag
- https://warcraft.wiki.gg/wiki/Making_draggable_frames
- https://wowaddons.gg/forever-api/Input


### Batch 7c — linked dragging and standalone foreground

Expected combined baseline: 296 Lua tests and 10 Python packaging tests.
The AC-001 changes above are included in the combined patch. The main
viewer, Character Exchange and Skills & Training stay on DIALOG; standalone
Adventure Notes, Character Mail and Settings use FULLSCREEN, one tier
higher. FULLSCREEN_DIALOG and TOOLTIP are not used for AC windows.
Raising a viewer or drawer cannot put it above a standalone window.
Explicitly opening an already-visible standalone window restores its
layer and raises it without hiding or repositioning it. A skin refresh
reapplies the six AC-owned shell layers. No child mouse hooks, SetToplevel
calls, or changes to native game window strata are introduced.

Live acceptance in addition to AC-001:

- With the main viewer and Exchange open, choose Notes > Bookmarks.
  Move Adventure Notes over each of the linked windows. Its shell and
  controls must appear entirely above the linked group. Close/reopen,
  and click Bookmarks again when Notes is already open.
- Repeat while Skills & Training is open, and after a skin refresh if
  available. Confirm a linked window opening does not overtake Notes.
- Open Settings and Character Mail; verify their independent movement,
  normal controls and foreground behaviour. Opening Settings still hides
  the viewer as before. Bookmark/notes and mailbox opening do not move
  the linked group or send mail.
- Verify native confirmation dialogs, tooltip visibility, the dropdown,
  merchant shortcut and mail draft controls, plus item drag/drop and
  no BugSack errors. Repeat with Ellesmere disabled if possible.
- Offline tests verify the assigned layers, show and repeat-open handlers,
  skin reapplication, inherited strata in the mock, and unchanged native
  frame properties. The actual client's render/input order, including
  other addons and game popups, is not simulated.

API references:
- https://warcraft.wiki.gg/wiki/Frame_Strata
- https://warcraft.wiki.gg/wiki/API:Frame_SetFrameStrata
- https://warcraft.wiki.gg/wiki/API:Frame_Raise

### Batch 7d — shared note editor and input hardening

Expected baseline: 305 Lua tests and 10 Python packaging tests.
Both Notes views now use the shared scrollable editor with explicit
input-region mouse enablement and focus, placeholder and focus border.
Offline tests cover click-to-type, New note focus, multiline input,
blank-note validation, saving and loading, close/reopen draft retention,
focus release when the parent hides, clean refresh and conflicting
draft protection. A deliberately limited EditBox input simulation
exercises the previously missing explicit mouse handling; it is not
a reproduction of the WoW client's native focus/hit-testing engine.

Live acceptance:

- In Exchange > Notes, click New note, type two lines, click Save note,
  select it again and check both lines. Click the text and edit it.
- Open Bookmarks, repeat using its own New note and editor. Click
  anywhere inside the empty field; verify caret and keyboard input.
- Type enough lines to scroll; ensure the caret remains visible, the
  bookmarks row stays clickable and mouse input on adjacent controls
  still works. Escape should release text focus; closing the window
  must return input to the game. Reopen the same note to check its draft.
- Edit a saved note in both windows, then save one and attempt the
  conflicting save in the other: do not silently overwrite saved text.
  Copy the conflicting draft before reselecting.
- Save a note with bookmarks, reload and check that the text, scope
  and bookmarks survive. Confirm BugSack is clean.
- Unsaved drafts are not persisted across reloads or character changes.
  Save before changing note, tab or starting a new note.
- Verify normal and Ellesmere skins, including clickable controls,
  linked dragging and standalone foreground from Batch 7c.

API references:
- https://warcraft.wiki.gg/wiki/API_Frame_EnableMouse
- https://warcraft.wiki.gg/wiki/API_EditBox_SetMultiLine
- https://warcraft.wiki.gg/wiki/UIHANDLER_OnCursorChanged


### Batch 7e — unified Notes & Character Exchange (AC-003 / AC-004)

Offline: 325 Lua tests (20 new), Lua 5.1 compile checks and 10 packaging
tests. The suite covers group matching, old saved notes, optional titles,
atomic note/ledger links, unlink/delete independence, scope safety, draft
and conflict handling, same-root page navigation, and tooltip font restore.

Live acceptance (use a backup of SavedVariables, with WoW closed; do not
overwrite real data when rolling back to pre-7e code):

- Open Notes & Exchange, drag either linked window, switch each page and
  verify no third note window opens. Verify mouse input, dropdown and Escape.
- Select logged-in character then another alt; verify implicit Self vs
  recipient, class/armour/level caption, selected-character note list.
- Write and save titled notes, title-only and multiline reminders, select
  them from Display notes, search, edit and delete. Verify old saved notes,
  scroll/caret, draft reopen and discard confirmation. Test reload.
- Verify Global shows green; class, armour and profession scope options are
  distinct; list sections separate character, matching groups and global.
  Unknown metadata is not assumed; All notes still exposes every note.
- Drop a bag item, check cursor return and no new ledger record until a
  purpose is clicked. Test request for Self, send for selected alt, and
  protection; attach note, reopen, unlink, delete and verify reservation
  and quantities remain valid. Reject outgoing protected items.
- Open Exchange items directly: verify the old request/queue/protection,
  bulk-suggestion, stock and quantity controls; existing mail review and
  final manual Send remain unchanged.
- Verify larger Protected Quest Item line and warm glow-like shadow, linked
  reason, no warning on unrelated items and no lingering altered font on
  reused tooltip. Actual glow/font and all controls under Ellesmere and
  native style need visual confirmation.
- Verify existing item/recipe bookmarks, clickable map/NPC route, vendor
  notes and Recipes page selections. Skills & Training functionality must
  be unchanged. Check DataBroker, original viewer regressions and BugSack.

Batch 7f will address full skin audit, optional ElvUI, waypoint editing,
Shortest Path Forever fallback and focused Shift-click insertion. Batch 7g
will address recipe catalogue coverage and weapon/shield upgrade audit.

### AC-005 — selected-character workspace and Patterns

9 additional Lua tests exercise sole left-side character selection,
class-coloured headings, restoring per-character dirty drafts, all
inclusions, account overview guard, catalogue rows and locations from
mocked ForeverDB schema 1, missing/incompatible provider, browsing without
merchant, profession filtering/search and explicit route/reminder actions,
Shortest Path Forever v1/v2 and owner-safe route priority/cancellation.

Visual checks before committing:
- There are only three navigation buttons: Notes & items, Display notes,
  Patterns. Manage items and the item details are under Inclusions.
- Change the left character dropdown while editing, viewing saved notes,
  reviewing items and browsing Patterns. No second character picker,
  no stale character caption or cross-character write. Return to the
  earlier character to recover an unsaved draft.
- Class colours agree between left viewer and character headings.
- Existing protected/request/outgoing records appear in Inclusions
  even when not linked to a note. Review, quantity changes, unlink,
  removal, bulk suggested items and manual mail remain available.
- With ForeverDB installed, open Patterns away from a vendor. Compare
  actual rows with a known vendor; search name, profession, vendor and
  zone, switch alt, use All professions, click Waypoint and save reminder.
  With ForeverDB disabled, At vendor and Learned recipes still work.
- Test Polestar, Shortest Path Forever, TomTom and missing provider
  combinations; no unrelated route is cancelled or changed by AC
  cancellation. Skills & Training and all original checks still pass.

These checks are not substitutes for a real-client provider/skin test.


### AC-006 — release-candidate acceptance

12 additional mocked Lua tests (346 total): cursor coordinates and focus
visibility; legacy and modern focused ID/link paths; tab/draft navigation;
selected linked item highlight; optional catalogue retry; automatic
recipe/item classification with merchant evidence; waypoint editing;
Warlock weapon eligibility; shield comparison and two-hand conflict;
trial-account restriction; explicit native Send Mail tab; empty-slot
sentinel and occupied-slot validation. Existing regressions remain intact.

Live checks (not simulated by Lua):
- Cursor visible inside the note, click to position, arrows, backspace,
  multiline scrolling, save/reopen and reload. Test native and Ellesmere.
- Focus ID/link then Shift-click native bag, Baganator, native/skin vendor.
  Check link field captures correct identity; unrelated chat works.
- Test tabs and selection, note attachment highlight, remove/unlink,
  request/queue/protect and draft recovery. Try editing a saved waypoint;
  invalid percentages must leave it unchanged, and navigation is explicit.
- At vendor and Learned recipes; optional ForeverDB catalog outside
  vendor, missing-provider message, refresh, profession filter, actual
  vendor/location verification. Test cookbook and craftable bag suggestions.
- Test gear across classes, including shields, holdables and two-hand
  combinations. Confirm Skills & Training 1H/2H class distinction.
- With an account permitted to mail, use cheap unbound non-protected
  items, open Mail review from ledger or /ac mail, check reason if
  Prepare draft disabled, then verify recipient/quantity/postage in native
  Send Mail. Press Send yourself; confirm verified quantities and test
  cancellation, alternative recipient, partial stacks and journal reload.
- Check BugSack, missing optional addons, drag/strata and the original
  27 checks before publishing. ElvUI and exhaustive drop catalogue are
  not included in this release candidate; no public version bump or tag.
