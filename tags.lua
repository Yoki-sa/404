-- 404 / Tags. Override with getgenv().Tags404Relay before loading the UI.
local RELAY = "wss://four-tags.four-tags-404.workers.dev"
local Players = game:GetService("Players")
local me = Players.LocalPlayer
local offset = UDim2.fromOffset
local white = Color3.new(1,1,1)
local colors = {}
for i, hex in {"FFFFFF","82ACFF","64E3E7","85EDAC","FFD479","FF9966","FF83BE","B997FF"} do
	colors[i] = Color3.fromHex(hex)
end
local options = {
	{}, -- Reserved for the fixed title in older clients.
	{"Layout", "Badge", "Center", "Name first", "Slim"},
	{"Detail", "Dots", "Corners", "Bar", "Plain"},
	{"Shape", "Sharp", "Round", "Pill"},
	{"Fill", "Dark", "Tint", "Glass", "Fade"},
	{}, -- Reserved for the retired icon.
	{"Font", "Sans", "Heavy", "Tech", "Mono"},
	{"Motion", "Still", "Shine", "Pulse", "RGB"},
	{"Gradient", "Off", "On"}, {"Glow", "Off", "On"},
	{"Size", "Small", "Normal", "Large"},
	{"Opacity", "40%", "65%", "85%", "100%"},
	{"Speed", "Slow", "Normal", "Fast"},
	{"Angle", "0°", "45°", "90°", "135°"},
}
local function make(class, parent, props)
	local obj = Instance.new(class)
	for key, value in props do obj[key] = value end
	obj.Parent = parent
	return obj
end

-- The two legacy palette digits now carry layout and trim. The exact colours
-- already travel in the last twelve characters of the v2 style.
local function normalize(s)
	s[1],s[6]=1,1
	if s[2]>4 or s[3]>4 then s[2],s[3]=1,1 end
	return s
end

local function card(parent,A,player,s,instant,scale,order)
	local a,b=Color3.fromHex(s[15]),Color3.fromHex(s[16])
	if s[9]==1 then b=a end
	local speed=({.65,1,1.55})[s[13]]
	local opacity=({.4,.65,.85,1})[s[12]]*(s[5]==3 and .58 or 1)
	local angle=(s[14]-1)*45
	local layout,trim=s[2],s[3]
	local centered,compact=layout==2,layout==4
	local name="@"..player.Name
	local title="404 USER"
	local first,second=title,name
	if layout==3 then first,second=name,title end
	local font=({A.num,Font.fromEnum(Enum.Font.GothamBold),Font.fromEnum(Enum.Font.Code),Font.fromEnum(Enum.Font.RobotoMono)})[s[7]]
	local pad=s[4]==3 and 19 or 14
	local H=compact and 36 or 56
	local reserve=trim==1 and not centered and not compact and 27 or 0
	local W=compact and 140 or math.clamp(#name*8+2*pad+reserve,180,226)
	local root=make("Frame",parent,{Size=offset(W,H),BackgroundTransparency=1,BorderSizePixel=0,
		Position=UDim2.fromScale(.5,.5),AnchorPoint=Vector2.new(.5,.5)})
	make("UIScale",root,{Scale=(scale or 1)*({.83,1,1.17})[s[11]]})
	local tile=make("Frame",root,{Size=UDim2.fromScale(1,1),BorderSizePixel=0,
		BackgroundColor3=s[5]==2 and a:Lerp(Color3.new(),.88) or Color3.new()})
	local radius=({0,9,H/2})[s[4]]
	make("UICorner",tile,{CornerRadius=UDim.new(0,radius)})
	local edge=make("UIStroke",tile,{Color=white,Thickness=1})
	local glow
	if s[10]==2 then
		local aura=make("Frame",root,{Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
		make("UICorner",aura,{CornerRadius=UDim.new(0,radius)})
		glow=make("UIStroke",aura,{Thickness=4,Color=a})
	end
	if s[5]==4 then make("UIGradient",tile,{Transparency=NumberSequence.new(0,.68)}) end
	local gradients={make("UIGradient",edge,{})}
	local accents,lines,mist={},{},{}
	local function threshold(x,y)
		return order and (order[y%8*8+x%8+1]+.5)/64 or ((x*13+y*23)%29+.5)/29
	end
	local function bar(x,y,w,h,lum)
		local obj=make("Frame",tile,{Position=offset(x,y),Size=offset(w,h),BackgroundColor3=white,BorderSizePixel=0})
		table.insert(accents,{obj,lum,x/W})
	end
	if trim==1 then
		-- A miniature crop of Home's fog. Fade to black before the type.
		local cols=compact and 6 or 10
		local rows=compact and 7 or 11
		for y=0,rows-1 do for x=0,cols-1 do
			local dy=(y-(rows-1)/2)*4
			local u,v=1-x/cols,1-math.abs(dy)/(H*.5)
			local noise=A.map[(y*3+12)*A.mw+1+x*4]
			local density=(.32+.68*noise)*u*(.45+.55*v)
			local px=W-10-x*4
			if threshold(x,y)<density then
				local inset=math.max(0,radius-W+px+4)
				local edgeY=math.max(0,math.abs(dy)+2-H/2+radius)
				if inset*inset+edgeY*edgeY>radius*radius then continue end
				local dot=make("ImageLabel",tile,{Image=A.img.dots,BackgroundTransparency=1,
					ImageRectOffset=A.dots.c4,ImageRectSize=Vector2.new(4,4),Size=offset(4,4),
					Position=offset(px,H/2+dy-2)})
				table.insert(mist,{dot,(.22+.68*u)*v,px/W})
			end
		end end
		if not compact then
			local start=centered and W/2-10 or pad
			bar(start,28,20,1,.52)
		end
	elseif trim==2 then
		local inset=math.max(4,math.floor(radius*.45))
		for _,x in {inset,W-inset-1} do
			for _,y in {inset,H-inset-1} do
				bar(x<W/2 and x or x-8,y,9,1,.92)
				bar(x,y<H/2 and y or y-5,1,6,.92)
			end
		end
	elseif trim==3 then
		bar(pad-7,H/2-8,2,16,1)
	end
	local function line(str,x,y,width,face,size,lum,center)
		local obj=make("TextLabel",tile,{Position=offset(x,y-10),Size=offset(width,20),BackgroundTransparency=1,
			Text=str,TextSize=size,FontFace=face,TextColor3=white,
			TextXAlignment=center and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left,
			TextTruncate=Enum.TextTruncate.AtEnd})
		if str==name and #name*size*.61>width then
			obj.TextScaled=true
			make("UITextSizeConstraint",obj,{MinTextSize=10,MaxTextSize=size})
		end
		if lum==1 then table.insert(gradients,make("UIGradient",obj,{})) end
		table.insert(lines,{obj,lum,x,y,width,size,center})
	end
	local left=pad
	local width=W-left-pad-reserve
	line(first,left,compact and H/2 or 16,width,font,15,1,centered or compact)
	if not compact then line(second,left,40,width,second==title and A.num or A.sans,13,.68,centered) end
	local function tint(c,d)
		local seq=ColorSequence.new(c,d)
		for _,g in gradients do g.Color=seq;g.Rotation=angle end
		for _,v in accents do v[1].BackgroundColor3=c:Lerp(d,v[3]) end
		for _,v in mist do v[1].ImageColor3=c:Lerp(d,v[3]) end
		if glow then glow.Color=c end
	end
	tint(a,b)
	local dots={}
	if not instant then
		local grid={}
		local cols,rows=math.floor(W/4),math.floor(H/4)
		for _,v in lines do
			local str,size=v[1].Text,v[6]
			local x=v[3]
			if v[7] then
				local span=0
				for _,code in utf8.codes(str) do span+=(A.adv[code] or .6)*size end
				x+=math.max(0,(v[5]-span)/2)
			end
			for _,code in utf8.codes(str) do
				local points=A.points("glyphs",code)
				for i=1,#points,3 do
					local col=math.floor((x+points[i]*size/15)/4)
					local row=math.floor((v[4]+size*.34+points[i+1]*size/15)/4)
					if col>=0 and col<cols and row>=0 and row<rows then
						local key=row*cols+col
						grid[key]=(grid[key] or 0)+points[i+2]/6
					end
				end
				x+=(A.adv[code] or .6)*size
			end
		end
		for y=0,rows-1 do for x=0,cols-1 do
			local rim=x==0 or x==cols-1 or y==0 or y==rows-1
			local rank=threshold(x,y)
			local lum=grid[y*cols+x] or (rim and rank<.48 and .54 or (rank<.065 and .22 or 0))
			if lum>0 then
				local dot=make("ImageLabel",root,{BackgroundTransparency=1,Image=A.img.dots,
					ImageRectOffset=A.dots.s4,ImageRectSize=Vector2.new(4,4),Size=offset(4,4),
					Position=offset(x*4,y*4),ImageColor3=a:Lerp(b,x/cols),ZIndex=2})
				table.insert(dots,{dot,math.min(lum,1),.36*x/cols+.006*y+.12*rank,x*4,y*4,rank})
			end
		end end
	end
	local function ease(t)
		t=math.clamp(t,0,1)
		return t*t*(3-2*t)
	end
	-- Home warms with the window, then fades in without allocating a second
	-- full set of reveal particles. Style changes still render immediately.
	local age,last=instant=="fade" and .32 or instant and 2 or 0,-1
	local shine=ColorSequence.new({ColorSequenceKeypoint.new(0,a),ColorSequenceKeypoint.new(.5,white),ColorSequenceKeypoint.new(1,b)})
	local function frame(dt)
		if not dots and s[8]==1 then return end
		age+=dt*speed
		if age-last<speed/30 then return end
		last=age
		if dots then
			local reveal=ease((age-.48)/.56)
			tile.BackgroundTransparency=1-ease((age-.25)/.65)*opacity
			edge.Transparency=1-reveal*(trim==2 and .22 or trim==3 and .34 or .24)
			for _,v in mist do v[1].ImageTransparency=1-v[2]*ease((age-.24-v[3]*.37)/.45) end
			for _,v in accents do v[1].BackgroundTransparency=1-reveal*v[2] end
			for _,v in lines do v[1].TextTransparency=1-v[2]*ease((age-(v[2]==1 and .55 or .69))/.46) end
			if glow then glow.Transparency=1-.2*reveal end
			for _,d in dots do
				local t=age-d[3]
				local drift=1-ease(t/.42)
				local flash=math.exp(-((t-.39)^2)*90)
				d[1].Position=offset(d[4]+math.round((10+12*d[6])*drift),d[5]+math.round((d[6]-.5)*8*drift))
				if t>.32 and not d[7] then
					d[1].ImageRectOffset=A.dots.h4
					d[7]=true
				end
				d[1].ImageTransparency=1-math.min(1,d[2]*(1+.6*flash))*ease(t/.18)*(1-ease((t-.43)/.48))
			end
			if age>1.5 then
				for _,d in dots do d[1]:Destroy() end
				dots=nil
			end
		elseif s[8]==2 then
			local pos=(1-math.cos(age*2.6))*.5
			for _,g in gradients do g.Color=shine; g.Offset=Vector2.new((pos*2-1)*math.cos(math.rad(angle)),(pos*2-1)*math.sin(math.rad(angle))) end
		elseif s[8]==3 then edge.Transparency=.28+.26*math.sin(age*3)
		elseif s[8]==4 then tint(Color3.fromHSV(age*.12%1,.55,1),Color3.fromHSV((age*.12+.22)%1,.55,1)) end
	end
	frame(0)
	return frame,root
end

local function decode(msg: string)
	if #msg==10 then
		local a,b=colors[tonumber(msg:sub(2,2))],colors[tonumber(msg:sub(3,3))]
		if not a or not b then return end
		msg=msg:sub(1,1).."11"..msg:sub(4).."2421"..a:ToHex()..b:ToHex()
	end
	if #msg~=26 or not msg:sub(15):match("^%x+$") or not msg:sub(1,14):match("^[1-4][1-8][1-8][1-3][1-4][1-3][1-4][1-4][12][12][1-3][1-4][1-3][1-4]$") then return end
	local result={}
	for i=1,14 do result[i]=tonumber(msg:sub(i,i)) end
	result[15],result[16]=msg:sub(15,20),msg:sub(21)
	return normalize(result)
end

return function(id,A,gui,edit,order)
	local env=getgenv and getgenv() or _G
	local url=env.Tags404Relay or RELAY
	local path="404/tags-v2.txt"
	local profile=env.TagProfile404v2
	if not profile then
		profile={style=decode("11811111112421FFFFFFB997FF"),flags="111",version=0}
		local ok=pcall(function()
			if isfile and isfile(path) then
				local raw=readfile(path)
				local style=decode(raw:sub(4))
				assert(#raw==29 and raw:match("^[01][01][01]") and style)
				profile.flags,profile.style=raw:sub(1,3),style
			end
		end)
		if not ok then profile.flags="011"; profile.error=true end
		env.TagProfile404v2=profile
	end
	local settings=normalize(profile.style)
	local function save()
		profile.version+=1
		profile.error=not pcall(function()
			if not isfolder("404") then makefolder("404") end
			writefile(path,profile.flags..table.concat(settings))
		end)
	end
	local share,selfTag,others=false,true,true
	local status="Sharing off"
	local alive,connecting=true,false
	local socket,room,mine,hash,connect
	local nextTry,lastSend,lastAck,retry=0,0,0,2
	local peers,keys,plates={},{},{}
	local pending=false
	-- Both local copies share the same style. Keep the hit target on the
	-- scaled card, not on the surrounding transparent billboard or frame.
	local home={}
	local function ownButton(root,localCopy)
		if not edit then return end
		local button=make("TextButton",root,{Name="EditMyTag",Text="",BackgroundTransparency=1,
			Size=UDim2.fromScale(1,1),AutoButtonColor=false,Active=true,ZIndex=4})
		local rule=make("ImageLabel",button,{BackgroundTransparency=1,Image=A.img.dots,
			ImageRectOffset=Vector2.new(0,510),ImageRectSize=Vector2.new(root.Size.X.Offset-32,1),
			Position=UDim2.new(0,16,1,-2),Size=UDim2.new(1,-32,0,1),Visible=false,ZIndex=5})
		local function hover(v)
			rule.Visible=v
			if localCopy then home.hover=v end
		end
		button.MouseEnter:Connect(function() hover(true) end)
		button.MouseLeave:Connect(function() hover(false) end)
		button.Activated:Connect(function()
			if not alive or not button.Parent then return end
			hover(false)
			edit()
		end)
	end
	local function mount(host,k)
		local initial=not home.root
		if home.root then home.root:Destroy() end
		home.host,home.scale,home.hover,home.code=host,k,false,table.concat(settings)
		home.step,home.root=card(host,A,me,settings,initial and "fade" or true,k,order)
		home.root.AnchorPoint=Vector2.new(0,1)
		home.root.Position=UDim2.fromScale(0,1)
		ownButton(home.root,true)
	end
	local function clear(player)
		local p=plates[player]
		if p then p.gui:Destroy(); plates[player]=nil end
	end
	local function disconnect()
		local ws=socket
		socket=nil
		table.clear(peers)
		for player in plates do if player~=me then clear(player) end end
		if ws then pcall(function() ws:Close() end) end
	end
	local function lost()
		nextTry=os.clock()+retry
		retry=math.min(60,retry*2)
		status="Disconnected / retrying"
		disconnect()
	end
	local function send()
		pending=false
		lastSend=os.clock()
		if not pcall(function() socket:Send(mine..table.concat(settings)) end) then lost() end
	end
	local function configure()
		url=env.Tags404Relay or RELAY
		if type(url)~="string" or not url:match("^wss://[%w.-]+$") then return "Relay URL missing" end
		if game.JobId=="" then return "Requires a live server" end
		local lib=WebSocket or env.WebSocket or env.websocket
		connect=lib and (lib.connect or lib.new)
		if not connect then return "WebSocket unavailable" end
		local crypto=crypt or env.crypt
		if not crypto or not crypto.hash then return "SHA-256 unavailable" end
		local function digestOf(data)
			local digest: string=crypto.hash(data,"sha256"):lower()
			assert(#digest==64 and digest:match("^%x+$"))
			return digest:sub(1,32)
		end
		local salt="tags404/v1/"..game.JobId.."/"..id
		room=digestOf(salt)
		local function key(player) return digestOf(salt.."/"..player.UserId) end
		mine=key(me)
		hash=key
		return nil
	end
	local function open()
		connecting=true
		local ok,ws=pcall(connect,url.."/v1/"..room)
		connecting=false
		if not alive or not share then
			if ok and ws then pcall(function() ws:Close() end) end
			return
		end
		if not ok or not ws then lost(); return end
		socket=ws
		lastAck=os.clock()
		ws.OnClose:Connect(function() if socket==ws then lost() end end)
		ws.OnMessage:Connect(function(msg)
			if socket~=ws or type(msg)~="string" or (#msg~=32 and #msg~=42 and #msg~=58) then return end
			local key=msg:sub(1,32)
			if not key:match("^%x+$") then return end
			local style=decode(msg:sub(33))
			if key==mine then
				if style then status="Connected"; lastAck=os.clock(); retry=2 end
			elseif #msg==32 then peers[key]=nil
			elseif style then peers[key]=style end
		end)
		send()
	end
	local function toggleShare()
		if share then
			share=false
			disconnect()
			status="Sharing off"
			return
		end
		local ok,err=pcall(configure)
		if not ok or err then status=ok and err or "SHA-256 unavailable"; return end
		status="Connecting"
		share=true
		nextTry=0
	end
	local version=-1
	if env.Tags404Offline==true then
		env.Tags404Offline=nil
		profile.flags="0"..profile.flags:sub(2)
		save()
	end
	local function sync()
		if version==profile.version then return end
		version=profile.version
		selfTag=profile.flags:sub(2,2)=="1"
		others=profile.flags:sub(3,3)=="1"
		if share~=(profile.flags:sub(1,1)=="1") then toggleShare() end
		pending=true
	end
	sync()
	local function refresh()
		if home.host and home.version~=profile.version then
			home.version=profile.version
			if home.code~=table.concat(settings) then mount(home.host,home.scale) end
		end
		local height=2.5
		for _,window in env.Windows404 or {} do
			if window.tags and window.tags.pageId==id then break end
			if window.tags then height+=1.6 end
		end
		for _,player in Players:GetPlayers() do
			local style
			if player==me then
				if selfTag then style=settings end
			elseif others and socket then
				keys[player]=keys[player] or hash(player)
				style=peers[keys[player]]
			end
			local head=style and player.Character and player.Character:FindFirstChild("Head")
			local p=plates[player]
			local code=style and table.concat(style)
			local update=p and p.head==head
			if p and (not p.gui.Parent or p.head~=head or p.code~=code) then clear(player); p=nil end
			if head and not p then
				local own=player==me
				local parent=me:FindFirstChildOfClass("PlayerGui")
				if not parent then continue end
				local board=make("BillboardGui",parent,{Name="404 Tag",Adornee=head,Size=offset(282,80),LightInfluence=0,
					Active=own,ResetOnSpawn=false,
					StudsOffsetWorldSpace=Vector3.new(0,height,0),MaxDistance=90,AlwaysOnTop=false})
				local step,root=card(board,A,player,style,update,nil,order)
				if own then ownButton(root,false) end
				plates[player]={gui=board,head=head,code=code,step=step}
			elseif p and p.gui.StudsOffsetWorldSpace.Y~=height then
				p.gui.StudsOffsetWorldSpace=Vector3.new(0,height,0)
			end
		end
	end
	local removing=Players.PlayerRemoving:Connect(function(player)
		keys[player]=nil
		clear(player)
	end)
	local elapsed=1
	local tickConnection=game:GetService("RunService").Heartbeat:Connect(function(dt)
		elapsed+=dt
		if elapsed>=.2 then
			elapsed=0
			sync()
			local now=os.clock()
			if share and not socket and not connecting and now>=nextTry then task.spawn(open) end
			if socket then
				if now-lastAck>75 then lost()
				elseif now-lastSend>30 or (pending and now-lastSend>.5) then send() end
			end
			refresh()
		end
		for _,p in plates do p.step(dt) end
		if home.host and home.host.Visible and gui.Enabled then home.step(dt) end
	end)

	local flush
	local function page(D)
		local k,r=D.k,D.root
		local x,y,w=90*k,164*k,350*k
		local function label(str,left,top,color)
			return D.text(r,str,left,top,color or D.WHITE)
		end
		local function section(str,left,width)
			label(str,left,y,D.DIM)
			D.rule(r,left,y+31*k,width,D.BASE)
		end
		section("01   /   LIVE PREVIEW",x,w)
		local host=D.frame(r,x,y+46*k,w,132*k,Color3.fromRGB(26,26,26))
		local backdrops={Color3.fromRGB(26,26,26),Color3.fromRGB(111,111,111),Color3.fromRGB(222,222,222)}
		local bg=1
		D.link(r,"Backdrop",x+w,y+187*k,D.WHITE,function()
			bg=bg%#backdrops+1
			host.BackgroundColor3=backdrops[bg]
		end,true)
		local presets={
			{"Classic",{1,1,1,1,1,1,1,1,1,1,2,4,2,1,"FFFFFF","B997FF"}},
			{"Frost",{1,2,2,2,3,1,1,2,2,2,2,4,1,2,"E4F9FF","82ACFF"}},
			{"Signal",{1,3,3,1,2,1,4,3,2,1,2,4,2,1,"FFB898","FF493D"}},
			{"Mono",{1,4,4,3,1,1,4,1,1,1,2,3,2,1,"EBEBEB","FFFFFF"}},
		}
		local animate,preview
		local function replay(instant)
			if preview then preview:Destroy() end
			animate,preview=card(host,A,me,settings,instant==true,k*1.2,order)
		end
		D.link(r,"Replay reveal",x,y+187*k,D.WHITE,function() replay() end)
		D.rule(r,x,y+225*k,w,D.BASE)
		local undo,previous=nil,table.clone(settings)
		local function saveStyle()
			if table.concat(settings)==table.concat(previous) then return end
			undo,previous=previous,table.clone(settings)
			save()
		end
		local function restore(style)
			for i,value in style do settings[i]=value end
			saveStyle()
		end
		for i,p in presets do
			D.link(r,p[1],x+(i-1)*74*k,y+242*k,D.WHITE,function()
				restore(p[2])
			end)
		end
		D.link(r,"Undo",x+w,y+242*k,D.DIM,function()
			if undo then restore(undo) end
		end,true)
		D.rule(r,x,y+280*k,w,D.BASE)
		local toggles={}
		local function toggle(title,row,index)
			local top=y+row*k
			label(title,x,top)
			toggles[index]=D.switch(r,x+w,top,profile.flags:sub(index,index)=="1",function()
				local flags=profile.flags
				profile.flags=flags:sub(1,index-1)..(flags:sub(index,index)=="1" and "0" or "1")..flags:sub(index+1)
				save()
				sync()
			end)
		end
		toggle("Show my tag",297,2)
		toggle("Show other tags",333,3)
		toggle("Share with this script",369,1)
		local info=D.text(r,"Connecting",x,y+411*k,D.DIM,{w=w,free=true})
		label("Sharing sends a temporary ID and style.",x,y+452*k,D.HINT)
		label("The relay sees your IP. Tags are unverified.",x,y+478*k,D.HINT)

		local cx,cw=497*k,312*k
		section("02   /   COLOR",cx,cw)
		local saved=D.text(r,"Stored on this device",cx,y+482*k,D.DIM,{w=cw,free=true})
		local active=15
		local chips,names={},{}
		local h,s,v
		local field,drag,draw
		local function choose(index)
			active=index
			h,s,v=Color3.fromHex(settings[index]):ToHSV()
			draw()
		end
		for i=15,16 do
			local left=cx+(i-15)*165*k
			chips[i]=D.frame(r,left,y+56*k,26*k,20*k,white)
			names[i]=label(i==15 and "Primary" or "Secondary",left+36*k,y+56*k)
			D.hit(r,left,y+51*k,144*k,31*k,function() choose(i) end)
		end
		local hueBase=D.frame(r,cx,y+100*k,cw,182*k,white)
		-- White at left, pure hue at right, then black at the bottom.
		local shade=make("UIGradient",hueBase,{Color=ColorSequence.new(white,white)})
		local black=D.frame(r,cx,y+100*k,cw,182*k,Color3.new())
		make("UIGradient",black,{Transparency=NumberSequence.new(1,0),Rotation=90})
		local hue=D.frame(r,cx,y+302*k,cw,18*k,white)
		local stops={}
		for i=0,6 do table.insert(stops,ColorSequenceKeypoint.new(i/6,Color3.fromHSV(i/6,1,1))) end
		make("UIGradient",hue,{Color=ColorSequence.new(stops)})
		local function cursor(parent,size)
			local marker=make("Frame",parent,{Size=size,AnchorPoint=Vector2.new(.5,.5),BackgroundTransparency=1,ZIndex=2})
			make("UICorner",marker,{CornerRadius=UDim.new(1,0)})
			make("UIStroke",marker,{Color=white,Thickness=2})
			return marker
		end
		local ring=cursor(black,offset(12*k,12*k))
		local thumb=cursor(hue,offset(7*k,24*k))
		local changed=false
		local function commit()
			if not changed then return end
			changed=false
			saveStyle()
			pending=true
		end
		local function paint()
			local hex=Color3.fromHSV(h,s,v):ToHex():upper()
			if settings[active]~=hex or (active==16 and settings[9]==1) then
				settings[active]=hex
				changed=true
				if active==16 then settings[9]=2 end
				replay(true)
			end
			draw()
		end
		local input=game:GetService("UserInputService")
		local function pad(obj,kind)
			local hit=D.hit(r,obj.Position.X.Offset,obj.Position.Y.Offset,obj.Size.X.Offset,obj.Size.Y.Offset)
			hit.InputBegan:Connect(function(e)
				if e.UserInputType==Enum.UserInputType.MouseButton1 or e.UserInputType==Enum.UserInputType.Touch then
					drag={obj,kind,e}
				end
			end)
		end
		pad(black,"sv")
		pad(hue,"hue")
		label("HEX",cx,y+350*k,D.DIM)
		field=D.field(r,cx+60*k,y+350*k,108*k,"#"..settings[15],"#RRGGBB",function(str)
			local hex=str:match("^%s*#?(%x%x%x%x%x%x)%s*$")
			local short=str:match("^%s*#?(%x%x%x)%s*$")
			if short then hex=short:gsub(".", "%0%0") end
			if hex then
				h,s,v=Color3.fromHex(hex):ToHSV()
				paint()
				commit()
			end
			draw()
		end)
		D.link(r,"Swap",cx+cw,y+350*k,D.WHITE,function()
			settings[15],settings[16]=settings[16],settings[15]
			saveStyle()
			choose(active)
			replay(true)
		end,true)
		for i,color in colors do
			local left=cx+(i-1)*40*k
			D.frame(r,left,y+405*k,32*k,22*k,color)
			D.hit(r,left,y+405*k,32*k,22*k,function()
				h,s,v=color:ToHSV()
				paint()
				commit()
			end)
		end
		local strip=D.frame(r,cx,y+444*k,cw,20*k,white)
		local blend=make("UIGradient",strip,{})
		draw=function()
			for i=15,16 do
				chips[i].BackgroundColor3=Color3.fromHex(settings[i])
				names[i].TextColor3=i==active and D.WHITE or D.HINT
			end
			shade.Color=ColorSequence.new(white,Color3.fromHSV(h,1,1))
			blend.Color=ColorSequence.new(chips[15].BackgroundColor3,chips[settings[9]==2 and 16 or 15].BackgroundColor3)
			blend.Rotation=(settings[14]-1)*45
			ring.Position=UDim2.fromScale(s,1-v)
			thumb.Position=UDim2.fromScale(h,.5)
			if not field:IsFocused() then field.Text="#"..settings[active] end
		end
		choose(15)

		local left,right=866*k,1350*k
		section("03   /   STYLE",left,right-left)
		local choices,marks={},{}
		local rowNumber=0
		for i,row in options do
			if #row<2 then continue end
			local top=y+(47+rowNumber*39)*k
			rowNumber+=1
			label(row[1],left,top,D.DIM)
			local pos=right
			choices[i]={}
			marks[i]={}
			for j=#row-1,1,-1 do
				local str=row[j+1]
				local width=D.measure(str)
				pos-=width
				choices[i][j]=label(str,pos,top,j==settings[i] and D.WHITE or D.HINT)
				marks[i][j]=D.rule(r,pos,top+22*k,width,D.WHITE)
				D.hit(r,pos-7*k,top-4*k,width+14*k,31*k,function()
					if settings[i]==j then return end
					settings[i]=j
					saveStyle()
				end)
				pos-=18*k
			end
		end
		local seen=-1
		flush=commit
		D.leave=function() commit(); flush=nil end
		D.step=function(dt)
			if seen~=profile.version then
				seen=profile.version
				if not drag then previous=table.clone(settings) end
				for i,buttons in choices do
					for j,button in buttons do
						button.TextColor3=j==settings[i] and D.WHITE or D.HINT
						marks[i][j].BackgroundTransparency=j==settings[i] and 0 or 1
					end
				end
				for i,t in toggles do t.set(profile.flags:sub(i,i)=="1") end
				if not drag then
					if settings[active]~=Color3.fromHSV(h,s,v):ToHex():upper() then choose(active) else draw() end
				end
				replay(preview~=nil)
			end
			if drag then
				local obj,kind,e=table.unpack(drag)
				local touch=e.UserInputType==Enum.UserInputType.Touch
				local m=touch and e.Position or input:GetMouseLocation()
				local u=math.clamp((m.X-obj.AbsolutePosition.X)/math.max(1,obj.AbsoluteSize.X),0,1)
				if kind=="hue" then h=u
				else s=u; v=1-math.clamp((m.Y-obj.AbsolutePosition.Y)/math.max(1,obj.AbsoluteSize.Y),0,1) end
				paint()
				if e.UserInputState==Enum.UserInputState.End or e.UserInputState==Enum.UserInputState.Cancel
					or (not touch and not input:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)) then
					drag=nil
					commit()
				end
			end
			animate(dt)
			if info.Text~=status then info.Text=status end
			saved.Text=profile.error and "Local save unavailable" or "Stored on this device"
		end
	end
	return {page=page,pageId=id,mount=mount,hovered=function() return home.hover end,close=function()
		if flush then flush() end
		alive=false
		tickConnection:Disconnect()
		removing:Disconnect()
		disconnect()
		clear(me)
	end}
end
