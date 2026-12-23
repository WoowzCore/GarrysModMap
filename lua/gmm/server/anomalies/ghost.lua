--[[
    Garry's Mod Modification - Anomaly Module: Ghost
    Pure Lua 5.1 ONLY (No GLua C-syntax, No continue)
    Strict ALL CAPS English logging: [GMM] [<STATUS>] <TEXT>
]]

local GhostNet = "gmm_AnomalyGhost"

GMM_S.Anomaly.Ghost = function()
    local Count = math.random(2, 3)
    local Specs = {}

    if GMM.Horror ~= nil and isfunction(GMM.Horror.GenerateSyncedGhostSpecs) then
        Specs = GMM.Horror.GenerateSyncedGhostSpecs(Count) or {}
    end

    local SendCount = #Specs

    net.Start(GhostNet)
    net.WriteUInt(SendCount, 8)
    for i = 1, SendCount do
        local Spec = Specs[i]
        net.WriteUInt(Spec.Type, 8)
        net.WriteVector(Spec.Pos)
        net.WriteVector(Spec.Normal)
        net.WriteFloat(Spec.Seed)
        net.WriteFloat(Spec.Life)
        net.WriteUInt(Spec.MatIndex, 8)
        net.WriteFloat(Spec.DrawOffsetZ)
    end
    net.Broadcast()

    if GMM_S.Anomaly.CatchAll ~= nil then
        GMM_S.Anomaly.CatchAll("Ghost")
    end

    print("[GMM] [ANOMALY] GHOST ANOMALY TRIGGERED. OBSERVERS: " .. tostring(SendCount))
end
