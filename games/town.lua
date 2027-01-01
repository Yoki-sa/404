-- Signal / 404. The logo and orbit run locally while Home initializes.
local core = game:GetService("CoreGui")
local introName = "404 Town Intro"
if core:FindFirstChild(introName) then return end
local render = game:GetService("RunService").RenderStepped
local gui = Instance.new("ScreenGui")
gui.Name, gui.DisplayOrder = introName, 1001
gui.IgnoreGuiInset, gui.ResetOnSpawn = true, false
gui.ScreenInsets = Enum.ScreenInsets.None
gui.ClipToDeviceSafeArea = false
gui.Parent = core

local cover = Instance.new("TextButton")
cover.Text, cover.AutoButtonColor = "", false
cover.Size = UDim2.fromScale(1,1)
cover.AnchorPoint,cover.Position = Vector2.new(.5,.5),UDim2.fromScale(.5,.5)
cover.BackgroundColor3,cover.BorderSizePixel = Color3.new(),0
cover.ClipsDescendants,cover.Parent = true,gui
local skipped,done,opened,window,readyAt = false,false,false,nil,nil
cover.Activated:Connect(function() skipped=true end)

local function homeImage()
	local path="404/town-v2/home.png"
	if not isfile(path) then
		local data=game:HttpGet("https://raw.githubusercontent.com/Yoki-sa/404/d1e13a3f37a2f2f842a0b8fb8eb339ce0439d96d/assets/town/home.png")
		assert(data:sub(1,8)=="\137PNG\r\n\26\n" and data:sub(-8,-5)=="IEND")
		for _,dir in {"404","404/town-v2"} do
			if not isfolder(dir) then makefolder(dir) end
		end
		writefile(path,data)
	end
	return getcustomasset(path)
end
local function openHome()
	-- Keep artwork URLs stable and version the window and its editor independently.
	local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/Yoki-sa/404/088769c488680b7ac25eeaa0baf22af0859720f5/ui.lua"), "@404/ui.lua")()
	local hasArt,art=pcall(homeImage)
	return UI.new({
		tagRevision = "b839344350c069e9576414d032d4283b33be0916",
		tagId = "town", startHome = true, homeArt = hasArt and art or nil,
		tabs = {
			{ name = "Display", toggles = {{"Film grain",true},{"Vignette",false}}, sliders = {{"Brightness",0,100,70,"%"}} },
			{ name = "Sound", toggles = {{"Mute",false}}, sliders = {{"Volume",0,100,60,"%"}} },
			{ name = "Controls", toggles = {{"Invert Y",false}}, sliders = {{"Sensitivity",1,100,40,"%"}} },
		},
	})
end
task.spawn(function()
	opened,window = pcall(openHome)
	readyAt,done = os.clock(),true
end)


local function ease(x)
	x=math.clamp(x,0,1)
	return x*x*(3-2*x)
end
local function signal()
	local rng=Random.new(404)
	local pi,cos,sin=math.pi,math.cos,math.sin
	local white,red=Color3.fromRGB(246,246,246),Color3.fromRGB(255,51,55)
	local function dot(color)
		local p=Instance.new("Frame")
		p.AnchorPoint=Vector2.new(.5,.5)
		p.BorderSizePixel=0
		p.BackgroundColor3=color
		p.BackgroundTransparency=1
		local round=Instance.new("UICorner")
		round.CornerRadius=UDim.new(1,0)
		round.Parent=p
		p.Parent=cover
		return p
	end
	local glyphs={"1001100110011111000100010001","0110100110011001100110010110"}
	local dots,orbit,dust={},{},{}
	for j,digit in {1,2,1} do
		for i=0,27 do
			if glyphs[digit]:sub(i+1,i+1)=="1" then
				local a=i*1.71+j
				local radius=rng:NextNumber(3,7)
				table.insert(dots,{dot(j==2 and red or white),(j-2)*3.45+(i%4-1.5)*.64,
					(math.floor(i/4)-3)*.64,cos(a)*radius,-sin(a)*radius,.014*i+.095*j})
			end
		end
	end
	for i=1,48 do orbit[i]=dot(red) end
	for i=1,88 do
		dust[i]={dot(i%5==0 and red or white),rng:NextNumber(-18,18),rng:NextNumber(-10,10),
			rng:NextNumber(.2,1.05),rng:NextNumber(0,pi*2)}
	end
	local function place(p,x,y,size,alpha,scale)
		p.Position=UDim2.new(.5,x*scale,.5,y*scale)
		local w=math.max(1,size*scale)
		p.Size=UDim2.fromOffset(w,w)
		p.BackgroundTransparency=1-math.clamp(alpha,0,1)
	end
	local start=os.clock()
	while not skipped do
		local now=os.clock()
		local t=now-start
		if done and not opened then break end
		-- Hold the assembled logo if the window is still warming up.
		local release=done and math.max(1.62,readyAt-start+.46) or math.huge
		local exit=now-start-release
		local shrink=ease((exit+.15)/.72)
		local fade=ease((exit-.37)/.61)
		local view=gui.AbsoluteSize
		local fit=math.min(view.X,view.Y*16/9)
		local w=math.round(view.X+(.8*fit-view.X)*shrink)
		local h=math.round(view.Y+(.45*fit-view.Y)*shrink)
		cover.Size=UDim2.fromOffset(w,h)
		cover.BackgroundTransparency=fade
		local scale=fit/25*(1-.41*shrink)
		for _,d in dots do
			local u=math.clamp((t-d[6])/.78,0,1)
			local approach=(1-u)^3
			local fall=ease((exit+.06-d[6]*.64)/.58)
			local x=d[2]+d[4]*approach+1.4*fall
			local y=d[3]+d[5]*approach+4*fall*fall-1.1*shrink
			place(d[1],x,y,.38*(1-fall),ease(u*5)*(1-fall)*(1-fade),scale)
		end
		for i,p in orbit do
			local u=math.clamp((t-.01*(i%4))/.72,0,1)
			local a=i*pi/24-.74*ease(u)
			local radius=4.8*(1-ease(u))
			place(p,cos(a)*radius,sin(a)*radius*.27,.104,ease(u*6)*(1-u)^2,scale)
		end
		for _,d in dust do
			local pulse=.5+.5*sin(d[5]+t*d[4]*2)
			local drift=ease(exit/.84)
			place(d[1],d[2]+sin(d[5]+t)*.22+drift*2,d[3]-t*.17*d[4]+drift*1.5,
				.035+.048*d[4],(.18+.44*pulse)*(1-fade),scale)
		end
		if fade>=1 then break end
		render:Wait()
	end
end
local ok,problem=pcall(signal)
gui:Destroy()
if not ok then warn("[404] Signal",problem) end
while not done do render:Wait() end
if not opened then error(window,0) end
return window
