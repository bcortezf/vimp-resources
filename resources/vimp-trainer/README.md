# vimp-trainer

A trainer for VI:MP as a FiveM-style resource: Lua for the client and the server, and an HTML menu shown with the
NUI functions (`SendNUIMessage`, `RegisterNUICallback`, `SetNuiFocus`). It is not part of VI:MP: VI:MP only gives the
generic pieces it uses (NUI, `CreateVehicle`, `DeleteEntity`, `GetGroundZFor_3dCoord`, `GetVehiclePedIsIn`,
`GetEntityModel`; see VI:MP's `docs/NUI.md`). It needs a VI:MP build with NUI (`vimp.exe nui` and a `vimp.asi` that
starts it).

Install: copy this folder into the server's `resources` folder (the folder name must stay `vimp-trainer`).

## Using it

Add it to `server.cfg`:

```
ensure vimp-trainer
add_ace group.admin vimp.trainer.world allow     # who may change the time and weather for everyone
```

In the game, **F1** opens and closes the menu (`Config.Key` in `config.lua`; the command is `trainer`). While it is
open it has the keyboard and the mouse: **↑ ↓** move, **Enter** selects, **← →** change a value or toggle,
**Backspace** goes back, **Esc** or **F1** closes. The mouse works too.

With a controller, **RB + d-pad down** opens and closes the menu. The **d-pad** or **left stick** moves (hold to scroll) and changes
values, **A** selects, **B** goes back, **X** forgets a saved place (B on the first page closes). It needs a VI:MP whose `vimp.asi`
has `GetGamepadButtons`; `Config.Gamepad = false` turns it off.

*Settings* (main page) picks the key that opens the menu (`Config.Key`, F1, Home, End, Page Up, Page Down, Pause) and
the controller chord, as in Menyoo: RB + d-pad down, LB + RB, LB + d-pad down, LB + d-pad right, RB + d-pad right,
LB + Back, RB + Back, RB + d-pad left, or off. Hold the first button, then press the second (LB + RB in either
order). Both are saved on the PC.

| Page | What it does |
|---|---|
| Player | Heal (health and the ped's vitals), god mode, noclip (keyboard and controller, see below). Movement: fast run (x1.25 to x3), unlimited stamina, super jump with **low / normal / high** strength, launch up, no ragdoll. Wanted level: clear, never wanted, police ignore you, set 0 to 5. With `Config.RememberOptions`, toggles are saved on the PC (not noclip) |
| Vehicles | Make a vehicle from the list (the server's picks, then the game's 325 models by class, with a search) or by its 64-bit model key; the player gets in at the wheel, and the trainer's previous vehicle goes. Repair, put back on its wheels, vehicle god mode, auto repair, seatbelt, delete, and the current vehicle's model key. *Driving*: engine power (x1 to x50), **drive to the map waypoint** or **cruise**, stop auto-drive, speed boost, stop, jump (strength follows Player > jump strength), fix tyres. *Doors, lights and engine*: open, close, lock and unlock the doors, lights, engine. *Looks*: paint 1 to 5, window tint, neon, wheels and rims |
| Teleport | To the map's waypoint (waits for the ground to load), a **named place** (1,414 over Leonida: search, the 25 nearest, or by region and category), **to another player**, back to where you were before the last teleport, into the nearest vehicle (the wheel when it is free, else a free seat), 5 m forward, up or down, the server's places, the player's own places (saved on their PC, **Delete** forgets one), coordinates (`x, y` lands on the ground) |
| Weapons | Any of the game's 117 weapons one by one or a whole class (needs a VI:MP with `GiveWeaponToPed`: the branch `feat/give-weapon`, after 0.2.7), the game's weapon sets (cheat loadouts), refill the current weapon, infinite ammo |
| World | Time (hour and minute, presets), freeze time, weather (short list plus **all types** from Kerosene's list), or the game's own weather, and rain and wind on their own: for the **whole server** |
| Animations | In-place scenarios from Kerosene's catalog (`TaskStartScenarioInPlaceHash`), by group or search; stop animation |
| Misc | The position and the speed (km/h) on screen, also with the menu closed; next radio track, stop the camera shake, clear screen effects |

A vehicle made by the trainer is the player's vehicle as soon as they sit in it, so the others see it like any car
of theirs (VI:MP's vehicle sync). The trainer never touches traffic or pedestrian density: VI:MP's world has only
players.

What the others see: where the player and their vehicle are, so every teleport, the fast run, the jumps and the
engine power; and a vehicle's doors, lights and damage (VI:MP's vehicle state). Other trainers' functions that only
one game would see, or that would act on other players without the server knowing, are left out on purpose: slow
motion, gravity, invisibility, explosive bullets, one-shot kills, riots, traffic and pedestrian density.

## Permissions

- **World** actions go to the server, which checks `vimp.trainer.world` (ACE) and tells the player when it refuses.
  The server keeps the world in `GlobalState.vimpTrainerWorld` (`{ hour, minute, frozen, weather }`), so a player who
  joins later gets it. While the time is not frozen the server's clock moves one game minute every
  `vimp_trainer_minute_ms` (2000 ms) and is said again every 10 s; each game corrects its clock when it is 2 minutes
  off. Until someone sets the world, each game keeps its own. `rain` (0 to 1) and `wind` (m/s) are in the same
  table while someone holds them.
- **To a player** is answered by the server, which knows where everyone is, and both players are told. It is a
  player action; `set vimp_trainer_goto 0` turns it off for everyone but those with `vimp.trainer.goto`.
- **Player** actions are free. With `setr vimp_trainer_ace 1` they need `vimp.trainer.player`. They run in the
  player's own game, so as in FiveM a modified client can still do them: this keeps honest players in line, it is
  not anti-cheat.

## Adding vehicles and places

`config.lua` holds the server's own lists. GTA VI names models by 64-bit keys, not GTA V names: sit in a car and
look at *Vehicles > This vehicle's model*, or use ViceHook's console (`GET_ENTITY_MODEL`). Then `restart
vimp-trainer` in the server window sends the new list to everyone. `Config.AllVehicles = false` leaves only the
server's picks in the menu.

The long lists are in `data/` and are generated: `python tools/gen_data.py --vicehook <ViceHook checkout>
--kerosene <Kerosene checkout>` writes `vehicles.lua`, `weapons.lua`, `looks.lua`, `locations.lua`, `weathers.lua`
and `scenarios.lua`. The places are community-placed and approximate; the menu lands on the ground at their x and y.

`Config.Locale` (`en` or `es`) changes the main menu labels and key hints. Default in this tree is `en`.

A place with `indoors = true` (Jason's house) is reached on foot: a player in a vehicle gets out of it first, so the
vehicle does not end up inside the house.

## Tested in the game (2026-12-10)

Works: the menu over the game (keyboard and mouse focus), making a car (everyone sees it; the player is put at the
wheel), teleporting with the car to a place, the server's time (noon, sunset) for everyone, toasts. Not seen working:
**heavy rain** (`SET_WEATHER_TYPE` is called as ViceHook's ViceMenu does; the sky clouded over but no rain fell in
30 s), so the weather list is unconfirmed. Not tried: `indoors` places on foot, noclip, weapon sets, coordinates.

Version 1.1.0 (2026-12-11) added the Movement and Wanted level rows, auto repair, seatbelt, the Driving and Doors
pages, to a player, back, nearest vehicle, the steps, rain and wind, and the Misc page. They load without errors on
a 0.2.7 server and the page was checked outside the game; **none of them has been tried in the game yet**. Giving
rain and wind back to the weather calls `SET_RAIN(-1)` and `SET_WIND_SPEED(-1)` as in GTA V, which is a guess here.

Versions 1.2.0 and 1.3.0 (2026-12-11) added the full vehicle list with its search, Looks, Locations and the
weapons one by one, also untried in the game. Open questions for the first run: whether every model in the list can be made (trailers and trains are
there too), and whether the other players see a look (VI:MP sends a vehicle's preset; a recipe added afterwards may
not be part of it).

Version 1.4.0 adds Kerosene-derived weather and scenario data, auto-drive natives, jump strength profiles,
remember-options (KVP), and Spanish UI labels for the main pages (`Config.Locale`). **Not** ported from Kerosene:
police siren parts (they need in-memory vehicle mod definitions; the Lua trainer only has recipe-based looks).

## In-game test

`tools/trainer-test.ps1` (not sent to players: `fxmanifest.lua` lists the client files) takes the
`JUEGO-EN-USO.txt` lock, installs a built `vimp.asi`, starts a server with this resource, drives the menu by keys and
saves screenshots. `-Repo` (or `VIMP_REPO`) is the built VI:MP checkout.

## Noclip

Use **F1 → Player → Noclip** and close the menu. Center the stick and release the menu buttons before moving.
The trainer keeps the normal look controls. Forward follows the camera pitch, and strafing stays level.

| Action | Keyboard | Controller |
|---|---|---|
| Move or strafe | W / A / S / D | Left stick |
| Look | Mouse | Right stick |
| Rise / descend | Space / Ctrl | A / B |
| Boost from 15 to 60 m/s | Hold Shift | Press and hold the left stick (L3) |

Use the same toggle to exit close to a solid surface. Gravity resumes immediately. A passenger cannot
start flight. Flight ends on death, a different player model or vehicle, loss of the driver seat, permission
revocation, or resource stop. Existing trainer permissions apply. Noclip starts off after a restart.

Direct stick input requires a VI:MP client with `GetGamepadAxes`. On 0.3.8 the trainer falls back to
game movement controls, which may read zero while frozen. Clients without `GetVimpMovementInput` use held keys only.
Run `lua tests/noclip.lua` from the repository root to exercise the menu callback with simulated inputs.
For a rendered check, verify all four horizontal directions at level pitch, stationary hover, boost, menu
focus, a vehicle exit and normal walking after switching off. Repeat with a physical controller.

## Credits

The weather names and weapon loadout names in `config.lua` are the game's own identifiers, as ViceHook's ViceMenu
(MIT) lists them. The functions added in 1.1.0 call the natives ViceMenu calls for the same things, with its values
(run speeds, engine powers, the pushes of the jumps, rain and wind levels), rewritten in Lua: ViceHook is
Copyright (c) 2026 Ethan Aldrich, MIT (`THIRD_PARTY.md`). `data/vehicles.lua` and `data/looks.lua` come from
ViceHook's `menu/spawnlist.h`, and `data/weapons.lua` from its `menu/weaponlist.h` (MIT). `data/locations.lua` comes from Kerosene's `data/locations.txt` (MIT,
ACDevkit and the Kerosene contributors), whose positions are "GTA VI Landmarks Data" by gtadb.org and contributors,
CC BY 4.0, https://map.gtadb.org. `data/weathers.lua` and `data/scenarios.lua` are generated from Kerosene's
`src/weather_types.inc` and `src/animations_data.inc` (labels and hashes only). No Kerosene or Cookie Trainer runtime
code is used. The Barlow and
Barlow Condensed fonts in `html/fonts` are under the SIL Open Font License 1.1 (the `OFL-*.txt` files beside them).
