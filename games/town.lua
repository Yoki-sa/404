-- Artwork exported from preview/town.html by tools/town.cjs.
local repo = "https://raw.githubusercontent.com/Yoki-sa/404/main/"
local core = game:GetService("CoreGui")
local introName = "404 Town Intro"
if core:FindFirstChild(introName) then warn("[404] intro GUI already exists") return end
local UI = loadstring(game:HttpGet(repo .. "ui.lua"))()
if core:FindFirstChild(introName) then return end
local render = game:GetService("RunService").RenderStepped
local content = game:GetService("ContentProvider")
local cache = "404/town-v2"
local sheetCount = 96
local total = sheetCount + 2
local sheets, skipped = {}, false
local gui = Instance.new("ScreenGui")
gui.Name, gui.DisplayOrder = introName, 1001
gui.IgnoreGuiInset, gui.ResetOnSpawn = true, false
gui.ScreenInsets = Enum.ScreenInsets.None
gui.ClipToDeviceSafeArea = false
gui.Parent = core
local card = Instance.new("ImageButton")
card.AnchorPoint, card.Position = Vector2.new(.5,.5), UDim2.fromScale(.5,.5)
card.BackgroundColor3, card.BorderSizePixel = Color3.new(), 0
card.Image, card.AutoButtonColor = "", false
card.ClipsDescendants = true
card.Size = UDim2.fromScale(1,1)
card.Parent = gui
-- Each texture holds two frames. Crop by proportion even at lower texture quality.
local buffers = {}
local front
for i = 1,8 do
	local image = Instance.new("ImageLabel")
	image.Size = UDim2.fromScale(1,2)
	image.BackgroundTransparency = 1
	-- Stay (almost invisibly) rendered so Roblox actually loads the texture.
	image.ImageTransparency, image.ZIndex = .999, 0
	image.ResampleMode = Enum.ResamplerMode.Pixelated
	image.Parent = card
	buffers[i] = image
end
local heading = Instance.new("ImageLabel")
heading.ZIndex = 2
heading.BackgroundTransparency, heading.Visible = 1, false
heading.AnchorPoint = Vector2.new(.5,0)
heading.Parent = card
card.Activated:Connect(function() skipped = true end)
local label = Instance.new("TextLabel")
label.ZIndex = 3
label.Size, label.BackgroundTransparency = UDim2.fromScale(1,1), 1
label.TextColor3, label.Font = Color3.new(1,1,1), Enum.Font.Code
label.Text, label.Parent = "404   /   click to skip", card

local function asset(id)
	local name = tostring(id) .. ".png"
	local revised = type(id) == "number" and id >= 65 and id <= 86
	local file = cache .. "/" .. (revised and "word-" or "") .. name
	if not isfile(file) then
		local bytes = game:HttpGet(repo .. "assets/town/" .. name)
		assert(bytes:sub(1,8) == "\137PNG\r\n\26\n" and bytes:sub(-8,-5) == "IEND", "Incomplete town asset")
		writefile(file,bytes)
	end
	return getcustomasset(file)
end

local function preload(image)
	task.spawn(function()
		pcall(function() content:PreloadAsync({image}) end)
	end)
end

local function intro()
	for _, folder in {"404",cache} do
		if not isfolder(folder) then makefolder(folder) end
	end
	local nextId, count, failed = -2, 0, false
	local deadline = os.clock()+240
	for _ = 1,6 do
		task.spawn(function()
			while nextId < sheetCount and not skipped and not failed and os.clock()<deadline do
				local i = nextId
				nextId += 1
				local ok, url = pcall(asset, i == -2 and "heading" or i == -1 and "home" or i)
				if ok then
					sheets[i] = url
				else
					failed = true
					warn("[404] asset failed", i, url)
				end
				count += 1
			end
		end)
	end
	while count < total and not failed and not skipped and os.clock()<deadline do
		label.Text = ("404    %02d / %d    click to skip"):format(count,total)
		render:Wait()
	end
	if count < total or failed or skipped then
		warn("[404] download stopped", count, total, "failed:", failed, "skipped:", skipped)
		return
	end
	heading.Image = sheets[-2]
	preload(heading)
	local function queue(image,id)
		if id >= sheetCount then return end
		image.Image = sheets[id]
		preload(image)
	end
	for i,image in buffers do queue(image,i-1) end
	-- Give the first frames a moment, then play even if IsLoaded never turns true.
	deadline = os.clock()+3
	while not (heading.IsLoaded and buffers[1].IsLoaded) and os.clock()<deadline do
		if skipped then return end
		render:Wait()
	end
	warn("[404] starting playback, loaded:", heading.IsLoaded, buffers[1].IsLoaded)
	label.Visible = false
	local t, last, current = 0, os.clock(), -1
	local stalled
	while not skipped do
		local n = math.min(191,math.floor(t*24))
		local id = math.floor(n/2)
		local nextImage = buffers[id%#buffers+1]
		if current ~= id and not nextImage.IsLoaded and os.clock()-(stalled or os.clock()) < .25 then
			stalled = stalled or os.clock()
			render:Wait()
			last = os.clock()
			continue
		end
		stalled = nil
		nextImage.Position = UDim2.fromScale(0,-(n%2))
		if current ~= id then
			nextImage.ImageTransparency, nextImage.ZIndex = 0, 1
			if front then
				front.ImageTransparency, front.ZIndex = .999, 0
				queue(front,current+#buffers)
			end
			front,current = nextImage,id
		end
		local view = gui.AbsoluteSize
		local u = math.clamp((t-6.18)/1.74,0,1)
		local cover = math.max(view.X,view.Y*16/9)
		local fit = math.min(view.X,view.Y*16/9)
		local w = cover + (.8*fit-cover)*u*u*(3-2*u)
		card.Size = UDim2.fromOffset(math.ceil(w),math.ceil(w*9/16))
		-- Keep the type inside the visible area even on ultrawide displays.
		heading.Visible = t < 4.65
		if heading.Visible then
			local width = math.min(view.X*.65,view.Y*512/900)
			heading.Size = UDim2.fromOffset(width,width*640/1024)
			heading.Position = UDim2.new(.5,0,.5,-view.Y/2)
			heading.ImageTransparency = math.max(1-t/.6,(t-4.43)/.22,0)
		end
		if t >= 8 then break end
		render:Wait()
		local now = os.clock()
		t += math.min(now-last,1/15)
		last = now
	end
end
local ok, problem = pcall(intro)
if not ok then warn("[404] Town intro skipped",problem) end
label.Visible = false
heading.Visible = false
local opened, window = pcall(UI.new,{
	tagId = "town", startHome = true, homeArt = sheets[-1],
	tabs = {
		{ name = "Display", toggles = {{"Film grain",true},{"Vignette",false}}, sliders = {{"Brightness",0,100,70,"%"}} },
		{ name = "Sound", toggles = {{"Mute",false}}, sliders = {{"Volume",0,100,60,"%"}} },
		{ name = "Controls", toggles = {{"Invert Y",false}}, sliders = {{"Sensitivity",1,100,40,"%"}} },
	},
})
if opened and not skipped and front then
	local start = os.clock()
	repeat
		render:Wait()
		local a = math.min(1,(os.clock()-start)/.4)
		front.ImageTransparency, card.BackgroundTransparency = a,a
	until a >= 1
end
gui:Destroy()
if not opened then error(window,0) end
return window
