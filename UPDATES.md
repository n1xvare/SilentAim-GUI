# EXORA — update list

## 2026-11-16

### ENTRANCE MILITARY standalone loader
- New `entrance_loader.lua`: loads only the anticheat bypass (`bypass/entrance.lua`), separately from the EXORA menu (no `loader.lua`, no `main.lua`). Runs once per session.
- The bypass code is now embedded in `entrance_loader.lua` itself: one file, no extra download (`bypass/entrance.lua` stays as the readable source).

### Public dist (obfuscated), no local server needed
- New standalone `loader_gui.lua` (loading-window UI only, no bypass/menu logic) and `loader_gui_example.lua` (ready-to-run loader with detailed diagnostic log lines; downloads and runs `bypass/custom.lua` as a step).
- `bypass/custom.lua`: empty placeholder file, for the user's own scripts — not touched/authored here.
- `tools/obfuscate.py`: a Lua-aware tokenizer that strips comments and incidental whitespace only (verified token-equivalent to the source via `verify_obf.py`-style check; does NOT rename locals, flatten control flow, or compile to bytecode — that needs a real Lua parser/dedicated tool this one does not implement).
- New public repo `n1xvare/ExoraLoader` carries only the obfuscated `dist/` output (`loader_gui.lua`, `loader_gui_example.lua`, `bypass/custom.lua`); the readable source stays in private `nova-assets`. `loader_gui_example.lua` defaults `EXORA_BASE` to `raw.githubusercontent.com/n1xvare/ExoraLoader/main/`.
- Verified end-to-end against the live public raw URL (no local server): compiles, runs, custom.lua being empty correctly triggers `L:Fail` and closes instead of erroring out.

## 2026-11-13

### Menu / Settings
- New **Contributes** tab in Settings: owners on top, then 64 contributors with logos (`assets/contrib/`).
- **Owners** (m4kerscript, neverioser): cards with the account's display name, @username and live Roblox avatar (refreshed every 45 s).
- Owners' 3D characters sit on their cards and play looping animations (m4kerscript: own animation, neverioser: sitting with swinging legs). Switch: `SIT` / `BODY` in the Contributes block of `main.lua`.
- One thin divider line per section, same look as the menu's own divider; owner descriptions can be written in the `DESC` block.
- Rail dividers no longer float when there are only two pages; long Contributes list no longer lags (queued logo loading, cached, no per-row sheen).
- New game whitelisted: PlaceId 189707 / GameId 65241 (`games/ugc189707.lua`, minimal menu).

### Screen Pals (Settings > Interface)
- **Screen Pals** switch: the owners' characters walk around the whole screen (a bit smaller higher up).
- **Pal Size**, **Pals Follow Mouse**, **Pal Chat** (speech bubbles).
- **Pal Emotes**: dances, laugh, cheer, point, shrug, Roblox emotes + every emote the account owns (community emotes included).
- **Pal Styles**: they swap walking styles (ninja, zombie, robot, vampire, werewolf, mage, levitation, cartoony, toy, superhero, stylish, bubbly, astronaut, knight, pirate, elder).
- **Pal Fights**: when the two meet they sometimes fight (jabs, kicks, knock-back); the winner cheers, the loser sits down.
- They greet each other, throw small parties, notice the cursor and react to clicks.
- You: click = emote/wave + hop, double click = sit, hold and drag = move.
- Take an owner out of the Contributes card with the mouse; drop them on their card to put them back.
- Drop a pal on any GUI element (the menu, the game's GUI, Roblox UI): it sits on the top edge, legs swinging, follows the element and falls down when the seat scrolls away or disappears.
- Fixed shaking of standing pals (the old idle animation was jittery; now the calm default idle).

### Contributes: crown, fixes, performance
- The OWNER pill is replaced by a crown icon on the avatar corner (`assets/contrib/owner_crown.png`).
- The top header line no longer doubles the menu's own divider; 3D characters vanish at once when you leave the tab.
- Opening the tab no longer freezes: the first screenful of cards is built at once, the rest in small batches over the next frames.
- Owner avatars and user ids are cached (reopening the tab does not hit the web or rebuild the 3D model); the seated characters are animated at 30 Hz and pause while the menu is hidden.

### Overlays in every game
- The **Watermark** and the **Keybinds** window are no longer Boom Hood only: they live in `overlays.lua` and the library loads it for every game. Their switches are in Settings > **Overlay**.
- Keybinds shows every key row of the game's menu plus the menu key by default; a game can hand over a richer list with `ENV.EXORA._kb` (Boom Hood does: Aimbot, Triggerbot, Fly, ...).

### Polish pass (all tabs checked in both themes)
- Light theme: player status chips, section captions and the owner crown are readable now (they were pale on the light glass).
- Search results show which tab a row comes from ("Key  Aimbot", "Key  Radar", ...).
- Raising UI Scale no longer pushes the menu off the screen.
- Contributes is always the last Settings tab; default Keybinds list: page icons, "press" for plain keys.
- Hover / tooltip checks only run when the mouse or the list moved (less work per frame while the menu is open).

### Performance + new open animation
- Switching tabs no longer drops frames (it used to cost one ~50 ms frame every time): rows are built and removed a few per frame, and the content fades as one group instead of hundreds of separate tweens.
- Row glow is one layer instead of three; the light sweep on a row is created on first hover only.
- Owner avatars are fetched at start-up and kept between visits to Contributes; they are rebuilt only when the account's avatar changes.
- New open / close animation: the window develops from 96 % to full size (0.28 s open, 0.16 s close). No tilt, no bounce, no sweep line; the menu comes back exactly as it was left.

### Notes
- Community (paid) emotes can only be played if the account owns them; owned ones are picked up automatically.
