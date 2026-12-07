GMM_C            = GMM_C or {}
GMM_C.ErrorSound = GMM_C.ErrorSound or {}

local SoundPath     = "woowz11/other/virus.wav"
local AddonFolder   = "garrysmodmap"
local WorkshopID    = "3813588732"
local NextPlayTime  = 0
local FallbackDelay = 2.0

sound.Add({
    name    = "WoowzAddon.VirusError",
    channel = CHAN_STATIC,
    volume  = 1.0,
    level   = 0,
    sound   = SoundPath
})

local TargetPattern = AddonFolder:lower()

GMM_C.ErrorSound.Play = function()
    local CurrentTime = RealTime()

    if CurrentTime < NextPlayTime then return end

    surface.PlaySound(SoundPath)

    local Duration = SoundDuration(SoundPath)
    if not Duration or Duration <= 0.05 then
        Duration = FallbackDelay
    end

    NextPlayTime = CurrentTime + Duration
end

GMM_C.ErrorSound.IsFromTargetAddon = function(ErrStr, Stack, AddonName, AddonID)
    if WorkshopID ~= "" then
        local MatchID   = tostring(AddonID) == WorkshopID
        local MatchName = tostring(AddonName):lower() == WorkshopID:lower()
        if MatchID or MatchName then
            return true
        end
    end

    local NormalizedError = tostring(ErrStr):gsub("\\", "/"):lower()
    if NormalizedError:find(TargetPattern, 1, true) then
        return true
    end

    if istable(Stack) then
        local Depth = math.min(#Stack, 3)
        for i = 1, Depth do
            local Frame = Stack[i]
            if Frame then
                local SourceFile = Frame.File or Frame.file
                if SourceFile and SourceFile ~= "[C]" then
                    local NormalizedFile = SourceFile:gsub("\\", "/"):lower()
                    if NormalizedFile:find(TargetPattern, 1, true) then
                        return true
                    end
                end
            end
        end
    end

    return false
end

hook.Add("OnLuaError", "gmm_addon_error_sound_catch", function(Err, Realm, Stack, Name, ID)
    local ConVar = GMM.ConVars.GetInt("kaspersky_help_me")

    if ConVar == 2 or (ConVar == 1 and GMM_C.ErrorSound.IsFromTargetAddon(Err, Stack, Name, ID)) then
        GMM_C.ErrorSound.Play()
    end
end)