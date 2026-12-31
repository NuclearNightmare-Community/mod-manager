-- The CI workflow checks out Nucleus at `nucleus-ref` for the tests that load core's Lua: that tag may not be older
-- than the Nucleus mod.json's dependsOn asks for. Run from the repo root:  texlua test/unit/pin_test.lua
local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]test[/\\]unit[/\\][^/\\]+$") or "."
package.path = ROOT .. "/Scripts/?.lua;" .. package.path
local J = require("json")

local CORE = "nuclearnightmare-community.nucleus"
local function read(path) local f = assert(io.open(ROOT .. "/" .. path, "rb")) local t = f:read("a") f:close() return t end

local need
for _, d in ipairs(J.decode(read("mod.json")).dependsOn) do
    if d.id == CORE then need = d.version:match("^>=(%d+%.%d+%.%d+)$") end
end
-- the ref on an uncommented `nucleus-ref:` line
local ref = ("\n" .. read(".github/workflows/ci.yml")):match("\n[ \t]*nucleus%-ref:[ \t]*([^%s#]+)")

local function number(v)
    local a, b, c = v:match("^(%d+)%.(%d+)%.(%d+)$")
    return a and tonumber(a) * 1000000 + tonumber(b) * 1000 + tonumber(c)
end

local fault
if not need then
    fault = "mod.json's dependsOn has no '>=X.Y.Z' for " .. CORE
elseif not ref then
    fault = ".github/workflows/ci.yml has no nucleus-ref line; mod.json needs Nucleus >=" .. need
elseif not number(ref:match("^v(.+)$") or "") then
    fault = "ci.yml's nucleus-ref " .. ref .. " is not a vX.Y.Z tag; mod.json needs Nucleus >=" .. need
elseif number(ref:sub(2)) < number(need) then
    fault = "ci.yml's nucleus-ref " .. ref .. " is older than mod.json's dependsOn, Nucleus >=" .. need
end
if fault then io.stdout:write("FAIL " .. fault .. "\n") end
io.stdout:write(("pin_test: %d passed, %d failed\n"):format(fault and 0 or 1, fault and 1 or 0))
os.exit(fault and 1 or 0)
