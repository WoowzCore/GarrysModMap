-- ======================================================================
-- GMM ACHIEVEMENTS SYSTEM (SHARED)
-- PURE STANDARD LUA 5.1 ONLY. NO GLUA C-OPERATORS.
-- ======================================================================

GMM                     = GMM or {}
GMM.Achievements        = GMM.Achievements or {}
GMM.Achievements.List   = GMM.Achievements.List or {}
GMM.Achievements.Order  = GMM.Achievements.Order or {}

-- ----------------------------------------------------------------------
-- REGISTRATION API
-- ----------------------------------------------------------------------
GMM.Achievements.Register = function(ID, Title, Description, Hint, Icon, ConditionFunc, IsClientCondition)
    if not isstring(ID) or ID == "" then
        return
    end

    local AchievementData = {
        ID              = ID,
        Title           = Title or "UNKNOWN ACHIEVEMENT",
        Description     = Description or "NO DESCRIPTION PROVIDED.",
        Hint            = Hint or "NO HINT AVAILABLE. NO BODY HELP YOU.",
        Icon            = Icon or "gui/info",
        Condition       = ConditionFunc or nil,
        ClientCondition = (IsClientCondition == true)
    }

    if GMM.Achievements.List[ID] == nil then
        table.insert(GMM.Achievements.Order, ID)
    end

    GMM.Achievements.List[ID] = AchievementData
end

GMM.Achievements.GetAll = function()
    return GMM.Achievements.List, GMM.Achievements.Order
end

GMM.Achievements.Get = function(ID)
    return GMM.Achievements.List[ID]
end

-- ======================================================================
-- SERVER SIDE LOGIC
-- ======================================================================
if SERVER then
    util.AddNetworkString("gmm_achievement_unlock_notify")
    util.AddNetworkString("gmm_achievement_sync_data")
    util.AddNetworkString("gmm_achievement_claim")
    util.AddNetworkString("gmm_achievement_client_sync")
    util.AddNetworkString("gmm_achievement_console_unlock")
    util.AddNetworkString("gmm_achievement_reset_request")

    -- Достижения хранятся ТОЛЬКО на клиенте в garrysmod/data/gmm/golu_glory_ledger.dat.
    -- Сервер держит копию списка в памяти на время сессии: проверяет условия,
    -- валидирует client-side заявки и не выдаёт достижения повторно.
    -- При входе клиент сам присылает свой сохранённый список.
    local function GetPlayerUnlockedTable(Player)
        if not IsValid(Player) then return {} end
        if not istable(Player.__GMMAchievementsUnlocked) then
            Player.__GMMAchievementsUnlocked = {}
        end
        return Player.__GMMAchievementsUnlocked
    end

    local function IsPlayerSynced(Player)
        return IsValid(Player) and Player.__GMMAchievementsSynced == true
    end

    local function SanitizeUnlockedTable(Source)
        local Clean = {}
        if not istable(Source) then return Clean end
        for ID, Value in pairs(Source) do
            if isstring(ID) and Value == true and GMM.Achievements.List[ID] ~= nil then
                Clean[ID] = true
            end
        end
        return Clean
    end

    local function SendSyncData(Player, Unlocked)
        if not IsValid(Player) then return end
        net.Start("gmm_achievement_sync_data")
        net.WriteTable(Unlocked)
        net.Send(Player)
    end

    GMM.Achievements.Has = function(Player, ID)
        if not IsValid(Player) then return false end
        local Unlocked = GetPlayerUnlockedTable(Player)
        return Unlocked[ID] == true
    end

    GMM.Achievements.Lock = function(Player, ID)
        if not IsValid(Player) or not Player:IsPlayer() then return end

        local Unlocked = GetPlayerUnlockedTable(Player)
        if not Unlocked[ID] and not Unlocked["all_achievements"] then return end

        Unlocked[ID] = nil

        -- Если сброшено любое достижение, то "все достижения" также блокируются
        if ID ~= "all_achievements" then
            Unlocked["all_achievements"] = nil
        end

        SendSyncData(Player, Unlocked)
    end

    GMM.Achievements.Unlock = function(Player, ID)
        if not IsValid(Player) or not Player:IsPlayer() then return end

        local Achievement = GMM.Achievements.List[ID]
        if not Achievement then return end

        local Unlocked = GetPlayerUnlockedTable(Player)
        if Unlocked[ID] == true then return end

        Unlocked[ID] = true

        net.Start("gmm_achievement_unlock_notify")
        net.WriteEntity(Player)
        net.WriteString(ID)
        net.Broadcast()

        if ID ~= "all_achievements" then
            local MetaAchievement = GMM.Achievements.List["all_achievements"]
            if MetaAchievement and isfunction(MetaAchievement.Condition) then
                if not GMM.Achievements.Has(Player, "all_achievements") then
                    if MetaAchievement.Condition(Player) == true then
                        GMM.Achievements.Unlock(Player, "all_achievements")
                    end
                end
            end
        end
    end

    net.Receive("gmm_achievement_client_sync", function(Length, Player)
        if not IsValid(Player) or not Player:IsPlayer() then return end

        local Incoming = net.ReadTable()
        local Clean = SanitizeUnlockedTable(Incoming)

        -- Сохраняем то, что успело открыться до прихода клиентского списка.
        local Existing = GetPlayerUnlockedTable(Player)
        for ID, Value in pairs(Existing) do
            if Value == true and GMM.Achievements.List[ID] ~= nil then
                Clean[ID] = true
            end
        end

        Player.__GMMAchievementsUnlocked = Clean
        Player.__GMMAchievementsSynced = true

        SendSyncData(Player, Clean)
    end)

    net.Receive("gmm_achievement_claim", function(Length, Player)
        if not IsValid(Player) or not Player:IsPlayer() then return end
        if not IsPlayerSynced(Player) then return end

        local ID = net.ReadString()
        local Achievement = GMM.Achievements.Get(ID)

        if Achievement ~= nil and Achievement.ClientCondition == true then
            if not GMM.Achievements.Has(Player, ID) then
                GMM.Achievements.Unlock(Player, ID)
            end
        end
    end)

    net.Receive("gmm_achievement_console_unlock", function(Length, Player)
        if not IsValid(Player) or not Player:IsPlayer() then return end

        GMM.Achievements.Unlock(Player, "console_master")
    end)

    -- Сброс: всех достижений либо одного конкретного ID.
    -- Клиент получает обновлённый список и перезаписывает свой локальный файл.
    GMM.Achievements.Reset = function(Player, TargetID)
        if not IsValid(Player) then return end

        if isstring(TargetID) and TargetID ~= "" and TargetID ~= "all" then
            GMM.Achievements.Lock(Player, TargetID)
            print("[GMM] [ACHIEVEMENT] RESET SINGLE [" .. string.upper(TargetID) .. "] FOR: [" .. string.upper(Player:Nick()) .. "]")
            return
        end

        Player.__GMMAchievementsUnlocked = {}
        SendSyncData(Player, {})

        print("[GMM] [ACHIEVEMENT] ALL ACHIEVEMENTS FULLY RESET FOR: [" .. string.upper(Player:Nick()) .. "]")
    end

    local function HandleResetAchievements(Player, TargetID)
        if not IsValid(Player) or not Player:IsPlayer() then
            print("[GMM] [ACHIEVEMENT] THIS COMMAND CAN ONLY BE EXECUTED BY A VALID PLAYER!")
            return
        end

        -- Если аргумент не указан или указано "all" - сбрасываем всё
        if not isstring(TargetID) or TargetID == "" or TargetID == "all" then
            GMM.Achievements.Reset(Player)
            Player:ChatPrint("[GMM] ALL ACHIEVEMENTS HAVE BEEN RESET.")
            return
        end

        TargetID = string.lower(string.Trim(TargetID))
        local Achievement = GMM.Achievements.Get(TargetID)

        if Achievement == nil then
            Player:ChatPrint("[GMM] ACHIEVEMENT '" .. TargetID .. "' NOT FOUND!")
            return
        end

        GMM.Achievements.Reset(Player, TargetID)
        Player:ChatPrint("[GMM] ACHIEVEMENT [" .. TargetID .. "] HAS BEEN RESET.")
    end

    concommand.Add("gmm_reset_achievements", function(Player, Command, Arguments)
        HandleResetAchievements(Player, Arguments and Arguments[1])
    end)

    net.Receive("gmm_achievement_reset_request", function(Length, Player)
        if not IsValid(Player) or not Player:IsPlayer() then return end

        local TargetID = net.ReadString()
        HandleResetAchievements(Player, TargetID)
    end)

    local LastConditionCheck = 0
    hook.Add("Think", "gmm_achievements_condition_evaluator", function()
        local CurrentTime = CurTime()
        if CurrentTime - LastConditionCheck < 1 then return end
        LastConditionCheck = CurrentTime

        local Players = player.GetAll()
        for i = 1, #Players do
            local Pl = Players[i]
            if IsValid(Pl) and Pl:Alive() and IsPlayerSynced(Pl) then
                for ID, Data in pairs(GMM.Achievements.List) do
                    if isfunction(Data.Condition) and not Data.ClientCondition then
                        if not GMM.Achievements.Has(Pl, ID) then
                            local Success = false
                            local Status = pcall(function()
                                Success = Data.Condition(Pl)
                            end)

                            if Status and Success == true then
                                GMM.Achievements.Unlock(Pl, ID)
                            end
                        end
                    end
                end
            end
        end
    end)
end

-- ======================================================================
-- CLIENT SIDE LOGIC
-- ======================================================================
if CLIENT then
    GMM_C                       = GMM_C or {}
    GMM_C.Achievements          = GMM_C.Achievements or {}
    GMM_C.Achievements.Queue    = GMM_C.Achievements.Queue or {}
    GMM_C.Achievements.Current  = nil

    -- Локальное хранилище достижений (общее для всех серверов, файл в garrysmod/data).
    local StorageDir  = "gmm"
    local StorageFile = "gmm/golu_glory_ledger.dat"

    local function SanitizeLocalUnlocked(Source)
        local Clean = {}
        if not istable(Source) then return Clean end
        for ID, Value in pairs(Source) do
            if isstring(ID) and Value == true then
                Clean[ID] = true
            end
        end
        return Clean
    end

    local function SaveLocalUnlocked()
        local Encoded = util.TableToJSON(SanitizeLocalUnlocked(GMM_C.Achievements.Unlocked))
        if Encoded == nil then return end
        if not file.IsDir(StorageDir, "DATA") then
            file.CreateDir(StorageDir)
        end
        file.Write(StorageFile, Encoded)
    end

    local function LoadLocalUnlocked()
        if not file.Exists(StorageFile, "DATA") then return {} end
        local Raw = file.Read(StorageFile, "DATA")
        if not Raw or Raw == "" then return {} end
        return SanitizeLocalUnlocked(util.JSONToTable(Raw))
    end

    GMM_C.Achievements.Unlocked = LoadLocalUnlocked()

    surface.CreateFont("GMM_Achievement_Title", {
        font      = "Arial",
        size      = 17,
        weight    = 800,
        antialias = true
    })

    surface.CreateFont("GMM_Achievement_Sub", {
        font      = "Arial",
        size      = 11,
        weight    = 700,
        antialias = true
    })

    surface.CreateFont("GMM_Achievement_Desc", {
        font      = "Arial",
        size      = 13,
        weight    = 400,
        antialias = true
    })

    GMM.Achievements.Has = function(Player, ID)
        return GMM_C.Achievements.Unlocked[ID] == true
    end

    local function WrapText(Text, Font, MaxWidth)
        surface.SetFont(Font)
        local Words = string.Explode(" ", Text)
        local Lines = {}
        local CurrentLine = ""

        for i = 1, #Words do
            local Word = Words[i]
            local TestLine = ""
            if CurrentLine == "" then
                TestLine = Word
            else
                TestLine = CurrentLine .. " " .. Word
            end

            local LineWidth = surface.GetTextSize(TestLine)
            if LineWidth > MaxWidth then
                if CurrentLine ~= "" then
                    table.insert(Lines, CurrentLine)
                    CurrentLine = Word
                else
                    table.insert(Lines, Word)
                    CurrentLine = ""
                end
            else
                CurrentLine = TestLine
            end
        end

        if CurrentLine ~= "" then
            table.insert(Lines, CurrentLine)
        end

        return Lines
    end

    net.Receive("gmm_achievement_sync_data", function()
        local Incoming = net.ReadTable()
        GMM_C.Achievements.Unlocked = SanitizeLocalUnlocked(Incoming)
        SaveLocalUnlocked()
    end)

    net.Receive("gmm_achievement_unlock_notify", function()
        local UnlockedPlayer = net.ReadEntity()
        local AchievementID  = net.ReadString()
        local Achievement    = GMM.Achievements.Get(AchievementID)

        local TitleText = Achievement and Achievement.Title or AchievementID

        if IsValid(UnlockedPlayer) then
            chat.AddText(
                    Color(180, 180, 180), "[GMM] ",
                    Color(255, 215, 0), UnlockedPlayer:Nick(),
                    Color(255, 255, 255), " UNLOCKED ACHIEVEMENT: ",
                    Color(255, 200, 50), "[" .. TitleText .. "]"
            )
        end

        if UnlockedPlayer == LocalPlayer() then
            local WasUnlocked = GMM_C.Achievements.Unlocked[AchievementID] == true
            GMM_C.Achievements.Unlocked[AchievementID] = true
            SaveLocalUnlocked()

            if not WasUnlocked then
                surface.PlaySound("woowz11/other/tada.wav")

                table.insert(GMM_C.Achievements.Queue, {
                    ID        = AchievementID,
                    Data      = Achievement,
                    StartTime = -1,
                    Lines     = nil
                })
            end
        end
    end)

    -- Отправляем сохранённый локальный список серверу при входе на карту/сервер.
    -- Сервер использует его только для проверки условий и защиты от повторной выдачи.
    hook.Add("InitPostEntity", "gmm_achievements_client_sync", function()
        net.Start("gmm_achievement_client_sync")
        net.WriteTable(SanitizeLocalUnlocked(GMM_C.Achievements.Unlocked))
        net.SendToServer()
    end)

    -- Регулярная проверка клиентских условий
    local LastClientConditionCheck = 0
    hook.Add("Think", "gmm_achievements_client_evaluator", function()
        local CurrentTime = RealTime()
        if CurrentTime - LastClientConditionCheck < 1 then return end
        LastClientConditionCheck = CurrentTime

        local Ply = LocalPlayer()
        if not IsValid(Ply) then return end

        for ID, Data in pairs(GMM.Achievements.List) do
            if Data.ClientCondition == true and isfunction(Data.Condition) then
                if not GMM.Achievements.Has(Ply, ID) then
                    local Success = false
                    local Status = pcall(function()
                        Success = Data.Condition(Ply)
                    end)

                    if Status and Success == true then
                        net.Start("gmm_achievement_claim")
                        net.WriteString(ID)
                        net.SendToServer()
                    end
                end
            end
        end
    end)

    -- ------------------------------------------------------------------
    -- ОТРИСОВКА ВСПЛЫВАЮЩЕЙ ПЛАШКИ (ДИНАМИЧЕСКАЯ ШИРИНА)
    -- ------------------------------------------------------------------
    GMM_C.Achievements.RenderNotification = function()
        local CurrentItem = GMM_C.Achievements.Current

        -- Извлечение из очереди и расчет размеров
        if CurrentItem == nil and #GMM_C.Achievements.Queue > 0 then
            CurrentItem           = table.remove(GMM_C.Achievements.Queue, 1)
            CurrentItem.StartTime = RealTime()

            local Title = CurrentItem.Data and CurrentItem.Data.Title or CurrentItem.ID

            -- Измеряем ширину заголовка и подзаголовка
            surface.SetFont("GMM_Achievement_Title")
            local TitleWidth = surface.GetTextSize(Title)

            surface.SetFont("GMM_Achievement_Sub")
            local SubWidth = surface.GetTextSize("ACHIEVEMENT UNLOCKED")

            -- Базовый левый отступ для текста: 66px (иконка 48 + отступы) + правый паддинг 20px
            local RequiredWidth = 66 + math.max(TitleWidth, SubWidth) + 20
            local MinWidth      = 300
            local MaxWidth      = ScrW() - 40

            CurrentItem.PanelWidth = math.Clamp(math.max(MinWidth, RequiredWidth), MinWidth, MaxWidth)

            -- Формируем перенос строк под динамическую ширину
            local DescText = CurrentItem.Data and CurrentItem.Data.Description or ""
            local AvailableTextWidth = CurrentItem.PanelWidth - 76
            CurrentItem.Lines = WrapText(DescText, "GMM_Achievement_Desc", AvailableTextWidth)

            GMM_C.Achievements.Current = CurrentItem
        end

        if CurrentItem == nil then return end

        local TimePassed     = RealTime() - CurrentItem.StartTime
        local TotalDuration  = 8.5
        local TransitionTime = 0.5

        if TimePassed >= TotalDuration then
            GMM_C.Achievements.Current = nil
            return
        end

        local SlideFraction = 1
        if TimePassed < TransitionTime then
            SlideFraction = TimePassed / TransitionTime
        elseif TimePassed > (TotalDuration - TransitionTime) then
            SlideFraction = (TotalDuration - TimePassed) / TransitionTime
        end
        SlideFraction = math.Clamp(SlideFraction, 0, 1)

        local PanelWidth  = CurrentItem.PanelWidth or 300
        local PanelHeight = 64
        local MarginX     = 20
        local MarginY     = 20

        local TargetY = ScrH() - PanelHeight - MarginY
        local HiddenY = ScrH() + 10
        local DrawY   = Lerp(SlideFraction, HiddenY, TargetY)
        local DrawX   = ScrW() - PanelWidth - MarginX

        -- Тёмный фон
        draw.RoundedBox(0, DrawX, DrawY, PanelWidth, PanelHeight, Color(12, 12, 12, 240))

        -- Иконка
        local IconMaterial = Material(CurrentItem.Data and CurrentItem.Data.Icon or "gui/info")
        surface.SetDrawColor(255, 255, 255, 255)
        surface.SetMaterial(IconMaterial)
        surface.DrawTexturedRect(DrawX + 8, DrawY + 8, 48, 48)

        surface.SetDrawColor(80, 80, 80, 255)
        surface.DrawOutlinedRect(DrawX + 8, DrawY + 8, 48, 48)

        -- Заголовок и подзаголовок
        local TextX = DrawX + 66
        draw.SimpleText("ACHIEVEMENT UNLOCKED", "GMM_Achievement_Sub", TextX, DrawY + 8, Color(220, 160, 40, 255), TEXT_ALIGN_LEFT)

        local Title = CurrentItem.Data and CurrentItem.Data.Title or CurrentItem.ID
        draw.SimpleText(Title, "GMM_Achievement_Title", TextX, DrawY + 22, Color(240, 240, 240, 255), TEXT_ALIGN_LEFT)

        -- Обрезка описания
        render.SetScissorRect(DrawX + 66, DrawY + 38, DrawX + PanelWidth - 6, DrawY + PanelHeight - 4, true)

        if CurrentItem.Lines ~= nil then
            for i = 1, #CurrentItem.Lines do
                local LineY = DrawY + 38 + (i - 1) * 14
                draw.SimpleText(CurrentItem.Lines[i], "GMM_Achievement_Desc", TextX, LineY, Color(160, 160, 160, 255), TEXT_ALIGN_LEFT)
            end
        end

        render.SetScissorRect(0, 0, 0, 0, false)

        -- Рамка
        surface.SetDrawColor(180, 140, 40, 255)
        surface.DrawOutlinedRect(DrawX, DrawY, PanelWidth, PanelHeight)
    end

    hook.Add("HUDPaint", "gmm_achievements_render_notification", function()
        GMM_C.Achievements.RenderNotification()
    end)
end

-- ======================================================================
-- РЕГИСТРАЦИЯ ВСЕХ ДОСТИЖЕНИЙ
-- ======================================================================

GMM.Achievements.Register(
    "welcome",
    "ДОБРО ПОЖАЛОВАТЬ!",
    "ДОБРО ПОЖАЛОВАТЬ В GMM! ВЫ ТУТ НЕ НАВСЕГДА! МЫ ВАС НЕ ИЗУЧЕМ, И НЕ РЕШИМ. ЗАБИРАТЬ ВАС ИЛИ НЕТ! ИГРАЙТЕ СЕБЕ СПОКОЙНО :)",
    "Этот текст невозможно увидеть",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/png/achievements/welcome.png",
    function(Player)
        return GMM.Valid and GMM_C.Func.HasAcceptedWarning()
    end,
    true
)

GMM.Achievements.Register(
    "all_achievements",
    "ТЫ ЧЕМПИОН!!! (сок)",
    "Ну чё..... ну всё наверное, удаляй мод ты всё прошёл, тебе делать больше нечего",
    "Откройте все остальные достижения в GMM",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/png/achievements/all.png",
    function(Player)
        local TotalOther = 0

        for ID, Data in pairs(GMM.Achievements.List) do
            if ID ~= "all_achievements" then
                TotalOther = TotalOther + 1
                if not GMM.Achievements.Has(Player, ID) then
                    return false
                end
            end
        end

        return TotalOther > 0
    end,
    false
)

GMM.Achievements.Register(
    "maze_completed",
    "Я нашёл нечто странное",
    "Увиденное вами не принесло вам никакого удовольствия, вы считаете это потерянное время",
    "Найдите выход из Goofy лабиринта",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/png/achievements/maze.png",
    function()
        return GMM.Func ~= nil and isfunction(GMM.Func.MazeCompleted) and GMM.Func.MazeCompleted() == true and GMM.Maps.f5099cd
    end,
    true
)

GMM.Achievements.Register(
    "core_completed",
    "Задания от GOLU?",
    "Не... не думаю что это ЛИЧНО golu писал вам, скорее какой-то вувз мбмб",
    "Завершите вкладку Core",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/png/achievements/core.png",
    function()
        return GMM.Func ~= nil and isfunction(GMM.Func.CoreCompleted) and GMM.Func.CoreCompleted()
    end,
    true
)

GMM.Achievements.Register(
    "core_effects_seen",
    "CORE-EFFECTS",
    "SIGTERM",
    "Хотя-бы раз включите все эффекты во вкладке Core",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/png/achievements/core_effects.png",
    function()
        local Effects = GMM_C and GMM_C.CoreEffects
        local Seen = Effects and Effects.Seen
        return istable(Seen) and Seen.sigterm == true and Seen.echo == true and Seen.lights == true
    end,
    true
)

GMM.Achievements.Register(
    "level0_completed",
    "Вверный пароль.",
    "Это было придумано ради прикола, да ведь?",
    "Ну поспрашивайте чела, мб скажет он пароль нормально? Вы знали если вы будете спамить в поле для ввода пароля, ВЫ ВЗОРВЁТЕСЬ? попробуйте медленее",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/png/achievements/level0.png",
    function()
        return GMM.Func ~= nil and isfunction(GMM.Func.Level0Completed) and GMM.Func.Level0Completed() == true
    end,
    true
)

GMM.Achievements.Register(
    "all_anomalies",
    "Наблюдатель",
    "Вы видели каждую бреш в живости GMM, она это запомнила)))",
    "Изучите или переживите все типы аномалий (сначала выполните Core)",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/png/achievements/all_anomalies.png",
    function()
        if not (GMM.Func ~= nil and isfunction(GMM.Func.CoreCompleted) and GMM.Func.CoreCompleted()) then
            return false
        end

        local List = GMM.Anomaly and GMM.Anomaly.List
        if not istable(List) then return false end

        local Discovered = (GMM_C and GMM_C.Anomaly and GMM_C.Anomaly.Discovered)
                or (GMM_C and GMM_C.AnomalyState and GMM_C.AnomalyState.Unlocked)
        if not istable(Discovered) then return false end

        local TotalRequired = 0
        local TotalFound    = 0

        for i = 1, #List do
            local Item = List[i]
            local Key  = istable(Item) and Item[2] or Item

            if isstring(Key) and Key ~= "" then
                TotalRequired = TotalRequired + 1
                if Discovered[Key] == true then
                    TotalFound = TotalFound + 1
                end
            end
        end

        if TotalRequired == 0 then
            return false
        end

        return TotalFound >= TotalRequired
    end,
    true
)

GMM.Achievements.Register(
    "console_master",
    "В GMM есть команды?",
    "Я скажу вам честно, половина команд вас убьёт",
    "Введите нужную консольную команду, что-бы разблокировать",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/png/achievements/console.png",
    nil
)

GMM.Achievements.Register(
    "darkmaze_completed",
    "DARKMAZE - WoowzCore Java Unlocked?",
    "а?",
    "Пройдите i_will_never_see_it_again.bsp",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/png/achievements/darkmaze.png",
    nil
)

GMM.Achievements.Register(
    "darkmaze_big_completed",
    "Это ничего не даёт, просто для галочки)",
    "Это было НУУУУУУДНОООО.........",
    "Пройдите i_will_never_see_it_again.bsp, но на редкой вариации... (128x128)",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/png/achievements/darkmaze_big.png",
    nil
)

GMM.Achievements.Register(
    "darkmaze_super_completed",
    "SUPERPROMEGADARKMAZEEEER!!!!!!!",
    "Я ЕБАЛ ЭТОТ ХАОССС!!!!!!!!! ТЫ СУКА ЭТО СДЕЛАЛ!!!! ТЫ УБИЛ НАХУЙ РАЗРАБОТЧИКА ПОБЕДИВ ЕГО НАХУЙ!",
    "Пройдите i_will_never_see_it_again.bsp, но на... СУПЕР редкой вариации... это будет сложно!!! (512x512)",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/png/achievements/darkmaze_super.png",
    nil
)

GMM.Achievements.Register(
    "goofy",
    "HELPME",
    "Мне этот форк больше всех остальных карт нравится...",
    "Зайдите на \"адекватную\" версию...",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/png/achievements/goofy.png",
    function()
        return GMM.Maps ~= nil and GMM.Maps.Goofy == true and GMM_C.Func.HasAcceptedWarning()
    end,
    true
)

GMM.Achievements.Register(
    "toiletmap",
    "TOILETMAP",
    "Сука ты сделОН СДЕЛАЛ НАВМЕШ!!! УРА!!!амим опять всё делать???",
    "Зайдите на туалетную карту...",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/png/achievements/toilet.png",
    function()
        return GMM.Maps ~= nil and GMM.Maps.SToilet == true and GMM_C.Func.HasAcceptedWarning()
    end,
    true
)

GMM.Achievements.Register(
    "silence",
    "SILENCE",
    "Все аномалии отключены. Но SILENCE не пусто - оно смотрит в ответ",
    "Аномалия без аномалии... Выключите всё",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/png/achievements/silence.png",
    function()
        local Silence = GMM_C and GMM_C.Silence
        if Silence == nil then return false end
        return Silence.Active == true or (tonumber(Silence.FogAmount) or 0) > 0.05
    end,
    true
)

GMM.Achievements.Register(
    "terminal",
    "CMD.exe",
    "Попробуйте: home",
    "Введите нужную команду в терминал на карте",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/png/achievements/terminal.png",
    nil
)