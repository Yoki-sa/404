-- Signal / 404. A compact halftone loading panel opens into the Home window.
local core = game:GetService("CoreGui")
local introName = "404 Town Intro"
if core:FindFirstChild(introName) then return end
local render = game:GetService("RunService").RenderStepped
local gui = Instance.new("ScreenGui")
gui.Name, gui.DisplayOrder = introName, 1001
gui.Enabled = false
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
local skipped,done,opened,window = false,false,false,nil
cover.Activated:Connect(function() skipped=true end)

local handoff={alpha=0,preparing=true,windowed=true,progress=0}
local timing={assembly=0,transition=0}
local preparingAt=os.clock()
local repo="https://raw.githubusercontent.com/Yoki-sa/404/"
local artRevision="bf38ba9fee08c575946f4410fd9936009c080604"
local uiRevision="ab0cd111a7d59a950029ac3a7cee6704028b3021"
local function image(name)
	local path="404/town-v2/"..name
	if not isfile(path) then
		local data=game:HttpGet(repo..artRevision.."/assets/town/"..name)
		assert(data:sub(1,8)=="\137PNG\r\n\26\n" and data:sub(-8,-5)=="IEND")
		for _,dir in {"404","404/town-v2"} do
			if not isfolder(dir) then pcall(makefolder,dir) end
		end
		writefile(path,data)
	end
	return getcustomasset(path)
end
local halo,haloDone,artDone
local function openHome()
	-- Keep artwork URLs stable and version the window and its editor independently.
	local UI = loadstring(game:HttpGet(repo..uiRevision.."/ui.lua"), "@404/ui.lua")()
	handoff.progress=.12
	return UI.new({
		tagRevision = "ab7de266f7459f9e9e882d154fffa5cccebb2f6e",
		tagId = "town", startHome = true, homeArt = handoff.art, signalIntro = handoff,
		tabs = {
			{ name = "Display", toggles = {{"Film grain",true},{"Vignette",false}}, sliders = {{"Brightness",0,100,70,"%"}} },
			{ name = "Sound", toggles = {{"Mute",false}}, sliders = {{"Volume",0,100,60,"%"}} },
			{ name = "Controls", toggles = {{"Invert Y",false}}, sliders = {{"Sensitivity",1,100,40,"%"}} },
		},
	})
end
local function prepare()
	task.spawn(function()
		local ok,url=pcall(image,"halo.png")
		if ok then halo=url end
		haloDone=true
	end)
	task.spawn(function()
		local ok,url=pcall(image,"home.png")
		if ok then handoff.art=url end
		artDone=true
	end)
	task.spawn(function()
		opened,window = pcall(openHome)
		done = true
	end)
end

local function ease(x)
	x=math.clamp(x,0,1)
	return x*x*(3-2*x)
end
local progressConnection
local function signal()
	local rng=Random.new(404)
	local pi,cos,sin=math.pi,math.cos,math.sin
	local white=Color3.new(1,1,1)
	local lights={}
	local function glow(parent,w,h)
		local g=Instance.new("ImageLabel")
		g.BackgroundTransparency=1
		g.AnchorPoint=Vector2.new(.5,.5)
		g.Position=UDim2.fromScale(.5,.5)
		g.Size=UDim2.fromScale(w,h)
		g.ImageTransparency=1
		g.Parent=parent
		table.insert(lights,g)
		return g
	end
	local haze=glow(cover,.54,.44)
	local function dot(parent)
		local p=Instance.new("Frame")
		p.AnchorPoint=Vector2.new(.5,.5)
		p.BorderSizePixel=0
		p.BackgroundColor3=white
		p.BackgroundTransparency=1
		local round=Instance.new("UICorner")
		round.CornerRadius=UDim.new(1,0)
		round.Parent=p
		p.Parent=parent or cover
		return p
	end
	local glyphs={"1001100110011111000100010001","0110100110011001100110010110"}
	local dots,orbit,dust={},{},{}
	for j,digit in {1,2,1} do
		for i=0,27 do
			if glyphs[digit]:sub(i+1,i+1)=="1" then
				local a=i*1.71+j
				local radius=rng:NextNumber(3,7)
				table.insert(dots,{false,(j-2)*3.45+(i%4-1.5)*.64,
					(math.floor(i/4)-3)*.64,cos(a)*radius,-sin(a)*radius,.014*i+.095*j,
					math.floor(i/4)*8+((j-1)*6+i%4)%8+1})
			end
		end
	end
	for i=1,32 do orbit[i]=dot() end
	local function place(p,x,y,size,alpha,scale)
		p.Position=UDim2.new(.5,x*scale,.5,y*scale)
		local w=math.max(1,size*scale)
		p.Size=UDim2.fromOffset(w,w)
		p.BackgroundTransparency=1-math.clamp(alpha,0,1)
	end
	for _,d in dots do
		d[1]=dot()
		glow(d[1],5.2,5.2)
	end
	-- Sampled from the same 96 px Geist figures as Home's title reveal.
	local figures={
		{
			"..............#.....",
			".............###....",
			"............####....",
			"...........#####....",
			"...........#####....",
			"..........##.###....",
			".........##..###....",
			"........###..###....",
			"........##...###....",
			".......##....###....",
			"......##.....###....",
			".....###.....###....",
			".....##......###....",
			"....##.......###....",
			"...##........###....",
			"..###........###....",
			"..################..",
			".#################..",
			".............###....",
			".............###....",
			".............###....",
			".............###....",
			".............###....",
			"..............#.....",
		},
		{
			"........#####.......",
			"......#########.....",
			".....###....####....",
			"....##........##....",
			"...###.........##...",
			"...##..........##...",
			"...##...........##..",
			"..##............##..",
			"..##............##..",
			"..##............##..",
			"..##............##..",
			"..##............###.",
			"..##............###.",
			"..##............##..",
			"..##............##..",
			"..##............##..",
			"..##............##..",
			"..###...........##..",
			"...##..........###..",
			"...##..........##...",
			"....##........###...",
			"....###......###....",
			".....##########.....",
			".......######.......",
		},
	}
	local panel=Instance.new("CanvasGroup")
	panel.Name="SignalLoader"
	panel.BackgroundTransparency=1
	panel.AnchorPoint=Vector2.new(.5,.5)
	panel.Position=UDim2.fromScale(.5,.5)
	panel.Size=UDim2.fromOffset(480,270)
	panel.Parent=cover
	local zoom=Instance.new("UIScale")
	zoom.Parent=panel
	local bloom=Instance.new("ImageLabel")
	bloom.BackgroundTransparency=1
	bloom.AnchorPoint=Vector2.new(.5,.5)
	bloom.Position=UDim2.fromOffset(240,114)
	bloom.Size=UDim2.fromOffset(430,218)
	bloom.Parent=panel
	local function point(x,y,size,opacity)
		local p=dot(panel)
		p.Position=UDim2.fromOffset(x,y)
		p.Size=UDim2.fromOffset(size,size)
		p.BackgroundTransparency=1-opacity
		return p
	end
	for j,k in {1,2,1} do
		for row,line in figures[k] do
			for col=1,#line do
				if line:sub(col,col)=="#" then
					point(240+(j-2)*84+(col-10.5)*4,114+(row-12.5)*4,3,1)
				end
			end
		end
	end
	local bar={}
	for i=1,64 do bar[i]=point(240+(i-32.5)*4,198,2,.26) end
	local function panelSize(view)
		return math.min(1.3,view.X/1040,view.Y/650)
	end
	local shown=0
	local function loading(dt)
		local z=panelSize(gui.AbsoluteSize)
		if halo and bloom.Image~=halo then bloom.Image=halo end
		bloom.ImageTransparency=.85+.025*cos((os.clock()-preparingAt)*4)
		zoom.Scale=z
		cover.Size=UDim2.fromOffset(math.round(480*z),math.round(270*z))
		shown+=math.max(0,handoff.progress-shown)*(1-math.exp(-dt*14))
		if handoff.progress==1 and shown>.996 then shown=1 end
		for i,p in bar do
			local ink=math.clamp(shown*64-i+1,0,1)
			p.BackgroundTransparency=.74*(1-ink)
			local size=2+ink
			p.Size=UDim2.fromOffset(size,size)
		end
	end
	gui.Enabled=true
	loading(0)
	progressConnection=render:Connect(loading)
	render:Wait()
	handoff.progress=.05
	prepare()
	-- Taper the halftone into the outer corners, leaving black around the mark.
	for row=0,43 do
		if row%8==0 then render:Wait() end
		for col=0,13 do
			local y=row*6+6
			local density=(1-col/14)^2*(.25+.75*(.5+.5*sin(row*.21+col*.28)))
			if ((row*7+col*13)%31)/31<density then
				local x=6+col*6
				point(x,y,2,density*.54)
				point(480-x,270-y,2,density*.54)
			end
		end
	end
	for i=1,48 do
		if i%12==1 then render:Wait() end
		dust[i]={dot(),rng:NextNumber(-18,18),rng:NextNumber(-10,10),
			rng:NextNumber(.2,1.05),rng:NextNumber(0,pi*2)}
	end
	while not done do render:Wait() end
	if not opened then return end
	local deadline=os.clock()+4
	while not (haloDone and artDone and handoff.tagsReady) and os.clock()<deadline do render:Wait() end
	handoff.progress=.93
	if halo then
		for i,g in lights do
			if i%12==0 then render:Wait() end
			g.Image=halo
		end
	end
	local warmed=false
	task.spawn(function()
		pcall(function()
			local textures=handoff.textures
			if halo then table.insert(textures,halo) end
			if handoff.art then table.insert(textures,handoff.art) end
			game:GetService("ContentProvider"):PreloadAsync(textures)
		end)
		warmed=true
	end)
	deadline=os.clock()+2
	while not warmed and os.clock()<deadline do render:Wait() end
	handoff.progress=.97
	handoff.progress=1
	while shown<1 do render:Wait() end
	progressConnection:Disconnect()
	progressConnection=nil
	render:Wait()
	local start=os.clock()
	timing.setup=math.round((start-preparingAt)*1000)
	local previous=0
	local clock=0
	while not skipped do
		local now=os.clock()
		local elapsed=now-start
		local gap=elapsed-previous
		local phase=clock<1.25 and "assembly" or "transition"
		timing[phase]=math.max(timing[phase],math.round(gap*1000))
		clock+=math.min(gap,1/30)
		previous=elapsed
		local t=clock
		local launch=ease(t/.46)
		if panel.Visible then
			panel.GroupTransparency=ease(t/.34)
			zoom.Scale=panelSize(gui.AbsoluteSize)*(1+.74*launch)
			if t>=.34 then panel.Visible=false end
		end
		if launch>=1 then handoff.preparing=false end
		local exit=t-1.53
		local shrink=ease((exit+.28)/.72)
		local fade=ease((exit-.28)/.69)
		local wake=ease((t-.58)/.36)
		local fog=wake*(.62+.38*shrink)
		-- One continuous field: the initial pulse follows the settling dots,
		-- the diagonal wipe releases the same tiles into the Home background.
		handoff.ink=wake*(1-ease((exit-.32)/.53))
		handoff.wave=.176+.104*wake+.355*ease((exit+.24)/.98)
		handoff.band=-.58+1.16*ease((exit+.28)/1.2)
		handoff.lift=.05*shrink
		handoff.resolve=ease((exit-.12)/.57)
		handoff.alpha=ease((exit-.36)/.54)
		local view=gui.AbsoluteSize
		local fit=math.max(1,math.min(view.X,view.Y*16/9))
		local initial=480*panelSize(view)
		local w=math.round(initial+(.8*fit-initial)*launch)
		local h=math.round(w*9/16)
		cover.Size=UDim2.fromOffset(w,h)
		cover.BackgroundTransparency=fog+(1-fog)*fade
		-- Match the centers of Home's three Geist figures, 0.57 em apart.
		local em=fit*.8*192/1440
		local idle=ease((t-.7)/.55)*(1-shrink)
		local scale=fit/31*(1-shrink)*(1+.018*idle*sin(t*3.5))+em*.57/3.45*shrink
		local rise=em*.30*shrink
		local pulse=.96+.04*sin(t*4)
		haze.Position=UDim2.new(.5,0,.5,-rise)
		haze.ImageTransparency=1-.16*ease(t/.82)*(1-fade)*pulse
		for index,d in dots do
			if not d[1] then continue end
			local u=math.clamp((t-d[6]*.42)/.96,0,1)
			local expand=ease(u)
			local approach=.46*sin(pi*expand)
			local rank=handoff.order and handoff.order[d[7]]/64 or .5
			local fall=ease((exit-.19-.026*d[2]-.009*d[3]-.10*rank)/.31)
			if fall>=1 then d[1]:Destroy(); d[1]=nil; continue end
			local x=d[2]+d[4]*approach+fall*(.34+.28*sin(index*1.79))
			local y=d[3]+d[5]*approach+fall*.32*cos(index*2.2)-rise/scale
			local strength=ease((t-.07)/.26)*(1-.32*approach)*(1-fall)*(1-fade)
			local wave=idle*(.5+.5*cos(5*t-.65*d[2]-.18*d[3]))^5
			local unit=fit/72
			local dotScale=unit+(scale-unit)*expand
			place(d[1],x,y-.95*(1-expand),(.34+.045*wave)*(1-.72*fall),strength,dotScale)
			local highlight=math.exp(-((u-.83)^2)*48)+.54*sin(pi*fall)+.8*wave
			lights[index+1].ImageTransparency=1-launch*math.min(1,(.46*pulse+.38*highlight)*strength)
		end
		if t>.82 then
			for _=1,math.min(4,#orbit) do table.remove(orbit):Destroy() end
		end
		for i,p in orbit do
			local u=math.clamp((t-.01*(i%4))/.72,0,1)
			local a=i*pi/16-.74*ease(u)
			local radius=4.8*(1-ease(u))
			place(p,cos(a)*radius,sin(a)*radius*.27,.104,ease(u*6)*(1-u)^2,scale)
		end
		if fade>.96 then
			for _=1,math.min(10,#dust) do table.remove(dust)[1]:Destroy() end
		end
		for _,d in dust do
			local pulse=.5+.5*sin(d[5]+t*d[4]*2)
			local drift=ease(exit/.84)
			place(d[1],d[2]+sin(d[5]+t)*.22+drift*2,d[3]-t*.17*d[4]+drift*1.5,
				.035+.048*d[4],launch*(.18+.44*pulse)*(1-fade),scale)
		end
		if fade>=1 then break end
		render:Wait()
	end
end
local ok,problem=pcall(signal)
if progressConnection then progressConnection:Disconnect() end
if not ok and handoff.progress==0 then done=true; window=problem end
handoff.preparing,handoff.alpha,handoff.ink=false,1,0
gui:Destroy()
if not ok then warn("[404] Signal",problem) end
while not done do render:Wait() end
if not opened then error(window,0) end
window.signalTimingMs=timing
return window
