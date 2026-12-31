-- 404: quick scripts for throwaway games.
--
--   loadstring(game:HttpGet("https://raw.githubusercontent.com/Yoki-sa/404/main/loader.lua"))()
--
-- Detects which game you're in and loads that game's script. To load one by name instead
-- (e.g. for testing), pass it: loadstring(...)("name")

local REPO = "https://raw.githubusercontent.com/Yoki-sa/404/main/"

-- One entry per game; its script is games/<name>.lua. gameIds are universe ids (game.GameId, shared
-- by every place in a game); placeIds (game.PlaceId) are a fallback.
--   example = { game = "Some Game", gameIds = { 123 }, placeIds = { 456 } },
local GAMES = {
	town = { game = "town", gameIds = { 1718755273 }, placeIds = { 4991214437 } },
	demo = { game = "the window on its own" },
	tap = { game = "Tap Simulator REBORN", gameIds = { 10629695169 }, placeIds = { 72858262610964 } },
}

local function forThisGame()
	for name, g in pairs(GAMES) do
		if table.find(g.gameIds or {}, game.GameId) or table.find(g.placeIds or {}, game.PlaceId) then return name end
	end
end

local requested = ...
local name = requested and string.lower(tostring(requested)) or forThisGame()
if not (name and GAMES[name]) then
	local list = {}
	for n, g in pairs(GAMES) do list[#list + 1] = ("%s (%s)"):format(n, g.game) end
	table.sort(list)
	local have = #list > 0 and table.concat(list, ", ") or "none yet"
	if requested then
		warn(("[404] no script called %q. Scripts: %s"):format(name, have))
	else
		warn(("[404] nothing for this game (PlaceId %d, GameId %d). Scripts: %s"):format(game.PlaceId, game.GameId, have))
	end
	return
end

local path = "games/" .. name .. ".lua"
local ok, err = pcall(function()
	local fn, compileErr = loadstring(game:HttpGet(REPO .. path), "@404/" .. path)
	if not fn then error(compileErr, 0) end
	return fn()
end)
if not ok then warn("[404] " .. name .. " failed to load: " .. tostring(err)) end
