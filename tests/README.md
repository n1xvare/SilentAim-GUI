Run from any directory with Python 3 and the official Luau CLI tools:

```sh
python tests/run.py --luau /path/to/luau --compiler /path/to/luau-compile
```

Validated with Luau 0.740. The runner compiles all five combat scripts and extracts their actual shot-routing, visual-sync, and trigger blocks into deterministic mocked fixtures. Tests cover finite weapon range, walls and transparent helper parts, prediction, forwarding the original FireServer call, both beam creation orders, target/tool changes, input cancellation, cooldown/ammo/reload, player filters, and cleanup. Boom Hood additionally exercises its getAim wrapper, native fallback, and asynchronous friendship cache.

These tests do not connect to Roblox or send network requests. They cannot verify a game's live remote protocol, damage registration, visual rendering, or UI layout. Those still require an in-game smoke test.

The v2 feature-port fixture also evaluates the real menu and shared target filters: legacy check migration, KO, selecting a visible candidate behind a blocked one, gun/melee detection, asynchronous friends, string/numeric crews, teams, and FOV. Imported visual features default to off.

The Des Hood Triple Shot fixture checks that Always mode waits for a manual shot, then fires the other two guns in order, confirms ammo use, restores the starting gun, observes Tactical's manual-shot cooldown and equip delay, and cancels on focus loss or unload. The trigger fixture checks that triggerbot waits through the initial shot, both extra shots, and tool restoration.

The Des Hood fire-routing fixture also covers the shotgun-origin variant: its server remote carries the exact muzzle point in argument 3, which must drive both range checks and local beam matching.

Shotgun spread checks cover an individual pellet blocked by geometry: a legal target center keeps all pellets on validated paths, while a blocked center leaves the original shot alone.

The nearby-target case verifies that redirected shotgun spread scales with target distance instead of copying the full-range endpoint offsets; Cluster Pellets still removes spread.
