--[[
    Garry's Mod Modification - Anomaly Module: Ghost
    Pure Lua 5.1 ONLY (No GLua C-syntax, No continue)
    Strict ALL CAPS English logging: [GMM] [<STATUS>] <TEXT>
]]

local GhostNet = "gmm_AnomalyGhost"

GMM_S.Anomaly.Ghost = function()
    local Count = math.random(2, 3)

    net.Start(GhostNet)
    net.WriteUInt(Count, 8)
    net.Broadcast()

    if GMM_S.Anomaly.CatchAll ~= nil then
        GMM_S.Anomaly.CatchAll("Ghost")
    end

    print("[GMM] [ANOMALY] GHOST ANOMALY TRIGGERED. OBSERVERS: " .. tostring(Count))
end
