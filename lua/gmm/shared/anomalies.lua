--[[ ======================================================================
    GMM ANOMALIES SUBSYSTEM
    STRICT PURE LUA 5.1. SHARED CORE.

    SHARED
        GMM.Anomaly.List: WEIGHTED REGISTRY { WEIGHT, KEY, TITLE }.
        GMM.Anomaly.GetList(): RETURNS THE REGISTRY.
        GMM.Anomaly.GetDisabledMask(): RETURNS THE DISABLED ANOMALY BITMASK.
        GMM.Anomaly.IsDisabled(KEY): CHECKS IF AN ANOMALY IS DISABLED.
        GMM.Anomaly.GetActiveList(): RETURNS ENABLED ANOMALY ENTRIES.
        GMM.Anomaly.GetActiveWeightTotal(): SUMS ENABLED WEIGHTS.

    SERVER
        GMM_S.Func: GetAnomalyInterval, ResetAnomalyTimer, IsRegularAnomalies,
        IsRareAnomalies, GetRareDelay, FindEntryByFunctionOrNil,
        FindFastEntryOrNil, RememberAnomaly, FireAnomaly, FireAnomalyByKey,
        FireRandomAnomaly, FireSilence, StopFastAnomaly, StartFastAnomaly,
        GetAnomalyStatus, SendAnomalyState, SetAnomalyDisabledMask.
        GMM_S.Anomaly: FindEntryOrNil, GetRandom, UnlockAnomaly, CatchAll,
        CatchNear, CatchPlayer, Reset.
        GMM_S.AnomalyState: TIMER, FAST EVENT, LAST EVENT AND SESSION COUNTS.

    CLIENT
        GMM_C.Anomaly: GetList, Save, Load, IsDiscovered, Discover, Reset.
        GMM_C.AnomalyState: TIMER, FAST EVENT, LAST EVENT, SESSION COUNTS, LIST AND RESULT.

    IMPLEMENTATIONS OF GMM_S.Anomaly.<KEY> LIVE IN OTHER SERVER FILES.
====================================================================== ]]

GMM         = GMM or {}
GMM.Anomaly = GMM.Anomaly or {}

GMM.Anomaly.List = {
    { 24 , "PlaySound",    "WE1ЯDamBIEnts10n" },
    { 22 , "Shake",        "Shak1Gravitos10n" },
    { 20 , "Interact",     "INT=эrac-Tion?"   },
    { 11 , "SpawnEntity",  "Spawn1on"         },
    { 2  , "Vanish",       "DEL;TE-tions"     },
    { 6  , "Modify",       "Mod1F1cation"     },
    { 5  , "Teleport",     "D1SL0cat1on_Sh1ft"},
    { 1  , "Magnet",       "GraV1-TOPhoresis" },
    { 1  , "Awaken",       "L1FE-UNL1FE"      },
    { 1  , "RenderGlitch", "GlLiCHtceesi1on"  },
    { 1.5, "Ghost",        "Gh0st_Appar1tion" },
    { 10 , "Decal",        "D3cal_Stain1ng"   },
    { 4  , "Camera",       "Cam3ra_Turn1ng"   },
    { 2  , "PlayerEdit",   "B0dy_Ed1tor"      },
    { 0.2, "WorldBrush",   "W0rld_Brush"      }
}

GMM.Anomaly.DisabledMask = GMM.Anomaly.DisabledMask or 0
GMM.Anomaly.SilenceTitle = "SILENCE"
GMM.Anomaly.WaveDuration = 1800

function GMM.Anomaly.GetEntryWeight(Entry)
    if type(Entry) ~= "table" then return 0 end
    local Weight = tonumber(Entry[1]) or 0
    if Entry[2] == "Ghost" and GMM.Maps ~= nil and GMM.Maps.Dark then
        Weight = Weight * 12
    end
    return Weight
end

function GMM.Anomaly.GetDisabledMask()
    return GMM.Anomaly.DisabledMask or 0
end

function GMM.Anomaly.IsDisabled(Key)
    local Mask = GMM.Anomaly.GetDisabledMask()
    local List = GMM.Anomaly.List
    for i = 1, #List do
        if List[i][2] == Key then
            return bit.band(Mask, bit.lshift(1, i - 1)) ~= 0
        end
    end
    return false
end

function GMM.Anomaly.GetActiveList()
    local Full = GMM.Anomaly.List
    local Active = {}
    for i = 1, #Full do
        if not GMM.Anomaly.IsDisabled(Full[i][2]) then
            Active[#Active + 1] = Full[i]
        end
    end
    return Active
end

function GMM.Anomaly.GetActiveWeightTotal()
    local Active = GMM.Anomaly.GetActiveList()
    local Total = 0
    for i = 1, #Active do
        Total = Total + GMM.Anomaly.GetEntryWeight(Active[i])
    end
    return Total
end

GMM.Anomaly.GetList = function()
    return GMM.Anomaly.List
end

GMM.Func = GMM.Func or {}

-- Управлять аномалиями могут обычные администраторы (не только суперадмины).
-- Создатель Woowz11 всегда имеет эти права, даже без админ-группы.
GMM.Func.IsAnomalyAdmin = function(Ply)
    if not IsValid(Ply) then return false end
    if game.SinglePlayer() then return true end
    if Ply:IsListenServerHost() then return true end

    local OwnerSteamID = GMM.Constant and GMM.Constant.Woowz11
    if OwnerSteamID ~= nil and OwnerSteamID ~= "" then
        if Ply:SteamID() == OwnerSteamID then return true end
    end

    if Ply:IsSuperAdmin() then return true end
    if Ply:IsAdmin() then return true end

    if isfunction(Ply.GetUserGroup) then
        local Group = string.lower(tostring(Ply:GetUserGroup() or ""))
        if Group == "admin" or Group == "superadmin" or Group == "owner" then
            return true
        end
    end

    return false
end

if SERVER then
    util.AddNetworkString("gmm_AnomalyDiscovered")
    util.AddNetworkString("gmm_AnomalyStudyAnnounce")
    util.AddNetworkString("gmm_AnomalyChatNotice")
    util.AddNetworkString("gmm_AnomalyReset")
    util.AddNetworkString("gmm_AnomalyStateRequest")
    util.AddNetworkString("gmm_AnomalyState")
    util.AddNetworkString("gmm_AnomalyFire")
    util.AddNetworkString("gmm_AnomalyFireResult")
    util.AddNetworkString("gmm_AnomalyToggleDisabled")
    util.AddNetworkString("gmm_AnomalyGhost")

    GMM_S                 = GMM_S or {}
    GMM_S.Func            = GMM_S.Func or {}
    GMM_S.Anomaly         = GMM_S.Anomaly or {}
    GMM_S.Anomaly.Spawned = GMM_S.Anomaly.Spawned or {}

    local DisabledCvar = CreateConVar("gmm_anomaly_disabled", "0", bit.bor(FCVAR_ARCHIVE, FCVAR_REPLICATED), "BITMASK OF DISABLED ANOMALY INDICES (1-BASED)")
    if DisabledCvar ~= nil then
        local SavedMask = DisabledCvar:GetInt()
        if SavedMask ~= nil then
            GMM.Anomaly.DisabledMask = bit.band(SavedMask, 0x7FFFFFFF)
        end
    end

    GMM_S.Func.SetAnomalyDisabledMask = function(Mask)
        local CleanMask = tonumber(Mask) or 0
        if CleanMask < 0 then CleanMask = 0 end
        CleanMask = bit.band(CleanMask, 0x7FFFFFFF)
        GMM.Anomaly.DisabledMask = CleanMask
        if DisabledCvar ~= nil then
            DisabledCvar:SetInt(CleanMask)
        end
    end

    cvars.AddChangeCallback("gmm_anomaly_disabled", function(Name, OldValue, NewValue)
        local NewMask = bit.band(tonumber(NewValue) or 0, 0x7FFFFFFF)
        if NewMask == GMM.Anomaly.GetDisabledMask() then return end
        GMM_S.Func.SetAnomalyDisabledMask(NewMask)
        if isfunction(GMM_S.Func.SendAnomalyState) then
            GMM_S.Func.SendAnomalyState(nil, true)
        end
    end, "gmm_AnomalyDisabledMask")

    local function CanStudyAnomalies(Ply)
        if GMM ~= nil and GMM.Func ~= nil and isfunction(GMM.Func.CoreCompleted) then
            local Completed = false
            if IsValid(Ply) then
                Completed = GMM.Func.CoreCompleted(Ply)
            end
            if Completed == nil or not isbool(Completed) then
                Completed = GMM.Func.CoreCompleted()
            end
            if not Completed then
                return false
            end
        end
        return true
    end

    GMM_S.Func.GetAnomalyWaveElapsed = function()
        local State = GMM_S.AnomalyState
        if State == nil then return 0 end
        local WaveStart = tonumber(State.WaveStart)
        if WaveStart == nil then return 0 end
        return math.max(CurTime() - WaveStart, 0)
    end

    GMM_S.Func.GetAnomalyActivity = function()
        local Elapsed = GMM_S.Func.GetAnomalyWaveElapsed()
        local Duration = tonumber(GMM.Anomaly.WaveDuration) or 3600
        if Duration <= 0 then return 1 end
        local Activity = Elapsed / Duration
        if Activity < 0 then Activity = 0 end
        if Activity > 1 then Activity = 1 end
        return Activity
    end

    GMM_S.Func.GetAnomalyInterval = function()
        if GMM.Maps ~= nil and GMM.Maps.Goofy then return 0.5 end
        local MinInterval = 20.0
        local MaxInterval = 120.0
        if GMM.ConVars ~= nil and isfunction(GMM.ConVars.GetFloat) then
            local MinValue = tonumber(GMM.ConVars.GetFloat("anomalies_timer"))
            local MaxValue = tonumber(GMM.ConVars.GetFloat("anomalies_timer_max"))
            if MinValue ~= nil and MinValue > 0 then MinInterval = MinValue end
            if MaxValue ~= nil and MaxValue > 0 then MaxInterval = MaxValue end
        end
        if MaxInterval < MinInterval then MaxInterval = MinInterval end
        if MaxInterval <= MinInterval then return MinInterval end

        local Activity     = GMM_S.Func.GetAnomalyActivity()
        local EffectiveMax = MaxInterval - (MaxInterval - MinInterval) * Activity
        local EffectiveMin = MinInterval + ((MaxInterval * 0.8) - MinInterval) * (1 - Activity)
        if EffectiveMin < MinInterval then EffectiveMin = MinInterval end
        if EffectiveMin > EffectiveMax then EffectiveMin = EffectiveMax end
        if EffectiveMax <= EffectiveMin then return EffectiveMin end
        return math.Rand(EffectiveMin, EffectiveMax)
    end

    GMM_S.Func.ResetAnomalyTimer = function()
        if GMM_S.AnomalyState == nil then return end
        local Interval = GMM_S.Func.GetAnomalyInterval()
        GMM_S.AnomalyState.NextTick = CurTime() + Interval
        GMM_S.AnomalyState.NextTotal = Interval
    end

    if GMM_S.AnomalyState == nil then
        local InitialInterval = GMM_S.Func.GetAnomalyInterval()
        GMM_S.AnomalyState = {
            NextTick    = CurTime() + InitialInterval,
            NextTotal   = InitialInterval,
            NextRare    = 0,
            FastEndTime = 0,
            FastAnomaly = nil,

            LastKey     = "",
            LastTitle   = "",
            LastSource  = "",
            LastWho     = "",
            LastClock   = 0,
            LastCurTime = 0,
            LastOk      = true,
            WaveStart   = CurTime()
        }
    elseif GMM_S.AnomalyState.WaveStart == nil then
        GMM_S.AnomalyState.WaveStart = CurTime()
    end
    GMM_S.AnomalyState.SessionCounts = GMM_S.AnomalyState.SessionCounts or {}

    GMM_S.Func.ResetAnomalyWave = function(Broadcast)
        local State = GMM_S.AnomalyState
        if State == nil then return end
        State.WaveStart = CurTime()
        GMM_S.Func.ResetAnomalyTimer()
        if Broadcast ~= false and isfunction(GMM_S.Func.SendAnomalyState) then
            GMM_S.Func.SendAnomalyState(nil, false)
        end
    end

    GMM_S.Func.IsRegularAnomalies = function()
        if GMM.Func ~= nil and isfunction(GMM.Func.DoAnomalies) then
            return GMM.Func.DoAnomalies()
        end
        return false
    end

    GMM_S.Func.IsRareAnomalies = function()
        if GMM_S.Func.IsRegularAnomalies() then return false end
        if GMM.ConVars ~= nil and isfunction(GMM.ConVars.GetBool) then
            return GMM.ConVars.GetBool("anomalies_rare")
        end
        return false
    end

    GMM_S.Func.GetRareDelay = function()
        return math.Rand(10, 1000)
    end

    local function CanManageAnomaliesServer(Ply)
        if not IsValid(Ply) then return true end
        if GMM.Func ~= nil and isfunction(GMM.Func.IsAnomalyAdmin) then
            return GMM.Func.IsAnomalyAdmin(Ply) == true
        end
        if game.SinglePlayer() then return true end
        if Ply:IsListenServerHost() then return true end
        if GMM.Constant ~= nil and Ply:SteamID() == GMM.Constant.Woowz11 then return true end
        if Ply:IsSuperAdmin() then return true end
        if Ply:IsAdmin() then return true end
        return false
    end

    GMM_S.Anomaly.FindEntryOrNil = function(Key)
        if not isstring(Key) or Key == "" then return nil end
        local List = GMM.Anomaly.List
        for i = 1, #List do
            if List[i][2] == Key then
                return List[i]
            end
        end
        return nil
    end

    GMM_S.Func.FindEntryByFunctionOrNil = function(Anomaly)
        if Anomaly == nil then return nil end
        local List = GMM.Anomaly.List
        for i = 1, #List do
            if GMM_S.Anomaly[List[i][2]] == Anomaly then
                return List[i]
            end
        end
        return nil
    end

    GMM_S.Func.FindFastEntryOrNil = function()
        local State = GMM_S.AnomalyState
        if State == nil then return nil end
        return GMM_S.Func.FindEntryByFunctionOrNil(State.FastAnomaly)
    end

    GMM_S.Anomaly.GetRandom = function()
        local List = GMM.Anomaly.GetActiveList()
        if #List == 0 then return nil end

        local TotalWeight = 0
        for i = 1, #List do
            TotalWeight = TotalWeight + GMM.Anomaly.GetEntryWeight(List[i])
        end

        if TotalWeight <= 0 then return nil end

        local RandomChoice  = math.random() * TotalWeight
        local CurrentWeight = 0

        for i = 1, #List do
            local Weight = GMM.Anomaly.GetEntryWeight(List[i])
            if Weight > 0 then
                CurrentWeight = CurrentWeight + Weight
                if RandomChoice < CurrentWeight then
                    return GMM_S.Anomaly[List[i][2]]
                end
            end
        end

        return nil
    end

    GMM_S.Func.RememberAnomaly = function(Entry, Source, Who, Ok)
        local State = GMM_S.AnomalyState
        if State == nil or Entry == nil then return end

        State.LastKey     = Entry[2]
        State.LastTitle   = Entry[3]
        State.LastSource  = Source
        State.LastWho     = Who or ""
        State.LastClock   = os.time()
        State.LastCurTime = CurTime()
        State.LastOk      = (Ok == true)

        if State.LastOk then
            local Counts = State.SessionCounts
            Counts[State.LastKey] = (Counts[State.LastKey] or 0) + 1
        end
    end

    GMM_S.Func.StopSilence = function()
        if GMM_S.Anomaly ~= nil and isfunction(GMM_S.Anomaly.SilenceReset) then
            GMM_S.Anomaly.SilenceReset(true)
        end
    end

    GMM_S.Func.FireAnomaly = function(AllowFast)
        local State   = GMM_S.AnomalyState
        local Anomaly = State.FastAnomaly

        local Source = "Rare"
        if AllowFast then Source = "Timer" end
        if Anomaly ~= nil then Source = "Fast" end

        if Anomaly == nil then
            if isfunction(GMM_S.Anomaly.GetRandom) then
                Anomaly = GMM_S.Anomaly.GetRandom()
            end

            if AllowFast and Anomaly ~= nil and math.random() < 0.005 then
                State.FastEndTime = CurTime() + math.random(5, 30)
                State.FastAnomaly = Anomaly
            end
        end

        if Anomaly == nil then
            if #GMM.Anomaly.GetActiveList() > 0 then
                print("[GMM] [ERROR] ANOMALY SELECTION FAILED!")
            end
            return
        end

        GMM_S.Func.StopSilence()

        local Ok, Error = pcall(Anomaly)
        if not Ok then
            print("[GMM] [ERROR] ANOMALY CRASHED! " .. tostring(Error))
        end

        local Entry = GMM_S.Func.FindEntryByFunctionOrNil(Anomaly)
        if Entry ~= nil then
            GMM_S.Func.RememberAnomaly(Entry, Source, "", Ok)
        end
    end

    GMM_S.Func.FireAnomalyByKey = function(Key, Who)
        local Entry = GMM_S.Anomaly.FindEntryOrNil(Key)
        if Entry == nil then
            return false, "NO ANOMALY WITH KEY " .. tostring(Key) .. "!"
        end

        local Anomaly = GMM_S.Anomaly[Entry[2]]
        if not isfunction(Anomaly) then
            return false, "NO FUNCTION GMM_S.Anomaly." .. Entry[2] .. "!"
        end

        GMM_S.Func.StopSilence()

        local Ok, Error = pcall(Anomaly)
        GMM_S.Func.RememberAnomaly(Entry, "Manual", Who, Ok)

        if not Ok then
            return false, tostring(Error)
        end

        return true, ""
    end

    GMM_S.Func.FireRandomAnomaly = function(Who)
        if not isfunction(GMM_S.Anomaly.GetRandom) then
            return "", false, "ANOMALY CORE NOT READY!"
        end

        local AnomalyFunc = GMM_S.Anomaly.GetRandom()
        local Entry = GMM_S.Func.FindEntryByFunctionOrNil(AnomalyFunc)
        if Entry == nil then
            return "", false, "ANOMALY LIST IS EMPTY!"
        end

        local Ok, Text = GMM_S.Func.FireAnomalyByKey(Entry[2], Who)
        return Entry[2], Ok, Text
    end

    GMM_S.Func.SkipAnomalyTimer = function()
        local State = GMM_S.AnomalyState
        if State == nil then return false end

        local Now = CurTime()
        State.FastAnomaly = nil
        State.FastEndTime = 0

        if GMM_S.Func.IsRegularAnomalies() then
            local Interval  = GMM_S.Func.GetAnomalyInterval()
            State.NextTick  = Now
            State.NextTotal = Interval
        elseif GMM_S.Func.IsRareAnomalies() then
            local RareDelay = GMM_S.Func.GetRareDelay()
            State.NextRare  = Now
            State.NextTick  = Now
            State.NextTotal = RareDelay
        else
            return false
        end

        GMM_S.Func.SendAnomalyState(nil, false)
        return true
    end

    local SilenceEntry = { 0, "Silence", GMM.Anomaly.SilenceTitle }

    GMM_S.Func.FireSilence = function()
        local Anomaly = GMM_S.Anomaly.Silence
        if not isfunction(Anomaly) then
            print("[GMM] [ERROR] SILENCE ANOMALY HANDLER MISSING!")
            return false
        end

        local Ok, Error = pcall(Anomaly)
        if not Ok then
            print("[GMM] [ERROR] SILENCE ANOMALY CRASHED! " .. tostring(Error))
        end

        GMM_S.Func.RememberAnomaly(SilenceEntry, "Silence", "", Ok)
        return Ok
    end

    GMM_S.Func.StopFastAnomaly = function()
        local State = GMM_S.AnomalyState
        if State == nil or State.FastAnomaly == nil then
            return false, "NO ACTIVE FAST EVENT!"
        end

        local Entry = GMM_S.Func.FindFastEntryOrNil()
        local StoppedKey = (Entry ~= nil) and Entry[2] or ""

        State.FastAnomaly = nil
        State.FastEndTime = 0
        local Interval    = GMM_S.Func.GetAnomalyInterval()
        State.NextTick    = CurTime() + Interval
        State.NextTotal   = Interval

        GMM_S.Func.SendAnomalyState(nil, false)
        return true, StoppedKey
    end

    GMM_S.Func.StartFastAnomaly = function(Key, Who)
        local State = GMM_S.AnomalyState
        if State == nil then return false, "NO STATE!", "" end

        local TargetEntry = nil
        local TargetFunc  = nil

        if Key == nil or Key == "" then
            if isfunction(GMM_S.Anomaly.GetRandom) then
                TargetFunc  = GMM_S.Anomaly.GetRandom()
                TargetEntry = GMM_S.Func.FindEntryByFunctionOrNil(TargetFunc)
            end
        else
            TargetEntry = GMM_S.Anomaly.FindEntryOrNil(Key)
            if TargetEntry ~= nil then
                TargetFunc = GMM_S.Anomaly[TargetEntry[2]]
            end
        end

        if not isfunction(TargetFunc) or TargetEntry == nil then
            return false, "CANNOT START FAST: INVALID ANOMALY!", ""
        end

        local Duration = math.random(5, 30)
        State.FastAnomaly = TargetFunc
        State.FastEndTime = CurTime() + Duration
        State.NextTick    = CurTime()

        GMM_S.Func.StopSilence()

        local Ok, Error = pcall(TargetFunc)
        GMM_S.Func.RememberAnomaly(TargetEntry, "Fast", Who, Ok)

        GMM_S.Func.SendAnomalyState(nil, false)
        return true, tostring(Duration), TargetEntry[2]
    end

    GMM_S.Func.GetAnomalyStatus = function()
        if GMM.Func.FullDisableAnomalies() then return "SpecialDisabled" end
        
        local Regular = GMM_S.Func.IsRegularAnomalies()
        local Rare    = GMM_S.Func.IsRareAnomalies()

        if not Regular and not Rare then
            if GMM.ConVars ~= nil and isfunction(GMM.ConVars.GetInt) then
                if GMM.ConVars.GetInt("anomalies") == 0 then return "Disabled" end
            end
            return "NotOnMap"
        end

        if #GMM.Anomaly.List == 0 then return "Empty" end
        if GMM_S.AnomalyState.FastAnomaly ~= nil then return "Fast" end
        if #GMM.Anomaly.GetActiveList() == 0 then return "AllDisabled" end
        if Rare then return "Rare" end

        return "Normal"
    end

    GMM_S.Func.SendAnomalyState = function(Player, WithList)
        local State  = GMM_S.AnomalyState
        local Status = GMM_S.Func.GetAnomalyStatus()

        local Now = CurTime()
        local Remaining = 0
        local Total     = 0
        local FastKey   = ""
        local FastTitle = ""

        if State ~= nil then
            if Status == "Normal" or Status == "AllDisabled" then
                Remaining = math.max((State.NextTick or 0) - Now, 0)
                Total     = State.NextTotal or GMM_S.Func.GetAnomalyInterval()
                if Total <= 0 then Total = math.max(Remaining, 0.01) end
            elseif Status == "Fast" then
                Remaining = math.max((State.FastEndTime or 0) - Now, 0)
                local Entry = GMM_S.Func.FindFastEntryOrNil()
                if Entry ~= nil then
                    FastKey   = Entry[2]
                    FastTitle = Entry[3]
                end
            end
        end

        local LastAgo = 0
        if State ~= nil and State.LastClock ~= nil and State.LastClock > 0 then
            LastAgo = math.max(Now - (State.LastCurTime or Now), 0)
        end

        local Activity    = 0
        local WaveElapsed = 0
        if isfunction(GMM_S.Func.GetAnomalyActivity) then
            Activity = GMM_S.Func.GetAnomalyActivity()
        end
        if isfunction(GMM_S.Func.GetAnomalyWaveElapsed) then
            WaveElapsed = GMM_S.Func.GetAnomalyWaveElapsed()
        end

        net.Start("gmm_AnomalyState")
        net.WriteString(Status)
        net.WriteFloat(Remaining)
        net.WriteFloat(Total)
        net.WriteString(FastKey)
        net.WriteString(FastTitle)
        net.WriteString((State and State.LastKey) or "")
        net.WriteString((State and State.LastTitle) or "")
        net.WriteString((State and State.LastSource) or "")
        net.WriteString((State and State.LastWho) or "")
        net.WriteUInt((State and State.LastClock) or 0, 32)
        net.WriteFloat(LastAgo)
        net.WriteBool(State ~= nil and State.LastOk == true)
        net.WriteFloat(Activity)
        net.WriteFloat(WaveElapsed)
        net.WriteBool(WithList == true)

        local List  = GMM.Anomaly.List
        local Count = math.min(#List, 255)
        if WithList then
            net.WriteUInt(Count, 8)
            for i = 1, Count do
                net.WriteString(List[i][2])
                net.WriteString(List[i][3])
                net.WriteFloat(GMM.Anomaly.GetEntryWeight(List[i]))
            end
            net.WriteUInt(GMM.Anomaly.GetDisabledMask(), 32)
        end

        for i = 1, Count do
            net.WriteUInt(State.SessionCounts[List[i][2]] or 0, 32)
        end

        if IsValid(Player) then
            net.Send(Player)
        else
            net.Broadcast()
        end
    end

    timer.Create("gmm_AnomalyTimer", 0.1, 0, function()
        local State       = GMM_S.AnomalyState
        local T           = CurTime()
        local ActiveEmpty = (#GMM.Anomaly.GetActiveList() == 0)

        if GMM_S.Func.IsRegularAnomalies() then
            State.NextRare = 0

            if State.FastAnomaly ~= nil then
                if T <= State.FastEndTime then
                    GMM_S.Func.FireAnomaly(true)
                    return
                end

                State.FastAnomaly = nil
                local Interval    = GMM_S.Func.GetAnomalyInterval()
                State.NextTick    = T + Interval
                State.NextTotal   = Interval
                GMM_S.Func.SendAnomalyState(nil, false)
                return
            end

            if T < State.NextTick then return end

            local Interval  = GMM_S.Func.GetAnomalyInterval()
            State.NextTick  = T + Interval
            State.NextTotal = Interval
            if ActiveEmpty then
                GMM_S.Func.FireSilence()
                GMM_S.Func.SendAnomalyState(nil, false)
            else
                GMM_S.Func.FireAnomaly(true)
            end
            return
        end

        if State.FastAnomaly ~= nil then
            State.FastAnomaly = nil
            GMM_S.Func.SendAnomalyState(nil, false)
        end
        if State.NextTotal == nil or State.NextTotal <= 0 then
            local Interval  = GMM_S.Func.GetAnomalyInterval()
            State.NextTick  = T + Interval
            State.NextTotal = Interval
        end

        if not GMM_S.Func.IsRareAnomalies() then
            State.NextRare = 0
            return
        end

        if State.NextRare == 0 then
            local RareDelay = GMM_S.Func.GetRareDelay()
            State.NextRare  = T + RareDelay
            State.NextTick  = State.NextRare
            State.NextTotal = RareDelay
            return
        end

        if T < State.NextRare then
            State.NextTick = State.NextRare
            return
        end

        local RareDelay = GMM_S.Func.GetRareDelay()
        State.NextRare  = T + RareDelay
        State.NextTick  = State.NextRare
        State.NextTotal = RareDelay
        if ActiveEmpty then
            GMM_S.Func.FireSilence()
            GMM_S.Func.SendAnomalyState(nil, false)
        else
            GMM_S.Func.FireAnomaly(false)
        end
    end)

    cvars.AddChangeCallback("gmm_convar_anomalies_timer", function(Name, OldValue, NewValue)
        GMM_S.Func.ResetAnomalyTimer()
    end, "gmm_AnomalyTimerReset")

    cvars.AddChangeCallback("gmm_convar_anomalies_timer_max", function(Name, OldValue, NewValue)
        GMM_S.Func.ResetAnomalyTimer()
    end, "gmm_AnomalyTimerMaxReset")

    hook.Add("PostCleanupMap", "gmm_AnomalyWaveReset", function()
        if isfunction(GMM_S.Func.ResetAnomalyWave) then
            GMM_S.Func.ResetAnomalyWave(true)
        end
    end)

    GMM_S.Anomaly.UnlockAnomaly = function(Ply, Key)
        if not IsValid(Ply) or Ply:IsBot() then return end
        if not CanStudyAnomalies(Ply) then return end
        if Key == "Silence" then return end

        local Entry = GMM_S.Anomaly.FindEntryOrNil(Key)
        if Entry == nil then return end
        local Title = Entry[3] or Key

        net.Start("gmm_AnomalyDiscovered")
        net.WriteString(Key)
        net.WriteString(Title)
        net.Send(Ply)
    end

    GMM_S.Anomaly.CatchAll = function(Key)
        local Players = player.GetAll()
        for i = 1, #Players do
            local Ply = Players[i]
            if IsValid(Ply) and not Ply:IsBot() then
                GMM_S.Anomaly.UnlockAnomaly(Ply, Key)
            end
        end
    end

    GMM_S.Anomaly.CatchNear = function(Key, Pos, Radius)
        local RadSqr = Radius * Radius
        local Players = player.GetAll()
        for i = 1, #Players do
            local Ply = Players[i]
            if IsValid(Ply) and not Ply:IsBot() then
                if Ply:GetPos():DistToSqr(Pos) <= RadSqr then
                    GMM_S.Anomaly.UnlockAnomaly(Ply, Key)
                end
            end
        end
    end

    GMM_S.Anomaly.CatchPlayer = function(Key, Ply)
        if IsValid(Ply) then
            GMM_S.Anomaly.UnlockAnomaly(Ply, Key)
        else
            GMM_S.Anomaly.CatchAll(Key)
        end
    end

    net.Receive("gmm_AnomalyStudyAnnounce", function(Len, Player)
        if not IsValid(Player) then return end
        if not CanStudyAnomalies(Player) then return end

        local Key = net.ReadString()
        if Key == "Silence" then return end
        local Entry = GMM_S.Anomaly.FindEntryOrNil(Key)
        if Entry == nil then return end
        local Title = Entry[3] or Key

        net.Start("gmm_AnomalyChatNotice")
        net.WriteString(Player:Nick())
        net.WriteString(Key)
        net.WriteString(Title)
        net.Broadcast()

        print("[GMM] [STATUS] PLAYER " .. string.upper(Player:Nick()) .. " DISCOVERED ANOMALY: " .. string.upper(Key))
    end)

    net.Receive("gmm_AnomalyStateRequest", function(L, Player)
        if not IsValid(Player) then return end
        local WithList = net.ReadBool()

        local Now = CurTime()
        if Now < (Player.__GMM_NextStateRequest or 0) then return end
        Player.__GMM_NextStateRequest = Now + 0.15

        GMM_S.Func.SendAnomalyState(Player, WithList)
    end)

    net.Receive("gmm_AnomalyFire", function(Len, Player)
        if not IsValid(Player) then return end
        if not CanManageAnomaliesServer(Player) then return end

        local Key        = net.ReadString()
        local Action     = 0
        local MinBits    = (#Key + 1) * 8 + 8

        if Len >= MinBits then
            Action = net.ReadUInt(8)
        end

        local Now = CurTime()
        if Now < (Player.__GMM_NextFire or 0) then return end
        Player.__GMM_NextFire = Now + 0.20

        if Action == 3 then
            local Ok = GMM_S.Func.SkipAnomalyTimer()
            print("[GMM] [STATUS] " .. Player:Nick() .. (Ok and " SKIPPED ANOMALY TIMER." or " FAILED TO SKIP ANOMALY TIMER."))
            return
        end

        if Action == 2 then
            local Ok, StoppedKey = GMM_S.Func.StopFastAnomaly()
            net.Start("gmm_AnomalyFireResult")
            net.WriteString(StoppedKey)
            net.WriteBool(Ok)
            net.WriteString(Ok and "FAST EVENT STOPPED." or "NO ACTIVE FAST EVENT!")
            net.Send(Player)
            print("[GMM] [STATUS] " .. Player:Nick() .. " STOPPED FAST ANOMALY.")
            return
        end

        if Action == 1 then
            local Ok, DurationOrErr, TargetKey = GMM_S.Func.StartFastAnomaly(Key, Player:Nick())
            net.Start("gmm_AnomalyFireResult")
            net.WriteString(TargetKey or Key)
            net.WriteBool(Ok)
            net.WriteString(Ok and ("FAST EVENT STARTED (" .. DurationOrErr .. "S)") or DurationOrErr)
            net.Send(Player)

            local LogKey = (Key == "") and "RANDOM" or Key
            print("[GMM] [STATUS] " .. Player:Nick() .. " STARTED FAST ANOMALY " .. LogKey)
            return
        end

        local Ok     = false
        local Text   = "ANOMALIES ARE DISABLED!"
        local Status = GMM_S.Func.GetAnomalyStatus()

        if Status == "Normal" or Status == "Fast" or Status == "Rare" or Status == "AllDisabled" then
            if Key == "" then
                Key, Ok, Text = GMM_S.Func.FireRandomAnomaly(Player:Nick())
            else
                Ok, Text = GMM_S.Func.FireAnomalyByKey(Key, Player:Nick())
            end
        end

        net.Start("gmm_AnomalyFireResult")
        net.WriteString(Key)
        net.WriteBool(Ok == true)
        net.WriteString(string.sub(tostring(Text or ""), 1, 200))
        net.Send(Player)

        local LogKey = (Key == "") and "RANDOM" or Key
        print("[GMM] [STATUS] " .. Player:Nick() .. " RUN ANOMALY " .. LogKey)
    end)

    net.Receive("gmm_AnomalyToggleDisabled", function(Len, Player)
        if not IsValid(Player) then return end
        if not CanManageAnomaliesServer(Player) then return end

        local Key = net.ReadString()
        local Entry = GMM_S.Anomaly.FindEntryOrNil(Key)
        if Entry == nil then return end

        local List = GMM.Anomaly.List
        local Index = nil
        for i = 1, #List do
            if List[i][2] == Key then
                Index = i
                break
            end
        end
        if Index == nil then return end

        local Mask = GMM.Anomaly.GetDisabledMask()
        local Bit = bit.lshift(1, Index - 1)

        if bit.band(Mask, Bit) ~= 0 then
            Mask = bit.band(Mask, bit.bnot(Bit))
        else
            Mask = bit.bor(Mask, Bit)
        end

        GMM_S.Func.SetAnomalyDisabledMask(Mask)
        GMM_S.Func.SendAnomalyState(nil, true)
    end)

    local function FindAnomalyKeyCaseInsensitive(InputKey)
        if InputKey == nil or InputKey == "" then return nil end
        local LowerInput = string.lower(string.Trim(InputKey))
        if LowerInput == "silence" then
            return "Silence"
        end
        local List       = GMM.Anomaly.List
        for i = 1, #List do
            local Key = List[i][2]
            if string.lower(Key) == LowerInput then
                return Key
            end
        end
        return nil
    end

    local function PrintFeedback(Ply, Message)
        if not IsValid(Ply) then
            print("[GMM] [ANOMALY] " .. Message)
        else
            Ply:PrintMessage(HUD_PRINTCONSOLE, "[GMM] [ANOMALY] " .. Message .. "\n")
        end
    end

    local function AnomalyAutoComplete(Cmd, ArgStr)
        ArgStr = string.Trim(ArgStr)
        local LowerArg = string.lower(ArgStr)
        local Results  = {}
        local List     = GMM.Anomaly.List
        for i = 1, #List do
            local Key = List[i][2]
            if ArgStr == "" or string.sub(string.lower(Key), 1, #LowerArg) == LowerArg then
                Results[#Results + 1] = Cmd .. " " .. Key
            end
        end
        if ArgStr == "" or string.sub("silence", 1, #LowerArg) == LowerArg then
            Results[#Results + 1] = Cmd .. " Silence"
        end
        return Results
    end

    concommand.Add("gmm_anomaly", function(Ply, Cmd, Args, ArgStr)
        if not CanManageAnomaliesServer(Ply) then
            PrintFeedback(Ply, "ACCESS DENIED: COMMAND IS RESTRICTED TO ADMINS.")
            return
        end

        local Requested = Args[1]
        if Requested == nil or Requested == "" then
            PrintFeedback(Ply, "Usage: gmm_anomaly <AnomalyID>")
            PrintFeedback(Ply, "Available IDs:")
            local List = GMM.Anomaly.List
            for i = 1, #List do
                PrintFeedback(Ply, "  * " .. List[i][2] .. "  [" .. List[i][3] .. "]")
            end
            PrintFeedback(Ply, "  * Silence  [" .. GMM.Anomaly.SilenceTitle .. "] (ALL DISABLED ONLY)")
            return
        end

        local RealKey = FindAnomalyKeyCaseInsensitive(Requested)
        if RealKey == nil or not isfunction(GMM_S.Anomaly[RealKey]) then
            PrintFeedback(Ply, "ERROR: UNKNOWN ANOMALY ID '" .. tostring(Requested) .. "'.")
            return
        end

        PrintFeedback(Ply, "Triggering anomaly: " .. RealKey)
        if RealKey == "Silence" then
            GMM_S.Func.FireSilence()
        else
            local Ok, Text = GMM_S.Func.FireAnomalyByKey(RealKey, IsValid(Ply) and Ply:Nick() or "SERVER")
            if not Ok then PrintFeedback(Ply, "ERROR: " .. string.upper(Text)) end
        end
    end, AnomalyAutoComplete, "Forces execution of an anomaly by ID (Admins only).")

    GMM_S.Anomaly.Reset = function(Player, ClearMapEntities)
        if IsValid(Player) then
            net.Start("gmm_AnomalyReset")
            net.Send(Player)
        else
            net.Start("gmm_AnomalyReset")
            net.Broadcast()
        end

        if ClearMapEntities == true or game.SinglePlayer() or (IsValid(Player) and CanManageAnomaliesServer(Player)) then
            local SpawnedList = GMM_S.Anomaly.Spawned or {}
            for i = #SpawnedList, 1, -1 do
                local Ent = SpawnedList[i]
                if IsValid(Ent) then
                    Ent:Remove()
                end
                table.remove(SpawnedList, i)
            end
            timer.Remove("gmm_Anomaly_Quake")
            timer.Remove("gmm_Anomaly_Rattle")
        end

        local Nick = IsValid(Player) and Player:Nick() or "SERVER"
        print("[GMM] [STATUS] RESET SIGNAL SENT FOR: [" .. string.upper(Nick) .. "]")
    end
end

if CLIENT then
    GMM_C              = GMM_C or {}
    GMM_C.Anomaly      = GMM_C.Anomaly or {}
    GMM_C.AnomalyState = GMM_C.AnomalyState or {
        Status          = "Unknown",
        EndsAt          = 0,
        Total           = 0,
        NextEndsAt      = 0,
        NextTotal       = 0,
        FastKey         = "",
        FastTitle       = "",
        FastTotal       = 0,
        LastKey         = "",
        LastTitle       = "",
        LastSource      = "",
        LastWho         = "",
        LastClock       = 0,
        LastAt          = 0,
        LastOk          = true,
        LastReply       = 0,
        DisabledMask    = 0,
        List            = {},
        ListReceived    = false,
        KnownTitles     = {},
        ResultText      = "",
        ResultOk        = true,
        ResultAt        = 0,
        Activity        = 0,
        WaveElapsed     = 0
    }

    local AnomalyState = GMM_C.AnomalyState
    local SaveFilePath = "gmm/golu_anomaly_archive.dat"

    AnomalyState.SessionCounts = AnomalyState.SessionCounts or {}
    GMM_C.Anomaly.Discovered = GMM_C.Anomaly.Discovered or {}
    GMM_C.Anomaly.List       = GMM.Anomaly.List
    AnomalyState.Unlocked    = GMM_C.Anomaly.Discovered

    GMM_C.Anomaly.GetList = function()
        return GMM.Anomaly.List
    end

    local function CanClientStudyAnomalies()
        if GMM ~= nil and GMM.Func ~= nil and isfunction(GMM.Func.CoreCompleted) then
            local Completed = GMM.Func.CoreCompleted(LocalPlayer())
            if Completed == nil or not isbool(Completed) then
                Completed = GMM.Func.CoreCompleted()
            end
            if not Completed then
                return false
            end
        end
        return true
    end

    GMM_C.Anomaly.Save = function()
        if not file.IsDir("gmm", "DATA") then
            file.CreateDir("gmm")
        end

        local ExportTable = {}
        for Key, Val in pairs(GMM_C.Anomaly.Discovered) do
            if Val == true then
                ExportTable[Key] = true
            end
        end

        local JsonData = util.TableToJSON(ExportTable, true)
        if isstring(JsonData) then
            file.Write(SaveFilePath, JsonData)
        end
    end

    GMM_C.Anomaly.Load = function()
        if file.Exists(SaveFilePath, "DATA") then
            local RawData = file.Read(SaveFilePath, "DATA")
            if isstring(RawData) and RawData ~= "" then
                local Decoded = util.JSONToTable(RawData)
                if istable(Decoded) then
                    local CleanTable = {}
                    for Key, Val in pairs(Decoded) do
                        if Val == true or isstring(Val) then
                            CleanTable[Key] = true
                        end
                    end
                    GMM_C.Anomaly.Discovered = CleanTable
                    AnomalyState.Unlocked    = CleanTable
                    return
                end
            end
        end

        GMM_C.Anomaly.Discovered = {}
        AnomalyState.Unlocked    = GMM_C.Anomaly.Discovered
    end

    GMM_C.Anomaly.IsDiscovered = function(Key)
        if not isstring(Key) or Key == "" then
            return false
        end
        return (GMM_C.Anomaly.Discovered[Key] == true)
    end

    GMM_C.Anomaly.Discover = function(Key, Title)
        if not isstring(Key) or Key == "" then return end
        if not CanClientStudyAnomalies() then return end
        if GMM_C.Anomaly.Discovered[Key] == true then return end

        GMM_C.Anomaly.Discovered[Key] = true
        AnomalyState.Unlocked[Key]    = true

        if not isstring(Title) or Title == "" then
            for i = 1, #GMM.Anomaly.List do
                if GMM.Anomaly.List[i][2] == Key then
                    Title = GMM.Anomaly.List[i][3]
                    break
                end
            end
        end

        if isstring(Title) and Title ~= "" then
            AnomalyState.KnownTitles[Key] = Title
        end

        GMM_C.Anomaly.Save()

        net.Start("gmm_AnomalyStudyAnnounce")
        net.WriteString(Key)
        net.SendToServer()

        print("[GMM] [STATUS] ANOMALY DISCOVERED: " .. string.upper(Key))
    end

    GMM_C.Anomaly.Reset = function()
        GMM_C.Anomaly.Discovered = {}
        AnomalyState.Unlocked    = GMM_C.Anomaly.Discovered

        if file.Exists(SaveFilePath, "DATA") then
            file.Delete(SaveFilePath, "DATA")
        end
        print("[GMM] [STATUS] LOCAL ANOMALIES RESET.")
    end

    concommand.Add("gmm_reset_anomalies", function()
        GMM_C.Anomaly.Reset()
    end)

    net.Receive("gmm_AnomalyDiscovered", function()
        local Key   = net.ReadString()
        local Title = net.ReadString()
        if not CanClientStudyAnomalies() then return end
        if Key ~= "" then
            GMM_C.Anomaly.Discover(Key, Title)
        end
    end)

    net.Receive("gmm_AnomalyChatNotice", function()
        local Nick  = net.ReadString()
        local Key   = net.ReadString()
        local Title = net.ReadString()

        local GoldTag   = Color(255, 215, 0)
        local GoldNick  = Color(255, 235, 120)
        local GoldText  = Color(255, 225, 80)
        local GoldTitle = Color(255, 255, 170)

        chat.AddText(
                GoldTag,   "[GMM] ",
                GoldNick,  Nick,
                GoldText,  " изучил новую аномалию: ",
                GoldTitle, Title
        )

        surface.PlaySound("woowz11/other/tada.wav")
    end)

    net.Receive("gmm_AnomalyReset", function()
        GMM_C.Anomaly.Reset()
    end)

    net.Receive("gmm_AnomalyGhost", function()
        local Count = math.Clamp(net.ReadUInt(8), 0, 16)
        local Specs = {}

        for i = 1, Count do
            Specs[#Specs + 1] = {
                Type        = net.ReadUInt(8),
                Pos         = net.ReadVector(),
                Normal      = net.ReadVector(),
                Seed        = net.ReadFloat(),
                Life        = net.ReadFloat(),
                MatIndex    = net.ReadUInt(8),
                DrawOffsetZ = net.ReadFloat()
            }
        end

        if GMM == nil or GMM.Horror == nil then return end

        for i = 1, #Specs do
            local Spec = Specs[i]
            timer.Simple((i - 1) * 0.35, function()
                if GMM == nil or GMM.Horror == nil then return end
                if isfunction(GMM.Horror.AddSyncedGhost) then
                    GMM.Horror.AddSyncedGhost(Spec)
                elseif isfunction(GMM.Horror.ForceSpawn) then
                    GMM.Horror.ForceSpawn(Spec.Type, true, true)
                end
            end)
        end
    end)

    net.Receive("gmm_AnomalyState", function()
        local Now        = RealTime()
        local Status     = net.ReadString()
        local Remaining  = net.ReadFloat()
        local Total      = net.ReadFloat()
        local FastKey    = net.ReadString()
        local FastTitle  = net.ReadString()
        local LastKey    = net.ReadString()
        local LastTitle  = net.ReadString()
        local LastSource = net.ReadString()
        local LastWho    = net.ReadString()
        local LastClock  = net.ReadUInt(32)
        local LastAgo    = net.ReadFloat()
        local LastOk     = net.ReadBool()
        local Activity   = net.ReadFloat()
        local WaveElapsed = net.ReadFloat()
        local WithList   = net.ReadBool()

        if Status == "Fast" then
            if AnomalyState.Status ~= "Fast" or Remaining > AnomalyState.FastTotal then
                AnomalyState.FastTotal = Remaining
            end
        else
            AnomalyState.FastTotal = 0
        end

        if (Status == "Normal" or Status == "Fast" or Status == "AllDisabled") and Remaining > 0 then
            AnomalyState.NextEndsAt = Now + Remaining
            if Status == "Fast" then
                AnomalyState.NextTotal = AnomalyState.FastTotal
            else
                AnomalyState.NextTotal = Total
            end
        elseif Status == "Disabled" or Status == "SpecialDisabled" or Status == "NotOnMap" or Status == "Empty" then
            AnomalyState.NextEndsAt = 0
            AnomalyState.NextTotal = 0
        end

        AnomalyState.Status     = Status
        AnomalyState.EndsAt     = Now + Remaining
        AnomalyState.Total      = Total
        AnomalyState.FastKey    = FastKey
        AnomalyState.FastTitle  = FastTitle
        AnomalyState.LastKey    = LastKey
        AnomalyState.LastTitle  = LastTitle
        AnomalyState.LastSource = LastSource
        AnomalyState.LastWho    = LastWho
        AnomalyState.LastClock  = LastClock
        AnomalyState.LastAt     = Now - LastAgo
        AnomalyState.LastOk     = LastOk
        AnomalyState.Activity   = Activity
        AnomalyState.WaveElapsed = WaveElapsed
        AnomalyState.LastReply  = Now

        if FastKey ~= "" and FastTitle ~= "" then
            AnomalyState.KnownTitles[FastKey] = FastTitle
        end
        if LastKey ~= "" and LastTitle ~= "" then
            AnomalyState.KnownTitles[LastKey] = LastTitle
        end

        if WithList then
            local Count = net.ReadUInt(8)
            local List  = {}
            for i = 1, Count do
                local EntryKey    = net.ReadString()
                local EntryTitle  = net.ReadString()
                local EntryWeight = net.ReadFloat()
                List[i] = {Key = EntryKey, Title = EntryTitle, Weight = EntryWeight}
                AnomalyState.KnownTitles[EntryKey] = EntryTitle
            end
            AnomalyState.DisabledMask = net.ReadUInt(32)
            GMM.Anomaly.DisabledMask  = AnomalyState.DisabledMask
            AnomalyState.List         = List
            AnomalyState.ListReceived = true
            GMM_C.Anomaly.List        = List
        end

        for i = 1, #AnomalyState.List do
            local Key = AnomalyState.List[i].Key
            AnomalyState.SessionCounts[Key] = net.ReadUInt(32)
        end
    end)

    net.Receive("gmm_AnomalyFireResult", function()
        local Key   = net.ReadString()
        local Ok    = net.ReadBool()
        local Text  = net.ReadString()
        local Title = Key

        if AnomalyState.KnownTitles[Key] ~= nil then
            Title = AnomalyState.KnownTitles[Key]
        end

        if Key == "Silence" then
            Title = (GMM.Anomaly and GMM.Anomaly.SilenceTitle) or "SILENCE"
        elseif Key == "" then
            Title = "СЛУЧАЙНАЯ"
        elseif not GMM_C.Anomaly.IsDiscovered(Key) then
            Title = "???"
        end

        AnomalyState.ResultOk = Ok
        AnomalyState.ResultAt = RealTime()
        if Ok then
            AnomalyState.ResultText = Title .. ": " .. Text
            return
        end

        AnomalyState.ResultText = "ОШИБКА! " .. Title .. ": " .. Text
        print("[GMM] [ERROR] ANOMALY FIRE ERROR! KEY: " .. Key .. ", TEXT: " .. Text)
    end)

    local function RequestServerState()
        net.Start("gmm_AnomalyStateRequest")
        net.WriteBool(not AnomalyState.ListReceived)
        net.SendToServer()
    end

    hook.Add("InitPostEntity", "gmm_anomaly_client_init", function()
        timer.Simple(1.5, RequestServerState)
        timer.Create("gmm_anomaly_heartbeat", 3.0, 0, function()
            if GMM ~= nil and GMM.Func ~= nil and isfunction(GMM.Func.CoreCompleted) then
                if GMM.Func.CoreCompleted() == true then
                    RequestServerState()
                end
            end
        end)
    end)

    GMM_C.Anomaly.Load()
end
