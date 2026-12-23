# Adventurer Companion — development architecture

Copyright © 2026 HappyWinMore. All rights reserved.

## Batch 2: modular architecture and integrations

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
| Data/Metadata.lua | Read and update supplementary character records in existing AC_DATA. |
| UI/CharacterViewer.lua | Create the viewer controls, render equipment/details, manage the selected key and notify the controller of changes. |
| UI/SettingsWindow.lua | Create the settings UI and manage keybinding capture. |
| UI/Windows.lua | Compose the viewer and settings windows; expose the internal window controller. |
| Integrations/DataBroker.lua | Standard LibDataBroker launcher and LibDBIcon registration/visibility. |
| Integrations/Ellesmere.lua | Optional skin registration using existing native controls. |

### Data ownership and persistence

- **Syndicator** remains the source of truth for its own equipment and
  inventory snapshots. Adventurer Companion does not copy them into its
  SavedVariables.
- **AC_DATA** retains its original layout: one supplementary character
  record per Syndicator character key. Existing records are retained and
  updated in place; only the logged-in character is collected.
- **AC_SETTINGS** retains its original layout, including the minimap table
  passed directly to LibDBIcon. The table is initialized after the addon's
  own ADDON_LOADED event. Do not replace it while LibDBIcon is using it.
- No new persistent schema or migration is introduced in Batch 2. Design
  account-wide exchange data separately in Batch 3; do not put it inside
  Syndicator's database or silently repurpose character metadata.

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

### Next planned work

Batch 3 will build the Character Exchange panel, self requests, outgoing queues,
notes and protected quest hand-in tracking on these extension points. Upgrade
discovery, craftable equipment suggestions, manual-send mail preparation and
training/TomTom navigation remain separate subsequent batches. Nothing in
Batch 2 attempts to send mail, modify bags or interact with the game world
automatically.
