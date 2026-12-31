-- Tap Simulator REBORN: plays the whole game by itself.
--
-- It reads your save and the game's own rules (ReplicatedStorage.Shared) and sends the same requests the game's
-- buttons send. Robux, tokens, trading and admin things are never touched.
if not game:IsLoaded() then game.Loaded:Wait() end
local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/Yoki-sa/404/main/ui.lua"))()

local RS, Players, Tags = game:GetService("ReplicatedStorage"), game:GetService("Players"), game:GetService("CollectionService")
local me = Players.LocalPlayer
local services = RS:WaitForChild("RemoteServices", 30)
if not services then warn("[404] this isn't Tap Simulator REBORN, or the game changed") return end

local win
local alive, on, set, links = true, {}, {}, {}              -- on: switches by key; set: sliders, picks and fields by key
local clock, now = os.clock, function() return workspace:GetServerTimeNow() end

------------------------------------------------------------------------------ the game's rules and your save
local said = {}
local function once(key, text) if not said[key] then said[key] = true; warn("[404] " .. text) end end

local C = setmetatable({}, { __index = function(t, path)       -- C["Progression.WorldConfig"]: a module of the game, already loaded by it
	local at = RS:FindFirstChild("Shared")
	for part in string.gmatch(path, "[^%.]+") do at = at and at:FindFirstChild(part) end
	local ok, m = false, nil
	if at then ok, m = pcall(require, at) end
	if not ok or type(m) ~= "table" then error("can't read the game's " .. path, 0) end
	rawset(t, path, m)
	return m
end })

local controller
local function data()
	controller = controller or require(RS.Controllers.Core.DataController)
	local r = controller:GetReplica()
	return r and r.Data
end
local function World() return C["Progression.WorldConfig"] end
local function owned(item) local v = data().Items.Owned[item]; return type(v) == "number" and v or 0 end
local function money(name)                                      -- what you have of a currency; nil for anything bought with Robux
	if not (string.find(name, "Gems$") or string.find(name, "Coins$")) then return nil end
	local at = data()
	for _, part in C["Core.CurrencyConfig"].Paths[name] or {} do at = type(at) == "table" and at[part] or nil end
	return tonumber(at) or 0
end
local function sorted(map)                                       -- { name, def } by Order
	local list = {}
	for name, d in map do list[#list + 1] = { name, d } end
	table.sort(list, function(a, b) return a[2].Order < b[2].Order end)
	return list
end

------------------------------------------------------------------------------ talking to the server
local function remote(service, kind, name)
	local s = services:FindFirstChild(service)
	s = s and s:FindFirstChild(kind)
	return s and s:FindFirstChild(name)
end
local function fire(service, name, ...)
	if not alive then return end
	local r = remote(service, "RE", name)
	if r then r:FireServer(...) else once(service .. name, "the game has no " .. service .. "." .. name .. " any more") end
end
local function ask(service, name, ...)                         -- the answer, or nil when there's none within 10 s
	if not alive then return nil end
	local r = remote(service, "RF", name)
	if not r then once(service .. name, "the game has no " .. service .. "." .. name .. " any more") return nil end
	local args, done, res = table.pack(...), false, nil
	task.spawn(function()
		local ok, v = pcall(function() return r:InvokeServer(table.unpack(args, 1, args.n)) end)
		res, done = ok and v or nil, true
	end)
	local t = clock()
	while alive and not done and clock() - t < 10 do task.wait() end
	return res
end
local function good(res) return res == true or type(res) == "table" and res.Success == true end
local function listen(service, name, fn)
	task.spawn(function()
		local s = services:WaitForChild(service, 20)
		s = s and s:WaitForChild("RE", 10)
		local r = s and s:WaitForChild(name, 10)
		if r and alive then links[#links + 1] = r.OnClientEvent:Connect(function(...) pcall(fn, ...) end) end
	end)
end

local refused = {}                                                 -- things the server said no to, left alone for a while
local function every(key, pause, fn)                            -- runs fn again and again while its switch is on
	task.spawn(function()
		while alive do
			if on[key] then
				local ok, err = pcall(fn)
				if not ok then once(key .. tostring(err), key .. ": " .. tostring(err)) end
			end
			task.wait(type(pause) == "function" and pause() or pause)
		end
	end)
end

------------------------------------------------------------------------------ moving
-- Only the walker below moves you, one errand at a time; afterwards you go back to the egg, or to where you were.
local home                                                        -- where you stood before the errands: { place, CFrame }
local HUB = { Main = "Spawn", TimeRift = "World 2 Spawn", Christmas = "Christmas" }

local function root()
	local ch = me.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	return hum and hum.Health > 0 and ch:FindFirstChild("HumanoidRootPart") or nil
end
local function far(pos) local r = root(); return r and (r.Position - pos).Magnitude or math.huge end
local function isRift(place) return place == "World 2 Spawn" or C["Progression.RiftIslandConfig"].Islands[place] ~= nil end
local function here()                                             -- the island you're on
	local r = root()
	if not r then return nil end
	local w = World().AreaAt(r.Position)
	if w then return HUB[w.Key] end
	local rift = C["Progression.RiftIslandConfig"].AreaAt(r.Position)
	if rift then return rift end
	local is = data().Progression.Island
	return is and C["Progression.IslandConfig"].Islands[is] and is or "Spawn"
end
local function open(place)                                        -- can you go there?
	if place == nil or place == "Spawn" or place == "Christmas" then return true end
	local W = World()
	if isRift(place) and not W.IsUnlocked(data(), W.Worlds.TimeRift) then return false end
	return place == "World 2 Spawn" or data().Progression.UnlockedIslands[place] == true
end
local function leaving() if not home and root() then home = { here(), root().CFrame } end end

local function travel(place, egg)                               -- the game's own teleport
	if here() == place and not egg then return true end
	if not (root() and open(place)) then return false end
	leaving()
	local from = root().Position
	local res
	if place == "Spawn" then
		res = ask("WorldService", "Travel", { Zone = "Spawn", Source = "Menu" })
	else
		res = ask(isRift(place) and "TimeRiftIslandService" or "IslandService", "Travel", { Island = place, Source = "Menu", Egg = egg })
	end
	if type(res) == "table" and res.Success == false then return false end
	local t = clock()
	while alive and clock() - t < 4 and far(from) < 20 do task.wait(0.1) end
	task.wait(0.6)
	return root() ~= nil
end
local function put(cf)
	local r = root()
	if not r then return false end
	leaving()
	if far(cf.Position) > 200 then pcall(function() me:RequestStreamAroundAsync(cf.Position, 3) end) end
	r = root()
	if not r then return false end
	r.CFrame = cf
	r.AssemblyLinearVelocity = Vector3.zero
	task.wait(0.35)                                               -- the server has to see you there
	return true
end
local function stand(pos, away)                                  -- next to something, on solid ground if there is any
	local best, score
	local skip = RaycastParams.new()
	skip.FilterDescendantsInstances = { me.Character }
	for i = 0, 7 do
		local a = i * math.pi / 4
		local p = pos + Vector3.new(math.cos(a), 0, math.sin(a)) * away
		local ground = workspace:Raycast(p + Vector3.new(0, 7, 0), Vector3.new(0, -20, 0), skip)
		if ground then
			local s = math.abs(ground.Position.Y - pos.Y)
			if not score or s < score then best, score = ground.Position + Vector3.new(0, 3.2, 0), s end
		end
	end
	best = best or pos + Vector3.new(away * 0.7, 2, 0)
	return put(CFrame.lookAt(best, Vector3.new(pos.X, best.Y, pos.Z)))
end
local function spot(x)                                             -- the position of a part, model or point
	if typeof(x) == "Vector3" then return x end
	if typeof(x) ~= "Instance" then return nil end
	if x:IsA("Model") then return x:GetPivot().Position end
	if x:IsA("BasePart") then return x.Position end
	if x:IsA("Attachment") then return x.WorldPosition end
	local p = x:FindFirstChildWhichIsA("BasePart", true)
	return p and p.Position
end
local function waitFor(find, seconds)                             -- things far away only load once you're there
	local t = clock()
	repeat
		local ok, v = pcall(find)
		if ok and v then return v end
		task.wait(0.25)
	until not alive or clock() - t > (seconds or 4)
end
local function tagged(tag, test)
	local best, dist
	for _, m in Tags:GetTagged(tag) do
		if m:IsDescendantOf(workspace) and (not test or test(m)) then
			local p = spot(m)
			local d = p and far(p)
			if d and (not dist or d < dist) then best, dist = m, d end
		end
	end
	return best, dist
end

local errands = {}
local function errand(key, pause, fn)                           -- fn may return the seconds until it's worth looking again
	errands[#errands + 1] = { key = key, pause = pause, fn = fn, at = 0 }
end

------------------------------------------------------------------------------ tapping
local seq, lastTap, breaking = 0, 0, false
local function tap()
	seq += 1
	lastTap = clock()
	fire("TapService", "TapRequested", { Auto = false, ClientSequence = seq, Source = "button" })
end
local function busy() for _, a in { "MiningActive", "WorkshopMachine", "AtDigsite", "AtTreasureSpot", "DiggingActive", "ColosseumActive" } do if me:GetAttribute(a) == true then return true end end return false end
task.spawn(function()
	while alive do
		local rate = breaking and 10 or set.taps or 10
		if (on.tap or breaking) and clock() - lastTap >= 1 / rate and not busy() then pcall(tap) end
		task.wait(1 / rate - (clock() - lastTap))
	end
end)
every("clicker", 10, function()
	local d = data()
	if C["Progression.SkillTreeFormula"].HasAutoClicker(d) and d.Settings.AutoClickerEnabled ~= true then
		fire("AutoClickService", "AutoClickRequested", { Enabled = true })
	end
end)
links[#links + 1] = me.Idled:Connect(function()
	if not on.idle then return end
	pcall(function()
		local v = game:GetService("VirtualUser")
		v:CaptureController()
		v:ClickButton2(Vector2.new())
	end)
end)

------------------------------------------------------------------------------ islands, worlds, rebirths
local function nextIsland()                                       -- the next thing to unlock in the world you're in: name, price, kind
	local d = data()
	local w = World().Get(d)
	if w.Key == "Christmas" then return nil end
	local got = d.Progression.UnlockedIslands
	local zone
	if w.Key == "Main" then
		for _, z in sorted(C["Progression.ProgressionConfig"].Zones) do
			if z[2].Price > 0 and d.Progression.UnlockedZones[z[1]] ~= true and (refused["zone" .. z[1]] or 0) < clock() then zone = z break end
		end
	end
	for _, x in sorted(C[w.Key == "Main" and "Progression.IslandConfig" or "Progression.RiftIslandConfig"].Islands) do
		if got[x[1]] ~= true then
			if zone and zone[2].Price < x[2].Price then break end
			return x[1], x[2].Price, w.Key == "Main" and "island" or "rift"
		end
	end
	if zone then return zone[1], zone[2].Price, "zone" end
	local rift = World().Worlds.TimeRift
	if w.Key == "Main" and not World().IsUnlocked(d, rift) and rift.Unlock then return "Time Rift", rift.Unlock.Price, "world" end
end
local function saving()                                            -- close to the next island: nothing else spends coins
	if not (on.islands and on.save) then return false end
	local ok, name, price, kind = pcall(nextIsland)
	return ok and price ~= nil and (refused[kind .. name] or 0) < clock() and World().GetCoins(data()) >= price * 0.25
end
local function gotIt(name, kind)
	local p = data().Progression
	if kind == "zone" then return p.UnlockedZones[name] == true end
	if kind == "world" then return World().IsUnlocked(data(), World().Worlds.TimeRift) end
	return p.UnlockedIslands[name] == true
end
local function buyIsland(name, kind)
	if kind == "zone" then fire("WorldService", "ZoneUnlockRequested", { Action = "Purchase", Zone = name })
	elseif kind == "world" then fire("TimeRiftService", "UnlockRequested")
	else fire(kind == "rift" and "TimeRiftIslandService" or "IslandService", "IslandUnlockRequested", { Action = "Purchase", Island = name }) end
	local t = clock()
	while alive and clock() - t < 3 and not gotIt(name, kind) do task.wait(0.1) end
	return gotIt(name, kind)
end
errand("islands", 3, function()
	local name, price, kind = nextIsland()
	if not name or World().GetCoins(data()) < price then return 3 end
	if buyIsland(name, kind) then return 1 end
	-- not from here: try it at the island before, where its portal is
	local before = kind == "rift" and "World 2 Spawn" or "Spawn"
	if kind == "world" then before = "Heaven" end
	for _, x in sorted(C[kind == "rift" and "Progression.RiftIslandConfig" or "Progression.IslandConfig"].Islands) do
		if x[1] == name then break end
		if kind ~= "world" and kind ~= "zone" then before = x[1] end
	end
	if travel(before) and buyIsland(name, kind) then return 1 end
	refused[kind .. name] = clock() + (kind == "zone" and 1200 or 90)   -- so nothing waits for it meanwhile
	return kind == "zone" and 1 or 45
end)

local rebornAt = 0
every("rebirth", 1, function()
	if clock() - rebornAt < math.max(1.6, set.rebirthEvery or 30) or saving() then return end
	local d, W, R, B = data(), World(), C["Progression.RebirthConfig"], C["Progression.RebirthButtonConfig"]
	local w = W.Get(d)
	local coins, had = W.GetCoins(d, w), W.GetRebirths(d, w)
	for i = B.GetOptionCount(W.GetRebirthButtons(d, w), B.KeyFor(d, w.Key)), 1, -1 do
		local amount = R.GetAmountFromIndex(i)
		local price = amount and R.GetPrice(amount, had, nil, w.Key ~= "Main" and w.Key or nil)
		if price and price <= coins then
			rebornAt = clock()
			fire("RebirthService", "RebirthRequested", { Index = i })
			return
		end
	end
end)

------------------------------------------------------------------------------ skill tree and upgrades
local function try(key, wait, fn)
	if (refused[key] or 0) > clock() then return false end
	local ok = good(fn())
	refused[key] = clock() + (ok and 3 or wait)                 -- after a yes: until your save has caught up
	return ok
end
every("skills", 1.5, function()
	local board = C["Progression.SkillBoard"].Build(data())
	if not board or type(board.Stacks) ~= "table" or not money(tostring(board.Currency)) then return end
	for _, id in board.Order do
		local s = board.Stacks[id]
		if s and s.CanBuy and s.NextNode and (refused["skill" .. s.NextNode] or 0) < clock() then
			if try("skill" .. s.NextNode, 60, function() return ask("SkillTreeService", "Unlock", { Name = s.NextNode }) end) then return end
		end
	end
end)
every("upgrades", 2, function()
	local U = C["Progression.UpgradeConfig"]
	for _, name in U.Order do
		local d = data()
		local level = (tonumber(d.Upgrades[name]) or 0) + 1
		local ok, price = pcall(U.GetPrice, name, level)
		local need = U.GetRetainedRequirement(name, level)
		if ok and type(price) == "number" and price <= (tonumber(d.Currencies.Gems) or 0) and (need == nil or d.Progression.UnlockedZones[need] == true) then
			try("upgrade" .. name, 60, function() return ask("UpgradeService", "Purchase", { Name = name }) end)
			task.wait(0.3)
		end
	end
end)
errand("upgrades", 20, function()                                -- the upgrades that stand on the islands (+1 jump and the island machines)
	local P = C["Progression.PhysicalUpgradeConfig"]
	for name, line in P.Lines do
		local d = data()
		local i = P.GetOwned(d, line) + 1
		local price, have = P.GetPrice(line, i), money(line.Currency)
		local place = line.Islands and line.Islands[i] or line.Currency == "RiftGems" and "World 2 Spawn" or nil
		if price and have and price <= have and place and P.GetLockedIsland(d, line, i) == nil and open(place) and (refused["spot" .. name .. i] or 0) < clock() then
			try("spot" .. name .. i, 300, function()
				if not travel(place) then return false end
				local point = waitFor(function()
					return tagged("PhysicalUpgrade", function(m) return m:GetAttribute("UpgradeName") == name and m:GetAttribute("Index") == i end)
				end) or tagged("PhysicalUpgrade", function(m) return m:GetAttribute("UpgradeName") == name end)
				if not point then return false end
				stand(spot(point), 6)
				return ask("PhysicalUpgradeService", "Purchase", { Upgrade = name, Index = i })
			end)
		end
	end
end)

------------------------------------------------------------------------------ eggs
local START = { Basic = true, Spotted = true, Spiked = true, Forest = true, Snowman = true }
local egg, eggAt                                                    -- the egg to hatch now and when it was picked
local homeWorld
local function eggModel(name) local f = workspace:FindFirstChild("Eggs"); return f and f:FindFirstChild(name) end
local function eggSpot(name)
	local m = eggModel(name)
	if not m then return nil end
	local e = m:FindFirstChild("Egg")
	return spot(e or (m:IsA("Model") and m.PrimaryPart) or m)
end
local function eggOpen(d, name, e)
	if type(e) ~= "table" or type(e.Price) ~= "number" or e.Price <= 0 or e.ShowcaseOnly or e.Retired or e.EndsAt and e.EndsAt < now() then return false end
	if not (e.Island or e.World or START[name] or eggModel(name)) then return false end      -- event eggs only while they're out
	local w = World().ForEgg(e)
	if w.Key == "TimeRift" and not World().IsUnlocked(d, w) then return false end
	if e.Island and not open(e.Island) then return false end
	return e.Island ~= nil or w.Key ~= "Main" or e.Zone == "Spawn" or d.Progression.UnlockedZones[e.Zone] == true
end
local function most(d)                                              -- how many eggs at once
	local n = set.eggs or 8
	if n > 3 and not (C["Monetization.GamepassPerks"].Has(d, "x8Egg") or C["Items.BoostFormula"].HasType(d, "OctoHatch") or workspace:GetAttribute("Event_OctoHatch_Active") == true) then n = 3 end
	return n >= 8 and 8 or n >= 3 and 3 or 1
end
local function cost(d, name, n) return C["Pets.EggPricing"].GetTotal(d, name, C["Pets.LaunchEggConfig"][name].Price, n) end
local function pickEgg()
	local d, eggs, W = data(), C["Pets.LaunchEggConfig"], World()
	local want = string.lower(string.gsub(set.egg or "", "^%s*(.-)%s*$", "%1"))
	if want ~= "" then
		local part
		for name, e in eggs do
			local n = string.lower(name)
			if eggOpen(d, name, e) then
				if n == want then return name end
				if string.find(n, want, 1, true) then part = part or name end
			end
		end
		if part then return part end
		once("egg" .. want, "no open egg called \"" .. want .. "\", taking the best one")
	end
	local wkey = homeWorld or W.Get(d).Key
	local coins = W.GetCoins(d, W.GetByKey(wkey))
	local best, price, cheap, low
	for name, e in eggs do
		if W.ForEgg(e).Key == wkey and eggOpen(d, name, e) then
			local p = cost(d, name, most(d))
			-- the current egg stays until it can't be paid; a better one has to be affordable for a good while
			if coins >= p * (name == egg and 1 or 20) and (not price or p > price) then best, price = name, p end
			if not low or p < low then cheap, low = name, p end
		end
	end
	return best or cheap
end
local function atEgg() local p = egg and eggSpot(egg); return p ~= nil and far(p) <= 9.5 end
local function goEgg()
	local p = eggSpot(egg)
	if not p or far(p) > 300 then
		local e = C["Pets.LaunchEggConfig"][egg]
		travel(e.Island or HUB[World().ForEgg(e).Key] or "Spawn", egg)
		p = waitFor(function() return eggSpot(egg) end, 5)
	end
	if p and far(p) > 9 then stand(p, 6) end
	return atEgg()
end

local hatchSeq, answer, pause, hatched, noEight = math.floor(clock()) % 100000 + 100000, nil, 0.1, 0, 0   -- pause: finds the server's own pace
listen("EggService", "EggHatchResult", function(res) answer = res end)
every("hatch", 0.15, function()
	if not egg or saving() or not atEgg() then return end
	local d = data()
	local w = World().ForEgg(C["Pets.LaunchEggConfig"][egg])
	local coins, n = World().GetCoins(d, w), most(d)
	if n == 8 and noEight > clock() then n = 3 end
	if coins < cost(d, egg, n) then n = n == 8 and coins >= cost(d, egg, 3) and 3 or 1 end
	if coins < cost(d, egg, n) then task.wait(0.5) return end
	hatchSeq += 1
	answer = nil
	local lucky = on.godly and owned("Godly Hatch") > 0 and not C["Pets.LaunchEggConfig"][egg].GodlyDisabled
	fire("EggService", "EggHatchRequested", { Egg = egg, Count = lucky and 1 or n, Auto = false, Godly = lucky or nil, Seq = hatchSeq })
	local t = clock()
	while alive and answer == nil and clock() - t < 12 do task.wait() end
	local err = type(answer) == "table" and answer.Success ~= true and answer.Error
	if type(answer) == "table" and answer.Success == true then
		hatched += 1
		if hatched % 60 == 0 then pause = math.max(pause - 0.1, 0) end        -- now and then try a little faster
	elseif err == "RateLimited" then
		pause = math.min(pause + 0.1, 4)
	elseif err == "NeedsHatch8" then
		noEight = clock() + 300
	else
		if err == "StorageFull" then once("full", "your pets are full: turn on golden pets or \"Delete when hatched\" on the Pets tab") end
		task.wait(2)
	end
	task.wait(pause)
end)

local cleared = {}
every("hatch", 5, function()                                       -- deleting hatched pets up to the chosen rarity (secrets are never deleted)
	local H = C["Pets.HatchRulesConfig"]
	local limit = (set.delete or 1) - 1
	if not egg or cleared[egg] == limit or limit == 0 and not cleared[egg] then return end
	local list = {}
	for pet in C["Pets.LaunchEggConfig"][egg].Pets do
		local p = C["Pets.LaunchPetConfig"][pet]
		if p and p.Rarity and not string.find(p.Rarity, "Secret") and H.GetRank(p.Rarity) <= limit then list[#list + 1] = H.AutoDeleteKey(pet, "Normal") end
	end
	cleared[egg] = limit
	fire("EggService", "AutoDeleteRequested", { Egg = egg, Entries = list })
end)

------------------------------------------------------------------------------ pets
local function strongest(test, n)                                 -- ids of your best pets
	local list = {}
	for id, p in data().Pets.Owned do if type(p) == "table" and (not test or test(id, p)) then list[#list + 1] = { id, tonumber(p.Power) or 0 } end end
	table.sort(list, function(a, b) return a[2] > b[2] end)
	local ids = {}
	for i = 1, math.min(n or 1, #list) do ids[i] = list[i][1] end
	return ids
end
local function equipped() local m = {}; for _, id in data().Pets.Equipped or {} do m[id] = true end return m end
local EQUIP = { Coins = "Clicks", Gems = "Gems", Luck = "Luck" }
local function equipBest() fire("PetService", "PetActionRequested", { Action = "EquipBest", Mode = EQUIP[set.equip or "Coins"] }) end
every("equip", 20, equipBest)

local function spare(tier, need)                                   -- pets that can go: the game's own "craft all" rules keep equipped, locked and special ones
	local P = C["Pets.CraftAllPlan"]
	local d = data()
	local plan = P.Build(d, tier, need, nil, P.SpeciesPower(d, tier))
	local b = plan and plan.Batches and plan.Batches[1]
	return b and b.Ids
end
for _, m in { { "golden", "Golden", "Normal", 6 }, { "diamond", "Diamond", "Golden", 5 } } do
	every(m[1], 1.5, function()
		local ids = spare(m[3], m[4])
		if ids and #ids == m[4] then fire("MachineService", "MachineCraftRequested", { Action = "Craft", Machine = m[2], PetIds = ids }) end
	end)
end
every("rainbow", 4, function()
	local machine = data().Machines and data().Machines.Shiny
	local queue, running = machine and machine.Queue or {}, 0
	for key, x in queue do
		running += 1
		local id = type(x) == "table" and (x.CraftId or x.Id) or key
		local at = type(x) == "table" and (x.ReadyAt or x.FinishAt or x.EndsAt or x.CompleteAt)
		if type(at) ~= "number" or at <= now() then
			fire("MachineService", "MachineCraftRequested", { Machine = "Shiny", Action = "Claim", CraftId = id })
			task.wait(1)
		end
	end
	if running >= 3 then return end
	local ids = spare("Diamond", 5)
	if ids and #ids == 5 then fire("MachineService", "MachineCraftRequested", { Machine = "Shiny", Action = "Start", PetIds = ids }) end
end)
every("feed", 6, function()
	local mine, L = equipped(), C["Pets.PetLevelConfig"]
	local id = strongest(function(i, p) return mine[i] and (tonumber(p.Level) or 1) < (L.MaxLevels[p.Rarity] or 50) end)[1]
	if not id then return end
	for _, treat in { "BagOfTreats", "GoldenApple", "DragonFruit", "RainbowStrawberry", "SecretFruit", "PetLevels10" } do
		if owned(treat) > 0 then
			try("feed" .. treat, 60, function() return ask("ItemService", "UseOnPet", { Item = treat, PetId = id, Amount = 1 }) end)
			return
		end
	end
end)
every("enchant", 4, function()
	local mine = equipped()
	local gems = World().GetGems(data(), World().Main)
	if gems < C["Pets.EnchantConfig"].RollPrice * 4 then return end
	local id = strongest(function(i, p) return mine[i] and p.Enchant == nil end)[1]
	if not id or (refused["enchant" .. id] or 0) > clock() then return end
	local res = ask("EnchantService", "Enchant", { PetId = id, Slot = 1, RequestId = game:GetService("HttpService"):GenerateGUID(false) })
	local pending = type(res) == "table" and res.Pending
	if type(pending) == "table" and pending.Token then
		ask("EnchantService", "Resolve", { Token = pending.Token, UseNew = true })
	elseif not good(res) then
		refused["enchant" .. id] = clock() + 60
	end
end)

------------------------------------------------------------------------------ quests and rewards
every("quests", 5, function()
	local d, Q, V = data(), C["Quests.QuestConfig"], C["Quests.QuestVisibility"]
	for id, q in d.Quests do
		local def = Q.Definitions[id]
		if def and type(q) == "table" and def.AutoClaim ~= true and q.Claimed ~= true and (q.Completed == true or (tonumber(q.Amount) or 0) >= (def.Goal or math.huge)) and V.IsShown(d, id) then
			try("quest" .. id, 60, function() return ask("QuestService", "ClaimQuest", { Quest = id }) end)
			task.wait(0.2)
		end
	end
end)
local npcs = {}
errand("npc", 10, function()                                       -- Boingo's and Greg's quests: talk, collect, repair
	local N = C["Quests.NpcQuestConfig"]
	for id, line in N.Lines do
		local d = data()
		local entry = N.GetEntry(d, id)                        -- nil: not started yet
		local step = N.CurrentStep(line, entry)
		local place = line.World == "TimeRift" and "Steampunk Island" or "Spawn"
		local start = entry == nil and N.IsAvailable(d)
		if (step or start) and open(place) and (refused["npc" .. id] or 0) < clock() then
			local cores, repairs = N.OpenCores(line, entry), N.OpenRepairs(line, entry)
			local done = N.IsStepComplete(line, entry, d)
			if start or step.Kind == "Talk" or done then
				try("npc" .. id, 120, function()
					if not travel(place) then return false end
					npcs[id] = npcs[id] and npcs[id]:IsDescendantOf(workspace) and npcs[id] or waitFor(function() return workspace:FindFirstChild(line.Npc, true) end, 3)
					if not npcs[id] then return false end
					stand(spot(npcs[id]), 6)
					return ask("NpcQuestService", "Talk", { Line = id })
				end)
			elseif #cores + #repairs > 0 then
				if travel(place) then
					for _, c in cores do put(CFrame.new(c.Position + Vector3.new(0, 3, 0))); try("core" .. id .. c.Id, 60, function() return ask("NpcQuestService", "Collect", { Line = id, Core = c.Id }) end) end
					for _, c in repairs do put(CFrame.new(c.Position + Vector3.new(0, 3, 0))); try("core" .. id .. c.Id, 60, function() return ask("NpcQuestService", "Repair", { Line = id, Repair = c.Id }) end) end
				end
			end
		end
	end
end)
every("index", 20, function()
	local P = C["Pets.PetIndexCatalog"]
	if #P.Claimables(data().Pets) == 0 then return end
	fire("PetIndexService", "ClaimAllRequested")
	task.wait(4)
	for _, x in P.Claimables(data().Pets) do
		if not (alive and on.index) then return end
		if x.Kind == "Egg" and x.Tier == "Normal" then fire("PetIndexService", "RewardClaimRequested", x.Name); task.wait(1) end
	end
end)
errand("chests", 15, function()
	local T = C["Game.TapChestConfig"]
	for id, chest in T.Chests do
		if open(chest.Island) and T.GetReadyAt(data(), id) <= now() and (refused["chest" .. id] or 0) < clock() then
			try("chest" .. id, 300, function()
				if not travel(chest.Island) then return false end
				local m = waitFor(function() return tagged(T.Tag, function(x) return x:GetAttribute(T.Attributes.Id) == id end) end)
				if not m then return false end
				stand(spot(m), 9)
				return ask("TapChestService", "Claim", id)
			end)
		end
	end
end)
errand("stars", 30, function()
	local S = C["Game.ShinyStarConfig"]
	for _, star in S.Stars do
		if not (alive and on.stars) then return end
		local place = star.Island == "Spawn" and HUB[star.World] or star.Island
		if not S.IsFound(data(), star.Id) and open(place) and (isRift(place) or C["Progression.IslandConfig"].Islands[place] or place == "Spawn") and (refused["star" .. star.Id] or 0) < clock() then
			try("star" .. star.Id, 600, function()
				if not travel(place) then return false end
				local m = waitFor(function() return tagged(S.Tag, function(x) return x:GetAttribute(S.IdAttribute) == star.Id end) end)
				if not m then return false end
				local center = m:GetAttribute(S.CenterAttribute)
				put(CFrame.new((typeof(center) == "Vector3" and center or spot(m)) + Vector3.new(0, 2, 0)))
				return ask("ShinyStarService", "Collect", star.Id)
			end)
		end
	end
end)
listen("LuckyDuckyService", "Spawn", function(duck)
	local id = type(duck) == "table" and (duck.Id or duck.Uid) or duck
	if not on.ducky or id == nil then return end
	task.wait(1 + math.random())
	ask("LuckyDuckyService", "Claim", id)
end)
every("gifts", 4, function()
	local pools = C["Items.GiftConfig"].Pools
	for item, n in data().Items.Owned do
		if type(n) == "number" and n > 0 and pools[item] then
			try("gift" .. item, 60, function() return ask("GiftService", "OpenGift", { Gift = item, Amount = 1 }) end)
			task.wait(0.5)
		end
	end
end)
every("season", 30, function()
	local S = C["Game.SeasonPassConfig"]
	if S.IsActive(now()) then
		ask("SeasonPassService", "Sync")
		for level = 1, S.MaxLevel or 50 do
			if S.Claimable(S.State(data()), level) then
				try("season" .. level, 300, function() return ask("SeasonPassService", "Claim", level) end)
				task.wait(0.3)
			end
		end
	end
	local A = C["Game.AdventCalendarConfig"]
	local day = A.WaitingDay(data(), now())
	if day then try("advent" .. day, 300, function() return ask("AdventCalendarService", "Open", day) end) end
end)
every("away", 60, function()                                       -- what you earned while away, and leaderboard prizes
	local off = data().Offline
	if off and off.Pending then ask("OfflineRewardsService", "Claim") end
	local list = ask("LeaderboardService", "GetPendingRewards")
	for _, v in type(list) == "table" and list or {} do
		if type(v) == "table" and v.LeaderboardId ~= nil then ask("LeaderboardService", "ClaimReward", v.LeaderboardId) end
	end
end)
every("expeditions", 20, function()
	local M, F = C["Game.ExpeditionMapConfig"], C["Game.ExpeditionFormula"]
	local d = data()
	local run = d.Expeditions and d.Expeditions.Runs and d.Expeditions.Runs.Regular
	if run then
		if (run.ReadyAt or math.huge) <= now() then ask("ExpeditionService", "Collect", "Regular") end
		return
	end
	local map, island, done
	for _, m in M.Regions do                                      -- the first one not done yet, otherwise the last one again
		for _, is in M.Maps[m] and M.Maps[m].Islands or {} do
			local s = F.State(d, m, is)
			if s == "Open" and (not map or done) then map, island, done = m, is.Id, false
			elseif s == "Done" and (not map or done) then map, island, done = m, is.Id, true end
		end
	end
	if not map then return end
	local mine, crew = equipped(), {}
	for id, p in d.Pets.Owned do if type(p) == "table" and not mine[id] then crew[#crew + 1] = { id, M.CrewBonus[p.Rarity] or 3 } end end
	table.sort(crew, function(a, b) return a[2] > b[2] end)
	local ids = {}
	for i = 1, math.min(M.MaxCrew, #crew) do ids[i] = crew[i][1] end
	if #ids > 0 then try("expedition", 120, function() return ask("ExpeditionService", "Send", map, island, ids) end) end
end)
errand("shrine", 20, function()
	local want = ({ Luck = "Luck", Golden = "Golden", Clicker = "AutoClicker" })[set.shrine or "Luck"]
	if me:GetAttribute("ShrineBlessing") == want or not open("Autumn") or not travel("Autumn") then return 60 end
	local s = waitFor(function() return workspace.Ts2Islands.Autumn.Shrine end)
	if not s then return 120 end
	stand(spot(s), 12)
	return good(ask("ShrineService", "Choose", want)) and 60 or 300
end)

------------------------------------------------------------------------------ boosts, totems, machines
every("boosts", 5, function()                                      -- one of each kind at a time
	local d = data()
	local running = d.ActiveBoosts or {}
	for name, n in d.Boosts do
		if type(n) == "number" and n > 0 and (tonumber(running[name]) or 0) <= 0 then
			try("boost" .. name, 120, function() return ask("BoostService", "Use", name, 1) end)
			task.wait(0.4)
		end
	end
end)
local placed = {}
every("totems", 5, function()
	for name, t in C["Items.TotemConfig"] do
		local r = root()
		if r and not home and owned(name) > 0 and (placed[name] or 0) < clock() then
			local a = math.random() * 6.28
			local ok = good(ask("ItemService", "PlaceTotem", { TotemName = name, Position = r.Position + Vector3.new(math.cos(a) * 5, -2.5, math.sin(a) * 5) }))
			placed[name] = clock() + (ok and t.Duration or 60)
		end
	end
end)
local function map1(name) local m = workspace:FindFirstChild("Map1"); return m and m:FindFirstChild(name, true) end
local BREW = { Coins = "Coins Potion I", Luck = "Luck Potion I", Gems = "Gems Potion I" }
errand("potions", 20, function()
	local p = data().PotionMachine
	if type(p) ~= "table" then return 60 end
	local slots, free, ready = type(p.Slots) == "table" and p.Slots or {}, {}, false
	for i = 1, 3 do
		local s = slots[tostring(i)]
		local at = type(s) == "table" and (s.ReadyAt or s.EndsAt or s.FinishAt or (s.StartedAt and s.StartedAt + 300))
		if s == nil or s == false then free[#free + 1] = i elseif type(at) ~= "number" or at <= now() then ready = true end
	end
	local gems, reborn, M = World().GetGems(data(), World().Main), tonumber(data().Statistics.Rebirths) or 0, C["Items.PotionMachineConfig"]
	local brew, buy = #free > 0 and gems >= M.GetPrice(1, reborn) * 20, nil
	for _, n in { 1, 3, 10 } do
		if (tonumber(p["Cooldown" .. n]) or 0) <= now() and gems >= M.GetPrice(n, reborn) * 20 then buy = n end
	end
	if not (ready or brew or buy) or not travel("Spawn") then return 20 end
	local m = waitFor(function() return map1("PotionMachine") end, 2)
	if m then stand(spot(m), 8) end
	if ready then
		ask("PotionMachineService", "ClaimAll")
		task.wait(0.5)
	end
	local worked = ready
	if buy then worked = good(ask("PotionMachineService", "Buy", buy)) or worked end
	if brew then
		for _, i in free do worked = good(ask("PotionMachineService", "Brew", BREW[set.brew or "Luck"], i)) or worked end
	end
	return worked and 20 or 300
end)
errand("honey", 20, function()                                     -- treats and pet boosts out of the island ingredients, the best recipe first
	local H = C["Items.HoneyPotConfig"]
	local pot = data().HoneyPot
	local slots = type(pot) == "table" and type(pot.Slots) == "table" and pot.Slots or {}
	local free, claim, recipe = nil, {}, nil
	for i = 1, H.SlotCount do
		local s = slots[tostring(i)]
		if s == nil then free = free or i elseif type(s) == "table" and H.Progress(s, now()) >= s.Amount then claim[#claim + 1] = i end
	end
	for i = #H.Recipes, 1, -1 do
		if H.MaxCraftable(data(), H.Recipes[i]) > 0 then recipe = H.Recipes[i] break end
	end
	if #claim == 0 and not (free and recipe) or not travel("Spawn") then return 20 end
	local m = waitFor(function() return H.FindMachine(workspace:FindFirstChild("Map1")) end)
	if not m then return 120 end
	stand(spot(m), 9)
	local worked = false
	for _, i in claim do worked = good(ask("HoneyPotService", "Claim", i)) or worked end
	if recipe and (free or #claim > 0) then worked = good(ask("HoneyPotService", "Craft", recipe.Key, H.MaxCraftable(data(), recipe))) or worked end
	return worked and 10 or 180
end)
errand("luckyegg", 30, function()
	local L = C["Game.LuckyEggMachineConfig"]
	local m = data().Machines and data().Machines.LuckyEgg
	if (m and tonumber(m.Last) or 0) + L.CooldownSeconds > now() or not travel(L.Island) then return 60 end
	local at = waitFor(function() return tagged(L.Tag) end)
	if not at then return 300 end
	stand(spot(at), 10)
	return good(ask("LuckyEggMachineService", "Activate")) and 60 or 300
end)

------------------------------------------------------------------------------ minigames
local function digging(service, hits)                             -- the bar of the dig games: hit while the marker is inside
	local s = ask(service, "Begin")
	local limit = clock() + 100
	while alive and type(s) == "table" and s.Id and type(s.Round) == "table" and clock() < limit do
		local r, t = s.Round, nil
		repeat task.wait(); t = now() until t >= r.Epoch and hits(r, t) or clock() > limit
		local res = ask(service, "Hit", s.Id, r.Sequence, t)
		if type(res) ~= "table" or res.Complete or res.Error then return type(res) == "table" and res.Complete ~= nil, res end
		s = { Id = res.Id or s.Id, Round = res.Round }
		task.wait(0.18)
	end
	if type(s) == "table" and s.Id then ask(service, "Cancel", s.Id) end
	return false, s
end
errand("dig", 5, function()
	if not travel("Autumn") then return 60 end
	local zone = waitFor(function() return workspace.Ts2Islands.Autumn.Digsite.DigZone end)
	if not zone then return 300 end
	put(CFrame.new(zone.Position + Vector3.new(0, 2, 0)))
	local games = 0
	while alive and on.dig and digging("DigService", C["Minigames.DigConfig"].IsHit) do
		games += 1
		if games >= 10 then break end
		task.wait(1)
	end
	return games > 0 and 900 or 1200                                 -- ten games an hour
end)
errand("treasure", 15, function()
	local T = C["Minigames.TreasureHuntConfig"]
	local d = data()
	if not T.Enabled or not T.MapsUnlocked(d) then return 120 end
	local at = d.TreasureHunt and T.SpotOf(d.TreasureHunt)
	if not at then
		local maps = owned("TreasureMap")
		if maps < 1 then return 30 end
		ask("TreasureHuntService", "UseMap", maps >= 25 and 25 or maps >= 10 and 10 or 1)
		at = waitFor(function() local h = data().TreasureHunt; return h and T.SpotOf(h) end)
		if not at then return 120 end
	end
	local place = data().TreasureHunt.Island
	if place and not travel(place) then return 120 end
	put(CFrame.new(at + Vector3.new(0, 3, 0)))
	return digging("TreasureHuntService", T.IsPerfect) and 2 or 60
end)
local function chestOpener(service, path, place, find)
	return function()
		local V = C[path]
		local keys = owned(V.KeyItem)
		if V.Enabled == false or keys < 1 or not travel(place) then return 30 end
		local at = waitFor(function() return V[find]() end)
		if not at then return 300 end
		stand(at, 9)
		local n = keys >= 25 and 25 or keys >= 5 and 5 or 1
		return good(ask(service, "Open", n)) and 3 or 120
	end
end
errand("vault", 5, chestOpener("PirateVaultService", "Minigames.PirateVaultConfig", "Pirate Island", "LockPosition"))
errand("frozen", 5, chestOpener("FrozenChestService", "Minigames.FrozenChestConfig", "Christmas", "FrontPosition"))
errand("sleigh", 10, function()
	local S, T = C["Minigames.SleighRunConfig"], C["Minigames.SleighRunTrack"]
	local flakes = owned(S.SnowflakeItem)
	if not S.Enabled or flakes < 1 or not travel("Christmas") then return 30 end
	local sign = waitFor(function() return workspace[World().Worlds.Christmas.Map]:FindFirstChild("SleighRunStart", true) end)
	if not sign then return 300 end
	stand(spot(sign), 7)
	local ride = ask("SleighRunService", "Ride", flakes >= 25 and 25 or flakes >= 10 and 10 or 1)
	if type(ride) ~= "table" or not ride.Id then return 120 end
	while alive and now() < (ride.StartAt or 0) + 0.1 do task.wait() end
	local track, presents = T.Get(), {}
	for _, f in S.Layout(track.Length) do if f.Kind == "Present" then presents[#presents + 1] = f end end
	table.sort(presents, function(a, b) return a.Distance < b.Distance end)
	local d, i, got, side, up, dt, last = 6, 1, 0, 0, 0, 0, clock()
	local limit = last + 200
	while alive and root() and d < track.Finish and clock() < limit do                   -- down the track through every present, slower than the sleigh's top speed
		d = math.min(d + 95 * math.min(dt, 0.1), track.Finish)
		while presents[i] and presents[i].Distance <= d do got += 1; i += 1 end
		local p = presents[i]
		if p then
			local k = math.clamp(95 * dt / math.max(p.Distance - d, 1), 0, 1)
			side += (p.Lateral - side) * k
			up += ((p.Air and 7.5 or 0) - up) * k
		end
		local f = T.Frame(d)
		root().CFrame = f.Rotation + T.Point(d, side, up + 3)
		root().AssemblyLinearVelocity = f.LookVector * 95
		task.wait()
		dt, last = clock() - last, clock()
	end
	root().AssemblyLinearVelocity = Vector3.zero
	for _ = 1, 3 do
		local res = ask("SleighRunService", "Finish", ride.Id, got)
		if type(res) == "table" and res.Error == nil then return 5 end
		task.wait(0.5)
	end
	ask("SleighRunService", "Leave", ride.Id)
	return 60
end)
errand("memory", 15, function()
	local pad = waitFor(function() return C["Minigames.MemoryMatchWorld"].GetPad() end, 1)
	if not pad then return 60 end
	local board = ask("MemoryMatchService", "Open", false)
	if type(board) ~= "table" then return 60 end
	board = board.Board or board
	if board.Outcome ~= "Playing" then
		if (board.NextPlay or 0) > now() then return math.clamp(board.NextPlay - now(), 5, 600) end
		if here() ~= "Spawn" then travel("Spawn") end
		if far(pad.Position) > 18 then put(CFrame.new(pad.Position + Vector3.new(0, 4, 0))) end
		board = ask("MemoryMatchService", "Open", true)
		if type(board) ~= "table" then return 60 end
		board = board.Board or board
	elseif far(pad.Position) > 18 then
		put(CFrame.new(pad.Position + Vector3.new(0, 4, 0)))
	end
	local seen = {}
	local function matched(i) local c = board.Cards and board.Cards[i]; return c and c.Matched == true end
	local function flip(i)
		while alive and now() < (board.UnlockAt or 0) + 0.05 do task.wait() end
		local res = ask("MemoryMatchService", "Flip", board.Id, i)
		if type(res) ~= "table" then return false end
		local b = res.Board or res
		if b.Cards then board = b end
		for j, c in board.Cards or {} do if type(c) == "table" and c.Pet then seen[j] = c.Pet end end
		if res.Pet then seen[i] = res.Pet end
		task.wait(0.35)
		return true
	end
	local function twin(i) for j = 1, 12 do if j ~= i and seen[j] and seen[j] == seen[i] and not matched(j) then return j end end end
	local function unknown(not_) for j = 1, 12 do if j ~= not_ and not seen[j] and not matched(j) then return j end end end
	for _ = 1, 14 do
		if not (alive and on.memory) or board.Outcome ~= "Playing" then break end
		local a, b
		for i = 1, 12 do if seen[i] and not matched(i) and twin(i) then a, b = i, twin(i) break end end
		a = a or unknown()
		if not a or not flip(a) then break end
		b = b or twin(a) or unknown(a)
		if not b or not flip(b) then break end
	end
	return 10
end)

local lastFish = 0
errand("fish", 10, function()
	local F, S = C["Minigames.Fishing.FishingConfig"], C["Minigames.Fishing.FishingSim"]
	local d = data()
	local spots = { { "ChristmasLake", "Christmas" }, { "PrehistoricFalls", "Prehistoric Island" }, { "HeavenFalls", "Heaven" } }
	local pick = ({ Christmas = 1, Prehistoric = 2, Heaven = 3 })[set.fish or "Christmas"]
	local s = spots[pick]
	local def = F.GetSpot(s[1])
	if not def or not F.SpotOpen(d, def) then s = spots[1]; def = F.GetSpot(s[1]) end
	if not def or not F.SpotOpen(d, def) then return 120 end
	local function rods() return data().Fishing and data().Fishing.Rods or {} end
	local work, full = false, false
	local slots = math.min(def.Slots, F.RodLimit(d))
	for i = 1, slots do
		local rod = rods()[F.RodId(def.Id, i)]
		if not rod or (rod.Left or 0) <= 0 then work, full = true, true
		elseif rod.Hooked and #rod.Hooked > 0 then work = true; full = full or #rod.Hooked >= F.MaxHooked end
	end
	if not work or not full and clock() - lastFish < 90 or not travel(s[2]) then return 10 end
	lastFish = clock()
	local m = waitFor(function() return F.FindSpotModel(def.Id) end)
	local pond = m and waitFor(function() return m:FindFirstChild("Pond") end)
	if not pond then return 120 end
	local caught = false
	for i = 1, slots do
		if not (alive and on.fish) then break end
		local id = F.RodId(def.Id, i)
		local rod = rods()[id]
		local bank = F.FindRodStand(m, i) or m:FindFirstChild("RootPart") or m
		stand(spot(bank), 4)
		for _ = 1, 12 do                                               -- pull out everything that's on the hook
			rod = rods()[id]
			if not (rod and rod.Hooked and #rod.Hooked > 0) then break end
			local res = ask("FishingService", "Reel", id)
			if not good(res) then break end
			caught = true
			task.wait(0.4)
			if (tonumber(res.Left) or 0) <= 0 then break end
		end
		rod = rods()[id]
		if not rod or (rod.Left or 0) <= 0 and not (rod.Hooked and #rod.Hooked > 0) then
			local function bait()
				local have = data().Fishing and data().Fishing.Bait or {}
				local best
				for _, b in F.BaitOrder do if (tonumber(have[b]) or 0) > 0 then best = b end end
				return best, best and have[best]
			end
			local b, n = bait()
			if not b and on.bait then
				try("bait", 60, function() return ask("FishingService", "Buy", "Worms10") end)
				b, n = waitFor(function() return (bait()) end, 2), nil
				n = b and data().Fishing.Bait[b]
			end
			local r = root()
			if b and r then
				local flat = Vector3.new(pond.Position.X - r.Position.X, 0, pond.Position.Z - r.Position.Z)
				local p = r.Position + flat.Unit * math.clamp(flat.Magnitude, F.Cast.MinDistance + 2, F.Cast.MaxDistance - 8)
				if good(ask("FishingService", "Cast", id, b, math.min(n, F.Cast.Load), { X = p.X, Z = p.Z, T = now() })) then caught = true end
				task.wait(0.5)
			end
		end
	end
	ask("FishingService", "Collect")
	local ring = data().Fishing and data().Fishing.PendingRing
	if type(ring) == "table" then
		local old = data().Fishing.Ring
		local a, b = pcall(S.RingBonus, ring)
		local c, e = pcall(S.RingBonus, old)
		local better = old == nil or a and c and type(b) == "number" and type(e) == "number" and b > e
		ask("FishingService", "ClaimRing", better and "replace" or "keep")
	end
	return caught and 10 or 60
end)

------------------------------------------------------------------------------ events
local function crack(limit)                                        -- taps the nearest breakable things around you
	local t, broke = clock(), 0
	while alive and on.breakables and clock() - t < limit do
		local m, d = tagged("Breakable", function(x)
			local owner = x:GetAttribute("BreakableOwner")
			return not x:GetAttribute("BreakableBroken") and not x:GetAttribute("BreakableDespawned") and (refused[x] or 0) < clock() and (owner == nil or owner == 0 or owner == me.UserId or owner == me.Name)
		end)
		if not m or d > 350 then break end
		if d > 10 and not stand(spot(m), 5) then break end
		breaking = true
		local since = clock()
		while alive and on.breakables and m.Parent and not m:GetAttribute("BreakableBroken") and not m:GetAttribute("BreakableDespawned") and clock() - since < 12 do task.wait(0.05) end
		if clock() - since >= 12 then refused[m] = clock() + 120 else broke += 1 end
	end
	breaking = false
	return broke
end
errand("breakables", 4, function() return crack(20) > 0 and 4 or 8 end)
errand("breakables", 5, function()                                 -- the mystery egg and the train, wherever they come down
	local phase = workspace:GetAttribute("MysteryEgg_Phase")
	if type(phase) == "string" and phase ~= "" and phase ~= "Idle" and phase ~= "None" then
		leaving()
		ask("EggDropService", "Travel")
		task.wait(1)
		if crack(40) == 0 then return 30 end
	end
	local at = workspace:GetAttribute("TrainHeist_Position")
	if workspace:GetAttribute("TrainHeist_Phase") == "Landed" and typeof(at) == "Vector3" then
		if far(at) > 1500 then travel("Spawn") end
		stand(at, 6)
		if crack(40) == 0 then return 30 end
	end
	return 5
end)
every("frenzy", 0.22, function()
	if type(workspace:GetAttribute("FeedingFrenzy_Round")) == "number" then fire("FeedingFrenzyService", "Feed") end
end)
local flying = {}                                                    -- balloons, pigs and herds that are out now: id -> { service, until }
for _, s in { "BalloonPartyService", "PigsCouldFlyService", "StampedeService" } do
	local function add(x) if type(x) == "table" and type(x.Uid) == "string" then flying[x.Uid] = { s, clock() + 45 } end end
	listen(s, "Launched", add)
	task.spawn(function()
		if not services:FindFirstChild(s) then return end
		local list = ask(s, "GetActive")
		for _, x in type(list) == "table" and list or {} do add(x) end
	end)
end
every("flying", 0.55, function()
	local n = 0
	for id, x in flying do
		if x[2] < clock() then flying[id] = nil
		elseif n < 12 then
			n += 1
			if x[1] == "StampedeService" then for i = 1, 6 do fire(x[1], "Hit", id, i) end else fire(x[1], "Hit", id) end
		end
	end
end)
errand("slam", 8, function()
	if not services:FindFirstChild("ChestSlamService") then return 600 end
	local s = ask("ChestSlamService", "GetState")
	for i, chest in type(s) == "table" and type(s.Chests) == "table" and s.Chests or {} do
		local at = type(chest) == "table" and (chest.Ground or chest.Position)
		if typeof(at) == "Vector3" and far(at) < 1500 then
			stand(at, 20)
			fire("ChestSlamService", "Focus", type(chest.Id) == "number" and chest.Id or i)
			breaking = true
			task.wait(10)
			breaking = false
			return 0
		end
	end
	return 15
end)

------------------------------------------------------------------------------ the walker
local function goHome()
	if on.hatch and egg then
		if goEgg() then home = nil return end
	end
	if home then
		local to = home
		if here() ~= to[1] then travel(to[1]) end
		if here() == to[1] then put(to[2]) end
		home = nil
	end
end
task.spawn(function()
	while alive do
		local ok, err = pcall(function()
			if not (root() and data()) then return end
			local W = World()
			local want = ({ ["World 1"] = "Main", ["Time Rift"] = "TimeRift", Christmas = "Christmas" })[set.world or ""]
			homeWorld = want and W.IsUnlocked(data(), W.Worlds[want]) and want or not home and W.Get(data()).Key or homeWorld
			if want and homeWorld == want and W.Get(data()).Key ~= want then
				travel(HUB[want])
				home = nil
			end
			if on.hatch and (not eggAt or clock() - eggAt > 8) then egg, eggAt = pickEgg(), clock() end
			for _, e in errands do
				if alive and on[e.key] and e.at <= clock() then
					local fine, res = pcall(e.fn)
					breaking = false
					if not fine then once(e.key .. tostring(res), e.key .. ": " .. tostring(res)) end
					e.at = clock() + (fine and tonumber(res) or fine and e.pause or 60)
					if on.hatch and home and egg and e.key ~= "stars" then goHome() end   -- back to the egg between errands, so hatching goes on
				end
			end
			if home or on.hatch and egg and not atEgg() then goHome() end
		end)
		if not ok then once("walker" .. tostring(err), tostring(err)) end
		task.wait(0.4)
	end
end)

------------------------------------------------------------------------------ the window
local function T(key, label, start) on[key] = start or false; return { label, start or false, function(v) on[key] = v end } end
local function P(key, label, list, start) set[key] = list[start or 1]; return { label, list, start or 1, function(v) set[key] = v end } end
local function L(key, label, lo, hi, start, unit) set[key] = start; return { label, lo, hi, start, unit or "", function(v) set[key] = v end } end

local CODES = { "SLEIGH", "PIRATEVAULTBALL", "SORRY4RESTART", "PLUNDER", "STEAM", "PIRATE", "PIRATEDELAY", "TAPVERSERY", "BOO!" }
local function codes()
	local n = 0
	for _, code in CODES do
		if good(ask("CodeService", "Redeem", code)) then n += 1 end
		task.wait(0.6)
	end
	return n == 0 and "No new codes" or n .. (n == 1 and " code worked" or " codes worked")
end
local function drops(label, list) set.delete = 1; return { label, list, 1, function(_, i) set.delete = i end } end

local tabs = {
	{ name = "Farm",
		toggles = { T("tap", "Tap"), T("clicker", "Auto clicker"), T("rebirth", "Rebirth"), T("hatch", "Hatch eggs"), T("islands", "Unlock islands and worlds"),
			T("save", "Save up for the next island", true), T("skills", "Skill tree"), T("upgrades", "Upgrades"), T("idle", "Don't get kicked for idling", true) },
		fields = { { "Egg", "", "The best one", function(text) set.egg = text; eggAt = nil end } },
		sliders = { L("taps", "Taps per second", 1, 10, 10), L("rebirthEvery", "Seconds between rebirths", 2, 300, 30), L("eggs", "Eggs at once", 1, 8, 8) },
		picks = { P("world", "World", { "Stay here", "World 1", "Time Rift", "Christmas" }) } },
	{ name = "Pets",
		toggles = { T("equip", "Equip the best pets"), T("golden", "Make golden pets"), T("diamond", "Make diamond pets"), T("rainbow", "Make rainbow pets"),
			T("feed", "Feed the best pet"), T("enchant", "Enchant equipped pets"), T("godly", "Use godly hatches"), T("index", "Pet index rewards"), T("expeditions", "Expeditions") },
		picks = { P("equip", "Best for", { "Coins", "Gems", "Luck" }), drops("Delete when hatched, up to", { "Nothing", "Common", "Rare", "Epic", "Legendary" }) },
		act = { "Equip best now", "Equipping", "Equipped", equipBest } },
	{ name = "Rewards",
		toggles = { T("quests", "Quests"), T("npc", "Boingo's and Greg's quests"), T("chests", "Tap chests"), T("stars", "Shiny stars"), T("ducky", "Lucky ducky"),
			T("gifts", "Open gifts"), T("season", "Season pass and calendar"), T("away", "Offline and leaderboard prizes") },
		act = { "Redeem all codes", "Redeeming", "Done", codes } },
	{ name = "Items",
		toggles = { T("boosts", "Use boosts"), T("totems", "Place totems"), T("potions", "Potion machine"), T("honey", "Honey pot"), T("luckyegg", "Lucky egg machine"), T("shrine", "Shrine blessing") },
		picks = { P("brew", "Brew", { "Luck", "Coins", "Gems" }), P("shrine", "Blessing", { "Luck", "Golden", "Clicker" }) } },
	{ name = "Games",
		toggles = { T("fish", "Fishing"), T("bait", "Buy worms when out of bait", true), T("dig", "Digging"), T("treasure", "Treasure maps"), T("vault", "Pirate vault"),
			T("frozen", "Frozen chest"), T("sleigh", "Sleigh ride"), T("memory", "Memory match") },
		picks = { P("fish", "Fish at", { "Christmas", "Prehistoric", "Heaven" }) } },
	{ name = "Events",
		toggles = { T("breakables", "Break chests and crates"), T("frenzy", "Feeding frenzy"), T("flying", "Balloons, pigs and stampedes"), T("slam", "Chest slam") } },
}

local BY_HAND = { ["Enchant equipped pets"] = true, ["Use godly hatches"] = true, ["Use boosts"] = true, ["Place totems"] = true }   -- these use things up
local function everything()                                       -- the button on the first tab
	for _, t in tabs do
		for _, x in t.toggles do if not BY_HAND[x[1]] then win:set(t.name, x[1], true) end end
	end
end
tabs[1].act = { "Turn everything on", "Turning on", "All on", everything }

win = UI.new({ tagId = "tap", tabs = tabs, onUnload = function()
	alive = false
	for _, c in links do c:Disconnect() end
end })
