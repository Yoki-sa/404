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
