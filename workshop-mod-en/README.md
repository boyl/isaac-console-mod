> 2.5.4-en.32: Quick Rewind supports one controller button or a two-button chord. Press to rewind once, then release all bound buttons before using it again. Off until configured; clearing the binding disables it. Configure it in built-in Settings, without MCM.

# Console UI

Console UI is a self-contained in-game command menu for *The Binding of Isaac: Rebirth*. It supports Repentance, Repentance+, and REPENTOGON without opening the native debug console or running external programs.

## Quick start

1. Subscribe and enable Console UI in the MODS menu.
2. Start a run.
3. Press `F6`, or hold the left stick button (`L3`) for about 0.5 seconds.
4. Navigate with the arrow keys, mouse, or D-pad.
5. Press `Enter`, left-click, or tap controller `A` to execute the selected entry.

## Controls

- `F6` or hold `L3`: open the menu. Built-in Settings can change the keyboard key, controller favorite and compatibility bindings, startup hint, and regular-command close behavior; optional MCM mirrors the same values.
- Arrow keys / D-pad: move through categories and cards, crossing pages automatically.
- Controller `LT` / `RT`: page the focused category list or entry grid.
- Controller `Y`: page a multi-page effect description while an entry owns focus.
- Mouse: select categories, cards, hollow/filled favorite stars, search, repeat count, paging, and close controls.
- `Enter`, left mouse button, or tap `A`: execute the selected entry.
- Right mouse button or hold `A` for about 0.5 seconds: remove a removable collectible.
- `F` or controller `X`: add or remove the current entry from Featured. MCM can optionally bind a different controller favorite button.
- `/`: search by official English name, common alias, command, or numeric ID.
- `Ctrl+A` while the search box is focused: select the full query; the next character replaces it, while Backspace/Delete clears it.
- `C`: edit the current command with ASCII input.
- `D` or controller `Y`: page through a long effect description; the mouse can click the description area.
- `-` / `+`: set a repeat count from 1 to 99.
- Controller `LB` / `RB`: decrease or increase the repeat count.

Custom Commands is an advanced raw-command passthrough. Enter the command text, then an optional name; Up/Down recalls recent executed commands while editing the command field. Saved entries can be searched, favorited, edited with `C`, or deleted with `Delete`/right-click confirmation. Unknown, third-party, output, high-risk, and otherwise unvalidated commands can be saved and run at the user's own risk. Recognized lifecycle commands still use the one-shot safe Render path. The 120-byte command limit and 64 KiB total SaveData gate are technical capacity limits.

Open Settings with `F6` to set or restore the keyboard open key, controller favorite button, and compatibility open button, or toggle startup hints and close-after-command behavior. Optional MCM is a mirror of the same model, not a requirement. A custom open button replaces default L3; resetting restores default L3. If neither the game nor Steam Input exposes the physical button to Lua, map it to keyboard `F6` in Steam Input.

In the built-in catalog, only `giveitem` and `spawn` can repeat. Custom raw commands may use the selected repeat count; recognized lifecycle commands remain single-use.

Regular commands close the menu by default for backward compatibility. Built-in Settings or optional MCM can turn this off while retaining the current category, page, selection, and manual-command text. Run-changing lifecycle commands still close the menu before execution.

After Game Over, F6 and held L3 can still open the menu for reference or a recovery action. Only run-control and transition commands already routed through the one-shot Render lifecycle path can execute in that state; regular commands resume in the next run. Native pause and victory endings retain their existing input-yield behavior.

## Catalog and EID

The menu includes 721 collectibles, 188 trinkets, 97 cards/runes, 50 pill effects, 106 built-in command or command-reference entries, Custom Commands, and Settings across 19 categories. Official object catalogs are loaded lazily from the current game's `ItemConfig` when the menu first opens. All 1,162 built-in right-side entries and saved custom commands can be favorited, and Featured shows the most recently favorited entry first. Favoriting a blocked or reference-only command never changes its execution permission.

Built-in catalog and ordinary manual commands are classified by runtime safety. Lifecycle-changing commands use a one-shot final Render dispatcher, commands whose output requires the native console remain reference-only, and dangerous commands are blocked with an explicit reason. Custom Commands is the explicitly advanced raw-passthrough exception. `rewind` is single-use and waits for a stable lifecycle receipt before the interface can submit another command.

External Item Descriptions is optional. When EID is enabled, Console UI reads its public `en_us` tables to enrich descriptions. If EID is missing or incompatible, official game data remains available and all commands continue to work.

## Quick Rewind

In the built-in Settings, bind one controller button or a two-button chord on the same controller to Quick Rewind. It is off until configured; Clear Rewind Binding disables it. MCM is not required. Release all buttons before recording, hold the desired button or chord, then release all to review and save or cancel. Pressing the button, or completing the chord, executes `rewind` once. Release every bound button before triggering it again. The shortcut is inactive while the menu or native pause is open. Avoid buttons used by the game or other mods. This shortcut does not create rewind snapshots or change the native command's limitations.

## Removal semantics

`remove cID` removes the collectible itself. It does not promise to reverse coins, keys, bombs, health, spawned entities, room state, or one-shot scripted effects granted when the item was picked up. Entries with official immediate resource grants therefore do not advertise removal as an undo action.

## Language versions

Console UI and Isaac Chinese Console both use `F6` and `L3`. You may subscribe to both, but enable only one language version at a time.

## Safety and privacy

Console UI changes the current run and is intended for local entertainment, build testing, and captures. Do not use it in Daily Challenges or online multiplayer. Back up important saves before testing.

The Mod does not access the network, start external programs, inject keys, or read files outside its own game-managed data.

## Troubleshooting

When reporting an issue, include:

- Repentance, Repentance+, or REPENTOGON and the exact game version;
- whether EID is enabled;
- keyboard, mouse, and controller model/path used;
- other enabled Mods;
- relevant `[Console UI]` lines from `log.txt`.


### Fullscreen Console Cursor

Toggle Fullscreen Console Cursor on the second Settings page or through optional MCM. It defaults to On, applies immediately, and is saved. A white pointer with a black outline appears only in the fullscreen console. Windowed mode and game mouse controls stay unchanged; turn it off if another cursor is already visible.
