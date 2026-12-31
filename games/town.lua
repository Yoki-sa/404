-- Artwork exported from preview/town.html by tools/town.cjs.
local repo = "https://raw.githubusercontent.com/Yoki-sa/404/main/"
local UI = loadstring(game:HttpGet(repo .. "ui.lua"))()
local render = game:GetService("RunService").RenderStepped
local cache = "404/town-v1"
local sheets, skipped = {}, false
local gui = Instance.new("ScreenGui")
gui.Name, gui.DisplayOrder = "404 Town Intro", 1001
gui.IgnoreGuiInset, gui.ResetOnSpawn = true, false
gui.Parent = game:GetService("CoreGui")
local card = Instance.new("ImageButton")
card.AnchorPoint, card.Position = Vector2.new(.5,.5), UDim2.fromScale(.5,.5)
card.BackgroundColor3, card.BorderSizePixel = Color3.new(), 0
card.Image, card.AutoButtonColor = "", false
card.ImageRectSize = Vector2.new(512,288)
card.Size = UDim2.fromScale(1,1)
card.Parent = gui
card.Activated:Connect(function() skipped = true end)
local label = Instance.new("TextLabel")
label.Size, label.BackgroundTransparency = UDim2.fromScale(1,1), 1
label.TextColor3, label.Font = Color3.new(1,1,1), Enum.Font.Code
label.Text, label.Parent = "404   /   click to skip", card

local function asset(id)
	local name = tostring(id) .. ".png"
	local file = cache .. "/" .. name
	if not isfile(file) then
		local bytes = game:HttpGet(repo .. "assets/town/" .. name)
		assert(bytes:sub(1,8) == "\137PNG\r\n\26\n" and bytes:sub(-8,-5) == "IEND", "Incomplete town asset")
		writefile(file,bytes)
	end
	return getcustomasset(file)
end

local function intro()
	for _, folder in {"404",cache} do
		if not isfolder(folder) then makefolder(folder) end
	end
	local nextId, count, failed = -1, 0, false
	local deadline = os.clock()+30
	for _ = 1,5 do
		task.spawn(function()
			while nextId < 32 and not skipped and not failed and os.clock()<deadline do
				local i = nextId
				nextId += 1
				local ok, url = pcall(asset, i == -1 and "home" or i)
				if ok then sheets[i] = url else failed = true end
				count += 1
			end
		end)
	end
	while count < 33 and not failed and not skipped and os.clock()<deadline do
		label.Text = ("404    %02d / 33    click to skip"):format(count)
		render:Wait()
	end
	if count < 33 or failed or skipped then return end
	local ready = false
	task.spawn(function()
		local urls = {}
		for i = -1,31 do table.insert(urls,sheets[i]) end
		ready = pcall(function() game:GetService("ContentProvider"):PreloadAsync(urls,function(_,status)
			if status ~= Enum.AssetFetchStatus.Success then failed = true end
		end) end)
		if not ready then failed = true end
	end)
	while not ready and not skipped and not failed and os.clock()<deadline do render:Wait() end
	if not ready or failed or skipped then return end
	label.Visible = false
	local start = os.clock()
	while not skipped do
		local t = os.clock()-start
		local n = t >= 7.92 and 191 or math.floor(t*24)
		card.Image = sheets[math.floor(n/6)]
		card.ImageRectOffset = Vector2.new(512*(n%2),288*(math.floor(n/2)%3))
		local view = workspace.CurrentCamera.ViewportSize
		local u = math.clamp((t-6.18)/1.74,0,1)
		local w = math.min(view.X,view.Y*16/9)*(1-.2*u*u*(3-2*u))
		card.Size = UDim2.fromOffset(w,w*9/16)
		if t >= 7.92 then break end
		render:Wait()
	end
end
local ok, problem = pcall(intro)
if not ok then warn("[404] Town intro skipped",problem) end
label.Visible = false
local opened, window = pcall(UI.new,{
	tagId = "town", startHome = true, homeArt = sheets[-1],
	tabs = {
		{ name = "Display", toggles = {{"Film grain",true},{"Vignette",false}}, sliders = {{"Brightness",0,100,70,"%"}} },
		{ name = "Sound", toggles = {{"Mute",false}}, sliders = {{"Volume",0,100,60,"%"}} },
		{ name = "Controls", toggles = {{"Invert Y",false}}, sliders = {{"Sensitivity",1,100,40,"%"}} },
	},
})
if opened and not skipped and card.Image ~= "" then
	local start = os.clock()
	repeat
		render:Wait()
		local a = math.min(1,(os.clock()-start)/.4)
		card.ImageTransparency, card.BackgroundTransparency = a,a
	until a >= 1
end
gui:Destroy()
if not opened then error(window,0) end
return window
