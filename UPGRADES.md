# Equipment and Crafting Intelligence — development guide

Copyright © 2026 HappyWinMore. All rights reserved.

**Batch 4 development checkpoint. Not a public release.** Requires Batch 3.
These features have passed Lua 5.1 offline tests, not the real Forever client
or a real Ellesmere skin/layout test. The public version remains 0.5.0.

## Quick start

1. Log into each character once with the updated addon enabled. The original
   character snapshots are retained; Adventurer Companion also records known
   numeric weapon/armor skill lines when the API is readable.
2. On the character holding equipment, open the viewer using `/ac` or the
   minimap/DataBroker launcher. Select another character in the dropdown.
3. **Bags** mode is the default. A green-bordered 34-pixel candidate icon and
   plus sign appear beside an equipment slot if an eligible candidate is found.
   The existing equipped icon remains exactly where it was. No candidate icon
   is shown for slots with no verified suggestion.
4. Hover the candidate to see its name, the alt, existing item, estimated
   score gain, stat differences and source. An empty-slot suggestion is
   explicitly described as such. Shift-click links the item to chat.
5. **Click** a bag candidate to queue one item to that selected alt (the
   original Ctrl-click shortcut also works). Hover still shows the comparison.
   The recommendation and current stock are recomputed at click time.
   Character Exchange opens its Send to alt tab for the selected recipient
   unless an unsaved note is being edited (save it first, then switch tabs).
6. Alternatively open Send to alt and click **Add suggested items** while the
   viewer is in Bags mode. This queues one of each currently displayed
   suggestion, independently rechecking it and skipping stale, protected or
   otherwise invalid choices. It never substitutes an unseen alternative.
7. Review the outgoing list and use Remove (confirm) for any item you do not
   agree with. This is a record only — no item is picked up, attached, equipped,
   crafted, consumed, sold, deleted or mailed by either queuing action.

## Craftable upgrade finder

1. Open your own Blacksmithing, Tailoring, Leatherworking, Engineering or
   other crafting profession window. Wait for its recipes to load. You do
   not have to craft anything or search for a recipe manually.
2. Open each of your other crafting professions once during this login
   session. This builds a transient learned-recipe catalogue for this
   character only; linked and guild profession views are not scanned.
3. Select an alt in Adventurer Companion and click **Bags** in the viewer's
   upper right to switch to **Crafts**.
4. Amber-bordered candidate icons appear in the same positions. A **C**
   indicates that the simple recipe's materials appear to be available in
   carried bags; **!** means materials are missing or availability is unknown.
5. Hover to see the recipe, estimated equipment comparison and per-material
   available/required counts. The material check is conservative: items
   reserved in outgoing queues and Protected Quest Items do not count as
   available. Bank, mail, guild and vendor stock is not assumed available.
6. Optional: **Ctrl-click** the craft candidate to create requests for
   missing materials for the current crafter. Existing outstanding demand
   for a reagent is subtracted so repeated clicks do not inflate the request.
   Protected materials are skipped. A material request is not an order to
   craft; each reagent is processed separately and individual failures are
   reported. Craft manually, then switch back to **Bags** to queue the item.

The recipe scan is session-local. It never persists another character's
recipe list, never automatically opens a profession, and clears the cached
catalogue on skill-line changes or a change of current character. Open the
profession again after relogging, a changed skill line, or if recipes have
not loaded. Recipe eligibility requires the learned flag, deterministic
item output and readable simple material requirements. A craftable recipe
with a Bind-on-Pickup output is not an alt mail candidate.

## Selection and scoring

The finder uses the selected character's saved Syndicator equipment and
AC_DATA level, class and specialization. The source is the logged-in
character's live carried bag stock, not bank or other characters' stock.
No equipment or bag database is duplicated. Item lookups use the exact link
variant where present; results and metadata lookup cache are transient.

- Verify required level and supported slot, numeric armor/weapon subclasses
  and class rules. Warrior/Paladin plate and Hunter/Shaman mail are available
  in the level-40 progression rule only with evidence of learned proficiency
  (or existing equipped armor of that type).
- Require evidence for weapon subtypes from saved skill lines or the alt's
  existing equipped gear. Off-hand weapons need a compatible main hand
  and dual-wield evidence. Shields and relics use class rules.
- Never recommend gear against an unresolved occupied slot. Avoid a
  two-handed suggestion that would replace a separately occupied off-hand,
  or a simultaneous incompatible off-hand suggestion. Do not recommend
  replacing a two-hander with a one-hander (or vice versa) without a future
  full loadout comparison.
- Show at most one recommendation per slot in each mode, and do not allocate
  one base item ID to two slots. Distinct rings can be assigned to distinct
  slots. An exact different random suffix may improve the same base item
  already worn in the same slot.
- Only items marked unbound in the current bags and with known transferable
  base binding (none, bind-on-equip, bind-on-use) qualify for bag results.
  Existing outgoing reservations are deducted across all recipients and
  item variants. Quest protection overrides the finder in both modes.
  Bag suggestions also exclude an item ID already queued for the intended
  recipient (from any sender). A suggestion-generated outgoing record keeps
  an optional equipment-slot marker; that slot will not suggest more bag
  gear while the reservation exists. Removing/reconciling the record frees
  the slot. Old/manual records require no migration; their item ID is still
  respected, but they are not assigned a speculative upgrade slot.
- Item level/rarity by themselves are not evidence of an upgrade. A
  weighted base-stat score uses broad role profiles: melee, agility melee,
  hunter, tank, caster and healer. In an occupied slot, a positive gain
  above a small threshold is required. Known weapon DPS is included when
  comparing weapons, and armor and common combat stats are considered.
  Tooltips disclose the profile and actual weighted-stat differences.
- Existing item's known Equip/Use/proc/set effects prevent a normal
  comparison because their value is not scored. Candidate effects are
  not scored. No automatic upgrade claims are made on incomplete metadata.

## Deliberate limitations

Recommendations are **possible upgrades**, not simulated best-in-slot or
guaranteed mailable/equippable gear. Stat weights are initial heuristics,
not class simulation results; e.g. Feral Combat cannot distinguish bear
and cat from the saved talent tree alone. Unallocated or mixed talent trees
use a class fallback profile. Weapon speed, damage type, socket/gem,
enchant, proc, set bonus, resistance and many special mechanics are not
fully valued. Do not replace equipment without checking the tooltip.

For safety this implementation skips unique items, items with explicit
class/race/extra skill/reputation/faction requirements, account/quest-bound
or Bind-on-Pickup outputs, unsupported custom gear, and tooltip data that
cannot be interpreted. The restriction parser is English-only (enUS/enGB)
until localized tooltip handling is tested. This may omit legitimate
upgrades; missing suggestions are safer than unsafe queue recommendations.
Class allowlists are a conservative initial Forever rule set; verify
especially on custom classes and high-level or changed weapon training.
Item records may be delayed by the game cache and alt information is as of
the last collected snapshot.

The material check does not predict crafting stations, tools, recipe
cooldowns, specialization requirements, alternative/quality reagents,
client restrictions or other conditions. Unsupported variable-output and
complex required reagent recipes are omitted. Ready means the simple
materials appear available, not that the recipe can definitely be crafted
right now. No automatic craft API is called.

No mailbox preparation is performed in this batch. The eventual dispatcher
must freshly verify actual binding, trade/realm/faction restrictions,
recipient identity, quantities and protection. The final Send remains
manual, always. Click (or Ctrl-click) and Add suggested items queue records
only after recalculation. In Crafts mode, normal click remains informational,
and Ctrl-click requests missing materials; the bulk bag button is disabled.
Direct manual actions and other addons are outside the protection guard.

## Live-client acceptance checklist (when authorized account is available)

- Log into both test characters; inspect `/acdebug` for matched character,
  learned skill count, recipe scans, and readable bag stock.
- Select the other alt. The original gear, professions, selection dropdown,
  frame dragging, minimap and existing Exchange behavior remain unchanged.
- Inspect possible upgrades for an empty or weak slot. Check that the
  34-pixel icons fit beside the equipment rows and the bottom weapon slots
  without overlapping surrounding content; check normal and Ellesmere skin.
- Verify an item above the alt's level, plate below level 40, mail for a
  low-level hunter/shaman, untrained weapon, bound item, protected item,
  and occupied two-handed/off-hand combinations are excluded.
- Try better/worse stats at the same slot and exact random-suffix items.
  Check tooltip, shift-click linking, ordinary/Ctrl-click queue behavior,
  and opening the selected alt's Send to alt tab. Bulk-add a few suggestions,
  repeat it, remove one unwanted row and check that its suggestion returns.
  Switch recipients and Crafts mode; confirm no unrelated queues are added. Move
  or remove a bag item while the viewer is open; the icon must disappear
  after the bag event. Protection added while visible clears suggestions.
- Open your crafting profession with one learned equipment recipe.
  Toggle Crafts; verify the recipe/actual required materials against
  the real profession window. Compare ready vs missing materials.
  Test Ctrl-click twice; requests appear under Needed for self without
  inflated quantities. Remove test requests/reservations manually.
- Open another own crafting profession, then switch back. Verify the
  session catalogue and verify a linked profession does not contaminate it.
- Verify new skills are recorded only for the character logged in and
  snapshots survive a full game exit; the session recipe catalogue resets.
- Review BugSack/Lua errors. No mail should have been sent or attached.

## API reference

- [Forever GetItemInfo signature](https://wowaddons.gg/forever-api/GetItemInfo)
- [C_Item.GetItemStats (Forever)](https://warcraft.wiki.gg/wiki/API:C_Item.GetItemStats)
- [C_TooltipInfo.GetHyperlink (Forever)](https://warcraft.wiki.gg/wiki/API:C_TooltipInfo.GetHyperlink)
- [Forever C_SkillInfo](https://braden1996.github.io/wow-forever-luau-types/api/namespaces/C_SkillInfo/)
- [Forever SkillLineAttributes](https://braden1996.github.io/wow-forever-luau-types/api/structures/SkillLineAttributes/)
- [Forever C_TradeSkillUI](https://braden1996.github.io/wow-forever-luau-types/api/namespaces/C_TradeSkillUI/)
- [Forever profession API notes](https://github.com/matejkadlec/forever-addons/blob/master/docs/forever-api-notes.md)
- [Binding type values](https://warcraft.wiki.gg/wiki/Enum.ItemBind)
- [Warrior armor progression](https://www.warcrafttavern.com/forever/guides/warrior/)
- [Hunter armor progression](https://www.warcrafttavern.com/forever/guides/hunter/)
- [Shaman armor progression](https://www.warcrafttavern.com/forever/guides/shaman/)

These references informed compatibility choices, but the actual installed
client and third-party addon integration still require the acceptance checks.
