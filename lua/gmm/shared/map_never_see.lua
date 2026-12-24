--[[
	GOLU // L-KERNEL
	PATCH: MAP_NEVER_SEE
	INTENT: LOAD CHUNKED MAZE PAYLOAD BELOW CLIENT TRANSFER LIMIT
	STATUS: OPTIMIZED
	SIGNATURE: L-KERNEL
]]

if SERVER then
    AddCSLuaFile("gmm/shared/map_never_see_part1.lua")
    AddCSLuaFile("gmm/shared/map_never_see_part2.lua")
    AddCSLuaFile("gmm/shared/map_never_see_part3.lua")
end

local PartNames = {
    "gmm/shared/map_never_see_part1.lua",
    "gmm/shared/map_never_see_part2.lua",
    "gmm/shared/map_never_see_part3.lua"
}
local Sources = {}
for i = 1, #PartNames do
    local Source = include(PartNames[i])
    if type(Source) ~= "string" then
        error("[GMM] [MAZE] PAYLOAD PART FAILED: " .. PartNames[i], 0)
    end
    Sources[i] = Source
end
local Compiled, CompileErr = CompileString(table.concat(Sources, "\n"), "gmm/shared/map_never_see.lua")
if type(Compiled) ~= "function" then
    error("[GMM] [MAZE] COMPILE FAILED: " .. tostring(CompileErr or Compiled), 0)
end
Compiled()
