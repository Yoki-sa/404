"""Puts cobalt/*.luau together into cobalt.lua, the file people load.   python tools/cobalt.py"""
import glob, os
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
AS_TEXT = ("Outgoing", "Incoming", "ActorEnvironment", "ActorUnload")       # also run inside actors, so they stay text
HEAD = '''-- Cobalt, the remote spy by upio and deivid (v0.4.1), in the 404 window. Works in any game:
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

'''
out = [HEAD]
for path in sorted(glob.glob("cobalt/*.luau")):
    name, code = os.path.basename(path)[:-5], open(path, encoding="utf8").read().strip("\n")
    if name in AS_TEXT:
        eq = "=" * next(n for n in range(1, 9) if "]" + "=" * n + "]" not in code)
        out.append(f"SRC.{name} = [{eq}[\n{code}\n]{eq}]\n\n")
    else:
        out.append(f"MODULES.{name} = function()\n{code}\nend\n\n")
out.append('need("Main")\n')
open("cobalt.lua", "w", encoding="utf8", newline="\n").write("".join(out))
