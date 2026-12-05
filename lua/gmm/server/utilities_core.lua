-- ----------------------------------------------------------------------
-- GMM Phantom Network Receiver & Use Tracker (Server)
-- ----------------------------------------------------------------------

util.AddNetworkString("gmm_PhantomUse")
util.AddNetworkString("gmm_PlayerUsedConfirm")

local NextUse = {}
local LastPlayerUse = {}

-- Мгновенный перехват +USE игрока
hook.Add("PlayerUse", "gmm_Phantom_TrackPlayerUse", function(Player, Ent)
    if not IsValid(Player) or not IsValid(Ent) then return end
    if Player.__GMM_PhantomTriggering then return end

    local Now = CurTime()
    if (LastPlayerUse[Player] or 0) > Now then return end
    LastPlayerUse[Player] = Now + 0.05 -- Снижено с 0.6 до 0.05 сек

    local Pos = Ent:WorldSpaceCenter()
    net.Start("gmm_PlayerUsedConfirm")
    net.WriteEntity(Ent)
    net.WriteInt(Ent:EntIndex(), 16)
    net.WriteVector(Pos)
    net.Send(Player)
end)

local function TriggerTargetEntity(Ent, Player)
    if not IsValid(Ent) or Ent == game.GetWorld() then return end

    Player.__GMM_PhantomTriggering = true

    -- Снятие блокировки
    pcall(function() Ent:Fire("Unlock", "", 0, Player, Player) end)

    -- ЧИСТЫЙ USE
    pcall(function() Ent:Fire("Use", "", 0, Player, Player) end)
    pcall(function() Ent:Use(Player, Player, USE_TOGGLE, 1) end)
    pcall(function() Ent:Use(Player, Player, USE_ON, 1) end)

    local ClassName = Ent:GetClass()
    if ClassName == "prop_physics" or ClassName == "prop_dynamic" then
        local EntCenter = Ent:WorldSpaceCenter()
        local Near = ents.FindInSphere(EntCenter, 64)
        for i = 1, #Near do
            local Cand = Near[i]
            if IsValid(Cand) and Cand ~= Ent then
                local CandClass = Cand:GetClass()
                if string.find(CandClass, "button") or string.find(CandClass, "door") then
                    pcall(function() Cand:Fire("Unlock", "", 0, Player, Player) end)
                    pcall(function() Cand:Fire("Use", "", 0, Player, Player) end)
                    pcall(function() Cand:Use(Player, Player, USE_TOGGLE, 1) end)
                    pcall(function() Cand:Use(Player, Player, USE_ON, 1) end)
                end
            end
        end
    end

    Player.__GMM_PhantomTriggering = nil
end

net.Receive("gmm_PhantomUse", function(Len, Player)
    if not IsValid(Player) or not Player:Alive() then return end

    local Ent = net.ReadEntity()
    local EntIndex = net.ReadInt(16)
    if not IsValid(Ent) and EntIndex and EntIndex > 0 then
        Ent = Entity(EntIndex)
    end

    if not IsValid(Ent) or Ent:IsPlayer() or Ent == game.GetWorld() then return end

    local Now = CurTime()
    if (NextUse[Player] or 0) > Now then return end
    NextUse[Player] = Now + 0.05 -- Снижено с 0.5 до 0.05 сек

    TriggerTargetEntity(Ent, Player)
end)

hook.Add("PlayerDisconnected", "gmm_PhantomUse", function(Player)
    NextUse[Player] = nil
    LastPlayerUse[Player] = nil
end)