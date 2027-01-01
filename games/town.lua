-- Artwork exported from preview/town.html by tools/town.cjs.
local repo = "https://raw.githubusercontent.com/Yoki-sa/404/d1e13a3f37a2f2f842a0b8fb8eb339ce0439d96d/"
local fps, inkSheets = 60, 158
local core = game:GetService("CoreGui")
local introName = "404 Town Intro"
if core:FindFirstChild(introName) then warn("[404] intro GUI already exists") return end
local render = game:GetService("RunService").RenderStepped
local content = game:GetService("ContentProvider")
local cache = "404/town-v2"
local sheetCount, groupSize = 240, 8
local groups = sheetCount / groupSize
local total = groups + 2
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
-- 27 sheets leave 26/30 s for the next texture after retiring a visible sheet.
for i = 1,27 do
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
label.Text, label.Parent = "404   00 / 32   click to skip", card

local function valid(bytes)
	return type(bytes) == "string" and bytes:sub(1,8) == "\137PNG\r\n\26\n" and bytes:sub(-8,-5) == "IEND"
end

local function path(id)
	if id == -2 then return cache .. "/paper-heading.png" end
	if id == -1 then return cache .. "/home.png" end
	return cache .. "/film60a-" .. id .. ".png"
end

local function range(group)
	if group<0 then return group,group end
	return group*groupSize,(group+1)*groupSize-1
end

local function fetch(group,attempt)
	local first,last=range(group)
	local cached=attempt==1
	if cached then
		for id=first,last do
			if not isfile(path(id)) then cached=false;break end
		end
	end
	if cached then return nil,0 end
	local name=group==-2 and "heading.png" or group==-1 and "home.png" or "60/"..group..".bin"
	local data=game:HttpGet(repo.."assets/town/"..name..(attempt==1 and "" or "?retry=2"))
	local payload,pos={},1
	for id=first,last do
		local length=#data
		if group>=0 then
			length=tonumber(data:sub(pos,pos+7))
			assert(length and length>0 and length<=#data-pos-7,"Invalid town packet")
			pos+=8
		end
		local bytes=data:sub(pos,pos+length-1)
		assert(valid(bytes),"Incomplete town image")
		payload[id]=bytes
		pos+=length
	end
	assert(pos==#data+1,"Unexpected town packet size")
	return payload,#data
end

local function register(id,payload)
	local file=path(id)
	if payload then
		writefile(file,payload[id])
	elseif readfile then
		assert(valid(readfile(file)),"Bad cached image")
	end
	local url=getcustomasset(file)
	assert(type(url)=="string" and #url>0)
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
	-- Keep artwork URLs stable and version the window and its editor independently.
	local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/Yoki-sa/404/088769c488680b7ac25eeaa0baf22af0859720f5/ui.lua"), "@404/ui.lua")()
	while sheets[-1] == nil and not skipped do render:Wait() end
	return UI.new({
		tagRevision = "b839344350c069e9576414d032d4283b33be0916",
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
	local nextId,prefix = -2,0
	local start,received = os.clock(),0
	local function request(i,attempt)
		local job={attempt=attempt,expires=os.clock()+6}
		pending[i]=job
		active+=1
		task.spawn(function()
			local ok,payload,bytes=pcall(fetch,i,attempt)
			if pending[i]~=job or skipped then return end
			if not ok then job.expires=0;return end
			job.payload=payload
			job.cursor,job.last=range(i)
			job.expires=math.huge
			received+=bytes
		end)
	end
	local function pump()
		local now=os.clock()
		for i,job in pending do
			if now>=job.expires then
				active-=1
				pending[i]=nil
				if job.attempt==1 then
					request(i,2)
				else
					local first,last=range(i)
					for id=first,last do sheets[id]=sheets[id] or false end
					warn("[404] Missing town packet",i)
				end
			end
		end
		-- Network completions only enqueue work. Budget cache writes and
		-- texture registration together to avoid a burst on the render thread.
		local budget=now+.003
		while active<6 and nextId<groups and os.clock()<budget do
			request(nextId,1)
			nextId+=1
		end
		local left=front and 4 or 12
		for i=-2,nextId-1 do
			local job=pending[i]
			while job and job.cursor and left>0 and os.clock()<budget do
				local id=job.cursor
				local ok,url=pcall(register,id,job.payload)
				if not ok then job.expires=0;job.cursor=nil;break end
				sheets[id]=url
				left-=1
				job.cursor+=1
				if job.cursor>job.last then
					pending[i]=nil
					active-=1
					count+=1
					break
				end
			end
			if left==0 then break end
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
				image.ImageTransparency=.999
				image.ResampleMode = j < inkSheets and Enum.ResamplerMode.Default or Enum.ResamplerMode.Pixelated
				image.Image=sheets[j]
				preload(image)
			elseif image~=front and image.IsLoaded and image.ImageTransparency~=1 then
				image.ImageTransparency=1
			end
		end
	end
	-- Most bytes are in the final splash. On a cold cache budget for that burst
	-- using measured aggregate throughput, without delaying a warm launch.
	while not skipped do
		pump()
		prime(0)
		local elapsed=math.max(.01,os.clock()-start)
		local remaining=math.max(0,26996315-received)
		local enough=received==0 or remaining*elapsed<received*6.3
		if prefix==sheetCount or (prefix>=24 and enough and sheets[-2]~=nil) then break end
		label.Text=("404    buffering    %02d / %d    click to skip"):format(count,total)
		render:Wait()
	end
	local t,last,current=0,os.clock(),-1
	local stalled,fadeStart
	while not skipped do
		if prefix<sheetCount or active>0 then pump() end
		local n=math.min(sheetCount*2-1,math.floor(t*fps+1e-6))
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
