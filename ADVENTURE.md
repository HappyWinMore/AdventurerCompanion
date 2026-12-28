# Skills & Training and Adventure Notes — Batch 6 (development)

This batch expands the existing account-wide notes rather than creating a
second notebook. It preserves the Exchange schema version and its text-only
notes. The new optional bookmark list is capped at six per note. No
inventory or whole recipe catalogue is saved. All game actions are explicit
player clicks: no training, crafting, buying, learning, movement or mail
sending is automated.

## Skills & Training

Open `/ac`, select a character, and click **Skills & Training** beneath the
professions (or use `/ac training`). The attached side panel shows one
compact row per weapon skill: skill, state and trainer/city. **All skills**
includes class-incompatible rows; **Class skills** shows relevant skills.
Drag the title bar or unused background of either window to move the
viewer and Training panel together; the panel rechecks its position on
release. Standalone Adventure Notes, Mail and Settings retain independent
positions.
A check indicates a positively observed learned skill, an empty check is an
explicit rank-zero observation, an unavailable or unknown state is not
treated as unlearned. The selected alt must have been visited on this build
to record current observations/faction. Existing positive learned entries
still work. Snapshots are not live for offline alts.

Hover the trainer to read sources of training, base fee and prerequisites,
including coordinates. Right-click the trainer button to cycle alternate
trainers; left-click starts deliberate navigation. No faction-appropriate
trainer is guessed if faction is unknown. Base fees are 10 silver for
ordinary weapons and 1 gold for polearms before discounts; polearms require
level 20. Available Forever guides disagree about the ordinary skill minimum
(level 1 vs 10). For an eligible class below level 10, AC displays **Check
level** unless the skill is positively known. Verify the actual trainer;
the addon does not infer a restriction from the absence of skill data.
Fist weapon learning may be reported differently from the shared unarmed
combat rank; do not assume proficiency from unarmed alone.

The initial dataset covers the six capital cities: Orgrimmar, Thunder
Bluff, Undercity, Stormwind, Ironforge and Darnassus. The coordinates are
guide-reference locations, not live NPC tracking; small differences between
sources are expected. Class armor progression and matching gear remain in
Batch 4's upgrade logic, not in this weapon-master list.

## Adventure Notes

Open via `/ac notes` or Character Exchange > Notes > **Bookmarks**.
Adventure Notes is a standalone window and opens above the viewer and its
attached panels. Clicking Bookmarks while Notes is already open brings it
forward again without repositioning it. Move Notes independently.
Text notes from the original Exchange remain editable and retain their
attachments. The left list is searchable/paged. Cycle the filter to see all
notes, the logged-in character's notes, the viewer's selected alt, or their
recipe notes/outstanding vendor reminders. The number on a note is the
outstanding vendor reminder count. The broker also shows current character
vendor reminder counts.

Choose All alts or a particular alt via the scope controls. For an existing
note, use **Assign scope** to commit that change. A note is shared with all
alts or assigned to one alt; to remind several specific alts independently,
create separate scoped recipe notes. Save note edits explicitly.

Click inside the bordered editor below the bookmarks, or choose New note
to begin typing. The editor accepts multiple lines and scrolls with the
caret. Escape releases keyboard focus; saving or hiding the editor also
releases focus. A draft for the same note survives close/reopen during the
session. Save before selecting another note, starting a new note or
reloading. Text saved in Exchange updates a clean Adventure Notes field;
a conflicting draft is preserved and cannot silently overwrite the newer
saved text. Copy that draft and reselect the note to reconcile the edits.

The compact bookmarks row is immediately above the note text. The visible
type labels and icons are clickable.

- **Mark my location:** captures current valid player uiMapID and normalized
  position with a readable zone/subzone. The record persists after the
  waypoint is cleared. It is safe to reopen on another character.
- **Mark near NPC:** target a real creature NPC, stand near it and click.
  Records the NPC name and stable ID where readable, but captures the
  player's position. It is deliberately labelled "Last seen near". No exact
  NPC position or live tracking is assumed. Invalid/unknown coordinates
  are rejected.
- **Learned recipes:** open the current character's own profession window,
  choose Learned recipes, search/select the recipe, then Save as new note
  or Add to selected note. This works for learned recipes, including ones
  not suitable for the upgrade algorithm. Only numeric recipe/profession
  identity and label/icon are saved. Linked/guild recipes are not treated as
  the player's known recipes. Clicking a bookmark opens the known
  profession if its live numeric skill-line is verified, and requests the
  recipe via the documented API after the verified own profession data is
  ready. If unavailable, open manually and click again. Delay is bounded
  and canceled on character/world/close events. No crafting.
- **Vendor recipes:** when a merchant is shown, click the nearby **AC: Save
  vendor recipe** button or Vendor recipes in Adventure Notes. Search
  selectable recipe items regardless of the current character's profession
  or item usability. Choose the relevant alt or all alts. Saved profession
  snapshots suggest whether the selected character matches the recipe
  profession (known/unlearned status is unknown). Select a recipe and use
  **Save as new note** or **Add to selected note**. The latter requires
  matching the saved note scope; explicitly assign it if changing scope.
  The addon revalidates the merchant item slot before saving. The recipe
  item identity is separate from learned recipe/spell identity; no guessed
  conversion is performed. The saved location is where the player stood
  near the identified interaction NPC. Price, stock and pack size are only
  last observations; copper prices are omitted for alternate currency or
  extended-cost items. Required profession skill is not inferred from
  localized tooltips; use the actual item tooltip. If the merchant identity
  or location cannot be read, use the manual item ID/link field, target the
  vendor and click **Recipe item**. If no target position is available,
  the item-only reminder can be combined with a separate marked location.
  Click the vendor recipe attachment to inspect its item tooltip, then
  Navigate to route to its saved nearby position. Complete, dismiss or
  reopen deliberately; no automatic buying/learning.
- **Item:** enter an item ID/link to create a plain item bookmark. Hover or
  click for tooltip, shift-click to insert a link in chat.
- **Right-click any bookmark** to select without activating it. Navigate,
  Remove mark (double confirmation), Complete/Reopen and Dismiss apply to
  the selected mark. Deleting a note is a distinct double-confirmed
  operation. Closing the window or canceling a route never deletes notes.

If a player manually acquires a recipe for another character, the usual
Exchange protection/binding/quantity rules still apply to optional delivery;
this feature does not create a mail reservation, purchase or consume items.

## Navigation adapter

A validated saved destination is passed to the supported public Polestar
Nav API version 1 first. A documented refusal permits fallback to TomTom.
An exception or ambiguous response stops with an explanation rather than
risking two competing routes. TomTom uses a unique AC title, short-lived
waypoint and its specific returned UID for removal, not whole-addon clearing.
If neither can be used, a native waypoint is set only when the API confirms
a valid map and an empty native waypoint slot. Existing native pins are
preserved and cleared manually because they lack ownership tokens. If none
of the supported actions is available, readable map ID and percentages are
shown; no navigation is claimed. `/ac cancel route` also releases AC-owned
routes. The addon does not toggle Polestar or TomTom preferences, execute
slash-command strings, track NPC movement or automate travel.

## Source and compatibility notes

Game facts and public API behavior were checked against these references
during Batch 6 development (runtime behavior must still be tested):

- https://www.wowhead.com/forever/guide/classes/weapon-trainer-skill-locations
- https://www.warcrafttavern.com/forever/guides/weapon-trainers/
- https://warcraft.wiki.gg/wiki/UiMapID
- https://polestar.guide/docs/contributors/architecture/nav (public API version 1)
- https://github.com/Pjort/TomTom (public waypoint methods)
- https://braden1996.github.io/wow-forever-luau-types/api/namespaces/C_Map/
- https://braden1996.github.io/wow-forever-luau-types/api/namespaces/C_TradeSkillUI/
- https://braden1996.github.io/wow-forever-luau-types/api/namespaces/C_MerchantFrame/
- https://warcraft.wiki.gg/wiki/API_GetProfessionInfo
- https://warcraft.wiki.gg/wiki/ItemType

This is an independently structured reference dataset; no third-party addon
code or private provider implementation is copied.

## Live verification checklist — mandatory before release

- Login on two or more characters including different classes, compare
  learned states with the real character Skills tab and the trainer, including
  Polearms for a suitable class below/above level 20 and Fist Weapons.
- Confirm faction, trainer name/map, alternate-trainer right-click cycle,
  one-row readable display, shared viewer and Exchange positioning with
  normal skins and Ellesmere. Click training and notes destinations with
  Polestar only, TomTom only, both, neither, and an existing native pin.
- At a safe outdoor location mark the player and nearby NPC; review saved
  coordinates on another alt. Attempt invalid map/indoors; no false pin.
- Open own profession with a known recipe, save, close profession, reopen
  from bookmark; verify correct recipe and no craft. Try on an alt without
  the profession or with the recipe unlearned. Try linked recipe lists.
- Open merchant on a tailor selling a Leatherworking pattern; verify both
  recipe item and observed vendor location, correct scope, pending count,
  tooltip and waypoint on Leatherworker alt. Test manual ID fallback when
  NPC data is unreadable. Complete/dismiss/reopen without buying.
- Reload/restart game with existing plain notes and typed attachments.
  Check edit/remove/confirmation, scope filtering, saved location retention,
  no automatic navigation at login and no Lua errors/BugSack warnings.
- Verify all Batch 3–5 in-game requirements, including real mailbox
  preparation and manual final Send, and the original 27 baseline checks.

Offline tests verify Lua control flow, data validation and mocked API calls,
not visual appearance, native UI readiness, actual provider behavior, secure
execution/taint or the underlying client data. Keep development branch only
until live validation and final release preparation.
