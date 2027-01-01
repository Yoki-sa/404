-- Signal / 404. One window and one grid from loading to Home.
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
local uiRevision="c47b0761fc3d038412466207db2ce0396e4c6850"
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
local UI,halo,haloDone,artDone
local function openHome()
	-- Keep artwork URLs stable and version the window and its editor independently.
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
	UI=loadstring(game:HttpGet(repo..uiRevision.."/ui.lua"), "@404/ui.lua")()
	local rng=Random.new(404)
	local pi,cos,sin=math.pi,math.cos,math.sin
	local assets=UI.signalAssets()
	local data=assets.data
	local k,W,H,C=UI.geometry(workspace.CurrentCamera.ViewportSize,.8)
	-- Keep the same grid as Home. On a very small viewport, sample at
	-- design resolution and scale down instead of dropping letter strokes.
	local base=math.max(k,.8)
	local cell=math.max(C,4)
	local em=288*base
	local offset=data.dots["c"..cell]
	local rect=Vector2.new(offset[1],offset[2])
	local size=Vector2.new(cell,cell)
	local function layer(name,width,height,group)
		local f=Instance.new(group and "CanvasGroup" or "Frame")
		f.Name=name
		f.BackgroundTransparency=1
		f.AnchorPoint=Vector2.new(.5,.5)
		f.Position=UDim2.fromScale(.5,.5)
		f.Size=UDim2.fromOffset(math.round(width),math.round(height))
		f.Parent=cover
		local zoom=Instance.new("UIScale")
		zoom.Parent=f
		return f,zoom
	end
	local function point(parent,x,y,alpha)
		local p=Instance.new("ImageLabel")
		p.BackgroundTransparency=1
		p.Image=assets.image
		p.ResampleMode=Enum.ResamplerMode.Pixelated
		p.ImageRectOffset,p.ImageRectSize=rect,size
		p.ImageTransparency=1-alpha
		p.Size=UDim2.fromOffset(cell,cell)
		p.Position=UDim2.fromOffset(x,y)
		p.Parent=parent
		return p
	end
	local mark,zoom=layer("Signal404",2.2*em,1.32*em,true)
	local bar,barZoom=layer("LoadingBar",cell*80,cell,true)
	local columns,progress,lights,orbit,dust={},{},{},{},{}
	local count=0
	-- Resample the actual Home glyphs at the control grid's pitch. Move
	-- columns as units so the number of dots doesn't dictate the frame cost.
	for digit,ch in {"4","0","4"} do
		local g=data.big[ch]
		local left=(digit-2)*.57-.285
		for col=math.floor(left*em/cell),math.ceil((left+.57)*em/cell)-1 do
			local x=(col+.5)*cell
			local gx=math.floor((x/em-left)*96)-g[1]
			if gx<0 or gx>=g[3] then continue end
			local strip
			for row=-math.ceil(.4*em/cell),math.ceil(.4*em/cell) do
				local gy=math.floor(((row+.5)*cell/em-.355)*96)-g[2]
				if gy<0 or gy>=g[4] then continue end
				local index=gy*g[3]+gx+1
				local ink=tonumber(g[5]:sub(index,index),16)/15
				if ink<.12 then continue end
				if not strip then
					strip=Instance.new("Frame")
					strip.BackgroundTransparency=1
					strip.Size=UDim2.fromOffset(cell,1)
					strip.Position=UDim2.new(.5,col*cell,.5,0)
					strip.Parent=mark
					table.insert(columns,{strip,col*cell,x/em})
				end
				point(strip,0,row*cell,ink)
				count+=1
			end
		end
	end
	timing.dotCount=count
	for i=1,80 do progress[i]=point(bar,(i-1)*cell,0,.23) end
	local previousSize
	local function fit()
		local viewport=workspace.CurrentCamera.ViewportSize
		if previousSize==viewport then return end
		previousSize=viewport
		k,W,H=UI.geometry(viewport,.8)
		cover.Size=UDim2.fromOffset(W,H)
		zoom.Scale,barZoom.Scale=.75*k/base,k/base
		mark.Position=UDim2.new(.5,0,.5,-57.6*k)
		bar.Position=UDim2.new(.5,0,.5,81*k)
	end
	local shown=0
	local function loading(dt)
		fit()
		shown+=math.max(0,handoff.progress-shown)*(1-math.exp(-dt*14))
		if handoff.progress==1 and shown>.996 then shown=1 end
		for i,p in progress do
			p.ImageTransparency=.77*(1-math.clamp(shown*80-i+1,0,1))
		end
	end
	loading(0)
	gui.Enabled=true
	progressConnection=render:Connect(loading)
	render:Wait()
	handoff.progress=.05
	prepare()
	-- Small pools of light under the strokes, with the gaps left dark.
	for i=1,#columns,5 do
		local strip=columns[i][1]
		local points=strip:GetChildren()
		for j=1,#points,6 do
			local g=Instance.new("ImageLabel")
			g.BackgroundTransparency=1
			g.AnchorPoint=Vector2.new(.5,.5)
			g.Size=UDim2.fromOffset(cell*18,cell*18)
			g.Position=UDim2.fromOffset(cell*.5,points[j].Position.Y.Offset+cell*.5)
			g.ImageTransparency=1
			g.Parent=strip
			table.insert(lights,{g,columns[i][3]})
		end
	end
	local field,fieldZoom=layer("SignalDust",1440*base,810*base,false)
	fieldZoom.Scale=k/base
	for i=1,96 do
		local x,y=rng:NextNumber(-690,690),rng:NextNumber(-380,380)
		if math.abs(x)<235 and math.abs(y)<155 then continue end
		local p=point(field,(720+x)*base,(405+y)*base,.32)
		dust[#dust+1]={p,x,y,rng:NextNumber(0,pi*2)}
	end
	for i=1,80 do orbit[i]=point(field,0,0,0) end
	while not done do render:Wait() end
	if not opened then return end
	local deadline=os.clock()+4
	while not (haloDone and artDone and handoff.tagsReady) and os.clock()<deadline do render:Wait() end
	handoff.progress=.93
	if halo then
		for _,v in lights do v[1].Image=halo end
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
	handoff.preparing=false
	handoff.progress=.97
	render:Wait()
	render:Wait()
	handoff.progress=1
	while shown<1 do render:Wait() end
	progressConnection:Disconnect()
	progressConnection=nil
	local start=os.clock()
	timing.setup=math.round((start-preparingAt)*1000)
	local previous,clock=0,0
	while not skipped do
		local elapsed=os.clock()-start
		local gap=elapsed-previous
		local phase=clock<1.25 and "assembly" or "transition"
		timing[phase]=math.max(timing[phase],math.round(gap*1000))
		clock+=math.min(gap,1/30)
		previous=elapsed
		local t=clock
		local exit=t-1.53
		local launch=ease(t/.84)
		local shrink=ease((exit+.28)/.72)
		local fade=ease((exit-.28)/.69)
		local wake=ease(t/.68)
		handoff.ink=wake*(1-ease((exit-.32)/.53))
		handoff.wave=.176+.104*wake+.355*ease((exit+.24)/.98)
		handoff.band=-.58+1.16*ease((exit+.28)/1.2)
		handoff.lift=.04*shrink
		handoff.resolve=ease((exit-.12)/.57)
		handoff.alpha=ease((exit-.36)/.54)
		fit()
		fieldZoom.Scale=k/base
		cover.BackgroundTransparency=wake*(.62+.38*shrink)
		bar.GroupTransparency=ease(t/.38)
		local swell=launch*(1-shrink)
		-- The assembly peaks at native grid pitch, then lands at Home's 192 px em.
		zoom.Scale=k/base*(.75+.25*launch-shrink/3)
		mark.Position=UDim2.new(.5,0,.5,-57.6*k*(1-swell))
		mark.GroupTransparency=ease((exit-.18)/.52)
		for _,c in columns do
			local u=ease((t-.18*(c[3]+.9))/.71)
			local flow=sin(pi*u)
			local release=ease((exit-.14-.15*c[3])/.44)
			c[1].Position=UDim2.new(.5,c[2]+base*(flow*16*sin(6*c[3])+release*12),.5,
				base*(flow*29*cos(5*c[3])+release*6*sin(17*c[3])))
		end
		for _,v in lights do
			local glint=(.5+.5*cos(t*5-3*v[2]))^4
			v[1].ImageTransparency=1-wake*(.22+.27*glint)
		end
		local spin=ease(t/1.04)
		for i,p in orbit do
			local a=i*pi/40-spin*1.4
			local r=base*(330-185*spin)
			p.Position=UDim2.fromOffset(720*base+cos(a)*r,405*base+sin(a)*r*.38)
			p.ImageTransparency=1-.66*sin(pi*spin)^2
		end
		for _,d in dust do
			d[1].Position=UDim2.fromOffset((720+d[2]+sin(d[4]+t)*9*launch)*base,(405+d[3]-t*10)*base)
			d[1].ImageTransparency=1-(.32-.25*sin(d[4]+t*2)*launch)*(1-fade)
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
