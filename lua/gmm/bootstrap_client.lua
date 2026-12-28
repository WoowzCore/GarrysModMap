GMM_C.Func = GMM_C.Func or {}

list.Set("ContentCategoryIcons", "GMM", "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/icons/category")

include("gmm/client/warning.lua")
include("gmm/client/hud.lua")

-- ----------------------------------------------------------------------

include("gmm/client/network.lua")
include("gmm/client/map_chat.lua")
include("gmm/client/environment.lua")
include("gmm/client/particle.lua")
include("gmm/client/debug.lua")
include("gmm/client/graphic.lua")
include("gmm/client/void.lua")
include("gmm/client/anomaly_render.lua")
include("gmm/client/anomaly_silence.lua")
include("gmm/client/anomaly_decal.lua")
include("gmm/client/anomaly_camera.lua")
include("gmm/client/anomaly_worldbrush.lua")

-- ----------------------------------------------------------------------

include("gmm/client/utilities_core.lua")
include("gmm/client/utilities_convars.lua")
include("gmm/client/utilities_anomalies.lua")
include("gmm/client/utilities_achievements.lua")
include("gmm/client/utilities.lua")

GMM_C.Func.VoidPower = function()
    local Power = GMM.ConVars.GetFloat("void_power")
    if GMM.Maps.Goofy then return math.max(1, Power) end
    return Power
end

GMM_C.DoSettingsUnlock = function()
    return GMM.Valid or GMM.ConVars.GetBool("settings_unlock")
end

local Start = function()
    if GMM.Valid then
        print("[GMM] CLIENT LOADED")
    end

    -- ----------------------------------------------------------------------

    GMM_C.CameraPosition = Vector(0, 0, 0)

    GMM_C.Player = nil

    -- ----------------------------------------------------------------------
    
    local PostCleanup = function()
        if GMM.Valid then
            print("[GMM] CLIENT CLEANUP")
        end

        GMM_C.Environment.Create()
    end
    hook.Add("PostCleanupMap", "gmm_PostCleanupMap_Client", PostCleanup)
    PostCleanup()

    -- ----------------------------------------------------------------------

    include("gmm/client/think.lua")
end

-- ----------------------------------------------------------------------

hook.Add("InitPostEntity", "gmm_PlayerLoad", function()
    if GMM_C__Started then return end GMM_C__Started = true
    Start()
end)
if GMM_C__Started then
    Start()
end