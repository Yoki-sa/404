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

local handoff={alpha=0,preparing=true,windowed=true,progress=0,paintDriven=true}
local timing={assembly=0,transition=0}
local preparingAt=os.clock()
local repo="https://raw.githubusercontent.com/Yoki-sa/404/"
local artRevision="bf38ba9fee08c575946f4410fd9936009c080604"
local uiRevision="e7b59c240b7e8a53c9810f6874f01eb79100d617"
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
			{ name = "Display", toggles = {{"Film grain",true},{"Vignette",true,function(on) window:setVignette(on) end}}, sliders = {{"Brightness",0,100,70,"%"}} },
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
	handoff.edgeArt=UI.vignette(cover)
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
	local function layer(name,width,height)
		local f=Instance.new("Frame")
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
	-- All particles live on the full window plane. No clipped glyph groups or
	-- static copy of the logo behind the travelling dots.
	local plane,zoom=layer("Signal404",1440*base,810*base)
	local bar,barZoom=layer("LoadingBar",cell*80,cell)
	local grains,progress,lights,orbit,seed={},{},{},{},{}
	local cx,cy=720*base-cell*.5,405*base-cell*.5
	local function move(p,x,y)
		p.Position=UDim2.fromOffset(cx+x,cy+y)
	end
	local function light(x,y)
		local g=Instance.new("ImageLabel")
		g.BackgroundTransparency=1
		g.AnchorPoint=Vector2.new(.5,.5)
		g.Size=UDim2.fromOffset(cell*19,cell*19)
		g.Position=UDim2.fromOffset(720*base+x,405*base+y)
		g.ImageTransparency=1
		g.Parent=plane
		lights[#lights+1]={g,x}
	end
	-- One trajectory per occupied cell of the actual Geist outlines. A
	-- tangential component keeps the out-and-back paths from retracing.
	for digit,ch in {"4","0","4"} do
		local g=data.big[ch]
		local left=(digit-2)*.57-.285
		for col=math.floor(left*em/cell),math.ceil((left+.57)*em/cell)-1 do
			local x=(col+.5)*cell
			local gx=math.floor((x/em-left)*96)-g[1]
			if gx<0 or gx>=g[3] then continue end
			for row=-math.ceil(.4*em/cell),math.ceil(.4*em/cell) do
				local gy=math.floor(((row+.5)*cell/em-(data.asc-.5))*96)-g[2]
				if gy<0 or gy>=g[4] then continue end
				local index=gy*g[3]+gx+1
				local ink=tonumber(g[5]:sub(index,index),16)/15
				if ink<.12 then continue end
				local y=(row+.5)*cell
				local p=point(plane,0,0,ink)
				move(p,.75*x,.75*y-57.6*base)
				local a=rng:NextNumber(0,2*pi)+#grains*2.39996
				local r=math.sqrt(rng:NextNumber(.045,1))
				local dx,dy=cos(a)*r*625*base,sin(a)*r*344*base
				local delay=.074*(x/em+.86)+rng:NextNumber(0,.13)
				local back=.46+rng:NextNumber(0,.22)
				grains[#grains+1]={p,x,y,ink,dx,dy,delay,back,rng:NextNumber(.53,1.15),digit}
				if #grains%25==1 then light(x,y) end
			end
		end
	end
	timing.dotCount=#grains
	for i=1,80 do progress[i]=point(bar,(i-1)*cell,0,.23) end
	for i=1,80 do orbit[i]=point(plane,0,0,0) end
	local previousSize
	local function fit()
		local viewport=workspace.CurrentCamera.ViewportSize
		if previousSize==viewport then return end
		previousSize=viewport
		k,W,H=UI.geometry(viewport,.8)
		cover.Size=UDim2.fromOffset(W,H)
		zoom.Scale=k/base
		if bar.Parent then
			barZoom.Scale=k/base
			bar.Position=UDim2.new(.5,0,.5,81*k)
		end
	end
	-- The first samples of Home's map are visible while its tile renderer
	-- warms up. Crossfade at the same coordinates once that renderer is live.
	local mw,mh,map=data.map[1],data.map[2],data.map[3]
	for i=1,850 do
		local u,v=rng:NextNumber(0,1),rng:NextNumber(0,1)
		local x=math.round((u-.5)*1440*base/cell)*cell
		local y=math.round((v-.5)*810*base/cell)*cell
		if math.abs(x)<235*base and math.abs(y)<135*base then continue end
		local b=string.byte(map,1+math.floor(v*mh)*mw+math.floor(u*mw))
		local density=(b>92 and b-36 or b-35)/90
		if density<.08 then continue end
		local p=point(plane,0,0,0)
		move(p,x,y)
		seed[#seed+1]={p,density,u*14+v*6+rng:NextNumber(0,2.1)}
	end
	local shown,blend,loadClock=0,0,0
	local function loading(dt)
		fit()
		loadClock+=dt
		if done and opened then
			handoff.preparing=false
			blend=math.min(1,blend+dt/.48)
		end
		local f=ease(blend)
		cover.BackgroundTransparency=.68*f
		for _,s in seed do
			local wave=.5+.5*sin(loadClock*2.4+s[3])
			s[1].ImageTransparency=1-(1-f)*(.16+.65*wave)*s[2]
		end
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
			if handoff.edgeArt.Image~="" then table.insert(textures,handoff.edgeArt.Image) end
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
	while shown<1 or blend<1 do render:Wait() end
	progressConnection:Disconnect()
	progressConnection=nil
	local start=os.clock()
	timing.setup=math.round((start-preparingAt)*1000)
	local previous,clock=0,0
	local values={0,0,0}
	while not skipped do
		local elapsed=os.clock()-start
		local gap=elapsed-previous
		local phase=clock<1.68 and "assembly" or "transition"
		timing[phase]=math.max(timing[phase],math.round(gap*1000))
		clock+=math.min(gap,.05)
		previous=elapsed
		local t=clock
		local exit=t-1.95
		local shrink=ease((exit+.18)/.82)
		local resolve=math.clamp((exit-.64)/.68,0,1)
		local fade=ease((exit-.86)/.65)
		local wake=ease(t/.47)
		handoff.ink=wake*(1-ease((exit-.32)/.62))
		handoff.wave=.18+.17*ease(t/.86)+.29*ease((exit+.24)/.98)
		handoff.band=-.58+1.16*ease((exit+.28)/1.2)
		handoff.lift=.04*shrink
		handoff.alpha=fade
		fit()
		cover.BackgroundTransparency=.68+.32*shrink
		if shrink>=1 and handoff.dock then
			handoff.dock()
			handoff.dock=nil
		end
		if bar.Parent then
			for i,p in progress do
				local u=ease((t-.115*(i-1)/79)/.22)
				p.ImageTransparency=u
				p.Position=UDim2.fromOffset((i-1)*cell,-cell*2*u)
			end
			if t>=.34 then bar:Destroy() end
		end
		-- Shared angular motion, independent launch, radius, bend and arrival.
		-- Smoothstep on both sides means zero velocity at launch and landing.
		local scatter=t<1.71
		-- After landing, transform the entire grid about one origin. Rounding
		-- 1,500 separate offsets while shrinking made the strokes shimmer.
		zoom.Scale=k/base*(1-shrink/3)
		plane.Position=UDim2.new(.5,0,.5,-57.6*k*shrink)
		UI.resolveTitle(resolve,values)
		handoff.paint(values)
		for _,d in grains do
			local p,x,y=d[1],d[2],d[3]
			if scatter then
				local s=t-d[7]
				if s<=0 or s>.56+d[8]+.05 then continue end
				local out=ease(s/.56)
				local back=ease((s-.56)/d[8])
				local spread=out*(1-back)
				local bend=spread*(1-2*ease(s/1.13))*d[9]
				local weight=(.75+.25*back)*(1-spread)
				local px=x*weight+d[5]*spread-d[6]*bend
				local py=y*weight+d[6]*spread+.36*d[5]*bend-57.6*base*(1-out)
				move(p,px,py)
			elseif resolve>0 and not d[11] then
				-- Home fills the spaces first. The existing dot centers then
				-- soften into the type without a brightness dip or a hard cut.
				local fill=values[d[10]]
				p.ImageTransparency=1-d[4]*(1-fill*fill)
				d[11]=fill>=1
			end
		end
		local glow=ease((t-.91)/.66)*(1-ease((exit-.25)/.94))
		for _,v in lights do
			local glint=(.5+.5*cos(t*5-3*v[2]/em))^4
			v[1].ImageTransparency=1-glow*(.21+.22*glint)
		end
		local spin=ease(t/1.44)
		for i,p in orbit do
			local a=i*pi/40-spin*1.4
			local r=base*(345-175*spin)
			move(p,cos(a)*r,sin(a)*r*.38)
			p.ImageTransparency=1-.55*sin(pi*spin)^2
		end
		if resolve>=1 then plane.Visible=false end
		if fade>=1 then break end
		render:Wait()
	end
end
local ok,problem=pcall(signal)
if progressConnection then progressConnection:Disconnect() end
if not ok and handoff.progress==0 then done=true; window=problem end
handoff.preparing,handoff.alpha,handoff.ink=false,1,0
if handoff.dock then handoff.dock() end
gui:Destroy()
if not ok then warn("[404] Signal",problem) end
while not done do render:Wait() end
if not opened then error(window,0) end
window.signalTimingMs=timing
return window
