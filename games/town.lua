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

local handoff={alpha=0,preparing=true,windowed=true,progress=0,paintDriven=true}
local timing={assembly=0,transition=0}
local preparingAt=os.clock()
local repo="https://raw.githubusercontent.com/Yoki-sa/404/"
local artRevision="bf38ba9fee08c575946f4410fd9936009c080604"
local uiRevision="eede7b6f2cb62f188cdedd9a0873dfed13b9d39c"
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
	local data=assets.data
	local edgeCell=data.dots.c4
	handoff.edgeArt=UI.vignette(cover,assets.image,Vector2.new(edgeCell[1],edgeCell[2]))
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
	local grains,lights,orbit,seed={},{},{},{}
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
	-- Use the title particles themselves to sample an extruded square ring.
	-- Each opposing pair of faces shares its samples, so even an edge-on
	-- pose needs no extra image instances or per-frame depth sort.
	local count=#grains
	local n=math.floor(math.sqrt(count*.83))
	local hole=math.round(n*.27)
	if (n-hole)%2~=0 then hole+=1 end
	local aperture=hole/n
	local mesh={}
	for j=1,n do
		for i=1,n do
			local x,y=(2*i-1)/n-1,(2*j-1)/n-1
			if math.max(math.abs(x),math.abs(y))>aperture then
				mesh[#mesh+1]={x,y,.205,0}
			end
		end
	end
	local remaining=count-#mesh
	for i=0,remaining-1 do
		local axis=i%2+1
		local row=math.floor(i/2)
		local lane=row%(n+hole)
		local inside=lane>=n
		local along=(2*(inside and lane-n or lane)+1)/n-(inside and aperture or 1)
		local depth=.41*((math.floor(row/(n+hole))+.5)/math.ceil(remaining/(2*(n+hole)))-.5)
		mesh[#mesh+1]={along,inside and -aperture or 1,depth,axis}
	end
	local input=game:GetService("UserInputService")
	local caption=Instance.new("TextLabel")
	caption.Name="LoadingCaption"
	caption.AnchorPoint=Vector2.new(.5,.5)
	caption.BackgroundTransparency=1
	caption.Text="Loading"
	caption.FontFace=assets.sans
	caption.TextColor3=Color3.fromRGB(211,211,211)
	caption.Parent=cover
	local yaw,pitch,speed=.14,-.19,1.36
	local dragging,lastX,lastY,lastTime,pressed
	local interactive=true
	local function pointerOffset(x,y)
		local view=workspace.CurrentCamera.ViewportSize
		return (x-view.X*.5)/k,(y-view.Y*.5)/k+28
	end
	cover.InputBegan:Connect(function(e)
		local kind=e.UserInputType
		if kind~=Enum.UserInputType.MouseButton1 and kind~=Enum.UserInputType.Touch then return end
		local x,y=pointerOffset(e.Position.X,e.Position.Y)
		pressed=interactive and x*x+y*y<132^2
		if pressed then
			dragging,lastX,lastY,lastTime=e,x,y,os.clock()
			speed=0
		end
	end)
	cover.Activated:Connect(function()
		if not pressed then skipped=true end
		pressed=false
	end)
	local function project(dt)
		local m=input:GetMouseLocation()
		local x,y=pointerOffset(m.X,m.Y)
		local hover=math.max(0,1-(x*x+y*y)/95000)
		if dragging then
			local state=dragging.UserInputState
			if state==Enum.UserInputState.End or state==Enum.UserInputState.Cancel or os.clock()-lastTime>5 then
				if os.clock()-lastTime<.18 then speed=4.6 end
				dragging=nil
			else
				if dragging.UserInputType==Enum.UserInputType.Touch then
					x,y=pointerOffset(dragging.Position.X,dragging.Position.Y)
				end
				local delta=(x-lastX)*.014
				yaw+=delta
				pitch=math.clamp(pitch-(y-lastY)*.012,-1.05,1.05)
				speed=math.clamp(delta/math.max(dt,.008),-6,6)
				lastX,lastY=x,y
			end
		else
			speed+=(1.36-.55*hover-speed)*(1-math.exp(-dt*3))
			yaw+=speed*dt
			pitch+=(-.19+.12*sin(yaw*1.7)-hover*y*.003-pitch)*(1-math.exp(-dt*6))
		end
		local a,b,c,s=cos(yaw),sin(yaw),cos(pitch),sin(pitch)
		local vx,vy,vz=-b*c,s,a*c
		local fx,fy,fz=vx<0 and -1 or 1,vy<0 and -1 or 1,vz<0 and -1 or 1
		local roll=.235+.065*sin(yaw)
		local cr,sr=cos(roll),sin(roll)
		-- Yaw and pitch are common to every point. Apply the final roll
		-- after projection so the square keeps its characteristic slant.
		for i,q in mesh do
			local x,y,z,axis=q[1],q[2],q[3],q[4]
			local normal,shade
			if axis==0 then
				z*=fz
				normal=math.abs(vz)
				shade=.99
			else
				if axis==1 then x,y=y*fx,x else y*=fy end
				normal=math.abs(axis==1 and vx or vy)
				shade=axis==1 and .58 or .75
				if q[2]<0 then
					-- Clip inner walls against the near opening.
					local t=(.205-fz*z)/math.max(.0001,math.abs(vz))
					if math.max(math.abs(x+vx*t),math.abs(y+vy*t))>aperture then normal=0 end
					shade=.4
				end
			end
			local u,v=a*x+b*z,c*y-s*(a*z-b*x)
			local depth=vx*x+vy*y+vz*z
			local radius=91*base*(1+.06*depth)
			local d=grains[i]
			d.sx,d.sy=radius*(u*cr-v*sr),radius*(u*sr+v*cr)-28*base
			d.opacity=math.clamp(shade*ease(normal/.31)*(.91+.13*depth),0,1)
			move(d[1],d.sx,d.sy)
			d[1].ImageTransparency=1-d.opacity
		end
	end
	for i=1,80 do orbit[i]=point(plane,0,0,0) end
	local previousSize
	local function fit()
		local viewport=workspace.CurrentCamera.ViewportSize
		if previousSize==viewport then return end
		previousSize=viewport
		k,W,H=UI.geometry(viewport,.8)
		cover.Size=UDim2.fromOffset(W,H)
		zoom.Scale=k/base
		caption.Position=UDim2.new(.5,0,.5,122*k)
		caption.Size=UDim2.fromOffset(180*k,math.max(22,28*k))
		caption.TextSize=math.max(12,17*k)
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
	local blend,loadClock=0,0
	local function loading(dt)
		fit()
		loadClock+=math.min(dt,.05)
		project(math.min(dt,.05))
		caption.TextTransparency=.18-.12*cos(loadClock*3)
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
	while not skipped and (blend<1 or loadClock<2.2 or dragging) do render:Wait() end
	interactive=false
	progressConnection:Disconnect()
	progressConnection=nil
	local captionAlpha=caption.TextTransparency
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
		caption.TextTransparency=captionAlpha+(1-captionAlpha)*ease(t/.28)
		caption.Visible=t<.28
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
				local px=d.sx*(1-out)+x*back+d[5]*spread-d[6]*bend
				local py=d.sy*(1-out)+y*back+d[6]*spread+.36*d[5]*bend
				move(p,px,py)
				if s<.61 then p.ImageTransparency=1-(d.opacity+(d[4]-d.opacity)*out) end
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
