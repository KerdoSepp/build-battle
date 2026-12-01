# Build Battle

A Build Battle game using Cart's source layout, module lifecycle, dependencies,
and Studio-authored asset workflow. This project has its own data stores and
Blink remote scope.

## Game loop and controls

Normal rounds require **two players with loaded profiles**. While alone, use the
prompt on `Workspace.Lobby.SoloPart` to enter an untimed solo sandbox. A second
player joining closes the sandbox and returns its builder to the lobby. Sandbox
blocks are discarded and sandbox play never awards wins.
While in the sandbox, **Back to Lobby** appears in Roblox's top bar. Clicking it
returns you to the lobby and clears the sandbox plot. Use the solo prompt again
to start a fresh sandbox. The button stays hidden during normal rounds.

The repeating round loop is:

1. **Lobby — 15 seconds:** bring players to the lobby and wait for at least two
   ready players. The countdown resets if fewer than two are ready.
2. **Build — 180 seconds:** choose a shared theme from
   `src/shared/BuildBattle/Themes.luau`, clone `Assets.Plot` for each participant,
   and teleport builders to their own plots.
3. **Voting — 12 seconds per plot:** freeze editing, shuffle the tour, teleport
   everyone to each plot's viewing deck, and accept 1–5-star ratings. Players
   cannot rate themselves; changing a rating replaces the previous vote.
4. **Results — 10 seconds:** announce the winner and add exactly one saved Win,
   then return everyone to the lobby and start again.

The highest average rating wins. Ties pick one random winner; empty or departed
players' plots cannot win. Late joiners wait in the lobby during building, can
watch the voting tour, and participate in the following round. Leaving removes
the player's plot and votes. Respawns return players to the appropriate location.

The top-center HUD shows the state, theme or plot owner, and synchronized timer.
The bottom build panel includes:

- **Build / 1:** click a world surface to place a 3×3×3 block on the plot grid.
  The hologram uses your chosen block's color/material with pulsing transparency.
  Its outline is green for a free cell and red for an invalid/occupied cell.
  Hold the left mouse button or gamepad R2 for **0.5 seconds**, then move your aim
  to paint blocks along the face where the hold started. Repeats are at least
  0.16 seconds apart and wait for the previous server response. Each cell is
  attempted once per hold; a stationary cursor does not grow a tower.
- **Delete / 2:** click one of your blocks to remove it.
- **Pick / 3:** click one of your blocks to copy its material, color, and
  transparency, then return to Build mode.
- **Material:** cycle the supported materials. **− / +** changes transparency
  in 10% steps; swatches and a six-digit hex field set the color.
- **Place / Use:** apply the current tool at the aimed location, including on
  touch/gamepad. Desktop uses the cursor; touch/gamepad also show a center reticle.
  On touch devices, holding **Use** enables the same repeat behavior. World
  touches stay single taps so camera drags cannot start auto-place.

Release, moving over UI, text focus, opening a menu, losing window focus,
changing tools/style/input device, leaving the button, death/respawn, or changing
round/plot sessions stops the hold and requires a fresh press. Invalid, occupied,
out-of-bounds, or obscured cells are skipped. Existing structures block painting
through them; new blocks in the current stroke never change its placement plane.
Rejected or timed-out requests also stop the stroke. Delete and pick never repeat.

Mouse and world taps use matching screen coordinates and refresh the target at
click time. The frame preview updates after the camera. Touch-capable computers
still aim with the mouse while mouse/keyboard is the preferred input.

New blocks pop into place with a short scale animation; deleted blocks shrink,
lift, and fade away. Clients animate local copies of server-confirmed changes for
all plots. The real placement grid, block sizes, collisions, and raycast targets
stay fixed. Visual copies cannot collide or intercept placement rays; round
cleanup suppresses individual delete effects.

Plots allow up to 600 blocks and 24 vertical layers by default. Change timings,
limits, materials, and plot spacing in `src/shared/BuildBattle/Config.luau`.
Edit color swatches in the authored `BuildBattleGui.Builder.Palette`.
Blocks and plots reset every round; only
profile data, including Wins, is persisted.

`WinsService` mirrors `Statistics.Wins` into `leaderstats.Wins`, and Roblox's
player list is enabled. DataServiceTyped reconciles existing profiles with the
new template field and handles saving/session shutdown.

## Start

The same tool versions as Cart are pinned in `rokit.toml`.

```sh
rokit install
bash scripts/install-packages.sh
rojo serve
```

Connect the Studio Rojo plugin to **localhost:34876**. Cart uses 34875, so both
projects can run together. VS Code also has tasks for serving, installing
packages, generating networking, and running the foundation checks.

The current connected place has already been authored with the new game UI and
sandbox/viewing objects. **Save the Studio place** to retain those objects. To
set up another place, run the contents of `scripts/setup-place.luau` in Studio's
**edit-mode Command Bar** once, then run `scripts/remake-ui.luau` after Rojo has
synced the UI helper modules. The first script keeps existing Plot/Block/lobby
assets and creates missing place objects. The second authors the complete UI,
keeping the previous GUI under `ServerStorage.UiBackups` before replacing it.
Neither script runs gameplay or creates Rojo-managed code in Studio.

## UI layout and style

The reference-inspired UI uses colored beveled buttons, black outlines, bold
white text, and translucent dark panels. It contains no stud or weld textures.
All game UI remains editable in `StarterGui.BuildBattleGui`; the sandbox back
button uses the same colors through Topbarplus's theme API.

`HudLayout` anchors the state panel to the top center and the build/voting panels
to the bottom center of the ScreenGui's `CoreUISafeInsets` area. On wide screens,
the state panel compensates for the core top-bar inset and sits six pixels below
the device-safe top edge, in the free center of Roblox's top-bar row. On narrow
screens it sits four pixels below the top-bar buttons so they remain usable. Position/size
scale values follow the available safe area; pixel offsets are reserved for
gutters and minimum readable controls. Size caps prevent overly wide desktop
panels, square aspect constraints protect icons/swatches, and constrained scaled
text keeps labels readable. Portrait layouts reflow material and color fields;
touch layouts leave space for the thumbstick/jump controls. Window resizing and
preferred-input changes recompute the layout. `HudSkin` animates a button's
`UIScale` rather than changing the size controlled by layout.

Implementation references: [Roblox positioning and anchors](https://create.roblox.com/docs/ui/position-and-size)
and [size modifiers and constraints](https://create.roblox.com/docs/ui/size-modifiers).

On Windows, use `serve.cmd` and `scripts/install-packages.ps1`:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/install-packages.ps1
```

Packages are installed locally and ignored by Git. Commit `wally.toml` and
`wally.lock`; rerun the install script after dependency changes to regenerate the
package sourcemap and exported Luau types.

## Layout

| Source | Roblox path | Purpose |
| --- | --- | --- |
| `src/server` | `ServerScriptService.Server` | Bootstrap, server loader, generated server network |
| `src/server/Game` | `ServerScriptService.Server.Game` | Automatically loaded server managers/services |
| `src/server/Cmdr` | `ServerScriptService.Server.Cmdr` | Command permissions and custom commands |
| `src/server/Game/RoundService` | `ServerScriptService.Server.Game.RoundService` | Lobby/sandbox handoff, round loop, voting and winner selection |
| `src/server/Game/PlotService.luau` | `ServerScriptService.Server.Game.PlotService` | Clone/clean plots, cell occupancy, blocks and teleport destinations |
| `src/server/Game/BuildService` | `ServerScriptService.Server.Game.BuildService` | Blink request handling, rate limits and edit validation |
| `src/server/Game/WinsService.luau` | `ServerScriptService.Server.Game.WinsService` | Saved wins and leaderstats |
| `src/shared/BuildBattle` | `ReplicatedStorage.Shared.BuildBattle` | Theme list, game configuration and shared grid/voting rules |
| `src/shared/Modules/Client/BuildController` | `ReplicatedStorage.Shared.Modules.Client.BuildController` | Input, selected style, local hologram and build requests |
| `src/ui/HUD/BuildBattleHud.luau` | `ReplicatedStorage.Ui.HUD.BuildBattleHud` | State/timer, build panel and voting UI bindings |
| `src/shared` | `ReplicatedStorage.Shared` | Configuration, player data, shared helpers |
| `src/shared/Modules/Client` | `ReplicatedStorage.Shared.Modules.Client` | Automatically loaded client controllers |
| `src/shared/Modules/Client/Helpers` | `ReplicatedStorage.Shared.Modules.Client.Helpers` | Explicitly required audio/input helpers |
| `src/shared/Modules/Loader` | `ReplicatedStorage.Shared.Modules.Loader` | Client loader |
| `src/shared/Network` | `ReplicatedStorage.Shared.Network` | Generated Blink client API and types |
| `src/ui` | `ReplicatedStorage.Ui` | UI entry point and modules |
| `src/ui/Helpers` | `ReplicatedStorage.Ui.Helpers` | Device, input icon, UI loader, and cash animation helpers |
| `src/ui/HUD`, `src/ui/Menus` | Children of `ReplicatedStorage.Ui` | Folders for future UI modules |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` | Client bootstrap |
| `Packages` | `ReplicatedStorage.Packages` | Wally dependencies |

`ReplicatedStorage.Ui` is a ModuleScript with child modules, matching Cart.
Only direct child ModuleScripts of `Game` and `Modules.Client` auto-start.
Their nested helpers must be required explicitly. The UI loader recursively
loads UI modules, including helpers. Keep module names unique within each loader.

Loaders require all modules, call each optional `Init()`, then each optional
`Start()`, using dot calls. A lower numeric `Priority` attribute runs first;
ties use the full instance path. Startup runs once and initialization failures
stop startup. `Loader.Modules.Data` exposes that side's data interface.

Use the existing server/client `App.luau` modules as entry points for new work,
or add focused managers/controllers beside them. Require dependencies directly
instead of requiring the loader during initialization.

## Copied foundation

- DataServiceTyped profile persistence and replicated player data, with a clean
  template for Cash, Diamonds, equipped/owned/claimed badges, statistics, and Music.
- PlayersManager with existing-player handling, respawns, collision groups,
  authored name tags, badge subscriptions, and disconnect cleanup.
- Server Ragdoll API (`Apply`, `Recover`, `IsActive`) and client recovery handling.
- Third-person camera with a free cursor. Configure `FirstPerson` and `FieldOfView`
  in `src/shared/Config.luau`; first person defaults to disabled. The Alt
  mouse-unlock UI stays hidden unless first person is enabled.
- UI lifecycle, WindowManager, window/camera animation presets, button and text
  effects, device detection, input icons, and animated currency labels.
- Audio helper and ContextActionUtility, including custom mobile touch buttons.
  The copied ContextActionUtility files retain their attribution/license notices.
- Cmdr with F2 activation, public Help, a generic ping command, and the same
  Studio/group-role permission checks as Cart.
- The same DataServiceTyped, Cmdr, Signal, Topbarplus, Ripple, Windshake, and
  Smartbone-2 dependency declarations and locked resolutions as Cart.

Cart gameplay, cart/map/lobby controllers, notebook map/party screens, selling,
and cart-specific commands are excluded. Badge definitions start empty so Cart's
badge IDs cannot be reused accidentally.

`Statistics.Wins` is updated by the round winner award. Other statistics fields
and `Settings.Music` remain schema fields for future playtime, purchases or music.

## Data and networking

Profiles use `BuildBattle_Test` in Studio and `BuildBattle_Live` outside Studio,
with `Player_` keys. This does not read or migrate Cart profiles. Set the store
name in `src/shared/Config.luau` before releasing the experience.

Server features require `ReplicatedStorage.Shared.Data` and use `.server`;
client features use `.client`. For example:

```luau
local Data = require(game:GetService("ReplicatedStorage").Shared.Data).server
local playerData = Data.Service:waitForData(player)
if playerData then
	playerData.Global.Cash(100)
end
```

`network.blink` defines `BuildRequest`, `RatePlot`, `LeaveSandbox`, and `ActionResult` under the
`BuildBattle` remote scope. Run `blink network` after schema changes; do not
hand-edit the generated server/client/types files. `Helpers.ActionResults`
dispatches Blink's single result receiver locally to the build and vote UIs.

The server validates the current plot session, ownership, round phase and deadline,
integer cell bounds, supported material/color/transparency, edit distance, block
limit and occupancy. Rate limiting bounds edit/vote traffic. Voting validates the
round, current plot, participant identity, deadline, rating range and self-voting.
The shared `BuildBattleState` attributes replicate state and server deadlines;
clients only request actions, and never decide scores or win awards.

For Cmdr outside Studio, configure `src/server/Cmdr/Config.luau` with the intended
group ID and role names. `GroupId = 0` uses the experience's owning group.
Protected commands deny access if no group is configured for a user-owned game.

## Authored Studio assets

The lobby map is `Workspace.Lobby.WoodlandLobby`: a floating woodland plaza with
the block sculpture, sandbox pavilion, pond/bridge/boat, benches, lanterns,
instruction signs, and reused trees/rocks/flowers from the supplied palette.
The existing SpawnLocation and SoloPart stay directly under `Workspace.Lobby`;
the spawn now lands on the approach path and SoloPart's prompt is inside the
sandbox pavilion.

`ReplicatedStorage.Assets.Plot.Exterior` contains the matching garden borders,
paths, fences, signs and spectator railings. The original 100×100 Ground and
the whole build volume remain clear. Plot spacing uses the complete template's
bounding size plus a 12-stud gap, with the configured spacing as a minimum;
the current decorated template therefore uses at least 168 studs.

The original palette is preserved at `ServerStorage.MapSources.NatureAssets`,
and prior map/template/spawn objects are in `ServerStorage.MapBackups`.
`scripts/build-map.luau` can recreate the design in Studio edit mode using that
palette. It authors place objects, not runtime scripts, and stages the geometry
before replacing the map. Its grounding pass seats scenery on the actual grass,
hill meshes, paving, pond bank/water or garden surface, extends paths down to
their foundations, and adds bench footings where the paving changes height.
Whole prop assemblies move together; attached roof/sign/sculpture pieces and
invisible spawn/prompt markers retain their intended heights. Save the Studio
place to retain the authored models.
Walking, bridge access, respawn and teleport behavior still need a developer
playtest; only edit-mode visuals and geometry were inspected during authoring.

Rojo manages code while GUI objects, sounds, and visual templates remain in the
authored place. The project preserves unknown Studio instances. Gameplay uses:

- `ReplicatedStorage.Assets.Plot`, a Model containing `Ground` and `Spawn`.
  The setup script adds an external `ViewingDeck` and invisible `ViewSpawn`.
- `ReplicatedStorage.Assets.Block`, a Part used for placed blocks/holograms.
- Any SpawnLocation under `Workspace.Lobby` (currently named `LobbyFloor`) and
  `Workspace.Lobby.SoloPart` with a ProximityPrompt. The older `Solopart` spelling
  is also accepted. The setup script supplies missing objects and a lobby floor.
- `StarterGui.BuildBattleGui` with `Top`, `Builder`, `Voting`, `Stats`, and `Aim`.
  These visual objects stay editable in Studio; Luau only binds their behavior.

The original generic Cart UI helpers additionally support these optional assets:

- `StarterGui.MainGui` for the shared HUD/windows. Use `ResetOnSpawn = false`
  for persistent ScreenGuis.
- Currency labels at
  `MainGui.Main.Currency.Values.Cash.CurrencyLabel` and
  `MainGui.Main.Currency.Values.Gems.CurrencyLabel`. They display
  `Data.Global.Cash` and `Data.Global.Diamonds` and bind to late/replaced GUIs.
- Windows under `MainGui.Windows` or `MainGui.Main.Windows`, or register an
  explicit root with WindowManager.
- For Alt unlock, `MainGui.Main.MouseUnlock` with `Button` and `TextLabel`.
- Optional `ReplicatedStorage.Assets.NameTag`, with
  `Main.Name.NameLabel`, `Main.Badge.BadgeName`, and
  `Main.Badge.BadgeImageLabel.BadgeImage`. Missing templates warn once and leave
  Roblox's default name display in place.
- Sound templates in `SoundService.SFX`, authored by `scripts/setup-sounds.luau`
  after Rojo sync. `Shared.BuildBattle.SoundDefinitions` lists the Roblox-created
  assets, volumes, pitches, voice limits and cooldowns. Build/delete and rating
  sounds follow server acknowledgements; picking and UI controls respond locally.
  Round audio includes the final five countdown seconds, plot tours, sandbox
  entry/exit, round start/results and a personal winner cue. Late joins do not
  replay announcements, missed ticks do not catch up, and expired-session replies
  remain silent. The Audio helper also supports root-level SoundService sounds;
  missing sounds are ignored. Save the Studio place to retain the templates.

The generic currency/window helpers tolerate missing optional assets. Gameplay UI
is authored by `scripts/remake-ui.luau`, never constructed by runtime UI modules. Save
the place after reviewing Rojo's sync preview.

## Verification

With the standalone Luau CLI installed:

```sh
python3 tests/run.py
# Or specify executables and syntax-check every production script:
python3 tests/run.py --luau /path/to/luau --luau-compile /path/to/luau-compile
rojo build default.project.json --output /tmp/build-battle.rbxlx
```

The suites cover the real Rojo hierarchy and bootstrap/loader discovery, lifecycle
ordering and startup failures, UI loader, player cleanup and name tags, Cmdr
permissions, window handling, touch inputs, data-store isolation, and the adapted
currency UI. Build Battle checks drive the real round coroutine with a fake clock
through solo sandbox, second-player handoff, build, voting, winner award, and a
second round. They also cover invalid/stale/foreign build requests, grid/hologram
math, vote changes and deadlines, ties/empty plots, rate limits, saved-value win
increments, duplicate-award prevention, and leaderstats updates.
Preview/effect checks cover nonzero GUI insets, hybrid input, fresh click/tap
targeting, selected hologram appearance and pulsing opacity, visual-copy cleanup,
and suppression of deletion animations during plot teardown.
Layout checks cover desktop/tablet/phone dimensions, normalized anchors, narrow
field reflow, touch-control reservations, and resize transitions. The authored
build and voting layouts were visually inspected in Studio edit-mode desktop,
portrait-phone and landscape-phone previews; gameplay was not run.
Runtime services are mocked; startup tests stub feature lifecycles.
No Studio playtests were run. Profile save/rejoin/replication, native physics,
camera/input, authored UI visuals, and sound still need a developer Studio playtest.
