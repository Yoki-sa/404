-- Artwork exported from preview/town.html by tools/town.cjs.
local repo = "https://raw.githubusercontent.com/Yoki-sa/404/3bd9003628a1c13f9f4ecee7e591a48669d30ced/"
local inkSheets = 63
local core = game:GetService("CoreGui")
local introName = "404 Town Intro"
if core:FindFirstChild(introName) then warn("[404] intro GUI already exists") return end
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
for i = 1,12 do
	local image = Instance.new("ImageLabel")
	image.Size = UDim2.fromScale(1,2)
	image.BackgroundTransparency = 1
	-- Stay (almost invisibly) rendered so Roblox actually loads the texture.
	image.ImageTransparency, image.ZIndex = .999, 0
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

local function asset(id,attempt,job)
	local name = tostring(id) .. ".png"
	local revised = type(id) == "number" and id >= 65 and id <= 86
	local printArt = id == "heading" or (type(id) == "number" and id < 79)
	local acted = type(id) == "number" and (id <= 66 or id == 69 or id == 72 or id == 73)
	local smooth = type(id) == "number" and id < inkSheets
	local file = cache .. "/" .. (smooth and "aa-" or acted and "step-" or printArt and "paper-" or revised and "word-" or "") .. name
	local cached = attempt == 1 and isfile(file)
	if cached and readfile then
		local ok,bytes = pcall(readfile,file)
		cached = ok and valid(bytes)
	end
	if not cached then
		local bytes = game:HttpGet(repo .. "assets/town/" .. name .. (attempt == 1 and "" or "?retry=2"))
		assert(valid(bytes), "Incomplete town asset")
		if job.retired or skipped or not gui.Parent then return end
		writefile(file,bytes)
		job.bytes = #bytes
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

-- Build the actual window under the opaque film. No HTTP or UI setup on the last frame.
local uiDone, opened, window, readyAt
local function openHome()
	local UI = loadstring(game:HttpGet(repo .. "ui.lua"))()
	while sheets[-1] == nil and not skipped do render:Wait() end
	return UI.new({
		tagId = "town", startHome = true, homeArt = sheets[-1] or nil,
		tabs = {
			{ name = "Display", toggles = {{"Film grain",true},{"Vignette",false}}, sliders = {{"Brightness",0,100,70,"%"}} },
			{ name = "Sound", toggles = {{"Mute",false}}, sliders = {{"Volume",0,100,60,"%"}} },
			{ name = "Controls", toggles = {{"Invert Y",false}}, sliders = {{"Sensitivity",1,100,40,"%"}} },
		},
	})
end
task.spawn(function()
	opened,window = pcall(openHome)
	readyAt,uiDone = os.clock(),true
end)

local function ease(x)
	x = math.clamp(x,0,1)
	return x*x*(3-2*x)
end

local function intro()
	for _, folder in {"404",cache} do
		if not isfolder(folder) then makefolder(folder) end
	end
	local count,active,pending = 0,0,{}
	local nextId, prefix = -2,0
	local start, received = os.clock(),0
	local function request(i,attempt)
		local job = {attempt=attempt,expires=os.clock()+5}
		pending[i] = job
		active += 1
		task.spawn(function()
			local ok,url = pcall(asset,i == -2 and "heading" or i == -1 and "home" or i,attempt,job)
			if job.retired or skipped then return end
			if not ok or not url then job.expires = 0; return end
			sheets[i],pending[i] = url,nil
			received += job.bytes or 0
			active -= 1
			count += 1
		end)
	end
	local function pump()
		local now=os.clock()
		for i,job in pending do
			if now >= job.expires then
				job.retired=true
				active -= 1
				pending[i] = nil
				if job.attempt == 1 then
					request(i,2)
				else
					sheets[i]=false
					warn("[404] Missing town image",i)
				end
			end
		end
		-- Bound synchronous filesystem work per display tick as well as HTTP concurrency.
		local budget=now+.003
		for _=1,12 do
			if active>=8 or nextId>=sheetCount or os.clock()>budget then break end
			request(nextId,1)
			nextId+=1
		end
		while prefix<sheetCount and sheets[prefix]~=nil do prefix+=1 end
		if sheets[-2] and heading.Image~=sheets[-2] then
			heading.Image=sheets[-2]
			preload(heading)
		end
	end
	local assigned={}
	local function prime(id)
		for j=id,math.min(id+#buffers-1,sheetCount-1) do
			local image=buffers[j%#buffers+1]
			if image~=front and assigned[image]~=j and sheets[j] then
				assigned[image]=j
				image.ResampleMode = j < inkSheets and Enum.ResamplerMode.Default or Enum.ResamplerMode.Pixelated
				image.Image=sheets[j]
				preload(image)
			end
		end
	end
	-- Most bytes are in the final splash. On a cold cache budget for that burst
	-- using measured aggregate throughput, without delaying a warm launch.
	while not skipped do
		pump()
		prime(0)
		local elapsed=math.max(.01,os.clock()-start)
		local remaining=math.max(0,29209780-received)
		local enough=received==0 or remaining*elapsed<received*6.3
		if prefix==sheetCount or (prefix>=12 and enough and sheets[-2]~=nil) then break end
		label.Text=("404    buffering    %02d / %d    click to skip"):format(count,total)
		render:Wait()
	end
	local t,last,current=0,os.clock(),-1
	local stalled,fadeStart
	while not skipped do
		if prefix<sheetCount or active>0 then pump() end
		local n=math.min(191,math.floor(t*24))
		local id=math.floor(n/2)
		prime(id)
		local nextImage=buffers[id%#buffers+1]
		local waiting=assigned[nextImage]~=id or not nextImage.IsLoaded
		if current~=id and waiting and sheets[id]~=false then
			stalled=stalled or os.clock()
			if not front then label.Text=("404    preparing    %d / %d    click to skip"):format(count,total) end
			-- Never block the Home dissolve on a late texture. Keep the last
			-- complete sheet visible until a newer one is ready.
			local limit = not front and 2 or t < 7.36 and .65 or 0
			if os.clock()-stalled < limit then
				render:Wait()
				last=os.clock()
				continue
			end
		end
		stalled=nil
		if assigned[nextImage]==id and (nextImage.IsLoaded or not front or current==id) then
			label.Visible=false
			nextImage.Position=UDim2.fromScale(0,-(n%2))
			if current~=id then
				if front then front.ImageTransparency,front.ZIndex=.999,0 end
				front,current=nextImage,id
				front.ImageTransparency,front.ZIndex=0,1
			end
		end
		local view=gui.AbsoluteSize
		local u=ease((t-6.18)/1.18)
		local cover=math.max(view.X,view.Y*16/9)
		local fit=math.min(view.X,view.Y*16/9)
		local w=cover+(.8*fit-cover)*u
		local width,height=math.round(w),math.round(w*9/16)
		card.AnchorPoint=Vector2.zero
		card.Position=UDim2.fromOffset(math.round((view.X-width)/2),math.round((view.Y-height)/2))
		card.Size=UDim2.fromOffset(width,height)
		heading.Visible=not not sheets[-2] and t<4.65
		if heading.Visible then
			local span=math.min(view.X*.65,view.Y*512/900)
			heading.Size=UDim2.fromOffset(span,span*640/1024)
			heading.Position=UDim2.new(.5,0,.5,-view.Y/2)
			heading.ImageTransparency=math.max(1-t/.6,(t-4.43)/.22,0)
		end
		if t>=7.36 and uiDone then
			if not opened or not front then return end
			if os.clock()-readyAt>=.55 then
				fadeStart=fadeStart or os.clock()
				local mix=ease((os.clock()-fadeStart)/.64)
				-- The PNG is opaque. Remove the black backplate before blending,
				-- otherwise two simultaneous alpha changes cause a brightness dip.
				card.BackgroundTransparency=1
				front.ImageTransparency=mix
				if mix>=1 then return end
			end
		end
		render:Wait()
		local now=os.clock()
		t=math.min(8,t+math.min(now-last,1/15))
		last=now
	end
end
local ok,problem=pcall(intro)
skipped=true
gui:Destroy()
if not ok then warn("[404] Town intro skipped",problem) end
while not uiDone do render:Wait() end
if not opened then error(window,0) end
return window
