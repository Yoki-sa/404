-- Starts Cobalt: what the modules share, then the hooks, then the window.
local S = wax.shared
local Env = getgenv()

-- a Cobalt that's already running (this one or the original) goes first
if Env.Cobalt and Env.Cobalt.shared and Env.Cobalt.shared.Unload then
	pcall(Env.Cobalt.shared.Unload)
	task.wait(0.2)
end

S.CobaltStartTime = tick()
for _, Service in { "CoreGui", "Players", "RunService", "HttpService", "UserInputService", "StarterGui" } do
	S[Service] = cloneref(game:GetService(Service))
end
S.CobaltVerificationToken = S.HttpService:GenerateGUID()
S.Hooks = {}
S.Unloaded = false

-- without the window's code there's no point in hooking anything
local UI = loadstring(game:HttpGet(REPO .. "ui.lua"), "@404/ui.lua")()

S.ExecutorName = identifyexecutor()
S.SaveManager = need("SaveManager")
need("Settings")
S.ExecutorSupport = need("ExecutorSupport")
need("Connect")
S.Sonner = need("Toast")

if not S.Players.LocalPlayer then
	S.Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
end
S.LocalPlayer = S.Players.LocalPlayer
S.PlayerScripts = S.LocalPlayer:FindFirstChildOfClass("PlayerScripts")
if S.PlayerScripts then
	S.PlayerScripts = cloneref(S.PlayerScripts)
else
	local Added
	Added = S.Connect(S.LocalPlayer.ChildAdded:Connect(function(Child)
		if Child:IsA("PlayerScripts") then
			S.PlayerScripts = cloneref(Child)
			S.Disconnect(Added)
		end
	end))
end

------------------------------------------------------------------------------------------ shared by the hooks

S.gethui = function()
	return S.CoreGui
end
S.checkcaller = checkcaller or function()
	return nil
end
S.newcclosure = newcclosure
S.getrawmetatable = if S.ExecutorSupport["getrawmetatable"].IsWorking
	then (getrawmetatable or debug.getmetatable)
	else function()
		return setmetatable({}, {
			__index = function()
				return function() end
			end,
		})
	end
S.queue_on_teleport = queue_on_teleport or queueonteleport or function() end
S.Hooking = need("Hooking")

S.restorefunction = function(Function: (...any) -> ...any, Silent: boolean?)
	local Original = S.Hooks[Function]
	if Silent and not Original then
		return
	end
	assert(Original, "Function not hooked")

	if restorefunction and isfunctionhooked(Function) then
		restorefunction(Function)
	else
		S.Hooking.HookFunction(Function, Original)
	end
	S.Hooks[Function] = nil
end

S.IsPlayerModule = function(Origin: LocalScript | ModuleScript, Instance: Instance): boolean
	if Instance and Instance.ClassName ~= "BindableEvent" then
		return false
	end
	if not Origin or typeof(Origin) ~= "Instance" or not Origin.IsA(Origin, "LuaSourceContainer") then
		return false
	end

	local PlayerModule = Origin.FindFirstAncestor(Origin, "PlayerModule")
	if not PlayerModule then
		return false
	end
	if PlayerModule.Parent == nil then
		return true
	end
	if S.PlayerScripts then
		return compareinstances(PlayerModule.Parent, S.PlayerScripts)
	end
	return false
end
S.ShouldIgnore = function(Instance, Origin)
	return S.Settings.IgnoredRemotesDropdown.Value[Instance.ClassName] == true
		or (S.Settings.IgnorePlayerModule.Value and S.IsPlayerModule(Origin, Instance))
end

S.GetTableLength = function(Table)
	if type(rawget(Table, "n")) == "number" then
		return Table.n
	end
	local Length = 0
	for _ in next, Table do
		Length += 1
	end
	return Length
end

S.Communicator = Instance.new("BindableEvent")
S.Log = need("Log")
S.Logs = { Outgoing = {}, Incoming = {} }
S.NewLog = function(Instance, Type, Method, CallingScript)
	local Log = S.Log.new(Instance, Type, Method, S.GetTableLength(S.Logs[Type]) + 1, CallingScript)
	S.Logs[Type][Instance] = Log
	return Log
end

------------------------------------------------------------------------------------------ stopping

S.Unload = function()
	if S.Unloaded then
		return
	end
	S.Unloaded = true

	local Manager = S.CobaltPluginManager
	for _, Plugin in Manager and Manager.Registry.Plugins or {} do
		for _, Callback in Plugin.UnloadCallbacks or {} do
			task.spawn(pcall, Callback)
		end
	end

	for _, Connection in table.clone(S.Connections) do
		S.Disconnect(Connection)
	end

	local Metatable = S.getrawmetatable(game)
	local Oth, Restore = S.ExecutorSupport["oth"].IsWorking, S.ExecutorSupport["restorefunction"].IsWorking
	if Oth then
		pcall(oth.unhook, Metatable.__namecall)
		pcall(oth.unhook, Metatable.__newindex)
	elseif Restore and not S.AlternativeEnabled then
		pcall(restorefunction, Metatable.__namecall)
		pcall(restorefunction, Metatable.__newindex)
	else
		pcall(S.Hooking.HookMetaMethod, game, "__namecall", S.NamecallHook)
		pcall(S.Hooking.HookMetaMethod, game, "__newindex", S.NewIndexHook)
	end
	for Function, Original in table.clone(S.Hooks) do
		if Oth then
			task.spawn(pcall, oth.unhook, Function)
		elseif Restore then
			task.spawn(pcall, S.restorefunction, Function)
		else
			pcall(S.Hooking.HookFunction, Function, Original)
		end
	end

	if S.ActorCommunicator then
		pcall(function()
			S.ActorCommunicator:Fire("Unload")
		end)
	end

	Env.CobaltInitialized = false
	if Env.Cobalt == wax then
		Env.Cobalt = nil
	end
	S.Communicator:Destroy()
	if S.Window404 then
		S.Window404:unload()
	end
end

------------------------------------------------------------------------------------------ the rest

local CodeGen = need("Generator")
S.LuaEncode = need("LuaEncode")

-- every call into a file of its own session
local FileLogger = need("FileLog")
S.SetLogging = function(On: boolean)
	if S.LogConnection then
		S.Disconnect(S.LogConnection)
		S.LogConnection, S.LogFileName = nil, nil
	end
	if not On then
		return
	end

	S.LogFileName = `Cobalt/Logs/{string.gsub(DateTime.now():ToIsoDate(), ":", "_")}.log`
	local File = FileLogger.new(S.LogFileName, FileLogger.LOG_LEVELS.INFO, true)
	S.LogConnection = S.Connect(S.Communicator.Event:Connect(function(Remote, Type, Order)
		local Log = S.Logs[Type][Remote]
		local Call = Log and Log.Calls[Order]
		if not Call then
			return
		end

		local Name = Remote.Name
		local Success, Problem = pcall(function()
			local Code = CodeGen:BuildCallCode(setmetatable({ Instance = Remote, Type = Type }, { __index = Call }) :: any)
			local Path = CodeGen.GetFullPath(Remote, { DisableNilParentHandler = true })
			local Event = S.LuaEncode({
				RemoteInstanceInfo = { Name = Name, ClassName = Remote.ClassName, Path = Path },
				EventType = Type,
				CallOrderInLog = Order,
				DataFromHook = Call,
			}, { Prettify = true, InsertCycles = true, UseInstancePaths = true })

			File:Info(`{Type}:{Name}`, table.concat({
				`Instance: {Name} ({Remote.ClassName})`,
				`Path: {Path}`,
				`Status: {Call.Blocked and "Blocked" or "Allowed"}`,
				`Call Order In Log: {Order}`,
				"-------------------- Event Data --------------------",
				Event,
				"-------------------- Generated Code --------------------",
				Code,
			}, "\n\t"))
		end)
		if not Success then
			local Message = `Failed to log remote communication for {Type}:{Name} - {Problem}`
			File:Error("Logger", Message)
			warn("[Cobalt] " .. Message)
		end
	end))
end

local Anticheat = need("Anticheats")
if S.Settings.EnableLogging.Value then
	S.SetLogging(true)
end

local Started, Problem = pcall(function()
	need("Actors")                                               -- hooks this script's side and every actor
	S.Font = Font.fromEnum(Enum.Font.Gotham)
	local Window = need("Window")
	Window.Create(UI)

	S.CobaltPluginManager = need("Plugins")
	S.CobaltPluginManager.SetupPlugins()
	Window.PluginsLoaded()
end)
if not Started then
	S.Unload()
	error("[Cobalt] couldn't start: " .. tostring(Problem), 0)
end

S.Connect(S.LocalPlayer.OnTeleport:Connect(function()
	if not S.Settings.ExecuteOnTeleport.Value then
		return
	end
	S.queue_on_teleport(string.format([[
		if getgenv().CobaltAutoExecuted then
			return
		end
		getgenv().CobaltAutoExecuted = true
		loadstring(game:HttpGet("%s"))()
	]], REPO .. "cobalt.lua"))
end))

Env.Cobalt = wax
if Anticheat.Disabled then
	S.Sonner.success(`Cobalt has bypassed {Anticheat.Name} (anticheat detected)`)
end
