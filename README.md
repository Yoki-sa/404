# 404

Quick scripts for throwaway Roblox games.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/Yoki-sa/404/main/loader.lua"))()
```

The loader checks which game you're in and runs that game's script. To run one by name instead, pass it: `loadstring(...)("name")`.

## Games

None yet.

## Adding a game

1. Put its script in `games/<name>.lua`.
2. Add it to `GAMES` in `loader.lua` with the game's `gameIds` (and `placeIds` if needed).
3. Add a line to the list above.
