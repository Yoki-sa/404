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
