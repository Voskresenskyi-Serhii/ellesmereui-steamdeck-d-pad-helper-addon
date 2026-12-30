# Changelog

## Unreleased

- Fixed: while the game asks to confirm equipping an item that binds, X could use the item again behind the question,
  and the bar under the bags still showed its own buttons. Now the question has all the buttons until it closes.

## 0.2.6

- Fixed: in a bag window with a scrollbar the D-pad moved the cursor past the visible part and the items did not
  scroll. The bags, the bank and the category sidebar now scroll to follow the cursor.

![The bags scrolled down to the cursor](https://raw.githubusercontent.com/Voskresenskyi-Serhii/ellesmereui-steamdeck-d-pad-helper-addon/master/media/bag-scroll.png)

## 0.2.5

- **Bank:** the pad now drives EllesmereUI's bank window too. L2 takes the cursor to the bank, R2 back to the bags, and
  the focus glow follows. X moves the focused item between the bags and the bank tab shown; A picks it up and puts it
  down in either window. A refundable item still goes to the warband bank with the mouse, where the game asks to
  confirm.
- **Bind to action bar:** Y → "Bind to action bar" on a usable item (food, potion, sleeping bag). Hold LT, RT or both
  to pick the bar and press the button the item should go to; B cancels. What was in that slot is replaced: Blizzard's
  own binding window, which offers to rebind the old action, is blocked when an addon opens it.
- Fixed: a quest started by an item (the quest window opens over the bags) could not be accepted. The quest window now
  gets A and B as soon as it opens, and the bags get them back when it closes.
- Fixed: a `/reload` during combat showed "blocked" for this addon.

![Bags with the bank open: the cursor in the bags](https://raw.githubusercontent.com/Voskresenskyi-Serhii/ellesmereui-steamdeck-d-pad-helper-addon/master/media/bank-bags.png)

![L2: the cursor in the bank](https://raw.githubusercontent.com/Voskresenskyi-Serhii/ellesmereui-steamdeck-d-pad-helper-addon/master/media/bank-window.png)

## 0.2.4

- **A and X have swapped, to match the game's own bags.** A now picks an item up and puts it down. X does what fits the
  item: sell at a merchant, attach to a letter, equip, use, read or open.
- B puts a held item back first and closes the bags only on the next press.
- New bar under the bags: it shows what A, X, Y and B do to the focused item, for example "Sell" at a merchant.
- The focus glow follows the pad: the bags light up while the cursor is in them, and the merchant, mailbox or other
  window does not. Its button legend is hidden for that time too. Color and opacity come from the game's gamepad
  settings.
- Open bags close when combat starts, since the pad cannot close them during a fight. A held item goes back to its slot.
  With a merchant or another such window open they stay.
- Button icons match the connected controller (letters or shapes).

## 0.2.3

- The item menu (Y) and the addon's messages follow the game client's language. They were always in Ukrainian before.
  Translations for all client languages are in `Locale.lua`; corrections are welcome.
- Fixed: "Pin / Unpin" in the item menu did nothing.
- New hint above the bags while a merchant, mailbox, auction house or character window is open: it shows which trigger
  switches between that window and the bags (R2 to the bags, where A sells the item; L2 back).
- The item menu widens to fit long item names and translations.

## 0.2.2

- Character window: the game's own pad navigation drives it, like the merchant, mailbox and auction house (L2/R2, B). A
  on a bag item equips it.

## 0.2.1

- Auction house: the game's own pad navigation drives it, like the merchant and mailbox (L2/R2, B). A on a bag item
  picks it up and hands the pad back, so the next A drops it on the sell slot.

## 0.2.0

- Merchant and mailbox: the game's own pad navigation drives the window again (buy stacks, pages, tabs, letters,
  attachments). R2 takes the pad to the bags, where A sells or attaches the item; L2 hands it back. B always closes the
  window the game's way. Nothing of the window's own code runs from the addon any more, so closing it no longer shows
  "blocked" for SetPreferredGamepadInteractTarget().
- A no longer keeps the last slot's "use" once the bag focus is gone.

- Delete checks that the slot still holds the exact confirmed item (by item GUID) before and after pickup. Rare and
  better items are left to Blizzard's typed confirmation.
- Combat: the pad hands every button back to the game for the whole fight. A can no longer fire a stale "use" for the
  previously focused slot, or after the bags were closed mid-fight. After combat, A follows the current focus.
- Fixed: a D-pad press before combat could swallow all gamepad buttons during combat while the bags were open.

## 0.1.0

- EllesmereUI bags replace Blizzard's bags under the Gamepad interface style.
- The gamepad bag button opens and closes them.
- D-pad moves over item slots, the sidebar and the header buttons.
- A uses, equips or sells the item, or presses the focused button. X picks an item up and puts it down. Y opens the item
  menu (pin/unpin, delete with confirmation). B closes the menu or the bags.
