# 404

Quick scripts for throwaway Roblox games.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/Yoki-sa/404/main/loader.lua"))()
```

The loader checks which game you're in and runs that game's script. To run one by name instead, pass it: `loadstring(...)("name")`.

## Tags

Open Tags to preview and customize your overhead card. Sharing starts off. Choose
**Share with this script** to exchange styles with other opted-in users in the
same server running the same script. The window can be hidden while sharing.
X disconnects. Choices last until unload. New scripts should pass a unique
`tagId` to UI.new (defaults to the window slot or place ID).

The default relay is configured. Enable sharing on each client to use it.
No URL or account setup is needed for players.

### Hosting a separate relay

1. Use a Cloudflare Workers Free account. From this repository run
   `cd relay` then `pnpm dlx wrangler@4 deploy` and complete Cloudflare login.
2. Copy the resulting workers.dev address into RELAY at the top of tags.lua,
   changing https:// to wss:// and omitting the final slash. Publish that change.
   For a temporary test, set `getgenv().Tags404Relay = "wss://four-tags.example.workers.dev"`
   on both clients with the actual host before loading the UI.
3. Enable sharing on both clients. Requires WebSocket.connect and crypt.hash
   with SHA-256. No Roblox server code, database setup or client API key.

The Worker sees connection metadata including IP, a hash of the job and script,
a per-room player hash and ten preset digits. Clients derive names locally.
Hashes are pseudonyms, not secrets or authentication. Anyone with the room
details can imitate a tag. Never use tags to grant access. The relay stores
only live socket state. Free quotas and the 128-connection room cap apply.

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
