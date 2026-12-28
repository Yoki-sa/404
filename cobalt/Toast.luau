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
