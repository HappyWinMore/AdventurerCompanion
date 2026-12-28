# Character Exchange — development guide

Copyright © 2026 HappyWinMore. All rights reserved.

**Batch 3 development checkpoint. Not a public release.** Requires the
preceding Batch 2 development changes. The new UI and client integrations are
covered by offline tests but have not yet been verified inside WoW Forever.

## Open the panel

Use the existing `/ac` command or launcher to open the character viewer.
Click the **Exchange** button at its top left, or use `/ac exchange`.
The side panel opens on the right if there is room, otherwise on the left
when that fits. On small screens it chooses the side with more space and
clamps to the screen; an overlap may be unavoidable. Close its own X to
collapse it without closing the existing viewer. Drag the title bar or
unused window background of either the viewer or Character Exchange to
move the linked pair. The drawer chooses its side again when you release
the mouse. Buttons, editable fields and item slots retain their own input
handling (including accepting bag item drops).

The panel has four modes. Item views have a scrolling grid that automatically
adds a new row if the last row is occupied. Empty cells show a plus sign.
Select a saved cell to see its details. Shift-click a saved item to link it
in chat. Hover a cell to see its item information and stock locations.

## Needed for self

1. Log into the character that needs something. The new-request recipient is
   always the logged-in character, independent of the main dropdown.
2. Set **Add qty** to the required number (default 1).
3. Drag an item to an empty cell; alternatively type a numeric item ID or an
   item link in **ID/link** and press **Add** or Enter. This is particularly
   useful when you have completely run out of an item.
4. A request for the same character and item ID increments the existing
   quantity instead of creating a second request.
5. By default, see all characters' requests. Switch between **All alts**
   and **Selected alt** when inspecting a particular character.
6. Select a record. The detail area shows requested, fulfilled, remaining,
   queued and unallocated quantities, and live carried bag stock if available.
7. To ask the currently logged-in alt to fulfil an outstanding request, use
   the quantity field and **Queue to requester**. This records an outgoing
   reservation only; it does not attach or send anything.
8. Use **Update** to edit the total requested quantity. The total cannot be
   reduced below already fulfilled plus outstanding queued quantities.
9. Only after actual manual receipt (not already counted as a completed
   outgoing transfer), enter the received quantity and confirm
   **Record received** twice on the recipient character.
10. To cancel a request, use **Remove**, then confirm removal. Resolve any
    matching outgoing reservations first.

Requests are item-ID based, so identical item types merge regardless of
the cursor link. The quantity displayed on a request icon is the remaining
quantity. A completed request stays in the list until deliberately removed.

## Send to alt

1. Select a different known alt in the original character dropdown.
2. Choose **Send to alt**. The header identifies the logged-in sender and
   selected recipient.
3. Set **Add qty**, then drop an item from your current bags onto an empty
   cell. The item cursor is cleared back to its source; the addon creates a
   ledger record, never moves the item into another inventory slot.
4. See queues for the selected recipient or choose **All alts**. Click a
   green Bags upgrade icon in the viewer to queue it and open this tab.
   **Add suggested items** queues one of each currently displayed bag
   upgrade for the selected alt, not all alts. Stale or unsafe items are
   skipped, and already queued suggested slots are omitted. You can remove
   anything you disagree with before preparing mail. The button is disabled
   for the current character and in Crafts mode.
5. Select a queue and adjust its quantity or remove it deliberately. Increases
   require the original sending character and a fresh stock check. Decreases
   and removals are possible across alts because they release reservations.
6. If you actually sent the items manually, enter the completed quantity and
   press **Record sent**, then explicitly confirm. The queued quantity falls
   by that amount; a matching request's fulfilled amount increases up to its
   requested total. Do not subsequently record receipt for those same units.

Duplicate queues from the same sender to the same recipient and same exact
item variant merge. Reservations across all recipients for a sender's item
ID are checked together. Exact-link variants have an additional conservative
variant check. Generic requests reserve the item ID, without choosing a
physical stack or slot. A protected item, unknown binding, unusable bag
snapshot, insufficient unbound unreserved stock, same-character destination
or insufficient remaining request prevents the corresponding addition or
increase. An unbound bag item is **not** a guarantee of mail eligibility:
account binding, faction, realm, self-found and other real client/mail
restrictions require revalidation in Batch 5. No physical bags or inventory
locations are written to SavedVariables.

A queued item may subsequently leave the bags or become protected. The
reservation stays recorded for review and is not silently sent, completed or
deleted. Remove or reduce stale plans yourself. There is no mailbox
automation, attachment code or SendMail call in this batch.

## Quest items

1. Select the character that needs the quest item.
2. Choose **Quest items**, set the quantity and drag the crafted/dropped
   item to an empty cell, or enter its item ID/link.
3. Add a quest description in the quest-note field and press **Save quest note**.
4. Protection is account wide and survives relogging and full client restart.
   Multiple owners may reserve the same item ID for different quests.
5. Protection takes precedence over every outgoing reservation. Existing
   plans remain visible and blocked; new/increased outgoing quantities for
   that item ID are rejected.
6. When protection is no longer needed, select the record and press
   **Remove**, then **Confirm remove**. Another character's protection
   remains in effect until its own record is removed.

All copies of the item ID are conservatively protected while any record
exists, even if the noted protected quantity is smaller than the stack.
The quantity and quest note are informational, not a physical stack lock.
The exact warning **Protected Quest Item** is added in red to supported item
tooltips. The implementation appends a line via the item tooltip API rather
than rewriting the game title; its final placement is client/skin dependent.

This is an Adventurer Companion safeguard. It does not prevent the player or
unrelated addons manually selling, disenchanting, deleting, trading, mailing
or consuming an item. The Batch 4 upgrade/crafting finder and future mail code must call
`AC.Exchange.IsProtected` immediately before acting; unknown/corrupt
exchange state fails closed for these checks.

## Notes

Choose **Notes** and **New note**, or click inside the bordered text field
labelled Click here to type a note. Type your reminder (up to 500 UTF-8
bytes) and click **Save note**. Multiline text scrolls; Escape releases
keyboard focus. Use the Global note/Selected alt option to attach
optional character context when creating it. Every note is still visible to
every alt. The author is the logged-in character when created. Select an
existing note to edit its text; deletion requires two clicks. Unsaved edits
are local to the panel, not automatically persisted. Closing/reopening
the same view retains the draft during the session. Save before changing
tabs, selecting another note, starting a new note, or reloading. If the
other Notes window has saved a different version, copy your draft and
reselect the note before saving again; conflicting text is not overwritten.

## DataBroker

The existing launcher, name, icon, left-click and right-click behaviour are
unchanged. Its tooltip now displays open request counts, current sender
outgoing counts, notes, protected and blocked reservations when records exist.
It includes short lists of request, outgoing and note entries; open the
Exchange panel for the complete lists. No extra DataBroker object is created
and no private Ellesmere DataBars API is modified.

## Stock availability

The addon reads current carried bags using the client container API, without
querying equipped slots or bank bags for outgoing reservations. Remote bags
and banks are read by reference from Syndicator's character snapshots; banks
are informational only. Missing/malformed snapshots display unknown (“?”)
rather than zero. The current player's saved bag snapshot is not also counted.
The UI explicitly labels remote snapshots as saved and potentially stale.
No inventory table is saved by Adventurer Companion.

The Syndicator adapter follows the documented/supported-by-external-consumers
`Characters[key].bags` and `.bank` containers-of-slots structure with
`itemID`, `itemCount` and/or item links. The installed Forever version's
precise shape has not yet been inspected during live testing. Unknown
container/slot structures are handled conservatively rather than guessed.
Use `/acdebug` to see the exchange storage readiness and live bag API
availability without dumping bag contents.

API references used for development (not live validation):

- https://warcraft.wiki.gg/wiki/GetCursorInfo
- https://warcraft.wiki.gg/wiki/API:ClearCursor
- https://warcraft.wiki.gg/wiki/API:C_Container.GetContainerNumSlots
- https://warcraft.wiki.gg/wiki/API:C_Container.GetContainerItemInfo
- https://warcraft.wiki.gg/wiki/Patch_10.0.2/API_changes
- https://warcraft.wiki.gg/wiki/API:GameTooltip_AddLine
- https://sam-dumont.github.io/wow-mcp/self-host/contract/ (third-party
  description of Forever Syndicator saved bag/bank container and slot fields)

## Persistence

New account-wide SavedVariables: `AC_EXCHANGE`. This is a ledger only,
with schema version 1 and monotonically allocated record IDs. Unknown schema
versions or malformed records are preserved, editing is disabled, and future
outgoing safety checks fail closed. Existing AC_DATA and AC_SETTINGS layouts,
the v0.5.0 development version, artwork and bundled third-party libraries are
unchanged. No game SavedVariables file is included in the project update.

## Live verification before release

- Open and collapse the panel on the left and right; drag main window,
  resize/change UI scale, switch alts, close viewer with Escape, and reopen.
- Verify layout and edit boxes at actual UI scale, with and without Ellesmere.
- Drag realistic item and stack links from native bags and Baganator; check
  cursor returns safely without item movement or loss, including an item
  that becomes locked briefly. Test manual item ID/link entry.
- Verify actual live binding and reagent-bag behavior; compare remote
  snapshots with Syndicator's display.
- Create, edit, partially reconcile and remove requests and queues across
  actual alts; check they persist through client restart.
- Verify modern/legacy tooltip warning and its absence on unrelated items
  or after the final protection is deliberately removed.
- Verify shared notes and the existing DataBroker tooltip; confirm no
  addon restrictions or BugSack errors.
- Repeat the existing viewer regression checklist in TESTING.md.


### Mail preparation (Batch 5)

Use `/ac mail` or visit a mailbox to review outgoing recipients and outstanding
requests. The existing queue is not proof of delivery. The separate dispatch
journal locks its queued lines until explicit reconciliation or release.
Actual Send remains entirely in the native game window; see MAIL.md.

### Adventure Notes (Batch 6)

The Notes tab retains all existing text note operations. Bookmarks opens the
enhanced Adventure Notes window on the selected note. Existing notes gain
optional validated bookmark lists without a schema reset. The new window
provides scope, item/recipe/nearby-NPC and location bookmarks, vendor reminder
status and navigation. See ADVENTURE.md. No automated crafting/purchase or
mail sending is added.
