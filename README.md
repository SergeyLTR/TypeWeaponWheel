# TypeWeaponWheel

Version 1.0.

[Русская инструкция](README.ru.md)

## How to use

This is how the mod works until you edit `keys.txt`. Default keys: **Caps Lock**, **Space**, **middle mouse button**, and the digits **0–9**.

1. Open the inventory once per session. Until you do, the wheel cannot equip a weapon.
2. Hold **Caps Lock**. The wheel stays on screen while the key is held, and the character keeps moving. Release **Caps Lock** and the wheel closes.
3. Move the cursor onto a weapon and press **Space** or the **middle mouse button**. The weapon goes into the active slot.
4. Digits **0–9** work only while the wheel is open. With the cursor on a weapon, the digit remembers it. With the cursor off a weapon, the same digit immediately equips the remembered weapon.
5. When more than one layer is shown, the square buttons on the wheel and the mouse wheel change the layer. The included `keys.txt` uses two layers and hides the key hint on the wheel.

Copy the whole mod folder into `ue4ss\Mods\` of the Queen's Domain install you want to mod. The drive and the Windows user name can be anything. Keep the folder name `TypeWeaponWheel`: the game looks for settings at `Mods\TypeWeaponWheel\keys.txt` next to the game executable. This folder should contain `keys.txt`, `locale.txt`, `enabled.txt`, `RmbWatch.exe`, and a `Scripts` folder beside this file. The mod starts `RmbWatch.exe` itself. Without that file, the right-mouse fill on the hold buttons does not run. The program only checks whether the right mouse button is held, and it exits shortly after you leave the game.

`ue4ss\Mods\mods.txt` needs this line:

```
TypeWeaponWheel : 1
```

Put it after `BPModLoaderMod`. `enabled.txt` already contains `1`.

The game reads `keys.txt` once, at startup. Quit Queen's Domain completely, edit the file, then start the game again.

## Keys

`keys.txt` is in this same mod folder, next to `README.md`. That is the file to edit. The path depends only on where the game is installed, for example:

`<Steam folder>\steamapps\common\QueensDomain\QueensDomain\Binaries\Win64\ue4ss\Mods\TypeWeaponWheel\keys.txt`

Change the `wheel` and `select` lines. Lines that start with `#` are ignored.

- `wheel` is the key you hold to open the wheel. The default is `CapsLock`.
- `select` is the key that takes the weapon under the cursor while the wheel is open. You can have more than one of these lines. The defaults are `SpaceBar` and `MiddleMouseButton`.

Write the name as one word, with no spaces and no quotes.

Example: open the wheel with Left Alt, and select a weapon with F or the middle mouse button.

```
wheel=LeftAlt
select=F
select=MiddleMouseButton
```

Common names:

| Key | Write this |
| --- | --- |
| Caps Lock | `CapsLock` |
| Space | `SpaceBar` |
| Middle mouse button | `MiddleMouseButton` |
| Right mouse button | `RightMouseButton` |
| Left Alt | `LeftAlt` |
| Right Alt | `RightAlt` |
| Left Shift | `LeftShift` |
| Right Shift | `RightShift` |
| Left Ctrl | `LeftControl` |
| Right Ctrl | `RightControl` |
| Tab | `Tab` |
| Enter | `Enter` |
| A letter | the letter itself, for example `F` or `Q` |
| F1–F12 | `F1`, `F2`, … |

Do not put digits `0`–`9` on `wheel` or `select`. On the open wheel those digits assign a weapon and call one that is already assigned.

- `layers` is how many layers to show, a whole number from 1 to 4. If the line is missing, there are four layers.
- `hint` is the select-key hint on the wheel. `1` shows it, `0` hides it. If the line is missing, the hint is on.

Any other `layers` value is not applied. When the wheel opens it shows “set the layer count from 1 to 4” in the game's language and keeps the previous valid count, or four if there was none yet. Layer assignments that are hidden because of this stay in the mod's save.

The wheel shows as many layer buttons as `layers` accepts. With one layer, the layer number in the center of the wheel and the square layer buttons are hidden. The three weapon-slot names on the wheel stay. The inventory panel still has as many “Layer” rows as `layers`, including when there is only one.

If you delete `keys.txt`, the mod starts with Caps Lock, Space, and the middle mouse button. To configure the keys again, put the file back in the mod folder.

## Layers and digits

Layer assignments and digit bindings are stored per Windows user, not in the mod folder:

`%LOCALAPPDATA%\QueensDomain\Saved\TypeWeaponWheel\`

You can paste that path into File Explorer. The inventory window sits on the right, below the top edge. Its position is not configurable.

If `layers` is 2 and `layers.txt` assigns a weapon to layer 3 or 4, those lines are hidden and are not deleted. When the layer count is high enough again and the game is restarted, those assignments return to the wheel.

## Inventory panel

The panel opens when a weapon is selected in the inventory. A layer button assigns that weapon to the layer. Only the layer that already holds the open weapon is filled with the copper color. The other layers stay dark, even if another weapon is on them.

- **Remove** works on a normal click. It takes the open weapon off its layer and off digits `0`–`9`. It does not touch other weapons.
- **Clear layer** takes every weapon off that layer, and clears digits `0`–`9` that were bound to those weapons. It does not touch other layers.
- **Reset all** clears every layer assignment, including hidden layers 3 and 4, and every digit `0`–`9`.

**Clear layer** and **Reset all** do not run on a short click. Hold the button for 1.5 seconds: an orange fill grows inside it. Release early and the fill disappears without clearing anything.

Hold the right mouse button once and keep holding until the fill finishes. With the left mouse button, the fill starts on the second press: the first press only highlights the button, and you hold the next one.

## Language

The mod's labels are in `locale.txt` next to `keys.txt`. You can edit that file. Weapon names are not in it: the game supplies those, and `main.lua` is not part of the translation.

Queen's Domain itself has text for these cultures: `en`, `de`, `fr`, `es-419`, `ja`, `pt-BR`, `ru`, `zh-Hans`. `en-US-POSIX` is the same English text, so the mod uses the `[en]` section. A code such as `ru-RU` or `en-US` uses the parent language. Until the culture has been read, the labels stay in Russian.

The mod reads the culture when the wheel or the inventory panel opens. `keys.txt` is still read once, when the game starts. If the game itself changes language only after a full restart, the mod switches after that same restart.

## Equipping from the wheel

A weapon chosen on the wheel is placed in the active slot through the inventory menu. Right after a save loads, before the inventory has been opened once, that menu does not exist and a change from the wheel does nothing. The hidden menu the mod uses only to build the weapon list is not used for equipping. Open the inventory once per session, and the wheel can then change the weapon in the active slot.
