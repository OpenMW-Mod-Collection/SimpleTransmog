# AGENTS.md

## Entrypoints and layout

- `SimpleTransmog.omwscripts` is the executable manifest; there is no `main.lua`, package manager, build script, or CI.
- Script scopes: MENU `settingsMenu.lua` owns the settings page and keybinding UI; GLOBAL `settingsGlobal.lua` registers the settings group and `global.lua` is the world-logic stub; PLAYER `player.lua` owns the dependency check, input, and UI.
- Player/global state is not shared; use OpenMW events between them. UI/input stay out of GLOBAL; `openmw.world` stays out of PLAYER.
- RMB close is handled in `player.lua` `onMouseButtonRelease(button)`; button id `3` is right mouse. ESC is handled in `onKeyPress(key)` with `input.KEY.Escape`. Both, and the hotkey, use `closeAll()`, which dismisses the picker without its close callback and closes the main menu. Closing only the picker is done by its bottom-right Cancel button or by selecting an item; those still run the picker's close callback so the menu can clear the slot highlight.
- `scripts/SimpleTransmog/ui/picker.lua` owns the item selector: a separate content-sized `commonUI.createWindow()` frame on `Windows`, recreated on every open so it is created after the menu and draws over it. It uses the same `I.MWUI.templates.padding` as the menu plus explicit 8px horizontal/vertical offsets. The filter row and hard-sized (`LIST_SIZE`) `ui.TYPE.Widget` list holder sit in one fixed-size (`CONTENT_SIZE`) `ui.TYPE.Widget` content root; auto-sized Flex parents around the list are avoided because they collapse/reparent the documented UIToolkit `itemList` + `ColumnItem` provider. It uses `commonUI.createWindow()`'s default centered position, so it appears at exactly the same place as the menu; because its root is recreated after the menu on the same `Windows` layer, it draws over it. A UIToolkit `textEdit` filter rebuilds `itemList` rows from a cached row table and `I.UTKTooltips` via list row tooltips. A right-aligned `textButton` row sits below the list in the same fixed-size content root. Clicking either menu icon opens/switches it without closing the menu. It is closed by selection or its bottom-right Cancel button with the menu-facing close callback; RMB/ESC/hotkey close both windows via `closeAll()` and dismiss the picker silently. The matching menu icon label uses the `FontColor_color_link` GMST color only while its picker is open. The picker excludes the item selected in the opposite slot, uses `PICKER_ROW_HEIGHT` for rows, shows a localized, clickable header row for Name/Enchanted/Weight/Value with Yes/No Enchanted cells and ascending/descending sort indicators, uses 32px row icons (the menu keeps the shared 48px icon size), and drives eligibility/tooltips/type matching from `ITEM_TYPE_HANDLERS`.
- `scripts/SimpleTransmog/ui/menu.lua` owns the UI content. The root comes from `scripts/SimpleTransmog/ui/menuWindow.lua`, a thin wrapper around `commonUI.createWindow()` with a content-sized `boxTransparentThick` frame, header, `boxThick` body, and a UIToolkit-safe `destroy()`. Inside the body: a `padding` template plus explicit 8px interval widgets on the left, right, top, and bottom; `props.padding` is not used because it does not inset these auto-sized Flex children. The nested vertical `ui.TYPE.Flex` keeps `autoSize = true`. That Flex contains a top horizontal row with two equal-width icon slots (`SLOT_WIDTH`) so the `back-forth.png` swap texture is the centered midpoint, and a lower action row with a UIToolkit `textEdit` name field and autosized, bottom-aligned `textButton` `Create` / `Cancel` buttons. Selected item icons show `I.UTKTooltips` tooltips on hover, using `picker.getItemTooltip()`.

## Current project constraint

- `scripts/SimpleTransmog/utils/commonUI.lua` is pruned to `createWindow()` and its private helpers; don't re-add buttons, bars, labels, or other helpers from the source mod. The frame wraps content via `boxTransparentThick` / `boxThick`; don't switch it back to a fixed `bordersThick` root, whose body needs a sized parent.
- UIToolkit is an external plugin dependency, not listed in this mod's `.omwscripts`. Keep the player-side check for `UIToolkit.omwscripts` / `I.UIToolkit` (minVersion 5); `player.lua` runs `checkAll`, returns if `I.UIToolkit` is absent, then loads `menu.lua` / `picker.lua`, so `picker.lua` can read `I.UIToolkit.getTheme()` at module load.
- Allowed UIToolkit surface: `Components.textEdit` and `Components.textButton` in the menu action row, `Components.textEdit` for the picker filter, `Components.textButton` for the picker's bottom-right Cancel button, and `Components.itemList` plus `I.UTKTooltips` for item pickers. The frame, static layout, modes, input registration, and settings stay built-in (`openmw.ui`, `I.MWUI`, `I.UI`, `openmw.input`, `I.Settings`, `openmw.storage`).
- Lazy-require UIToolkit internals such as `scripts.UIToolkit.components.list_items.column_item`; a top-level require would break `player.lua` before the dependency check can run.
- Insert `component.element` into built-in layouts. Update/destroy through `I.UIToolkit.*`; close the whole UI with `I.UIToolkit.destroy(root, true)` so component destructors run. Do not call `I.UIToolkit.Interactive`, `Templates`, `WindowManager`, `Popups`, settings renderers, or controller helpers directly.

## Reset-state gotchas

- `config.lua` holds the shared action key (`SimpleTransmog_OpenUI`), settings section (`SettingsSimpleTransmog`), l10n context (`SimpleTransmog`), and icon size (`48`); keep these in sync with the settings scripts and UI files.
- `settingsGlobal.lua` and `settingsMenu.lua` both register the `SettingsSimpleTransmog` group. This duplication is reset debris, not a convention to follow.
- `scripts/SimpleTransmog/utils/dependencyChecker.lua` is vendored from Bor's Drop-in Utils; don't rewrite it locally.
- User-facing strings belong in `l10n/SimpleTransmog/en.yaml`; add keys there rather than inline Lua text.
- `.gitignore` ignores images, archives, and `.luarc.json`. Textures such as `textures/SimpleTransmog/back-forth.png` exist locally but are not tracked in git.

## Verification

- No automated test/lint/typecheck/build command exists. Verify in-game: enable the mod and UIToolkit, load a save, trigger the bound action, click either icon to open the side picker, check tooltips/filtering, switch icons without closing, select an item, RMB, or ESC to close, then close the main UI and check `openmw.log`.
- `.luarc.json` is local-only LuaLS config pointing at `/home/whoisthis/Projects/Cod3x/`; it is gitignored and machine-specific. Don't commit it or treat it as a build input.

## Don't reintroduce

- UIToolkit windows, `WindowManager`, `Popups`, settings renderers, controller helpers, or direct `I.UIToolkit.Interactive` / `Templates` layout calls. The allowed components are listed above.
- `I.UI.registerWindow` for a new window: OpenMW only permits overriding built-in windows.
