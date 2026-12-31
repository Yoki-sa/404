-- 404 / Tags. Override with getgenv().Tags404Relay before enabling sharing.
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
	{"Title", "404 USER", "OFFLINE", "NOT FOUND", "LOST"},
	{"Primary"}, {"Secondary"},
	{"Shape", "Sharp", "Round", "Pill"},
	{"Fill", "Dark", "Tint", "Glass", "Fade"},
	{"Icon", "None", "404", "Plus"},
	{"Font", "Sans", "Heavy", "Tech", "Mono"},
	{"Motion", "Still", "Shine", "Pulse", "RGB"},
	{"Gradient", "Off", "On"}, {"Glow", "Off", "On"},
}
local function make(class, parent, props)
	local obj = Instance.new(class)
	for key, value in props do obj[key] = value end
	obj.Parent = parent
	return obj
end

-- Sample the same glyph masks as the window into a four-pixel dot grid.
local function card(parent, A, player, s)
	local a, b = colors[s[2]], colors[s[3]]
	if s[9] == 1 then b = a end
	local title = ({"", "404  /  ", "+  "})[s[6]] .. options[1][s[1]+1]
	local name = "@" .. player.Name
	local root = make("Frame", parent, {Size=offset(208,60), BackgroundTransparency=1, BorderSizePixel=0,
		Position=UDim2.fromScale(.5,.5), AnchorPoint=Vector2.new(.5,.5)})
	local tile = make("Frame",root,{Size=offset(196,48),Position=offset(6,6),BorderSizePixel=0,
		BackgroundColor3=s[5]==2 and a:Lerp(Color3.new(),.83) or Color3.fromRGB(15,15,17)})
	make("UICorner",tile,{CornerRadius=UDim.new(0,({2,9,24})[s[4]])})
	local edge = make("UIStroke",tile,{Color=white,Thickness=1.4})
	local glow
	if s[10]==2 then glow=make("UIStroke",tile,{Thickness=5,Color=a}) end
	if s[5]==4 then make("UIGradient",tile,{Transparency=NumberSequence.new(0,.65)}) end
	local function line(str,y,font,size,color)
		return make("TextLabel",tile,{Position=offset(16,y),Size=offset(164,18),BackgroundTransparency=1,
			Text=str,TextSize=size,FontFace=font,TextColor3=color,TextXAlignment=Enum.TextXAlignment.Left,
			TextTruncate=Enum.TextTruncate.AtEnd})
	end
	local heading = line(title,6,({A.sans,Font.fromEnum(Enum.Font.GothamBold),Font.fromEnum(Enum.Font.Code),Font.fromEnum(Enum.Font.RobotoMono)})[s[7]],14,white)
	local sub = line(name,24,A.sans,13,Color3.fromRGB(187,187,192))
	local gradients = {make("UIGradient",edge,{}),make("UIGradient",heading,{})}
	local function tint(c,d)
		local seq=ColorSequence.new(c,d)
		for _,g in gradients do g.Color=seq end
		if glow then glow.Color=c end
	end
	tint(a,b)
	local grid,dots={},{}
	local function sample(str,baseline,scale)
		local x=22
		for _,code in utf8.codes(str) do
			local points=A.points("glyphs",code)
			for i=1,#points,3 do
				local col=math.floor((x+points[i]*scale)/4)
				local row=math.floor((baseline+points[i+1]*scale)/4)
				if col<47 and row>=0 and row<15 then
					local key=row*52+col
					grid[key]=(grid[key] or 0)+points[i+2]/6
				end
			end
			x+=(A.adv[code] or .6)*15*scale
		end
	end
	sample(title,26,14/15)
	sample(name,43,13/15)
	for y=1,13 do
		for x=1,50 do
			local lum=grid[y*52+x] or ((x==1 or x==50 or y==1 or y==13) and .5 or 0)
			if lum>0 then
				local dot=make("ImageLabel",root,{BackgroundTransparency=1,Image=A.img.dots,
					ImageRectOffset=A.dots.c4,ImageRectSize=Vector2.new(4,4),Size=offset(4,4),
					Position=offset(x*4,y*4),ImageColor3=a:Lerp(b,x/50),ZIndex=2})
				table.insert(dots,{dot,math.min(lum,1),x/100+(y*17+x*7)%11/50})
			end
		end
	end
	local age,last=0,-1
	local shine=ColorSequence.new({ColorSequenceKeypoint.new(0,a),ColorSequenceKeypoint.new(.5,white),ColorSequenceKeypoint.new(1,b)})
	local function frame(dt)
		age+=dt
		if age-last<1/30 then return end
		last=age
		if dots then
			local reveal=math.clamp((age-.48)/.58,0,1)
			tile.BackgroundTransparency=1-reveal*(s[5]==3 and .55 or .95)
			edge.Transparency=1-reveal
			heading.TextTransparency=1-reveal
			sub.TextTransparency=1-reveal
			if glow then glow.Transparency=1-.17*reveal end
			for _,d in dots do
				local t=age-d[3]
				d[1].ImageTransparency=1-d[2]*math.clamp(t*7,0,1)*math.clamp((.62-t)*3,0,1)
			end
			if age>1.4 then
				for _,d in dots do d[1]:Destroy() end
				dots=nil
			end
		elseif s[8]==2 then
			local pos=(age*.55)%1
			for _,g in gradients do g.Color=shine; g.Offset=Vector2.new(pos*2-1,0) end
		elseif s[8]==3 then edge.Transparency=.28+.26*math.sin(age*3)
		elseif s[8]==4 then tint(Color3.fromHSV(age*.12%1,.55,1),Color3.fromHSV((age*.12+.22)%1,.55,1)) end
	end
	frame(0)
	return frame,root
end

local function decode(msg)
	if not msg:match("^[1-4][1-8][1-8][1-3][1-4][1-3][1-4][1-4][12][12]$") then return end
	local result={}
	for i=1,10 do result[i]=tonumber(msg:sub(i,i)) end
	return result
end

return function(id,A,gui)
	local env=getgenv and getgenv() or _G
	local url=env.Tags404Relay or RELAY
	local settings={1,1,8,1,1,1,1,1,1,1}
	local share,selfTag,others=false,true,true
	local status="Sharing off"
	local alive,connecting=true,false
	local socket,room,mine,hash,connect
	local nextTry,lastSend,lastAck,retry=0,0,0,2
	local peers,keys,plates={},{},{}
	local pending=false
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
			local digest=crypto.hash(data,"sha256"):lower()
			assert(#digest==64 and digest:match("^%x+$"))
			return digest:sub(1,32)
		end
		local salt="tags404/v1/"..game.JobId.."/"..id
		room=digestOf(salt)
		local function key(player) return digestOf(salt.."/"..player.UserId) end
		mine=key(me)
		hash=key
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
			if socket~=ws or type(msg)~="string" or (#msg~=32 and #msg~=42) then return end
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
	local function refresh()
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
			if p and (p.head~=head or p.code~=code) then clear(player); p=nil end
			if head and not p then
				local board=make("BillboardGui",game:GetService("CoreGui"),{Name="404 Tag",Adornee=head,Size=offset(208,60),
					StudsOffsetWorldSpace=Vector3.new(0,height,0),MaxDistance=90,AlwaysOnTop=false})
				plates[player]={gui=board,head=head,code=code,step=card(board,A,player,style)}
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
			local now=os.clock()
			if share and not socket and not connecting and now>=nextTry then task.spawn(open) end
			if socket then
				if now-lastAck>75 then lost()
				elseif now-lastSend>30 or (pending and now-lastSend>.5) then send() end
			end
			refresh()
		end
		for _,p in plates do p.step(dt) end
	end)

	local function page(D)
		local k,r=D.k,D.root
		local x,y=210*k,175*k
		local w=420*k
		local function label(str,left,top,color)
			return D.text(r,str,left,top,color or D.WHITE)
		end
		label("01   /   LIVE PREVIEW",x,y,D.DIM)
		D.rule(r,x,y+30*k,w,D.BASE)
		local host=D.frame(r,x,y+45*k,w,135*k)
		local animate,preview
		local function replay()
			if preview then preview:Destroy() end
			animate,preview=card(host,A,me,settings)
			make("UIScale",preview,{Scale=k*1.55})
		end
		local function toggle(title,row,value,callback)
			local top=y+row*k
			label(title,x,top)
			local switch
			switch=D.switch(r,x+w,top,value,function() switch.set(callback()) end)
		end
		D.link(r,"Replay reveal",x,y+188*k,D.WHITE,replay)
		D.rule(r,x,y+231*k,w,D.BASE)
		toggle("Show my tag",254,selfTag,function() selfTag=not selfTag; return selfTag end)
		toggle("Show other tags",297,others,function() others=not others; return others end)
		toggle("Share with this script",340,share,function() toggleShare(); return share end)
		local info=label(status,x,y+381*k,D.DIM)
		label("Sharing sends a temporary ID and style.",x,y+423*k,D.HINT)
		label("The relay sees your IP. Tags are unverified.",x,y+447*k,D.HINT)
		D.step=function(dt)
			if not preview then replay() end
			animate(dt)
			if info.Text~=status then info.Text=status end
		end

		local left,right=755*k,1230*k
		label("02   /   TAG STYLE",left,y,D.DIM)
		D.rule(r,left,y+30*k,right-left,D.BASE)
		for i,row in options do
			local top=y+(52+(i-1)*44)*k
			label(row[1],left,top,D.DIM)
			local controls={}
			local palette=i==2 or i==3
			local function selectChoice(index)
				settings[i]=index
				pending=true
				for j,control in controls do
					if palette then control.BackgroundTransparency=j==index and 0 or .62
					else control.TextColor3=j==index and D.WHITE or D.HINT end
				end
				replay()
			end
			local pos=right
			for j=palette and #colors or #row-1,1,-1 do
				local active=settings[i]==j
				if palette then
					pos-=24*k
					local swatch=D.frame(r,pos,top,22*k,19*k,colors[j])
					swatch.BackgroundTransparency=active and 0 or .62
					controls[j]=swatch
					D.hit(r,pos,top,24*k,22*k,function() selectChoice(j) end)
					pos-=10*k
				else
					local str=row[j+1]
					local width=D.measure(str)
					pos-=width
					controls[j]=label(str,pos,top,active and D.WHITE or D.HINT)
					D.hit(r,pos-5*k,top,width+10*k,22*k,function() selectChoice(j) end)
					pos-=18*k
				end
			end
		end
	end
	return {page=page,pageId=id,close=function()
		alive=false
		tickConnection:Disconnect()
		removing:Disconnect()
		disconnect()
		clear(me)
	end}
end
