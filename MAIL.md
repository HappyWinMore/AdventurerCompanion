# Character Mail — Batch 5 (development)

Adventurer Companion extends Character Exchange with a mailbox review window.
It uses the actual logged-in character's carried bags, not remote Syndicator
snapshots. No inventory database is created.

## Using it

1. Log in to both participating characters once after installing Batch 5,
   so their faction and self-found status can be collected.
2. Create outgoing reservations (including Ctrl-click upgrade candidates)
   in Character Exchange. At a mailbox, Character Mail opens if there are
   outgoing reservations, outstanding alt requests or an unresolved dispatch.
   It can also be opened or closed with `/ac mail`.
3. Alt requests shows unreserved demand and eligible current stock.
   Queue deliberately reserves the displayed available amount.
4. Outgoing groups the sender's reservations by recipient. Prev/Next alt
   and page controls review the proposed shipment. Counts show proposed
   quantity / queued quantity. Protected items and unavailable items are
   excluded from the draft, not deleted.
5. Open the game's normal **Send Mail** tab with a completely empty draft.
   Click **Prepare draft**. If supported, AC fills the recipient and subject
   and attaches the verified items. It never invokes SendMail or clicks Send.
   Check the actual recipient, items, quantities and postage, then press the
   game's **Send** button yourself, or cancel manually.
6. On the Pending tab, inspect the planned and readback-verified quantities.
   Only after actually sending those exact verified items to that recipient,
   click **Confirm sent**, then click again to acknowledge. An observed
   MAIL_SEND_SUCCESS event is advisory, not proof of recipient or quantity.
   The confirmation atomically reconciles verified amounts, leaving any
   unverified or unprepared amounts queued.
7. If a draft was canceled, interrupted, edited, or the delivered quantities
   are uncertain, return any cursor item, resolve the native draft yourself,
   and choose **Release journal** twice. Nothing is marked fulfilled.
   Use Exchange's existing manual Record sent/transfer action for any
   quantities you independently know were delivered. Do not send again
   simply because a journal has an uncertain status.

## Conservative safeguards and limitations

- Automatic preparation requires a known unambiguous same-realm, same-faction
  alt, observed non-self-found status and usable native APIs. Unknown eligibility
  is not assumed. Cross-realm/faction, unsupported clients and uncertain
  items require manual review. Existing queues are still shown.
- Carried modern bags only (0–4 plus reagent bag if explicitly identified).
  Locked, bound, unknown-binding, uncached and protected items are excluded.
  Ordinary unbound, bind-on-equip and bind-on-use types only. Exact variant
  reservations take precedence over generic reservations; other recipients'
  allocations are not consumed. Each physical slot is used at most once per
  draft. Attachment limits and remaining stock may produce partial shipments.
- An existing name, subject, body, COD, money or attachment blocks preparation.
  Unreadable draft/cursor, combat, pending mail command, changed stock or
  modified draft, unavailable movement APIs and insufficient known funds stop
  preparation. Final postage is always reviewed in the native window.
- Each movement is initiated only by the Prepare click, never by mailbox
  opening or bag updates. The client must support pickup/split and immediate
  attachment readback; if it is asynchronous, restricted or errors, AC stops.
  AC does not clear the cursor, detach items, send mail, retry on timers or
  overwrite a draft. Inspect any interrupted draft and cursor manually.
- Journal AC_MAIL_DISPATCH (version 1) is stored separately from AC_EXCHANGE.
  Before modifying native mail, it records the planned recipient and items;
  verified flags are added only after matching native readback. Pending
  entries lock their affected queue records and block subsequent automatic
  preparation by the same sender. Reloads retain them as uncertain. Malformed
  or newer journal formats remain untouched and disable auto preparation.
- If native mail APIs are unavailable, use the Outgoing ledger as a manual
  packing checklist, attach items yourself, review and send yourself, then
  record actual sent quantities with Exchange's existing manual controls.
  A journal must be resolved first if automatic preparation was attempted.
  AC cannot guarantee actual mail delivery or prevent a player manually
  mailing a protected item. Protection prevents AC from queuing/attaching it.

## Live acceptance checklist (not yet verified)

- On two known characters, confirm eligibility observation after login.
- Open a mailbox with and without relevant records; no draft changes.
- Inspect Outgoing and Alt requests, recipient navigation, pages and text.
- Use a cheap, non-protected item stack; verify recipient, subject, exact
  split quantity and native postage. Do not send until checked.
- Try existing native recipient/subject/body/money/attachment and verify
  nothing is overwritten; try a cursor item, protected item and stale queue.
- Send one low-value test mail yourself; confirm the native success state,
  journal and request totals before and after explicit confirmation.
- Cancel another draft; verify that no request was fulfilled. Reload with
  an unresolved journal; check it persists and release or reconcile manually.
- Check UI, Escape, movement, error logs/BugSack and addon compatibility.
- If automatic preparation cannot be used on Forever, report the exact
  error and use the documented manual workflow. Do not publish until the
  required live regressions are completed.

Offline simulation verifies control flow, not secure execution/taint, native
frame signatures or real delivery. Re-run Lua 5.1 compilation, regression
suite, packaging tests and GitHub Actions before merging.


## AC-006 — access and troubleshooting

From Notes, open Manage items and click **Mail** in the ledger, or type
`/ac mail`. The review is available without opening a mailbox; preparation
requires the actual mailbox's Send Mail tab. Use **Open Send Mail** when
available, or click the native tab manually and Refresh. This does not
press the final Send button. The review defaults to outgoing shipments,
or alt requests when no outgoing shipments exist and requests are present.
The selected recipient is preferred when opening from the ledger.

Prepare draft stays disabled when the client reports a trial restriction,
mail is not open, the draft is occupied, the cursor is occupied, the
operation is pending, eligibility cannot be verified, or no eligible
quantity exists. The panel explains the blocker. If the recipient's
faction/self-found metadata is missing, log into that character to collect
it. A positive client-reported restriction is never bypassed. Normal
native mail access is a prerequisite; the general Starter Edition mailing
restrictions are described at https://us.battle.net/support/en/article/3226
(actual Forever account capabilities must be checked in game).

The attachment reader accepts empty-slot zero sentinels but never treats
an occupied slot with unknown identity or quantity as empty. Existing
drafts, uncertain attachments and journals stay protected. As before,
only the user sends; then confirm recorded verified quantities explicitly.
Live preparation and actual delivery are not established by mock tests.
