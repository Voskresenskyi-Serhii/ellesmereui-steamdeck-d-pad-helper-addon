# Bags Pad for EllesmereUI

Lets you use [EllesmereUI](https://www.curseforge.com/wow/addons/ellesmereui)'s bags with a controller
under WoW's **Gamepad interface style** (Steam Deck, Xbox/PlayStation pads).

EllesmereUI deliberately keeps Blizzard's bags when the Gamepad style is on,
because Blizzard's D-pad navigation cannot reach its bag window. This addon
makes the EllesmereUI bags show up anyway and adds D-pad controls to them.
It changes no EllesmereUI files. EllesmereUI updates keep working, and
disabling this addon restores the stock behaviour.

![Opening the bags from the gamepad menu](media/open.gif)

## Status

The addon is still in development and testing. Bug reports, ideas and tests in
game are very welcome: leave a comment on CurseForge or open an issue here.

Some things may be inconvenient or not possible yet, for a while or for good.
WoW limits what an addon may do under the Gamepad interface style, and
Blizzard's own updates change it from time to time.

## Controls (while the bags are open)

| Button | Action |
| --- | --- |
| Bag button | Open / close the bags |
| D-pad | Move between item slots, the sidebar and header buttons; the window scrolls to follow |
| A | Pick up / put down the item (move, swap), or press the focused button |
| X | What fits the item: sell, attach to mail, move to / from the bank, equip, use, read or open |
| Y | Item menu: bind to the action bar, pin / unpin, delete (asks to confirm; Rare and better only through Blizzard's own delete) |
| B | Put the held item back, else close the menu, then the bags |
| L2 / R2 (merchant, mailbox, auction house, character window, quest window) | Hand the pad to the game's own navigation / back to the bags |
| L2 / R2 (bank) | Cursor to the bank window / back to the bags |

A, X and B do the same as on the game's own bags. A bar under the bags names
what the buttons do to the focused item.

At a merchant, mailbox, auction house or character window the game's own
navigation drives that window as soon as it opens (buying stacks, pages, tabs,
letters, attachments). R2 takes the pad to the bags, where X sells the item
(merchant), attaches it (Send Mail tab) or equips it (character window).
B closes the window the game's way.

At the auction house A or X on a bag item picks it up and hands the pad back to
the game; A on the sell slot then drops it there.

A quest window that opens over the bags (a quest started by an item) gets A and B
at once; the bags get them back when it closes.

At the bank L2 takes the cursor to EllesmereUI's bank window and R2 back to the
bags. X moves the focused item between the bags and the bank tab shown.

A hint above the bags shows which trigger switches.

Y → "Bind to action bar" on food, a potion or another usable item waits for a
button: hold LT, RT or both to pick the bar, as in combat, and press the button
the item should go to. B cancels.

All other buttons keep working as usual. Confirmation popups go back to
Blizzard's own gamepad navigation.

| Sidebar categories | Item navigation | Move item, item menu |
| --- | --- | --- |
| ![Sidebar categories](media/sidebar.gif) | ![Item navigation](media/navigate.gif) | ![Moving an item and the item menu](media/move-and-menu.gif) |

## Requirements

- EllesmereUI with its Bags module enabled
- Gamepad interface style on

## Limitations

- In combat the pad controls are off and every button works as usual (WoW locks
  the needed calls during combat). Open bags close when combat starts, unless a
  merchant or another such window is open. Bags opened during the fight get their
  navigation when it ends.
- The stack-split dialog has no D-pad support yet.
- "Bind to action bar" replaces what was in that slot. Blizzard's own binding
  window (it offers to rebind the old action) cannot be opened by an addon: the
  game blocks it.
- Items placed on the ground (sleeping bag, campfire) say "Out of range" on X
  when nothing is targeted: under the Gamepad style the game puts the placement
  circle under your target, from its own bags and action bars too. Target
  yourself, then press X twice on the item.

## How it works

- EllesmereUIBags asks `EllesmereUI.PadGamepadUI()` whether to stand down.
  This addon wraps that function and answers *no* only when the caller is the
  bags module. Every other EllesmereUI module gets the real answer.
- Under the Gamepad style, `WorldFrame` receives pad buttons before key bindings
  run. So a gamepad-enabled frame is shown together with the bag window and
  takes the D-pad, A, Y and B. X on an item falls through to a secure override
  binding (`/use bag slot`).

## Translations

The addon's texts are in [Locale.lua](Locale.lua) and follow the game client's
language. Corrections from native speakers are welcome.

## Tests

`lua tests/test_bagspad.lua` runs offline checks against a small WoW API mock
(item use, safe delete, combat behaviour).

## License

MIT, see [LICENSE](LICENSE). Not affiliated with EllesmereUI or its author.
