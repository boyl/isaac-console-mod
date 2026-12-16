## 2.5.4-en.33

- Fixed a freeze when opening or closing the menu during a batch. Remaining commands now continue across pause changes. If a command stalls, the menu reports it and accepts new commands again.

## 2.5.4-en.32

- Added built-in Quick Rewind settings for one controller button or a two-button chord. A press executes once; release all bound buttons to use it again. Unbound by default; clearing the binding disables it. No new MCM settings.
- Recording supports review after release, cancellation, invalid-chord retry, and save failure rollback. Handles conflicts with this mod's Open binding and held buttons across rewinds.

## 2.5.4-en.31

- Fixed native Exit / Restart hints covering the menu after death. The Lua shader now covers the complete death screen without requiring the native pause companion.
- Closing restores the native screen; a new run leaves no overlay residue. The death menu uses the full available height again.
- Both languages passed live open/close and new-run checks on Repentance+ J514 without the native component; older runtimes were not newly live-tested.
- Native pause remains 0.2.5. The R restart fade / black-screen issue remains and is being investigated separately.

## 2.5.4-en.30

- Fixed holding L3 failing to open the menu after the Repentance+ J514 / 1.9.7.20 update, together with other controller actions affected by the device-index change.
- Preserved input routing on older runtimes and prevented an unassigned controller from being polled as the keyboard restart input. Default bindings, hold duration, saves and Workshop identity are unchanged.
- This update changes only the Lua mod. The optional native pause component remains at 0.2.5. The death shader and the documented R-restart fade limitation are unchanged.

## 2.5.4-en.29

- Restored the Lua shader overlay for the Game Over menu; the native pause companion is not required. Normal gameplay rendering and input are unchanged.
- Fixed corner overlap at Game Over by reserving space for the native Exit/Restart hints and adapting item/category pagination without shrinking text or separating click targets from the layout.
- Known issue: holding R in Repentance+ may show an abnormal fade or instant black screen, including while the menu is closed. This release does not fix that native animation.
- Restored shader packaging, installation and rollback support while preserving Workshop identity, saves and previews.

## 2.5.4-en.28

- Fixed Ctrl triggering gamepad favorites when the keyboard device index is exposed as an unsigned value.
- With optional native component 0.2.4, J510's death paper and corner hints no longer cover the menu. Closing the menu restores the native screen. Rewind behavior is unchanged.
- Fixed keyboard input after the Repentance+ J510 / 1.9.7.19 update, including F6, search, confirmation, rebinding and release handling. Legacy keyboard routing is preserved.
- Prevented raw gamepad button aliases from triggering keyboard actions.
- The local upgrade tool backs up and removes the identified legacy shader. Default bindings, Mod identity and save format are unchanged.
- Verification scope is recorded in `docs/specs/j510-compatibility.md`.

## 2.5.4-en.27

- Fixed Y adding favorites instead of paging item descriptions in Repentance+. Uses game action semantics while preserving legacy runtime and custom binding support. X favorites and Y description paging have been verified in-game.
- LT/RT page inputs now share a press latch and require release before another page change.
- Improved input isolation while the menu is paused.

### Follow-up observations

- **Page navigation**: improved duplicate-input handling. Paging currently works normally; we will continue to watch behavior across different controllers.
- **2P**: added a preventive adjustment following an isolated report. Current testing is normal; we will continue to observe.

## 2.5.4-en.23

## 2.5.4-en.26

- 修复手柄呼出改键后默认 L3 仍可呼出的问题：自定义按键替换默认 L3，恢复默认后重新启用 L3。
- 保留现有改键存档、键盘绑定和菜单保留键限制；同步设置说明。

- Adds native item icons across categories, accurate card scaling and current-run pill colors.
- Uses full row height for icons on Rep, Rep+ and REPENTOGON.
- Toasts expire in real time while the menu is paused; pause behavior remains unchanged.

# Changelog

## 2.5.4-en.21

- Item rows now display the corresponding game artwork for collectibles, trinkets, cards, runes, and Soul Stones, including favorites and search results.
- Icons work without EID. Pill effects use a default pill appearance rather than treating effect IDs as color IDs.
- Added verified card animation mapping and a bounded icon cache; artwork fits measured card space, with explicit diagnostics for missing resources.

## 2.5.4-en.20

- REPENTOGON now pauses gameplay through its MC_PRE_UPDATE callback, without requiring the native companion; fixes gameplay remaining frozen after Esc/P and closing the menu.
- Preserves EID visibility ownership across opening, closing, and run boundaries.
- Repentance and Repentance+ retain the optional native companion path (0.2.2).


## 2.5.4-en.19

- Added an optional native pause bridge. Without the DLL, the menu, search, and commands retain their existing behavior.
- Companion component 0.2.0 pauses gameplay while the menu is open and resumes on close. Install once for automatic loading with normal game startup. Supported EXEs are Repentance 1.7.9b and Repentance+ v1.9.7.17/J460; a Workshop subscription does not install the native component.
- Commands use render frames while paused, and the overlay continues to yield to other native pause states.

## 2.5.4-en.18

- Removed the custom shader to address the instant black screen when holding R in Repentance+. The equivalent Chinese test build was confirmed to restore the fade.
- The Game Over menu now uses ordinary rendering and may be covered by the native death screen. Normal gameplay controls and save data behavior are unchanged.
- Updated bilingual regression and package checks to reject leftover shader files.


## 2.5.4-en.16

- The settings card now shows “Fullscreen Cursor: On/Off” and updates immediately; its description explains the next click.
- Added Fullscreen Console Cursor on the second Settings page and optional MCM. It defaults to On, including older saves, applies immediately, and rolls back if saving fails.
- Draws a white arrow with a black outline only inside the fullscreen console, using the existing click coordinates and pixel resource. Game settings and input behavior stay unchanged; disable it if another cursor is already visible.
- Follows the existing pause, close, restart, exit, and Game Over rendering paths. Added bilingual automated regression; actual game verification is recorded separately.

## 2.5.4-en.15

- Moved all five existing MCM options into the built-in Settings category as eight cards: set/restore keyboard open, controller favorite, and compatibility open bindings, plus startup-hint and close-after-command toggles.
- Built-in Settings and optional MCM now share defaults, validation, formatting, persistence, and save rollback. Either entry point immediately reflects changes from the other, while the built-in page remains complete without MCM.
- Keyboard and controller binding capture now share release, stable detection, candidate-release isolation, and confirm/cancel states. Capture owns input before the global open shortcut, so calibrating F6 cannot close the menu.
- Settings cards now use concise device-specific titles with separated automatic states; the startup F6/L3 hint is one line again and preserves the active key at narrow widths.
- No SaveData fields or defaults changed: F6, held L3, automatic favorite detection, startup hints, and closing after regular commands retain their prior behavior.

## 2.5.4-en.14

- Preserved F6, runtime-named L3, and the legacy Repentance raw-10 open paths while adding an optional compatibility open button; duplicate raw reports produce one event.
- Added built-in Input Settings so unknown controllers can calibrate the raw button actually reported by the game without MCM, or restore automatic detection. Optional MCM edits the same value.
- Calibration scans assigned controllers only after explicit entry and covers release, stable detection, confirmation, cancellation, conflicts, multiple inputs, disconnect, timeout, and save rollback.
- Held opening locks the controller index, source, and raw value until release. Failed controller enumeration safely skips sampling while F6, rendering, and other features remain available.
- SaveData adds only the optional `controllerOpenFallbackButton`; old saves need no migration, and default L3 plus existing keyboard, mouse, face-button, direction, and shoulder controls remain unchanged.

## 2.5.4-en.13

- F6 and held L3 can open the menu after Game Over. Any menu instance already open at death releases its transient input state first, then waits for an explicit reopen action.
- During Game Over, the menu now uses an isolated final shader callback so it renders above the native will and Exit/Restart papers; ordinary gameplay keeps the established render path.
- Native pause and victory endings still hide the overlay and yield input, preserving existing pause, resume, R, Rewind, Rerun, controller ownership, and EID behavior.
- During Game Over, only run-control and transition commands already using the safe Render lifecycle path may run. Regular update-queue commands are rejected with an explanation and return automatically in the next run.
- Bilingual regressions cover Repentance, Repentance+, a REPENTOGON-style environment, EID on/off, F6, non-zero-controller L3, victory endings, and new-run recovery.

## 2.5.4-en.12

- Added a Custom Commands category with optional names, global search, favorites, execution, editing, and two-step deletion confirmation.
- Custom entries use stable IDs, so renaming or changing a command preserves its favorite. The category is now an advanced raw-command passthrough that accepts unknown, third-party, output, high-risk, and otherwise unvalidated commands at the user's own risk.
- There is no artificial item-count limit. The complete SaveData remains protected by the 64 KiB transaction limit, and failed create, edit, delete, or favorite changes roll back completely.
- While adding or editing a custom command, Up/Down recalls recent executed commands; editing leaves history navigation, and moving past the newest entry restores the original draft.
- Bilingual regressions cover duplicate lookup, restart persistence, raw-command repetition, high-risk and output command storage, lifecycle safe routing, capacity boundaries, and more than 256 entries.

## 2.5.4-en.11

- Fixed Steam Input carrying one LB/RB press into later frames as the same-side LT/RT analog value, which changed the repeat count and then paged a category or entry list.
- A bumper now owns its side until both the physical button and analog signal return to rest; real LT/RT paging remains unchanged.
- Bilingual regressions cover both sides, cross-frame alias reports, both focus targets, and non-zero controller indices.

## 2.5.4-en.10

- Steam Deck and Steam Input shoulder controls now prefer semantic menu actions and retain named physical-button fallbacks across Repentance, Repentance+, and REPENTOGON.
- LB/RB still change only the repeat count, while LT/RT still page only the focused area; simultaneous semantic and physical reports produce one action.
- Analog triggers use separate press and release thresholds, so holding LT/RT cannot repeat pages until the trigger is released and pressed again.
- Bilingual regressions now cover semantic-only Steam Input shoulders, analog triggers, raw fallbacks, and non-zero controller indices without adding settings or SaveData fields.

## 2.5.4-en.9

- Contextual help now reflects the active keyboard, mouse, or controller path instead of mixing unavailable actions; search and command editors keep the required text-editing shortcuts.
- Controller Y pages a focused multi-page description exactly once and loops without executing, favoriting, changing the repeat count, or paging the list. Categories, editors, and single-page descriptions ignore it.
- Success, warning, failure, and progress Toasts now use measured one- or two-line layouts inside both their background and the screen. Long critical messages preserve what happened and the next action; all success feedback now lasts 30 update frames (about one second).
- Both languages now run 88 Mock scenarios, cold-start regressions, and candidate-package validation through one release gate without adding settings, SaveData fields, or dependencies.

## 2.5.4-en.8

- Added an optional persistent MCM setting that chooses whether regular commands close the menu. It defaults to On, preserving existing saves and behavior when MCM is absent.
- When disabled, give, remove, spawn, debug, repeat, and manual commands keep the current category, page, selection, and command text visible while still leaving the editor and preventing concurrent queue submissions.
- Run-changing lifecycle commands such as rewind, restart, reseed, seed, challenge, goto, and stage always close the menu and release input before dispatch, regardless of this setting.
- Reworded run control, parameter limits, and resource-grant descriptions around user-visible effects and restrictions instead of internal callback, dispatcher, ItemConfig, or lifecycle details.

## 2.5.4-en.7

- Extended Featured favorites to all 1,162 right-side entries: 1,056 official objects and 106 command or command-reference entries. Category rows remain navigation-only.
- Added language-independent `m:` keys for command favorites without changing direct, manual, lifecycle, native-console-only, or blocked execution contracts.
- Featured now shows newly favorited entries first. Existing saves without order metadata migrate once in the old catalog order, while removing and re-adding an entry moves it to the front.
- Added hollow and filled pixel-star controls to every card. Clicking a star only toggles the favorite and never executes the entry; keyboard F and controller X keep their existing behavior.
- Favorite SaveData now validates membership and ordering as one invariant, rolls both back after a failed save, drops unknown command keys at the load boundary, and remains below the 64 KiB limit even with all 1,162 entries selected.

## 2.5.4-en.6

- Added centralized command specifications plus Run Control and Command Reference categories. Built-in commands now have explicit direct, parameter-template, lifecycle, native-console-only, or blocked contracts shared by both languages.
- Parameter references explain their syntax on A/Enter and open an unselected tail-positioned template on C. Unknown or third-party commands require an explicit second confirmation and are always single-run.
- Routed `restart/reseed/seed/challenge/goto/stage` through a one-shot render-phase lifecycle channel that closes the overlay and releases input before execution, avoids touching invalidated player objects afterward, and settles history only in a later stable callback.
- `rewind` now appends a one-shot final Render dispatcher so no existing Mod Render callback can access invalidated player objects later in the same frame; command state settles only after two stable updates.
- Native-console-output commands and Lua, exit, achievement, profiling, macro, and repeat commands now show explicit blocked reasons and never enter the execution queue.
- Added independent command-domain, lifecycle, unknown-confirmation, and cross-language semantic regressions without changing favorites, SaveData, input roles, or Workshop identity.

## 2.5.4-en.5

- Added focus-aware controller paging: LT/RT pages categories while the sidebar owns focus and pages entries while the grid owns focus; search and command editors ignore the triggers.
- Identify physical triggers through named `Controller.TRIGGER_LEFT/RIGHT` values; ambiguous `ACTION_MENULT/MENURT` menu-tab actions are not treated as triggers, preventing LB/RB from being misclassified as paging.
- The active pager shows LT/RT while the inactive pager retains ordinary arrows, using the same measured render and mouse-hit geometry.
- LB/RB repeat counts, D-pad automatic cross-page navigation, A/B/X/L3, favorites, commands, pause behavior, and SaveData remain unchanged.
- Hardened closed-overlay input isolation: with no release lease, the input hook fully yields to the game and performs no extra physical-key polling during native player/controller construction.
- Keyboard characters, deletion, and Ctrl+A in search or command editors now switch help back to keyboard prompts instead of retaining stale A/B controller hints.

## 2.5.4-en.4

- Hide the Mod overlay and release input while the native pause menu is open, then restore the prior page and input state without allowing the resume A/Enter press to execute an entry.
- Turned manual commands into a clickable editor with prefilled selection, Ctrl+A, Backspace/Delete, Enter, Esc, and Up/Down recall for the latest eight commands and repeat counts.
- Non-empty search fields now show only the query. Long search and command input keeps the tail and cursor visible.
- Added LB/RB repeat-count controls in the normal menu and command editor while preserving physical bumper identity through named `Controller.BUMPER_LEFT/RIGHT` values across Repentance, Repentance+, and REPENTOGON.
- Fixed text keys such as Space being reported as menu confirm and prematurely submitting manual commands. Text input now wins in search and command fields; only Enter or a real controller confirm submits.
- Always show the LB/RB repeat-count hint and use compact category and command help so low-resolution layouts remain understandable.
- Kept the header for category title, search, and pagination, while a single priority-based footer context now follows search, command, category, entry, and empty focus without competing for space.
- Changed the detail shortcut to `Manual command (C)` and separately measured the label, command value, and action hint. Short commands remain complete, long commands retain their tail, and successful-command feedback now lasts about two seconds while failures and safety warnings keep their existing durations.
- Added deliberate short descriptions for all 15 categories. Low-resolution layouts choose a complete short description only when the complete long description does not fit, rather than mechanically truncating it.
- Fixed controller-disconnect recovery input leaking beyond the native prompt and creating a second player after the overlay closes. The disconnect prompt receives all input needed to reconnect.
- Controller input is now resolved only from controllers assigned to existing players. A unified input lease holds residual Enter, Esc, F6, mouse, A, B, and L3 close/execute input until physical release, preventing an unintended second player, pause, or gameplay action.
- Native-pause recovery now skips only the Mod's first input-processing frame and never gates game input. `ACTION_RESTART` passes through outside text editors and releases transient Mod input before player reconstruction; the callback gap after frame rollback also yields all input. R restart, Rewind, Rerun, and callback-less rollback clear stale pause, input-lease, and controller-ownership state so native reassignment can proceed immediately, while search and command editors retain the letter R without restarting.
- Removed an unused resume-frame state. No resources, dependencies, persisted fields, Workshop identities, or SaveData formats changed.

## 2.5.4-en.3

- Fixed Toasts, including the startup key hint, potentially remaining visible for a long time after entering a Rerun following The Lamb.
- Replaced absolute game-frame Toast deadlines with a Mod-owned update-frame countdown while preserving all existing durations.
- Clear prior-run Toasts and unfinished command queues when the game frame counter moves backward, covering frame reset before, after, or without the ordinary new-game callback sequence.

## 2.5.4-en.2

- Fixed the first menu open of a process appearing unresponsive to the D-pad when Featured was empty; the menu now opens on the first Collectibles entry in that case.
- Kept a non-empty Featured view as the initial view. The automatic redirect runs once per process, does not repeat after an R restart, and does not override later user navigation.
- Made directional controller input prefer runtime `ACTION_MENUUP/DOWN/LEFT/RIGHT` actions with raw D-pad fallback, without double-moving when both sources report in the same frame.
- Added the Chinese and English Workshop sources and controller regression tests to the user-owned source repository.

## 2.5.4-en.1

- Unified controller input around logical confirm, back, and favorite roles, with isolated raw fallbacks and same-frame conflict arbitration across Repentance, Repentance+, and REPENTOGON.
- Fixed REPENTOGON controller A/X collisions so A confirms or starts the hold-to-remove action while X favorites.
- Added an optional MCM controller favorite binding. Automatic remains the default, and confirm/back actions outrank conflicting custom bindings.
- Added a persistent MCM startup key-hint toggle. Existing saves default to enabled; the first-process hint now lasts about 3 seconds.
- Added Ctrl+A full-query selection only while the search box is focused.
- Changed unspecified Toast duration to about 2 seconds while preserving every existing explicit warning and result duration.

## 2.5.2-en.2

- Kept version, category paging, category summaries, and search help complete at the game's 455x256 logical render size.
- Replaced duplicated official-object name records with the same compact string data.
- Losslessly optimized packaged PNG files without changing their pixels or dimensions.

## 2.5.2-en.1

- Added official trinket, card/rune, and pill-effect catalogs alongside the complete collectible catalog.
- Added type-safe favorites for `c/t/k/p` objects and migrated legacy numeric favorites without losing history.
- Changed Featured into an empty, user-built favorites list.
- Added optional Mod Config Menu support for changing the keyboard open key.
- Kept trinket removal available while cards, runes, and pill effects remain single-grant actions.
- Hardened bundled-font path discovery for alternate Steam Workshop directory names.
- Preserved the independent English Workshop ID `3779128726` and Console UI SaveData identity.

## 2.4.20-en.1

- Created an independent English Workshop edition named Console UI.
- Preserved the 12 categories, 74 curated collectibles, 68 commands, safe stage lists, repeat queue, favorites, history, measured layout, and input behavior from the v2.4.20 Chinese publication baseline.
- Rewrote all interface, catalog, help, diagnostic, and Workshop copy in natural English using official Isaac names.
- Added stable ID-keyed English aliases and normalized punctuation-insensitive search; removed Chinese and pinyin search data.
- Switched optional EID enrichment to `en_us`, with `ItemConfig` fallback.
- Made both Repentance and Repentance+ use the self-contained Fusion Pixel 10/12px font pair.
- Isolated the Mod identity, directory, SaveData, package, and future Workshop ID from Isaac Chinese Console.

## 图标辨识修复
卡牌按实际 16×24 卡面等比放大；药丸读取本局真实颜色，未分配效果使用默认蓝蓝胶囊，换局刷新。
