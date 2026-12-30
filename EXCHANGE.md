# Character Exchange — development guide

Copyright © 2026 HappyWinMore. All rights reserved.

**Batch 7e / AC-005 development checkpoint. Not a public release.** Requires the
preceding Batch 7e development changes. The unified workspace is covered by
offline tests; real-client layout and optional skin integration still need testing.

## Open the panel

Use the existing `/ac` command or launcher to open the character viewer.
Click **Notes & Exchange** at its top left, or use `/ac exchange`.
The side panel opens on the right if there is room, otherwise on the left
when that fits. On small screens it chooses the side with more space and
clamps to the screen; an overlap may be unavoidable. Close its own X to
collapse it without closing the existing viewer. Drag the title bar or
unused window background of either the viewer or Character Exchange to
move the linked pair. The drawer chooses its side again when you release
the mouse. Buttons, editable fields and item slots retain their own input
handling (including accepting bag item drops).

One shared drawer contains **Notes & items**, **Display notes** and
**Patterns**. Inclusions immediately displays the selected character’s
request, outgoing and protected item records, whether or not they have a
linked note. Click an item or **Manage items** for the detailed ledger. Item views have a scrolling grid that automatically
adds a new row if the last row is occupied. Empty cells show a plus sign.
Select a saved cell to see its details. Shift-click a saved item to link it
in chat. Hover a cell to see its item information and stock locations.

## Needed for self

1. Log into the character that needs something. The new-request recipient is
   always the logged-in character; select Self in the main dropdown before creating a request.
2. Set **Add qty** to the required number (default 1).
3. Drag an item to an empty cell; alternatively type a numeric item ID or an
   item link in **ID/link** and press **Add** or Enter. This is particularly
   useful when you have completely run out of an item.
4. A request for the same character and item ID increments the existing
   quantity instead of creating a second request.
5. By default, see the selected character’s requests. Switch to **All alts**
   for an explicit account-wide overview; selecting another character resets
   the ledger to that character.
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
The exact warning **Protected Quest Item** is appended to supported item
tooltips. Batch 7e uses a larger warm-coloured warning with a glow-like
shadow where the client exposes the font region. Saved quest reasons and
linked note descriptions can appear below it. The pooled font is restored
when the tooltip clears. Position and appearance depend on the client/skin.

This is an Adventurer Companion safeguard. It does not prevent the player or
unrelated addons manually selling, disenchanting, deleting, trading, mailing
or consuming an item. The Batch 4 upgrade/crafting finder and future mail code must call
`AC.Exchange.IsProtected` immediately before acting; unknown/corrupt
exchange state fails closed for these checks.

## Notes and item explanations

Open **Notes & items**, select an alt in the main viewer, then choose the default
Selected character audience (the logged-in character is implicitly Self).
A note can instead be global or target a class, armour tier or profession.
Global notes display a green indicator; non-character notes exclude physical
item inclusions but still accept informative bookmarks.

Enter an optional description/title (up to 100 UTF-8 bytes) and a reminder
(up to 500 UTF-8 bytes); click **Save note**. Multiline text scrolls; Escape
releases keyboard focus. **Display notes** separates character, matching
group and global notes. Search or cycle the audience filter for other notes.

Drop an item into the inclusion grid to stage it; this does not create a
reservation. Choose **Request item** (Self), **Send to alt** (other selected
character) or **Protect item**. The existing ledger rules apply. The draft
can now be linked with **Attach note to item**; the item remains in the
ledger even if the note link is cancelled. For existing entries, use
Manage items, select a record and choose Add item note/Open note. A note
can link to several records for the same recipient; each record has at most
one linked note. Use Unlink note to remove only the explanation. Deleting a
note never removes a reservation or protection; removing a ledger entry
never removes its note. Quantities are edited in the detailed ledger opened from Inclusions.

Unsaved edits stay in the session across page/close/reopen navigation.
Switching the main viewer to another character saves the unsaved draft in
session memory under its original character and presents the new character’s
context; returning restores the draft. No right-hand alt picker or silent
recipient reassignment remains. Global/group scopes remain independent.
Changing note or explicitly discarding a dirty draft requires confirmation.
Save before reloading. A stale draft must be reconciled before saving.
See ADVENTURE.md for bookmarks, recipes and navigation.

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
unchanged. No game SavedVariables file is included in the project update. Batch 7e
adds optional title, group audience and noteID links without resetting schema
1. Back up AC_EXCHANGE with WoW fully closed before upgrading. Restore that
backup if reverting to older code; previous builds do not understand the
new group and link fields.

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

Batch 6 introduced actionable bookmarks. Since Batch 7e they live in the
shared Notes & items and Patterns pages. Existing notes and bookmarks retain
their identities and contents. See ADVENTURE.md. No automated
crafting/purchase or mail sending is added.


## AC-006 — release-candidate controls

The workspace uses Notes / Request Item / Display Notes / New Note. The
Patterns action is available in the editor. Clicking an inclusion with an
attached note opens its explanation and highlights only that selected item;
unlinked records still open the existing ledger for review. The highlight
is not a new reservation or a change to protection. Manage items remains
available for detailed quantities, removal, requests and outgoing review.
The Mail shortcut opens the dispatch review, preferring the selected alt.
