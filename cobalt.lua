-- Cobalt, the remote spy by upio and deivid (v0.4.1), in the 404 window. Works in any game:
--
--   loadstring(game:HttpGet("https://raw.githubusercontent.com/Yoki-sa/404/main/cobalt.lua"))()
--
-- Made by tools/cobalt.py out of cobalt/, so change things there.

local REPO = "https://raw.githubusercontent.com/Yoki-sa/404/main/"
local wax = { shared = {} }
local SRC, MODULES, loaded = {}, {}, {}
local function need(name)
	if loaded[name] == nil then
		local result = MODULES[name]()
		loaded[name] = if result == nil then true else result
	end
	return loaded[name]
end

SRC.ActorEnvironment = [=[
--[[

    Wax Environment replicated for actor env

]]

if getgenv().CobaltInitialized == true then
	return
end

getgenv().CobaltInitialized = true

type ActorData = {
	Token: string,

	IgnorePlayerModule: boolean,
	LogBlockedRemotes: boolean,
	UseAlternativeHooks: boolean,
	IgnoredRemotesDropdown: { [string]: boolean },

	ExecutorSupport: { [string]: { IsWorking: boolean } },
}

local Data: ActorData = COBALT_ACTOR_DATA

local ChannelId, CurrentActor = ...
local RelayChannel = get_comm_channel(ChannelId)

local wax = { shared = {} }

wax.shared.ExecutorSupport = Data.ExecutorSupport

for _, Service in pairs({
	"Players",
	"HttpService",
}) do
	wax.shared[Service] = cloneref(game:GetService(Service))
end

wax.shared.Connections = {}

wax.shared.Connect = function(Connection)
	table.insert(wax.shared.Connections, Connection)
	return Connection
end

wax.shared.Disconnect = function(Connection)
	Connection:Disconnect()

	local Index = table.find(wax.shared.Connections, Connection)
	if Index then
		table.remove(wax.shared.Connections, Index)
	end

	return true
end

wax.shared.LocalPlayer = wax.shared.Players.LocalPlayer
local ContendingPlayerScripts = cloneref(wax.shared.LocalPlayer:QueryDescendants("PlayerScripts")[1] or wax.shared.LocalPlayer)
if ContendingPlayerScripts:IsA("PlayerScripts") then
	wax.shared.PlayerScripts = ContendingPlayerScripts
else
	wax.shared.PlayerScripts = nil

	local ChildAddedConnection
	ChildAddedConnection = wax.shared.Connect(wax.shared.LocalPlayer.ChildAdded:Connect(function(Child)
		if Child:IsA("PlayerScripts") then
			wax.shared.PlayerScripts = cloneref(Child)
			wax.shared.Disconnect(ChildAddedConnection)
		end
	end))
end

wax.shared.ExecutorName = string.split(identifyexecutor(), " ")[1]

wax.shared.newcclosure = wax.shared.ExecutorName == "AWP"
		and function(f)
			local env = getfenv(f)
			local x = setmetatable({
				__F = f,
			}, {
				__index = env,
				__newindex = env,
			})

			local nf = function(...)
				return __F(...)
			end
			setfenv(nf, x) -- set func env (env of nf gets deoptimized)
			return newcclosure(nf)
		end
	or newcclosure

wax.shared.getrawmetatable = wax.shared.ExecutorSupport["getrawmetatable"].IsWorking
		and (getrawmetatable or debug.getmetatable)
	or function()
		return setmetatable({}, {
			__index = function()
				return function() end
			end,
		})
	end

wax.shared.restorefunction = function(Function: (...any) -> ...any, Silent: boolean?)
	local Original = wax.shared.Hooks[Function]

	if Silent and not Original then
		return
	end

	assert(Original, "Function not hooked")

	if restorefunction and isfunctionhooked(Function) then
		restorefunction(Function)
	else
		wax.shared.Hooking.HookFunction(Function, Original)
	end

	wax.shared.Hooks[Function] = nil
end

local Hooking = {}

wax.shared.AlternativeEnabled = Data.UseAlternativeHooks

Hooking.HookFunction = function(Original, Replacement)
	if wax.shared.ExecutorSupport["oth"].IsWorking and iscclosure(Original) and islclosure(Replacement) then
		return oth.hook(Original, Replacement)
	end

	if islclosure(Replacement) then
		Replacement = wax.shared.newcclosure(Replacement)
	end

	if not wax.shared.ExecutorSupport["hookfunction"].IsWorking then
		return Original
	end

	return hookfunction(Original, Replacement)
end

Hooking.HookMetaMethod = function(object, method, hook)
	local Metatable = wax.shared.getrawmetatable(object)
	local originalMethod = rawget(Metatable, method)

	if wax.shared.ExecutorSupport["oth"].IsWorking then
		return oth.hook(originalMethod, hook)
	end

	if islclosure(hook) then
		hook = wax.shared.newcclosure(hook)
	end

	if
		Data.UseAlternativeHooks
		or (
			not wax.shared.ExecutorSupport["hookmetamethod"].IsWorking
			and wax.shared.ExecutorSupport["getrawmetatable"].IsWorking
		)
	then
		setreadonly(Metatable, false)
		rawset(Metatable, method, hook)
		setreadonly(Metatable, true)

		return originalMethod
	end

	if not wax.shared.ExecutorSupport["hookmetamethod"].IsWorking then
		if method == "__index" then
			local _, Metamethod = xpcall(function()
				return object[tostring(math.random())]
			end, function(err)
				return debug.info(2, "f")
			end)

			return Metamethod
		elseif method == "__newindex" then
			local _, Metamethod = xpcall(function()
				object[tostring(math.random())] = true
			end, function(err)
				return debug.info(2, "f")
			end)

			return Metamethod
		elseif method == "__namecall" then
			local _, Metamethod = xpcall(function()
				object:Mustard()
			end, function(err)
				return debug.info(2, "f")
			end)

			return Metamethod
		end

		return nil
	end

	return hookmetamethod(object, method, hook)
end

wax.shared.Hooking = Hooking

wax.shared.Hooks = {}
wax.shared.Settings = {
	IgnorePlayerModule = { Value = Data.IgnorePlayerModule },
	LogBlockedRemotes = { Value = Data.LogBlockedRemotes },
	IgnoredRemotesDropdown = { Value = Data.IgnoredRemotesDropdown },
}

-- the hooks ask the save file for settings; in here those are the ones the main script sent
wax.shared.SaveManager = {
	GetState = function(_, Idx, Default)
		local Setting = wax.shared.Settings[Idx]
		if Setting and Setting.Value ~= nil then
			return Setting.Value
		end
		return Default
	end,
}

wax.shared.IsPlayerModule = function(Origin: LocalScript | ModuleScript, Instance: Instance): boolean
	if Instance and Instance.ClassName ~= "BindableEvent" then
		return false
	end

	if not Origin or typeof(Origin) ~= "Instance" or not Origin.IsA(Origin, "LuaSourceContainer") then
		return false
	end

	local PlayerModule = Origin and Origin.FindFirstAncestor(Origin, "PlayerModule") or nil
	if not PlayerModule then
		return false
	end

	if PlayerModule.Parent == nil then
		return true
	end

	if wax.shared.PlayerScripts then
		return compareinstances(PlayerModule.Parent, wax.shared.PlayerScripts)
	end

	return false
end
wax.shared.ShouldIgnore = function(Instance, Origin)
	return wax.shared.Settings.IgnoredRemotesDropdown.Value[Instance.ClassName] == true
		or (wax.shared.Settings.IgnorePlayerModule.Value and wax.shared.IsPlayerModule(Origin, Instance))
end

local OnUnload

local RelayConnection
RelayConnection = RelayChannel.Event:Connect(function(Type, ...)
	if Type == "Unload" then
		RelayConnection:Disconnect()
		wax.shared.Unloaded = true
		for _, Connection in table.clone(wax.shared.Connections) do
			wax.shared.Disconnect(Connection)
		end

		if OnUnload then
			OnUnload()
		end
	elseif Type == "MainBlock" then
		local Instance, EventType = ...
		-- made here if this actor hasn't used the remote yet, so that its first call is blocked too
		local Log = wax.shared.Logs[EventType][Instance] or wax.shared.NewLog(Instance, EventType)
		Log:Block()
	elseif Type == "MainIgnore" then
		local Instance, EventType = ...
		local Log = wax.shared.Logs[EventType][Instance] or wax.shared.NewLog(Instance, EventType)
		Log:Ignore()
	elseif Type == "MainSettingsSync" then
		local Setting, Value = ...
		if wax.shared.Settings[Setting] then
			wax.shared.Settings[Setting].Value = Value
		end
	end
end)

wax.shared.Unloaded = false
wax.shared.Communicator = RelayChannel

wax.shared.Log = {}
do
	local Log = wax.shared.Log
	Log.__index = Log

	function Log.new(Instance, Type, Method, Index, CallingScript)
		local NewLog = setmetatable({
			Instance = Instance,
			Type = Type,
			Method = Method,
			Index = Index,
			Calls = {},
			Ignored = false,
			Blocked = false,
		}, Log)

		return NewLog
	end

	local FunctionToMetatadata

	local GenerateUUID = wax.shared.HttpService.GenerateGUID
	local function GenerateId()
		return GenerateUUID(wax.shared.HttpService, false)
	end

	local function CreateTraversalState(Refs)
		return {
			CyclicRefs = Refs or {},
			TableIds = setmetatable({}, { __mode = "k" }),
			Functions = setmetatable({}, { __mode = "k" }),
		}
	end

	local function FixTable(Table, State)
		if not Table then
			return nil
		end

		if not State or not State.CyclicRefs then
			State = CreateTraversalState(State)
		end

		local CyclicRefs = State.CyclicRefs
		local TableId = State.TableIds[Table]
		if not TableId then
			TableId = GenerateId()
			State.TableIds[Table] = TableId
		end

		local OutputTable = {}
		CyclicRefs[TableId] = OutputTable

		local ContainsCyclicRef = false

		for Key, Value in Table do
			if type(Value) == "table" then
				local ExistingId = State.TableIds[Value]
				if ExistingId then
					ContainsCyclicRef = true

					OutputTable[Key] = {
						__CyclicRef = true,
						__Id = ExistingId,
					}
					continue
				end

				if getmetatable(Value) then
					OutputTable[Key] =
						"Cobalt: Impossible to bridge table with metatable from actor Environment to main Environment"
					continue
				end

				local Result, _, ContainsCyclic = FixTable(Value, State)
				if not Result then
					continue
				end

				OutputTable[Key] = Result
				ContainsCyclicRef = ContainsCyclicRef or ContainsCyclic
			elseif type(Value) == "function" then
				OutputTable[Key] = FunctionToMetatadata(Value, State)
			else
				OutputTable[Key] = Value
			end
		end

		return OutputTable, CyclicRefs, ContainsCyclicRef
	end

	FunctionToMetatadata = function(Function, State)
		if not Function then
			return nil
		end

		if not State or not State.CyclicRefs then
			State = CreateTraversalState()
		end

		local Metadata = {
			Address = tostring(Function),
			Name = debug.info(Function, "n"),
			Source = debug.info(Function, "s"),
			IsC = iscclosure(Function),
		}

		if State.Functions[Function] then
			Metadata["Recursive"] = true
			Metadata["Validation"] = Data.Token
			Metadata["__Function"] = true

			return Metadata
		end

		State.Functions[Function] = true

		if not iscclosure(Function) then
			Metadata["Upvalues"] = FixTable(debug.getupvalues(Function), State)
			Metadata["Constants"] = FixTable(debug.getconstants(Function), State)
			Metadata["Protos"] = FixTable(debug.getprotos(Function), State)
			
			if getfunctionhash then
				Metadata["FunctionHash"] = getfunctionhash(Function)
			end
		end

		-- to validate that this function was generated by FunctionToMetatadata
		Metadata["Validation"] = Data.Token
		Metadata["__Function"] = true

		return Metadata
	end

	local function DeepClone(orig, copies)
		copies = copies or {}
		if typeof(orig) == "Instance" then
			return cloneref(orig)
		elseif typeof(orig) == "userdata" then
			if getmetatable(orig) then
				return newproxy(true)
			else
				return newproxy()
			end
		elseif typeof(orig) == "function" then
			if clonefunction then
				return clonefunction(orig)
			end

			return orig
		elseif type(orig) ~= "table" then
			return orig
		elseif copies[orig] then
			return copies[orig]
		end

		local copy = {}
		copies[orig] = copy
		for k, v in next, orig do
			copy[DeepClone(k, copies)] = DeepClone(v, copies)
		end
		return copy
	end

	local ClassesConnectionsToggle = {
		RemoteEvent = "OnClientEvent",
		UnreliableRemoteEvent = "OnClientEvent",
		BindableEvent = "Event",
	}

	function Log:SetConnectionsEnabled(enabled: boolean)
		if not self.Instance or not ClassesConnectionsToggle[self.Instance.ClassName] then
			return
		end

		local ConnectionName = ClassesConnectionsToggle[self.Instance.ClassName]
		if self.Type ~= "Incoming" or not ConnectionName then
			return
		end

		local LoggingFunctions = wax.shared.IncomingLogConnectionFunctions
		for _, Connection in getconnections(self.Instance[ConnectionName]) do
			if LoggingFunctions and LoggingFunctions[Connection.Function] then
				continue
			end

			if enabled then
				Connection:Enable()
			else
				Connection:Disable()
			end
		end
	end

	function Log:Call(RawInfo)
		if self.Instance == wax.shared.Communicator then
			return
		end

		RawInfo["Actor"] = CurrentActor
		local Info = DeepClone(RawInfo)

		--// Fix Arguments \\--
		local OldArguments = Info.Arguments
		Info.Arguments = {
			Data = OldArguments,
			n = OldArguments.n or rawlen(OldArguments),
		}

		if Info.OriginalInvokeArgs then
			local OldOriginalInvokeArgs = Info.OriginalInvokeArgs
			Info.OriginalInvokeArgs = {
				Data = OldOriginalInvokeArgs,
				n = OldOriginalInvokeArgs.n or rawlen(OldOriginalInvokeArgs),
			}
		end

		-- if the channel can't be reached from here the call is missing from the log, but still goes through
		pcall(function()
			wax.shared.Communicator.Fire(wax.shared.Communicator, "ActorCall", self.Instance, self.Type, FixTable(Info))
		end)
	end

	function Log:Ignore()
		self.Ignored = not self.Ignored
	end

	function Log:Block()
		self.Blocked = not self.Blocked
		self:SetConnectionsEnabled(not self.Blocked)
	end
end

wax.shared.Logs = {
	Outgoing = {},
	Incoming = {},
}

wax.shared.NewLog = function(Instance, Type, Method, CallingScript)
	local NewLog = wax.shared.Log.new(Instance, Type, Method, 0, CallingScript)
	wax.shared.Logs[Type][Instance] = NewLog
	return NewLog
end
]=]

SRC.ActorUnload = [=[
local getrawmetatable = getrawmetatable or debug.getmetatable

wax.shared.Communicator.Event:Connect(function(Type, ...)
	if Type ~= "Unload" then
		return
	end

	local gameMetatable = getrawmetatable(game)

	if wax.shared.ExecutorSupport["oth"].IsWorking then
		pcall(oth.unhook, gameMetatable.__namecall)
		pcall(oth.unhook, gameMetatable.__newindex)
	else
		if wax.shared.ExecutorSupport["restorefunction"].IsWorking and not wax.shared.AlternativeEnabled then
			pcall(restorefunction, gameMetatable.__namecall)
			pcall(restorefunction, gameMetatable.__newindex)
		else
			wax.shared.Hooking.HookMetaMethod(game, "__namecall", wax.shared.NamecallHook)
			wax.shared.Hooking.HookMetaMethod(game, "__newindex", wax.shared.NewIndexHook)
		end
	end

	for Function, Original in pairs(wax.shared.Hooks) do
		if wax.shared.ExecutorSupport["oth"].IsWorking then
			task.spawn(pcall, oth.unhook, Function)
		elseif wax.shared.ExecutorSupport["restorefunction"].IsWorking then
			task.spawn(pcall, wax.shared.restorefunction, Function)
		else
			pcall(wax.shared.Hooking.HookFunction, Function, Original)
		end
	end

	task.defer(function()
		getgenv().CobaltInitialized = false
	end)
end)
]=]

MODULES.Actors = function()
local LuaEncode = need("LuaEncode")
local CodeGen = need("Generator")

-- Main Thread Hooks: the same code as in the actors
for _, Hook in { "Outgoing", "Incoming" } do
	task.spawn(function()
		local Run, Problem = loadstring("local wax = ...\n" .. SRC[Hook], "=cobalt/" .. Hook)
		if not Run then
			error(Problem, 0)
		end
		Run(wax)
	end)
end

getgenv().CobaltInitialized = true

-- Actors use a different lua vm
-- This means that our main thread metatable hooks dont apply in the actor's vm
-- So we need to set up the hooks again in the actor lua vm in order to log everything
wax.shared.ActorsEnabled = (
	wax.shared.ExecutorSupport["run_on_actor"].IsWorking
	and wax.shared.ExecutorSupport["getactors"].IsWorking
	and wax.shared.ExecutorSupport["create_comm_channel"].IsWorking
)

if wax.shared.ActorsEnabled then
	local ActorEnvironmentCode = SRC.ActorEnvironment

	local CommunicationChannelID, Channel = create_comm_channel()
	wax.shared.ActorCommunicator = Channel

	local AlternativeEnabled = wax.shared.SaveManager:GetState("UseAlternativeHooks", false)

	local IgnorePlayerModule = wax.shared.SaveManager:GetState("IgnorePlayerModule", true)
	local LogBlockedRemotes = wax.shared.SaveManager:GetState("LogBlockedRemotes", false)
	local IngoredRemotesDropdown = wax.shared.SaveManager:GetState("IgnoredRemotesDropdown", {
		["BindableEvent"] = true,
		["BindableFunction"] = true,
	})

	local ActorData = LuaEncode({
		Token = wax.shared.CobaltVerificationToken,

		IgnorePlayerModule = IgnorePlayerModule,
		LogBlockedRemotes = LogBlockedRemotes,
		IgnoredRemotesDropdown = IngoredRemotesDropdown,
		UseAlternativeHooks = AlternativeEnabled,

		ExecutorSupport = wax.shared.ExecutorSupport,
	})

	ActorEnvironmentCode = ActorEnvironmentCode:gsub("COBALT_ACTOR_DATA", function()
		return ActorData
	end)

	-- Actor Logs Sync Layer
	local function ReconstructTable(Info, CyclicRefs)
		local Reconstructed = {}

		for Key, Value in Info do
			if type(Value) == "table" then
				if Value["__Function"] and Value["Validation"] == wax.shared.CobaltVerificationToken then
					local FunctionData = table.clone(Value)
					FunctionData["__Function"] = nil
					FunctionData["Validation"] = nil

					Reconstructed[Key] = FunctionData
					continue
				end

				-- Check for Cobalt Created Object
				if not Value["__CyclicRef"] then
					Reconstructed[Key] = ReconstructTable(Value, CyclicRefs)
					continue
				end

				local CyclicId = Value["__Id"]

				if not CyclicRefs[CyclicId] then
					warn("CyclicRef not found: " .. CyclicId)
					continue
				end

				Reconstructed[Key] = CyclicRefs[CyclicId]
				continue
			end

			Reconstructed[Key] = Value
		end

		return Reconstructed
	end

	local function ReconstructPacked(Packed)
		if not Packed or not Packed.Data then
			return Packed
		end

		local PackedN, PackedData = Packed.n, Packed.Data
		PackedData.n = PackedN
		return PackedData
	end

	wax.shared.Connect(Channel.Event:Connect(function(EventType, ...)
		local ShouldLogActors = wax.shared.SaveManager:GetState("LogActors", true)

		if not ShouldLogActors then
			return
		end

		if EventType ~= "ActorCall" then
			return
		end

		local Instance, Type, RawInfo, CyclicRefs = ...
		if Instance == Channel or Instance == wax.shared.Communicator then
			return
		end

		local Method = wax.shared.FunctionForClasses[Type][Instance.ClassName]
		local Log = wax.shared.Logs[Type][Instance]

		if not Log then
			Log = wax.shared.NewLog(Instance, Type, Method, RawInfo.Origin)
		end

		if Log.Blocked then
			if not wax.shared.SaveManager:GetState("LogBlockedRemotes", false) then
				return
			end

			local ReconstructedInfo = ReconstructTable(RawInfo, CyclicRefs)
			ReconstructedInfo.Blocked = true

			--// Reconstruct Packed Arguments (BindableEvents omit ["n"] for unknown reason) \\--
			ReconstructedInfo.Arguments = ReconstructPacked(ReconstructedInfo.Arguments)
			ReconstructedInfo.OriginalInvokeArgs = ReconstructPacked(ReconstructedInfo.OriginalInvokeArgs)

			Log:Call(ReconstructedInfo)
		elseif not Log.Ignored then
			local ReconstructedInfo = ReconstructTable(RawInfo, CyclicRefs)

			--// Reconstruct Packed Arguments (BindableEvents omit ["n"] for unknown reason) \\--
			ReconstructedInfo.Arguments = ReconstructPacked(ReconstructedInfo.Arguments)
			ReconstructedInfo.OriginalInvokeArgs = ReconstructPacked(ReconstructedInfo.OriginalInvokeArgs)

			Log:Call(ReconstructedInfo)
		end
	end))

	-- Actor Hooking Code Generation
	local CodeToRun = ActorEnvironmentCode

	for _, ActorHook in { "Incoming", "Outgoing" } do
		CodeToRun ..= table.concat({
			"task.spawn(function()",
			SRC[ActorHook],
			"end)",
		}, "\n") .. "\n\n"
	end

	CodeToRun ..= table.concat({
		"task.spawn(function()",
		SRC.ActorUnload,
		"end)",
	}, "\n")

	-- Actual Hooking Logic
	-- The hooking code wont run again if cobalt is already initialized in that Actor (to address deleted actors aka LuaStateProxy stuff)

	-- `HookActor` is to address Volcano returning non initialized actors inside their `getactors` function.
	-- God this code is so ass 🥹
	local function HookActor(TargetActor: Actor)
		local Hooked = false
		local Attempts = 0

		repeat
			Hooked, _ = pcall(run_on_actor,
				TargetActor,
				CodeToRun,
				CommunicationChannelID,
				TargetActor
			)

			Attempts += 1
			task.wait(0.25)
		until Hooked or Attempts > 10
	end

	for _, Category in {getactors(), getdeletedactors and getdeletedactors() or {} } do
		for _, TargetActor in Category do
			task.spawn(HookActor, TargetActor)
		end
	end

	local ActorHookConnection
	local function HandleInstance(Instance)
		if typeof(Instance) == "Instance" and not Instance:IsA("Actor") then
			return
		end

		HookActor(Instance)
	end

	if on_actor_state_created then
		ActorHookConnection = on_actor_state_created:Connect(HandleInstance)
	else
		ActorHookConnection = game.DescendantAdded:Connect(HandleInstance)
	end

	wax.shared.Connect(ActorHookConnection)
end

return {}
end

MODULES.Adonis = function()
local Adonis = {
	Name = "Adonis",
	Game = "*",
}

local AdonisAnticheatThreads = {}
function Adonis.Detect()
	if not getreg or not getgc or not isfunctionhooked then
		return false
	end

	local AdonisDetected = false

	for _, thread in getreg() do
		if typeof(thread) ~= "thread" then
			continue
		end

		local Source = debug.info(thread, 1, "s")
		if Source and (Source:match(".Core.Anti") or Source:match(".Plugins.Anti_Cheat")) then
			AdonisDetected = true
			table.insert(AdonisAnticheatThreads, thread)
		end
	end

	return AdonisDetected
end

function Adonis.Bypass()
	for _, thread in AdonisAnticheatThreads do
		pcall(coroutine.close, thread)
	end

	local AdonisTables = {}
	if filtergc then
		local ContendorAdonisTables = filtergc("table", {
			Keys = { "Detected", "RLocked" }
		}, false)

		for _, AdonisTable in ContendorAdonisTables do
			if typeof(rawget(AdonisTable, "Detected")) ~= "function" then continue end
			table.insert(AdonisTables, AdonisTable)
		end
	else
		for _, Table in getgc(true) do
			if typeof(Table) ~= "table" then
				continue
			end
	
			local IsAdonisOrigin = typeof(rawget(Table, "Detected")) == "function" and rawget(Table, "RLocked")
			if not IsAdonisOrigin then continue end

			table.insert(AdonisTables, Table)
		end
	end

	for _, Adonis in AdonisTables do
		for _, DetectionFunc in Adonis do
			-- Just in case they already loaded a custom anticheat bypass for adonis
			if typeof(DetectionFunc) ~= "function" or isfunctionhooked(DetectionFunc) then
				continue
			end

			wax.shared.Hooks[DetectionFunc] = wax.shared.Hooking.HookFunction(
				DetectionFunc,
				function(action, info, nocrash)
					coroutine.yield()
					return task.wait(9e9)
				end
			)
		end
	end

	return true
end

return Adonis
end

MODULES.Anticheats = function()
--[[
    Bypasses for popular roblox anticheats
]]

local AnticheatData = {
	Disabled = false,
	Name = "N/A",
}

local BypassEnabled = wax.shared.SaveManager:GetState("AnticheatBypass", false)
if not BypassEnabled then
	return AnticheatData
end

type Bypass = {
	Name: string,
	Game: string | number | { number } | { string },
	Detect: () -> boolean,
	Bypass: () -> boolean,
}

local GeneralPurposeBypasses: { Bypass } = {}
local DedicatedPlaceACBypass: Bypass = nil

for _, Anticheat in { "Adonis" } do
	local Data = need(Anticheat) :: Bypass

	local IsDedicatedACBypass = (
		if typeof(Data.Game) == "table"
			then (table.find(Data.Game, game.PlaceId) or table.find(Data.Game, tostring(game.PlaceId)))
			else (tostring(Data.Game) == tostring(game.PlaceId))
	)

	if IsDedicatedACBypass then
		DedicatedPlaceACBypass = Data
		break
	end

	if Data.Game ~= "*" then
		continue
	end

	table.insert(GeneralPurposeBypasses, Data)
end

if DedicatedPlaceACBypass and DedicatedPlaceACBypass.Detect() then
	DedicatedPlaceACBypass.Bypass()

	AnticheatData.Name = DedicatedPlaceACBypass.Name
	AnticheatData.Disabled = true
	return AnticheatData
end

for _, Data in GeneralPurposeBypasses do
	if not Data.Detect() then
		continue
	end

	if Data.Bypass() then
		AnticheatData.Name = Data.Name
		AnticheatData.Disabled = true
		break
	end
end

return AnticheatData
end

MODULES.Connect = function()
wax.shared.Connections = {}

wax.shared.Connect = function(Connection)
	table.insert(wax.shared.Connections, Connection)
	return Connection
end

wax.shared.Disconnect = function(Connection)
	Connection:Disconnect()

	local Index = table.find(wax.shared.Connections, Connection)
	if Index then
		table.remove(wax.shared.Connections, Index)
	end

	return true
end

return {}
end

MODULES.ExecutorSupport = function()
--[[

	Very lightweight checks for various executor functions and reports whether they are working or not.
	Some checks also verify that the function works as intended, not just that it exists.

]]

local ExecutorSupport = {
	FailedChecks = {
		Essential = {},
		NonEssential = {},
	},
}

local BrokenFeatures = {
	["Volcano"] = { "oth", "run_on_actor" },
	["Potassium"] = { "oth" } -- submit a pr to luau
}

local function CheckFFlagValue(Name: string, Value: any)
	local Success, Result = pcall(getfflag, Name)
	if not Success then
		return false
	end

	if typeof(Result) == "boolean" then
		return Result
	end

	if typeof(Result) == "string" then
		return Result == tostring(Value)
	end

	return false
end

local function test(name, Callback, CheckType, Essential)
	local TestFunction = not CheckType and Callback or function()
		assert(typeof(Callback) == "function", string.format("%s is not a function.", name))
		return "Passed nil check."
	end

	if Essential == nil then
		Essential = true
	end

	local Success, Result
	if BrokenFeatures[wax.shared.ExecutorName] and table.find(BrokenFeatures[wax.shared.ExecutorName], name) then
		Success = false
		Result = "This function/library is broken or can crash your game on this executor."
	else
		Success, Result = pcall(TestFunction)
	end

	ExecutorSupport[name] = {
		IsWorking = Success,
		Details = Result,
		Essential = Essential,
	}

	if not Success then
		if Essential then
			table.insert(ExecutorSupport.FailedChecks.Essential, name)
		else
			table.insert(ExecutorSupport.FailedChecks.NonEssential, name)
		end
	end
end

-- FFlag Library
test("getfflag", getfflag, true)
test("setfflag", setfflag, true)

-- Actor Library
test("getactors", getactors, true)
test("run_on_actor", run_on_actor, true)
test("create_comm_channel", create_comm_channel, true)

-- Closure Library
test("newcclosure", function()
	assert(typeof(newcclosure) == "function", "newcclosure is not a function")
	local CClosure = newcclosure(function()
		return true
	end)

	assert(typeof(CClosure) == "function", "newcclosure did not return a function")
	assert(CClosure() == true, "Failed to create a new closure")

	assert(debug.info(CClosure, "s") == "[C]", "newcclosure did not create a C closure")
end, true)

test("checkcaller", checkcaller, true)
test("getcallingscript", getcallingscript, true)

test("hookfunction", function()
	assert(typeof(hookfunction) == "function", "hookfunction is not a function")

	local function Original(a, b)
		return a + b
	end

	local ref = hookfunction(Original, function(a, b)
		return a * b
	end)

	assert(Original(2, 3) == 6, "Failed to hook a function and change the return value")
	assert(ref(2, 3) == 5, "Did not return the original function")
end)
test("isfunctionhooked", function()
	assert(typeof(isfunctionhooked) == "function", "isfunctionhooked is not a function")
	assert(typeof(hookfunction) == "function", "hookfunction is required for this test")

	local function Original(a, b)
		return a + b
	end

	assert(isfunctionhooked(Original) == false, "isfunctionhooked returned true for an unhooked function")

	hookfunction(Original, function(a, b)
		return a * b
	end)

	assert(isfunctionhooked(Original) == true, "isfunctionhooked returned false for a hooked function")
end)
test("restorefunction", function()
	assert(typeof(restorefunction) == "function", "restorefunction is not a function")
	assert(typeof(hookfunction) == "function", "hookfunction is required for this test")

	local function Original(a, b)
		return a + b
	end

	hookfunction(Original, function(a, b)
		return a * b
	end)

	assert(Original(2, 3) == 6, "Failed to hook a function and change the return value")

	restorefunction(Original)

	assert(Original(2, 3) == 5, "restorefunction did not restore the original function")
end)

test("setstackhidden", function()
	assert(typeof(setstackhidden) == "function", "setstackhidden is not a function")

	local StackCheck = {}

	local CallerFunctionSource = [[
		local StackCheck = ...
		local function CallerFunction()
			return StackCheck[1]()
		end
		return CallerFunction
	]]

	local CallerFunction = (loadstring(CallerFunctionSource, "=CallerFunction") :: (...any) -> ...any)(StackCheck)

	setstackhidden(CallerFunction, true)

	StackCheck[1] = function()
		return debug.info(2, "f") ~= CallerFunction
	end

	local IsHidden = CallerFunction()
	assert(IsHidden == true, "setstackhidden did not hide the function from the stack (debug.info)")

	StackCheck[1] = function()
		return not debug.traceback():find("CallerFunction")
	end

	IsHidden = CallerFunction()
	assert(IsHidden == true, "setstackhidden did not hide the function from the stack (debug.traceback)")

	local TestTable = { math.huge, 0 / 0, 123, 58913 } :: { any }
	setfenv(CallerFunction, TestTable)

	StackCheck[1] = function()
		return getfenv(2) ~= TestTable
	end

	IsHidden = CallerFunction()
	assert(IsHidden == true, "setstackhidden did not hide the function from the stack (getfenv)")

	StackCheck[1] = function()
		return not select(2, pcall(error, "", 3)):find("CallerFunction")
	end

	IsHidden = CallerFunction()
	assert(IsHidden == true, "setstackhidden did not hide the function from the stack (error with level traceback)")
end, false, false)

-- Oth Library
test("oth", function()
	assert(oth ~= nil, "oth library not found")

	assert(typeof(oth.hook) == "function", "oth.hook is not a function")
	assert(hookfunction ~= oth.hook, "oth.hook is an alias of hookfunction")

	assert(typeof(oth.unhook) == "function", "oth.unhook is not a function")
	assert(restorefunction ~= oth.unhook, "oth.unhook is an alias of restorefunction")

	assert(typeof(oth.is_hook_thread) == "function", "oth.is_hook_thread is not a function")
	assert(typeof(oth.get_original_thread) == "function", "oth.get_original_thread is not a function")

	local VIM = Instance.new("VirtualInputManager")
	local Origin = coroutine.running()

	local Working = nil

	local Old
	Old = oth.hook(VIM.SendGravityEvent, function(...)
		if Working == nil then
			Working = (Origin ~= coroutine.running() and oth.is_hook_thread() and oth.get_original_thread() == Origin)
			return
		end

		return Old(...)
	end)

	pcall(VIM.SendGravityEvent, VIM, 0, 0, 0)

	repeat
		task.wait()
	until Working ~= nil
	local Success, Error = pcall(oth.unhook, VIM.SendGravityEvent, Old)

	VIM:Destroy()

	assert(Working, "oth.hook is not running on a seperate thread")
	assert(Success, "oth.unhook failed: " .. tostring(Error))

	assert(typeof(getrawmetatable) == "function", "getrawmetatable is required to validate oth __namecall returns")
	assert(typeof(getnamecallmethod) == "function", "getnamecallmethod is required to validate oth __namecall returns")

	local function CheckInvokeResult(Result, Context)
		if Result.n ~= 4 then
			return false, `{Context}: returned {Result.n} values instead of 4`
		end
		if Result[1] ~= "expected" then
			return false, `{Context}: did not preserve the first return value`
		end
		if Result[2] ~= 123 then
			return false, `{Context}: did not preserve the second return value`
		end
		if Result[3] ~= nil then
			return false, `{Context}: did not preserve the nil return value`
		end
		if Result[4] ~= "tail" then
			return false, `{Context}: did not preserve the tail return value`
		end

		return true
	end

	local Bindable = Instance.new("BindableFunction")
	Bindable.OnInvoke = function() return "expected", 123, nil, "tail" end

	local SuccededInsideHook, InsideError = false, nil

	local OldNamecall
	OldNamecall = oth.hook(getrawmetatable(game).__namecall, function(...)
		local self = ...
		local Method = getnamecallmethod()

		if self == Bindable and Method == "Invoke" then
			pcall(function() end)
			
			local Result = table.pack(OldNamecall(...))

			SuccededInsideHook, InsideError = CheckInvokeResult(
				Result,
				"Result corruption in __namecall oth hook"
			)

			return table.unpack(Result, 1, Result.n)
		end

		return OldNamecall(...)
	end)

	local Result = table.pack(Bindable:Invoke())
	pcall(oth.unhook, getrawmetatable(game).__namecall)
	Bindable:Destroy()

	assert(SuccededInsideHook, InsideError)
	assert(CheckInvokeResult(
		Result,
		"Result corruption post oth hook and pcall"
	))
end, false, false)

-- Metamethod
test("hookmetamethod", function()
	assert(typeof(hookmetamethod) == "function", "hookmetamethod is not a function")

	local object = setmetatable({}, {
		__index = newcclosure(function()
			return false
		end),
		__metatable = "Locked!",
	})

	local ref = hookmetamethod(object, "__index", function()
		return true
	end)

	assert(object.test == true, "Failed to hook a metamethod and change the return value")
	assert(ref() == false, "Did not return the original function")
end)
test("getnamecallmethod", function()
	assert(typeof(getnamecallmethod) == "function", "getnamecallmethod is not a function")

	pcall(function()
		game:TEST_NAMECALL_METHOD()
	end)

	assert(getnamecallmethod() == "TEST_NAMECALL_METHOD", "getnamecallmethod did not return the real namecall method")
end)
test("getrawmetatable", function()
	assert(typeof(getrawmetatable) == "function", "getrawmetatable is not a function")

	local BaseLockedMetatable = {
		__index = function()
			return false
		end,
		__metatable = "Locked!",
	}

	local TestMetatable = setmetatable({}, BaseLockedMetatable)

	local FetchedMetatable = getrawmetatable(TestMetatable)
	assert(typeof(FetchedMetatable) == "table", "getrawmetatable did not return a table")

	assert(FetchedMetatable.__index() == false, "getrawmetatable did not return the correct metatable [__index()]")
	assert(
		FetchedMetatable.__metatable == "Locked!",
		"getrawmetatable did not return the correct metatable [locked mt check]"
	)

	assert(
		FetchedMetatable == BaseLockedMetatable,
		"getrawmetatable did not return the correct metatable [mt eq check]"
	)
end)

-- Instance Library
test("getcallbackvalue", function()
	assert(typeof(getcallbackvalue) == "function", "getcallbackvalue is not a function")

	local bindable = Instance.new("BindableFunction")
	local InvokeRan = false
	local InvokeFunction = function(value)
		InvokeRan = true
		return value * 2
	end
	bindable.OnInvoke = InvokeFunction

	local FetchedInvoke = getcallbackvalue(bindable, "OnInvoke")
	bindable:Destroy()

	assert(typeof(FetchedInvoke) == "function", "getcallbackvalue did not return a function")

	assert(FetchedInvoke(5) == 10, "getcallbackvalue's function return did not match expected value")
	assert(InvokeRan, "getcallbackvalue's function did not run")
end)
test("getnilinstances", function()
	assert(typeof(getnilinstances) == "function", "getnilinstances is not a function")

	local NilInstances = getnilinstances()
	assert(typeof(NilInstances) == "table", "getnilinstances did not return a table")
end)
test("getconnections", function()
	assert(typeof(getconnections) == "function", "getconnections is not a function")

	local Event = Instance.new("BindableEvent")
	local ConnectionFunction = function() end
	local OnceFunction = function() end

	Event.Event:Connect(ConnectionFunction)
	Event.Event:Once(OnceFunction)
	task.spawn(function()
		Event.Event:Wait()
	end)

	local Connections = getconnections(Event.Event)

	assert(typeof(Connections) == "table", "getconnections did not return a table")
	assert(#Connections == 3, "getconnections did not return the correct number of connections")

	local FoundFunctions = {}
	for _, Connection in Connections do
		local _, ConnFunc = pcall(function()
			return Connection.Function
		end)

		if typeof(ConnFunc) == "function" then
			table.insert(FoundFunctions, ConnFunc)
		end
	end

	assert(
		table.find(FoundFunctions, ConnectionFunction) ~= nil,
		"getconnections did not return the correct connection [:Connect()]"
	)
	assert(
		table.find(FoundFunctions, OnceFunction) ~= nil,
		"getconnections did not return the correct connection [:Once()]"
	)

	Event:Destroy()
end)
test("firesignal", function()
	assert(typeof(firesignal) == "function", "firesignal is not a function")

	local event = Instance.new("BindableEvent")
	local fired = false

	event.Event:Once(function(value)
		fired = value
	end)

	firesignal(event.Event, true)
	task.wait(0.1)
	event:Destroy()

	assert(fired, "Failed to fire a BindableEvent")
end)
test("cloneref", function()
	assert(typeof(cloneref) == "function", "cloneref is not a function")

	local ref = cloneref(game)
	assert(ref ~= game, "cloneref did not create a ref to instance")
	assert(typeof(ref) == "Instance", "cloneref did not return an instance")
end)
test("compareinstances", function()
	assert(typeof(compareinstances) == "function", "compareinstances is not a function")
	assert(typeof(cloneref) == "function", "cloneref is required for this test")

	assert(compareinstances(game, cloneref(game)) == true, "compareinstances did not return true for the same instance")
	assert(compareinstances(game, workspace) == false, "compareinstances did not return false for different instances")
end)

if CheckFFlagValue("DebugRunParallelLuaOnMainThread", false) and not ExecutorSupport["run_on_actor"].IsWorking then
	task.spawn(function()
		if not game:IsLoaded() then
			game.Loaded:Wait()
		end

		local GameUsesActors = false

		local CategoryToSearch = { game:QueryDescendants("Actor") }
		if ExecutorSupport["getnilinstances"].IsWorking then
			table.insert(CategoryToSearch, getnilinstances())
		end

		for _, Category in CategoryToSearch do
			if GameUsesActors then
				break
			end

			for _, Instance in Category do
				if not Instance:IsA("Actor") then
					continue
				end

				GameUsesActors = true
				break
			end
		end

		if not GameUsesActors then
			return
		end

		local bindable = Instance.new("BindableFunction")

		function bindable.OnInvoke(response)
			if response == "Enable Fix" then
				setfflag("DebugRunParallelLuaOnMainThread", "true")
				wax.shared.StarterGui:SetCore("SendNotification", {
					Title = "404",
					Text = "Please rejoin for the fix to take effect!",
					Duration = math.huge,
				})
			end

			bindable:Destroy()
		end

		wax.shared.StarterGui:SetCore("SendNotification", {
			Title = "404",
			Text = "This game may use remotes in a way that your executor can't intercept. You can enable the fix and rejoin to detect them.",
			Duration = math.huge,
			Callback = bindable,
			Button1 = "Enable Fix",
			Button2 = "Dismiss",
		})
	end)
end

return ExecutorSupport
end

MODULES.FileHelper = function()
local FileHelper = {}
FileHelper.__index = FileHelper

function FileHelper.new(basePath: string)
    local self = setmetatable({
        BasePath = FileHelper.NormalizePath(basePath),
    }, FileHelper)

    self:EnsureDirectory()
    return self
end

function FileHelper:EnsureDirectory()
    local paths = {}
    local parts = self.BasePath:split("/")

    for idx = 1, #parts do
        paths[#paths + 1] = table.concat(parts, "/", 1, idx)
    end

    for i = 1, #paths do
        local str = paths[i]
        if isfolder(str) then continue end
        makefolder(str)
    end
end

function FileHelper:GetPath(relativePath: string)
    local normalizedPath = self.NormalizePath(relativePath or "")
    
    if self.BasePath:sub(-1) == "/" then
        return self.BasePath .. normalizedPath
    end
    
    if normalizedPath == "" then
        return self.BasePath
    end
    
    return self.BasePath .. "/" .. normalizedPath
end

function FileHelper.NormalizePath(path: string)
    if type(path) ~= "string" then return "" end
    return path:gsub("\\", "/")
end

function FileHelper:GetRelativePath(path: string)
    path = self.NormalizePath(path)
    local basePath = self.NormalizePath(self.BasePath)
    if basePath:sub(-1) ~= "/" then
        basePath = basePath .. "/"
    end
    
    local Start, End = string.find(path, basePath, 1, true)
    if Start then
        return string.sub(path, End + 1)
    end
    
    return path
end

function FileHelper:EnsureFile(relativePath: string, default: string)
    relativePath = self.NormalizePath(relativePath or "")
    
    if not isfile(self:GetPath(relativePath)) then
        writefile(self:GetPath(relativePath), default)
    end
end

function FileHelper:ReadFile(relativePath: string)
    relativePath = self.NormalizePath(relativePath or "")
    return readfile(self:GetPath(relativePath))
end

function FileHelper:ReadRawFile(path: string)
    return readfile(path)
end

function FileHelper:WriteFile(relativePath: string, data: string)
    relativePath = self.NormalizePath(relativePath or "")
    
    writefile(self:GetPath(relativePath), data)
end

function FileHelper:DeleteFile(relativePath: string)
    relativePath = self.NormalizePath(relativePath or "")
    
    if isfile(self:GetPath(relativePath)) then
        delfile(self:GetPath(relativePath))
    end
end

function FileHelper:DeleteDirectory(relativePath: string)
    relativePath = self.NormalizePath(relativePath or "")
    
    if isfolder(self:GetPath(relativePath)) then
        delfolder(self:GetPath(relativePath))
    end
end

function FileHelper:ListFiles(relativePath: string?)
    relativePath = self.NormalizePath(relativePath or "")
    
    local files = {}
    for _, file in listfiles(self:GetPath(relativePath)) do
        table.insert(files, self:GetRelativePath(file))
    end

    return files
end

function FileHelper:GetFileName(relativePath: string)
    relativePath = self.NormalizePath(relativePath or "")
    
    return relativePath:match("[^/]+$")
end

function FileHelper:ListFileNames(relativePath: string?)
    relativePath = self.NormalizePath(relativePath or "")
    
    local names = {}
    for _, file in self:ListFiles(relativePath) do
        table.insert(names, self:GetFileName(file))
    end

    return names
end

return FileHelper
end

MODULES.FileLog = function()
-- Logger
-- ActualMasterOogway
-- December 8, 2024

--[=[
    A simple logging utility that writes messages to a file. Supports different log levels
    and can be configured to overwrite or append to the log file.

    Log Format:  2024-12-04T15:28:31.131Z,0.131060,MyThread,Warning [FLog::RobloxStarter] Roblox stage ReadyForFlagFetch completed
                 <timestamp>,<elapsed_time>,<thread_id>,<level> <message>
]=]

local Logger = {}
Logger.__index = Logger

Logger.LOG_LEVELS = {
	ERROR = 1,
	WARNING = 2,
	INFO = 3,
	DEBUG = 4,
}

local LOG_LEVEL_STRINGS = {
	[Logger.LOG_LEVELS.ERROR] = "ERROR",
	[Logger.LOG_LEVELS.WARNING] = "WARNING",
	[Logger.LOG_LEVELS.INFO] = "INFO",
	[Logger.LOG_LEVELS.DEBUG] = "DEBUG",
}

local startTime = tick()

local function createDirectoryRecursive(path)
	local currentPath = ""
	for part in path:gmatch("[^\\/]+") do
		currentPath = currentPath .. part
		if not isfolder(currentPath) then
			makefolder(currentPath)
		end
		currentPath = currentPath .. "/"
	end
end

--[=[
    Generates a unique file name for the log file. The file name is based on the current
    job ID, ensuring it is unique per server instance but consistent across multiple
    executions within the same server.

    @return string A unique file name for the log file.
]=]
function Logger:GenerateFileName()
	local JobIdNumber = game.JobId:gsub("%D", "")
	local timestamp = os.date("!%Y%m%d%H%M%S")

	return `{self.logFileDirectory}/{JobIdNumber * 1.7 // 1.8}_{timestamp}.log`
end

--[=[
    Creates a new Logger instance.

    @param logFilePath string The path to the log file.
    @param logLevel number The minimum log level to write to the file. Defaults to INFO.
    @param overwrite boolean Whether to overwrite the log file or append to it. Defaults to false (append).
    @return Logger A new Logger instance.
]=]
function Logger.new(logFilePath: string, logLevel: number?, overwrite: boolean?)
	local self = setmetatable({}, Logger)
	self.logFilePath = logFilePath
	self.logFileDirectory = logFilePath:match("(.+)/")
	self.logLevel = logLevel or Logger.LOG_LEVELS.INFO
	self.overwrite = overwrite or false

	local folderPath, fileName = logFilePath:match("(.*[\\/])(.*)")

	if folderPath and not isfolder(folderPath) then
		createDirectoryRecursive(folderPath)
	end

	if self.overwrite then
		local success, err = pcall(writefile, self.logFilePath, "")
		if not success then
			warn(debug.traceback(`Failed to clear log file: {self.logFilePath} - {err}`, 2))
		end
	end

	self:Info("Logger", "Logger initialized")

	return self
end

--[=[
    Logs a message to the file.

    @param level number The log level of the message.
    @param threadId string The ID of the thread or source of the log message.
    @param message string The message to log.
]=]
function Logger:Log(level: number, threadId: string, message: string)
	if level <= self.logLevel then
		local levelStr = LOG_LEVEL_STRINGS[level]

		local timestamp = `{os.date("!%Y-%m-%dT%H:%M:%S")}{("%.3f"):format(tick() % 1)}Z`
		local elapsedTime = ("%.6f"):format(tick() - startTime)

		local logMessage = `{timestamp},{elapsedTime},{threadId},{levelStr} {message}\n`

		local success, err = pcall(appendfile, self.logFilePath, logMessage)
		if not success then
			warn(debug.traceback(`Failed to write to log file: {self.logFilePath} - {err}`, 2))
		end
	end
end

--[=[
    Logs a debug message.

    @param threadId string The ID of the thread or source of the log message.
    @param message string The message to log.
]=]
function Logger:Debug(threadId: string, message: string)
	self:Log(Logger.LOG_LEVELS.DEBUG, threadId, message)
end

--[=[
    Logs an info message.

    @param threadId string The ID of the thread or source of the log message.
    @param message string The message to log.
]=]
function Logger:Info(threadId: string, message: string)
	self:Log(Logger.LOG_LEVELS.INFO, threadId, message)
end

--[=[
    Logs a warning message.

    @param threadId string The ID of the thread or source of the log message.
    @param message string The message to log.
]=]
function Logger:Warning(threadId: string, message: string)
	self:Log(Logger.LOG_LEVELS.WARNING, threadId, message)
end

--[=[
    Logs an error message.

    @param threadId string The ID of the thread or source of the log message.
    @param message string The message to log.
]=]
function Logger:Error(threadId: string, message: string)
	self:Log(Logger.LOG_LEVELS.ERROR, threadId, message)
end

return Logger
end

MODULES.Generator = function()
local CodeGen = {
	CleanTable = { ['"'] = '\\"', ["\\"] = "\\\\" },
	IndentTemplate = string.rep(" ", 4),
}

export type SupportedRemoteTypes = RemoteEvent | RemoteFunction | BindableEvent | BindableFunction | UnreliableRemoteEvent
export type CallInfo = {
	Arguments: { [number]: any, n: number },
	CreationTime: number,
	Origin: BaseScript?,
	Function: (
		...any
	) -> any | {
		Address: string,
		Name: string,
		Source: string?,
		IsC: boolean,
		Constants: { any }?,
		Upvalues: { any }?,
		Protos: { any }?,
		FunctionHash: string?,
	},
	Line: number?,
	Source: string?,
	Instance: SupportedRemoteTypes,
	Order: number,
	Type: "Incoming" | "Outgoing",
	OriginalInvokeArgs: { [number]: any, n: number }?,
	IsCallbackReturn: boolean?,
	IsExecutor: boolean?,
	Path: string?,
	Actor: Actor?,
}

-- which method carries a call, by direction and class
wax.shared.FunctionForClasses = {
	Incoming = {
		RemoteEvent = "OnClientEvent",
		RemoteFunction = "OnClientInvoke",
		UnreliableRemoteEvent = "OnClientEvent",
		BindableEvent = "Event",
		BindableFunction = "OnInvoke",
	},

	Outgoing = {
		RemoteEvent = "FireServer",
		RemoteFunction = "InvokeServer",
		UnreliableRemoteEvent = "FireServer",
		BindableEvent = "Fire",
		BindableFunction = "Invoke",
	},
}

local GetNilCode = [[local function GetNil(Name, DebugId)
	for _, Object in getnilinstances() do
		if Object.Name == Name and Object:GetDebugId() == DebugId then
			return Object
		end
	end
end]]

local GetEventReferenceCode = [[local function GetEventReference(options)
	local Hash, Index, ExcludeExecutor, Path = options.Hash, options.Index, options.ExcludeExecutor, options.Path
	local Retrieved = nil

	if filtergc then
		Retrieved = filtergc("function", {
			Hash = Hash,
			IgnoreExecutor = ExcludeExecutor
		}, true)
	else
		for _, Func in getgc() do
			if typeof(Func) ~= "function" then
				continue
			end

			if ExcludeExecutor and isexecutorclosure(Func) then
				continue
			end
			
			if getfunctionhash(Func) == Hash then
				Retrieved = Func
				break
			end
		end
	end

	assert(Retrieved, "Could not find function with hash " .. tostring(Hash))
	local Value = debug.getupvalue(Retrieved, Index)

	if Path then
		for _, Key in next, Path do
			Value = Value[Key]
		end
	end

	return Value
end]]

--// Pasted from Dex (maximum detection)
for i = 0, 31 do
	CodeGen.CleanTable[string.char(i)] = "\\" .. string.format("%03d", i)
end
for i = 127, 255 do
	CodeGen.CleanTable[string.char(i)] = "\\" .. string.format("%03d", i)
end

function CodeGen.FormatLuaString(str)
	return string.gsub(str, '["\\\0-\31\127-\255]', CodeGen.CleanTable)
end

local function FormatLuaLiteral(Value): string?
	local ValueType = type(Value)
	if ValueType == "string" then
		return `"{CodeGen.FormatLuaString(Value)}"`
	elseif ValueType == "number" or ValueType == "boolean" then
		return tostring(Value)
	end

	return nil
end

local function FormatLuaArray(Values: { any }): string
	local Serialized = {}
	for _, Value in Values do
		local Literal = FormatLuaLiteral(Value)
		if not Literal then
			return "{}"
		end

		table.insert(Serialized, Literal)
	end

	return "{ " .. table.concat(Serialized, ", ") .. " }"
end

local function IsEqualToInstance(Object, ToCompareTo)
	if rawequal(Object, ToCompareTo) then
		return true
	end

	if wax.shared.ExecutorSupport["compareinstances"].IsWorking then
		return compareinstances(Object, ToCompareTo)
	end

	return false
end

function CodeGen.GetFullPath(Object, options: {
	DisableNilParentHandler: boolean?,
	VariableName: string?,
	OmitNilFunctionGetterCodeGeneration: boolean?,
	IgnorePlugins: boolean?,
	EventReference: {
		Hash: string,
		Index: number,
		ExcludeExecutor: boolean?,
		Path: { any }?,
	}?,
}?)
	local DisableNilParentHandler = options and options.DisableNilParentHandler
	local OmitNilFunctionGetterCodeGeneration = options and options.OmitNilFunctionGetterCodeGeneration
	local VariableName = options and options.VariableName
	local IgnorePlugins = options and options.IgnorePlugins
	local EventReference = options and options.EventReference
	do
		if DisableNilParentHandler == nil then
			DisableNilParentHandler = true
		end

		if OmitNilFunctionGetterCodeGeneration == nil then
			OmitNilFunctionGetterCodeGeneration = false
		end
	end

	if not IgnorePlugins then
		local PluginManager = wax.shared.CobaltPluginManager
		if PluginManager and PluginManager.HasCodeGenInterceptors then
			local Interceptors = PluginManager.Registry.UIHooks.CodeGen.InstancePath
			for _, Interceptor in Interceptors or {} do
				local Success, InterceptedCode = pcall(Interceptor, Object, options)
				if Success and type(InterceptedCode) == "string" then
					return InterceptedCode, false
				elseif not Success then
					warn("Error in CodeGen Interceptor (InstancePath):", InterceptedCode)
				end
			end
		end
	end

	local ChildLookupMode = wax.shared.SaveManager:GetState("InstancePathLookupChain", "Index")
	local NilEventReferenceStrategy = wax.shared.SaveManager:GetState("EventReferenceStrategy", "GetNil")
	
	local function BuildDynamicAccessor(Expression: string): string
		if ChildLookupMode == "WaitForChild" then
			return ":WaitForChild(" .. Expression .. ")"
		elseif ChildLookupMode == "FindFirstChild" then
			return ":FindFirstChild(" .. Expression .. ")"
		end

		return "[" .. Expression .. "]"
	end

	local function BuildStaticAccessor(Name: string): string
		local SanitizedName = CodeGen.FormatLuaString(Name)

		if ChildLookupMode == "WaitForChild" then
			return ':WaitForChild("' .. SanitizedName .. '")'
		elseif ChildLookupMode == "FindFirstChild" then
			return ':FindFirstChild("' .. SanitizedName .. '")'
		elseif string.match(Name, "^[%a_][%w_]*$") then
			return "." .. Name
		end

		return '["' .. SanitizedName .. '"]'
	end

	local CurrentObject = Object
	local DidInsertNilFunction = false
	local IsNil = false
	local Path = ""

	repeat
		if typeof(CurrentObject) ~= "Instance" then
			break
		end

		if IsEqualToInstance(CurrentObject, game) then
			Path = "game" .. Path
			break
		end

		local IndexName = ""

		if IsEqualToInstance(CurrentObject, wax.shared.LocalPlayer) then
			IndexName = ".LocalPlayer"
		elseif
			wax.shared.LocalPlayer.Character and IsEqualToInstance(CurrentObject, wax.shared.LocalPlayer.Character)
		then
			Path = 'game:GetService("Players").LocalPlayer.Character' .. Path
			break
		elseif CurrentObject.Name and CurrentObject.Name == wax.shared.LocalPlayer.Name then
			IndexName = BuildDynamicAccessor('game:GetService("Players").LocalPlayer.Name')
		elseif CurrentObject.Name and CurrentObject.Name == tostring(wax.shared.LocalPlayer.UserId) then
			IndexName = BuildDynamicAccessor('game:GetService("Players").LocalPlayer.UserId')
		elseif IsEqualToInstance(CurrentObject, workspace) then
			Path = "workspace" .. Path
			break
		elseif CurrentObject.ClassName and CurrentObject.Name then
			IndexName = BuildStaticAccessor(CurrentObject.Name)

			local Parent = CurrentObject.Parent
			if Parent then
				local DirectChildPtr = Parent:FindFirstChild(CurrentObject.Name)

				if
					IsEqualToInstance(Parent, game)
					and IsEqualToInstance(game:FindService(CurrentObject.ClassName), CurrentObject)
				then
					IndexName = ':GetService("' .. CurrentObject.ClassName .. '")'
				elseif DirectChildPtr then
					local Children = Parent:GetChildren()
					local FoundIndex = nil

					if
						wax.shared.ExecutorSupport["compareinstances"].IsWorking
						and not compareinstances(DirectChildPtr, CurrentObject)
					then
						for Index, Child in Children do
							if not compareinstances(Child, CurrentObject) then
								continue
							end

							FoundIndex = Index
							break
						end
					elseif DirectChildPtr ~= CurrentObject then
						FoundIndex = table.find(Children, CurrentObject)
					end

					if FoundIndex then
						IndexName = ":GetChildren()[" .. tostring(FoundIndex) .. "]"
					end
				end
			elseif Parent == nil then
				IsNil = true

				if DisableNilParentHandler then
					Path = Path .. " --[[Nil Parent]]"
				else
					local Base = `GetNil("{CodeGen.FormatLuaString(CurrentObject.Name)}", "{CodeGen.FormatLuaString(
						CurrentObject:GetDebugId()
					)}")`
					DidInsertNilFunction = true
					local GetterCode = GetNilCode

					if NilEventReferenceStrategy == "Upvalue Lookup" and EventReference then
						local EventReferenceCall = {
							"GetEventReference({",
							CodeGen:IndentCode(`Hash = "{CodeGen.FormatLuaString(EventReference.Hash)}",`, 1),
							CodeGen:IndentCode(`ExcludeExecutor = {EventReference.ExcludeExecutor == true and "true" or "false"},`, 1),
							CodeGen:IndentCode(`Index = {tostring(EventReference.Index)},`, 1),
						}

						if EventReference.Path and #EventReference.Path > 0 then
							table.insert(EventReferenceCall, CodeGen:IndentCode(`Path = {FormatLuaArray(EventReference.Path)},`, 1))
						end

						table.insert(EventReferenceCall, "})\n")
						Base = table.concat(EventReferenceCall, "\n")
						GetterCode = GetEventReferenceCode
						DidInsertNilFunction = false
					end
					
					if OmitNilFunctionGetterCodeGeneration then
						Path = Base
						break
					end

					Path = GetterCode .. `\n\n{VariableName and `local {VariableName} = ` or ""}` .. Base
					break
				end
			end
		end

		Path = IndexName .. Path

		CurrentObject = CurrentObject.Parent
	until CurrentObject == nil

	if IsNil then
		return Path, DidInsertNilFunction
	end

	return `{VariableName and `local {VariableName} = ` or ""}{Path}`, DidInsertNilFunction
end

local function DoesUseCallbackValue(Instance: Instance)
	return Instance.ClassName == "RemoteFunction" or Instance.ClassName == "BindableFunction"
end

local CodeGenHeaderTemplate = [[-- This code was generated by Cobalt
-- https://github.com/notpoiu/cobalt

]]

function CodeGen:IndentCode(Code: string, IndentLevel: number)
	local Indent = CodeGen.IndentTemplate:rep(IndentLevel)
	local IndentedCode = Code:gsub("\n", "\n" .. Indent)
	return Indent .. IndentedCode
end

local WrapperActorCode = table.concat({
	"-- Event originated from an Actor Environment",
	"for _, actor in getactors() do",
	"	run_on_actor(actor, [[\n%s\n]])",
	"end",
}, "\n")

local function WrapCodeInActor(Code: string, ShouldWrap: boolean)
	if not ShouldWrap then
		return Code
	end

	return string.format(WrapperActorCode, CodeGen:IndentCode(Code, 2))
end

local function FindEventReferenceInTable(Table: { [any]: any }, Instance: Instance, Visited: { [any]: boolean }?): { any }?
	local Seen = Visited or {}
	if Seen[Table] then
		return nil
	end

	Seen[Table] = true

	for Key, Value in next, Table do
		if typeof(Value) == "Instance" and IsEqualToInstance(Value, Instance) and FormatLuaLiteral(Key) then
			return { Key }
		end

		if type(Value) == "table" and FormatLuaLiteral(Key) then
			local ChildPath = FindEventReferenceInTable(Value, Instance, Seen)
			if ChildPath then
				table.insert(ChildPath, 1, Key)
				return ChildPath
			end
		end
	end

	return nil
end

local function ResolveEventReference(CallInfo: CallInfo): { Hash: string, Index: number, ExcludeExecutor: boolean?, Path: { any }? }?
	if wax.shared.SaveManager:GetState("EventReferenceStrategy", "GetNil") ~= "Upvalue Lookup" then
		return nil
	end

	if CallInfo.Actor and typeof(CallInfo.Function) == "table" then
		local FunctionHash = CallInfo.Function.FunctionHash
		local Upvalues = CallInfo.Function.Upvalues

		if FunctionHash and type(Upvalues) == "table" then
			local UpvaluePath = FindEventReferenceInTable(Upvalues, CallInfo.Instance)
			if not UpvaluePath then
				return nil
			end

			local UpvalueIndex = table.remove(UpvaluePath, 1)
			return {
				Hash = FunctionHash,
				Index = UpvalueIndex,
				Path = UpvaluePath,
				ExcludeExecutor = true,
			}
		end

		return nil
	end

	if typeof(CallInfo.Function) ~= "function" or not islclosure(CallInfo.Function) or not getfunctionhash then
		return nil
	end

	local UpvaluePath = FindEventReferenceInTable(debug.getupvalues(CallInfo.Function), CallInfo.Instance)
	if not UpvaluePath then
		return nil
	end

	local UpvalueIndex = table.remove(UpvaluePath, 1)
	return {
		Hash = getfunctionhash(CallInfo.Function),
		Index = UpvalueIndex,
		Path = UpvaluePath,
		ExcludeExecutor = CallInfo.IsExecutor ~= true,
	}
end

function CodeGen:BuildHookCode(CallInfo: CallInfo)
	local PluginManager = wax.shared.CobaltPluginManager
	if PluginManager and PluginManager.HasCodeGenInterceptors then
		local Interceptors = PluginManager.Registry.UIHooks.CodeGen.Hook
		
		for _, Interceptor in Interceptors or {} do
			local Success, InterceptedCode = pcall(Interceptor, CallInfo)
			if Success and type(InterceptedCode) == "string" then
				return InterceptedCode
			elseif not Success then
				warn("Error in Cobalt Plugin (CodeGen Interceptor (Hook)):", InterceptedCode)
			end
		end
	end

	local Type = CallInfo.Type
	local Path = self.GetFullPath(CallInfo.Instance, {
		VariableName = "Event",
		DisableNilParentHandler = false,
		EventReference = ResolveEventReference(CallInfo),
	})
	if wax.shared.SaveManager:GetState("CacheInstancePaths", false) then
		local Log = wax.shared.Logs[Type][CallInfo.Instance]
		if Log then
			Path = "-- Cached Event Path: " .. (CallInfo.Path or "N/A") .. "\n" .. Path
		end
	end

	local IsFromActor = CallInfo.Actor ~= nil
	local Method = wax.shared.FunctionForClasses[Type][CallInfo.Instance.ClassName]

	local CodeGenHeader = CodeGenHeaderTemplate
	if not wax.shared.SaveManager:GetState("ShowWatermark", true) then
		CodeGenHeader = ""
	end

	if Type == "Incoming" then
		if DoesUseCallbackValue(CallInfo.Instance) then
			-- Callback/Invoke returned value
			if CallInfo.OriginalInvokeArgs then
				if CallInfo.IsCallbackReturn then
					return CodeGenHeader
						.. WrapCodeInActor(
							string.format(
								[[%s
local Callback = getcallbackvalue(Event, "%s")
Event.%s = function(...)
	local Args = table.pack(...)

	local Result = table.pack(
		Callback(table.unpack(Args, 1, Args.n))
	)

	return table.unpack(Result, 1, Result.n)
end

local mtHook; mtHook = hookmetamethod(game, "__newindex", function(...)
	local self, key, value = ...
	
	if (
		rawequal(self, Event) and
		rawequal(key, "%s") and
		typeof(value) == "function" and
		not checkcaller()
	) then
		Callback = value
	end

	return mtHook(...)
end)]],
								Path,
								Method,
								Method,
								Method
							),
							IsFromActor
						)
				end

				Method = wax.shared.FunctionForClasses.Outgoing[CallInfo.Instance.ClassName]

				return CodeGenHeader
					.. WrapCodeInActor(
						string.format(
							[[%s
local mtHook; mtHook = hookmetamethod(game, "__namecall", function(...)
	local self = ...

	if rawequal(self, Event) and getnamecallmethod() == "%s" then
		local Args = table.pack(...)

		local Result = table.pack(
			mtHook(table.unpack(Args, 1, Args.n))
		)

		return table.unpack(Result, 1, Result.n)
	end

	return mtHook(...)
end)

local Old%s; Old%s = hookfunction(Event.%s, function(...)
	local self = ...

	if rawequal(self, Event) then
		local Args = table.pack(...)

		local Result = table.pack(
			Old%s(table.unpack(Args, 1, Args.n))
		)

		return table.unpack(Result, 1, Result.n)
	end

	return Old%s(...)
end)]],
							Path,
							Method,
							Method,
							Method,
							Method,
							Method,
							Method
						),
						IsFromActor
					)
			end

			-- Callback value
			return CodeGenHeader
				.. WrapCodeInActor(
					string.format(
						[[%s
local Callback = getcallbackvalue(Event, "%s")
Event.%s = function(...)
	print(`Intercepted (Callback) {Event.Name}.%s`, ...)
	return Callback(...)
end

local mtHook; mtHook = hookmetamethod(game, "__newindex", function(...)
	local self, key, value = ...
	
	if (
		rawequal(self, Event) and
		rawequal(key, "%s") and
		typeof(value) == "function" and
		not checkcaller()
	) then
		Callback = value
	end

	return mtHook(...)
end)]],
						Path,
						Method,
						Method,
						Method,
						Method
					),
					IsFromActor
				)
		end

		return CodeGenHeader
			.. WrapCodeInActor(
				string.format(
					[[%s
for _, Connection in getconnections(Event.%s) do
	local old; old = hookfunction(Connection.Function, function(...)
		print(`Intercepted (Connection) {Event.Name}.%s`, ...)
		return old(...)
	end)
end]],
					Path,
					Method,
					Method
				),
				IsFromActor
			)
	end

	return CodeGenHeader
		.. WrapCodeInActor(
			string.format(
				[[%s
local mtHook; mtHook = hookmetamethod(game, "__namecall", function(...)
	local self = ...

	if rawequal(self, Event) and getnamecallmethod() == "%s" then
		local Args = table.pack(...)
		
		local Result = table.pack(
			mtHook(table.unpack(Args, 1, Args.n))
		)

		print(`Intercepted (__namecall) {Event.Name}:%s()`, ...)

		return table.unpack(Result, 1, Result.n)
	end

	return mtHook(...)
end)

local Old%s; Old%s = hookfunction(Event.%s, function(...)
	local self = ...

	if rawequal(self, Event) then
		local Args = table.pack(...)

		local Result = table.pack(
			Old%s(table.unpack(Args, 1, Args.n))
		)

		print(`Intercepted (__index) {Event.Name}:%s()`, self, table.unpack(Result, 1, Result.n))

		return table.unpack(Result, 1, Result.n)
	end

	return Old%s(...)
end)]],
				Path,
				Method,
				Method,
				Method,
				Method,
				Method,
				Method,
				Method,
				Method
			),
			IsFromActor
		)
end

function CreateArgsString(SerializedArgs: string, Args: { [number]: any, n: number }, Prefix: string?)
	if Args.n == 0 then
		return ""
	end

	--// Cyclic Table Handler \\--
	if string.sub(SerializedArgs, 1, 9) == "(function" then
		return `{Prefix == nil and "" or Prefix}table.unpack({SerializedArgs}, 1, {Args.n})`
	end

	--// Normal Table Handler \\--
	return `{Prefix == nil and "" or Prefix}{string.sub(SerializedArgs, 2, #SerializedArgs - 1)}`
end

function CodeGen:BuildCallCode(CallInfo: CallInfo)
	local PluginManager = wax.shared.CobaltPluginManager
	if PluginManager and PluginManager.HasCodeGenInterceptors then
		local Interceptors = PluginManager.Registry.UIHooks.CodeGen.Call
		if Interceptors then
			for _, Interceptor in Interceptors do
				local Success, InterceptedCode = pcall(Interceptor, CallInfo)
				if Success and type(InterceptedCode) == "string" then
					return InterceptedCode
				elseif not Success then
					warn("Error in CodeGen Interceptor (Call):", InterceptedCode)
				end
			end
		end
	end

	local Type = CallInfo.Type

	local Path = self.GetFullPath(CallInfo.Instance, {
		VariableName = "Event",
		DisableNilParentHandler = false,
		EventReference = ResolveEventReference(CallInfo),
	})
	if wax.shared.SaveManager:GetState("CacheInstancePaths", false) then
		local Log = wax.shared.Logs[Type][CallInfo.Instance]
		if Log then
			Path = "-- Cached Event Path: " .. (CallInfo.Path or "N/A") .. "\n" .. Path
		end
	end

	local Method = wax.shared.FunctionForClasses[Type][CallInfo.Instance.ClassName]
	local SerializedArgs, DidInsertNilFunction = wax.shared.LuaEncode(
		CallInfo.Arguments,
		{ Prettify = true, InsertCycles = true, IsArray = true }
	)

	local CodeGenHeader = CodeGenHeaderTemplate
	if not wax.shared.SaveManager:GetState("ShowWatermark", true) then
		CodeGenHeader = ""
	end

	if Type == "Incoming" then
		if DoesUseCallbackValue(CallInfo.Instance) then
			local PrettifiedExpectedResult, DidInsertNilFunctionInExpectation = wax.shared.LuaEncode(
				CallInfo.Arguments,
				{ Prettify = true, InsertCycles = true, IsArray = true }
			)

			if CallInfo.OriginalInvokeArgs then
				local PrettifiedOutput, InsertedNilFunction = wax.shared.LuaEncode(
					CallInfo.OriginalInvokeArgs,
					{ Prettify = true, InsertCycles = true, IsArray = true }
				)

				if CallInfo.IsCallbackReturn then
					return CodeGenHeader
						.. string.format(
							[[%s%s
local Callback = getcallbackvalue(Event, "%s")
local Result = table.pack(Callback(%s))

local ExpectedResult = table.unpack(%s)

]],
							(
								(InsertedNilFunction or DidInsertNilFunction or DidInsertNilFunctionInExpectation)
									and GetNilCode .. "\n\n"
								or ""
							),
							Path,
							Method,
							CreateArgsString(PrettifiedOutput, CallInfo.OriginalInvokeArgs),
							PrettifiedExpectedResult
						)
				end

				Method = wax.shared.FunctionForClasses.Outgoing[CallInfo.Instance.ClassName]

				return CodeGenHeader
					.. string.format(
						[[%s%s
local Result = Event:%s(%s)

local ExpectedResult = table.unpack(%s)

]],
						(
							(InsertedNilFunction or DidInsertNilFunction or DidInsertNilFunctionInExpectation)
								and GetNilCode .. "\n\n"
							or ""
						),
						Path,
						Method,
						CreateArgsString(PrettifiedOutput, CallInfo.OriginalInvokeArgs),
						PrettifiedExpectedResult
					)
			end

			return CodeGenHeader
				.. string.format(
					[[%s%s
local Callback = getcallbackvalue(Event, "%s")
Callback(%s)

local ExpectedResult = table.unpack(%s)

]],
					((DidInsertNilFunction or DidInsertNilFunctionInExpectation) and GetNilCode .. "\n\n" or ""),
					Path,
					Method,
					CreateArgsString(SerializedArgs, CallInfo.Arguments),

					PrettifiedExpectedResult
				)
		end

		return CodeGenHeader
			.. string.format(
				[[%s%s
firesignal(Event.%s%s)]],
				(DidInsertNilFunction and GetNilCode .. "\n\n" or ""),
				Path,
				Method,
				CreateArgsString(SerializedArgs, CallInfo.Arguments, ", ")
			)
	end

	return CodeGenHeader
		.. string.format(
			[[%s%s
Event:%s(%s)]],
			(DidInsertNilFunction and GetNilCode .. "\n\n" or ""),
			Path,
			Method,
			CreateArgsString(SerializedArgs, CallInfo.Arguments)
		)
end

function CodeGen:BuildFunctionInfo(CallInfo: CallInfo)
	if CallInfo.Actor and typeof(CallInfo.Function) == "table" then
		return string.format(
			[[<b>Function Address:</b> %s
<b>Name:</b> %s
<b>Script Path:</b> %s
<b>Source:</b> %s
<b>Calling Line:</b> %s
<b>Origin Actor:</b> %s
%s]],
			CallInfo.Function.Address:match("0x%x+") or tostring(CallInfo.Function),
			CallInfo.Function.Name ~= "" and CallInfo.Function.Name or "Anonymous",
			CallInfo.Origin and self.GetFullPath(CallInfo.Origin, { DisableNilParentHandler = true }) or wax.shared.ExecutorName,
			CallInfo.Function.Source or "N/A",
			tostring(CallInfo.Line),
			self.GetFullPath(CallInfo.Actor, { DisableNilParentHandler = true }) or "N/A",
			CallInfo.Function.IsC and "<b>Closure Type</b>: C closure"
				or string.format(
					"<b>Closure Type</b>: Luau closure\n<b>Constants:</b> %s\n<b>Upvalues:</b> %s\n<b>Protos:</b> %s",
					debug.getconstants and tostring(#CallInfo.Function.Constants) or "N/A",
					debug.getupvalues and tostring(#CallInfo.Function.Upvalues) or "N/A",
					debug.getprotos and tostring(#CallInfo.Function.Protos) or "N/A"
				)
		)
	end

	local FunctionName = debug.info(CallInfo.Function, "n")

	return string.format(
		[[<b>Function Address:</b> %s
<b>Name:</b> %s
<b>Script Path:</b> %s
<b>Source:</b> %s
<b>Calling Line:</b> %s
%s]],
		tostring(CallInfo.Function):match("0x%x+") or tostring(CallInfo.Function),
		FunctionName ~= "" and FunctionName or "Anonymous",
		CallInfo.Origin and self.GetFullPath(CallInfo.Origin, { DisableNilParentHandler = true }) or wax.shared.ExecutorName,
		CallInfo.Source or debug.info(CallInfo.Function, "s"),
		tostring(CallInfo.Line),

		iscclosure(CallInfo.Function) and "<b>Closure Type</b>: C closure"
			or string.format(
				"<b>Closure Type</b>: Luau closure\n<b>Constants:</b> %s\n<b>Upvalues:</b> %s\n<b>Protos:</b> %s",
				debug.getconstants and tostring(#debug.getconstants(CallInfo.Function)) or "N/A",
				debug.getupvalues and tostring(#debug.getupvalues(CallInfo.Function)) or "N/A",
				debug.getprotos and tostring(#debug.getprotos(CallInfo.Function)) or "N/A"
			)
	)
end

wax.shared.ReplayCallInfo = function(CallInfo: CallInfo)
	local Type = CallInfo.Type
	local Method = wax.shared.FunctionForClasses[Type][CallInfo.Instance.ClassName]

	if Type == "Incoming" then
		if DoesUseCallbackValue(CallInfo.Instance) then
			if CallInfo.OriginalInvokeArgs then
				if CallInfo.IsCallbackReturn then
					local Callback = getcallbackvalue(CallInfo.Instance, Method)

					if not Callback then
						return
					end

					Callback(table.unpack(CallInfo.OriginalInvokeArgs, 1, CallInfo.OriginalInvokeArgs.n))
					return
				end

				Method = wax.shared.FunctionForClasses.Outgoing[CallInfo.Instance.ClassName]

				CallInfo.Instance[Method](
					CallInfo.Instance,
					table.unpack(CallInfo.OriginalInvokeArgs, 1, CallInfo.OriginalInvokeArgs.n)
				)
				return
			end

			local Callback = getcallbackvalue(CallInfo.Instance, Method)

			if not Callback then
				return
			end

			Callback(table.unpack(CallInfo.Arguments))
			return
		end

		assert(firesignal or getconnections, "No firesignal or getconnections found")

		if firesignal then
			firesignal(CallInfo.Instance[Method], table.unpack(CallInfo.Arguments, 1, CallInfo.Arguments.n))
		elseif getconnections then
			for _, conn in getconnections(CallInfo.Instance[Method]) do
				conn:Fire(table.unpack(CallInfo.Arguments, 1, CallInfo.Arguments.n))
			end
		end

		return
	end

	CallInfo.Instance[Method](CallInfo.Instance, table.unpack(CallInfo.Arguments, 1, CallInfo.Arguments.n))
end

return CodeGen
end

MODULES.Helper = function()
local UIHelper = {}

local CodeGen = need("Generator")

function UIHelper.IsMouseOverFrame(Frame: GuiObject, Position: Vector3): boolean
	local AbsPos, AbsSize = Frame.AbsolutePosition, Frame.AbsoluteSize
	return Position.X >= AbsPos.X
		and Position.X <= AbsPos.X + AbsSize.X
		and Position.Y >= AbsPos.Y
		and Position.Y <= AbsPos.Y + AbsSize.Y
end

function UIHelper.IsClickInput(Input: InputObject): boolean
	return Input.UserInputState == Enum.UserInputState.Begin
		and (Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch)
end

function UIHelper.IsMoveInput(Input: InputObject): boolean
	return Input.UserInputState == Enum.UserInputState.Change
		and (Input.UserInputType == Enum.UserInputType.MouseMovement or Input.UserInputType == Enum.UserInputType.Touch)
end

function UIHelper.QuickSerializeNumber(Number: number)
	if Number % 1 ~= 0 then
		return string.format("%.3f", Number)
	elseif Number == 1 / 0 then
		return "math.huge"
	elseif Number == -1 / 0 then
		return "-math.huge"
	end

	return Number
end

function UIHelper.QuickSerializeArgument(Argument)
	if typeof(Argument) == "string" then
		return string.format('"%s"', Argument)
	elseif typeof(Argument) == "number" then
		return UIHelper.QuickSerializeNumber(Argument)
	elseif typeof(Argument) == "Vector2" then
		return string.format(
			"%s, %s",
			UIHelper.QuickSerializeNumber(Argument.X),
			UIHelper.QuickSerializeNumber(Argument.Y)
		)
	elseif typeof(Argument) == "Vector3" then
		return string.format(
			"%s, %s, %s",
			UIHelper.QuickSerializeNumber(Argument.X),
			UIHelper.QuickSerializeNumber(Argument.Y),
			UIHelper.QuickSerializeNumber(Argument.Z)
		)
	elseif typeof(Argument) == "CFrame" then
		local Components = { Argument:GetComponents() }
		for Index, Value in pairs(Components) do
			Components[Index] = UIHelper.QuickSerializeNumber(Value)
		end
		return table.concat(Components, ", ")
	elseif typeof(Argument) == "table" then
		return "{...}"
	elseif typeof(Argument) == "Instance" then
		return CodeGen.GetFullPath(Argument, { DisableNilParentHandler = true })
	elseif typeof(Argument) == "userdata" then
		return "newproxy(" .. (getmetatable(Argument) and "true" or "false") .. ")"
	end

	return tostring(Argument)
end

return UIHelper
end

MODULES.Highlighter = function()
--[[

Luau syntax highlighter with studio colors
Based on: https://devforum.roblox.com/t/realtime-richtext-lua-syntax-highlighting/2500399

]]

local Highlighter = {
	-- the window has no colours, so these are greys
	Colors = {
		Keyword = "#ffffff",
		String = "#b8b8b8",
		Number = "#d8d8d8",
		Nil = "#d8d8d8",
		Boolean = "#d8d8d8",
		Function = "#ffffff",
		Self = "#ffffff",
		Local = "#ffffff",
		Text = "#969696",
		LocalMethod = "#ffffff",
		LocalProperty = "#c4c4c4",
		BuiltIn = "#e4e4e4",
		Comment = "#6a6a6a",
	},

	Keywords = {
		Lua = {
			"and",
			"break",
			"or",
			"else",
			"elseif",
			"if",
			"then",
			"until",
			"repeat",
			"while",
			"do",
			"for",
			"in",
			"end",
			"local",
			"return",
			"function",
			"export",
		},
		Roblox = {
			"game",
			"workspace",
			"script",
			"math",
			"string",
			"table",
			"task",
			"wait",
			"select",
			"next",
			"Enum",
			"error",
			"warn",
			"tick",
			"assert",
			"shared",
			"loadstring",
			"tonumber",
			"tostring",
			"type",
			"typeof",
			"unpack",
			"print",
			"Instance",
			"CFrame",
			"Vector3",
			"Vector2",
			"Color3",
			"UDim",
			"UDim2",
			"Ray",
			"BrickColor",
			"OverlapParams",
			"RaycastParams",
			"Axes",
			"Random",
			"Region3",
			"Rect",
			"TweenInfo",
			"collectgarbage",
			"not",
			"utf8",
			"pcall",
			"xpcall",
			"_G",
			"setmetatable",
			"getmetatable",
			"os",
			"pairs",
			"ipairs",
		},
	},
}

local function CreateKeywordSet(keywords)
	local keywordSet = {}
	for _, keyword in ipairs(keywords) do
		keywordSet[keyword] = true
	end
	return keywordSet
end

local LuaSet = CreateKeywordSet(Highlighter.Keywords.Lua)
local RobloxSet = CreateKeywordSet(Highlighter.Keywords.Roblox)

local function GetHighlightColor(tokens, index)
	local token = tokens[index]

	if tonumber(token) then
		return Highlighter.Colors.Number
	elseif token == "nil" then
		return Highlighter.Colors.Nil
	elseif token:sub(1, 2) == "--" then
		return Highlighter.Colors.Comment
	elseif LuaSet[token] then
		return Highlighter.Colors.Keyword
	elseif RobloxSet[token] or getgenv()[token] ~= nil then
		return Highlighter.Colors.BuiltIn
	elseif token:sub(1, 1) == '"' or token:sub(1, 1) == "'" then
		return Highlighter.Colors.String
	elseif token == "true" or token == "false" then
		return Highlighter.Colors.Boolean
	end

	if tokens[index + 1] == "(" then
		if tokens[index - 1] == ":" then
			return Highlighter.Colors.LocalMethod
		end
		return Highlighter.Colors.LocalMethod
	end

	if tokens[index - 1] == "." then
		if tokens[index - 2] == "Enum" then
			return Highlighter.Colors.BuiltIn
		end
		return Highlighter.Colors.LocalProperty
	end

	return nil
end

local ArgumentColors = {
	["boolean"] = Highlighter.Colors.Boolean,
	["number"] = Highlighter.Colors.Number,
	["Vector2"] = Highlighter.Colors.Number,
	["Vector3"] = Highlighter.Colors.Number,
	["CFrame"] = Highlighter.Colors.Number,
	["string"] = Highlighter.Colors.String,
	["EnumItem"] = Highlighter.Colors.BuiltIn,
	["nil"] = Highlighter.Colors.Nil,
}
function Highlighter.GetArgumentColor(Argument)
	return ArgumentColors[typeof(Argument)] or Highlighter.Colors.Text
end

local function Escape(text)
	return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end
Highlighter.Escape = Escape

function Highlighter.Run(source)
	local tokens = {}
	local currentToken = ""

	local inString = false
	local inComment = false
	local commentPersist = false

	for i = 1, #source do
		local character = source:sub(i, i)

		if inComment then
			if character == "\n" and not commentPersist then
				table.insert(tokens, currentToken)
				table.insert(tokens, character)
				currentToken = ""

				inComment = false
			elseif source:sub(i - 1, i) == "]]" and commentPersist then
				currentToken = currentToken .. "]"

				table.insert(tokens, currentToken)
				currentToken = ""

				inComment = false
				commentPersist = false
			else
				currentToken = currentToken .. character
			end
		elseif inString then
			if character == inString and source:sub(i - 1, i - 1) ~= "\\" or character == "\n" then
				currentToken = currentToken .. character
				table.insert(tokens, currentToken)
				currentToken = ""
				inString = false
			else
				currentToken = currentToken .. character
			end
		else
			if source:sub(i, i + 1) == "--" then
				table.insert(tokens, currentToken)
				currentToken = "--"
				inComment = true
				commentPersist = source:sub(i + 2, i + 3) == "[["
				i = i + 1
			elseif character == '"' or character == "'" then
				table.insert(tokens, currentToken)
				currentToken = character
				inString = character
			elseif character:match("[%p]") and character ~= "_" then
				table.insert(tokens, currentToken)
				table.insert(tokens, character)
				currentToken = ""
			elseif character:match("[%w_]") then
				currentToken = currentToken .. character
			else
				table.insert(tokens, currentToken)
				table.insert(tokens, character)
				currentToken = ""
			end
		end
	end

	if currentToken ~= "" then
		table.insert(tokens, currentToken)
	end

	for i = #tokens, 1, -1 do
		if tokens[i] == "" then
			table.remove(tokens, i)
		end
	end

	local highlighted = {}

	for i, token in ipairs(tokens) do
		local highlightColor = GetHighlightColor(tokens, i)

		if highlightColor then
			local syntax =
				string.format('<font color="%s">%s</font>', highlightColor, Escape(token))

			table.insert(highlighted, syntax)
		else
			table.insert(highlighted, Escape(token))
		end
	end

	return table.concat(highlighted)
end

return Highlighter
end

MODULES.Hooking = function()
local Hooking = {}

local AlternativeEnabled = wax.shared.SaveManager:GetState("UseAlternativeHooks", false)
wax.shared.AlternativeEnabled = AlternativeEnabled

Hooking.HookFunction = function(Original, Replacement)
	if wax.shared.ExecutorSupport["oth"].IsWorking and iscclosure(Original) and islclosure(Replacement) then
		return oth.hook(Original, Replacement)
	end

	if islclosure(Replacement) then
		Replacement = wax.shared.newcclosure(Replacement)
	end

	if not wax.shared.ExecutorSupport["hookfunction"].IsWorking then
		return Original
	end

	return hookfunction(Original, Replacement)
end
Hooking.HookMetaMethod = function(object, method, hook)
	local Metatable = wax.shared.getrawmetatable(object)
	local originalMethod = rawget(Metatable, method)

	assert(typeof(originalMethod) == "function", `{method} is not a function in the metatable of {object}`)

	if wax.shared.ExecutorSupport["oth"].IsWorking then
		return oth.hook(originalMethod, hook)
	end

	if islclosure(hook) then
		hook = wax.shared.newcclosure(hook)
	end

	if
		AlternativeEnabled
		or (
			not wax.shared.ExecutorSupport["hookmetamethod"].IsWorking
			and wax.shared.ExecutorSupport["getrawmetatable"].IsWorking
		)
	then
		setreadonly(Metatable, false)
		rawset(Metatable, method, hook)
		setreadonly(Metatable, true)

		return originalMethod
	end

	if not wax.shared.ExecutorSupport["hookmetamethod"].IsWorking then
		if method == "__index" then
			local _, Metamethod = xpcall(function()
				return object[tostring(math.random())]
			end, function(err)
				return debug.info(2, "f")
			end)

			return Metamethod
		elseif method == "__newindex" then
			local _, Metamethod = xpcall(function()
				object[tostring(math.random())] = true
			end, function(err)
				return debug.info(2, "f")
			end)

			return Metamethod
		elseif method == "__namecall" then
			local _, Metamethod = xpcall(function()
				object:Mustard()
			end, function(err)
				return debug.info(2, "f")
			end)

			return Metamethod
		end

		return nil
	end

	return hookmetamethod(object, method, hook)
end

return Hooking
end

MODULES.Icons = function()
local Icons = {}

type Icon = {
	Url: string,
	Id: number,
	IconName: string,
	ImageRectOffset: Vector2,
	ImageRectSize: Vector2,
}

-- only plugins use icons, so they're fetched when the first one asks
local Success, IconsModule
local function Load()
	Success, IconsModule = pcall(function()
	local IconFetchSuccess, IconModuleSource = pcall(request, {
		Url = "https://raw.githubusercontent.com/deividcomsono/lucide-roblox-direct/refs/heads/main/source.lua",
		Method = "GET",
	})

	assert(
		IconFetchSuccess and IconModuleSource.Success or IconModuleSource.StatusCode >= 200 and IconModuleSource.StatusCode < 300,
		"Failed to fetch lucide icons direct module source"
	)
	return (loadstring(IconModuleSource.Body) :: () -> { Icons: { string }, GetAsset: (Name: string) -> Icon? })()
	end)
end

function Icons.GetIcon(iconName: string): Icon?
	if Success == nil then
		Load()
	end
	if not Success then
		return
	end

	local Success, Icon = pcall(IconsModule.GetAsset, iconName)
	if not Success then
		return
	end

	return Icon
end

function Icons.SetIcon(imageInstance: ImageLabel, iconName: string)
	local Icon: Icon? = Icons.GetIcon(iconName)
	if not Icon then
		return
	end

	imageInstance.Image = Icon.Url
	imageInstance.ImageRectOffset = Icon.ImageRectOffset
	imageInstance.ImageRectSize = Icon.ImageRectSize
end

return Icons
end

SRC.Incoming = [=[
local ClassesToHook = {
	RemoteEvent = "OnClientEvent",
	RemoteFunction = "OnClientInvoke",
	UnreliableRemoteEvent = "OnClientEvent",
	BindableEvent = "Event",
	BindableFunction = "OnInvoke",
}

type InstancesToHook = RemoteEvent | UnreliableRemoteEvent | RemoteFunction | BindableEvent | BindableFunction
type MethodsToHook = "OnClientEvent" | "OnClientInvoke" | "Event" | "OnInvoke"

local LogConnectionFunctions = {}
local SignalMapping = setmetatable({}, { __mode = "kv" })
wax.shared.IncomingLogConnectionFunctions = LogConnectionFunctions

local function CreateLookupTable(table)
	local LookupTable = {}
	for _, Method in next, table do
		LookupTable[Method] = true
	end
	return LookupTable
end


local function GetLog(Instance: InstancesToHook, Method: MethodsToHook, Function: (...any) -> ...any)
	if wax.shared.ShouldIgnore(Instance, getcallingscript()) or LogConnectionFunctions[Function] then
		return nil
	end

	local Log = wax.shared.Logs.Incoming[Instance]
	if not Log then
		Log = wax.shared.NewLog(Instance, "Incoming", Method, getcallingscript())
	end

	return Log
end

--[[
	Individually logs an incoming remote call.

	@param Instance The instance that was called.
	@param Method The method that was called (e.g., "OnClientEvent").
	@param Function The function that was called, if applicable.
	@param Info The information about the call, including arguments and origin. Can be nil.
	@param ... The arguments passed from the server to the client.
	@return boolean, Log? Returns true if the call was blocked, plus the log when one was used.
]]
local function LogRemote(
	Instance: InstancesToHook,
	Method: MethodsToHook,
	Function: (...any) -> ...any,
	Info: {
		Arguments: { [number]: any, n: number },
		Origin: Instance,
		Function: (...any) -> ...any,
		Line: number,
		IsExecutor: boolean,
		Blocked: boolean?,
	}
)
	local Log = GetLog(Instance, Method, Function)
	if not Log then
		return false, nil
	end

	if Log.Blocked then
		if wax.shared.SaveManager:GetState("LogBlockedRemotes", false) then
			Info.Blocked = true
			Log:Call(Info)
		end

		return true, Log
	elseif not Log.Ignored then
		Log:Call(Info)
		return false, Log
	end

	return false, Log
end

--[[
	Creates a function that can be used to pass to `Connect` which will log all the incoming calls. It will additonally add the function to a ignore list (`LogConnectionFunctions`) to prevent unneccessary logging.
	
	@param Instance The instance to log.
	@param Method The method to log (e.g., "OnClientEvent").
	@return function Returns a function that logs all calls to the given instance and method.
]]
local function CreateConnectionFunction(Instance: InstancesToHook, Method: MethodsToHook)
	local ConnectionFunction = function(...)
		if wax.shared.Settings.IgnoredRemotesDropdown.Value[Instance.ClassName] == true then
			return
		end

		local HasLoggedRegular = false
		for _, Connection in getconnections((Instance :: any)[Method]) do
			if Connection.ForeignState then
				continue
			end

			local Function = typeof(Connection.Function) == "function" and Connection.Function or nil
			local Thread = Connection.Thread

			local Origin = nil

			if Thread and getscriptfromthread then
				Origin = getscriptfromthread(Thread)
			end

			if not Origin and Function then
				-- ts is unreliable because people could js set the script global to nil
				-- if only debug.getinfo(Function).source or debug.info(Function, "s") returned an Instance...

				local Script = rawget(getfenv(Function), "script")
				if typeof(Script) == "Instance" then
					Origin = Script
				end
			end

			if not HasLoggedRegular and not LogConnectionFunctions[Function] then
				HasLoggedRegular = true
			end

			LogRemote(Instance, Method, Function, {
				Arguments = table.pack(...),
				Origin = Origin,
				Function = Function,
				Line = nil,
				IsExecutor = Function and isexecutorclosure(Function) or false,
			})
		end

		if not HasLoggedRegular then
			LogRemote(Instance, Method, nil, {
				Arguments = table.pack(...),
				Origin = nil,
				Function = nil,
				Line = nil,
				IsExecutor = false,
			})
		end
	end

	LogConnectionFunctions[ConnectionFunction] = true
	return ConnectionFunction
end

--[[
	Creates a function that can be used to pass to callbacks (.OnInvoke & .OnClientInvoke) which will log all the incoming calls.
	
	@param Instance The instance to log.
	@param Method The method to log (e.g., "OnClientEvent").
	@param Callback The game's callback, for the log.
	@param Call What to run: the callback itself, or the original behind a hook on it.
	@return function Returns a function that logs all function calls to the given instance and method.
]]
local function CreateCallbackDetour(Instance: InstancesToHook, Method: MethodsToHook, Callback: (...any) -> ...any, Call: (...any) -> ...any)
	local FromExecutor = typeof(Callback) == "function" and isexecutorclosure(Callback)
	local Detour = function(...)
		if wax.shared.Unloaded then
			return Call(...)
		end

		local Origin = nil

		-- May not exist in all executors
		if getscriptfromthread then
			Origin = getscriptfromthread(coroutine.running())
		end

		-- Unreliable method to get script.
		if not Origin and typeof(Callback) == "function" then
			local Script = rawget(getfenv(Callback), "script")
			if typeof(Script) == "Instance" then
				Origin = Script
			end
		end

		local IsExecutor = FromExecutor or checkcaller()

		local OriginalInvokeArgs = table.pack(...)
		local Log = GetLog(Instance, Method, Callback)

		if Log and Log.Blocked then
			if wax.shared.SaveManager:GetState("LogBlockedRemotes", false) then
				Log:Call({
					Arguments = OriginalInvokeArgs,
					Origin = Origin,
					Function = Callback,
					Line = nil,
					IsExecutor = IsExecutor,
					Blocked = true,
				})
			end

			return
		end

		local Result = table.pack(Call(table.unpack(OriginalInvokeArgs, 1, OriginalInvokeArgs.n)))

		if Log and not Log.Ignored then
			Log:Call({
				Arguments = Result,
				Origin = Origin,
				Function = Callback,
				Line = nil,
				IsExecutor = IsExecutor,
				OriginalInvokeArgs = OriginalInvokeArgs,
				IsCallbackReturn = true,
			})
		end

		return table.unpack(Result, 1, Result.n)
	end

	if wax.shared.ExecutorSupport["setstackhidden"].IsWorking then
		setstackhidden(Detour, true)
	end

	return Detour
end

--[[
	Logs a callback the game has already set. The callback itself is hooked instead of being swapped for one of ours, so it
	keeps running on the game's own thread, with the game's identity.
]]
local function HookCallback(Instance: InstancesToHook, Method: MethodsToHook, Callback: any)
	local IsFunction = typeof(Callback) == "function"
	local Target = if IsFunction then Callback else wax.shared.getrawmetatable(Callback)["__call"]

	-- one function behind several remotes can only be told apart by the first of them
	if not wax.shared.ExecutorSupport["hookfunction"].IsWorking or wax.shared.Hooks[Target] then
		return
	end

	local Original
	local Detour = CreateCallbackDetour(Instance, Method, Callback, function(...)
		if IsFunction then
			return Original(...)
		end
		return Original(Callback, ...)
	end)

	Original = wax.shared.Hooking.HookFunction(Target, if IsFunction then Detour else function(self, ...)
		if not rawequal(self, Callback) then
			return Original(self, ...)
		end
		return Detour(...)
	end)
	wax.shared.Hooks[Target] = Original
end

--[[
	Handles setting up logging for the appropriate instances.

	@param Instance The instance to handle.
]]
local function HandleInstance(Instance: any)
	if
		not ClassesToHook[Instance.ClassName]
		or Instance == wax.shared.Communicator
		or Instance == wax.shared.ActorCommunicator
	then
		return
	end

	local Method = ClassesToHook[Instance.ClassName]

	if Instance.ClassName == "RemoteEvent" or Instance.ClassName == "UnreliableRemoteEvent" then
		wax.shared.Connect(Instance.OnClientEvent:Connect(CreateConnectionFunction(Instance, Method)))

		SignalMapping[Instance.OnClientEvent] = Instance
	elseif Instance.ClassName == "BindableEvent" then
		wax.shared.Connect(Instance.Event:Connect(CreateConnectionFunction(Instance, Method)))

		SignalMapping[Instance.Event] = Instance
	elseif Instance.ClassName == "RemoteFunction" or Instance.ClassName == "BindableFunction" then
		local Success, Callback = pcall(getcallbackvalue, Instance, Method)
		local IsCallable = (
			typeof(Callback) == "function"
			or wax.shared.getrawmetatable(Callback) ~= nil and typeof(wax.shared.getrawmetatable(Callback)["__call"]) == "function"
			or false
		)

		if not Success or not IsCallable then
			return
		end

		-- one that can't be hooked must not keep the rest from being logged
		pcall(HookCallback, Instance, Method, Callback)
	end
end

wax.shared.Connect(game.DescendantAdded:Connect(HandleInstance))

local CategoryToSearch = { game:QueryDescendants("RemoteEvent, RemoteFunction, UnreliableRemoteEvent, BindableEvent, BindableFunction") }
if wax.shared.ExecutorSupport["getnilinstances"].IsWorking then
	table.insert(CategoryToSearch, getnilinstances())
end

for _, Category in CategoryToSearch do
	for _, Instance in next, Category do
		pcall(HandleInstance, Instance)
	end
end

wax.shared.NewIndexHook = wax.shared.Hooking.HookMetaMethod(game, "__newindex", function(...)
	local self, key, value = ...

	-- every property any script sets comes through here, so the cheap check goes first
	if key ~= "OnClientInvoke" and key ~= "OnInvoke" then
		return wax.shared.NewIndexHook(...)
	end

	if typeof(self) ~= "Instance" or not ClassesToHook[self.ClassName] then
		return wax.shared.NewIndexHook(...)
	end

	if self.ClassName == "RemoteFunction" or self.ClassName == "BindableFunction" then
		local Method = ClassesToHook[self.ClassName]

		local IsCallable = (
			typeof(value) == "function"
			or wax.shared.getrawmetatable(value) ~= nil and typeof(wax.shared.getrawmetatable(value)["__call"]) == "function"
			or false
		)

		if key == Method and IsCallable then
			return wax.shared.NewIndexHook(self, key, CreateCallbackDetour(self :: InstancesToHook, Method, value, value))
		end
	end

	return wax.shared.NewIndexHook(...)
end)

local ConnectionKeys = CreateLookupTable({
	"Connect",
	"ConnectParallel",
	"connect",
	"connectParallel",
	"Once",
})

local SignalMetatable = wax.shared.getrawmetatable(Instance.new("Part").Touched)
wax.shared.Hooks[SignalMetatable.__index] = wax.shared.Hooking.HookFunction(SignalMetatable.__index, function(...)
	local self, key = ...

	if not wax.shared.Unloaded and ConnectionKeys[key] then
		local Instance = SignalMapping[self]
		local Connect = wax.shared.Hooks[SignalMetatable.__index](...)

		if not Instance then
			return Connect
		end

		local Method = ClassesToHook[Instance.ClassName]
		return wax.shared.newcclosure(function(...)
			local _self, callback = ...

			local Result = table.pack(Connect(...))
			local Log = wax.shared.Logs.Incoming[Instance]

			if Log and Log.Blocked then
				for _, Connection in getconnections(Instance[Method]) do
					if not Connection.ForeignState and Connection.Function ~= callback then
						continue
					end

					Connection:Disable()
				end
			end

			return table.unpack(Result, 1, Result.n)
		end, debug.info(Connect, "n"))
	end

	return wax.shared.Hooks[SignalMetatable.__index](...)
end)
]=]

MODULES.Interface = function()
local Interface = {}
local Icons = need("Icons")

local DefaultFont = wax.shared.Font

local DefaultProperties = {
	["Frame"] = {
		BorderSizePixel = 0,
	},
	["ScrollingFrame"] = {
		BorderSizePixel = 0,
	},
	["ImageLabel"] = {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	},
	["ImageButton"] = {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	},

	["TextLabel"] = {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = DefaultFont,
		RichText = true,
		TextColor3 = Color3.new(1, 1, 1),
	},
	["TextButton"] = {
		AutoButtonColor = false,
		BorderSizePixel = 0,
		FontFace = DefaultFont,
		RichText = true,
		TextColor3 = Color3.new(1, 1, 1),
	},
	["TextBox"] = {
		BorderSizePixel = 0,
		FontFace = DefaultFont,
		ClipsDescendants = true,
		RichText = false,
		TextColor3 = Color3.new(1, 1, 1),
	},

	["UIListLayout"] = {
		SortOrder = Enum.SortOrder.LayoutOrder,
	},
}

function Interface.New(ClassName: string, Properties: { [string | number]: any })
	local Object = Instance.new(ClassName)

	for Key, Value in pairs(DefaultProperties[ClassName] or {}) do
		if Properties and Properties[Key] ~= nil then
			continue
		end

		Object[Key] = Value
	end

	for Key, Value in pairs(Properties or {}) do
		if typeof(Value) == "table" then
			local SubObject = Interface.New(Key, Value)
			SubObject.Parent = Object

			continue
		elseif typeof(Key) ~= "string" and typeof(Value) == "Instance" then
			local SubObject = Value:Clone()
			SubObject.Parent = Object

			continue
		end

		Object[Key] = Value
	end

	return Object
end

function Interface.NewIcon(IconName: string, Properties: { [string]: any })
	local Image: ImageLabel = Interface.New("ImageLabel", Properties)
	Icons.SetIcon(Image, IconName)

	return Image
end

function Interface.HideCorner(Frame: GuiObject, Size: UDim2, Offset: Vector2): Frame
	local Hider = Interface.New("Frame", {
		AnchorPoint = Offset or Vector2.zero,
		BackgroundColor3 = Frame.BackgroundColor3,
		Position = UDim2.fromScale(Offset.X or 0, Offset.Y or 0),
		Size = Size,
		ZIndex = Frame.ZIndex,

		Parent = Frame,
	})

	return Hider
end

function Interface.GetScreenParent(): Instance
	local ScreenGui = Interface.New("ScreenGui", {})
	local HiddenUI = wax.shared.gethui()

	for _, Container in { HiddenUI, wax.shared.CoreGui } do
		if pcall(function()
			ScreenGui.Parent = Container
		end) then
			ScreenGui:Destroy()
			return Container
		end
	end

	return wax.shared.LocalPlayer:WaitForChild("PlayerGui")
end

function Interface.SetFont(NewFont: Font)
	for _, Properties in DefaultProperties do
		if Properties.FontFace then
			Properties.FontFace = NewFont
		end
	end
end

return Interface
end

MODULES.Log = function()
local Log = {}
Log.__index = Log

--// Auto Ignore Constants \\--
local SpamCallCountThreshold = 15
local SpamTimeWindowSeconds = 1

function Log.new(Instance, Type, Method, Index, CallingScript)
	local NewLog = setmetatable({
		Instance = Instance,
		Type = Type,
		Method = Method,
		Index = Index,
		Calls = {},
		GameCalls = {},
		SpamHistory = {},
		Ignored = false,
		Blocked = false,
		Button = nil,
	}, Log)

	return NewLog
end

local function DeepClone(orig, copies)
	copies = copies or {}

	if typeof(orig) == "Instance" then
		return cloneref(orig)
	elseif typeof(orig) == "userdata" then
		if getmetatable(orig) then
			return newproxy(true)
		else
			return newproxy()
		end
	elseif typeof(orig) == "function" then
		if clonefunction then
			return clonefunction(orig)
		end

		return orig
	elseif type(orig) ~= "table" then
		return orig
	elseif copies[orig] then
		return copies[orig]
	end

	local copy = {}
	copies[orig] = copy
	for k, v in next, orig do
		copy[DeepClone(k, copies)] = DeepClone(v, copies)
	end
	return copy
end

function Log:IsOverSpamThreshold()
	if not wax.shared.SaveManager:GetState("AutoIgnoreSpammyEvents", false) then
		return false
	end

	local Now = tick()
	table.insert(self.SpamHistory, Now)

	for i = #self.SpamHistory, 1, -1 do
		if Now - self.SpamHistory[i] > SpamTimeWindowSeconds then
			table.remove(self.SpamHistory, i)
		end
	end

	if #self.SpamHistory > SpamCallCountThreshold then
		if not self.Ignored then
			self:Ignore()
			wax.shared.Sonner.info(`Ignored {self.Instance.Name} ({self.Type}) due to event spam.`)
		end
		
		return true
	end

	return false
end

local function RunInterceptors(Interceptors: { (...any) -> (...any) }, Info: any, Log): boolean
	for _, Callback in Interceptors do
		local Ok, Result = pcall(Callback, Info, Log.Instance, Log.Type)
		if not Ok then
			warn(`[Cobalt Plugin Interceptor] Error: {Result}`)
		elseif Result == false then
			return true
		end
	end
	return false
end

function Log:Call(RawInfo)
	--// Instance Path Caching \\--
	if
		wax.shared.SaveManager:GetState("CacheInstancePaths", false)
		and self.Instance.IsDescendantOf(self.Instance, game)
	then
		RawInfo.Path = self.Instance.GetFullName(self.Instance)
	end

	--// Ratelimiting \\--
	local Success, Data = pcall(function()
		return self:IsOverSpamThreshold()
	end)

	if Success and Data then return end

	--// Info stuff \\--
	-- the call goes on whatever happens in here
	local Info = DeepClone(RawInfo)
	Info.CreationTime = tick()
	Info.Arguments = Info.Arguments or { n = 0 }              -- a plugin's own entries may have none

	--// Plugin Interceptors \\--
	local PluginManager = wax.shared.CobaltPluginManager
	if PluginManager and PluginManager.HasInterceptors then
		-- Run Instance-specific interceptors (both exact type and "All")
		local InstanceIntercept = PluginManager.Registry.Interceptors.Instance[self.Instance]
		if InstanceIntercept then
			if InstanceIntercept[self.Type] and RunInterceptors(InstanceIntercept[self.Type], Info, self) then return end
			if InstanceIntercept["All"] and RunInterceptors(InstanceIntercept["All"], Info, self) then return end
		end

		-- Run Global interceptors (both exact type and "All")
		local GlobalByType = PluginManager.Registry.Interceptors.Global[self.Type]
		if GlobalByType and RunInterceptors(GlobalByType, Info, self) then return end

		local GlobalAll = PluginManager.Registry.Interceptors.Global["All"]
		if GlobalAll and RunInterceptors(GlobalAll, Info, self) then return end
	end
	
	--// Update Log \\--
	local Index = #self.Calls + 1
	self.Calls[Index] = Info
	if not Info.IsExecutor then
		table.insert(self.GameCalls, Index)
	end

	if wax.shared.Communicator then
		wax.shared.Communicator.Fire(wax.shared.Communicator, self.Instance, self.Type, #self.Calls)
	end
end

function Log:Ignore()
	if wax.shared.ActorCommunicator then
		pcall(function()
			wax.shared.ActorCommunicator:Fire("MainIgnore", self.Instance, self.Type)
		end)
	end

	self.Ignored = not self.Ignored

	local IgnoredRemoteList = wax.shared.Settings["IgnoredRemotes"]
	if IgnoredRemoteList then
		if self.Ignored then
			IgnoredRemoteList:AddToList(self)
		else
			IgnoredRemoteList:RemoveFromList(self)
		end
	end
end

local ClassesConnectionsToggle = {
	RemoteEvent = "OnClientEvent",
	UnreliableRemoteEvent = "OnClientEvent",
	BindableEvent = "Event",
}

function Log:SetConnectionsEnabled(enabled: boolean)
	if not self.Instance or not ClassesConnectionsToggle[self.Instance.ClassName] then
		return
	end

	local ConnectionName = ClassesConnectionsToggle[self.Instance.ClassName]
	if self.Type ~= "Incoming" or not ConnectionName then
		return
	end

	local LoggingFunctions = wax.shared.IncomingLogConnectionFunctions
	for _, Connection in pairs(getconnections(self.Instance[ConnectionName])) do
		if LoggingFunctions and LoggingFunctions[Connection.Function] then
			continue
		end

		if enabled then
			Connection:Enable()
		else
			Connection:Disable()
		end
	end
end

function Log:Block()
	if wax.shared.ActorCommunicator then
		pcall(function()
			wax.shared.ActorCommunicator:Fire("MainBlock", self.Instance, self.Type)
		end)
	end

	self.Blocked = not self.Blocked
	self:SetConnectionsEnabled(not self.Blocked)
end

function Log:SetButton(Instance, Name, Calls)
	self.Button = {
		Instance = Instance,
		Name = Name,
		Calls = Calls,
	}
end

return Log
end

MODULES.LuaEncode = function()
-- LuaEncode - Fast table serialization library for pure Luau/Lua 5.1+
-- MIT License | Copyright (c) 2022-2025 Chad Hyatt <chad@hyatt.page>
-- https://github.com/chadhyatt/LuaEncode

--!optimize 2
--!native

local table, string, next, pcall, game, workspace, tostring, tonumber, getmetatable =
    table, string, next, pcall, game, workspace, tostring, tonumber, getmetatable

local GetFullPath = need("Generator").GetFullPath

local string_pack = string.pack
local string_byte = string.byte
local string_format = string.format
local string_char = string.char
local string_gsub = string.gsub
local string_match = string.match
local string_rep = string.rep
local string_sub = string.sub
local string_gmatch = string.gmatch

local table_concat = table.concat

local Type = typeof or type

local function LookupTable(array, lookupType)
    local Out = {}

    if lookupType == "key" then
        for Key, _ in next, array do
            Out[Key] = true
        end
    else
        for _, Value in next, array do
            Out[Value] = true
        end
    end

    return Out
end

-- Used for checking direct getfield syntax; Lua keywords can't be used as keys without being a str
-- FYI; `continue` is Luau only (in Lua it's actually a global function)
local LuaKeywords = LookupTable({
    "and", "break", "do", "else",
    "elseif", "end", "false", "for",
    "function", "if", "in", "local",
    "nil", "not", "or", "repeat",
    "return", "then", "true", "until",
    "while", "continue"
})

-- Used to properly serialize NaN values
local NumberCorrection = {
	[string_pack(">n", 0 / 0)] = "0/0",
	[string_pack(">n", -(0 / 0))] = "-(0/0)",
	[string_pack(">n", tonumber("nan"))] = 'tonumber("nan")',
	[string_pack(">n", tonumber("-nan"))] = 'tonumber("-nan")',
}

-- Type names that can be used as manual key indexes (i.e. non-reference types)
local KeyIndexTypes = LookupTable({
    "number", "string", "boolean", "Enum",
    "EnumItem", "Enums"
})

local DirectIndexPat = "^[A-Za-z_][A-Za-z0-9_]*$"

local function CheckType(inputData, dataName, ...)
    local ValidTypes = { ... }
    local ValidTypesLookup = LookupTable(ValidTypes)
    local InputType = Type(inputData)

    if not ValidTypesLookup[InputType] then
        error(string_format(
            "LuaEncode: Incorrect type for `%s`: `%s` expected, got `%s`",
            dataName,
            table_concat(ValidTypes, ", "), -- For if multiple types are accepted
            InputType
        ), 0)
    end

    return inputData
end

-- This re-serializes a string back into Lua, for the interpreter AND humans to read. This fixes
-- `string_format("%q")` only outputting in system encoding, instead of explicit Lua byte escapes
local SerializeString
do
    -- These are control characters to be encoded in a certain way in Lua rather than just a byte escape
    local SpecialCharacters = {
        ["\""] = "\\\"",
        ["\\"] = "\\\\",
        ["\a"] = "\\a",
        ["\b"] = "\\b",
        ["\t"] = "\\t",
        ["\n"] = "\\n",
        ["\v"] = "\\v",
        ["\f"] = "\\f",
        ["\r"] = "\\r",
    }

    for Index = 0, 255 do
        local Character = string_char(Index)

        if not SpecialCharacters[Character] and (Index < 32 or Index > 126) then
            SpecialCharacters[Character] = string_format("\\x%02X", Index)
        end
    end

    function SerializeString(inputString)
        -- FYI; We can't do "\0-\31" in Lua 5.1 (Only Luau/Lua 5.2+) due to an embedded zeros in pattern
        -- issue. See: https://stackoverflow.com/a/22962409
        return table_concat({ '"', string_gsub(inputString, "[%z\\\"\1-\31\127-\255]", SpecialCharacters), '"' })
    end
end

-- Escape warning messages and such for comment block inserts
local function CommentBlock(inputString)
    local Longest = -1
    for Match in string_gmatch(inputString, "%](=*)%]") do
        if #Match > Longest then
            Longest = #Match
        end
    end

    local Padding = string_rep("=", Longest + 1)
    return "--[" .. Padding .. "[" .. inputString .. "]" .. Padding .. "]"
end

--[[
LuaEncode(inputTable: {[any]: any}, options: {[string]: any}): string

    ---------- OPTIONS: ----------

    Prettify <boolean:false> | Whether or not the output should be pretty printed

    IndentCount <number:0> | The amount of characters that should be used for indents
    (**Note**: If `Prettify` is set to true and this is unspecified, it will default to `4`)

    InsertCycles <boolean:false> | If there are cyclic references in your table, the output
    will be wrapped in an anonymous function that manually sets paths to those references.
    (**NOTE:** If a key in the index path to the cycle is a reference type (e.g. `table`,
    `function`), the codegen can't externally set that path, and the value will have to be ignored)

    OutputWarnings <boolean:true> | If "warnings" should be placed into the output as
    comment blocks

    UseInstancePaths <boolean:true> | If Roblox `Instance` values should return their
    Lua-accessable path for serialization. If the instance is parented under `nil` or
    isn't under `game`/`workspace`, it'll always fall back to `Instance.new(ClassName)`

    UseFindFirstChild  <boolean:true> | When `options.UseInstancePaths` is true, whether or
    not instance paths should use `FindFirstChild` instead of direct indexes

    SerializeMathHuge <boolean:true> | If "infinite" (or negative-infinite) numbers should
    be serialized as `math.huge`. (uses the `math` global, as opposed to just a direct data
    type) If false, "`1/0`" or "`-1/0`" will be serialized, which is supported on all
    target Lua environments

]]

local function LuaEncode(inputTable, options)
    options = options or {}

    CheckType(inputTable, "inputTable", "table")
    CheckType(options, "options", "table")

    CheckType(options.Prettify, "options.Prettify", "boolean", "nil")
    CheckType(options.PrettyPrinting, "options.PrettyPrinting", "boolean", "nil") -- Alias for `Options.Prettify`
    CheckType(options.IndentCount, "options.IndentCount", "number", "nil")
    CheckType(options.InsertCycles, "options.InsertCycles", "boolean", "nil")
    CheckType(options.OutputWarnings, "options.OutputWarnings", "boolean", "nil")
    CheckType(options.FunctionsReturnRaw, "options.FunctionsReturnRaw", "boolean", "nil")
    CheckType(options.UseInstancePaths, "options.UseInstancePaths", "boolean", "nil")
    CheckType(options.UseFindFirstChild, "options.UseFindFirstChild", "boolean", "nil")
    CheckType(options.SerializeMathHuge, "options.SerializeMathHuge", "boolean", "nil")
    CheckType(options.DisableNilParentHandler, "options.DisableNilParentHandler", "boolean", "nil")
    CheckType(options.IsArray, "options.IsArray", "boolean", "nil")

    CheckType(options._StackLevel, "options._StackLevel", "number", "nil")
    CheckType(options._VisitedTables, "options._VisitedTables", "table", "nil")
    CheckType(options._SharedTableLarpAsRegTable, "options._SharedTableLarpAsRegTable", "boolean", "nil")

    local Prettify = (options.Prettify == nil and options.PrettyPrinting == nil and false) or
        (options.Prettify ~= nil and options.Prettify) or (options.PrettyPrinting and options.PrettyPrinting)
    local IndentCount = options.IndentCount or (Prettify and 4) or 0
    local InsertCycles = (options.InsertCycles == nil and false) or options.InsertCycles
    local OutputWarnings = (options.OutputWarnings == nil and true) or options.OutputWarnings
    local UseInstancePaths = (options.UseInstancePaths == nil and true) or options.UseInstancePaths
    local DisableNilParentHandler = options.DisableNilParentHandler or false
    local SerializeMathHuge = (options.SerializeMathHuge == nil and true) or options.SerializeMathHuge
    local IsArray = (options.IsArray == nil and false) or options.IsArray

    local StackLevelOpt = options._StackLevel or 1
    local VisitedTables = options._VisitedTables or {} -- [Ref: table] = true
    local SharedTableLarpAsRegTable = options._SharedTableLarpAsRegTable or false
    local DidInsertNilFunction = options._DidInsertNilFunction or false

    -- Lazy serialization reference values
    local PositiveInf = (SerializeMathHuge and "math.huge") or "1/0"
    local NegativeInf = (SerializeMathHuge and "-math.huge") or "-1/0"
    local NewEntryString = (Prettify and "\n") or ""
    local CodegenNewline = (Prettify and "\n") or " "
    local ValueSeperator = (Prettify and ", ") or ","
    local BlankSeperator = (Prettify and " ") or ""
    local EqualsSeperator = (Prettify and " = ") or "="

    local StackLevel = StackLevelOpt

    -- For pretty printing we need to keep track of the current stack level, then repeat IndentString by that count
    local IndentStringBase = string_rep(" ", IndentCount)

    -- Calculated in the walk loop, based on the current StackLevel
    local IndentString = nil
    local EndingIndentString = nil

    --IndentString = (Prettify and string_rep(IndentString, StackLevel)) or IndentString
    --local EndingIndentString = (#IndentString > 0 and string_sub(IndentString, 1, -IndentCount - 1)) or ""

    -- For number key values, we want to explicitly serialize the index num ONLY when it needs to be
    local KeyNumIndex = 1

    -- Cases for encoding values, then end setup. Functions are all expected to return a (EncodedKey: string, EncloseInBrackets: boolean)
    local TypeCases = {}
    do
        local function TypeCase(typeName, value, ...)
            local EncodedValue = TypeCases[typeName](value, false, ...) -- False to label as NOT `isKey`
            return EncodedValue
        end

        local function Args(...)
            local EncodedValues = {}

            for _, Arg in next, { ... } do
                EncodedValues[#EncodedValues + 1] = TypeCase(
                    Type(Arg),
                    Arg
                )
            end

            return table_concat(EncodedValues, ValueSeperator)
        end

        -- For Roblox's different `Params` data types
        local function Params(newData, params)
            return "(function(p, t) for n, v in next, t do p[n] = v end return p end)(" ..
                table_concat({ newData, TypeCase("table", params) }, ValueSeperator) ..
                ")"
        end

        TypeCases["number"] = function(value, isKey)
			-- If the number isn't the current real index of the table, we DO want to
			-- explicitly define it in the serialization no matter what for accuracy
			if isKey and value == KeyNumIndex then
				-- ^^ What's EXPECTED unless otherwise explicitly defined, if so, return no encoded num
				KeyNumIndex = KeyNumIndex + 1
				return nil, true
			end

			-- Lua's internal `tostring` handling will denote positive/negativie-infinite number TValues as "inf", which
			-- makes certain numbers not encode properly. We also just want to make the output precise
			if value == 1 / 0 then
				return PositiveInf
			elseif value == -1 / 0 then
				return NegativeInf
			elseif value == math.pi then
				return "math.pi"
			end

			-- Provided by felixdm
			local NumberPacked = string_pack(">n", value) -- gameguy is a boss
			local CorrectedNumber = NumberCorrection[NumberPacked]
			if CorrectedNumber then
				return CorrectedNumber
			end

			if value ~= value then
				return string_format(
					'(string.unpack(">n", "\\%*\\%*\\%*\\%*\\%*\\%*\\%*\\%*"))',
					string_byte(NumberPacked, 1, 8)
				)
			end

			-- Return fixed-formatted precision num
			return string_format("%.14g", value)
		end

        TypeCases["string"] = function(value, isKey)
            if isKey and not LuaKeywords[value] and string_match(value, DirectIndexPat) then
                -- Doesn't need full string def
                return value, true
            end

            return SerializeString(value)
        end

        -- This is NOT used for recursive table serialization, only table-as-key values and Roblox data types that use tables as
        -- arguments for constructor functions
        TypeCases["table"] = function(value, isKey, stLarpAsRegTable)
            -- Primarily for tables-as-keys
            if VisitedTables[value] and OutputWarnings then
                return "{--[[LuaEncode: Duplicate reference]]}"
            end

            local NewOptions = setmetatable({}, { __index = options })
            do
                NewOptions.Prettify = (isKey and false) or Prettify
                NewOptions.IndentCount = (isKey and ((not Prettify and IndentCount) or 1)) or IndentCount
                NewOptions._StackLevel = (isKey and 1) or StackLevel + 1
                NewOptions._VisitedTables = VisitedTables
                NewOptions._SharedTableLarpAsRegTable = (not isKey and stLarpAsRegTable)
                NewOptions.IsArray = false
                NewOptions._DidInsertNilFunction = DidInsertNilFunction
            end

            local Result, Inserted = LuaEncode(value, NewOptions)
            if Inserted then
                DidInsertNilFunction = true
            end

            return Result
        end

        TypeCases["boolean"] = function(value)
            return value and "true" or "false"
        end

        TypeCases["nil"] = function(value)
            return "nil"
        end

        TypeCases["thread"] = function(value)
			return "task.spawn(function() end)"
		end

        TypeCases["function"] = function(value)
			-- We can't serialize functions so we just return a comment block with function information
			local FunctionName, ArgumentCount, VarArg, Line = debug.info(value, "nal")

			local Arguments = {}
			for Index = 1, ArgumentCount do
				Arguments[Index] = string_format("arg%d", Index)
			end

			return string_format(
				[[function(%s)%s%s%s%s%sreturn%send]],
				`{table_concat(Arguments, ", ")}{VarArg and `{Arguments[1] and ", " or ""}...` or ""}`,

				`{CodegenNewline}{IndentString}{IndentStringBase}-- Name: {FunctionName == "" and "Anonymous Function" or FunctionName} | Line: {Line}`,

				`{CodegenNewline}{IndentString}{IndentStringBase}-- {islclosure(value) and `Upvalues: {#debug.getupvalues(
					value
				)}` or "Upvalues: N/A (C Closure)"}`,

				`{CodegenNewline}{IndentString}{IndentStringBase}-- `
					.. (
						getfunctionhash
							and `{islclosure(value) and `Function Hash: {getfunctionhash(value)}` or "Function Hash: N/A (C Closure)"}`
						or "Function Hash: N/A (getfunctionhash == nil)"
					),

				OutputWarnings
						and `{CodegenNewline}{IndentString}{IndentStringBase}-- LuaEncode: Unable to serialize function`
					or "",

				`{CodegenNewline}{IndentString}{IndentStringBase}`,
				`{CodegenNewline}{IndentString}`
			)
		end

        ---------- ROBLOX CUSTOM DATA TYPES BELOW ----------

        TypeCases["Axes"] = function(value)
            local EncodedArgs = {}
            local EnumValues = {
                ["Enum.Axis.X"] = value.X,
                ["Enum.Axis.Y"] = value.Y,
                ["Enum.Axis.Z"] = value.Z,
            }

            for EnumValue, IsEnabled in next, EnumValues do
                if IsEnabled then
                    EncodedArgs[#EncodedArgs + 1] = EnumValue
                end
            end

            return "Axes.new(" .. table_concat(EncodedArgs, ValueSeperator) .. ")"
        end

        TypeCases["BrickColor"] = function(value)
            -- BrickColor.Number (Its enum ID) will be slightly more efficient in all cases in deser,
            -- so we'll use it if Options.Prettify is false
            return "BrickColor.new(" ..
                ((Prettify and TypeCase("string", value.Name)) or value.Number) ..
                ")"
        end

        TypeCases["CFrame"] = function(value)
            return "CFrame.new(" .. Args(value:components()) .. ")"
        end

        TypeCases["CatalogSearchParams"] = function(value)
            return Params("CatalogSearchParams.new()", {
                SearchKeyword = value.SearchKeyword,
                MinPrice = value.MinPrice,
                MaxPrice = value.MaxPrice,
                SortType = value.SortType,             -- EnumItem
                CategoryFilter = value.CategoryFilter, -- EnumItem
                BundleTypes = value.BundleTypes,       -- table
                AssetTypes = value.AssetTypes          -- table
            })
        end

        TypeCases["Color3"] = function(value)
            return "Color3.new(" .. Args(value.R, value.G, value.B) .. ")"
        end

        TypeCases["ColorSequence"] = function(value)
            return "ColorSequence.new(" .. TypeCase("table", value.Keypoints) .. ")"
        end

        TypeCases["ColorSequenceKeypoint"] = function(value)
            return "ColorSequenceKeypoint.new(" .. Args(value.Time, value.Value) .. ")"
        end

        TypeCases["DateTime"] = function(value)
            return "DateTime.fromUnixTimestamp(" .. value.UnixTimestamp .. ")"
        end

        -- Properties seem to throw an error on index if the scope isn't a Studio plugin, so we're
        -- directly getting values! (so fun!!!!)
        TypeCases["DockWidgetPluginGuiInfo"] = function(value)
            -- e.g.: "InitialDockState:Right InitialEnabled:0 InitialEnabledShouldOverrideRestore:0 FloatingXSize:0 FloatingYSize:0 MinWidth:0 MinHeight:0"
            local ValueString = tostring(value)

            return "DockWidgetPluginGuiInfo.new(" ..
                Args(
                -- InitialDockState (Enum.InitialDockState)
                    Enum.InitialDockState[string_match(ValueString, "InitialDockState:(%w+)")],    -- Enum.InitialDockState.Right
                    -- InitialEnabled and InitialEnabledShouldOverrideRestore (boolean as number; `0` or `1`)
                    string_match(ValueString, "InitialEnabled:(%w+)") == "1",                      -- false
                    string_match(ValueString, "InitialEnabledShouldOverrideRestore:(%w+)") == "1", -- false
                    -- FloatingXSize/FloatingYSize (numbers)
                    tonumber(string_match(ValueString, "FloatingXSize:(%w+)")),                    -- 0
                    tonumber(string_match(ValueString, "FloatingYSize:(%w+)")),                    -- 0
                    -- MinWidth/MinHeight (numbers)
                    tonumber(string_match(ValueString, "MinWidth:(%w+)")),                         -- 0
                    tonumber(string_match(ValueString, "MinHeight:(%w+)"))                         -- 0
                ) ..
                ")"
        end

        -- e.g. `Enum.UserInputType`
        TypeCases["Enum"] = function(value)
            local ValueString = tostring(value)

            if string_match(ValueString, DirectIndexPat) then
                return "Enum." .. ValueString
            end
            return "Enum[" .. SerializeString(ValueString) .. "]"
        end

        -- e.g. `Enum.UserInputType.Gyro`
        TypeCases["EnumItem"] = function(value)
            local EnumTypeStr = TypeCase("Enum", value.EnumType)
            local EnumName = value.Name

            if string_match(EnumName, DirectIndexPat) then
                return EnumTypeStr .. "." .. value.Name
            end
            return EnumTypeStr .. "[" .. SerializeString(EnumName) .. "]"
        end

        -- i.e. the `Enum` global return
        TypeCases["Enums"] = function(value)
            return "Enum"
        end

        TypeCases["Faces"] = function(value)
            local EncodedArgs = {}
            local EnumValues = {
                ["Enum.NormalId.Top"] = value.Top, -- These return bools
                ["Enum.NormalId.Bottom"] = value.Bottom,
                ["Enum.NormalId.Left"] = value.Left,
                ["Enum.NormalId.Right"] = value.Right,
                ["Enum.NormalId.Back"] = value.Back,
                ["Enum.NormalId.Front"] = value.Front,
            }

            for EnumValue, IsEnabled in next, EnumValues do
                if IsEnabled then
                    EncodedArgs[#EncodedArgs + 1] = EnumValue
                end
            end

            return "Faces.new(" .. table_concat(EncodedArgs, ValueSeperator) .. ")"
        end

        TypeCases["FloatCurveKey"] = function(value)
            return "FloatCurveKey.new(" .. Args(value.Time, value.Value, value.Interpolation) .. ")"
        end

        TypeCases["Font"] = function(value)
            return "Font.new(" .. Args(value.Family, value.Weight, value.Style) .. ")"
        end

        -- Instance refs can be evaluated to their paths (optional), but if parented to
        -- nil or some DataModel not under `game`, it'll just return nil
        TypeCases["Instance"] = function(value)
			if UseInstancePaths then
				local InstancePath, NilFunctionInserted = GetFullPath(value, {
					DisableNilParentHandler = DisableNilParentHandler,
					OmitNilFunctionGetterCodeGeneration = true
				})

				if NilFunctionInserted then
					DidInsertNilFunction = true
				end

				if InstancePath then
					return InstancePath
				end

				-- ^^ Now, if the path isn't accessable, falls back to the return below anyway
			end

			return "nil"
				.. BlankSeperator
				.. CommentBlock("Instance.new(" .. TypeCase("string", value.ClassName) .. ")")
		end

        TypeCases["NumberRange"] = function(value)
            return "NumberRange.new(" .. Args(value.Min, value.Max) .. ")"
        end

        TypeCases["NumberSequence"] = function(value)
            return "NumberSequence.new(" .. TypeCase("table", value.Keypoints) .. ")"
        end

        TypeCases["NumberSequenceKeypoint"] = function(value)
            return "NumberSequenceKeypoint.new(" .. Args(value.Time, value.Value, value.Envelope) .. ")"
        end

        TypeCases["OverlapParams"] = function(value)
            return Params("OverlapParams.new()", {
                FilterDescendantsInstances = value.FilterDescendantsInstances,
                FilterType = value.FilterType,
                MaxParts = value.MaxParts,
                CollisionGroup = value.CollisionGroup,
                RespectCanCollide = value.RespectCanCollide
            })
        end

        TypeCases["Path2DControlPoint"] = function(value)
            return "Path2DControlPoint.new(" .. Args(value.Position, value.LeftTangent, value.RightTangent) .. ")"
        end

        TypeCases["PathWaypoint"] = function(value)
            return "PathWaypoint.new(" .. Args(value.Position, value.Action, value.Label) .. ")"
        end

        TypeCases["PhysicalProperties"] = function(value)
            return "PhysicalProperties.new(" ..
                Args(
                    value.Density,
                    value.Friction,
                    value.Elasticity,
                    value.FrictionWeight,
                    value.ElasticityWeight
                ) ..
                ")"
        end

        TypeCases["Random"] = function()
            return "Random.new()"
        end

        TypeCases["Ray"] = function(value)
            return "Ray.new(" .. Args(value.Origin, value.Direction) .. ")"
        end

        TypeCases["RaycastParams"] = function(value)
            return Params("RaycastParams.new()", {
                FilterDescendantsInstances = value.FilterDescendantsInstances,
                FilterType = value.FilterType,
                IgnoreWater = value.IgnoreWater,
                CollisionGroup = value.CollisionGroup,
                RespectCanCollide = value.RespectCanCollide
            })
        end

        TypeCases["Rect"] = function(value)
            return "Rect.new(" .. Args(value.Min, value.Max) .. ")"
        end

        -- Roblox doesn't provide direct read properties for min/max on `Region3`, but they do on Region3int16..
        TypeCases["Region3"] = function(value)
            local ValuePos = value.CFrame.Position
            local ValueSize = 0.5 * value.Size

            return "Region3.new(" ..
                Args(
                    ValuePos - ValueSize, -- Minimum
                    ValuePos + ValueSize  -- Maximum
                ) ..
                ")"
        end

        TypeCases["Region3int16"] = function(value)
            return "Region3int16.new(" .. Args(value.Min, value.Max) .. ")"
        end

        TypeCases["TweenInfo"] = function(value)
            return "TweenInfo.new(" ..
                Args(
                    value.Time,
                    value.EasingStyle,
                    value.EasingDirection,
                    value.RepeatCount,
                    value.Reverses,
                    value.DelayTime
                ) ..
                ")"
        end

        TypeCases["RotationCurveKey"] = function(value)
            return "RotationCurveKey.new(" .. Args(value.Time, value.Value, value.Interpolation) .. ")"
        end

        TypeCases["UDim"] = function(value)
            return "UDim.new(" .. Args(value.Scale, value.Offset) .. ")"
        end

        TypeCases["UDim2"] = function(value)
            return "UDim2.new(" ..
                Args(
                    value.X.Scale,
                    value.X.Offset,
                    value.Y.Scale,
                    value.Y.Offset
                ) ..
                ")"
        end

        TypeCases["Vector2"] = function(value)
            return "Vector2.new(" .. Args(value.X, value.Y) .. ")"
        end

        TypeCases["Vector2int16"] = function(value)
            return "Vector2int16.new(" .. Args(value.X, value.Y) .. ")"
        end

        TypeCases["Vector3"] = function(value)
            return "Vector3.new(" .. Args(value.X, value.Y, value.Z) .. ")"
        end

        TypeCases["Vector3int16"] = function(value)
            return "Vector3int16.new(" .. Args(value.X, value.Y, value.Z) .. ")"
        end

        TypeCases["buffer"] = function(value)
            return "buffer.fromstring(" .. SerializeString(buffer.tostring(value)) .. ")"
        end

        TypeCases["SharedTable"] = function(value, isKey)
            local StClone = {}
            -- Will still compile in vanilla Lua if we do it this way. We should probably create a deep clone
            -- of the current state of the table regardless
            for Key, Value in SharedTable.clone(value, not SharedTableLarpAsRegTable) do
                StClone[Key] = Value
            end

            local StCloneStr = TypeCases["table"](StClone, isKey, true) -- 3rd arg is stLarpAsRegTable
            if SharedTableLarpAsRegTable then
                return StCloneStr
            end
            return table_concat({ "SharedTable.new(", StCloneStr, ")" })
        end

        TypeCases["userdata"] = function(value)
            if getmetatable(value) ~= nil then -- Has mt
                return "newproxy(true)"
            else
                return "newproxy()" -- newproxy() defaults to false (no mt)
            end
        end
    end

    -- Setup for final output, which will be concat together
    local Output = {}

    local TablePointer = inputTable
    local NextKey = nil     -- Used with TableStack so the TablePointer loop knows where to continue from upon stack pop
    local IsNewTable = true -- Used with table stack push/pop to identify when an opening curly brace should be added

    -- Stack array for table depth
    local TableStack = {}                   -- [Depth: number] = {TablePointer: table, NextKey: any, KeyNumIndex: number}
    local RefMaps = { [TablePointer] = "" } -- [Ref: table] = ".example["ref path"]'
    local CycleMaps = {}                    -- ['.example["ref path"]'] = '.another["ref path"]'

    if IsArray then
        NextKey = 1
    end

    while TablePointer do
        -- Update StackLevel for formatting
        StackLevel = StackLevelOpt + #TableStack
        IndentString = (Prettify and string_rep(IndentStringBase, StackLevel)) or IndentStringBase
        EndingIndentString = (#IndentString > 0 and string_sub(IndentString, 1, -IndentCount - 1)) or ""
        
        local HasNextValue = (IsArray and NextKey < TablePointer["n"]) or (not IsArray and next(TablePointer, NextKey) ~= nil)
        
        -- Only append an opening brace to the table if this isn't just a continution up the stack
        if IsNewTable then
            Output[#Output + 1] = "{"
        elseif not HasNextValue then -- Formatting for the next entry still needs to be added like any other value
            Output[#Output + 1] = NewEntryString .. EndingIndentString
        else
            Output[#Output + 1] = ","
        end

        VisitedTables[TablePointer] = true

        -- Just because of control flow restrictions with Lua compatibility
        local SkipStackPop = false

        local function WalkTable(Key, Value)
            local KeyType, ValueType = Type(Key), Type(Value)
            local ValueIsTable = ValueType == "table"
            local KeyTypeCase, ValueTypeCase = TypeCases[KeyType], TypeCases[ValueType]

            Output[#Output + 1] = NewEntryString .. IndentString

            if KeyTypeCase and ValueTypeCase then
                local ValueWasEncoded = false -- Keeping track of this for adding a "," to the output if needed

                -- Evaluate output for key
                local KeyEncodedSuccess, EncodedKeyOrError, DontEncloseKeyInBrackets = pcall(KeyTypeCase, Key,
                    true) -- The `true` represents if it's a key or not, here it is

                -- Evaluate output for value, ignoring 2nd arg (`DontEncloseInBrackets`) because this isn't the key
                local ValueEncodedSuccess, EncodedValueOrError
                if not ValueIsTable then
                    ValueEncodedSuccess, EncodedValueOrError = pcall(ValueTypeCase, Value, false)
                end

                -- Ignoring `if EncodedKeyOrError` because the key doesn't actually need to ALWAYS
                -- be explicitly encoded, like if it's a number of the current key index!
                if KeyEncodedSuccess and (ValueIsTable or (ValueEncodedSuccess and EncodedValueOrError)) then
                    -- Append explicit key if necessary
                    if EncodedKeyOrError then
                        if DontEncloseKeyInBrackets then
                            Output[#Output + 1] = EncodedKeyOrError
                        else
                            Output[#Output + 1] = table_concat({ "[", EncodedKeyOrError, "]" })
                        end

                        Output[#Output + 1] = EqualsSeperator
                    end

                    -- Of course, recursive tables are handled differently and use the stack system
                    if ValueIsTable then
                        local IndexPath
                        if InsertCycles and KeyIndexTypes[KeyType] and RefMaps[TablePointer] then
                            if KeyType == "string" and not LuaKeywords[Key] and string_match(Key, DirectIndexPat) then
                                IndexPath = "." .. Key
                            else
                                local EncodedKeyAsValue = TypeCases[KeyType](Key)
                                IndexPath = table_concat({ "[", EncodedKeyAsValue, "]" })
                            end
                        end

                        if not VisitedTables[Value] then
                            if IndexPath then
                                RefMaps[Value] = RefMaps[TablePointer] .. IndexPath
                            end

                            TableStack[#TableStack + 1] = { TablePointer, Key, KeyNumIndex, IsArray }

                            TablePointer = Value
                            NextKey = nil
                            KeyNumIndex = 1
                            IsArray = false -- Nested tables are not treated as arrays with 'n' field

                            IsNewTable = true
                            SkipStackPop = true

                            return false -- break
                        else
                            EncodedValueOrError = string_format(
                                "{%s}",
                                (OutputWarnings and "--[[LuaEncode: Duplicate reference]]") or ""
                            )

                            if IndexPath then
                                CycleMaps[IndexPath] = RefMaps[Value]
                            end
                        end
                    end

                    -- Append value like normal
                    Output[#Output + 1] = EncodedValueOrError

                    ValueWasEncoded = true
                elseif OutputWarnings then -- Then `Encoded(Key/Value)OrError` is the error msg
                    -- ^^ Then either the key or value wasn't properly checked or encoded, and there
                    -- was an error we need to log!
                    local ErrorMessage = string_format(
                        "LuaEncode: Failed to serialize %s of data type %s: %s",
                        (not KeyEncodedSuccess and "key") or (not ValueEncodedSuccess and "value") or "key/value",
                        ValueType,
                        (not KeyEncodedSuccess and SerializeString(EncodedKeyOrError)) or
                        (not ValueEncodedSuccess and SerializeString(EncodedValueOrError)) or
                        "(Failed to get error message)"
                    )

                    Output[#Output + 1] = CommentBlock(ErrorMessage)
                end

                local HasNextValue = (IsArray and Key < TablePointer["n"]) or (not IsArray and next(TablePointer, Key) ~= nil)
                if not HasNextValue then
                    -- If there isn't another value after the current index, add ending formatting
                    Output[#Output + 1] = NewEntryString .. EndingIndentString
                elseif ValueWasEncoded then
                    Output[#Output + 1] = ","
                end
            else
                -- Data type is unimplemented

                -- Dtc
                local KeyTostring = (KeyType == "userdata" and "userdata") or
                    tostring(Key)
                local ValueTostring = (ValueType == "userdata" and "userdata") or
                    tostring(Value)

                Output[#Output + 1] = CommentBlock(BlankSeperator ..
                    KeyType .. "(" .. SerializeString(KeyTostring) .. ")" ..
                    ":" .. BlankSeperator ..
                    ValueType .. "(" .. SerializeString(ValueTostring) .. ")" ..
                    BlankSeperator)

                local HasNextValue = (IsArray and Key < TablePointer["n"]) or (not IsArray and next(TablePointer, Key) ~= nil)
                if not HasNextValue then
                    Output[#Output + 1] = NewEntryString .. EndingIndentString
                end
            end

            return true
        end

        if IsArray then
            -- When returning from a nested table, continue from NextKey + 1 instead of 1
            local StartIndex = IsNewTable and 1 or (NextKey + 1)
            for Index = StartIndex, TablePointer["n"] do
                local Success = WalkTable(Index, rawget(TablePointer, Index))
                if not Success then
                    break
                end
            end
        else
            for Key, Value in next, TablePointer, NextKey do
                local Success = WalkTable(Key, Value)
                if not Success then
                    break
                end
            end
        end

        -- Vanilla Lua control flow is fun
        if not SkipStackPop then
            if not Prettify and IndentCount > 0 then
                Output[#Output + 1] = IndentString
            end
            Output[#Output + 1] = "}"

            if #TableStack > 0 then
                local TableUp = TableStack[#TableStack]
                TableStack[#TableStack] = nil -- Pop off the table stack

                TablePointer, NextKey, KeyNumIndex, IsArray = TableUp[1], TableUp[2], TableUp[3], TableUp[4]
                IsNewTable = false
            else
                break
            end
        end
    end

    if InsertCycles then
        local CycleMapsOut = {}
        for CycleIndex, CycleMap in next, CycleMaps do
            CycleMapsOut[#CycleMapsOut + 1] = IndentString ..
                "t" .. CycleIndex .. EqualsSeperator .. "t" .. CycleMap .. CodegenNewline
        end

        if #CycleMapsOut > 0 then
            return table_concat({ "(function(t)", NewEntryString, table_concat(CycleMapsOut), NewEntryString,
                IndentString, "return t", CodegenNewline, "end)(", table_concat(Output), ")" }), DidInsertNilFunction
        end
    end

    return table_concat(Output), DidInsertNilFunction
end

return LuaEncode
end

MODULES.Main = function()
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
end

SRC.Outgoing = [=[
local function CreateLookupTable(table)
	local LookupTable = {}
	for _, Method in next, table do
		LookupTable[Method] = true
	end
	return LookupTable
end

local NamecallMethods = CreateLookupTable({
	"FireServer",
	"InvokeServer",
	"Fire",
	"Invoke",
	"fireServer",
	"invokeServer",
	"fire",
	"invoke",
})
local AllowedClassNames = CreateLookupTable({ "RemoteEvent", "RemoteFunction", "UnreliableRemoteEvent", "BindableEvent", "BindableFunction" })

--[[
	Returns the calling function via `debug.info`

	@return `function | nil` The calling function or nil if not found.
]]
local function getcallingfunction()
	local BaseLevel = if wax.shared.ExecutorSupport["oth"].IsWorking then 2 else 4

	for i = BaseLevel, 10 do
		local Function, Source = debug.info(i, "fs")
		if not Function or not Source then
			break
		end

		if Source == "[C]" then
			continue
		end

		return Function
	end

	return debug.info(BaseLevel, "f")
end

--[[
	Returns the calling line of the script that called the function via `debug.info`

	@return number Returns the line number of the calling script.
]]
local function getcallingline()
	local BaseLevel = if wax.shared.ExecutorSupport["oth"].IsWorking then 2 else 4

	for i = BaseLevel, 10 do
		local Source, Line = debug.info(i, "sl")
		if not Source then
			break
		end

		if Source == "[C]" then
			continue
		end

		return Line
	end

	return debug.info(BaseLevel, "l")
end

--[[
	Returns the calling source of the script that called the function via `debug.info`

	@return string Returns the source of the calling script.
]]
local function getcallingsource()
	local BaseLevel = if wax.shared.ExecutorSupport["oth"].IsWorking then 2 else 4

	for i = BaseLevel, 10 do
		local Source = debug.info(i, "s")
		if not Source then
			break
		end

		if Source == "[C]" then
			continue
		end

		return Source
	end

	return debug.info(BaseLevel, "s")
end

-- metamethod hooks
wax.shared.NamecallHook = wax.shared.Hooking.HookMetaMethod(game, "__namecall", function(...)
	local self = ...
	local Method = getnamecallmethod()

	if
		NamecallMethods[Method]
		and typeof(self) == "Instance"
		and AllowedClassNames[self.ClassName]
		and not rawequal(self, wax.shared.Communicator)
		and not rawequal(self, wax.shared.ActorCommunicator)
		and not wax.shared.ShouldIgnore(self, getcallingscript())
	then
		local Log = wax.shared.Logs.Outgoing[self]
		if not Log then
			Log = wax.shared.NewLog(self, "Outgoing", Method, getcallingscript())
		end

		local Info = {
			Arguments = table.pack(select(2, ...)),
			Origin = getcallingscript(),
			Function = getcallingfunction(),
			Line = getcallingline(),
			Source = getcallingsource(),
			IsExecutor = checkcaller(),
		}

		if Log.Blocked then
			if wax.shared.SaveManager:GetState("LogBlockedRemotes", false) then
				Info.Blocked = true
				Log:Call(Info)
			end

			return
		elseif not Log.Ignored then
			Log:Call(Info)
			-- For RemoteFunction return value (ex: local result = RemoteFunction:InvokeServer())
			if self.ClassName == "RemoteFunction" and (Method == "InvokeServer" or Method == "invokeServer") then
				Log = wax.shared.Logs.Incoming[self]
				if not Log then
					Log = wax.shared.NewLog(self, "Incoming", Method, getcallingscript())
				end

				if Log.Blocked then
					if wax.shared.SaveManager:GetState("LogBlockedRemotes", false) then
						Log:Call({
							Arguments = table.pack(),
							Origin = getcallingscript(),
							Function = getcallingfunction(),
							Line = getcallingline(),
							Source = getcallingsource(),
							IsExecutor = checkcaller(),
							OriginalInvokeArgs = table.pack(select(2, ...)),
							Blocked = true,
						})
					end

					return
				end

				local Result = table.pack(wax.shared.NamecallHook(...))
				if not Log.Ignored then
					local RFResultInfo = {
						Arguments = Result,
						Origin = getcallingscript(),
						Function = getcallingfunction(),
						Line = getcallingline(),
						Source = getcallingsource(),
						IsExecutor = checkcaller(),
						OriginalInvokeArgs = table.pack(select(2, ...)),
					}
					Log:Call(RFResultInfo)
				end

				return table.unpack(Result, 1, Result.n)
			end
		end
	end

	return wax.shared.NamecallHook(...)
end)

-- function hooks
local FunctionsToHook
do
	local BindableFunction = Instance.new("BindableFunction")
	local BindableEvent = Instance.new("BindableEvent")

	local RemoteFunction = Instance.new("RemoteFunction")
	local RemoteEvent = Instance.new("RemoteEvent")
	local UnreliableRemoteEvent = Instance.new("UnreliableRemoteEvent")

	FunctionsToHook = {
		BindableFunction.Invoke,
		BindableEvent.Fire,

		RemoteFunction.InvokeServer,
		RemoteEvent.FireServer,
		UnreliableRemoteEvent.FireServer,
	}

	BindableFunction:Destroy()
	BindableEvent:Destroy()

	RemoteFunction:Destroy()
	RemoteEvent:Destroy()
	UnreliableRemoteEvent:Destroy()
end

for _, Function in next, FunctionsToHook do
	local Method = debug.info(Function, "n")

	wax.shared.Hooks[Function] = wax.shared.Hooking.HookFunction(Function, function(...)
		local self = ...

		if
			typeof(self) == "Instance"
			and AllowedClassNames[self.ClassName]
			and not rawequal(self, wax.shared.Communicator)
			and not wax.shared.ShouldIgnore(self, getcallingscript())
		then
			local Log = wax.shared.Logs.Outgoing[self]
			if not Log then
				Log = wax.shared.NewLog(self, "Outgoing", Method, getcallingscript())
			end

			local Info = {
				Arguments = table.pack(select(2, ...)),
				Origin = getcallingscript(),
				Function = getcallingfunction(),
				Line = getcallingline(),
				Source = getcallingsource(),
				IsExecutor = checkcaller(),
			}

			if Log.Blocked then
				if wax.shared.SaveManager:GetState("LogBlockedRemotes", false) then
					Info.Blocked = true
					Log:Call(Info)
				end

				return
			elseif not Log.Ignored then
				Log:Call(Info)
				-- For RemoteFunction return value (ex: local result = RemoteFunction:InvokeServer())
				if self.ClassName == "RemoteFunction" and (Method == "InvokeServer" or Method == "invokeServer") then
					Log = wax.shared.Logs.Incoming[self]
					if not Log then
						Log = wax.shared.NewLog(self, "Incoming", Method, getcallingscript())
					end

					if Log.Blocked then
						if wax.shared.SaveManager:GetState("LogBlockedRemotes", false) then
							Log:Call({
								Arguments = table.pack(),
								Origin = getcallingscript(),
								Function = getcallingfunction(),
								Line = getcallingline(),
								Source = getcallingsource(),
								IsExecutor = checkcaller(),
								OriginalInvokeArgs = table.pack(select(2, ...)),
								Blocked = true,
							})
						end

						return
					end

					local Result = table.pack(wax.shared.Hooks[Function](...))
					if not Log.Ignored then
						local RFResultInfo = {
							Arguments = Result,
							Origin = getcallingscript(),
							Function = getcallingfunction(),
							Line = getcallingline(),
							Source = getcallingsource(),
							IsExecutor = checkcaller(),
							OriginalInvokeArgs = table.pack(select(2, ...)),
						}
						Log:Call(RFResultInfo)
					end

					return table.unpack(Result, 1, Result.n)
				end
			end
		end

		return wax.shared.Hooks[Function](...)
	end)
end
]=]

MODULES.Pagination = function()
--[[

Pagination Module
made by deivid and turned into module by upio

]]

local Pagination = {}
Pagination.__index = Pagination

function Pagination.new(Options: {
	TotalItems: number,
	ItemsPerPage: number,
	CurrentPage: number?,
	SiblingCount: number?,
})
	return setmetatable({
		TotalItems = Options.TotalItems,
		ItemsPerPage = Options.ItemsPerPage,
		CurrentPage = Options.CurrentPage or 1,
		SiblingCount = Options.SiblingCount or 2,
	}, Pagination)
end

function Pagination:GetInfo()
	local TotalPages = math.ceil(self.TotalItems / self.ItemsPerPage)

	return {
		TotalItems = self.TotalItems,
		ItemsPerPage = self.ItemsPerPage,
		CurrentPage = self.CurrentPage,
		TotalPages = TotalPages,
	}
end

function Pagination:SetItemsPerPage(max: number)
	self.ItemsPerPage = max
end

function Pagination:GetIndexRanges(Page: number?)
	Page = Page or self.CurrentPage

	local TotalPages = math.ceil(self.TotalItems / self.ItemsPerPage)
	if TotalPages == 0 then
		return 1, 0
	end
	assert(
		Page <= TotalPages,
		"Attempted to get invalid page out of range, got " .. Page .. " but max is " .. TotalPages
	)

	local Start = (((Page or self.CurrentPage) - 1) * self.ItemsPerPage) + 1
	local End = Start + (self.ItemsPerPage - 1)

	return Start, End
end

function Pagination:SetPage(Page: number)
	local TotalPages = math.ceil(self.TotalItems / self.ItemsPerPage)
	if TotalPages == 0 then
		self.CurrentPage = 1
		return
	end
	assert(Page <= TotalPages, "Attempted to set page out of range, got " .. Page .. " but max is " .. TotalPages)

	self.CurrentPage = Page
end

function Pagination:Update(TotalItems: number?, ItemsPerPage: number?)
	self.TotalItems = TotalItems or self.TotalItems
	self.ItemsPerPage = ItemsPerPage or self.ItemsPerPage
end

function Pagination:GetVisualInfo(Page: number?)
	Page = Page or self.CurrentPage

	local TotalPages = math.ceil(self.TotalItems / self.ItemsPerPage)
	if TotalPages == 0 then
		return {}
	end

	assert(
		Page <= TotalPages,
		"Attempted to get invalid page out of range, got " .. Page .. " but max is " .. TotalPages
	)

	local MaxButtons = 5 + self.SiblingCount * 2
	local Result = table.create(MaxButtons, "none")
	if TotalPages <= MaxButtons then
		for i = 1, TotalPages do
			Result[i] = i
		end
		return Result
	end

	local LeftSibling = math.max(Page - self.SiblingCount, 1)
	local RightSibling = math.min(Page + self.SiblingCount, TotalPages)

	local FakeLeft = LeftSibling > 2
	local FakeRight = RightSibling < TotalPages - 1

	local TotalPageNumbers = math.min(2 * self.SiblingCount + 5, TotalPages)
	local ItemCount = TotalPageNumbers - 2

	if not FakeLeft and FakeRight then
		for i = 1, ItemCount do
			Result[i] = i
		end
		Result[ItemCount + 1] = "ellipsis"
		Result[ItemCount + 2] = TotalPages
		--return MergeTables(LeftRange, "ellipsis", TotalPages)
		return Result
	elseif FakeLeft and not FakeRight then
		--local RightRange = CreateArray(TotalPages - ItemCount + 1, TotalPages)
		Result[1] = 1
		Result[2] = "ellipsis"

		local Index = 3
		for i = TotalPages - ItemCount + 1, TotalPages do
			Result[Index] = i
			Index += 1
		end

		return Result
	elseif FakeLeft and FakeRight then
		--local MiddleRange = CreateArray(LeftSibling, RightSibling)
		Result[1] = 1
		Result[2] = "ellipsis"
		local Index = 3

		for i = LeftSibling, RightSibling do
			Result[Index] = i
			Index += 1
		end

		Result[Index] = "ellipsis"
		Result[Index + 1] = TotalPages

		return Result
		--return MergeTables(1, "ellipsis", MiddleRange, "ellipsis", TotalPages)
	end

	--return CreateArray(1, TotalPages)
	for i = 1, TotalPages do
		Result[i] = i
	end
	return Result
end

return Pagination
end

MODULES.Plugins = function()
local Manager = {
    Registry = {
        Plugins = {},
        Errored = {},
        Interceptors = {
            Global = {},
            Instance = {}
        },
        UIHooks = {
            RemoteInfo = {
                Tabs = {},
                Open = {},
                Intercept = {}
            },
            ContextMenus = {
                RemoteList = {},
                CallList = {}
            },
            Spy = {
                RemoteList = {},
                CallList = {},
            },
            CodeGen = { Call = {}, Hook = {}, InstancePath = {} },
        },
    },
    HasInterceptors = false,
    HasCodeGenInterceptors = false,
    Initialized = false,
}

local Highlighter = need("Highlighter")
local Interface = need("Interface")
local UIHelper = need("Helper")
local CodeGen = need("Generator")

-- File Helper
local FileHelperUtil = need("FileHelper")

local PluginFiles = FileHelperUtil.new("Cobalt/Plugins")

-- Templates
local TemplatePluginData = {
    Name = "Untitled Plugin",
    Description = "No description provided.",
    Author = "N/A",
    Version = "0.0.0",
    Game = "*",
}

--[[
    Validates plugin data against a template.

    @param Data: The plugin data to validate.
    @param Template: The template to validate against.
    @return: The validated plugin data.
]]
local function Validate(Data, Template)
    local NewData = {}
    for Key, Value in Template do
        if Data[Key] == nil or typeof(Data[Key]) ~= typeof(Value) then
            NewData[Key] = Value
        else
            NewData[Key] = Data[Key]
        end
    end
    return NewData
end

-- Helpers
--[[
    Handles a plugin error.

    @param FilePath: The path to the plugin file.
    @param Error: The error message.
]]
local function PluginErrored(FilePath, Error)
    if #Manager.Registry.Errored == 0 then
        wax.shared.Sonner.error(`Failed to load plugin: {FilePath}.`)
    end

    local PluginIndex
    do
        for Idx, Plugin in Manager.Registry.Plugins do
            if Plugin.FilePath ~= FilePath then
                continue
            end

            PluginIndex = Idx
            break
        end
    end

    if PluginIndex then
        local PluginData = table.remove(Manager.Registry.Plugins, PluginIndex)
        for _, Callback in PluginData.UnloadCallbacks or {} do
            task.spawn(pcall, Callback)
        end

        table.insert(Manager.Registry.Errored, {
            FilePath = PluginData.FilePath,
            Name = PluginData.PluginData.Name,
            Author = PluginData.PluginData.Author,
            Version = PluginData.PluginData.Version,
            Error = Error,
        })
    else
        table.insert(Manager.Registry.Errored, {
            FilePath = FilePath,
            Error = Error,
        })
    end
end

--[[
    Creates a plugin environment for a plugin.

    @param FilePath: The path to the plugin file.
    @param PluginCallback: The plugin callback function.
    @param PluginThread: The plugin thread.
    @return: The plugin environment.
]]
local function CreatePluginEnvironement(FilePath: string, PluginCallback: (...any) -> (...any), PluginThread: thread)
    -- Setup global Cobalt table
    local Cobalt = {
        Sonner = wax.shared.Sonner,
        UI = { RemoteInfo = {}, ContextMenu = {} },
        Spy = {},
        CodeGen = {},
        ExecutorSupport = wax.shared.ExecutorSupport
    }
    
    -- Settings Proxy
    Cobalt.Settings = setmetatable({}, {
        __index = function(_, key)
            return wax.shared.SaveManager:GetState(key, false)
        end,
        __newindex = function(_, key, value)
            local Setting = wax.shared.Settings[key]
            if Setting and Setting.SetValue then
                Setting:SetValue(value)
            else
                wax.shared.SaveManager:SetState(key, value)
            end
        end
    })

    local CurrentPluginData = nil
    local CurrentPluginSettings = nil
    --[[
        Binds a callback to fire when this plugin is unloaded.

        @param Callback: The function to call on unload.
    ]]
    function Cobalt:BindToUnload(Callback: () -> ())
        for _, Plugin in Manager.Registry.Plugins do
            if Plugin.PluginData == CurrentPluginData then
                table.insert(Plugin.UnloadCallbacks, Callback)
                return
            end
        end
    end

    -- UI Functions
    --[[
        Gets the currently selected remote instance in the UI.

        @return: The selected remote instance and its type.
    ]]
    function Cobalt.UI:GetSelectedRemote()
        local Log = wax.shared.GetCurrentLog()
        return Log and Log.Instance or nil, Log and Log.Type or nil
    end

    --[[
        Creates a custom blank modal.

        @param Title: The title of the modal.
        @param Icon: The icon of the modal (Lucide icon).
        @return: The modal interface with Open(), Close(), OnClose() and the Content Frame.
    ]]
    function Cobalt.UI:CreateModal(Title: string, Icon: string)
        return wax.shared.CreatePluginModal(Title)
    end

    --[[
        Creates a plugin settings tab, (visible after clicking a plugin in the plugins list)

        @return: The plugin settings tab.
    ]]
    function Cobalt.UI:CreatePluginSettings()
        if not CurrentPluginSettings then
            CurrentPluginSettings = wax.shared.PluginSettings:CreateSection(CurrentPluginData.Name, `PluginSettings-{CurrentPluginData.Name}-`)
        end

        return CurrentPluginSettings
    end
    
    --[[
        Creates a remote info tab, (visible after clicking a remote)

        @param TabName: The name of the tab.
        @param Icon: The icon of the tab.
        @return: The tab content and tab UI.
    ]]
    function Cobalt.UI.RemoteInfo:CreateTab(TabName: string, Icon: string)
        local TabUI, TabContent = wax.shared.CreateTabContent()
        wax.shared.CreateRemoteInfoTab(Icon, TabName, TabUI)
        
        return TabContent, TabUI
    end

    --[[
        Disables the default footer buttons for a specific Remote Info tab.

        @param TabName: The name of the tab to disable default buttons for.
    ]]
    function Cobalt.UI.RemoteInfo:DisableDefaultButtons(TabName: string)
        local TabRegistry = Manager.Registry.UIHooks.RemoteInfo.Tabs[TabName]
        		if not TabRegistry then
			Manager.Registry.UIHooks.RemoteInfo.Tabs[TabName] = { DisableDefaults = true, Buttons = {} }
		else
			TabRegistry.DisableDefaults = true
		end
		
		if Cobalt.UI.RemoteInfo.UpdateFooterButtons then
			Cobalt.UI.RemoteInfo.UpdateFooterButtons()
		end
	end

    -- Draws the open call's buttons again.
	function Cobalt.UI.RemoteInfo.UpdateFooterButtons()
		wax.shared.Repaint = true
	end

	--[[
		Adds a custom footer button to a specific Remote Info tab.

		@param TabName: The name of the tab to add the button to.
		@param Icon: The icon of the button (Lucide icon name).
		@param Title: The title text of the button.
		@param Options: The dropdown menu options for the button.
		@return: A function to remove the button.
	]]
	function Cobalt.UI.RemoteInfo:AddFooterButton(TabName: string, Icon: string, Title: string, Options: {})
		local TabRegistry = Manager.Registry.UIHooks.RemoteInfo.Tabs[TabName]
		if not TabRegistry then
			TabRegistry = { DisableDefaults = false, Buttons = {} }
			Manager.Registry.UIHooks.RemoteInfo.Tabs[TabName] = TabRegistry
		end

		local ButtonDefinition: { [any]: any } = {
			Icon = Icon,
			Title = Title,
			Options = Options
		}

		table.insert(TabRegistry.Buttons, ButtonDefinition)
		
		if Cobalt.UI.RemoteInfo.UpdateFooterButtons then
			Cobalt.UI.RemoteInfo.UpdateFooterButtons()
		end

		return function()
			local Index = table.find(TabRegistry.Buttons, ButtonDefinition)
			if Index then
				table.remove(TabRegistry.Buttons, Index)
				
				if Cobalt.UI.RemoteInfo.UpdateFooterButtons then
					Cobalt.UI.RemoteInfo.UpdateFooterButtons()
				end
			end
		end
	end
    
    --[[
        Binds a function to be called when a remote is opened in the remote info tab.

        @param Callback: The function to be called.
        @return: A function to remove the binded callback.
    ]]
    function Cobalt.UI.RemoteInfo:BindToModalOpen(Callback: (CallInfo: CodeGen.CallInfo) -> (...any))
        table.insert(Manager.Registry.UIHooks.RemoteInfo.Open, Callback)

        return function()
            local Index = table.find(Manager.Registry.UIHooks.RemoteInfo.Open, Callback)
            if Index then
                table.remove(Manager.Registry.UIHooks.RemoteInfo.Open, Index)
            end
        end
    end

    --[[
        Adds an interceptor to conditionally prevent a remote info modal from opening.
        The callback should return `false` to block the modal from opening, or `true`/`nil` to allow it.

        @param Callback: The function to be called before opening the modal.
        @return: A function to remove the added interceptor.
    ]]
    function Cobalt.UI.RemoteInfo:InterceptModalOpen(Callback: (CallInfo: CodeGen.CallInfo) -> (boolean?))
        table.insert(Manager.Registry.UIHooks.RemoteInfo.Intercept, Callback)

        return function()
            local Index = table.find(Manager.Registry.UIHooks.RemoteInfo.Intercept, Callback)
            if Index then
                table.remove(Manager.Registry.UIHooks.RemoteInfo.Intercept, Index)
            end
        end
    end

    --[[
        Adds a custom context menu option to specific elements of the UI.
        
        @param MenuType: "RemoteList" | "CallList"
        @param Icon: The Lucide icon string
        @param Title: The string title
        @param Callback: The function to run when clicked. Passes either Log or CallInfo depending on MenuType.
        @return: A function that removes the registered option when called.
    ]]
    function Cobalt.UI.ContextMenu:AddOption(MenuType: "RemoteList" | "CallList", Icon: string, Title: string, Callback: (InteractionData: any) -> ())
        if not Manager.Registry.UIHooks.ContextMenus[MenuType] then
            warn(`[Cobalt] Invalid MenuType provided to ContextMenu:AddOption. Expected RemoteList | CallList, got {tostring(MenuType)}`)
            return function() end
        end

        local OptionDefinition = {
            Icon = Icon,
            Text = Title,
            Callback = Callback
        }

        table.insert(Manager.Registry.UIHooks.ContextMenus[MenuType], OptionDefinition)

        return function()
            local Index = table.find(Manager.Registry.UIHooks.ContextMenus[MenuType], OptionDefinition)
            if Index then
                table.remove(Manager.Registry.UIHooks.ContextMenus[MenuType], Index)
            end
        end
    end

    --[[
        Uses cobalt's built-in syntax highlighter to colorize Luau code in RichText.

        @param code: The Luau code to colorize.
        @return: The colorized Luau code.
    ]]
    function Cobalt.UI.ColorizeLuauCode(code: string)
        return Highlighter.Run(code)
    end

    -- Merge Interface functions
    for Idx, Value in Interface do
        Cobalt.UI[Idx] = Value
    end

    -- Spy Functions
    type InterceptorFunction = (Info: CodeGen.CallInfo, Instance: Instance, Type: "Incoming" | "Outgoing") -> (...any)
    --[[
        Intercepts executed calls.

        @param Type: The type of calls to intercept.
        @param Data: The data to intercept.
        @return: A function to remove the interceptor.
    ]]
    function Cobalt.Spy:InterceptExecutedCalls(Type: "Incoming" | "Outgoing" | "All", Data: {
        Callback: InterceptorFunction,
        Instance: Instance | nil,
    } | InterceptorFunction)
        Manager.HasInterceptors = true

        local Options = typeof(Data) == "table" and setmetatable(Data, { __mode = "v" }) or setmetatable({
            Callback = Data,
            Instance = nil,
        }, { __mode = "v" })

        local IsInstanceSpecific = Options.Instance ~= nil
        
        if IsInstanceSpecific then
            -- Ensure Instance specific
            local InstanceInterceptors = Manager.Registry.Interceptors.Instance[Options.Instance]
            if not InstanceInterceptors then
                Manager.Registry.Interceptors.Instance[Options.Instance] = {}
                InstanceInterceptors = Manager.Registry.Interceptors.Instance[Options.Instance]
            end

            -- Ensure Direction specific (Incoming, Outgoing, All)
            if not InstanceInterceptors[Type] then
                InstanceInterceptors[Type] = {}
            end

            table.insert(InstanceInterceptors[Type], Options.Callback)
        else
            -- Ensure Global Direction specific (Incoming, Outgoing, All)
            local GlobalInterceptors = Manager.Registry.Interceptors.Global[Type]
            if not GlobalInterceptors then
                Manager.Registry.Interceptors.Global[Type] = {}
                GlobalInterceptors = Manager.Registry.Interceptors.Global[Type]
            end

            table.insert(GlobalInterceptors, Options.Callback)
        end

        -- Cleanup function
        return function()
            if IsInstanceSpecific then
                if not Options.Instance then
                    return
                end

                local InstanceInterceptors = Manager.Registry.Interceptors.Instance[Options.Instance]
                if not InstanceInterceptors then
                    return
                end

                local Interceptors = InstanceInterceptors[Type]
                if not Interceptors then
                    return
                end

                local Index = table.find(Interceptors, Options.Callback)
                if Index then
                    table.remove(Interceptors, Index)
                end
            else
                local GlobalInterceptors = Manager.Registry.Interceptors.Global[Type]
                if not GlobalInterceptors then
                    return
                end

                local Index = table.find(GlobalInterceptors, Options.Callback)
                if Index then
                    table.remove(GlobalInterceptors, Index)
                end
            end
        end
    end

    --[[
        Clears the tracked logs, optionally filtering by instance or type.

        @param Instance: The optional instance to clear logs for.
        @param Type: The optional type to clear logs for (Incoming, Outgoing, All).
    ]]
    function Cobalt.Spy:ClearLogs(Instance: Instance?, Type: string?)
        wax.shared.ClearLogs(Instance, if Type == "All" then nil else Type)
    end

    --[[
        Appends mock execution data or external logs into the tracking system.

        @param Instance: The remote instance to append the log to.
        @param Type: The type of log (Incoming, Outgoing).
        @param Data: The execution data table payload.
    ]]
    function Cobalt.Spy:AppendLog(Instance: Instance, Type: "Incoming" | "Outgoing", Data: {})
        local Method = wax.shared.FunctionForClasses[Type][Instance.ClassName]
        local Log = wax.shared.Logs[Type][Instance] or wax.shared.NewLog(Instance, Type, Method, nil)

        if Log.Blocked or Log.Ignored then
            return
        end

        Log:Call(Data)
    end

    --[[
        Gets the log for a specific instance and type.

        @param instance: The instance to get the log for.
        @param type: The type of log to get.
        @return: The log for the specific instance and type.
    ]]
    function Cobalt:GetLog(instance: Instance, type: "Incoming" | "Outgoing")
        return wax.shared.Logs[type][instance]
    end

    --[[
        Intercepts code generation.

        @param Type: The type of code generation to intercept.
        @param Callback: The callback to execute when code generation is intercepted. If callback returns a string, it will be used as the generated code instead of the default generated code. If callback returns nil, the default generated code will be used.
        @return: A function to remove the interceptor.
    ]]
    function Cobalt.CodeGen:InterceptGeneration(Type: "Call" | "Hook" | "InstancePath", Callback: (Info: any, ...any) -> (...any))
        Manager.HasCodeGenInterceptors = true
        
        local Interceptors = Manager.Registry.UIHooks.CodeGen[Type]
        assert(Interceptors, "Invalid Code Generation Type")

        table.insert(Interceptors, Callback)

        return function()
            local Index = table.find(Interceptors, Callback)
            if Index then
                table.remove(Interceptors, Index)
            end
        end
    end

    --[[
        Serializes data to a string.

        @param data: The data to serialize.
        @param options: The options to use for serialization.
        @return: The serialized data.
    ]]
    function Cobalt.CodeGen.Serialize(data, options)
        if typeof(data) == "table" then
            return wax.shared.LuaEncode(data, options)
        elseif typeof(data) == "Instance" then
            return CodeGen.GetFullPath(data, options)
        end

        return UIHelper.QuickSerializeArgument(data)      
    end

    --[[
        Indents code.

        @param str: The code to indent.
        @param indent: The amount of indentation to add.
        @return: The indented code.
    ]]
    function Cobalt.CodeGen.Indent(str: string, indent: number)
        return CodeGen:IndentCode(str, indent)
    end

    -- Handle Cobalt.PluginData assignment
    setmetatable(Cobalt, {
        __newindex = function(_, Key, Value)
            --[[
            Example:

            ```lua
            Cobalt.PluginData = {
		        Name = "ByteNet",
		        Description = "Adds ByteNet support to Cobalt.",
                Author = "upio",
                Version = "1.0.0",
		        Game = "*" -- Can be place id string or table of place ids
	        }
            ```

            Case insensitive to allow camelCase and PascalCase
            ]]
            if Key:lower() == "plugindata" then
                local PluginData = Validate(Value, TemplatePluginData)
                local IsSupported = true
                
                -- Check if plugin is supported in this game
                if type(PluginData.Game) == "string" then
                    if PluginData.Game ~= "*" and tostring(game.PlaceId) ~= PluginData.Game and tostring(game.GameId) ~= PluginData.Game then
                        IsSupported = false
                    end
                elseif type(PluginData.Game) == "number" then
                    if game.PlaceId ~= PluginData.Game and game.GameId ~= PluginData.Game then
                        IsSupported = false
                    end
                elseif type(PluginData.Game) == "table" then
                    local Match = false
                    for _, id in pairs(PluginData.Game) do
                        if tostring(game.PlaceId) == tostring(id) or tostring(game.GameId) == tostring(id) then
                            Match = true
                            break
                        end
                    end
                    if not Match then IsSupported = false end
                end

                if not IsSupported then
                    PluginErrored(FilePath, "Plugin is not supported in this game.")
                    
                    -- Cancel Plugin Thread
                    if coroutine.status(PluginThread) ~= "dead" then
                        pcall(task.cancel, PluginThread)
                    end
                    return
                end

                -- Register Plugin
                table.insert(Manager.Registry.Plugins, {
                    FilePath = FilePath,
                    PluginData = PluginData,
                    PluginThread = PluginThread,
                    UnloadCallbacks = {},
                })

                CurrentPluginData = PluginData
                return
            end

            return rawset(Cobalt, Key, Value)
        end,
    })
    
    return setmetatable({ Cobalt = Cobalt }, {
        __index = getfenv(PluginCallback)
    })
end

--[[
    Sets up all plugins.
]]
function Manager.SetupPlugins()
	for _, FilePath in PluginFiles:ListFiles() do
        -- Load Plugin
		local Plugin, CompileError = loadstring(
            PluginFiles:ReadFile(FilePath),
            `CobaltPlugin-{PluginFiles:GetFileName(FilePath)}`
        )
		if CompileError then
            PluginErrored(FilePath, CompileError)
			continue
		end

        -- Register Plugin
        local PluginThread = task.spawn(function()
            coroutine.yield()

            local Success, Error = pcall(Plugin)
            if not Success then
                PluginErrored(FilePath, Error)
            end
        end)

        -- Set Plugin Environement
        setfenv(Plugin, CreatePluginEnvironement(FilePath, Plugin, PluginThread))

        -- Start Plugin
        coroutine.resume(PluginThread)
	end

    Manager.Initialized = true
end

return Manager
end

MODULES.SaveManager = function()
local FileHelperUtil = need("FileHelper")

local SaveManager = {
	State = {},
}

local FileHelper = FileHelperUtil.new("Cobalt")
FileHelper:EnsureFile("Settings.json", "{}")

local Success, Error = pcall(function()
	SaveManager.State = wax.shared.HttpService:JSONDecode(FileHelper:ReadFile("Settings.json"))
end)

if not Success then
	warn("Failed to load settings: " .. Error)
end

function SaveManager:SetState(Idx, Value)
	SaveManager.State[Idx] = Value
	pcall(FileHelper.WriteFile, FileHelper, "Settings.json", wax.shared.HttpService:JSONEncode(SaveManager.State))
end

function SaveManager:GetState(Idx, Default)
	if SaveManager.State[Idx] ~= nil then
		return SaveManager.State[Idx]
	end

	-- a setting nobody has touched yet counts as what the settings page shows
	local Setting = wax.shared.Settings and wax.shared.Settings[Idx]
	if Setting and Setting.Default ~= nil then
		return Setting.Default
	end

	return Default
end

return SaveManager
end

MODULES.Sections = function()
-- What a settings page is made of. A section only remembers what's in it; Window.luau draws it. Plugins get the same thing
-- from Cobalt.UI:CreatePluginSettings().
local S = wax.shared
local Interface = need("Interface")

local Page = {}
Page.__index = Page
local Section = {}
Section.__index = Section

-- what's handed back: changing its Text or Visible shows up in the window
local function Live(Item)
	return setmetatable({}, {
		__index = Item,
		__newindex = function(_, Key, Value)
			Item[Key] = Value
			S.Repaint = true
		end,
	})
end

function Page.new()
	return setmetatable({ Sections = {} }, Page)
end

function Page:CreateSection(Name: string, Prefix: string?)
	-- frames of a plugin's own go into .Parent and are shown under the section's other things
	local Host = Interface.New("Frame", {
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 0),
		["UIListLayout"] = { Padding = UDim.new(0, 6) },
	})
	local New = setmetatable({ Name = Name, Items = {}, Parent = Host, Prefix = Prefix or "", DataSavePrefix = Prefix or "" }, Section)
	table.insert(self.Sections, New)
	S.Repaint = true
	return New
end

function Section:Add(Item)
	table.insert(self.Items, Item)
	S.Repaint = true
	return Item
end

function Section:CreateRow()
	local Row = setmetatable({ Items = {}, Parent = self.Parent, Prefix = self.Prefix, DataSavePrefix = self.Prefix }, Section)
	self:Add({ Kind = "row", Items = Row.Items })
	return Row
end

function Section:AddLabel(Text: string)
	return Live(self:Add({ Kind = "label", Text = Text }))
end

function Section:CreateButton(Text: string, Callback: () -> ())
	return Live(self:Add({ Kind = "button", Text = Text, Click = Callback }))
end

local function Setting(self, Idx, Default, Callback)
	Idx = self.Prefix .. Idx
	local Found = S.Settings[Idx]
	if not Found then
		return S.NewSetting(Idx, Default, Callback)
	end
	Found.Callback = Callback or Found.Callback
	return Found
end

function Section:CreateCheckbox(Idx: string, Options)
	local New = Setting(self, Idx, Options.Default or false, Options.Callback)
	self:Add({ Kind = "toggle", Text = Options.Text, Setting = New })
	return New
end

-- keeps what can be part of a number
local function Numeric(Text: string): string
	local Sign = if string.match(Text, "^[^%d%.]*%-") then "-" else ""
	local Whole, Part = string.match((string.gsub(Text, "[^%d%.]", "")), "^(%d*)%.?(%d*)")
	if Whole == "" and Part == "" then
		return ""
	end
	return Sign .. (if Whole == "" then "0" else Whole) .. (if Part == "" then "" else "." .. Part)
end

function Section:CreateTextBox(Idx: string, Options)
	local function Normal(Value)
		local Text = tostring(if Value == nil then "" else Value)
		return if Options.NumericOnly then Numeric(Text) else Text
	end
	local New = Setting(self, Idx, Normal(Options.Default), Options.Callback and function(Value)
		Options.Callback(if Options.NumericOnly then tonumber(Value) else Value)
	end)
	if not New.Normal then
		New.Normal = Normal
		local Set = New.SetValue
		function New:SetValue(Value)
			Value = Normal(Value)
			if Value ~= New.Value then
				Set(New, Value)
			else
				S.SettingsChanged = true
			end
		end
	end
	self:Add({ Kind = "field", Text = Options.Text, Setting = New, Hint = Options.Placeholder })
	return New
end

function Section:CreateDropdown(Idx: string, Options)
	-- Values is a list, or names with an icon each
	local Names = {}
	for Key, Value in Options.Values or {} do
		table.insert(Names, if type(Key) == "number" then Value else Key)
	end
	if Options.Values and #Options.Values == 0 then
		table.sort(Names, function(A, B)
			return tostring(A) < tostring(B)
		end)
	end

	local Default = Options.Default
	if Options.Multi then
		local Chosen = {}
		for _, Value in if type(Default) == "table" then Default else {} do
			Chosen[Value] = true
		end
		Default = Chosen
	elseif Default == nil then
		assert(Options.AllowNull, "Default value must be provided when AllowNull is false")
		Default = Names[1]
	end

	local New = Setting(self, Idx, Default, Options.Callback)
	self:Add({ Kind = "pick", Text = Options.Text, Setting = New, Names = Names, Multi = Options.Multi })
	return New
end

function Section:CreateRemoteList(Idx: string, Options)
	Idx = self.Prefix .. Idx
	local List = S.Settings[Idx]
	if not List then
		List = { Value = {} }
		function List:AddToList(Log)
			table.insert(List.Value, Log)
			S.Repaint = true
		end
		function List:RemoveFromList(Log)
			local Index = table.find(List.Value, Log)
			if Index then
				table.remove(List.Value, Index)
			end
			S.Repaint = true
		end
		S.Settings[Idx] = List
	end
	function List:SetList(Logs)
		List.Value = Logs
		S.Repaint = true
	end
	List.Display = function()
		S.Repaint = true
	end
	self:Add({ Kind = "remotes", List = List, Empty = Options.NullMessage, Removed = Options.Callback })
	return List
end

return Page
end

MODULES.SessionExporter = function()
local LuaEncode = need("LuaEncode")
local CodeGen = need("Generator")

local SessionExporter = {}
do
    local StringMapper = {}
    StringMapper.__index = StringMapper

    function StringMapper.New()
        return setmetatable({
            StringMap = {},
            StringList = {},
            NextStringId = 1,
        }, StringMapper)
    end

    function StringMapper:GetId(Str)
        if Str == nil then Str = "nil" end
        Str = tostring(Str)
        if not self.StringMap[Str] then
            self.StringMap[Str] = self.NextStringId
            self.StringList[tostring(self.NextStringId)] = Str
            self.NextStringId = self.NextStringId + 1
        end
        return self.StringMap[Str]
    end

    function StringMapper:GetString(Id)
        return self.StringList[Id]
    end

    SessionExporter.StringMapper = StringMapper
end

function SessionExporter:FetchAllLogs()
	local AllCalls = {}

	for _, LogCategory in next, wax.shared.Logs do
		for _, Log in next, LogCategory do
			for Idx, Call in next, Log.Calls do
				table.insert(AllCalls, setmetatable({
					Instance = Log.Instance,
					Type = Log.Type,
					Blocked = Call.Blocked or false,
				}, {
					__index = Call,
				}))
			end
		end
	end

	return AllCalls
end

function SessionExporter:SortCalls(AllCalls)
	table.sort(AllCalls, function(a, b)
		local TimeA = a.CreationTime or 0
		local TimeB = b.CreationTime or 0
		return TimeA < TimeB
	end)
end

function SessionExporter:GetSessionData(AllCalls)
	local StartTime = wax.shared.CobaltStartTime or tick()
	local EndTime = AllCalls[#AllCalls] and AllCalls[#AllCalls].CreationTime or tick()
	local Duration = math.max(0.1, EndTime - StartTime)
	local SessionId = wax.shared.HttpService:GenerateGUID(false)

	return {
        StartTime = StartTime,
        EndTime = EndTime,
        Duration = Duration,
        SessionId = SessionId,
    }
end

function SessionExporter:EscapeHTML(Str)
	return Str:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
end

function SessionExporter:SerializeLuauTableForHTML(Table)
	local SerializedString = LuaEncode(Table, {
		Prettify = true,
		InsertCycles = true,
		DisableNilParentHandler = true,
	})
	
	return self:EscapeHTML(SerializedString)
end

function SessionExporter:ProcessCalls(AllCalls, SessionData, UpdateProgress)
	local StringMapper = self.StringMapper.New()

    local Events = {}
    local AllCallsNum = #AllCalls
    for Idx, Call in next, AllCalls do
        if Idx % 500 == 0 then
            if UpdateProgress then
                UpdateProgress(`Processing... ({Idx}/{AllCallsNum})`)
            end
            task.wait()
        end

        local ArgsString = self:SerializeLuauTableForHTML(
            { table.unpack(Call.Arguments, 1, Call.Arguments.n) }
        )

        local Method = "Unknown"
        if wax.shared.FunctionForClasses[Call.Type] then
            Method = wax.shared.FunctionForClasses[Call.Type][Call.Instance.ClassName] or Method
        end

        local FunctionName, FunctionLine, FunctionSource, FunctionHash = "Unknown", Call.Line or -1, Call.Source or "Unknown", "N/A"
        local FunctionUpvalues, FunctionProtos, FunctionConstants = "{}", "{}", "{}"
        do
            if type(Call.Function) == "table" and Call.Actor ~= nil then
                FunctionName = Call.Function.Name ~= "" and Call.Function.Name or "Anonymous"
                FunctionSource = Call.Function.Source or "N/A"
                FunctionLine = Call.Function.Line or -1
                
                if not Call.Function.IsC then
                    FunctionHash = Call.Function.FunctionHash or "N/A"
                    FunctionUpvalues = self:SerializeLuauTableForHTML(Call.Function.Upvalues)
                    FunctionProtos = self:SerializeLuauTableForHTML(Call.Function.Protos)
                    FunctionConstants = self:SerializeLuauTableForHTML(Call.Function.Constants)
                else
                    FunctionHash = "N/A (C Closure)"
                    FunctionUpvalues = "N/A (C Closure)"
                    FunctionProtos = "N/A (C Closure)"
                    FunctionConstants = "N/A (C Closure)"
                end
            elseif type(Call.Function) == "function" then
                FunctionName = debug.info(Call.Function, "n")
            
                if islclosure(Call.Function) then
                    FunctionHash = getfunctionhash and getfunctionhash(Call.Function) or "N/A"
                    FunctionUpvalues = self:SerializeLuauTableForHTML(debug.getupvalues(Call.Function))
                    FunctionProtos = self:SerializeLuauTableForHTML(debug.getprotos(Call.Function))
                    FunctionConstants = self:SerializeLuauTableForHTML(debug.getconstants(Call.Function))
                else
                    FunctionHash = "N/A (C Closure)"
                    FunctionUpvalues = "N/A (C Closure)"
                    FunctionProtos = "N/A (C Closure)"
                    FunctionConstants = "N/A (C Closure)"
                end
            else
                FunctionName = tostring(Call.Function or "Unknown")
            end

            if FunctionName == "" then FunctionName = "Anonymous" end
        end

        local OriginPath = Call.Origin and CodeGen.GetFullPath(Call.Origin, {
            DisableNilParentHandler = true,
        }) or "Unknown"

        table.insert(Events, {
            StringMapper:GetId(Call.Instance.Name),
            StringMapper:GetId(Call.Instance.ClassName),
            StringMapper:GetId(CodeGen.GetFullPath(Call.Instance, {
                DisableNilParentHandler = true,
            })),

            StringMapper:GetId(Method),
            (Call.CreationTime or SessionData.StartTime),
            StringMapper:GetId(OriginPath),

            StringMapper:GetId(ArgsString),
            StringMapper:GetId(Method),

            StringMapper:GetId(FunctionName),
            FunctionLine,
            StringMapper:GetId(FunctionSource),
            Call.IsExecutor and 1 or 0,
            Call.Actor ~= nil and 1 or 0,

            StringMapper:GetId(FunctionHash),
            StringMapper:GetId(FunctionUpvalues),
            StringMapper:GetId(FunctionProtos),
            StringMapper:GetId(FunctionConstants),
            Call.Blocked and 1 or 0
        })
    end

    return Events, StringMapper
end

-- a remote called "</script>" must not end the page's script
local function Json(Value)
    return (string.gsub(wax.shared.HttpService:JSONEncode(Value), "</", "<\\/"))
end

function SessionExporter:ExportSessionToHTML(Events, StringMapper, SessionData)
    local Template = game:HttpGet(REPO .. "cobalt/session.html")
    local StartDateStr = os.date("%d %b %Y, %H:%M:%S", math.floor(SessionData.StartTime))
    local EndDateStr = os.date("%d %b %Y, %H:%M:%S", math.floor(SessionData.EndTime))

    local HTML = Template
        :gsub("{{EVENTS_JSON}}", function() return Json(Events) end)
        :gsub("{{DICTIONARY_JSON}}", function() return Json(StringMapper.StringList) end)
        :gsub("{{SESSION_ID}}", SessionData.SessionId)
        :gsub("{{START_TIME}}", tostring(SessionData.StartTime))
        :gsub("{{DURATION}}", tostring(SessionData.Duration))
        :gsub("{{EVENT_COUNT}}", tostring(#Events))
        :gsub("{{TOTAL_DURATION}}", string.format("%.2f", SessionData.Duration))
        :gsub("{{PLACE_ID}}", tostring(game.PlaceId))
        :gsub("{{JOB_ID}}", game.JobId)
        :gsub("{{DATE}}", StartDateStr)
        :gsub("{{END_DATE}}", EndDateStr)

    return HTML
end

return SessionExporter
end

MODULES.Settings = function()
-- Every setting, apart from how it's shown: S.Settings[name] has Value, Default, SetValue and Reset. The hooks read them all
-- the time, so they exist before anything is hooked.
local S = wax.shared
local Settings = {}
S.Settings = Settings

local function Copy(Value)
	return if type(Value) == "table" then table.clone(Value) else Value
end

-- tells the copies of the hooks inside actors
local function Tell(Idx, Value)
	if S.ActorCommunicator then
		pcall(function()
			S.ActorCommunicator:Fire("MainSettingsSync", Idx, Value)
		end)
	end
end

local function New(Idx: string, Default: any, Callback: ((any) -> ())?)
	local Setting = { Default = Default, Callback = Callback }
	Setting.Value = Copy(S.SaveManager:GetState(Idx, Default))
	if type(Default) ~= "nil" and type(Setting.Value) ~= type(Default) then
		Setting.Value = Copy(Default)
	end

	function Setting:SetValue(Value)
		Setting.Value = Value
		S.SaveManager:SetState(Idx, Value)
		Tell(Idx, Value)
		S.SettingsChanged = true
		if Setting.Callback then
			Setting.Callback(Value)
		end
	end
	function Setting:Reset()
		Setting:SetValue(Copy(Setting.Default))
	end

	Settings[Idx] = Setting
	return Setting
end

-- a list of remotes that were ignored or blocked
local function NewList(Idx: string)
	local List = { Value = {} }
	function List:AddToList(Log)
		if not table.find(List.Value, Log) then
			table.insert(List.Value, Log)
		end
		S.ListsChanged = true
	end
	function List:RemoveFromList(Log)
		local Index = table.find(List.Value, Log)
		if Index then
			table.remove(List.Value, Index)
		end
		S.ListsChanged = true
	end
	Settings[Idx] = List
end

New("InstancePathLookupChain", "Index")
New("EventReferenceStrategy", "GetNil")
New("CacheInstancePaths", false)
New("ShowWatermark", true)

New("WindowSize404", "80%")
New("MaxItemPerPages", "20")
New("ExecuteOnTeleport", false)
New("UseAlternativeHooks", false)
New("AnticheatBypass", false)

New("IgnoredRemotesDropdown", { BindableEvent = true, BindableFunction = true })
New("AutoIgnoreSpammyEvents", false)
New("LogActors", true)
New("IgnorePlayerModule", true)
New("ShowExecutorLogs", true)
New("LogBlockedRemotes", true)

New("EnableLogging", false)

NewList("IgnoredRemotes")
NewList("BlockedRemotes")

S.NewSetting = New
return Settings
end

MODULES.Signal = function()
local SignalHandler = {
	Signals = {},
}

function SignalHandler.New(self)
	local Signal = {
		Connections = {},
		Disconnect = nil,
	}

	function Signal:Connect(callback)
		local connection = {
			Connected = true,
			Enabled = true,
			Callback = callback,
		}

		function connection:Disconnect()
			connection.Connected = false
		end

		function connection:Reconnect()
			if not connection.Enabled then
				return
			end

			connection.Connected = true
		end

		function connection:Enable()
			connection.Enabled = true
		end

		function connection:Disable()
			connection.Enabled = false
		end

		table.insert(Signal.Connections, connection)

		return connection
	end

	function Signal:Once(callback)
		local connection
		connection = Signal:Connect(function(...)
			connection:Disconnect()
			callback(...)
		end)

		return connection
	end

	function Signal:Fire(...)
		for _, connection in Signal.Connections do
			if connection.Connected and connection.Enabled then
				task.spawn(connection.Callback, ...)
			end
		end
	end

	function Signal:Wait(...)
		local return_data = {}
		local finishedWaiting = false

		Signal:Once(function(...)
			return_data = { ... }
			finishedWaiting = true
		end)

		repeat
			task.wait()
		until finishedWaiting
		return table.unpack(return_data)
	end

	table.insert(SignalHandler.Signals, Signal)
	return Signal
end

function SignalHandler.StopAll(self: any)
	for Index, Signal in SignalHandler.Signals do
		for _, Connection in Signal.Connections do
			Connection:Disable()
			Connection:Disconnect()
		end
	end
end

return SignalHandler
end

MODULES.Toast = function()
-- Short messages in the window's corner. They're only noted down here and drawn by the window: some come from the game's own
-- threads, which can't touch CoreGui.
local Toast = { Waiting = {} }

local function Say(Text, Time)
	local Note = { Text = tostring(Text), Time = tonumber(Time) or 4.5 }
	if #Toast.Waiting >= 20 then
		table.remove(Toast.Waiting, 1)
	end
	table.insert(Toast.Waiting, Note)
	return Note
end

for _, Kind in { "info", "success", "warning", "error", "toast" } do
	Toast[Kind] = function(Text, Time)
		Say(Text, Time)
	end
end

function Toast.rawtoast(Options)
	Say(Options.text or "No Text Provided", Options.time)
end

local function Result(Text, Value, Fallback)
	local Message = if type(Text) == "function" then Text(Value) else Text
	if type(Message) ~= "string" then
		return Fallback
	end
	if string.find(Message, "%s", 1, true) then
		return (string.gsub(Message, "%%s", function()
			return tostring(Value)
		end))
	end
	return Message
end

-- stays until func is done; func gets a function that changes the text meanwhile
function Toast.promise(Func, Options)
	local Note = Say(Options.loadingText or "Loading...", Options.time)
	Note.Busy = true
	task.spawn(function()
		local Success, Value = pcall(Func, function(Text)
			Note.Text = tostring(Text)
		end)
		Note.Text = if Success then Result(Options.successText, Value, "Success!") else Result(Options.errorText, Value, "Error!")
		if not Success then
			warn("[Cobalt] " .. tostring(Value))
		end
		Note.Busy = false
	end)
end

return Toast
end

MODULES.Window = function()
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
end

need("Main")
