# Bags Pad for EllesmereUI

Lets you use [EllesmereUI](https://www.curseforge.com/wow/addons/ellesmereui)'s bags with a controller
under WoW's **Gamepad interface style** (Steam Deck, Xbox/PlayStation pads).

EllesmereUI deliberately keeps Blizzard's bags when the Gamepad style is on,
because Blizzard's D-pad navigation cannot reach its bag window. This addon
makes the EllesmereUI bags show up anyway and adds D-pad controls to them.
It changes no EllesmereUI files. EllesmereUI updates keep working, and
disabling this addon restores the stock behaviour.

![Opening the bags from the gamepad menu](media/open.gif)

## Controls (while the bags are open)

| Button | Action |
|---|---|
| Bag button | Open / close the bags |
| D-pad | Move between item slots, the sidebar and header buttons |
| A | Use / equip / sell the item, or press the focused button |
| X | Pick up / put down the item (move, swap) |
| Y | Item menu: pin / unpin, delete (asks to confirm; Rare and better only through Blizzard's own delete) |
| B | Close the menu, then the bags |
| L2 / R2 (merchant, mailbox, auction house, character window) | Hand the pad to the game's own navigation / back to the bags |

At a merchant or mailbox the game's own navigation drives that window as soon
as it opens (buying stacks, pages, tabs, letters, attachments). R2 takes the pad
to the bags, where A sells the item (merchant), attaches it (Send Mail tab) or
equips it (character window).
B always closes the window the game's way.
A hint above the bags shows which trigger switches.

At the auction house A on a bag item picks it up and hands the pad back to the
game; A on the sell slot then drops it there.

All other buttons keep working as usual. Confirmation popups go back to
Blizzard's own gamepad navigation.

| Sidebar categories | Item navigation | Move item, item menu |
|---|---|---|
| ![](media/sidebar.gif) | ![](media/navigate.gif) | ![](media/move-and-menu.gif) |

## Requirements

- EllesmereUI with its Bags module enabled
- Gamepad interface style on

## Limitations

- In combat the pad controls are off and every button works as usual (WoW locks
  the needed calls during combat). Bag navigation comes back when combat ends.
- The stack-split dialog has no D-pad support yet.

## How it works

- EllesmereUIBags asks `EllesmereUI.PadGamepadUI()` whether to stand down.
  This addon wraps that function and answers *no* only when the caller is the
  bags module. Every other EllesmereUI module gets the real answer.
- Under the Gamepad style, `WorldFrame` receives pad buttons before key bindings
  run. So a gamepad-enabled frame is shown together with the bag window and
  takes the D-pad, X, Y and B. A on an item falls through to a secure override
  binding (`/use bag slot`).

## Translations

The addon's texts are in [Locale.lua](Locale.lua) and follow the game client's
language. Corrections from native speakers are welcome.

## Tests

`lua tests/test_bagspad.lua` runs offline checks against a small WoW API mock
(item use, safe delete, combat behaviour).

## License

MIT, see [LICENSE](LICENSE). Not affiliated with EllesmereUI or its author.
