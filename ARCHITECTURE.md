# Adventurer Companion — development architecture

Copyright © 2026 HappyWinMore. All rights reserved.

## Modular architecture and integrations

The existing v0.5.0 viewer remains the foundation. The main Lua file is now a
small composition root: it creates the windows, starts collection and
registers commands and integrations in that order. The TOC defines the module
load order. All modules share the private addon namespace using
`local addonName, AC = ...`.

### Module responsibilities

| Module | Responsibility |
| --- | --- |
| AdventurerCompanion.lua | Start the addon and connect its modules. |
| Core/Settings.lua | Initialize existing account-wide settings on our ADDON_LOADED event and expose the real minimap settings table. |
| Core/Collection.lua | Register game events, collect current-character metadata and notify the viewer; delayed retry on entering world. |
| Core/Commands.lua | Register /ac, /acdebug and the existing native keybinding labels. |
| Data/Syndicator.lua | Access Syndicator's live character table by reference. |
| Data/Characters.lua | Resolve the current character's Syndicator key. |
| Data/Talents.lua | Read talent distribution and specialization through existing client API paths. |
| Data/Professions.lua | Read skill snapshots for the logged-in character. |
| Data/Training.lua | Collect readable numeric learned weapon/armor skill IDs for the logged-in character. |
| Data/Metadata.lua | Read and update supplementary character records in existing AC_DATA. |
| Data/Items.lua | Normalize item IDs and links, validate quantities, and capture an explicit item cursor. |
| Data/Inventory.lua | Read live carried containers and Syndicator saved bag/bank counts without persistent duplication. |
| Data/ExchangeStore.lua | Initialize and validate the independent account-wide Exchange ledger. |
| Data/Exchange.lua | Requests, queue reservations, explicit reconciliation, protection and notes. |
| Data/Gear.lua | Resolve exact item variants and tooltip metadata; conservative equip eligibility and role-weighted comparison. |
| Data/Recipes.lua | Session-local, current-character recipe and reagent discovery; material availability. |
| Data/Upgrades.lua | Read-only ranked bag/craft candidate allocation, fresh validation before explicit ledger actions. |
| UI/CharacterViewer.lua | Create the viewer controls, render equipment/details, manage the selected key and notify the controller of changes. |
| UI/SettingsWindow.lua | Create the settings UI and manage keybinding capture. |
| UI/Windows.lua | Compose the viewer and settings windows; expose the internal window controller. |
| UI/UpgradeSlots.lua | Adjacent candidate icons, bag/craft toggle, comparison tooltip and modifier-click actions. |
| UI/ExchangePanel.lua | Collapsible side drawer, item grid, quantity controls, notes and selection-aware rendering. |
| Integrations/DataBroker.lua | Standard LibDataBroker launcher and LibDBIcon registration/visibility. |
| Integrations/Ellesmere.lua | Optional skin registration using existing native controls. |
| Integrations/ProtectedTooltips.lua | Non-destructive modern/legacy item tooltip warning. |

### Data ownership and persistence

- **Syndicator** remains the source of truth for its own equipment and
  inventory snapshots. Adventurer Companion does not copy them into its
  SavedVariables.
- **AC_DATA** retains its original layout: one supplementary character
  record per Syndicator character key. Existing records are retained and
  updated in place; only the logged-in character is collected. Batch 4 adds
  the optional `skills` table of positively observed numeric skill IDs.
  Earlier records without it remain usable. Recipe catalogues, item-cache
  results and recommendation scores are session-local, never persisted.
- **AC_SETTINGS** retains its original layout, including the minimap table
  passed directly to LibDBIcon. The table is initialized after the addon's
  own ADDON_LOADED event. Do not replace it while LibDBIcon is using it.
- **AC_EXCHANGE** is introduced in Batch 3. It stores only schema version,
  next record ID, requests, outgoing queues, protection records and notes.
  It is initialized on our ADDON_LOADED event and strictly validated before
  use. Existing data in AC_DATA and AC_SETTINGS remains unchanged. No
  inventory, bank locations or transient availability counts are persisted.
  Unknown or damaged versions are preserved in place and block mutations.

The Data module getters return existing records by reference. Callers should
treat the returned Syndicator and metadata records as read-only. Only the
responsible module should write its own saved state.

### Selected character versus logged-in character

`AC.Characters.GetCurrentKey()` identifies the logged-in character.
`AC.App.GetSelectedKey()` reports the viewer's selected key, which may be a
different alt or nil. Metadata collection always uses the former. Any future
outgoing queue or mail workflow must verify its intended recipient explicitly;
the selected key alone is not permission to send mail.

The viewer selects the current character when opened if available, with its
existing fallback behaviour otherwise. A vanished or malformed selected
Syndicator record is cleared on the next refresh.

### Internal extension points for the next batches

The private `AC.App` instance is available after the composition root runs.
Its functions are called with dot syntax (no implicit self):

```lua
local selected = AC.App.GetSelectedKey()
local current = AC.Characters.GetCurrentKey()

-- The viewer is the attachment anchor for future side panels.
local viewer = AC.App.Frame

-- A panel can read the current selection on creation, then listen for changes.
local unsubscribe = AC.App.SubscribeSelectionChanged(function(key, previousKey)
    -- Refresh the panel for key, or clear its selected-recipient view if nil.
end)

-- When the panel no longer needs notifications:
unsubscribe()
```

Selection callbacks run after the existing viewer has refreshed. They receive
the new and previous keys, including nil when selection is cleared. Registering
does not call the callback immediately; read the current key first. Repeated
refreshes of the same key do not notify subscribers. Subscriptions are in
memory only; removing a subscription is safe to repeat. This is an internal
extension API, not a public API for other addons.

Other controller functions:

- `AC.App.ToggleViewer()`, `AC.App.OpenSettings()`, `AC.App.ToggleSettings()`
  use the same existing navigation behaviour as the slash and broker commands.
- `AC.App.Refresh()` redraws without collecting metadata or changing a valid
  selection.
- `AC.App.RefreshVisible()` redraws only while the viewer is shown.
- `AC.Metadata.Get(key)` returns a valid saved record or nil.
- `AC.DataBroker.GetObject()` returns the existing standard launcher, if
  available. Future broker summaries should extend this same launcher, rather
  than register a duplicate.
- `AC.DataBroker.IsMinimapVisible()` and
  `AC.DataBroker.SetMinimapVisible(visible)` manage the same account-wide
  preference without exposing third-party calls to UI code.

### Compatibility and testing

Window positions and dimensions, native dropdown, equipment slot positions,
icons, rarity borders, slash commands, binding identifiers, DataBroker object
name and TOC dependency declarations are preserved. The optional Ellesmere
skin continues to register at startup if its API is available. Late availability
of LDB and LibDBIcon is handled independently.

See TESTING.md for local test commands and the mandatory live-client regression
check. Do not release a development snapshot solely because offline tests pass.

### Exchange service boundaries (Batch 3)

The bootstrap now attaches `AC.App.Exchange` and starts protected tooltip
registration. It provides `Toggle()`, `Refresh()` and the panel frame. The
viewer selection subscription remains the only link between the main
dropdown and the drawer. The Exchange service is responsible for mutations;
the UI cannot write directly to the saved ledger.

- `AC.Exchange.AddRequest(item, quantity)` targets the current character.
- `AC.Exchange.AddOutgoing(recipientKey, item, quantity)` targets an explicit
  known different character; it validates current unbound, unreserved bags
  and exact variant stock where available. Never treat a queued record as
  proof of mail eligibility.
- `AC.Exchange.QueueRequest(requestID, quantity)` reserves outstanding demand.
- `AC.Exchange.Reserved(senderKey, itemID)` returns planned quantity across
  all recipients for the sender.
- `AC.Exchange.IsProtected(itemID)` is the conservative protection guard.
  It fails closed if exchange state is not ready or the item identity is invalid.
- `AC.Exchange.List(kind, recipientKey, senderKey)` returns sorted record
  references for read-only display. Kinds: requests, outgoing, protected, notes.
- `AC.Exchange.RecordReceived` and `RecordTransfer` are explicit manual
  reconciliation operations, not automatic game-event completion handlers.
- `AC.Inventory.CurrentStock(itemID)` and `Availability(itemID)` return
  transient values, never a duplicate SavedVariables inventory.

See EXCHANGE.md for behavior, conservative decisions, API reference links and
live-client acceptance tests.

### Upgrade service boundaries (Batch 4)

`AC.App.Upgrades` attaches the adjacent candidate controls while preserving
all original equipment coordinates. `AC.Upgrades.Find(recipientKey, mode)`
returns candidate rows indexed by the existing viewer's 1-based slot index.
The Syndicator equipped array is read using the established slot+1 mapping.
These transient results are not a mail eligibility guarantee. On deliberate
Ctrl-click, `Queue` or `RequestMaterials` computes fresh results, checks the
exact candidate and calls the existing Exchange service. Protection and stock
checks are never bypassed, and no inventory movement APIs are used. The new
skill collection is supplementary, not the trainer/TomTom UI planned later.

See UPGRADES.md for scoring, compatibility limitations, controls and the
full live-client acceptance checklist.

### Next planned work

Batch 5: mailbox preparation and explicit reconciliation implemented; live validation pending.
Batch 6: shared navigation, training and Adventure Notes implemented; live validation pending. Batch 7: live regression and visual
refinements. Batch 8: documentation and release. Nothing in Batches 3–4
invokes mail, equip, craft, delete or sell APIs.

### Mail preparation boundaries (Batch 5)

`AC.MailPlan` builds transient plans from current carried slots and exact
variant/generic reservations. `AC.MailClient` is the only module that writes
native draft fields or moves items to mail attachments. `AC.MailDispatch`
checks a fresh plan, records a pending journal, verifies every attachment
readback and halts on uncertainty. `AC.MailStore` initializes a separate
versioned SavedVariables journal; no inventory locations are persisted.
`AC.App.Mail` displays current requests/outgoing groups and pending review.
`AC.Exchange.RecordDispatch` validates all journal lines before atomic ledger
reconciliation, and is called only by explicit user confirmation. Mail
events never mutate fulfilment. See MAIL.md for the conservative compatibility
conditions, manual fallback and live acceptance checks. No SendMail call.

### Training and Adventure Notes boundaries (Batch 6)

`Data/Destinations.lua` validates typed 0–1 map positions and captures only
the player's observed location, including nearby NPC identity. Both training
and note destinations use `Integrations/Navigation.lua` for the documented
Polestar API, TomTom UID, and native/coordinate fallbacks. No arbitrary note
text or slash string becomes executable. `Data/WeaponTrainers.lua` is a
version-specific reference table with conservative class/level states;
positive skill observations remain in AC_DATA, with explicit rank-zero
observations stored separately. `Data/NoteAttachments.lua` validates and
copies typed optional bookmark lists, retained within existing notes in
AC_EXCHANGE. `Data/AdventureRecipes.lua` separates learned recipe spell IDs
from vendor recipe item identities, uses live API checks and bounded
event-driven selection. The UI shares existing note text/scope operations
and does not persist merchant indices, live frames or provider handles.
See ADVENTURE.md for APIs, conservative behavior and live test gates.


### Window ownership and foreground (Batch 7c)

The character viewer is the movable root of the Exchange and Training
drawers. The shared drag controller moves only that root and recalculates
the open drawer anchor on release. All three shells use DIALOG strata.
Settings, Character Mail and Adventure Notes are separate roots with
independent dragging and a higher FULLSCREEN layer. Their explicit
opening paths use AC.Windows.ShowStandalone; the existing OnShow
handlers restore the correct strata and raise the opened window, and
repeat-open calls raise without hiding or repositioning the window.
AC.Windows.ApplyStrata restores owned shell strata after an optional
Ellesmere skin callback. No input interception, recursive mouse scripts,
or changes to external game/addon window strata are used.

### Shared note editor (Batch 7d)

UI/NoteEditor.lua owns the local ScrollFrame/EditBox, placeholder,
explicit click-to-focus, focus release and caret scrolling for the two
note views. It does not own persistent notes or window focus. Each view
has its own text baseline: clean fields sync on refresh, dirty drafts
remain local, and a conflicting saved text change blocks a stale write.
The existing AC.Exchange operations remain the persistence boundary.
No new SavedVariables or global window mouse hooks are required.


### Unified note workspace (Batch 7e)

Supersedes the independent Adventure Notes shell and dual-editor routing
described in the historical Batch 7c/7d sections. The viewer and a single
attached workspace share a DIALOG-level drag group; Note editor, Display
notes, Exchange items and Recipes are mutually exclusive child pages.
`app.Notes.Frame` aliases the existing Exchange root for compatibility.
Mail and Settings retain their independent foreground shells. Skills &
Training remains its existing alternative attached drawer.

`Data/NoteScopes.lua` defines validated audiences and conservative membership
from recorded character metadata. The Exchange store remains schema 1 with
optional title, audience and noteID reference fields. SaveNote validates the
whole note/link update before mutating it. Ledger operations remain separate:
stage a bag reference, explicitly choose request/outgoing/protection, then
save an explanation. Deletion/unlink removes references without releasing
reservations; removal of a ledger record leaves the note intact. No
duplicated inventory, crafting or automatic sending is introduced.
ProtectedTooltips styles only its own pooled warning line where supported
and restores its original font/shadow on tooltip clear. DataBroker selects
relevant notes; all account notes remain discoverable in the drawer.


### AC-005: single selection and optional Patterns data

The left viewer is authoritative for individual-character notes and item
operations. Dirty character drafts are held in memory keyed by original
recipient on selection changes. Shared notes keep their explicit scope.
The editor displays all selected-recipient ledger records as Inclusions;
item management remains an internal child page, never a third window.
The account overview may show other characters, but edits require the
left selection. Class colour is used on character headings and labels.

Patterns uses an optional, load-on-demand external ForeverDB provider;
the runtime cache is disposable. Bookmarking copies only the selected
recipe identity and validated vendor destination, not the database.
Shortest Path Forever is the second optional navigation provider; its
cancellation is owner-specific and it does not replace another active
Shortest Path journey.


### AC-006 finishing pass

The shared NoteEditor owns ID/link secure post-hooks (registered visible
focused fields only) and the focus/caret texture. AdventureNotes owns
editor/list/pattern content, active linked-item highlight and inline
location edit controls. Exchange.EditLocationBookmark validates and
replaces one selected location record with manual provenance. MailClient
detects explicit client restrictions and validates attachment presence;
MailDispatch and MailPanel surface blockers without changing Send
ownership. No new database or SavedVariables is needed.
