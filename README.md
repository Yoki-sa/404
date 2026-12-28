# 404

Quick scripts for throwaway Roblox games.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/Yoki-sa/404/main/loader.lua"))()
```

The loader checks which game you're in and runs that game's script. To run one by name instead, pass it: `loadstring(...)("name")`.

## Games

- **Tap Simulator REBORN** (`tap`): taps, rebirths, hatches, unlocks islands and worlds, skill tree and upgrades, pets, quests, chests, stars, codes, machines, fishing, digging, the other minigames and events.

`("demo")` shows the window on its own, with sample tabs that do nothing.

## Cobalt, the remote spy

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/Yoki-sa/404/main/cobalt.lua"))()
```

Works in any game and doesn't go through the loader. Shows every remote the game sends (Outgoing) and gets (Incoming): click one for its calls, click a call for its arguments, code and function, right-click either for more. **Ctrl+K** searches. It opens next to a game's script; **Right Shift** then goes from one window to the other.

It's [Cobalt](https://github.com/notpoiu/cobalt) v0.4.1 by upio and deivid with the 404 window in place of its own. Settings, plugins and logs stay in the `Cobalt` folder of the executor's workspace, so existing plugins are found.

Its parts are in `cobalt/`; `python tools/cobalt.py` puts them together into `cobalt.lua`.

## The window

Every script uses the same window, `ui.lua`. Drag it by the top, **Right Shift** closes and opens it, the X unloads the script.

```lua
local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/Yoki-sa/404/main/ui.lua"))()
```

How to fill it is written at the top of `ui.lua`; `games/demo.lua` is an example. Its pictures and fonts are in `assets/`, made by `tools/bake.py`. After changing them, raise the number in `DIR` in `ui.lua`, or people keep the old ones.

The font is a cut-down [Geist](https://github.com/vercel/geist-font), under the SIL Open Font License (`assets/OFL.txt`).

## Adding a game

1. Put its script in `games/<name>.lua`.
2. Add it to `GAMES` in `loader.lua` with the game's `gameIds` (and `placeIds` if needed).
3. Add a line to the list above.
