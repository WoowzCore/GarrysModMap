GMM_C = GMM_C or {}
GMM_C.ErrorSound = GMM_C.ErrorSound or {}

local SoundPath     = "woowz11/other/virus.wav"
local AddonFolder   = "garrysmodmap"
local WorkshopID    = "3813588732"
local FallbackDelay = 2.0
local NetPlay       = "GMM_ErrorSound.Play.v1"

local NextPlayTime = 0
local LowerFolder   = AddonFolder:lower()
local LowerWorkshop = WorkshopID:lower()

local function Normalize(value)
    return tostring(value or ""):gsub("\\", "/"):lower()
end

local function ContainsTarget(value)
    local s = Normalize(value)
    if s == "" then return false end

    if LowerFolder ~= "" and s:find(LowerFolder, 1, true) then
        return true
    end

    if LowerWorkshop ~= "" and s:find(LowerWorkshop, 1, true) then
        return true
    end

    return false
end

local function GetErrorSoundMode()
    local mode

    if GMM and GMM.ConVars and type(GMM.ConVars.GetInt) == "function" then
        local ok, value = pcall(GMM.ConVars.GetInt, "kaspersky_help_me")
        if ok and value ~= nil then
            mode = tonumber(value)
        end
    end

    if not mode then
        local cv = GetConVar("kaspersky_help_me")
        if cv then
            mode = cv:GetInt()
        end
    end

    return tonumber(mode) or 0
end

GMM_C.ErrorSound.IsFromTargetAddon = function(errorString, stack, addonName, addonID)
    if WorkshopID ~= "" and addonID ~= nil and tostring(addonID) == WorkshopID then
        return true
    end

    if ContainsTarget(errorString) then return true end
    if ContainsTarget(addonName) then return true end
    if ContainsTarget(addonID) then return true end

    if istable(stack) then
        for i = 1, #stack do
            local frame = stack[i]

            if istable(frame) then
                local source = frame.File or frame.file
                    or frame.Source or frame.source
                    or frame.ShortSrc or frame.short_src
                    or frame.Path or frame.path

                if source and source ~= "[C]" and ContainsTarget(source) then
                    return true
                end
            elseif type(frame) == "string" then
                if ContainsTarget(frame) then
                    return true
                end
            end
        end
    end

    return false
end

if CLIENT then
    sound.Add({
        name    = "WoowzAddon.VirusError",
        channel = CHAN_STATIC,
        volume  = 1.0,
        level   = 0,
        sound   = SoundPath
    })

    local function PlayLocal()
        local now = RealTime()
        if now < NextPlayTime then return end

        local duration = SoundDuration(SoundPath)
        if not duration or duration <= 0.05 then
            duration = FallbackDelay
        end

        NextPlayTime = now + duration
        surface.PlaySound(SoundPath)
    end

    local function ShouldPlay(isTarget)
        local mode = GetErrorSoundMode()
        return mode == 2 or (mode == 1 and isTarget)
    end

    GMM_C.ErrorSound.Play = function()
        PlayLocal()
    end

    net.Receive(NetPlay, function()
        local isTarget = net.ReadBool()

        if ShouldPlay(isTarget) then
            PlayLocal()
        end
    end)

    hook.Add("OnLuaError", "gmm_addon_error_sound_catch_client", function(err, realm, stack, name, id)
        if realm and tostring(realm):lower() == "server" then return end

        local isTarget = GMM_C.ErrorSound.IsFromTargetAddon(err, stack, name, id)

        if ShouldPlay(isTarget) then
            PlayLocal()
        end
    end)
end

if SERVER then
    util.AddNetworkString(NetPlay)

    resource.AddFile("sound/" .. SoundPath)

    GMM_C.ErrorSound.Play = function(isTarget)
        net.Start(NetPlay)
        net.WriteBool(isTarget == true)
        net.Broadcast()
    end

    hook.Add("OnLuaError", "gmm_addon_error_sound_catch_server", function(err, realm, stack, name, id)
        local isTarget = GMM_C.ErrorSound.IsFromTargetAddon(err, stack, name, id)

        GMM_C.ErrorSound.Play(isTarget)
    end)
end