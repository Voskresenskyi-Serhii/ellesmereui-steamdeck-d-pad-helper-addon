# Changelog

## Unreleased

- Mailbox: the game's own pad navigation reaches the mail again (letters, attachments, tabs, A opens a letter); R2 takes the pad to the bags (A attaches an item on Send Mail), L2 hands it back.
- A no longer keeps the last slot's "use" once the bag focus is gone.
- Merchant: the D-pad moves between the bags and the merchant's goods and page arrows; L2/R2 jump between them. A buys the item's stack (buyback on the Buyback tab) and sells a bag item; it no longer buys the merchant's own selection instead. The pad never runs the merchant's own tab/close/tooltip scripts, so closing it no longer shows "blocked" for SetPreferredGamepadInteractTarget().

- Delete checks that the slot still holds the exact confirmed item (by item GUID) before and after pickup. Rare and better items are left to Blizzard's typed confirmation.
- Combat: the pad hands every button back to the game for the whole fight. A can no longer fire a stale "use" for the previously focused slot, or after the bags were closed mid-fight. After combat, A follows the current focus.
- Fixed: a D-pad press before combat could swallow all gamepad buttons during combat while the bags were open.

## 0.1.0

- EllesmereUI bags replace Blizzard's bags under the Gamepad interface style.
- The gamepad bag button opens and closes them.
- D-pad moves over item slots, the sidebar and the header buttons.
- A uses, equips or sells the item, or presses the focused button. X picks an item up and puts it down. Y opens the item menu (pin/unpin, delete with confirmation). B closes the menu or the bags.
