-- Artwork exported from preview/town.html by tools/town.cjs.
local repo = "https://raw.githubusercontent.com/Yoki-sa/404/97acd9cdd8856288b951d40b9e3fae2ba9684e3d/"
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
label.Text, label.Parent = "404   00 / 98   click to skip", card

local function valid(bytes)
	return type(bytes) == "string" and bytes:sub(1,8) == "\137PNG\r\n\26\n" and bytes:sub(-8,-5) == "IEND"
end

local function asset(id,attempt)
	local name = tostring(id) .. ".png"
	local revised = type(id) == "number" and id >= 65 and id <= 86
	local printArt = id == "heading" or (type(id) == "number" and id < 79)
	local file = cache .. "/" .. (printArt and "paper-" or revised and "word-" or "") .. name
	local cached = attempt == 1 and isfile(file)
	if cached and readfile then
		local ok,bytes = pcall(readfile,file)
		cached = ok and valid(bytes)
	end
	if not cached then
		local bytes = game:HttpGet(repo .. "assets/town/" .. name .. (attempt == 1 and "" or "?retry=2"))
		assert(valid(bytes), "Incomplete town asset")
		if skipped or not gui.Parent then return end
		writefile(file,bytes)
	end
	local url = getcustomasset(file)
	assert(type(url) == "string" and #url > 0)
	return url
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
	local count,active,pending = 0,0,{}
	local function request(i,attempt)
		local job = {attempt=attempt,expires=os.clock()+5}
		pending[i] = job
		active += 1
		task.spawn(function()
			local ok,url = pcall(asset,i == -2 and "heading" or i == -1 and "home" or i,attempt)
			if pending[i] ~= job then return end
			if not ok or not url then job.expires = 0; return end
			sheets[i],pending[i] = url,nil
			active -= 1
			count += 1
		end)
	end
	local nextId = -2
	local deadline = os.clock()+240
	while (nextId < sheetCount or active > 0) and not skipped and os.clock()<deadline do
		local status = "loading"
		for i,job in pending do
			if os.clock() >= job.expires then
				active -= 1
				pending[i] = nil
				if job.attempt == 1 then request(i,2) else warn("[404] Missing town image",i) end
			elseif job.attempt == 2 then status = "retry "..i end
		end
		for _ = 1,8 do
			if active >= 6 or nextId >= sheetCount then break end
			request(nextId,1)
			nextId += 1
		end
		label.Text = ("404    %s    %02d / %d    click to skip"):format(status,count,total)
		render:Wait()
	end
	pending = {}
	if skipped then return end
	if sheets[-2] then
		heading.Image = sheets[-2]
		preload(heading)
	end
	-- Keep the timeline intact if an individual sheet was unavailable.
	local nearest
	for i = sheetCount-1,0,-1 do
		nearest = sheets[i] or nearest
		sheets[i] = nearest
	end
	if not nearest then return end
	for i = 1,sheetCount-1 do sheets[i] = sheets[i] or sheets[i-1] end
	local function queue(image,id)
		if id >= sheetCount then return end
		image.Image = sheets[id]
		preload(image)
	end
	for i,image in buffers do queue(image,i-1) end
	local t, last, current = 0, os.clock(), -1
	local stalled
	while not skipped do
		local n = math.min(191,math.floor(t*24))
		local id = math.floor(n/2)
		local nextImage = buffers[id%#buffers+1]
		if current ~= id and not nextImage.IsLoaded and os.clock()-(stalled or os.clock()) < (front and .55 or 2) then
			stalled = stalled or os.clock()
			if not front then
				label.Text = ("404    %d / %d    preparing frame %d    click to skip"):format(count,total,n+1)
			end
			render:Wait()
			last = os.clock()
			continue
		end
		label.Visible = false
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
		heading.Visible = sheets[-2] ~= nil and t < 4.65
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
if skipped or not front then gui:Destroy() end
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
