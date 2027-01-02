-- 404: the window every script here uses. A copy of the 404.html design.
--
--   local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/Yoki-sa/404/main/ui.lua"))()
--   local win = UI.new({ tabs = { { name = "Farm",
--       toggles = { { "Auto farm", false, function(on) end } },                         -- label, start, callback
--       fields  = { { "Player", "", "Whose name", function(text) end } },               -- label, start, hint, callback
--       sliders = { { "Speed", 16, 200, 50, "%", function(v) end, step = 1 } },         -- label, min, max, start, unit, callback
--       picks   = { { "Target", { "Nearest", "Weakest" }, 1, function(choice, i) end } }, -- label, options, start, callback
--       act     = { "Sell all", "Selling", "Sold", function() end },                    -- label, while running, when done, callback
--   } }, onUnload = function() end })
--   win:get("Farm", "Speed")   win:set("Farm", "Speed", 80)   win:toggle()   win:unload()   win.alive
--
-- A tab can also be drawn by the script: { name = "Log", page = function(draw) end }, see "pages" below. A script with
-- a slot ({ slot = "Cobalt" }) gets a window next to the others instead of taking the last one's place; Right Shift then
-- goes through the windows one by one.
--
-- Right Shift opens and closes it, the strip along the top drags it, the X unloads the script.
-- Lengths are in the design's rem; one rem is 16 px at 1440x810 and P px on this screen.

local REPO = "https://raw.githubusercontent.com/Yoki-sa/404/main/"
local DIR = "404/ui-1"           -- in the executor's workspace; raise the number whenever a file in assets/ changes
local SIZE = 0.8                 -- how much of the screen the window takes
local KEY = Enum.KeyCode.RightShift

local CoreGui, UIS, RunService = game:GetService("CoreGui"), game:GetService("UserInputService"), game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local floor, exp, max, min, abs, sqrt, clamp = math.floor, math.exp, math.max, math.min, math.abs, math.sqrt, math.clamp
local env = getgenv and getgenv() or _G
local function round(x) return floor(x + 0.5) end
local function smooth(a, b, x) local t = clamp((x - a) / (b - a), 0, 1) return t * t * (3 - 2 * t) end
local function grey(v) return Color3.fromRGB(v, v, v) end
local WHITE, DIM, HINT, BASE = grey(255), grey(150), grey(122), grey(77)

-- a CSS cubic-bezier
local function bezier(x1, y1, x2, y2)
	local function at(a, b, t) return ((1 - 3 * b + 3 * a) * t + (3 * b - 6 * a)) * t * t + 3 * a * t end
	return function(x)
		if x <= 0 then return 0 elseif x >= 1 then return 1 end
		local lo, hi, t = 0, 1, x
		for _ = 1, 18 do
			if at(x1, x2, t) < x then lo = t else hi = t end
			t = (lo + hi) / 2
		end
		return at(y1, y2, t)
	end
end
local GLIDE, EASE = bezier(0.76, 0, 0.18, 1), bezier(0.25, 0.1, 0.25, 1)
local function linear(x) return x end

------------------------------------------------------------------------------------------ files
-- pictures and fonts come from the repo once and stay in the executor's workspace

local loaded, signalAssets
local function fetch(names, staged)
	assert(writefile and getcustomasset and isfile, "[404] this executor has no writefile / getcustomasset / isfile")
	local acc = ""
	for part in string.gmatch(DIR, "[^/]+") do
		acc = acc == "" and part or acc .. "/" .. part
		if not isfolder(acc) then makefolder(acc) end
	end
	local left, bad, completed = 0, nil, 0
	for _, n in names do
		if not isfile(DIR .. "/" .. n) then
			left += 1
			task.spawn(function()
				local ok, body = pcall(game.HttpGet, game, REPO .. "assets/" .. n)
				local head = ok and string.sub(body, 1, 4)
				if ok and (string.find(n, "png") and head == "\137PNG" or string.find(n, "ttf") and head == "\0\1\0\0" or string.find(n, "json") and string.sub(head, 1, 1) == "{") then
					writefile(DIR .. "/" .. n, body)
				else
					bad = n
				end
				left -= 1
				completed += 1
				if staged then staged.progress = .12 + .18*completed/#names end
			end)
		else
			completed += 1
		end
	end
	local since = os.clock()
	while left > 0 and os.clock() - since < 30 do task.wait() end
	if bad or left > 0 then error("[404] couldn't download " .. (bad or "the window's files") .. ", run the script again", 0) end
	if staged then staged.progress = .30 end
end

local function font(name, file)
	local path = DIR .. "/" .. file .. ".json"
	writefile(path, HttpService:JSONEncode({ name = name, faces = { { name = "Regular", weight = 400, style = "normal", assetId = getcustomasset(DIR .. "/" .. file .. ".ttf") } } }))
	return Font.new(getcustomasset(path), Enum.FontWeight.Regular)
end

local function files(staged)
	if loaded then return loaded end
	local names = { "data.json", "sans.ttf", "num.ttf", "fog.png", "dots.png", "title.png", "cursor.png" }
	for c = 3, 12 do names[#names + 1] = "mask_" .. c .. ".png" end
	fetch(names, staged)

	-- Register files in small batches. Only the current dot size needs a mask.
	local function pause()
		if staged then
			staged.progress = math.min(.43, staged.progress + .013)
			RunService.Heartbeat:Wait()
		end
	end
	pause()
	local d = signalAssets and signalAssets.data or HttpService:JSONDecode(readfile(DIR .. "/data.json"))
	local out = { asc = d.asc, adv = {}, nadv = {}, tadv = d.tadv, slopes = d.slopes, lo = d.lo, hi = d.hi, levels = d.levels, dots = {}, glyphs = {}, big = {}, img = {} }
	for k, v in d.adv do out.adv[tonumber(k)] = v; out.nadv[tonumber(k)] = v end
	for k, v in d.nadv do out.nadv[tonumber(k)] = v end
	for k, v in d.dots do out.dots[k] = Vector2.new(v[1], v[2]) end
	-- a glyph's picture as a flat list: x, y, how full
	local function points(g)
		local t, w = {}, g[3]
		for i = 1, #g[5] do
			local v = tonumber(string.sub(g[5], i, i), 16)
			if v > 0 then
				local n = #t
				t[n + 1], t[n + 2], t[n + 3] = g[1] + (i - 1) % w + 0.5, g[2] + floor((i - 1) / w) + 0.5, v / 15
			end
		end
		return t
	end
	out.points = function(set, k)                       -- unpacked when first needed
		local g = out[set][k]
		if not g then
			local raw = (set == "big" and d.big or d.glyphs)[tostring(k)]
			g = raw and points(raw) or {}
			out[set][k] = g
		end
		return g
	end
	out.mw, out.mh, out.map = d.map[1], d.map[2], table.create(#d.map[3])
	for i = 1, #d.map[3] do
		if i % 8192 == 0 then pause() end
		local b = string.byte(d.map[3], i)
		out.map[i] = (b > 92 and b - 36 or b - 35) / 90
	end
	for _, n in names do
		local key = string.match(n, "^(.*)%.png$")
		if key and not key:match("^mask_") then
			pause()
			out.img[key] = key == "dots" and signalAssets and signalAssets.image or getcustomasset(DIR .. "/" .. n)
		end
	end
	function out.mask(c)
		local key = "mask_" .. c
		if not out.img[key] then out.img[key] = getcustomasset(DIR .. "/" .. key .. ".png") end
		return out.img[key]
	end
	pause()
	out.sans = signalAssets and signalAssets.sans or font("Four Sans","sans")
	pause()
	out.num = font("Four Num","num")
	loaded = out
	return out
end

------------------------------------------------------------------------------------------ window

local UI = {}

-- A sparse moving edge on the same atlas as the controls. The owner passes
-- the same layer from Signal to Home, including its clock and pointer lag.
function UI.vignette(parent, atlas, rect)
	local edge = Instance.new("Frame")
	edge.Name = "LowerVignette"
	edge.BackgroundTransparency = 1
	edge.AnchorPoint = Vector2.new(0,1)
	edge.Position = UDim2.fromScale(0,1)
	edge.Size = UDim2.fromScale(1,.205)
	edge.ClipsDescendants = true
	edge.ZIndex = 3
	edge.Parent = parent
	local dots, rng = {}, Random.new(404)
	for i=1,320 do
		local u, v = rng:NextNumber(), 1-rng:NextNumber()^2
		local p = Instance.new("ImageLabel")
		p.Image, p.ImageRectOffset, p.ImageRectSize = atlas, rect, Vector2.new(4,4)
		p.ResampleMode = Enum.ResamplerMode.Pixelated
		p.BackgroundTransparency, p.ImageTransparency = 1, 1
		p.AnchorPoint, p.Size, p.ZIndex = Vector2.new(.5,.5), UDim2.fromOffset(4,4), 3
		p.Parent = edge
		dots[i]={p,u,v,rng:NextNumber(0,6.28),(.08+.24*v)*smooth(0,.79,v)}
	end
	local time,acc,px,py,power = 0,0,0,0,0
	local conn = RunService.RenderStepped:Connect(function(dt)
		acc += dt
		if acc<1/30 then return end
		local step = min(.1,acc)
		acc = 0
		if not edge.Visible or not edge.Parent or not edge.Parent.Visible then return end
		local box=edge.Parent.Parent
		if box and box:IsA("Frame") and not box.Visible then return end
		local pos, sz = edge.AbsolutePosition, edge.AbsoluteSize
		if sz.X<2 or sz.Y<2 then return end
		time += step
		local m = UIS:GetMouseLocation()
		local x,y = m.X-pos.X,m.Y-pos.Y
		local near = x>=0 and x<sz.X and y>-sz.Y*.4 and y<sz.Y
		local a = 1-exp(-step*9)
		if power<.01 then px,py=x,y end
		px,py,power = px+(x-px)*a,py+(y-py)*a,power+((near and 1 or 0)-power)*a
		local k = clamp(sz.X/1440,.55,1.65)
		for _,d in dots do
			local phase = d[4]+time*.47
			local dx,dy = d[2]*sz.X-px,d[3]*sz.Y-py
			local push = power*max(0,1-(dx*dx+dy*dy)/(118*k)^2)^2
			local wave = math.sin(time*.66+d[2]*17+d[3]*3)
			d[1].Position = UDim2.new(d[2],k*5*math.sin(phase)+dx*.16*push,d[3],k*(3*wave+2*math.cos(phase))+dy*.16*push)
			d[1].ImageTransparency = 1-d[5]*(.8+.2*wave)*(1-.48*push)
		end
	end)
	edge.Destroying:Connect(function() conn:Disconnect() end)
	return edge
end

-- The same values drive the real title and the outgoing dot opacity.
function UI.resolveTitle(t, values)
	for i=1,3 do
		local delay=(i-1)*.085
		values[i]=smooth(delay, .83+delay, t)
	end
end

function UI.signalAssets()
	if not signalAssets then
		fetch({"data.json", "dots.png", "sans.ttf"})
		signalAssets = { data = HttpService:JSONDecode(readfile(DIR .. "/data.json")), image = getcustomasset(DIR .. "/dots.png"), sans=font("Four Sans","sans") }
	end
	return signalAssets
end

function UI.geometry(vp, part)
	local k = min(vp.X * part / 1440, vp.Y * part / 810)
	return k, round(1440*k), round(810*k), clamp(round(4.5*k), 3, 12)
end

function UI.new(def)
	local tagId = def.tagId or def.slot or ("game_" .. tostring(game.PlaceId))
	local slot = "Window404" .. (def.slot or "")
	if env[slot] then pcall(env[slot].unload, env[slot], true) end
	local A = files(def.signalIntro)
	if def.signalIntro then def.signalIntro.progress = .44 end
	local win = { alive = true, open = true }
	env[slot] = win
	local all = env.Windows404 or {}
	env.Windows404 = all
	for _, w in all do w:toggle(false) end                         -- one open at a time
	all[#all + 1] = win

	local conns, open, at, mode = {}, true, "Home", "gate"        -- mode: gate, home or section
	local function on(signal, f) local c = signal:Connect(f); conns[#conns + 1] = c; return c end
	local function new(class, props, parent)
		local o = Instance.new(class)
		if class ~= "ScreenGui" then o.BorderSizePixel = 0 end
		for k, v in props do o[k] = v end
		o.Parent = parent
		return o
	end
	local function call(f, ...)
		if f then
			local args = table.pack(...)
			task.spawn(function()
				local ok, e = pcall(f, table.unpack(args, 1, args.n))
				if not ok then warn("[404] " .. tostring(e)) end
			end)
		end
	end

	local gui = new("ScreenGui", { Name = "404", Enabled = not (def.signalIntro and def.signalIntro.preparing), ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 1000 }, CoreGui)
	-- the whole window fades through this; it's only inside while it does
	local fader = new("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, GroupTransparency = 1 }, gui)
	local box = new("Frame", { BackgroundColor3 = grey(0), ClipsDescendants = true }, def.signalIntro and gui or fader)
	local function layer(z) return new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = z }, box) end
	local hits = {}                                               -- every button, for the mouse pointer
	local function hit(parent, z)
		local b = new("TextButton", { Text = "", BackgroundTransparency = 1, AutoButtonColor = false, ZIndex = z or 1 }, parent)
		hits[#hits + 1] = b
		return b
	end
	local shield = hit(box, 1)                                    -- keeps clicks out of the game, and frees a locked mouse
	shield.Size, shield.Modal = UDim2.fromScale(1, 1), true
	local fogL, gateL, panelL, topL, dotL, overL = layer(2), layer(4), layer(5), layer(6), layer(7), layer(8)
	local edgeArt = def.signalIntro and def.signalIntro.edgeArt or UI.vignette(fogL,A.img.dots,A.dots.c4)
	function win:setVignette(visible) edgeArt.Visible = visible end
	local homeArt = (def.homeArt or def.signalIntro) and new("ImageLabel", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false,
		Image = def.homeArt or "", ZIndex = 4,
	}, fogL)
	local grab = hit(box, 3)
	hits = {}

	-- screen: k is the design's scale, W x H the window in px, C one dot of the grid
	local k, P, W, H, C, full, part, pos, px, py = 1, 16, 1440, 810, 4, false, SIZE, nil, 0, 0
	local function viewport() return workspace.CurrentCamera.ViewportSize end
	local function mouse() local m = UIS:GetMouseLocation() return m.X - px, m.Y - py end

	-- running animations by name, each stepped once a frame
	local anims = {}
	local function anim(key, dur, curve, step, done) anims[key] = { 0, dur, curve, step, done } end
	local function later(key, t, f) anims[key] = { 0, t, linear, nil, f } end

	------------------------------------------------------------------------------ text
	local function measure(s, num)
		local w, adv = 0, num and A.nadv or A.adv
		for _, c in utf8.codes(s) do w += adv[c] or 0.6 end
		return w * 15 * k
	end
	-- every text is 15 px on a 19.5 px line; y is the top of that line
	local function lineY(y) return round(round(y + 15.075 * k) - A.asc * 15 * k) end
	local function text(parent, s, x, y, color, num)
		return new("TextLabel", { Text = s, FontFace = num and A.num or A.sans, TextSize = 15 * k, TextColor3 = color, BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(round(x), lineY(y)), Size = UDim2.fromOffset(floor(measure(s, num)) + 4, round(19.5 * k)) }, parent)
	end
	local function rule(parent, x, y, w, color)
		return new("Frame", { BackgroundColor3 = color, Position = UDim2.fromOffset(round(x), round(y)), Size = UDim2.fromOffset(round(w), 1) }, parent)
	end
	local function place(o, x, y, w, h) o.Position, o.Size = UDim2.fromOffset(round(x), round(y)), UDim2.fromOffset(round(w), round(h)) end
	-- the line under a link turns into dots while the mouse is on it
	local function link(button, line)
		local w = line.Size.X.Offset
		local dotted = new("ImageLabel", { Image = A.img.dots, ImageColor3 = line.BackgroundColor3, BackgroundTransparency = 1, ResampleMode = Enum.ResamplerMode.Pixelated, ImageRectOffset = Vector2.new(0, 510),
			ImageRectSize = Vector2.new(min(w, 512), 1), Size = UDim2.fromScale(1, 1), Visible = false }, line)
		local function over(v) dotted.Visible, line.BackgroundTransparency = v, v and 1 or 0 end
		button.MouseEnter:Connect(function() over(true) end)
		button.MouseLeave:Connect(function() over(false) end)
		return function(width) line.Size = UDim2.fromOffset(round(width), 1); dotted.ImageRectSize = Vector2.new(min(round(width), 512), 1) end
	end

	------------------------------------------------------------------------------ dots
	-- controls and reveals are drawn with these; they're reused, never destroyed
	local spare, spareF = {}, {}
	local function takeDot(parent)
		local d = table.remove(spare)
		if not d then d = new("ImageLabel", { Image = A.img.dots, BackgroundTransparency = 1, ResampleMode = Enum.ResamplerMode.Pixelated, Visible = false }) end
		if d.Parent ~= parent then d.Parent = parent end
		return d
	end
	local function dropDot(d) d.Visible = false; d.ImageTransparency = 0; spare[#spare + 1] = d end
	-- a small canvas of dots on the same grid as the background: shade(x, y, threshold) gives 0..1
	local BAYER = { 0,32,8,40,2,34,10,42,48,16,56,24,50,18,58,26,12,44,4,36,14,46,6,38,60,28,52,20,62,30,54,22,3,35,11,43,1,33,9,41,51,19,59,27,49,17,57,25,15,47,7,39,13,45,5,37,63,31,55,23,61,29,53,21 }
	local function canvas(parent, x, y, cols, rows, shade)
		x, y = round(x), round(y)
		local cv = { x = x, y = y, cols = cols, rows = rows, dots = {}, val = {}, v = 0, to = 0 }
		for i = 1, cols * rows do
			local d = takeDot(parent)
			d.ImageRectOffset, d.ImageRectSize, d.Size = A.dots["c" .. C], Vector2.new(C, C), UDim2.fromOffset(C, C)
			d.Position = UDim2.fromOffset(x + (i - 1) % cols * C, y + floor((i - 1) / cols) * C)
			cv.dots[i], cv.val[i] = d, -1
		end
		function cv.draw()
			local i = 0
			for r = 0, rows - 1 do
				for c = 0, cols - 1 do
					i += 1
					local v = shade(cv, c, r, (BAYER[r % 8 * 8 + c % 8 + 1] + 0.5) / 64)
					v = v > 0 and round(v * 255) or 0
					if v ~= cv.val[i] then
						cv.val[i] = v
						cv.dots[i].ImageColor3 = grey(v)
						cv.dots[i].Visible = v > 0 and not cv.off
					end
				end
			end
		end
		function cv.show(v) cv.off = not v; for i, d in cv.dots do d.Visible = v and cv.val[i] > 0 end end
		function cv.sweep(t)                                          -- shows the columns the reveal has reached; true when that's all
			cv.off = false
			cv.seen = cv.seen or {}
			local all = true
			for c = 0, cols - 1 do
				if not cv.seen[c] then
					if t >= cv.late(x + (c + 0.5) * C) then
						cv.seen[c] = true
						for i = c + 1, cols * rows, cols do cv.dots[i].Visible = cv.val[i] > 0 end
					else
						all = false
					end
				end
			end
			return all
		end
		function cv.fade(t) for _, d in cv.dots do d.ImageTransparency = t end end
		function cv.free() for _, d in cv.dots do if cv.nested then d.Parent = dotL end dropDot(d) end cv.dots = {} end
		return cv
	end
	-- moves a control's value to its new place the way the design does
	local function ease(cv, to)
		cv.to = to
		anims[cv] = { 0, math.huge, linear, function(_, dt)
			cv.v += (cv.to - cv.v) * (1 - exp(-dt / 0.085))
			if abs(cv.to - cv.v) < 0.002 then cv.v = cv.to; anims[cv] = nil end
			cv.draw()
		end }
	end

	------------------------------------------------------------------------------ fog
	-- The design's shader draws a dot where density beats an 8x8 threshold pattern. Here the density is worked out
	-- at the corners of 8x8-dot tiles, and each tile shows the ready-made picture with that level and slope.
	local fog = { T = 0, live = 0, open = 0, home = 0, shift = 0, ptr = { 0, 0, 0 }, ptrTo = { 0, 0, 0 }, rips = {}, ri = 0 }
	local goal = { live = 0, open = 0, home = 0, shift = 0 }
	local run, org = nil, { 0, 0 }                                -- the reveal in progress and where it started
	do
		local hash, f4 = table.create(4096), buffer.create(4)
		local function f32(x) buffer.writef32(f4, 0, x) return buffer.readf32(f4, 0) end      -- the design's noise leans on 32-bit rounding
		for y = 0, 63 do
			if def.signalIntro and y>0 and y%16==0 then RunService.Heartbeat:Wait() end
			for x = 0, 63 do
				local a, b = f32((x < 32 and x or x - 64) * f32(123.34)), f32((y < 32 and y or y - 64) * f32(456.21))
				a, b = f32(a - floor(a)), f32(b - floor(b))
				local d = f32(f32(a * f32(a + f32(45.32))) + f32(b * f32(b + f32(45.32))))
				a = f32(f32(a + d) * f32(b + d))
				hash[y * 64 + x + 1] = a - floor(a)
			end
		end
		local function noise(x, y)
			local ix, iy = floor(x), floor(y)
			local fx, fy = x - ix, y - iy
			fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
			local x0, x1, y0, y1 = ix % 64 + 1, (ix + 1) % 64 + 1, iy % 64 * 64, (iy + 1) % 64 * 64
			local a, c = hash[y0 + x0], hash[y1 + x0]
			a += (hash[y0 + x1] - a) * fx
			return a + (c + (hash[y1 + x1] - c) * fx - a) * fy
		end
		local function fbm(x, y) return noise(x, y) * 0.55 + noise(x * 2.1 + 7, y * 2.1 + 7) * 0.3 + noise(x * 4.3 + 3, y * 4.3 + 3) * 0.15 end
		local map, mw, mh = A.map, A.mw, A.mh
		local function mirror(i, n) i = i % (2 * n) return i < n and i or 2 * n - 1 - i end
		local function sample(u, v)
			u, v = u * mw - 0.5, v * mh - 0.5
			local x, y = floor(u), floor(v)
			local fx, fy = u - x, v - y
			local x0, x1, y0, y1 = mirror(x, mw) + 1, mirror(x + 1, mw) + 1, mirror(y, mh) * mw, mirror(y + 1, mh) * mw
			local a, c = map[y0 + x0], map[y1 + x0]
			a += (map[y0 + x1] - a) * fx
			return a + (c + (map[y1 + x1] - c) * fx - a) * fy
		end
		local function edge(x, y, bx, by)                           -- distance to a box around the middle
			local a, b = abs(x) - bx, abs(y) - by
			return sqrt(max(a, 0) ^ 2 + max(b, 0) ^ 2) + min(max(a, b), 0)
		end

		local tiles, holder, mask = {}, new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, fogL), new("ImageLabel", { BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Tile, ResampleMode = Enum.ResamplerMode.Pixelated, ZIndex = 2 }, fogL)
		local cols, rows, n, slice, odd = 0, 0, 0, 0, false
		local X, Y, QX, QY, MX, MY, HF, SC, MK, WX, WY, WD, D = {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}
		local NS, LV, LO, STEP = #A.slopes, A.levels, A.lo, (A.hi - A.lo) / (A.levels - 1)
		local steep = A.slopes[NS]
		local near, rects = {}, {}                                  -- nearest slope for a slope in hundredths, and tile pictures
		for i = 0, round(steep * 200) do
			local g, b = i / 100 - steep, 1
			for j, s in A.slopes do if abs(s - g) < abs(A.slopes[b] - g) then b = j end end
			near[i] = b
		end

		local function drift(a, b)                                  -- the slow part: how far the fog is blown at each corner
			local T = fog.T
			for i = a, b do
				local x, y = QX[i], QY[i]
				WX[i] = fbm(x * 2.6 + T * 0.035, y * 2.6 + 3) - 0.5
				WY[i] = fbm(x * 2.6 + 9, y * 2.6 - T * 0.03) - 0.5
				WD[i] = fbm(x * 4.5 - T * 0.05, y * 4.5 + T * 0.02) - 0.5
			end
		end
		local warming = def.signalIntro ~= nil
		function fog.size()
			local S = 8 * C
			cols, rows = math.ceil(W / S), math.ceil(H / S)
			n = (cols + 1) * (rows + 1)
			local asp, i = W / H, 0
			for r = 0, rows do
				for c = 0, cols do
					i += 1
					local x, y = c * S, r * S
					local u, v, qx, qy = x / W, y / H, (x - W / 2) / W, (y - H / 2) / W
					X[i], Y[i], QX[i], QY[i] = x, y, qx, qy
					if asp > 1.6 then MX[i], MY[i] = u, (v - 0.5) * 1.6 / asp + 0.5 else MX[i], MY[i] = (u - 0.5) * asp / 1.6 + 0.5, v end
					HF[i] = smooth(-0.02, 0.13, edge(qx, qy - 0.012, 0.17, 0.075))
					SC[i] = smooth(0, 0.17, edge(qx, qy - 0.01, 0.315, 0.5 / asp))
					local a, b = (x - W) / W + 0.036, (y / W - 0.025) * 1.25
					MK[i] = smooth(0.028, 0.12, sqrt(a * a + b * b))
				end
			end
			if warming then
				for first = 1, n, 160 do
					drift(first, min(first + 159, n))
					def.signalIntro.progress = .48 + .10*min(first+159,n)/n
					RunService.Heartbeat:Wait()
				end
			else
				drift(1, n)
			end
			local batch, since = 0, os.clock()
			for j = 1, max(#tiles, cols * rows) do
				if warming then
					if batch >= 64 or (batch%8 == 0 and os.clock()-since >= .0015) then
						def.signalIntro.progress = .58 + .20*(j-1)/(cols*rows)
						RunService.Heartbeat:Wait()
						batch, since = 0, os.clock()
					end
					batch += 1
				end
				local t = tiles[j]
				if j > cols * rows then t[1].Visible, t[2] = false, false; continue end
				if not t then
					t = { new("ImageLabel", { Image = A.img.fog, BackgroundTransparency = 1, ResampleMode = Enum.ResamplerMode.Pixelated, ImageRectSize = Vector2.new(8, 8), Visible = false }, holder), false }
					tiles[j] = t
				end
				t[1].Position, t[1].Size = UDim2.fromOffset((j - 1) % cols * S, floor((j - 1) / cols) * S), UDim2.fromOffset(S, S)
			end
			local side = floor(1024 / S) * S
			mask.Image, mask.TileSize = A.mask(C), UDim2.fromOffset(side, side)
			mask.Size = UDim2.fromOffset(math.ceil(W / side) * side, math.ceil(H / side) * side)
			odd = false
			if warming then
				-- Populate the first texture offsets while Signal is still opaque.
				fog.step(0, true)
				warming = false
			end
		end
		function fog.ripple(x, y)
			fog.ri = fog.ri % 4 + 1
			fog.rips[fog.ri] = { x, y, 0.001 }
		end
		function fog.step(dt, initial)
			fog.T += dt
			for key, to in goal do fog[key] += (to - fog[key]) * (1 - exp(-dt * (key == "live" and 0.9 or 2.6))) end
			local ptr, ptrTo = fog.ptr, fog.ptrTo
			for i = 1, 3 do ptr[i] += (ptrTo[i] - ptr[i]) * (1 - exp(-dt * 7)) end
			for _, r in fog.rips do r[3] += dt end
			if fog.live > 0.001 then                                -- a sixth of the corners each frame
				local part = math.ceil(n / 6)
				drift(slice * part + 1, min(n, (slice + 1) * part))
				slice = (slice + 1) % 6
			end
			odd = not odd
			local flood = run and run.flood and run.t < run.delay + 1.1 + run.spread * 1.2 and run
			if not odd and not flood then return end                -- 30 times a second is plenty for the rest

			local live, home, opened, shift = fog.live * 0.34, fog.home, fog.open, fog.shift
			-- Draw Signal in the same density field as Home, before the tile lookup.
			local signal = def.signalIntro
			local ink = signal and signal.ink or 0
			local wave = signal and signal.wave or 0
			local band = signal and signal.band or 0
			local lift = signal and signal.lift or 0
			local ax, ay, az = ptr[1], ptr[2], ptr[3] * 0.42
			local vignette = edgeArt.Visible
			local rips = {}
			for _, r in fog.rips do if r[3] < 1.6 then rips[#rips + 1] = r end end
			for i = 1, n do
				local d = sample(MX[i] + WX[i] * live + shift, MY[i] + WY[i] * live) + WD[i] * live
				local carve = 1 + (HF[i] - 1) * home
				carve = (carve + (SC[i] - carve) * opened) * (1 + (MK[i] - 1) * home)
				d *= carve
				if ink > 0 then
					local x, y = QX[i], QY[i]+lift
					local f = WD[i]*.047 + WX[i]*.018
					local radius = sqrt(x*x + 2.55*y*y) + f
					local rim = max(0,1-abs(radius-wave)/.052)
					local echo = max(0,1-abs(radius-wave+.092)/.033)
					local sweep = max(0,1-abs(x+.31*y+f-band)/.072)
					local clear = smooth(.004,.078,edge(x,y,.163,.072))
					local grain = .44+.56*clamp(d+WD[i]+.3,0,1)
					local field = (.74*d + grain*(.77*rim*rim+.32*echo*echo+.48*sweep*sweep))*clear
					d += (field-d)*ink
				end
				if vignette and Y[i] > .77*H then
					local fall = smooth(.77,1,Y[i]/H)
					local drift = .5+.5*math.sin(QX[i]*22+fog.T*.42+WD[i]*5)
					d += fall*(.095+.12*drift-.62*d)
				end
				if az > 0.002 then
					local a, b = (X[i] - ax) / W, (Y[i] - ay) / W
					local e = (a * a + b * b) / 0.0032
					if e < 8 then d -= az * exp(-e) * carve end
				end
				for _, r in rips do
					local e = sqrt((X[i] - r[1]) ^ 2 + (Y[i] - r[2]) ^ 2) / W - r[3] * 0.55
					e = e * e / 0.0012
					if e < 8 then d += 0.3 * (1 - r[3] / 1.6) * exp(-e) end
				end
				if flood then
					local t = flood.t - flood.spread * sqrt((X[i] - org[1]) ^ 2 + (Y[i] - org[2]) ^ 2) / W
					local f = smooth(0, 0.5, t) * (1 - smooth(flood.delay, flood.delay + 1.1, t))
					d += (1.2 - d) * f
				end
				D[i] = d
			end
			local j, w1 = 0, cols + 1
			for r = 0, rows - 1 do
				if initial and r > 0 and r % 3 == 0 then
					def.signalIntro.progress = .78 + .10*r/rows
					RunService.Heartbeat:Wait()
				end
				local i = r * w1
				for _ = 1, cols do
					i += 1; j += 1
					local a, b, c, e = D[i], D[i + 1], D[i + w1], D[i + w1 + 1]
					local id = 0
					if max(a, b, c, e) > 0.01 then
						local gx = near[clamp(floor(((b + e - a - c) * 0.5 + steep) * 100 + 0.5), 0, #near)]
						local gy = near[clamp(floor(((c + e - a - b) * 0.5 + steep) * 100 + 0.5), 0, #near)]
						id = clamp(floor(((a + b + c + e) * 0.25 - LO) / STEP + 0.5), 0, LV - 1) * NS * NS + (gy - 1) * NS + gx
					end
					local t = tiles[j]
					if t[2] ~= id then
						if id == 0 then
							t[1].Visible = false
						else
							local rect = rects[id]
							if not rect then rect = Vector2.new((id - 1) % 128 * 8, floor((id - 1) / 128) * 8); rects[id] = rect end
							t[1].ImageRectOffset = rect
							if t[2] == 0 or not t[2] then t[1].Visible = true end
						end
						t[2] = id
					end
				end
			end
		end
	end

	------------------------------------------------------------------------------ reveal
	-- A page appears from coarse dots to finished type, spreading from the click. `parts` say what's on the page:
	-- { t = text, x, y, num } a line of text, { r = true, x, y, w } a rule, { cv = canvas }, { big = size, x, y } the 404;
	-- each has show(visible). Eight stages, each a finer grid; the last one is the page itself.
	local CELLS, GAIN = { 20, 14, 9, 6.5, 4.5, 3, 2 }, 4.2
	local bayer                                                       -- the shader's threshold pattern (not laid out like BAYER)
	do
		local function b2(x, y) return (floor(x) / 2 + floor(y) ^ 2 * 0.75) % 1 end
		local th = {}
		for y = 0, 7 do for x = 0, 7 do th[y * 8 + x] = (b2(x / 4, y / 4) * 0.25 + b2(x / 2, y / 2)) * 0.25 + b2(x, y) + 0.0078 end end
		bayer = function(x, y) return th[y % 8 * 8 + x % 8] end
	end
	local function ink(parts)                                         -- the page as weighted points
		local SX, SY, SW, m = {}, {}, {}, 0
		local function add(x, y, w) m += 1; SX[m], SY[m], SW[m] = x, y, w end
		local letters = 0
		for _, p in parts do if p.t then letters += min(#p.t, 200) end end
		local thin = max(1, math.ceil(letters / 450))                 -- a page full of text gets by with fewer points a letter
		for _, p in parts do
			if p.t then
				local x, y, lum = p.x, round(p.y + 15.075 * k), (p.lum or 1) * k * k * thin
				local adv = p.num and A.nadv or A.adv
				for _, c in utf8.codes(p.t) do
					if p.max and x > p.max then break end
					local g = A.points("glyphs", c)
					for i = 1, #g, 3 * thin do add(x + g[i] * k, y + g[i + 1] * k, g[i + 2] * lum) end
					x += p.mono or (adv[c] or 0.6) * 15 * k
				end
			elseif p.big then
				local s, x, y = p.big / 96, p.x, p.y + A.asc * p.big
				for _, ch in { "4", "0", "4" } do
					local g = A.points("big", ch)
					for i = 1, #g, 3 do
						local gx, gy, w = x + g[i] * s, y + g[i + 1] * s, g[i + 2] * s * s / 4
						local q = s / 4
						add(gx - q, gy - q, w); add(gx + q, gy - q, w); add(gx - q, gy + q, w); add(gx + q, gy + q, w)
					end
					x += (A.tadv[1] - 0.03) * p.big
				end
			elseif p.r then
				for x = 0, round(p.w) - 1 do add(p.x + x + 0.5, round(p.y) + 0.5, p.lum or 1) end
			elseif p.cv then
				local cv = p.cv
				for i = 1, cv.cols * cv.rows do
					if cv.val[i] > 0 then add((p.ox or 0) + cv.x + ((i - 1) % cv.cols + 0.5) * C, (p.oy or 0) + cv.y + (floor((i - 1) / cv.cols) + 0.5) * C, cv.val[i] / 255 * 3.14 * max(1, round(C * 0.24)) ^ 2) end
				end
			end
		end
		return SX, SY, SW, m
	end
	local function lateness(x, y) return run.spread * sqrt((x - org[1]) ^ 2 + (y - org[2]) ^ 2) / W end
	-- works out one stage: which dots it has, filed by the frame they're due
	local function prepare(i)
		local s = max(1, floor(CELLS[i] * k + 0.5))
		local st = { s = s, due = {}, from = run.delay + run.dur * (i - 1) / 8, last = 0, shown = {}, next = 0, gone = 0 }
		run.stages[i] = st
		if s < 2 then return end
		local fine = (i - 1) / 6
		local gain = (GAIN + (1.35 - GAIN) * fine) / (s * s)
		st.lum = round((0.62 + 0.34 * fine) * 255)
		local sum, SX, SY, SW = {}, run.sx, run.sy, run.sw
		for j = 1, run.m do
			-- shared out over the four nearest cells, like a blurred copy of the page read between its pixels
			local x, y, w = SX[j] / s - 0.5, SY[j] / s - 0.5, SW[j]
			local cx, cy = floor(x), floor(y)
			local key = cy * 8192 + cx
			local fx, fy = x - cx, (y - cy) * w
			local gy = w - fy
			sum[key] = (sum[key] or 0) + (1 - fx) * gy
			sum[key + 1] = (sum[key + 1] or 0) + fx * gy
			sum[key + 8192] = (sum[key + 8192] or 0) + (1 - fx) * fy
			sum[key + 8193] = (sum[key + 8193] or 0) + fx * fy
		end
		local lit = {}
		for key, v in sum do
			local cy, cx = floor(key / 8192), key % 8192
			if v * gain >= bayer(cx, cy) then lit[key] = true end
		end
		for key in lit do
			local cy, cx, len = floor(key / 8192), key % 8192, 1
			if i == 7 then                                             -- squares side by side become one bar
				if lit[key - 1] and cx % 6 ~= 0 then continue end
				while lit[key + len] and (cx + len) % 6 ~= 0 do len += 1 end
			end
			local f = floor(lateness((cx + len / 2) * s, (cy + 0.5) * s) * 60)
			local list = st.due[f]
			if not list then list = {}; st.due[f] = list end
			list[#list + 1] = { cx * s, cy * s, len * s }
			st.last = max(st.last, f)
		end
	end
	local function finish()                                           -- jump to the finished page
		if not run then return end
		local r = run
		run = nil
		for _, st in r.stages do
			for _, list in st.shown do for _, d in list do if st.bars then d.Visible = false; spareF[#spareF + 1] = d else dropDot(d) end end end
		end
		for _, p in r.parts do if not p.on then p.on = true; p.show(true) end end
		if r.done then r.done() end
	end
	local function play(parts, x, y, flood, spread, delay, dur, done)
		finish()
		org[1], org[2] = x, y
		run = { t = 0, parts = parts, flood = flood, spread = spread, delay = delay, dur = dur, done = done, stages = {}, stop = delay + dur + spread * 0.75 }
		run.sx, run.sy, run.sw, run.m = ink(parts)
		for _, p in parts do
			p.on = false; p.show(false)
			if p.cv then p.cv.seen, p.cv.late = nil, function(cx) return lateness(cx + (p.ox or 0), p.my) end end
			p.from = delay + dur * 7 / 8
			p.due = p.from + lateness(clamp(x, p.mx - p.w / 2, p.mx + p.w / 2), clamp(y, p.my - (p.h or 0) / 2, p.my + (p.h or 0) / 2))      -- as soon as its first bit is finished
		end
	end
	local function reveal(dt)
		if not run then return end
		run.t += dt
		local t = run.t
		if #run.stages < 7 then prepare(#run.stages + 1) end              -- one a frame; each is ready long before it's due
		for i, st in run.stages do
			if st.s < 2 then continue end
			local key = i == 6 and "h" or "s"
			st.bars = i == 7
			while st.next <= st.last and t >= st.from + st.next / 60 do
				local list, out = st.due[st.next], {}
				for j, c in list or {} do
					local d
					if st.bars then
						d = table.remove(spareF) or new("Frame", {}, dotL)
						d.BackgroundColor3 = grey(st.lum)
					else
						d = takeDot(dotL)
						d.ImageRectOffset, d.ImageRectSize, d.ImageColor3 = A.dots[key .. st.s] or A.dots.s54, Vector2.new(st.s, st.s), grey(st.lum)
						if i == 1 then d.ImageTransparency = 1 end
					end
					d.Position, d.Size, d.Visible = UDim2.fromOffset(c[1], c[2]), UDim2.fromOffset(c[3], st.s), true
					out[j] = d
				end
				st.shown[st.next] = out
				st.next += 1
			end
			while st.gone < st.next and t >= st.from + st.gone / 60 + run.dur / 8 do
				for _, d in st.shown[st.gone] do if st.bars then d.Visible = false; spareF[#spareF + 1] = d else dropDot(d) end end
				st.shown[st.gone] = nil
				st.gone += 1
			end
			if i == 1 then                                             -- the very first dots fade in
				for f, list in st.shown do
					local v = 1 - smooth(0, 0.06, (t - st.from - f / 60) / run.dur)
					for _, d in list do if d.ImageTransparency ~= v then d.ImageTransparency = v end end
				end
			end
		end
		for _, p in run.parts do
			if not p.on and t >= p.due then
				if p.cv then p.on = p.cv.sweep(t - p.from) else p.on = true; p.show(true) end
			end
		end
		if t > run.stop then finish() end
	end

	------------------------------------------------------------------------------ first screen, name, tabs, marks
	local TABS, state, byName = { "Home" }, {}, {}
	for _, t in def.tabs do TABS[#TABS + 1] = t.name; byName[t.name] = t end
	local go, build, fit

	local gate, title, tabs, marks = {}, { e = 0 }, { list = {} }, { list = {}, a = 0 }
	title.hit = hit(topL, 2)
	title.small = new("TextLabel", { Text = "404", FontFace = A.num, TextColor3 = WHITE, BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Visible = false }, topL)
	title.big = {}
	for i = 1, 3 do title.big[i] = new("ImageLabel", { Image = A.img.title, BackgroundTransparency = 1, ImageRectSize = Vector2.new(204, 232), Visible = false }, topL) end

	local function titleBox()                                         -- where the name is, home (e = 0) to section (e = 1)
		local e = title.e
		local size, gap = (192 + (15 - 192) * e) * k, -5.76 * (1 - e) * k
		local y = (H / 2 - 9.6 * P) * (1 - e) + 2.7 * P * e
		local w = 3 * (0.6 * size + gap)
		return (W - w) / 2, y, size, gap, w
	end
	local function drawTitle()
		local x, y, size, gap, w = titleBox()
		local on, small = title.on, size < 60 * k
		title.small.Visible = on and small
		if small then
			title.small.TextSize = size
			title.small.Position, title.small.Size = UDim2.fromOffset(round(x), round(y)), UDim2.fromOffset(round(w) + 6, round(size) + 2)
		end
		local weight, s = clamp(round(title.e * 9), 0, 9), size / 300
		for i, d in title.big do
			d.Visible = on and not small
			if not small then
				local cell = weight * 2 + (i == 2 and 1 or 0)
				d.ImageRectOffset = Vector2.new(cell % 5 * 204, floor(cell / 5) * 232)
				local left, top = x + (i - 1) * (0.6 * size + gap) - 4 * s, y + A.asc * size - 222 * s
				d.Position, d.Size = UDim2.fromOffset(round(left), round(top)), UDim2.fromOffset(round(204 * s), round(232 * s))
			end
		end
		place(title.hit, x, y, w, size)
		title.hit.Visible = on and not (run and run.first)
	end
	local function drawTabs()
		local y = (H / 2 + 4.2 * P) * (1 - title.e) + 4.6 * P * title.e
		tabs.y = y
		for _, t in tabs.list do
			t.label.Position = UDim2.fromOffset(round(t.x), lineY(y + 0.3 * P))
			place(t.hit, t.x, y, t.w, 29.1 * k)
		end
		local u = tabs.under
		u.Position, u.Size = UDim2.fromOffset(round(tabs.ux), round(y + 25.9 * k - 1)), UDim2.fromOffset(round(tabs.uw), 1)
	end
	local function glide(to)
		local from = title.e
		anim("glide", 1.1 * abs(to - from), GLIDE, function(v) title.e = from + (to - from) * v; drawTitle(); drawTabs() end)
	end
	local function fadeColor(label, to)
		if label.TextColor3 == to then anims[label] = nil return end
		local from = label.TextColor3
		anim(label, 0.4, EASE, function(v) label.TextColor3 = from:Lerp(to, v) end)
	end
	local function pickTab(quick)
		tabs.under.Visible = mode ~= "gate" and not (win.tags and at == "Tags")
		for _, t in tabs.list do
			local want = t.name == at and WHITE or DIM
			if quick then t.label.TextColor3 = want else fadeColor(t.label, want) end
			if t.name == at then
				if quick then
					tabs.ux, tabs.uw = t.x, t.w
				else
					local x, w = tabs.ux, tabs.uw
					anim("under", 0.7, GLIDE, function(v) tabs.ux, tabs.uw = x + (t.x - x) * v, w + (t.w - w) * v; drawTabs() end)
				end
			end
		end
	end
	local function showMarks(to)
		local from = marks.a
		anim("marks", 0.8, EASE, function(v) marks.a = from + (to - from) * v; for _, m in marks.list do m.cv.fade(1 - marks.a * m.o) end end)
	end

	local function homeParts()                                        -- the name and tabs as a page to reveal
		local x, y, size, gap = titleBox()
		local parts = {}
		-- one part per digit, so each is finished when the dots around it are; the ink comes with the first
		for i = 1, 3 do
			parts[i] = { x = x, y = y, big = i == 1 and size or nil, mx = x + (i - 0.5) * (0.6 * size + gap), w = 0.55 * size, my = y + size / 2, h = 0.7 * size, show = function(v) title.big[i].Visible = v end }
		end
		for _, t in tabs.list do
			parts[#parts + 1] = { t = t.name, x = t.x, y = tabs.y + 0.3 * P, lum = t.label.TextColor3.R, mx = t.x + t.w / 2, w = t.w, my = tabs.y + 14 * k, show = function(v) t.label.Visible = v; t.hit.Visible = v end }
		end
		parts[#parts + 1] = { r = true, x = tabs.ux, y = tabs.under.Position.Y.Offset, w = tabs.uw, mx = tabs.ux + tabs.uw / 2, my = tabs.y + 26 * k, show = function(v) tabs.under.Visible = v end }
		return parts
	end
	local function showHome(v)
		title.on = v
		for _, t in tabs.list do t.label.Visible, t.hit.Visible = v, v end
		tabs.under.Visible = v and not (win.tags and at == "Tags")
		drawTitle()
	end
	local function fadeGate(to)
		local from = gate.a or 0
		gate.hit.Visible = to == 1
		for _, o in gate.all do o.Visible = true end
		anim("gate", 0.45, EASE, function(v)
			gate.a = from + (to - from) * v
			gate.all[1].TextTransparency, gate.all[2].TextTransparency, gate.all[3].BackgroundTransparency = 1 - gate.a, 1 - gate.a, 1 - gate.a
		end, function() for _, o in gate.all do o.Visible = to == 1 end end)
	end
	function gate.enter(fromIntro, direct)
		if mode ~= "gate" then return end
		local x, y = mouse()
		mode, goal.live, goal.home = "home", 1, 1
		if fromIntro == true then
			gate.hit.Visible, gate.a = false, 0
			for _, o in gate.all do o.Visible = false end
			x, y = W / 2, H / 2
		else
			fadeGate(0)
		end
		showMarks(1)
		title.e, title.on = 0, true
		drawTitle(); drawTabs()
		if fromIntro == true and (def.signalIntro or direct) then
			showHome(true)
			return
		end
		play(homeParts(), x, y, fromIntro ~= true, fromIntro == true and 0 or 0.45, 1, fromIntro == true and 1.35 or 2.5, function() showHome(true) end)
		run.first = true
		title.hit.Visible = false
		for _, t in tabs.list do t.hit.Visible = false end
	end
	local function toGate()
		at, mode, goal.live, goal.home = "Home", "gate", 0, 0
		showHome(false); fadeGate(1); showMarks(0)
	end
	title.hit.MouseButton1Click:Connect(function()
		if mode == "gate" or run and run.first then return end
		if at == "Home" then toGate() else go("Home") end
	end)

	------------------------------------------------------------------------------ sections
	local panel = { parts = {}, free = {}, syncs = {}, boxes = {}, ready = false }
	local function fresh(s)
		local v = { t = {}, f = {}, s = {}, p = {} }
		for i, x in s.toggles or {} do v.t[i] = x[2] and true or false end
		for i, x in s.fields or {} do v.f[i] = x[2] or "" end
		for i, x in s.sliders or {} do v.s[i] = x[4] end
		for i, x in s.picks or {} do v.p[i] = x[3] or 1 end
		return v
	end
	for name, s in byName do state[name] = fresh(s) end
	local function shown(x, v)                                        -- a slider's number the way it's written
		local step = x.step or 1
		local s = step % 1 == 0 and tostring(round(v)) or string.format("%." .. #string.match(tostring(step), "%.?(%d*)$") .. "f", v)
		return s .. (x[5] or "")
	end

	local D = {}                                                      -- what a page draws with, see below
	local function clear()
		if D.leave then call(D.leave) end
		D.step, D.leave, panel.root, panel.over = nil, nil, nil, nil
		for _, cv in panel.free do anims[cv] = nil; cv.free() end
		for key in anims do if typeof(key) == "Instance" and key:IsDescendantOf(panelL) then anims[key] = nil end end
		for _, o in panelL:GetChildren() do if o:IsA("ImageLabel") == false then o:Destroy() end end
		panel.parts, panel.free, panel.syncs, panel.boxes, panel.act, panel.ready, panel.faded = {}, {}, {}, {}, nil, false, 0
	end
	local function drawSwitch(cv, x, _, th)
		local p = cv.v * 6
		local left = round(p + (th - 0.5) * 1.4 * math.sin(cv.v * 3.14))
		if x >= left and x < left + 5 then return 0.55 + 0.45 * cv.v end
		return x < p and th < cv.v * 0.55 and 0.55 or 0.2
	end
	local function drawSlider(cv, x, y, th)
		local e = cv.v * (cv.cols - 1)
		if x == round(e) then return 1 end
		if x < e then return th < 0.16 + 0.8 * (x / max(1, e)) ^ 1.3 and 0.62 or 0.14 end
		return (y == 1 or y == 2) and 0.14 or 0
	end

	-- Pages: `page(draw)` fills draw.root (the size of the window) with the functions below; positions are px from the parent's
	-- corner, draw.k px make one design px. What's drawn while page() runs appears with the reveal. draw.step(dt) then runs every
	-- frame, draw.leave() before the page goes. draw.over is a layer above everything, for menus and the like.
	local where = setmetatable({}, { __mode = "k" })                  -- a page's frames: where they are in the window
	local MONO = Font.fromEnum(Enum.Font.RobotoMono)
	D.WHITE, D.DIM, D.HINT, D.BASE, D.grey, D.over, D.sans, D.numbers, D.mono = WHITE, DIM, HINT, BASE, grey, overL, A.sans, A.num, MONO
	D.fade, D.anim, D.mouse, D.glide = fadeColor, anim, mouse, GLIDE
	local function plain(s) return utf8.len(s) and s or (string.gsub(s, "[\128-\255]", "?")) end
	function D.measure(s, num) return measure(plain(s), num) end
	local function track(parent, p, x, y, w, h)
		local o = where[parent]
		if not (o and panel.building) then return end
		x += o.x; y += o.y
		local c = o.clip
		if c and (x < c[1] - 1 or y < c[2] - 1 or x > c[3] or y + h > c[4] + 1) then p.t, p.r, p.cv = nil, nil, nil end      -- cut off: only shown when it's time
		p.x, p.y, p.w, p.h, p.mx, p.my = x, y, w, h, x + w / 2, y + h / 2
		p.max = c and min(c[3], x + w) or x + w
		panel.parts[#panel.parts + 1] = p
	end
	local function framed(o, parent, x, y, clip)
		local up = where[parent]
		if up then where[o] = { x = up.x + round(x), y = up.y + round(y), clip = clip or up.clip } end
		return o
	end
	function D.frame(parent, x, y, w, h, color)
		local o = new("Frame", { BackgroundTransparency = color and 0 or 1, BackgroundColor3 = color or grey(0) }, parent)
		place(o, x, y, w, h)
		if color then track(parent, { show = function(v) o.Visible = v end }, x, y, w, h) end
		return framed(o, parent, x, y)
	end
	function D.scroll(parent, x, y, w, h, height, from, width)         -- from: how far it's scrolled already
		local o = new("ScrollingFrame", { BackgroundTransparency = 1, ScrollBarThickness = max(2, round(2 * k)), ScrollBarImageColor3 = BASE, ElasticBehavior = Enum.ElasticBehavior.Never,
			ScrollingDirection = width and Enum.ScrollingDirection.XY or Enum.ScrollingDirection.Y, CanvasSize = UDim2.fromOffset(round(width or 0), round(height)) }, parent)
		place(o, x, y, w, h)
		from = clamp(round(from or 0), 0, max(0, round(height) - round(h)))
		o.CanvasPosition = Vector2.new(0, from)
		local up = where[parent]
		return framed(o, parent, x, y - from, up and { up.x + x, up.y + y, up.x + x + w, up.y + y + h })
	end
	-- o: num (figures of equal width), mono (code), rich (the same words with tags), right (x is the right edge), w (cut off there)
	function D.text(parent, s, x, y, color, o)
		o, s = o or {}, plain(s)
		local w = o.mono and utf8.len(s) * D.cw or measure(s, o.num)
		local l = text(parent, "", x, y, color, o.num)
		if o.rich then l.RichText = true end
		l.Text = o.rich or s
		local wide = o.w and floor(o.w) or floor(w) + 4
		if o.w then w = min(w, o.w); if not o.free then l.TextTruncate = Enum.TextTruncate.AtEnd end end
		if o.mono then l.FontFace, l.TextSize = MONO, D.ms; l.Position = UDim2.fromOffset(round(x), round(y)) end
		l.Size = UDim2.fromOffset(wide, o.mono and round(19.5 * k) or l.Size.Y.Offset)
		if o.right then l.TextXAlignment = Enum.TextXAlignment.Right; l.Position = UDim2.fromOffset(round(x) - wide, l.Position.Y.Offset); x -= w end
		track(parent, { t = s, num = o.num, mono = o.mono and D.cw, lum = color.R, show = function(v) l.Visible = v end }, x, y, w, 19.5 * k)
		return l, w
	end
	function D.rule(parent, x, y, w, color)
		local o = rule(parent, x, y, w, color)
		track(parent, { r = true, lum = color.R, show = function(v) o.Visible = v end }, x, y, w, 1)
		return o
	end
	function D.hit(parent, x, y, w, h, click, right)
		local b = new("TextButton", { Text = "", BackgroundTransparency = 1, AutoButtonColor = false, ZIndex = 3 }, parent)
		place(b, x, y, w, h)
		b.MouseEnter:Connect(function() panel.over = b end)
		b.MouseLeave:Connect(function() if panel.over == b then panel.over = nil end end)
		local function wire(signal, f)
			if f then signal:Connect(function() if panel.ready or not b:IsDescendantOf(panelL) then fog.ripple(mouse()); f(b) end end) end
		end
		wire(b.MouseButton1Click, click); wire(b.MouseButton2Click, right)
		return b
	end
	function D.link(parent, s, x, y, color, click, right)               -- words with a line under them; right: x is the right edge
		local w = D.measure(s)
		if right then x -= w end
		local l = D.text(parent, s, x, y, color)
		local u = D.rule(parent, x, round(y + 15.075 * k) + 3 * k, w, color)
		local b = D.hit(parent, x, y, w, 21 * k, click)
		link(b, u)
		return w, l, b, u
	end
	function D.switch(parent, x, y, v, click)                           -- x is its right edge, y the top of its line of text
		local lx, ly = round(x - 11 * C), round(y + 9.75 * k - 2.5 * C)
		local cv = canvas(parent, lx, ly, 11, 5, drawSwitch)
		cv.nested, cv.v, cv.to = true, v and 1 or 0, v and 1 or 0
		local o = where[parent]
		if o then
			cv.off = panel.building
			track(parent, { cv = cv, ox = o.x, oy = o.y, show = cv.show }, lx, ly, 11 * C, 5 * C)
			panel.free[#panel.free + 1] = cv
		end
		cv.draw()
		return { set = function(on) if cv.to ~= (on and 1 or 0) then ease(cv, on and 1 or 0) end end, hit = D.hit(parent, lx, ly, 11 * C, 5 * C, click) }
	end
	function D.field(parent, x, y, w, s, hint, done, change)            -- done(text) when it's left, change(text) with every letter
		local tb = new("TextBox", { Text = plain(s), PlaceholderText = hint or "", PlaceholderColor3 = HINT, FontFace = A.sans, TextSize = 15 * k, TextColor3 = WHITE, BackgroundTransparency = 1, ClearTextOnFocus = false,
			TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ClipsDescendants = true, Position = UDim2.fromOffset(round(x), lineY(y)), Size = UDim2.fromOffset(round(w), round(22 * k)), ZIndex = 3 }, parent)
		local shown = s == "" and hint or s
		track(parent, { t = plain(shown or ""), lum = s == "" and HINT.R or 1, show = function(v) tb.Visible = v end }, x, y, w, 19.5 * k)
		panel.boxes[#panel.boxes + 1] = tb
		local by = y + 25.9 * k - 1
		D.rule(parent, x, by, w, BASE)
		local u = rule(parent, x, by, 0, WHITE)
		u.ZIndex = 2
		local function grow(to)
			local from = u.Size.X.Offset
			anim(u, 0.5, GLIDE, function(e) u.Size = UDim2.fromOffset(round(from + (to - from) * e), 1) end)
		end
		tb.Focused:Connect(function() grow(w) end)
		tb.FocusLost:Connect(function(enter) if u.Parent then grow(0) end if done then done(tb.Text, enter) end end)
		if change then tb:GetPropertyChangedSignal("Text"):Connect(function() change(tb.Text) end) end
		return tb
	end
	local function pageError(err)
		warn("[404] " .. tostring(err))
		if at ~= "Tags" or not panel.root then return end
		new("TextLabel", {
			Name = "TagsError", Text = "Tags  /  " .. tostring(err), TextSize = max(12, 15*k),
			FontFace = A.sans, TextColor3 = WHITE, TextWrapped = true, BackgroundColor3 = grey(24),
			Position = UDim2.fromScale(.06,.84), Size = UDim2.fromScale(.88,.1), ZIndex = 8,
		}, panel.root)
	end
	local function buildPage(s)
		panel.root = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, panelL)
		D.root, panel.building = panel.root, true
		where[panel.root] = { x = 0, y = 0 }
		local ok, e = pcall(s.page, D)
		panel.building = false
		if not ok then pageError(e) end
	end

	function build(name)
		clear()
		local s, v = byName[name], state[name]
		if s.page then return buildPage(s) end
		local parts, syncs = panel.parts, panel.syncs
		local function press(b, f)                                       -- a button on the page: does its thing and sends a ring through the fog
			b.MouseButton1Click:Connect(function()
				if not panel.ready then return end
				f()
				fog.ripple(mouse())
			end)
		end
		local function label(str, x, y, color, num, right)
			local w = measure(str, num)
			if right then x -= w end
			local o = text(panelL, str, x, y, color, num)
			if right then
				o.TextXAlignment, o.Size = Enum.TextXAlignment.Right, UDim2.fromOffset(round(12 * P), o.Size.Y.Offset)
				o.Position = UDim2.fromOffset(round(x + w) - o.Size.X.Offset, o.Position.Y.Offset)
			end
			parts[#parts + 1] = { t = str, x = x, y = y, num = num, lum = color.R, w = w, mx = x + w / 2, my = y + 10 * k, show = function(on) o.Visible = on end, o = o }
			return o, w, parts[#parts]
		end
		local function line(x, y, w, color)
			local o = rule(panelL, x, y, w, color)
			parts[#parts + 1] = { r = true, x = x, y = y, w = w, lum = color.R, mx = x + w / 2, my = y, show = function(on) o.Visible = on end, o = o }
			return o
		end
		local function dots(x, y, cols, rows, shade, value)
			local cv = canvas(panelL, x, y, cols, rows, shade)
			cv.off, cv.v, cv.to = true, value, value
			cv.draw()
			panel.free[#panel.free + 1] = cv
			parts[#parts + 1] = { cv = cv, w = cols * C, mx = x + cols * C / 2, my = y + rows * C / 2, show = cv.show }
			return cv
		end

		-- heights in design px; if a tab has too much on it the gaps shrink
		local toggles, fields, sliders, picks = s.toggles or {}, s.fields or {}, s.sliders or {}, s.picks or {}
		local np, stay = math.ceil(#picks / 2), #toggles              -- stay: how many toggles are in the left column
		local function columns(g)
			local more = #toggles - stay
			return stay * 28 + #fields * 59.8 + max(0, stay + #fields - 1) * 32 * g, more * 28 + #sliders * 57.6 + max(0, more + #sliders - 1) * 32 * g
		end
		while #toggles > 6 do                                           -- a long list goes on in the right column, above the sliders
			local was = max(columns(1))
			stay -= 1
			if max(columns(1)) >= was then stay += 1 break end
		end
		local function height(g)
			local body = max(columns(g))
			return body, body + np * 58.2 + (np - (body == 0 and 1 or 0)) * 48 * g + 54.4 * g + 19.5
		end
		local g = 1
		while g > 0.2 and select(2, height(g)) > 666 do g -= 0.02 end
		local body, total = height(g)
		local x0, w = (W - 57 * P) / 2, 25 * P
		local x1, top = x0 + 32 * P, 7.5 * P + (H - 9 * P - total * k) / 2

		local y, y2 = top, top
		for i, x in toggles do
			local x0, y = i > stay and x1 or x0, i > stay and y2 or y + (i - 1) * (28 + 32 * g) * k
			label(x[1], x0, y + 4.25 * k, WHITE)
			local cv = dots(x0 + w - 11 * C, y + 14 * k - 2.5 * C, 11, 5, drawSwitch, v.t[i] and 1 or 0)
			local b = hit(panelL, 3)
			place(b, x0 + w - 11 * C, y + 14 * k - 2.5 * C, 11 * C, 5 * C)
			syncs[#syncs + 1] = function() ease(cv, state[name].t[i] and 1 or 0) end
			press(b, function() win:set(name, x[1], not state[name].t[i]) end)
			if i > stay then y2 += (28 + 32 * g) * k end
		end
		y += stay * (28 + 32 * g) * k
		for i, x in fields do
			label(x[1], x0, y, DIM)
			local ty, by = y + (31.5 + 2.4) * k, y + 59.8 * k - 1
			local tb = new("TextBox", { Text = v.f[i], PlaceholderText = x[3] or "", PlaceholderColor3 = HINT, FontFace = A.sans, TextSize = 15 * k, TextColor3 = WHITE, BackgroundTransparency = 1, ClearTextOnFocus = false,
				TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ClipsDescendants = true, Position = UDim2.fromOffset(round(x0), lineY(ty)), Size = UDim2.fromOffset(round(w), round(24 * k)), ZIndex = 3 }, panelL)
			parts[#parts + 1] = { t = v.f[i], x = x0, y = ty, w = 6 * P, mx = x0 + 3 * P, my = ty + 10 * k, show = function(on) tb.Visible = on end, o = tb }
			panel.boxes[#panel.boxes + 1] = tb
			line(x0, by, w, BASE)
			local u = rule(panelL, x0, by, 0, WHITE)
			u.ZIndex = 2
			local function grow(to)
				local from = u.Size.X.Offset
				anim(u, 0.7, GLIDE, function(e) u.Size = UDim2.fromOffset(round(from + (to - from) * e), 1) end)
			end
			tb.Focused:Connect(function() if panel.ready then grow(w) else tb:ReleaseFocus() end end)
			tb.FocusLost:Connect(function() grow(0); win:set(name, x[1], tb.Text) end)
			tb:GetPropertyChangedSignal("Text"):Connect(function() if utf8.len(tb.Text) and utf8.len(tb.Text) > 40 then tb.Text = string.sub(tb.Text, 1, utf8.offset(tb.Text, 41) - 1) end end)
			syncs[#syncs + 1] = function() if not tb:IsFocused() then tb.Text = state[name].f[i] end end
			y += (59.8 + 32 * g) * k
		end

		y = y2
		for i, x in sliders do
			local lo, hi, step = x[2], x[3], x.step or 1
			label(x[1], x1, y + 4.25 * k, WHITE)
			local out = label(shown(x, v.s[i]), x1 + w, y + 4.25 * k, DIM, true, true)
			local cols, ty = floor(w / C), y + 33.6 * k
			local cv = dots(x1, ty + 12 * k - 2 * C, cols, 4, drawSlider, (v.s[i] - lo) / (hi - lo))
			local b = hit(panelL, 3)
			place(b, x1, ty, w, 24 * k)
			local function set()
				local t = clamp((mouse() - x1) / w, 0, 1)
				win:set(name, x[1], clamp(lo + round(t * (hi - lo) / step) * step, lo, hi))
			end
			b.MouseButton1Down:Connect(function() if panel.ready then panel.drag = set; set() end end)
			syncs[#syncs + 1] = function() local now = state[name].s[i]; out.Text = shown(x, now); ease(cv, (now - lo) / (hi - lo)) end
			y += (57.6 + 32 * g) * k
		end

		y = top + (body + (body > 0 and 48 * g or 0)) * k
		for i, x in picks do
			local cx = i % 2 == 1 and x0 or x1
			label(x[1], cx, y, DIM)
			local oy, ox, opts = y + 31.5 * k, cx, {}
			for j, o in x[2] do
				local tag, ow, part = label(o, ox, oy + 2.4 * k, j == v.p[i] and WHITE or DIM)
				local b = hit(panelL, 3)
				place(b, ox, oy, ow, 26.7 * k)
				opts[j] = { tag, ox, ow, part }
				b.MouseEnter:Connect(function() if panel.ready then fadeColor(tag, WHITE) end end)
				b.MouseLeave:Connect(function() if panel.ready then fadeColor(tag, j == state[name].p[i] and WHITE or DIM) end end)
				press(b, function() win:set(name, x[1], j) end)
				ox += ow + 1.5 * P
			end
			local sel = opts[v.p[i]] or opts[1]
			local u = line(sel[2], oy + 23.5 * k - 1, sel[3], WHITE)
			syncs[#syncs + 1] = function()
				local to = opts[state[name].p[i]]
				local fx, fw = u.Position.X.Offset, u.Size.X.Offset
				for j, o in opts do fadeColor(o[1], j == state[name].p[i] and WHITE or DIM) end
				if round(to[2]) ~= fx then
					anim(u, 0.7, GLIDE, function(e) u.Position, u.Size = UDim2.fromOffset(round(fx + (to[2] - fx) * e), u.Position.Y.Offset), UDim2.fromOffset(round(fw + (to[3] - fw) * e), 1) end)
				end
			end
			if i % 2 == 0 then y += (58.2 + 48 * g) * k end
		end

		-- the action and Reset; their row is centred, so it's laid out again when the action's words change
		y = top + (total - 19.5) * k
		local acts, row = {}, {}
		if s.act then row[1] = { s.act[1], WHITE } end
		row[#row + 1] = { "Reset", DIM }
		local function arrange()
			local tw = (#row - 1) * 2.1 * P
			for _, r in row do tw += measure(r[1]) end
			local x = (W - tw) / 2
			for i, r in row do
				local rw, a = measure(r[1]), acts[i]
				if not a then
					local o = label(r[1], x, y, r[2])
					local u = line(x, round(y + 15.075 * k) + 3 * k, rw, r[2])
					a = { o, u, hit(panelL, 3) }
					a[4] = link(a[3], u)
					acts[i] = a
				end
				a[1].Text = r[1]
				a[1].Size = UDim2.fromOffset(floor(rw) + 4, a[1].Size.Y.Offset)
				a[1].Position, a[2].Position = UDim2.fromOffset(round(x), a[1].Position.Y.Offset), UDim2.fromOffset(round(x), a[2].Position.Y.Offset)
				a[4](rw)
				place(a[3], x, y, rw, 19.5 * k)
				x += rw + 2.1 * P
			end
		end
		arrange()
		if s.act then
			panel.act = function(words) row[1][1] = words; arrange() end
			if s.busy then panel.act(s.busy) end
			press(acts[1][3], function()
				if s.busy then return end
				local function say(words) s.busy = words; if win.alive and at == name and panel.act then panel.act(words or s.act[1]) end end
				say(s.act[2] or s.act[1])
				task.spawn(function()
					local since, ok, res = os.clock(), true, nil
					if s.act[4] then ok, res = pcall(s.act[4]) end
					if not ok then warn("[404] " .. tostring(res)) end
					task.wait(max(0, 1.1 - (os.clock() - since)))
					say(ok and (type(res) == "string" and res or s.act[3] or s.act[1]) or "Didn't work")
					task.wait(1.5)
					say(nil)
				end)
			end)
		end
		press(acts[#row][3], function()
			local was = state[name]
			state[name] = fresh(s)
			for _, f in syncs do f() end
			local now = state[name]
			for i, x in toggles do if was.t[i] ~= now.t[i] then call(x[3], now.t[i]) end end
			for i, x in fields do if was.f[i] ~= now.f[i] then call(x[4], now.f[i]) end end
			for i, x in sliders do if was.s[i] ~= now.s[i] then call(x[6], now.s[i]) end end
			for i, x in picks do if was.p[i] ~= now.p[i] then call(x[4], x[2][now.p[i]], now.p[i]) end end
		end)
	end
	local function fadePanel()
		panel.ready, panel.drag = false, nil
		local typing = UIS:GetFocusedTextBox()
		if typing and typing:IsDescendantOf(panelL) then typing:ReleaseFocus() end
		local parts, group = panel.parts, nil
		local from = panel.faded or 0
		if panel.root then
			group = panel.root.Parent
			if group == panelL then
				group = new("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, panelL)
				panel.root.Parent = group
			end
		end
		anim("panel", 0.22, EASE, function(v)
			v = from + (1 - from) * v
			panel.faded = v
			if group then group.GroupTransparency = v return end
			for _, p in parts do
				if p.cv then p.cv.fade(v) elseif p.t then p.o.TextTransparency = v else p.o.BackgroundTransparency = v end
			end
		end)
	end

	function go(name)
		if name == at or mode == "gate" or run and run.first then return end
		finish()
		local x, y = mouse()
		local was = at
		at = name
		pickTab()
		goal.shift = ((table.find(TABS, name) or #TABS + 1) - 1) * 0.31
		fadePanel()
		if name == "Home" then
			goal.open = 0
			later("turn", 0.2, function() mode = "home"; anims.panel = nil; clear(); glide(0) end)
			return
		end
		goal.open = 1
		if was == "Home" then mode = "section"; glide(1) end
		later("turn", was == "Home" and 0.06 or 0.21, function()
			anims.panel = nil
			build(name)
			play(panel.parts, x, y, false, 0.55, was == "Home" and 0.35 or 0, 0.95, function() panel.ready = true end)
		end)
	end

	function win:go(name)
		if win.tags and name == "Tags" then return end
		if byName[name] or name == "Home" then go(name) end
	end
	function win:at() return mode == "section" and at or nil end
	-- draws the open page again: with a short dissolve, or at once (false if one is still running: try again later)
	function D.turn(now)
		if mode ~= "section" or not byName[at].page then return end
		if now then
			if anims.turn then return false end
			finish()
			build(at)
			for _, p in panel.parts do p.show(true) end
			panel.ready = true
			return
		end
		finish()
		local x, y = mouse()
		fadePanel()
		later("turn", 0.16, function()
			anims.panel = nil
			build(at)
			play(panel.parts, x, y, false, 0.3, 0, 0.55, function() panel.ready = true end)
		end)
	end

	-- reading and changing controls from the script: a toggle is true/false, a pick the option's number or text
	local function find(tab, label)
		local s = byName[tab]
		for key, list in s and { t = s.toggles or {}, f = s.fields or {}, s = s.sliders or {}, p = s.picks or {} } or {} do
			for i, x in list do if x[1] == label then return key, i, x end end
		end
		error(("[404] no control %q in the tab %q"):format(tostring(label), tostring(tab)), 3)
	end
	function win:get(tab, label)
		local key, i, x = find(tab, label)
		local v = state[tab][key][i]
		if key == "p" then return x[2][v], v end
		return v
	end
	function win:set(tab, label, v)
		local key, i, x = find(tab, label)
		if key == "p" and type(v) == "string" then v = table.find(x[2], v) end
		if key == "p" and not x[2][v] then return end
		if state[tab][key][i] == v then return end
		state[tab][key][i] = v
		if at == tab and #panel.parts > 0 then for _, f in panel.syncs do f() end end
		if key == "p" then call(x[4], x[2][v], v) else call(x[key == "t" and 3 or key == "f" and 4 or 6], v) end
	end

	------------------------------------------------------------------------------ size and place
	local function put()
		px, py = full and 0 or round(pos and pos[1] or (viewport().X - W) / 2), full and 0 or round(pos and pos[2] or (viewport().Y - H) / 2)
		box.Position, box.Size = UDim2.fromOffset(px, py), UDim2.fromOffset(W, H)
	end
	function fit()
		finish()
		local vp, part = viewport(), full and 1 or part
		k, W, H, C = UI.geometry(vp, part)
		P = 16 * k
		if full then W, H = vp.X, vp.Y end
		D.k, D.P, D.W, D.H, D.C, D.ms = k, P, W, H, C, max(8, round(17 * k))
		D.cw = game:GetService("TextService"):GetTextSize(string.rep("0", 100), D.ms, Enum.Font.RobotoMono, Vector2.new(1e5, 1e5)).X / 100
		put()
		if def.fit then def.fit(D) end
		fog.size()
		place(grab, 0, 0, W, 2.4 * P)

		gateL:ClearAllChildren()
		gate.hit = hit(gateL, 2)
		local s, y = "Back to the home page", H / 2 - 19.5 * k
		local w4, w = measure("404"), measure(s)
		gate.all = { text(gateL, "404", (W - w4) / 2, y, WHITE), text(gateL, s, (W - w) / 2, y + 19.5 * k, WHITE), rule(gateL, (W - w) / 2, round(y + 34.575 * k) + 3 * k, w, WHITE) }
		place(gate.hit, (W - w) / 2, y + 19.5 * k, w, 19.5 * k)
		link(gate.hit, gate.all[3])
		gate.hit.Visible = mode == "gate"
		for _, o in gate.all do o.Visible = mode == "gate" end
		anims.gate = nil
		gate.a = mode == "gate" and 1 or 0
		gate.hit.MouseButton1Click:Connect(gate.enter)

		for _, t in tabs.list do anims[t.label] = nil; t.label:Destroy(); t.hit:Destroy() end
		if tabs.under then tabs.under:Destroy() end
		tabs.list = {}
		local tw = (#TABS - 1) * 2.1 * P
		for _, n in TABS do tw += measure(n) end
		local x = (W - tw) / 2
		for i, n in TABS do
			local t = { name = n, x = x, w = measure(n), label = text(topL, n, x, 0, DIM), hit = hit(topL, 3) }
			t.hit.MouseEnter:Connect(function() fadeColor(t.label, WHITE) end)
			t.hit.MouseLeave:Connect(function() fadeColor(t.label, at == n and WHITE or DIM) end)
			t.hit.MouseButton1Click:Connect(function() go(n) end)
			tabs.list[i] = t
			x += t.w + 2.1 * P
		end
		tabs.under = rule(topL, 0, 0, 0, WHITE)
		anims.under, anims.glide = nil, nil
		title.e = mode == "section" and 1 or 0
		pickTab(true); drawTabs(); showHome(mode ~= "gate")

		for _, m in marks.list do m.cv.free(); m.hit:Destroy(); anims[m] = nil end
		marks.list = {}
		for i, m in { { "1111110001100011000111111", function() full = not full; fit() end }, { "1000101010001000101010001", function() win:unload() end } } do
			local bx = W - 1.4 * P - (3 - i) * 28.8 * k - (2 - i) * 9.6 * k
			local mark = { o = 0.6, hit = hit(topL, 4) }
			mark.cv = canvas(topL, bx + 14.4 * k - 2.5 * C, 20.8 * k + 14.4 * k - 2.5 * C, 5, 5, function(_, c, r) return tonumber(string.sub(m[1], r * 5 + c + 1, r * 5 + c + 1)) end)
			mark.cv.draw()
			mark.cv.fade(1 - marks.a * mark.o)
			place(mark.hit, bx, 20.8 * k, 28.8 * k, 28.8 * k)
			local function over(to)
				local from = mark.o
				anim(mark, 0.3, EASE, function(v) mark.o = from + (to - from) * v; mark.cv.fade(1 - marks.a * mark.o) end)
			end
			mark.hit.MouseEnter:Connect(function() over(1) end)
			mark.hit.MouseLeave:Connect(function() over(0.6) end)
			mark.hit.MouseButton1Click:Connect(function() if mode ~= "gate" then m[2]() end end)
			marks.list[i] = mark
		end

		if mode == "section" then
			anims.turn, anims.panel = nil, nil
			build(at)
			for _, p in panel.parts do p.show(true) end
			panel.ready = true
		elseif anims.turn then                                          -- was on its way home
			anims.turn = nil
			clear()
		end
	end

	function win:resize(size) part = clamp(size, 0.3, 1); pos = nil; fit() end      -- 0.8: the window takes 80% of the screen

	-- the arrow made of dots, over the window only
	local arrow = new("ImageLabel", { Image = A.img.cursor, BackgroundTransparency = 1, ImageRectSize = Vector2.new(32, 32), Size = UDim2.fromOffset(32, 32), ZIndex = 20, Visible = false }, gui)
	local icon                                                        -- what the game's own pointer was set to, while ours is out
	local function pointer(x, y)
		local inside = open and x >= 0 and y >= 0 and x < W and y < H
		fog.ptrTo[3] = inside and 1 or 0
		if inside then fog.ptrTo[1], fog.ptrTo[2] = x, y end
		local function under(o)
			local p, s = o.Position, o.Size
			return o.Visible and x >= p.X.Offset and y >= p.Y.Offset and x < p.X.Offset + s.X.Offset and y < p.Y.Offset + s.Y.Offset
		end
		local ours, over = inside, false
		if inside then
			local bx = box.AbsolutePosition
			for _, b in panel.boxes do                                  -- Roblox shows its text pointer there
				local p, s = b.AbsolutePosition - bx, b.AbsoluteSize
				if b.Visible and x >= p.X and y >= p.Y and x < p.X + s.X and y < p.Y + s.Y then ours = false end
			end
			if panel.over and panel.over.Parent then over = true end
			for i = #hits, 1, -1 do
				local b = hits[i]
				if not b.Parent then table.remove(hits, i)
				elseif under(b) and (b.Parent ~= panelL or panel.ready) and (b.Parent ~= gateL or mode == "gate") and (b.Parent ~= topL or mode ~= "gate") then over = true end
			end
		end
		if ours and icon == nil then icon = UIS.MouseIconEnabled; UIS.MouseIconEnabled = false
		elseif not ours and icon ~= nil then UIS.MouseIconEnabled = icon; icon = nil end
		arrow.Visible = ours
		if ours then
			arrow.Position = UDim2.fromOffset(px + x - 2, py + y - 2)
			arrow.ImageRectOffset = Vector2.new(over and 32 or 0, 0)
		end
	end

	-- opening, closing, unloading
	local function fade(to, done)
		box.Parent = fader
		box.Visible = true
		local from = 1 - fader.GroupTransparency
		anim("window", 0.5, EASE, function(v) fader.GroupTransparency = 1 - (from + (to - from) * v) end, function()
			if to == 1 then box.Parent = gui else box.Visible = false end
			if done then done() end
		end)
	end
	local held                                                        -- dragging: where in the window it was taken
	local function letGo()
		panel.drag, held = nil, nil
		local tb = UIS:GetFocusedTextBox()
		if tb and tb:IsDescendantOf(gui) then tb:ReleaseFocus() end
	end
	function win:toggle(v)
		if not win.alive then return end
		if v == nil then v = not open end
		if v == open then return end
		open, win.open = v, v
		letGo()
		if not v and win.tags and at == "Tags" then go("Home") end
		shield.Modal = open
		if not v and icon ~= nil then UIS.MouseIconEnabled = icon; icon = nil end
		fade(open and 1 or 0)
	end
	function win:unload(now)
		if not win.alive then return end
		win.alive, open, win.open = false, false, false
		local i = table.find(all, win)
		if i then table.remove(all, i) end
		letGo()
		shield.Modal = false
		if env[slot] == win then env[slot] = nil end
		if win.tags then call(win.tags.close) end
		call(def.onUnload)
		local function gone()
			for _, c in conns do c:Disconnect() end
			table.clear(conns)
			table.clear(anims)
			run = nil
			if icon ~= nil then UIS.MouseIconEnabled = icon; icon = nil end
			gui:Destroy()
			for _, d in spare do d:Destroy() end
			for _, d in spareF do d:Destroy() end
		end
		if now then gone() else fade(0, gone) end
	end

	grab.MouseButton1Down:Connect(function() if not full then held = { mouse() } end end)
	on(UIS.InputChanged, function(i)
		if i.UserInputType ~= Enum.UserInputType.MouseMovement or not open then return end
		if held then
			local m, vp = UIS:GetMouseLocation(), viewport()
			pos = { clamp(m.X - held[1], 80 - W, vp.X - 80), clamp(m.Y - held[2], 0, vp.Y - 60) }
			put()
		elseif panel.drag then
			panel.drag()
		end
	end)
	on(UIS.InputEnded, function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then held, panel.drag = nil, nil end end)
	on(UIS.InputBegan, function(i)
		if i.KeyCode ~= KEY or UIS:GetFocusedTextBox() or all[1] ~= win then return end
		local shown                                                    -- closed, first window, second window, closed again
		for j, w in all do if w.open then shown = j end end
		if shown then all[shown]:toggle(false) end
		local following = all[(shown or 0) + 1]
		if following then following:toggle(true) end
	end)
	local camera
	local function watch()                                            -- a new screen size lays everything out again, in the middle
		if camera then camera:Disconnect() end
		camera = on(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), function() if win.alive then pos = nil; fit() end end)
	end
	win.draw = D
	local beforeFit = viewport()
	fit()
	on(workspace:GetPropertyChangedSignal("CurrentCamera"), function() if workspace.CurrentCamera then watch() end end)
	watch()
	if def.signalIntro and viewport() ~= beforeFit then pos = nil; fit() end
	if def.startHome then gate.enter(true) end
	local handoff = def.signalIntro
	local matte
	if handoff then
		handoff.order = BAYER
		-- Keep the game outside the window dark while the fog comes through.
		matte = new("Frame", { Size = UDim2.fromScale(1,1), BackgroundColor3 = grey(0), ZIndex = 0, Visible = not handoff.windowed }, gui)
		for _, glyph in title.big do glyph.ImageTransparency = 1 end
		handoff.dock = function()
			if win.alive and edgeArt.Parent ~= fogL then edgeArt.Parent = fogL end
		end
		handoff.paint = function(values)
			for i, glyph in title.big do
				glyph.ImageTransparency = 1-values[i]
			end
		end
	end
	local function editTags()
		if not win.alive or handoff or at == "Tags" then return end
		for _, w in all do if w ~= win and w.open then w:toggle(false) end end
		win:toggle(true)
		if mode == "gate" then gate.enter(true, true) end
		if run and run.first then finish() end
		fog.ripple(mouse())
		go("Tags")
	end
	local function loadTags()
		local ok, err = pcall(function()
			local source = def.tagRevision and ("https://raw.githubusercontent.com/Yoki-sa/404/" .. def.tagRevision .. "/") or REPO
			local code = game:HttpGet(source .. "tags.lua")
			if not win.alive then return end
			local module, problem = loadstring(code, "@404/tags.lua")
			assert(module, problem)
			local tags = module()(tagId, A, gui, editTags, BAYER, def.signalIntro ~= nil)
			if not win.alive then tags.close(); return end
			win.tags = tags
			byName.Tags = { name = "Tags", page = tags.page }
			state.Tags = fresh(byName.Tags)
		end)
		if not ok then warn("[404] Tags unavailable: " .. tostring(err)) end
		if def.signalIntro then def.signalIntro.tagsReady = true end
	end
	if handoff then
		handoff.progress = .89
		handoff.textures = { A.img.dots, A.img.fog, A.img.title, A.img.cursor, A.mask(C) }
		handoff.tagsReady = def.tagId == false or byName.Tags ~= nil
	end
	if def.tagId ~= false and not byName.Tags then
		if handoff then task.spawn(loadTags) else loadTags() end
	end
	on(RunService.RenderStepped, function(dt)
		if handoff then
			if handoff.preparing then return end
			if not gui.Enabled then gui.Enabled = true end
			local alpha = handoff.alpha
			if alpha >= 1 or not handoff.paintDriven then
				for _, glyph in title.big do glyph.ImageTransparency = 1-alpha end
			end
			for i, tab in tabs.list do
				tab.label.TextTransparency = 1-smooth(.38*(i-1)/#tabs.list,1,alpha)
				tab.hit.Visible = alpha >= 1
			end
			tabs.under.BackgroundTransparency = 1-alpha
			if homeArt then homeArt.ImageTransparency = 1-alpha end
			matte.BackgroundTransparency = alpha
			if alpha >= 1 then matte:Destroy(); handoff = nil end
		end
		if homeArt then
			if homeArt.Image == "" and def.signalIntro and def.signalIntro.art then
				homeArt.Image = def.signalIntro.art
			end
			homeArt.Visible = mode == "home"
		end
		dt = min(dt, 0.05)
		for key, a in table.clone(anims) do
			if anims[key] ~= a then continue end
			a[1] += dt
			local t = a[2] > 0 and min(a[1] / a[2], 1) or 1
			if a[4] then a[4](a[3](t), dt) end
			if t >= 1 and anims[key] == a then
				anims[key] = nil
				if a[5] then a[5]() end
			end
		end
		if not box.Visible or not win.alive and not anims.window then return end
		pointer(mouse())
		reveal(dt)
		for t, f in { [D] = panel.ready and D.step or nil, [def] = def.step } do
			local ok, e = pcall(f, dt)
			if not ok then
				t.step = nil
				if t == D then pageError(e) else warn("[404] " .. tostring(e)) end
			end
		end
		fog.step(dt)
	end)
	if def.signalIntro then
		fader.GroupTransparency = 0
	else
		fade(1)
	end
	return win
end

return UI
