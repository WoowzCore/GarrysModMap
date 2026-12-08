-- ======================================================================
-- GMM ANOMALIES SUBSYSTEM (SHARED CORE & CONTROLLER)
-- STRICT PURE LUA 5.1 ONLY. NO GLUA OPERATORS.
-- ======================================================================

GMM         = GMM or {}
GMM.Anomaly = GMM.Anomaly or {}

-- ----------------------------------------------------------------------
-- 1. ОБЩИЙ РЕЕСТР АНОМАЛИЙ (SHARED)
-- ----------------------------------------------------------------------
GMM.Anomaly.List = {
    { 20, "Shake",        "Shak1Gravitos10n" },
    { 20, "PlaySound",    "WE1ЯDamBIEnts10n" },
    { 20, "Interact",     "INT=эrac-Tion?"   },
    { 10, "SpawnEntity",  "Spawn1on"         },
    { 12, "Modify",       "Mod1F1cation"     },
    { 1 , "Magnet",       "GraV1-TOPhoresis" },
    { 4 , "Vanish",       "DEL;TE-tions"     },
    { 1 , "RenderGlitch", "GlLiCHtceesi1on"  },
    { 12, "Teleport",     "D1SL0cat1on_Sh1ft"},
    { 3 , "Awaken",       "L1FE-UNL1FE"      }
}

GMM.Anomaly.GetList = function()
    return GMM.Anomaly.List
end

-- ======================================================================
-- SERVER SIDE (CORE, DISCOVERY, TIMERS & NETWORKING)
-- ======================================================================
if SERVER then
    -- ------------------------------------------------------------------
    -- 1. РЕГИСТРАЦИЯ СЕТЕВЫХ СТРОК
    -- ------------------------------------------------------------------
    util.AddNetworkString("gmm_AnomalyDiscovered")
    util.AddNetworkString("gmm_AnomalyStudyAnnounce")
    util.AddNetworkString("gmm_AnomalyChatNotice")
    util.AddNetworkString("gmm_AnomalyReset")
    util.AddNetworkString("gmm_AnomalyStateRequest")
    util.AddNetworkString("gmm_AnomalyState")
    util.AddNetworkString("gmm_AnomalyFire")
    util.AddNetworkString("gmm_AnomalyFireResult")

    -- ------------------------------------------------------------------
    -- 2. ИНИЦИАЛИЗАЦИЯ ТАБЛИЦ
    -- ------------------------------------------------------------------
    GMM_S                 = GMM_S or {}
    GMM_S.Func            = GMM_S.Func or {}
    GMM_S.Anomaly         = GMM_S.Anomaly or {}
    GMM_S.Anomaly.Spawned = GMM_S.Anomaly.Spawned or {}

    -- ------------------------------------------------------------------
    -- 3. ВСПОМОГАТЕЛЬНЫЕ ФУНКЦИИ И ИНТЕРВАЛЫ
    -- ------------------------------------------------------------------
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

    GMM_S.Func.GetAnomalyInterval = function()
        if GMM.Maps ~= nil and GMM.Maps.Goofy then return 0.5 end
        if GMM.ConVars ~= nil and isfunction(GMM.ConVars.GetFloat) then
            return GMM.ConVars.GetFloat("anomalies_timer")
        end
        return 30.0
    end

    GMM_S.Func.ResetAnomalyTimer = function()
        if GMM_S.AnomalyState == nil then return end
        GMM_S.AnomalyState.NextTick = CurTime() + GMM_S.Func.GetAnomalyInterval()
    end

    GMM_S.AnomalyState = GMM_S.AnomalyState or {
        NextTick    = CurTime() + GMM_S.Func.GetAnomalyInterval(),
        NextRare    = 0,
        FastEndTime = 0,
        FastAnomaly = nil,

        LastKey     = "",
        LastTitle   = "",
        LastSource  = "",
        LastWho     = "",
        LastClock   = 0,
        LastCurTime = 0,
        LastOk      = true
    }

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
        if game.SinglePlayer() then return true end
        if Ply:IsListenServerHost() then return true end
        if Ply:IsSuperAdmin() then return true end
        if Ply:IsAdmin() then return true end
        return false
    end

    -- ------------------------------------------------------------------
    -- 4. ПОИСК ЗАПИСЕЙ И РАНДОМИЗАТОР
    -- ------------------------------------------------------------------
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
        local List = GMM.Anomaly.List
        if #List == 0 then return nil end

        local TotalWeight = 0
        for i = 1, #List do
            TotalWeight = TotalWeight + List[i][1]
        end

        local RandomChoice  = math.random(1, TotalWeight)
        local CurrentWeight = 0

        for i = 1, #List do
            CurrentWeight = CurrentWeight + List[i][1]
            if RandomChoice <= CurrentWeight then
                return GMM_S.Anomaly[List[i][2]]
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
    end

    -- ------------------------------------------------------------------
    -- 5. ЗАПУСК И ОСТАНОВКА АНОМАЛИЙ
    -- ------------------------------------------------------------------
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
            print("[GMM] [ERROR] ANOMALY SELECTION FAILED!")
            return
        end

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

    GMM_S.Func.StopFastAnomaly = function()
        local State = GMM_S.AnomalyState
        if State == nil or State.FastAnomaly == nil then
            return false, "NO ACTIVE FAST EVENT!"
        end

        local Entry = GMM_S.Func.FindFastEntryOrNil()
        local StoppedKey = (Entry ~= nil) and Entry[2] or ""

        State.FastAnomaly = nil
        State.FastEndTime = 0
        State.NextTick    = CurTime() + GMM_S.Func.GetAnomalyInterval()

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

        local Ok, Error = pcall(TargetFunc)
        GMM_S.Func.RememberAnomaly(TargetEntry, "Fast", Who, Ok)

        GMM_S.Func.SendAnomalyState(nil, false)
        return true, tostring(Duration), TargetEntry[2]
    end

    GMM_S.Func.GetAnomalyStatus = function()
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
        if Rare then return "Rare" end

        return "Normal"
    end

    -- ------------------------------------------------------------------
    -- 6. СИНХРОНИЗАЦИЯ СОСТОЯНИЯ С КЛИЕНТАМИ
    -- ------------------------------------------------------------------
    GMM_S.Func.SendAnomalyState = function(Player, WithList)
        local State  = GMM_S.AnomalyState
        local Status = GMM_S.Func.GetAnomalyStatus()

        local Now = CurTime()
        local Remaining = 0
        local Total     = 0
        local FastKey   = ""
        local FastTitle = ""

        if State ~= nil then
            if Status == "Normal" then
                Remaining = math.max((State.NextTick or 0) - Now, 0)
                Total     = GMM_S.Func.GetAnomalyInterval()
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
        net.WriteBool(WithList == true)

        if WithList then
            local List  = GMM.Anomaly.List
            local Count = math.min(#List, 255)
            net.WriteUInt(Count, 8)
            for i = 1, Count do
                net.WriteString(List[i][2])
                net.WriteString(List[i][3])
                net.WriteUInt(List[i][1], 16)
            end
        end

        if IsValid(Player) then
            net.Send(Player)
        else
            net.Broadcast()
        end
    end

    -- ------------------------------------------------------------------
    -- 7. ТАЙМЕРЫ ЖИЗНЕННОГО ЦИКЛА АНОМАЛИЙ
    -- ------------------------------------------------------------------
    timer.Create("gmm_AnomalyTimer", 0.1, 0, function()
        local State    = GMM_S.AnomalyState
        local T        = CurTime()
        local Interval = GMM_S.Func.GetAnomalyInterval()

        if GMM_S.Func.IsRegularAnomalies() then
            State.NextRare = 0

            if State.FastAnomaly ~= nil then
                if T <= State.FastEndTime then
                    GMM_S.Func.FireAnomaly(true)
                    return
                end

                State.FastAnomaly = nil
                State.NextTick    = T + Interval
                GMM_S.Func.SendAnomalyState(nil, false)
                return
            end

            if T < State.NextTick then return end

            State.NextTick = T + Interval
            GMM_S.Func.FireAnomaly(true)
            return
        end

        if State.FastAnomaly ~= nil then
            State.FastAnomaly = nil
            GMM_S.Func.SendAnomalyState(nil, false)
        end
        State.NextTick = T + Interval

        if not GMM_S.Func.IsRareAnomalies() then
            State.NextRare = 0
            return
        end

        if State.NextRare == 0 then
            State.NextRare = T + GMM_S.Func.GetRareDelay()
            return
        end

        if T < State.NextRare then return end

        State.NextRare = T + GMM_S.Func.GetRareDelay()
        GMM_S.Func.FireAnomaly(false)
    end)

    cvars.AddChangeCallback("gmm_convar_anomalies_timer", function(Name, OldValue, NewValue)
        GMM_S.Func.ResetAnomalyTimer()
    end, "gmm_AnomalyTimerReset")

    -- ------------------------------------------------------------------
    -- 8. ИЗУЧЕНИЕ АНОМАЛИЙ (API И СЕТЕВЫЕ ТРИГГЕРЫ)
    -- ------------------------------------------------------------------
    GMM_S.Anomaly.UnlockAnomaly = function(Ply, Key)
        if not IsValid(Ply) or Ply:IsBot() then return end
        if not CanStudyAnomalies(Ply) then return end

        local Entry = GMM_S.Anomaly.FindEntryOrNil(Key)
        local Title = Key
        if Entry ~= nil and Entry[3] ~= nil then
            Title = Entry[3]
        end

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

    -- ------------------------------------------------------------------
    -- 9. СЕТЕВЫЕ ОБРАБОТЧИКИ СЕРВЕРА
    -- ------------------------------------------------------------------
    net.Receive("gmm_AnomalyStudyAnnounce", function(Len, Player)
        if not IsValid(Player) then return end
        if not CanStudyAnomalies(Player) then return end

        local Key = net.ReadString()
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

        if Status == "Normal" or Status == "Fast" or Status == "Rare" then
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

    -- ------------------------------------------------------------------
    -- 10. КОНСОЛЬНАЯ КОМАНДА И СБРОС
    -- ------------------------------------------------------------------
    local function FindAnomalyKeyCaseInsensitive(InputKey)
        if InputKey == nil or InputKey == "" then return nil end
        local LowerInput = string.lower(string.Trim(InputKey))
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
            return
        end

        local RealKey = FindAnomalyKeyCaseInsensitive(Requested)
        if RealKey == nil or not isfunction(GMM_S.Anomaly[RealKey]) then
            PrintFeedback(Ply, "ERROR: UNKNOWN ANOMALY ID '" .. tostring(Requested) .. "'.")
            return
        end

        PrintFeedback(Ply, "Triggering anomaly: " .. RealKey)
        GMM_S.Anomaly[RealKey]()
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

-- ======================================================================
-- CLIENT SIDE (STORAGE, DISCOVERY, UI STATE & CHAT NOTICES)
-- ======================================================================
if CLIENT then
    GMM_C              = GMM_C or {}
    GMM_C.Anomaly      = GMM_C.Anomaly or {}
    GMM_C.AnomalyState = GMM_C.AnomalyState or {
        Status          = "Unknown",
        EndsAt          = 0,
        Total           = 0,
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
        List            = {},
        ListReceived    = false,
        KnownTitles     = {},
        ResultText      = "",
        ResultOk        = true,
        ResultAt        = 0
    }

    local AnomalyState = GMM_C.AnomalyState
    local SaveFilePath = "gmm/studied_anomalies.json"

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

    -- ------------------------------------------------------------------
    -- СОХРАНЕНИЕ И ЗАГРУЗКА
    -- ------------------------------------------------------------------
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

    -- ------------------------------------------------------------------
    -- API ИЗУЧЕНИЯ
    -- ------------------------------------------------------------------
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
            file.Delete(SaveFilePath)
        end
        print("[GMM] [STATUS] LOCAL ANOMALIES RESET.")
    end

    concommand.Add("gmm_reset_anomalies", function()
        GMM_C.Anomaly.Reset()
    end)

    -- ------------------------------------------------------------------
    -- СЕТЕВЫЕ ПРИЁМНИКИ КЛИЕНТА
    -- ------------------------------------------------------------------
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
        local WithList   = net.ReadBool()

        if Status == "Fast" then
            if AnomalyState.Status ~= "Fast" or Remaining > AnomalyState.FastTotal then
                AnomalyState.FastTotal = Remaining
            end
        else
            AnomalyState.FastTotal = 0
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
        AnomalyState.LastReply  = Now

        if FastKey ~= "" and FastTitle ~= "" then
            AnomalyState.KnownTitles[FastKey] = FastTitle
        end
        if LastKey ~= "" and LastTitle ~= "" then
            AnomalyState.KnownTitles[LastKey] = LastTitle
        end

        if not WithList then return end
        local Count = net.ReadUInt(8)
        local List  = {}
        for i = 1, Count do
            local EntryKey    = net.ReadString()
            local EntryTitle  = net.ReadString()
            local EntryWeight = net.ReadUInt(16)
            List[i] = {Key = EntryKey, Title = EntryTitle, Weight = EntryWeight}
            AnomalyState.KnownTitles[EntryKey] = EntryTitle
        end
        AnomalyState.List         = List
        AnomalyState.ListReceived = true
        GMM_C.Anomaly.List        = List
    end)

    net.Receive("gmm_AnomalyFireResult", function()
        local Key   = net.ReadString()
        local Ok    = net.ReadBool()
        local Text  = net.ReadString()
        local Title = Key

        if AnomalyState.KnownTitles[Key] ~= nil then
            Title = AnomalyState.KnownTitles[Key]
        end

        if Key == "" then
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

    -- ------------------------------------------------------------------
    -- ФОНОВЫЙ ОПРОС СЕРВЕРА
    -- ------------------------------------------------------------------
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