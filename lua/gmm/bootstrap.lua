do
    for EventName, Hooks in pairs(hook.GetTable()) do
        for HookName, _ in pairs(Hooks) do
            if type(HookName) == "string" and string.StartWith(HookName, "gmm_") then
                hook.Remove(EventName, HookName)
            end
        end
    end
end

-- ----------------------------------------------------------------------
    
GMM = {}
GMM.Func = {}

GMM.CurrentMap = game.GetMap()

GMM.Func.ThatMap = function(Map) return GMM.CurrentMap == Map end

GMM.Maps = {
    Default   = GMM.Func.ThatMap("gmm_garrymod_map_by_woowz_map_garry_game"),
    Flood     = GMM.Func.ThatMap("gmm_garrymod_map_by_woowz_flooded_water_blob"),
    Old       = GMM.Func.ThatMap("gmm_garrymod_map_by_woowz_old_alpha_beta"),
    Real      = GMM.Func.ThatMap("gmm_garrymod_map_by_woowz_real_rp_normal"),
    Dark      = GMM.Func.ThatMap("gmm_garrymod_map_by_woowz_dark_horror_night"),
    Goofy     = GMM.Func.ThatMap("gmm_garrymod_map_by_woowz_help_me"),
    Pavel     = GMM.Func.ThatMap("gmm_garrymod_map_by_woowz_pavel_pis_tv"),
    Nastol    = GMM.Func.ThatMap("gmm_garrymod_map_by_woowz_pre_memories_nastolgic"),
    Backrooms = GMM.Func.ThatMap("gmm_garrymod_map_by_woowz_backrooms_liminal_yellow"),
    Anhedonia = GMM.Func.ThatMap("gmm_garrymod_map_by_woowz_anhedonia_weariness"),
    Lane      = GMM.Func.ThatMap("gmm_garrymod_map_by_woowz_compress_small_lane"),
    
    Multiplayer = GMM.Func.ThatMap("gmm_multiplayer_test"),

    f5099cd  = GMM.Func.ThatMap("gmm_garrymod_0_f5099cd"),
    NeverSee = GMM.Func.ThatMap("i_will_never_see_it_again"),

    WoowzCoreUnityLevel0 = GMM.Func.ThatMap("woowzcore_unity_level_0"),
    WoowzCoreJava        = GMM.Func.ThatMap("woowzcore_java"),

    SToilet = GMM.Func.ThatMap("toiletmap"),
}
GMM.MapInfo = {
    Default              = {Name = "DEFAULT", Core3Explore = true},
    Flood                = {Name = "FLOOD", Core3Explore = true},
    Old                  = {Name = "OLD", Core3Explore = true},
    Real                 = {Name = "REAL", Core3Explore = true},
    Dark                 = {Name = "DARK", Core3Explore = true},
    Goofy                = {Name = "GOOFY", Core3Explore = true},
    Pavel                = {Name = "PAVEL", Core3Explore = true},
    Nastol               = {Name = "NASTOLGIC", Core3Explore = true},
    Backrooms            = {Name = "BACKROOMS", Core3Explore = true},
    SToilet              = {Name = "TOILET", Core3Explore = true},
    Anhedonia            = {Name = "ANHEDONIA", Core3Explore = true},
    Lane                 = {Name = "LANE", Core3Explore = true},
    Multiplayer          = {Name = "MULTIPLAYER"},
    f5099cd              = {Name = "F5099CD"},
    NeverSee             = {Name = "NEVERSEE"},
    WoowzCoreUnityLevel0 = {Name = "WOOWZCOREL0"},
    WoowzCoreJava        = {Name = "WOOWZCOREJAVA"},
}

for Key in pairs(GMM.Maps) do
    if GMM.MapInfo[Key] == nil then
        error("[GMM] [BOOTSTRAP] MAP INFO MISSING FOR KEY: " .. tostring(Key), 0)
    end
end

GMM.Func.GetMapInfo = function(Key)
    if Key == nil then Key = GMM.Func.GetMapKeyOrNil() end
    local Info = nil
    if Key ~= nil then Info = GMM.MapInfo[Key] end
    if Info ~= nil then return Info end
    return {Name = string.upper(GMM.CurrentMap)}
end

GMM.Func.MapNeedsExplore = function(Key)
    return GMM.Func.GetMapInfo(Key).Core3Explore == true
end

GMM.Func.GetMapKeyOrNil = function()
    for Key, IsThisMap in pairs(GMM.Maps) do
        if IsThisMap then return Key end
    end
    return nil
end

GMM.Func.IsKnownMap = function()
    return GMM.Func.GetMapKeyOrNil() ~= nil
end

GMM.Func.IsUnknownGMMMap = function()
    local IsGMM = string.match(GMM.CurrentMap, "^gmm_") ~= nil
    return IsGMM and (not GMM.Func.IsKnownMap())
end

GMM.Valid = GMM.Func.IsKnownMap()

GMM.ThatWoowzCore = function()
    return GMM.Maps.WoowzCoreUnityLevel0 or GMM.Maps.WoowzCoreUnityLevel0
end

GMM.NoValidExtra = function()
    return not GMM.Valid or GMM.Maps.Real or GMM.Maps.f5099cd or GMM.ThatWoowzCore() or GMM.Maps.Anhedonia
end

GMM.WaterPostEffectWork = function()
    return GMM.Valid or GMM.Maps.WoowzCoreUnityLevel0
end

GMM.Func.FullDisableAnomalies = function()
    if GMM.Maps.NeverSee or GMM.Maps.WoowzCoreJava then return true end
    
    return false
end

GMM.Func.DoAnomalies = function()
    if GMM.Func.FullDisableAnomalies() then return false end
    
    local Mode = GMM.ConVars.GetInt("anomalies")

    if Mode == 2 then return true end
    if Mode ~= 1 then return false end

    if GMM.NoValidExtra() then return false end

    return true
end

GMM.Func.DoEntitiesUnlock = function()
    return GMM.Valid or GMM.ConVars.GetBool("entities_unlock")
end

GMM.Func.DoVoid = function()
    local Mode = GMM.ConVars.GetInt("void")

    if Mode == 2 then return true end
    if Mode ~= 1 then return false end

    if GMM.NoValidExtra() then return false end

    return true
end

GMM.ExtraIDs = {
    HelpMe = "3776326993",
}

GMM.ExtraNames = {
    HelpMe = {"goofy"},
}

local function NormalizeName(Text)
    return string.lower(string.Trim(tostring(Text or "")))
end

local function GetWorkshopAddons()
    local Ok, Addons = pcall(engine.GetAddons)

    if not Ok then
        print("[GMM] ADDON LIST FAILED! ERROR: " .. tostring(Addons))
        return {}
    end

    return Addons
end

local function GetLocalNames()
    local Names       = {}
    local _, Folders  = file.Find("addons/*", "GAME")

    for i = 1, #Folders do
        local Folder = Folders[i]

        Names[NormalizeName(Folder)] = true

        local Json = file.Read("addons/" .. Folder .. "/addon.json", "GAME")

        if Json ~= nil then
            local Data = util.JSONToTable(Json)

            if Data ~= nil and Data.title ~= nil then Names[NormalizeName(Data.title)] = true end
        end
    end

    return Names
end

local function IsIdMounted(Id, Addons)
    if Id == nil or Id == "" or Id == "0" then return false end

    local Target = tostring(Id)

    for i = 1, #Addons do
        local Addon = Addons[i]

        if tostring(Addon.wsid) == Target and Addon.mounted then return true end
    end

    return false
end

local function IsNameMounted(Name, Addons, LocalNames)
    local Target = NormalizeName(Name)

    if Target == "" then return false end
    if LocalNames[Target] then return true end

    for i = 1, #Addons do
        local Addon = Addons[i]

        if Addon.mounted and NormalizeName(Addon.title) == Target then return true end
    end

    return false
end

GMM.Func.IsExtraLoaded = function(Id, Names)
    local Addons = GetWorkshopAddons()

    if IsIdMounted(Id, Addons) then return true end
    if Names == nil or #Names == 0 then return false end

    local LocalNames = GetLocalNames()

    for i = 1, #Names do
        if IsNameMounted(Names[i], Addons, LocalNames) then return true end
    end

    return false
end

GMM.Extra = {
    HelpMe = GMM.Func.IsExtraLoaded("3776326993", {"goofy"})
}

GMM.Func.MazeCompleted = function()
    return file.Exists("gmm/golu_labyrinth_seal.dat", "DATA")
end

GMM.Func.CoreCompleted = function()
    if file.Exists("gmm/golu_core_awakening.dat", "DATA") then
        return true
    elseif CLIENT then
        return GMM_C.CoreTab.IsCompleted()
    end

    return false
end

GMM.Func.Level0Completed = function()
    return GMM.Func.CoreCompleted() and file.Exists("gmm/golu_terminal_verdict.dat", "DATA")
end

GMM.Func.DarkmazeCompleted = function()
    return GMM.Func.Level0Completed() and file.Exists("gmm/golu_darkmaze_gate.dat", "DATA")
end

GMM.Func.IsAiDisabled = function()
    local ConVar__ = GetConVar("ai_disabled")
    return ConVar__ ~= nil and ConVar__:GetBool()
end

GMM.Func.IsIgnorePlayers = function()
    local ConVar__ = GetConVar("ai_ignoreplayers")
    return ConVar__ ~= nil and ConVar__:GetBool()
end

-- ----------------------------------------------------------------------

GMM.Constant = {}

GMM.Constant.Woowz11 = "STEAM_0:0:158204257"

GMM.Constant.Woowz11_Discord = "god_of_lithium_universe"

GMM.Constant.ErrorPosition = Vector(-100000, -100000, -100000)

GMM.Constant.HUD = {
    Default        = 0,
    f5099cd        = 1,
    WoowzCoreUnity = 2,
    SIGTERM        = 3,
    GOLU           = 4,
    WoowzCoreJava  = 5
}

-- ----------------------------------------------------------------------

if SERVER then GMM_S = GMM_S or {} end
if CLIENT then GMM_C = GMM_C or {} end

local function IncludeBoth(ScriptName)
    if SERVER then AddCSLuaFile(ScriptName) end
    include(ScriptName)
end

IncludeBoth("gmm/shared/virus_detect.lua")

IncludeBoth("gmm/data/anomaly_sounds.lua")
IncludeBoth("gmm/data/anomaly_spawn.lua")
IncludeBoth("gmm/data/crybird_talk.lua")
IncludeBoth("gmm/data/musics.lua")
IncludeBoth("gmm/data/map_assets.lua")
IncludeBoth("gmm/data/tablet_content.lua")
IncludeBoth("gmm/data/toiletman_talk.lua")

IncludeBoth("gmm/shared/convars.lua")
IncludeBoth("gmm/shared/playermodels.lua")
IncludeBoth("gmm/shared/graphic_zones.lua")
IncludeBoth("gmm/shared/commands.lua")
IncludeBoth("gmm/shared/cheats.lua")
IncludeBoth("gmm/shared/anomalies.lua")
IncludeBoth("gmm/shared/hud_golu.lua")
IncludeBoth("gmm/shared/ai.lua")

IncludeBoth("gmm/shared/map_woowzcore_unity.lua")
IncludeBoth("gmm/shared/map_woowzcore_java.lua")
IncludeBoth("gmm/shared/map_f5099cd.lua")
IncludeBoth("gmm/shared/map_horror.lua")

if GMM.Maps.Default then
    IncludeBoth("gmm/shared/terminal.lua")
end

if SERVER then
    for _, ScriptName in ipairs(file.Find("gmm/client/*.lua", "LUA")) do
        AddCSLuaFile("gmm/client/" .. ScriptName)
    end

    AddCSLuaFile("gmm/data/map_assets.lua")

	AddCSLuaFile("gmm/bootstrap_client.lua")
    include("gmm/bootstrap_server.lua")
end

if CLIENT then
    include("gmm/bootstrap_client.lua")
end

IncludeBoth("gmm/shared/other.lua")
IncludeBoth("gmm/shared/achievements.lua")

if GMM.Maps.NeverSee then IncludeBoth("gmm/shared/map_never_see.lua") end