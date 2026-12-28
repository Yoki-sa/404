-- Cobalt's screens in the 404 window: the two lists of remotes with their calls, one call up close, search, settings, plugins.
local S = wax.shared
local CodeGen = need("Generator")
local Exporter = need("SessionExporter")
local Helper = need("Helper")
local Highlighter = need("Highlighter")
local Pagination = need("Pagination")
local Interface = need("Interface")
local Sections = need("Sections")
local Toast = S.Sonner
local Setting = S.Settings
local floor, clamp = math.floor, math.clamp

local CLASSES = { "RemoteEvent", "UnreliableRemoteEvent", "RemoteFunction", "BindableEvent", "BindableFunction" }
local SHORT = { RemoteEvent = "RE", UnreliableRemoteEvent = "UE", RemoteFunction = "RF", BindableEvent = "BE", BindableFunction = "BF" }
local LINE, EDGE = Color3.fromRGB(38, 38, 38), Color3.fromRGB(64, 64, 64)

local Window = { Tabs = {} }
local D, Win                                                  -- the window's drawing functions, and the window
local function u(n) return n * D.k end                        -- design px to px
local function Left() return (D.W - u(912)) / 2 end

-- what each list is showing
local Views = {
	Outgoing = { List = 0, Calls = 0, Body = 0, Tab = "Arguments" },
	Incoming = { List = 0, Calls = 0, Body = 0, Tab = "Arguments" },
}
local PageOf = setmetatable({}, { __mode = "k" })              -- log -> its page
local Dirty = { Outgoing = true, Incoming = true }
local Split = clamp(tonumber(S.SaveManager:GetState("ListWidth404", 280)) or 280, 180, 440)
local InfoTabs = {}                                           -- tabs plugins add to an open call: { Name, Frame }
local Search = { Text = "", Hidden = {}, At = 1, Scroll = 0 }
local Scrolled = { Settings = 0, Plugins = 0 }
local Syncs = {}                                              -- on a settings page: puts the controls where the settings are

------------------------------------------------------------------------------------------ small things

local function Clean(Text, Max)
	Text = tostring(Text)
	if Max and #Text > Max then
		Text = string.sub(Text, 1, Max) .. "..."
	end
	Text = string.gsub(Text, "%c", function(c)
		return c == "\n" and "\\n" or c == "\t" and "\\t" or c == "\r" and "\\r" or string.format("\\x%02X", string.byte(c))
	end)
	if not utf8.len(Text) then
		Text = string.gsub(Text, "[\128-\255]", function(c)
			return string.format("\\x%02X", string.byte(c))
		end)
	end
	return Text
end

-- a value on one line; tables show their first few things
local function Short(Value, Inner)
	if type(Value) == "table" then
		if Inner then
			return next(Value) == nil and "{}" or "{...}"
		end
		local Parts, List = {}, 0
		for Key, Item in next, Value do
			if #Parts == 6 then
				table.insert(Parts, "...")
				break
			end
			if Key == List + 1 then
				List += 1
				table.insert(Parts, Short(Item, true))
			else
				table.insert(Parts, (type(Key) == "string" and Clean(Key, 40) or "[" .. Short(Key, true) .. "]") .. " = " .. Short(Item, true))
			end
		end
		return "{" .. table.concat(Parts, ", ") .. "}"
	end
	local Ok, Text = pcall(Helper.QuickSerializeArgument, Value)
	return Clean(Ok and Text or typeof(Value), 300)
end

local function Try(What, Func, ...)
	local Result = table.pack(pcall(Func, ...))
	if not Result[1] then
		Toast.error(What)
		warn("[Cobalt] " .. What .. ": " .. tostring(Result[2]))
	end
	return table.unpack(Result, 1, Result.n)
end

-- Make gives the text; anything going wrong on the way ends up in a message
local function Copy(What, Make)
	local Ok = Try("Failed to copy " .. What .. " to clipboard", function()
		setclipboard((Make()))
	end)
	if Ok then
		Toast.success("Copied " .. What .. " to clipboard")
	end
end

local function Count(Log)
	return if Setting.ShowExecutorLogs.Value then #Log.Calls else #Log.GameCalls
end
local function CallAt(Log, Index)
	return if Setting.ShowExecutorLogs.Value then Log.Calls[Index] else Log.Calls[Log.GameCalls[Index]]
end

-- a call together with the remote it belongs to; that's what the code generator and plugins get
local function Wrap(Log, Call, Index)
	return setmetatable({ Instance = Log.Instance, Type = Log.Type, Order = Index, Blocked = Call.Blocked or false }, { __index = Call })
end

local function PerPage()
	return clamp(floor(tonumber(Setting.MaxItemPerPages.Value) or 20), 1, 500)
end
local function Pages(Log)
	local Total = Count(Log)
	local Last = math.max(1, math.ceil(Total / PerPage()))
	local Page = clamp(PageOf[Log] or 1, 1, Last)
	PageOf[Log] = Page
	return Pagination.new({ TotalItems = Total, ItemsPerPage = PerPage(), CurrentPage = Page, SiblingCount = 2 }), Page, Last
end

local function Current()
	local Name = Win and Win:at()
	local View = Name and Views[Name]
	if not View then
		return nil
	end
	return View.Info and View.InfoLog or View.Log
end
S.GetCurrentLog = Current

local function Hover(Hit, Label, Rest)
	Hit.MouseEnter:Connect(function() D.fade(Label, D.WHITE) end)
	Hit.MouseLeave:Connect(function() if Label.Parent then D.fade(Label, type(Rest) == "function" and Rest() or Rest) end end)
end

-- breaks text into lines that fit; Fits(text) says whether it does
local function Break(Text, Width)
	local Lines = {}
	for Part in string.gmatch(Text .. "\n", "(.-)\n") do
		local Line = ""
		for Word in string.gmatch(Part, "%S+") do
			local Longer = Line == "" and Word or Line .. " " .. Word
			if Line ~= "" and D.measure(Longer) > Width then
				table.insert(Lines, Line)
				Line = Word
			else
				Line = Longer
			end
		end
		table.insert(Lines, Line)
	end
	return Lines
end

------------------------------------------------------------------------------------------ what can be done with remotes and calls

local function Ignore(Log)
	Log:Ignore()
	Toast.success(`{Log.Ignored and "Started" or "Stopped"} ignoring event`)
end

local function Block(Log)
	Log:Block()
	if Log.Blocked then
		Setting.BlockedRemotes:AddToList(Log)
	else
		Setting.BlockedRemotes:RemoveFromList(Log)
	end
	Toast.success(`{Log.Blocked and "Started" or "Stopped"} blocking event`)
end

local function Clear(Log)
	Log.Calls, Log.GameCalls = {}, {}
	PageOf[Log] = 1
	Dirty[Log.Type] = true
	local View = Views[Log.Type]
	if View.InfoLog == Log then
		View.Info, View.InfoLog = nil, nil
		S.Repaint = true
	end
	Toast.success("Cleared events for this remote")
end

S.ClearLogs = function(FilterInstance: Instance?, FilterType: string?)
	local Cleared = false
	for Type, Logs in S.Logs do
		if FilterType and Type ~= FilterType then
			continue
		end
		for _, Log in Logs do
			if FilterInstance and Log.Instance ~= FilterInstance then
				continue
			end
			Log.Calls, Log.GameCalls = {}, {}
			PageOf[Log] = nil
			Cleared = true
			local View = Views[Type]
			if View.Log == Log then
				View.Log = nil
			end
			if View.InfoLog == Log then
				View.Info, View.InfoLog = nil, nil
			end
		end
		Dirty[Type] = true
	end
	S.Repaint = true
	if Cleared then
		Toast.success(`Successfully Cleared {FilterInstance and FilterInstance.Name .. " " or ""}{FilterType or "All"} Logs`)
	end
end

local function Replay(Info)
	Toast.promise(function()
		S.ReplayCallInfo(Info, Info.Type)
	end, { loadingText = "Replaying event...", successText = "Replayed event successfully!", errorText = "Failed to replay event" })
end

local function RemotePath(Info)
	return CodeGen.GetFullPath(Info.Instance, { VariableName = "Event", DisableNilParentHandler = false })
end
local function HasScript(Info)
	return typeof(Info.Origin) == "Instance"
end

local function FunctionInfo(Info)
	local Func = Info.Function
	local Out = { Function = Func, Script = Info.Origin, Line = Info.Line }
	if typeof(Func) == "function" then
		Out.Function = {
			Name = debug.info(Func, "n"),
			Source = Info.Source or debug.info(Func, "s"),
			Type = iscclosure(Func) and "C Closure" or "Luau function",
			Address = tostring(Func),
			Arguments = table.move(Info.Arguments, 1, S.GetTableLength(Info.Arguments), 1, {}),
		}
		if islclosure(Func) then
			for Name, Get in { Constants = debug.getconstants or false, Upvalues = debug.getupvalues or false, Protos = debug.getprotos or false } do
				if Get then
					Out.Function[Name] = Get(Func)
				end
			end
		end
	end
	return "local Info = " .. S.LuaEncode(Out, { Prettify = true, DisableNilParentHandler = true })
end

local function FromPlugins(Kind, Options, Subject)
	local Manager = S.CobaltPluginManager
	for _, Option in Manager and Manager.Registry.UIHooks.ContextMenus[Kind] or {} do
		table.insert(Options, { Text = Option.Text, Callback = function() task.spawn(Option.Callback, Subject) end })
	end
	return Options
end

local function LogOptions(Log)
	return FromPlugins("RemoteList", {
		{ Text = Log.Ignored and "Unignore" or "Ignore", Callback = function() Ignore(Log) end },
		{ Text = Log.Blocked and "Unblock" or "Block", Callback = function() Block(Log) end },
		{ Text = "Clear logs", Callback = function() Clear(Log) end },
	}, Log)
end

local function CallOptions(Info)
	return FromPlugins("CallList", {
		{ Text = "Copy calling code", Callback = function() Copy("code", function() return CodeGen:BuildCallCode(Info) end) end },
		{ Text = "Copy intercept code", Callback = function() Copy("code", function() return CodeGen:BuildHookCode(Info) end) end },
		{ Text = "Copy remote path", Callback = function() Copy("remote path", function() return RemotePath(Info) end) end },
		{ Text = "Copy script path", Condition = function() return HasScript(Info) end, Callback = function() Copy("script path", function() return CodeGen.GetFullPath(Info.Origin) end) end },
		{ Text = "Replay", Callback = function() Replay(Info) end },
	}, Info)
end

-- the buttons under an open call
local function Footer(Info, Log)
	return {
		{ Title = "Code", Options = {
			{ Text = "Calling code", Callback = function() Copy("code", function() return CodeGen:BuildCallCode(Info) end) end },
			{ Text = "Intercept code", Callback = function() Copy("code", function() return CodeGen:BuildHookCode(Info) end) end },
			{ Text = "Function info", Callback = function() Copy("function info", function() return FunctionInfo(Info) end) end },
		} },
		{ Title = "Origin", Options = {
			{ Text = "Remote path", Callback = function() Copy("remote path", function() return RemotePath(Info) end) end },
			{ Text = "Script path", Condition = function() return HasScript(Info) end, Callback = function() Copy("script path", function() return CodeGen.GetFullPath(Info.Origin) end) end },
			{ Text = "Decompiled script", Condition = function() return HasScript(Info) and typeof(decompile) == "function" end, Callback = function() Copy("decompiled script", function() return decompile(Info.Origin) end) end },
		} },
		{ Title = "Event", Options = {
			{ Text = "Replay", Callback = function() Replay(Info) end },
			{ Text = function() return Log.Ignored and "Unignore" or "Ignore" end, Callback = function() Ignore(Log) end },
			{ Text = function() return Log.Blocked and "Unblock" or "Block" end, Callback = function() Block(Log) end },
			{ Text = "Clear logs", Callback = function() Clear(Log) end },
		} },
	}
end

------------------------------------------------------------------------------------------ menus

local OpenMenu
local function CloseMenu()
	if OpenMenu then
		OpenMenu:Destroy()
		OpenMenu = nil
	end
end

-- a list of things to click at X, Y (px in the window); Up: it ends there instead of starting
local function Menu(X, Y, Options, Up)
	CloseMenu()
	local Holder = D.frame(D.over, 0, 0, D.W, D.H)
	Holder.ZIndex = 20
	D.hit(Holder, 0, 0, D.W, D.H, CloseMenu, CloseMenu).ZIndex = 1
	OpenMenu = Holder
	local Box
	local function Fill()
		if Box then
			Box:Destroy()
		end
		local Rows, Wide = {}, 0
		for _, Option in Options do
			if not Option.Condition or Option.Condition() then
				local Text = Clean(type(Option.Text) == "function" and Option.Text() or Option.Text, 60)
				table.insert(Rows, { Option, Text })
				Wide = math.max(Wide, D.measure(Text))
			end
		end
		if #Rows == 0 then
			return CloseMenu()
		end
		local W, H = floor(Wide + u(40)), floor(u(#Rows * 28 + 16))
		local Left, Top = clamp(X, u(8), D.W - W - u(8)), clamp(Up and Y - H or Y, u(8), D.H - H - u(8))
		Box = D.frame(Holder, Left, Top, W, H, EDGE)
		Box.ZIndex = 5
		local Inside = D.frame(Box, 1, 1, W - 2, H - 2, D.grey(0))
		for i, Row in Rows do
			local Option, At = Row[1], u(8 + (i - 1) * 28)
			local Rest = if Option.On then (Option.On() and D.WHITE or D.HINT) else D.DIM
			local Label = D.text(Inside, Row[2], u(20), At + u(4), Rest)
			Hover(D.hit(Inside, 0, At, W, u(28), function()
				if Option.CloseOnClick == false then
					Option.Callback()
					if OpenMenu == Holder then
						Fill()
					end
				else
					CloseMenu()
					Option.Callback()
				end
			end), Label, Rest)
		end
	end
	Fill()
end

local function MenuAtMouse(Options)
	local X, Y = D.mouse()
	Menu(X, Y, Options)
end

------------------------------------------------------------------------------------------ a list that only has the rows in sight

-- Get() gives the things in it, Height(thing) their height in px, Make(frame, thing, index, width) draws one and may return
-- a function that's called with its index whenever the list is brought up to date
local function List(Parent, X, Y, W, H, Get, Height, Make, From, Scrolling, Wide)
	local L = { Rows = {}, Top = {}, Things = {} }
	local function Measure()
		local At = 0
		L.Things = Get()
		table.clear(L.Top)
		for i, Thing in L.Things do
			L.Top[i] = floor(At + 0.5)
			At += Height(Thing)
		end
		L.Total = At
	end
	Measure()
	local Frame = D.scroll(Parent, X, Y, W, H, L.Total, From, Wide)
	local RowW = Wide or W - u(12)
	function L.Fill()
		local Up = Frame.CanvasPosition.Y
		local Lo, Hi = 1, #L.Things
		while Lo < Hi do                                          -- the last thing that starts above the edge
			local Mid = floor((Lo + Hi + 1) / 2)
			if L.Top[Mid] <= Up then Lo = Mid else Hi = Mid - 1 end
		end
		local Seen = {}
		for i = Lo, #L.Things do
			if L.Top[i] > Up + H then
				break
			end
			local Thing = L.Things[i]
			Seen[Thing] = true
			local Row = L.Rows[Thing]
			if not Row then
				Row = { Frame = D.frame(Frame, 0, L.Top[i], RowW, Height(Thing)), At = L.Top[i] }
				L.Rows[Thing] = Row
				Row.Update = Make(Row.Frame, Thing, i, RowW)
			elseif Row.At ~= L.Top[i] then
				Row.At = L.Top[i]
				Row.Frame.Position = UDim2.fromOffset(0, L.Top[i])
			end
			if Row.Update then
				Row.Update(i)
			end
		end
		for Thing, Row in L.Rows do
			if not Seen[Thing] then
				Row.Frame:Destroy()
				L.Rows[Thing] = nil
			end
		end
	end
	function L.Sync()
		Measure()
		Frame.CanvasSize = UDim2.fromOffset(Wide or 0, floor(L.Total + 0.5))
		L.Fill()
	end
	function L.Show(Index)                                       -- scrolls until that one can be seen
		local Top = L.Top[Index]
		if Top then
			local Up = Frame.CanvasPosition.Y
			local Tall = Height(L.Things[Index])
			Frame.CanvasPosition = Vector2.new(0, if Top < Up then Top elseif Top + Tall > Up + H then Top + Tall - H else Up)
		end
	end
	L.Frame = Frame
	L.Fill()
	Frame:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		if Scrolling then
			Scrolling(Frame.CanvasPosition.Y / D.k)
		end
		L.Fill()
	end)
	return L
end

------------------------------------------------------------------------------------------ Outgoing and Incoming

local function State(Log)
	return Log.Blocked and "blocked" or Log.Ignored and "ignored" or nil
end

local DrawCalls
local function Pick(Type, Log)
	local View = Views[Type]
	View.Log, View.Calls = Log, 0
	DrawCalls(Type)
	if View.L then
		View.L.Fill()
	end
end

local function OpenInfo(Log, Call, Index)
	local Info = Wrap(Log, Call, Index)
	local Manager = S.CobaltPluginManager
	local Hooks = Manager and Manager.Initialized and Manager.Registry.UIHooks.RemoteInfo
	for _, Interceptor in Hooks and Hooks.Intercept or {} do
		local Ok, Result = pcall(Interceptor, Info)
		if Ok and Result == false then
			return
		end
	end
	local View = Views[Log.Type]
	View.Info, View.InfoLog, View.Tab, View.Body = Info, Log, "Arguments", 0
	D.turn()
	for _, Opened in Hooks and Hooks.Open or {} do
		task.spawn(Opened, Info)
	end
end

local function LogsOf(Type)
	local Out = {}
	for _, Log in S.Logs[Type] do
		if Count(Log) > 0 then
			table.insert(Out, Log)
		end
	end
	table.sort(Out, function(A, B)
		return A.Index < B.Index
	end)
	return Out
end

local ARGS = 8                                                -- arguments shown in the list; an open call has them all
local function ArgLines(Call)
	local N = S.GetTableLength(Call.Arguments)
	return math.min(N, ARGS) + (N > ARGS and 1 or 0), N
end

local function MakeCall(Log)
	return function(Frame, Call, _, W)
		local View = Views[Log.Type]
		local Index = View.Index[Call]
		local Blocked = Call.Blocked
		local NumberW = select(2, D.text(Frame, "#" .. Index, 0, u(8), D.HINT, { num = true }))
		local Origin = Call.IsExecutor and S.ExecutorName or typeof(Call.Origin) == "Instance" and Clean(Call.Origin.Name, 60) or "Unknown"
		local Name = D.text(Frame, Blocked and Origin .. " (blocked)" or Origin, NumberW + u(12), u(8), D.DIM, { w = W - NumberW - u(110) })
		D.text(Frame, os.date("%X", floor(Call.CreationTime)), W, u(8), D.HINT, { num = true, right = true })
		local Lines, N = ArgLines(Call)
		for i = 1, Lines do
			local Y = u(8 + i * 24)
			if i > ARGS then
				D.text(Frame, `and {N - ARGS} more`, u(28), Y, D.HINT)
				break
			end
			local Value = Call.Arguments[i]
			local KindW = select(2, D.text(Frame, typeof(Value), W, Y, D.HINT, { right = true }))
			D.text(Frame, tostring(i), 0, Y, D.HINT, { num = true })
			D.text(Frame, Short(Value), u(28), Y, Blocked and D.DIM or D.WHITE, { w = W - KindW - u(48) })
		end
		D.rule(Frame, 0, u(Lines * 24 + 39), W, LINE)
		Hover(D.hit(Frame, 0, 0, W, u(Lines * 24 + 39), function()
			OpenInfo(Log, Call, Index)
		end, function()
			MenuAtMouse(CallOptions(Wrap(Log, Call, Index)))
		end), Name, D.DIM)
	end
end

local function PageBar(Type, Parent, W, Y)
	local View, Log = Views[Type], Views[Type].Log
	local Bar, Page, Last = Pages(Log)
	local Key = Page .. "/" .. Last
	if View.BarKey == Key and View.Bar and View.Bar.Parent then
		return
	end
	View.BarKey = Key
	if View.Bar then
		View.Bar:Destroy()
	end
	View.Bar = D.frame(Parent, 0, Y, W, u(28))
	if Last < 2 then
		return
	end
	local function Go(To)
		PageOf[Log], View.Calls = To, 0
		DrawCalls(Type)
	end
	local Items, Total = {}, 0
	for _, Info in Bar:GetVisualInfo() do
		if Info ~= "none" then
			local Wide = Info == "ellipsis" and u(26) or D.measure(tostring(Info), true)
			table.insert(Items, { Info, Wide })
			Total += Wide
		end
	end
	local Gap = math.min(u(20), (W - Total) / math.max(1, #Items - 1))
	local X = (W - Total - Gap * (#Items - 1)) / 2
	for _, Item in Items do
		local Info, Wide = Item[1], Item[2]
		if Info == "ellipsis" then                                 -- type a page number here
			local Box
			Box = D.field(View.Bar, X, 0, Wide, "", "...", function(Text, Enter)
				local To = tonumber(Text)
				if not Enter then
					return
				end
				if To and To >= 1 and To <= Last and To % 1 == 0 then
					Go(To)
				else
					Toast.error("Invalid page number provided!")
					Box.Text = ""
				end
			end)
		else
			local Here = Info == Page
			local Label = D.text(View.Bar, tostring(Info), X, 0, Here and D.WHITE or D.DIM, { num = true })
			if Here then
				D.rule(View.Bar, X, u(22), Wide, D.WHITE)
			else
				Hover(D.hit(View.Bar, X - Gap / 2, 0, Wide + Gap, u(26), function() Go(Info) end), Label, D.DIM)
			end
		end
		X += Wide + Gap
	end
end

-- the right side: the picked remote's calls
function DrawCalls(Type)
	local View = Views[Type]
	if View.Right and View.Right.Parent then
		View.Right:Destroy()
	end
	View.C, View.Bar, View.BarKey = nil, nil, nil
	local X, Y = Left() + u(Split + 40), u(124)
	local W, H = u(912 - Split - 40), D.H - u(36) - Y
	View.Right = D.frame(D.root, X, Y, W, H)
	local Log = View.Log
	if not Log then
		D.text(View.Right, "Pick a remote to see its calls", 0, u(5), D.HINT)
		return
	end

	local OptionsW = D.link(View.Right, "Options", W, u(5), D.DIM, function(Hit)
		local BoxAt = Hit.AbsolutePosition - D.over.AbsolutePosition
		Menu(BoxAt.X + Hit.AbsoluteSize.X - u(130), BoxAt.Y + u(28), LogOptions(Log))
	end, true)
	local Room = W - OptionsW - u(24)
	local Name, NameW = D.text(View.Right, Clean(Log.Instance.Name, 200), 0, u(5), D.WHITE, { w = math.min(Room, D.measure(Clean(Log.Instance.Name, 200)) + 4) })
	View.StateX = NameW + u(14)
	View.StateLabel = D.text(View.Right, Log.Instance.ClassName .. (State(Log) and ", " .. State(Log) or ""), View.StateX, u(5), D.HINT, { w = math.max(0, Room - View.StateX) })
	D.rule(View.Right, 0, u(34), W, LINE)

	View.Index = setmetatable({}, { __mode = "k" })
	View.C = List(View.Right, 0, u(36), W, H - u(36 + 36), function()
		local Bar, Page = Pages(Log)
		local First, Final = Bar:GetIndexRanges(Page)
		local Out = {}
		for i = First, math.min(Final, Count(Log)) do
			local Call = CallAt(Log, i)
			if Call and not View.Index[Call] then
				View.Index[Call] = i
			end
			table.insert(Out, Call)
		end
		return Out
	end, function(Call)
		return u(ArgLines(Call) * 24 + 40)
	end, MakeCall(Log), u(View.Calls), function(Up) View.Calls = Up end)
	PageBar(Type, View.Right, W, H - u(24))
end

local function MakeLog(Type)
	return function(Frame, Log, _, W)
		local View = Views[Type]
		local Text = Clean(Log.Instance.Name, 100)
		D.text(Frame, SHORT[Log.Instance.ClassName] or "", 0, u(5), D.HINT)
		local Calls = D.text(Frame, "", W, u(5), D.HINT, { num = true, right = true, w = u(76) })
		local Name = D.text(Frame, Text, u(32), u(5), View.Log == Log and D.WHITE or D.DIM, { w = W - u(32 + 80) })
		local function Rest()
			return View.Log == Log and D.WHITE or State(Log) and D.HINT or D.DIM
		end
		Hover(D.hit(Frame, 0, 0, W, u(30), function()
			if View.Log ~= Log then
				Pick(Type, Log)
			end
		end, function()
			MenuAtMouse(LogOptions(Log))
		end), Name, Rest)
		local Shown, Was
		return function()
			local Now = State(Log) or "x" .. Count(Log)
			if Now ~= Shown then
				Shown = Now
				Calls.Text = Now
			end
			local Color = Rest()
			if Color ~= Was then
				Was = Color
				Name.TextColor3 = Color
			end
		end
	end
end

local function DrawLists(Type)
	local View = Views[Type]
	local X, Y = Left(), u(124)
	local H = D.H - u(36) - Y
	View.Empty = D.text(D.root, #LogsOf(Type) == 0 and (Type == "Outgoing" and "Nothing sent yet" or "Nothing received yet") or "", X, Y + u(5), D.HINT, { w = u(Split), free = true })
	View.L = List(D.root, X, Y, u(Split), H, function() return LogsOf(Type) end, function() return u(30) end, MakeLog(Type), u(View.List), function(Up) View.List = Up end)

	-- the line between the two sides can be dragged
	local Bar = D.frame(D.root, X + u(Split + 20), Y, 1, H, LINE)
	local Grip = D.hit(D.root, X + u(Split + 12), Y, u(16), H)
	Grip.MouseEnter:Connect(function() Bar.BackgroundColor3 = D.DIM end)
	Grip.MouseLeave:Connect(function() if Bar.Parent and not Window.Drag then Bar.BackgroundColor3 = LINE end end)
	Grip.MouseButton1Down:Connect(function()
		local From, Start = (D.mouse()), Split
		Window.Drag = function(Done)
			Split = clamp(floor(Start + ((D.mouse()) - From) / D.k + 0.5), 180, 440)
			if Bar.Parent then
				Bar.Position = UDim2.fromOffset(floor(X + u(Split + 20) + 0.5), Bar.Position.Y.Offset)
			end
			if Done then
				S.SaveManager:SetState("ListWidth404", Split)
				S.Repaint = true
			end
		end
	end)

	DrawCalls(Type)
end

local function SyncLists(Type)
	local View = Views[Type]
	View.L.Sync()
	local Text = #View.L.Things == 0 and (Type == "Outgoing" and "Nothing sent yet" or "Nothing received yet") or ""
	if View.Empty.Text ~= Text then
		View.Empty.Text = Text
	end
	if View.C then
		View.C.Sync()
		local Log = View.Log
		local Now = Log.Instance.ClassName .. (State(Log) and ", " .. State(Log) or "")
		if View.StateLabel.Text ~= Now then
			View.StateLabel.Text = Now
		end
		PageBar(Type, View.Right, u(912 - Split - 40), D.H - u(36) - u(124) - u(24))
	end
end

------------------------------------------------------------------------------------------ one call up close

-- code with its greys, as one marked-up line per line
local function Marked(Code)
	local Lines, Tags = {}, {}
	local Plain = string.split(Code, "\n")
	if #Code < 60000 then
		local Ok, Rich = pcall(Highlighter.Run, Code)
		if Ok then
			local Open
			for i, Line in string.split(Rich, "\n") do             -- a comment can go over several lines
				local Start = Open or ""
				for Tag in string.gmatch(Line, "<[^>]+>") do
					Open = Tag ~= "</font>" and Tag or nil
				end
				Tags[i] = Start .. Line .. (Open and "</font>" or "")
			end
		end
	end
	for i, Line in Plain do
		Lines[i] = { Text = string.gsub(Line, "\t", "    "), Rich = Tags[i] and string.gsub(Tags[i], "\t", "    ") }
	end
	return Lines
end

local function Wrapped(Text, Columns)
	local Lines = {}
	Text = string.sub(Text, 1, 20000)
	local Length = utf8.len(Text) or #Text
	local At = 1
	while At <= Length or #Lines == 0 do
		local From, To = utf8.offset(Text, At), utf8.offset(Text, math.min(At + Columns, Length + 1))
		table.insert(Lines, string.sub(Text, From, To - 1))
		At += Columns
	end
	return Lines
end

local function ArgumentLines(Info, W)
	local Lines = {}
	local Columns = math.max(10, floor((W - u(40 + 120)) / D.cw))
	for i = 1, S.GetTableLength(Info.Arguments) do
		local Value = Info.Arguments[i]
		local First = #Lines + 1
		if type(Value) == "table" then
			local Ok, Text = pcall(S.LuaEncode, Value, { Prettify = true, InsertCycles = true })
			for _, Line in Marked(Ok and Text or "-- couldn't be written out: " .. tostring(Text)) do
				table.insert(Lines, Line)
			end
		else
			local Ok, Text = pcall(Helper.QuickSerializeArgument, Value)
			for _, Line in Wrapped(Clean(Ok and Text or typeof(Value)), Columns) do
				table.insert(Lines, { Text = Line })
			end
		end
		Lines[First].Head, Lines[First].Kind = tostring(i), typeof(Value)
		table.insert(Lines, { Text = "" })
	end
	if #Lines == 0 then
		Lines[1] = { Text = "No arguments" }
	end
	return Lines, u(40)
end

local function FunctionLines(Info, W)
	local Ok, Text = pcall(CodeGen.BuildFunctionInfo, CodeGen, Info)
	if not Ok then
		Text = `<b>Function:</b> {tostring(Info.Function)}\n<b>Type:</b> {typeof(Info.Function)}\n<b>Not readable:</b> {tostring(Text)}`
	end
	local Lines = {}
	local Columns = math.max(10, floor((W - u(170)) / D.cw))
	for _, Line in string.split(Text, "\n") do
		local Head, Value = string.match(Line, "^<b>(.-):?</b>:?%s*(.*)$")
		for i, Part in Wrapped(Clean(Value or Line), Columns) do
			table.insert(Lines, { Text = Part, Head = i == 1 and Head or nil })
		end
	end
	return Lines, u(160)
end

local function DrawBody(Type)
	local View = Views[Type]
	local Info = View.Info
	if View.Leave then
		View.Leave()
	end
	if View.BodyFrame and View.BodyFrame.Parent then
		View.BodyFrame:Destroy()
	end
	local Y = u(208)
	local W, H = u(912), D.H - u(36 + 44) - Y
	local Body = D.frame(D.root, Left(), Y, W, H)
	View.BodyFrame = Body

	for _, Tab in InfoTabs do                                     -- a plugin's own tab
		if Tab.Name == View.Tab then
			local Scale = Interface.New("UIScale", { Scale = D.k, Parent = Tab.Frame })
			Tab.Frame.Position, Tab.Frame.Size = UDim2.fromOffset(0, 0), UDim2.fromScale(1 / D.k, 1 / D.k)
			Tab.Frame.Visible = true
			Tab.Frame.Parent = Body
			View.Leave = function()                                 -- it's kept for the next call
				View.Leave = nil
				Tab.Frame.Parent = nil
				Scale:Destroy()
			end
			return
		end
	end

	local Lines, Indent
	if View.Tab == "Code" then
		local Ok, Code = pcall(CodeGen.BuildCallCode, CodeGen, Info)
		Lines, Indent = Marked(Ok and Code or "-- couldn't write the code: " .. tostring(Code)), 0
	elseif View.Tab == "Function info" then
		Lines, Indent = FunctionLines(Info, W)
	else
		Lines, Indent = ArgumentLines(Info, W)
	end
	local Longest = 0
	for _, Line in Lines do
		Longest = math.max(Longest, utf8.len(Line.Text) or #Line.Text)
	end
	local Wide = math.max(W - u(12), Indent + Longest * D.cw + u(24))
	List(Body, 0, 0, W, H, function() return Lines end, function() return u(21) end, function(Frame, Line)
		if Line.Head then
			D.text(Frame, Line.Head, 0, 0, D.HINT)
		end
		if Line.Kind then
			D.text(Frame, Line.Kind, W - u(12), 0, D.HINT, { right = true })
		end
		if Line.Text ~= "" then
			D.text(Frame, Line.Text, Indent, 0, D.WHITE, { mono = true, rich = Line.Rich })
		end
	end, u(View.Body), function(Up) View.Body = Up end, Wide > W - u(12) and Wide or nil)
end

local function DrawInfo(Type)
	local View = Views[Type]
	local Info, Log = View.Info, View.InfoLog
	local X, Y, W = Left(), u(124), u(912)

	local BackW = D.link(D.root, "Back", X, Y + u(5), D.DIM, function() Window.Back() end)
	local When = "#" .. Info.Order .. "  " .. os.date("%X", floor(Info.CreationTime))
	local WhenW = select(2, D.text(D.root, When, X + W, Y + u(5), D.HINT, { num = true, right = true }))
	local Name = Clean(Info.Instance.Name, 200)
	local Room = W - BackW - WhenW - u(60)
	local _, NameW = D.text(D.root, Name, X + BackW + u(28), Y + u(5), D.WHITE, { w = math.min(D.measure(Name) + 4, Room) })
	if Room - NameW > u(60) then
		D.text(D.root, Info.Instance.ClassName .. (Info.Blocked and ", blocked" or ""), X + BackW + u(28 + 14) + NameW, Y + u(5), D.HINT, { w = Room - NameW - u(14) })
	end

	-- the tabs, chosen the way the window's own options are
	local Names, At, Labels = { "Arguments", "Code", "Function info" }, X, {}
	for _, Tab in InfoTabs do
		table.insert(Names, Tab.Name)
	end
	if not table.find(Names, View.Tab) then
		View.Tab = "Arguments"
	end
	local Under
	for _, Tab in Names do
		local Label, Wide = D.text(D.root, Clean(Tab, 40), At, Y + u(42), View.Tab == Tab and D.WHITE or D.DIM)
		local Here = At
		Labels[Tab] = { Label, Here, Wide }
		Hover(D.hit(D.root, Here, Y + u(40), Wide, u(27), function()
			if View.Tab == Tab then
				return
			end
			D.fade(Labels[View.Tab][1], D.DIM)
			D.fade(Label, D.WHITE)
			View.Tab, View.Body = Tab, 0
			local FromX, FromW = Under.Position.X.Offset, Under.Size.X.Offset
			D.anim(Under, 0.5, D.glide, function(v)
				Under.Position = UDim2.fromOffset(floor(FromX + (Here - FromX) * v + 0.5), Under.Position.Y.Offset)
				Under.Size = UDim2.fromOffset(floor(FromW + (Wide - FromW) * v + 0.5), 1)
			end)
			DrawBody(Type)
		end), Label, function() return View.Tab == Tab and D.WHITE or D.DIM end)
		At += Wide + u(24)
	end
	Under = D.rule(D.root, Labels[View.Tab][2], Y + u(64), Labels[View.Tab][3], D.WHITE)

	DrawBody(Type)

	-- what can be done with it
	local Manager = S.CobaltPluginManager
	local Added = Manager and Manager.Registry.UIHooks.RemoteInfo.Tabs[View.Tab]
	local Buttons = Added and Added.DisableDefaults and {} or Footer(Info, Log)
	for _, Button in Added and Added.Buttons or {} do
		table.insert(Buttons, Button)
	end
	local Total = u(32) * (#Buttons - 1)
	for _, Button in Buttons do
		Total += D.measure(Clean(Button.Title, 40))
	end
	local BX, BY = (D.W - Total) / 2, D.H - u(36 + 20)
	for _, Button in Buttons do
		local Here = BX
		BX += D.link(D.root, Clean(Button.Title, 40), Here, BY, D.WHITE, function()
			Menu(Here - u(20), BY - u(8), Button.Options, true)
		end) + u(32)
	end
end

function Window.Back()
	local View = Win:at() and Views[Win:at()]
	if View and View.Info then
		View.Info, View.InfoLog = nil, nil
		D.turn()
	end
end

for Type, View in Views do
	Window.Tabs[Type] = function()
		if View.Info then
			DrawInfo(Type)
		else
			DrawLists(Type)
		end
		D.leave = function()
			if View.Leave then
				View.Leave()
			end
			View.L, View.C, View.Right, View.Bar, View.BodyFrame = nil, nil, nil, nil, nil
			CloseMenu()
			Window.Drag = nil
			Dirty[Type] = true
		end
		local Waited = 1
		D.step = function(dt)
			Waited += dt
			if View.L and Waited > 0.1 and (Dirty[Type] or S.ListsChanged) then
				Waited, Dirty[Type], S.ListsChanged = 0, false, false
				SyncLists(Type)
			end
		end
	end
end

------------------------------------------------------------------------------------------ search

function Window.Tabs.Search()
	local X, Y, W = Left(), u(124), u(912)
	local Found, Results = {}, nil
	local function Look()
		Found = {}
		local Text = string.lower(Search.Text)
		for _, Type in { "Outgoing", "Incoming" } do
			for _, Log in S.Logs[Type] do
				if not Search.Hidden[Log.Instance.ClassName] and string.find(string.lower(Log.Instance.Name), Text, 1, true) then
					table.insert(Found, Log)
				end
			end
		end
		table.sort(Found, function(A, B)
			local a, b = string.lower(A.Instance.Name), string.lower(B.Instance.Name)
			if a ~= b then
				return a < b
			elseif A.Type ~= B.Type then
				return A.Type > B.Type
			end
			return A.Index < B.Index
		end)
	end
	local function Update(Keep)
		Look()
		Search.At = Keep and clamp(Search.At, 1, math.max(1, #Found)) or 1
		if Results then
			Results.Sync()
		end
	end
	local function Enter(Log)
		Log = Log or Found[Search.At]
		if Log then
			local View = Views[Log.Type]
			if Count(Log) > 0 then
				View.Log, View.Calls = Log, 0
			end
			View.Info, View.InfoLog = nil, nil
			Win:go(Log.Type)
		end
	end

	local Box = D.field(D.root, X, Y + u(4), W, Search.Text, "Name of a remote", function(_, Pressed)
		if Pressed then
			Enter()
		end
	end, function(Text)
		Search.Text = Text
		Update()
	end)

	local At, All = Y + u(52), nil
	local Labels = {}
	local FX = X
	local function Colors()
		for Class, Label in Labels do
			D.fade(Label, not Search.Hidden[Class] and D.WHITE or D.HINT)
		end
		D.fade(All, next(Search.Hidden) == nil and D.WHITE or D.HINT)
	end
	local AllW
	All, AllW = D.text(D.root, "All", FX, At, next(Search.Hidden) == nil and D.WHITE or D.HINT)
	D.hit(D.root, FX, At - u(3), AllW, u(26), function()
		Search.Hidden = {}
		Colors()
		Update()
	end)
	FX += AllW + u(24)
	for _, Class in CLASSES do
		local Label, Wide = D.text(D.root, Class, FX, At, not Search.Hidden[Class] and D.WHITE or D.HINT)
		Labels[Class] = Label
		D.hit(D.root, FX, At - u(3), Wide, u(26), function()
			Search.Hidden[Class] = not Search.Hidden[Class] or nil
			Colors()
			Update()
		end)
		FX += Wide + u(24)
	end

	Look()
	Search.At = clamp(Search.At, 1, math.max(1, #Found))
	Results = List(D.root, X, Y + u(92), W, D.H - u(36 + 92) - Y, function() return Found end, function() return u(30) end, function(Frame, Log, _, Wide)
		D.text(Frame, SHORT[Log.Instance.ClassName] or "", 0, u(5), D.HINT)
		local Name = D.text(Frame, Clean(Log.Instance.Name, 200), u(32), u(5), D.DIM, { w = Wide - u(150) })
		D.text(Frame, Log.Type, Wide, u(5), D.HINT, { right = true })
		local Hit = D.hit(Frame, 0, 0, Wide, u(30), function() Enter(Log) end)
		Hit.MouseEnter:Connect(function()
			Search.At = table.find(Found, Log) or 1
			Results.Fill()
		end)
		return function(i)
			Name.TextColor3 = i == Search.At and D.WHITE or D.DIM
		end
	end)

	Search.Key = function(Code)
		if Code == Enum.KeyCode.Up or Code == Enum.KeyCode.Down then
			Search.At = clamp(Search.At + (Code == Enum.KeyCode.Up and -1 or 1), 1, math.max(1, #Found))
			Results.Fill()
			Results.Show(Search.At)
		elseif Code == Enum.KeyCode.Return and not Box:IsFocused() then
			Enter()
		end
	end
	D.leave = function()
		Search.Key = nil
	end
	local Waited = 0
	D.step = function(dt)
		if Search.Focus then
			Search.Focus = false
			Box:CaptureFocus()
		end
		Waited += dt
		if Waited > 0.5 then
			Waited = 0
			if Dirty.Search then
				Dirty.Search = false
				Update(true)
			end
		end
	end
end

------------------------------------------------------------------------------------------ settings pages

-- Each kind of thing: its height, and a function that draws it at X, Y
local Kinds = {}

local function Block(Item, W)
	if Item.Visible == false then
		return 0
	end
	return Kinds[Item.Kind](Item, W)
end

function Kinds.toggle(Item, W)
	return u(38), function(Parent, X, Y)
		D.text(Parent, Clean(Item.Text), X, Y + u(8), D.WHITE, { w = W - 13 * D.C })
		local Switch = D.switch(Parent, X + W, Y + u(8), Item.Setting.Value, function()
			Item.Setting:SetValue(not Item.Setting.Value)
		end)
		table.insert(Syncs, function() Switch.set(Item.Setting.Value) end)
	end
end

local function Chosen(Item)
	local Value = Item.Setting.Value
	if not Item.Multi then
		return Value ~= nil and Value ~= "" and Clean(Value, 40) or "None"
	end
	local Names = {}
	for _, Name in Item.Names do
		if Value[Name] then
			table.insert(Names, Clean(Name, 30))
		end
	end
	return #Names == 0 and "None" or #Names == 1 and Names[1] or `{Names[1]}, +{#Names - 1}`
end

function Kinds.pick(Item, W)
	return u(38), function(Parent, X, Y)
		D.text(Parent, Clean(Item.Text), X, Y + u(8), D.WHITE)
		local Text = Chosen(Item)
		D.link(Parent, Text, X + W, Y + u(8), D.DIM, function(Hit)
			local Options = {}
			for _, Name in Item.Names do
				table.insert(Options, {
					Text = tostring(Name),
					CloseOnClick = not Item.Multi,
					On = function()
						return if Item.Multi then Item.Setting.Value[Name] == true else Item.Setting.Value == Name
					end,
					Callback = function()
						if Item.Multi then
							local Value = table.clone(Item.Setting.Value)
							Value[Name] = not Value[Name]
							Item.Setting:SetValue(Value)
						else
							Item.Setting:SetValue(Name)
						end
					end,
				})
			end
			local At = Hit.AbsolutePosition - D.over.AbsolutePosition
			Menu(At.X - u(20), At.Y + u(28), Options)
		end, true)
		table.insert(Syncs, function()
			if Chosen(Item) ~= Text then
				S.Repaint = true
			end
		end)
	end
end

function Kinds.field(Item, W)
	return u(44), function(Parent, X, Y)
		D.text(Parent, Clean(Item.Text), X, Y + u(8), D.WHITE, { w = W - u(150) })
		local Box = D.field(Parent, X + W - u(130), Y + u(8), u(130), Item.Setting.Value, Item.Hint or "", function(Text)
			Item.Setting:SetValue(Text)
		end)
		table.insert(Syncs, function()
			if not Box:IsFocused() and Box.Text ~= Item.Setting.Value then
				Box.Text = Item.Setting.Value
			end
		end)
	end
end

function Kinds.button(Item)
	return u(34), function(Parent, X, Y)
		return D.link(Parent, Clean(Item.Text, 60), X, Y + u(6), D.WHITE, function()
			if Item.Click then
				Item.Click()
			end
		end)
	end
end

function Kinds.row(Item, W)
	return u(34), function(Parent, X, Y)
		for _, Inner in Item.Items do
			local _, Draw = Block(Inner, W)
			if Draw then
				X += (Draw(Parent, X, Y) or 0) + u(24)
			end
		end
	end
end

function Kinds.label(Item, W)
	local Text = string.gsub(tostring(Item.Text), "<[^>]+>", "")
	local Lines = Break(Text, W)
	return u(#Lines * 21 + 10), function(Parent, X, Y)
		for i, Line in Lines do
			if Line ~= "" then
				D.text(Parent, Line, X, Y + u((i - 1) * 21 + 4), Item.Bright and D.WHITE or D.DIM, { w = W + 4 })
			end
		end
	end
end

function Kinds.remotes(Item, W)
	local Logs = Item.List.Value
	return #Logs == 0 and u(34) or u(#Logs * 28 + 40), function(Parent, X, Y)
		if #Logs == 0 then
			D.text(Parent, Item.Empty or "Nothing here", X, Y + u(6), D.HINT, { w = W })
			return
		end
		local function Remove(Log)
			if Item.Removed then
				Item.Removed(Log)
			end
			Item.List:RemoveFromList(Log)
		end
		for i, Log in Logs do
			local At = Y + u((i - 1) * 28 + 4)
			local Wide = D.link(Parent, "Remove", X + W, At, D.DIM, function() Remove(Log) end, true)
			D.text(Parent, `{Clean(Log.Instance.Name, 100)} ({Log.Type})`, X, At, D.WHITE, { w = W - Wide - u(16) })
		end
		D.link(Parent, "Remove all", X, Y + u(#Logs * 28 + 8), D.WHITE, function()
			for _, Log in table.clone(Logs) do
				Remove(Log)
			end
			Toast.success("Removed all remotes")
		end)
	end
end

local Hosted = {}
local function DrawSections(Page, Name)
	table.clear(Syncs)
	local X, Y, W = Left(), u(124), u(912)
	local Column = u(424)
	local Plan, Tall = {}, { 0, 0 }
	for _, Section in Page.Sections do
		local Side = Section.Side or (Tall[1] <= Tall[2] and 1 or 2)
		local Height, Parts = u(38), {}
		for _, Item in Section.Items do
			local H, Draw = Block(Item, Column)
			if Draw then
				table.insert(Parts, { Height, Draw })
				Height += H
			end
		end
		local Own = Section.Parent and #Section.Parent:GetChildren() > 1
		if Own then
			table.insert(Parts, { Height, function(Parent, PX, PY)
				local Scale = Interface.New("UIScale", { Scale = D.k, Parent = Section.Parent })
				Section.Parent.Position, Section.Parent.Size = UDim2.fromOffset(PX, PY), UDim2.fromOffset(424, 0)
				Section.Parent.Parent = Parent
				table.insert(Hosted, function()
					Section.Parent.Parent = nil
					Scale:Destroy()
				end)
			end })
			Height += (Section.OwnHeight or u(60)) + u(10)
		end
		table.insert(Plan, { Section, Side, Tall[Side], Parts })
		Tall[Side] += Height + u(30)
	end

	local Frame = D.scroll(D.root, X, Y, W + u(14), D.H - u(36) - Y, math.max(Tall[1], Tall[2]), u(Scrolled[Name]))
	Frame:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		Scrolled[Name] = Frame.CanvasPosition.Y / D.k
	end)
	for _, Entry in Plan do
		local Section, SX, Top = Entry[1], Entry[2] == 1 and 0 or W - Column, Entry[3]
		D.text(Frame, Clean(Section.Name, 60), SX, Top + u(4), D.HINT, { w = Column })
		D.rule(Frame, SX, Top + u(30), Column, LINE)
		for _, Part in Entry[4] do
			local Ok, Problem = pcall(Part[2], Frame, SX, Top + Part[1])
			if not Ok then
				warn("[Cobalt] " .. tostring(Problem))
			end
		end
	end

	D.leave = function()
		for _, Free in Hosted do
			Free()
		end
		table.clear(Hosted)
		table.clear(Syncs)
	end
	D.step = function()
		if S.ListsChanged then
			S.ListsChanged = false
			S.Repaint = true
		end
		for _, Section in Page.Sections do                           -- a plugin's own frames decide how tall they are
			local Host = Section.Parent
			if Host and Host.Parent and math.abs((Section.OwnHeight or 0) - Host.AbsoluteSize.Y) > 1 then
				Section.OwnHeight = Host.AbsoluteSize.Y
				S.Repaint = true
			elseif Host and not Host.Parent and #Host:GetChildren() > 1 then
				S.Repaint = true
			end
		end
	end
end

local SettingsPage = Sections.new()
do
	local function Add(Name, Side)
		local Section = SettingsPage:CreateSection(Name)
		Section.Side = Side
		return Section
	end

	local Code = Add("Code generation", 1)
	Code:CreateDropdown("InstancePathLookupChain", { Text = "Path lookup", Values = { "Index", "WaitForChild", "FindFirstChild" }, Default = "Index" })
	Code:CreateDropdown("EventReferenceStrategy", { Text = "Events without a parent", Values = { "GetNil", "Upvalue Lookup" }, Default = "GetNil" })
	Code:CreateCheckbox("CacheInstancePaths", { Text = "Cache event paths" })
	Code:CreateCheckbox("ShowWatermark", { Text = "Show Cobalt watermark", Default = true })

	local Filter = Add("Filter", 2)
	Filter:CreateDropdown("IgnoredRemotesDropdown", { Text = "Ignore", Values = CLASSES, Default = { "BindableEvent", "BindableFunction" }, Multi = true, AllowNull = true, Callback = function()
		Dirty.Outgoing, Dirty.Incoming = true, true
	end })
	Filter:CreateCheckbox("AutoIgnoreSpammyEvents", { Text = "Auto ignore spammy events" })
	Filter:CreateCheckbox("LogActors", { Text = "Log events from actors", Default = true })
	Filter:CreateCheckbox("IgnorePlayerModule", { Text = "Ignore PlayerModule remotes", Default = true })
	Filter:CreateCheckbox("ShowExecutorLogs", { Text = `Show {S.ExecutorName}'s own calls`, Default = true, Callback = function()
		table.clear(PageOf)
		Dirty.Outgoing, Dirty.Incoming = true, true
	end })
	Filter:CreateCheckbox("LogBlockedRemotes", { Text = "Log blocked remotes", Default = true })
	Filter:CreateButton("Reset filters", function()
		for _, Idx in { "IgnoredRemotesDropdown", "AutoIgnoreSpammyEvents", "LogActors", "IgnorePlayerModule", "ShowExecutorLogs", "LogBlockedRemotes" } do
			Setting[Idx]:Reset()
		end
		Toast.success("Successfully reset remote filtering to default")
	end)

	local Main = Add("Main", 1)
	Main:CreateDropdown("WindowSize404", { Text = "Window size", Values = { "50%", "60%", "70%", "80%", "90%", "100%" }, Default = "80%", Callback = function(Value)
		if Win then
			Win:resize((tonumber(string.match(Value, "%d+")) or 80) / 100)
		end
	end })
	Main:CreateTextBox("MaxItemPerPages", { Text = "Calls per page", Default = 20, NumericOnly = true, Callback = function()
		table.clear(PageOf)
	end })
	Main:CreateCheckbox("ExecuteOnTeleport", { Text = "Load again after a teleport" })
	Main:CreateCheckbox("UseAlternativeHooks", { Text = "Alternative hooks (next load)" })
	Main:CreateCheckbox("AnticheatBypass", { Text = "Anticheat bypass (next load)" })
	local Anticheat = need("Anticheats")
	if Anticheat.Disabled then
		Main:AddLabel("Anticheat detected: " .. Anticheat.Name)
	end
	Main:CreateButton("Clear all logs", function()
		S.ClearLogs()
	end)

	local function Without(Undo)
		return function(Log)
			Undo(Log)
		end
	end
	Add("Ignored", 2):CreateRemoteList("IgnoredRemotes", { NullMessage = "No remotes have been ignored yet.", Callback = Without(function(Log)
		if Log.Ignored then
			Log:Ignore()                                            -- also tells the actors
		end
	end) })
	Add("Blocked", 2):CreateRemoteList("BlockedRemotes", { NullMessage = "No remotes have been blocked yet.", Callback = Without(function(Log)
		if Log.Blocked then
			Log:Block()
		end
	end) })

	local Files = Add("Logging", 1)
	local Session
	local function SessionText()
		return "This session: " .. (S.LogFileName and string.gsub(S.LogFileName, "Cobalt/Logs/", "") or "not logging")
	end
	Files:CreateCheckbox("EnableLogging", { Text = "Save calls to a file", Callback = function(On)
		S.SetLogging(On)
		Session.Text = SessionText()
		Toast.success(`Successfully {On and "enabled" or "disabled"} file logging`)
	end })
	Session = Files:AddLabel(SessionText())
	Files:AddLabel("Folder: Cobalt/Logs")
	local Row = Files:CreateRow()
	Row:CreateButton("Copy name", function()
		if not S.LogFileName then
			return Toast.error("File logging is not enabled")
		end
		Copy("session name", function() return (string.gsub(S.LogFileName, "Cobalt/Logs/", "")) end)
	end)
	Row:CreateButton("Copy path", function()
		if not S.LogFileName then
			return Toast.error("File logging is not enabled")
		end
		Copy("log path", function() return S.LogFileName end)
	end)
	Row:CreateButton("Export to HTML", function()
		Toast.promise(function(Say)
			assert(typeof(writefile) == "function", "this executor has no writefile")
			local Calls = Exporter:FetchAllLogs()
			Say("Sorting calls...")
			Exporter:SortCalls(Calls)
			local Session = Exporter:GetSessionData(Calls)
			local Events, Strings = Exporter:ProcessCalls(Calls, Session, Say)
			local Name = `Cobalt_Session_{os.time()}.html`
			writefile(Name, Exporter:ExportSessionToHTML(Events, Strings, Session))
			return Name
		end, { loadingText = "Starting export...", successText = "Saved as %s", errorText = "Export failed: %s" })
	end)

	local Support = S.ExecutorSupport
	local Info = Add("Support", 2)
	local Missing = Support.FailedChecks.Essential
	Info:AddLabel(`{S.ExecutorName}: {#Missing == 0 and "everything works" or #Missing .. " of the needed functions are missing"}`)
	for _, Name in Missing do
		Info:Add({ Kind = "label", Text = Name, Bright = true })
		Info:AddLabel(Clean(Support[Name].Details, 300))
	end
	if #Support.FailedChecks.NonEssential > 0 then
		Info:Add({ Kind = "label", Text = "Games can detect Cobalt, because this executor lacks:", Bright = true })
		for _, Name in Support.FailedChecks.NonEssential do
			Info:AddLabel(Name .. ": " .. Clean(Support[Name].Details, 300))
		end
	end

	local Credits = Add("Credits", 1)
	Credits:AddLabel("Cobalt by upio and deivid, in the 404 window.")
	Credits:AddLabel("LuaEncode by Chad Hyatt, Logger by ActualMasterOogway, icons for plugins by lucide.")
end

local PluginPage = Sections.new()
S.PluginSettings = PluginPage
local Installed = PluginPage:CreateSection("Plugins")
Installed:AddLabel("Looking for plugins...")

local Listed = 0
function Window.PluginsLoaded()
	local Registry = S.CobaltPluginManager.Registry
	Listed = #Registry.Plugins * 1000 + #Registry.Errored
	table.clear(Installed.Items)
	if #Registry.Plugins + #Registry.Errored == 0 then
		Installed:AddLabel("No plugins installed. They go into Cobalt/Plugins in the executor's workspace.")
	else
		Installed:AddLabel(`{#Registry.Plugins} loaded, {#Registry.Errored} with errors`)
	end
	for _, Broken in Registry.Errored do
		local File = string.match(Broken.FilePath, "([^/\\]+)$") or Broken.FilePath
		Installed:Add({ Kind = "label", Text = (Broken.Name or File) .. " (error)", Bright = true })
		Installed:AddLabel((Broken.Name and `v{Broken.Version}, by {Broken.Author}, {File}\n` or "") .. tostring(Broken.Error))
	end
	for _, Plugin in Registry.Plugins do
		local Data = Plugin.PluginData
		Installed:Add({ Kind = "label", Text = Data.Name, Bright = true })
		Installed:AddLabel(`v{Data.Version}, by {Data.Author}\n{Data.Description}`)
	end
end

function Window.Tabs.Settings()
	DrawSections(SettingsPage, "Settings")
end
function Window.Tabs.Plugins()
	DrawSections(PluginPage, "Plugins")
end

------------------------------------------------------------------------------------------ what plugins build with

S.CreateTabContent = function()
	local Container = Interface.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) })
	return Container, Interface.New("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		AutomaticCanvasSize = Enum.AutomaticSize.XY,
		CanvasSize = UDim2.fromScale(0, 0),
		ScrollBarThickness = 2,
		ScrollBarImageColor3 = EDGE,
		ScrollingDirection = Enum.ScrollingDirection.XY,
		Parent = Container,
	})
end

S.CreateRemoteInfoTab = function(_, Name, Frame)
	Frame.Parent = nil
	table.insert(InfoTabs, { Name = Name, Frame = Frame })
	S.Repaint = true
end

-- A plugin's own window over ours. Everything in it is in design px; a UIScale fits it to the screen.
local Modals, Modal = {}, nil
S.CreatePluginModal = function(Title: string)
	local Closed = need("Signal"):New()
	local Shade = Interface.New("TextButton", { BackgroundColor3 = Color3.new(), BackgroundTransparency = 0.4, Size = UDim2.fromScale(1, 1), Text = "", Visible = false, ZIndex = 10, Parent = D.over })
	local Frame = Interface.New("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.new(),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(640, 460),
		Text = "",
		Parent = Shade,
		["UIStroke"] = { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = EDGE, Thickness = 1 },
	})
	local Scale = Interface.New("UIScale", { Scale = D.k, Parent = Frame })
	local function Words(Text, Properties)
		local New = Interface.New("TextButton", { AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, RichText = false, Size = UDim2.fromOffset(0, 20), Text = Text, TextSize = 15 })
		for Key, Value in Properties do
			New[Key] = Value
		end
		return New
	end
	Words(Title, { Position = UDim2.fromOffset(20, 14), Parent = Frame })
	local Close = Words("Close", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 14), TextColor3 = D.DIM, Parent = Frame })
	local Content = Interface.New("ScrollingFrame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(20, 48), Size = UDim2.new(1, -40, 1, -64), AutomaticCanvasSize = Enum.AutomaticSize.XY,
		CanvasSize = UDim2.fromScale(0, 0), ScrollBarThickness = 2, ScrollBarImageColor3 = EDGE, ScrollingDirection = Enum.ScrollingDirection.Y, Parent = Frame })

	local Buttons, Contents, TabRow, FootRow = {}, {}, nil, nil
	local function Row(Position, Side)
		return Interface.New("Frame", { BackgroundTransparency = 1, Position = Position, Size = UDim2.new(1, -40, 0, 20), Parent = Frame,
			["UIListLayout"] = { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Side, Padding = UDim.new(0, 24) } })
	end
	local function Fit()
		local Top, Bottom = TabRow and 84 or 48, FootRow and 52 or 16
		for _, Object in { Content, table.unpack(Contents) } do
			Object.Position, Object.Size = UDim2.fromOffset(20, Top), UDim2.new(1, -40, 1, -Top - Bottom)
		end
	end

	local Self = { Container = Content, OnClose = Closed }
	function Self.Open()
		if Modal and Modal ~= Self then
			Modal.Close()
		end
		Modal = Self
		Shade.Visible = true
	end
	function Self.Close()
		if Shade.Visible then
			Shade.Visible = false
			Modal = nil
			Closed:Fire()
		end
	end
	function Self:SelectTab(Name: string)
		if not Buttons[Name] then
			return
		end
		for Other, Button in Buttons do
			Button.TextColor3 = Other == Name and D.WHITE or D.DIM
			Contents[Other].Visible = Other == Name
		end
		Self.Tab = Name
	end
	function Self:AddTab(Name: string)
		TabRow = TabRow or Row(UDim2.fromOffset(20, 50), Enum.HorizontalAlignment.Left)
		Content.Visible = false
		local Container, Inside = S.CreateTabContent()
		Container.Parent = Frame
		Contents[Name] = Container
		Buttons[Name] = Words(Name, { TextColor3 = D.DIM, Parent = TabRow })
		Buttons[Name].MouseButton1Click:Connect(function()
			Self:SelectTab(Name)
		end)
		Fit()
		for _, Object in Contents do
			Object.Position, Object.Size = UDim2.fromOffset(20, 84), UDim2.new(1, -40, 1, FootRow and -136 or -100)
		end
		Self:SelectTab(Self.Tab or Name)
		return Inside
	end
	function Self:AddFooterButton(_, Text: string, Options)
		FootRow = FootRow or Row(UDim2.new(0, 20, 1, -34), Enum.HorizontalAlignment.Center)
		local Button = Words(Text, { Parent = FootRow })
		Button.MouseButton1Click:Connect(function()
			local At = Button.AbsolutePosition - D.over.AbsolutePosition
			Menu(At.X - u(20), At.Y - u(6), Options, true)
		end)
		Fit()
		for _, Object in Contents do
			Object.Size = UDim2.new(1, -40, 1, -136)
		end
		return Button
	end
	Shade.MouseButton1Click:Connect(Self.Close)
	Close.MouseButton1Click:Connect(Self.Close)
	table.insert(Modals, function()
		Scale.Scale = D.k
	end)
	return Self
end

------------------------------------------------------------------------------------------ messages

local Notes = {}
local function StepNotes(dt)
	local Waiting = Toast.Waiting
	if #Waiting > 0 and (#Notes == 0 or Notes[#Notes].Age > 0.15) then
		local Note = table.remove(Waiting, 1)
		Note.Age, Note.Left, Note.Lift = 0, Note.Time, 0
		table.insert(Notes, Note)
		if #Notes > 3 then
			Notes[1].Left = math.min(Notes[1].Left, 0)
			Notes[1].Busy = false
		end
	end
	for i = #Notes, 1, -1 do
		local Note = Notes[i]
		Note.Age += dt
		if not Note.Busy then
			Note.Left -= dt
		end
		if Note.Left < -0.25 then
			if Note.Frame then
				Note.Frame:Destroy()
			end
			table.remove(Notes, i)
			continue
		end
		if Note.Shown ~= Note.Text or not Note.Frame then
			Note.Shown = Note.Text
			if Note.Frame then
				Note.Frame:Destroy()
			end
			local Text = Clean(Note.Text, 200)
			local W = floor(math.min(D.measure(Text), u(420)) + u(36))
			Note.W, Note.Frame = W, D.frame(D.over, 0, 0, W, floor(u(38)), EDGE)
			Note.Frame.ZIndex = 30
			Note.Inside = D.frame(Note.Frame, 1, 1, W - 2, floor(u(38)) - 2, D.grey(0))
			Note.Label = D.text(Note.Inside, Text, u(18) - 1, u(9) - 1, D.WHITE, { w = W - u(30) })
			Note.Alpha = nil
		end
		local Goal = (#Notes - i) * u(46)
		Note.Lift += (Goal - Note.Lift) * (1 - math.exp(-dt / 0.08))
		local Alpha = math.min(Note.Age / 0.2, 1, 1 + Note.Left / 0.25)
		Note.Frame.Position = UDim2.fromOffset(floor(D.W - u(28) - Note.W), floor(D.H - u(28 + 38) - Note.Lift + (1 - math.min(Note.Age / 0.2, 1)) * u(12)))
		if Alpha ~= Note.Alpha then
			Note.Alpha = Alpha
			Note.Frame.BackgroundTransparency, Note.Inside.BackgroundTransparency, Note.Label.TextTransparency = 1 - Alpha, 1 - Alpha, 1 - Alpha
		end
	end
end

------------------------------------------------------------------------------------------ the window

function Window.Create(UI)
	S.Connect(S.Communicator.Event:Connect(function(_, Type)
		Dirty[Type], Dirty.Search = true, true
	end))

	local Tabs = {}
	for _, Name in { "Outgoing", "Incoming", "Search", "Settings", "Plugins" } do
		table.insert(Tabs, { name = Name, page = Window.Tabs[Name] })
	end
	Win = UI.new({
		slot = "Cobalt",
		tabs = Tabs,
		onUnload = function()
			S.Unload()
		end,
		fit = function(Draw)
			D = Draw
			CloseMenu()
			for _, Fit in Modals do
				Fit()
			end
			for _, Note in Notes do
				if Note.Frame then
					Note.Frame:Destroy()
					Note.Frame = nil
				end
			end
		end,
		step = function(dt)
			if S.SettingsChanged then
				S.SettingsChanged = false
				for _, Sync in Syncs do
					Sync()
				end
			end
			if S.Repaint and not Window.Drag then
				if OpenMenu then                                       -- a choice with several answers stays open meanwhile
					local Kept = OpenMenu
					OpenMenu = nil
					S.Repaint = D.turn(true) == false
					OpenMenu = Kept
				else
					S.Repaint = D.turn(true) == false
				end
			end
			local Registry = S.CobaltPluginManager and S.CobaltPluginManager.Registry
			if Registry and Listed ~= #Registry.Plugins * 1000 + #Registry.Errored then       -- some take a while to start or fail
				Window.PluginsLoaded()
			end
			StepNotes(dt)
		end,
	})
	S.Window404 = Win
	Interface.SetFont(Win.draw.sans)                             -- what plugins make looks like the rest
	local Size = (tonumber(string.match(Setting.WindowSize404.Value, "%d+")) or 80) / 100
	if Size ~= 0.8 then
		Win:resize(Size)
	end

	local Input = S.UserInputService
	S.Connect(Input.InputChanged:Connect(function(Object)
		if Window.Drag and Object.UserInputType == Enum.UserInputType.MouseMovement then
			Window.Drag()
		end
	end))
	S.Connect(Input.InputEnded:Connect(function(Object)
		if Window.Drag and Object.UserInputType == Enum.UserInputType.MouseButton1 then
			local Drag = Window.Drag
			Window.Drag = nil
			Drag(true)
		end
	end))
	S.Connect(Input.InputBegan:Connect(function(Object)
		if not Win.open then
			return
		end
		local Key = Object.KeyCode
		if Key == Enum.KeyCode.K and Input:IsKeyDown(Enum.KeyCode.LeftControl) then
			Search.Focus = true
			Win:go("Search")
		elseif Key == Enum.KeyCode.Escape then
			if OpenMenu then
				CloseMenu()
			elseif Modal then
				Modal.Close()
			else
				Window.Back()
			end
		elseif Search.Key and (Win:at() == "Search") then
			Search.Key(Key)
		end
	end))
	return Win
end

return Window
