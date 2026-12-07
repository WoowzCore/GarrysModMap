-- ======================================================================
-- GMM ACHIEVEMENTS SYSTEM (SHARED)
-- PURE LUA 5.1 ONLY. NO GLUA C-OPERATORS. ALL LOGS IN UPPERCASE ENGLISH.
-- ======================================================================

GMM                     = GMM or {}
GMM.Achievements        = GMM.Achievements or {}
GMM.Achievements.List   = GMM.Achievements.List or {}
GMM.Achievements.Order  = GMM.Achievements.Order or {}

-- ----------------------------------------------------------------------
-- REGISTRATION API
-- ----------------------------------------------------------------------
GMM.Achievements.Register = function(ID, Title, Description, Hint, Icon, ConditionFunc)
    if not isstring(ID) or ID == "" then
        error("[GMM] [ERROR] ACHIEVEMENT REGISTRATION FAILED: INVALID ID PROVIDED!")
        return
    end

    local AchievementData = {
        ID          = ID,
        Title       = Title or "UNKNOWN ACHIEVEMENT",
        Description = Description or "NO DESCRIPTION PROVIDED.",
        Hint        = Hint or "NO HINT AVAILABLE. nobody help you...",
        Icon        = Icon or "gui/info",
        Condition   = ConditionFunc or nil
    }

    if GMM.Achievements.List[ID] == nil then
        table.insert(GMM.Achievements.Order, ID)
    end

    GMM.Achievements.List[ID] = AchievementData
end

-- Получение всех зарегистрированных достижений (для меню в будущем)
GMM.Achievements.GetAll = function()
    return GMM.Achievements.List, GMM.Achievements.Order
end

-- Получение данных конкретного достижения
GMM.Achievements.Get = function(ID)
    return GMM.Achievements.List[ID]
end

-- ======================================================================
-- SERVER SIDE LOGIC
-- ======================================================================
if SERVER then
    util.AddNetworkString("gmm_achievement_unlock_notify")
    util.AddNetworkString("gmm_achievement_sync_data")
    util.AddNetworkString("gmm_achievement_reset_request")

    -- ------------------------------------------------------------------
    -- DATA MANAGEMENT (SAVING VIA PDATA)
    -- ------------------------------------------------------------------
    local function GetPlayerUnlockedTable(Player)
        if not IsValid(Player) then return {} end
        local RawData = Player:GetPData("gmm_achievements_json", "{}")
        local Table   = util.JSONToTable(RawData)
        if not istable(Table) then
            Table = {}
        end
        return Table
    end

    local function SavePlayerUnlockedTable(Player, Table)
        if not IsValid(Player) then return end
        local JsonString = util.TableToJSON(Table)
        Player:SetPData("gmm_achievements_json", JsonString)
    end

    -- ------------------------------------------------------------------
    -- UNLOCK LOGIC
    -- ------------------------------------------------------------------
    GMM.Achievements.Has = function(Player, ID)
        if not IsValid(Player) then return false end
        local Unlocked = GetPlayerUnlockedTable(Player)
        return Unlocked[ID] == true
    end

    GMM.Achievements.Unlock = function(Player, ID)
        if not IsValid(Player) or not Player:IsPlayer() then return end

        local Achievement = GMM.Achievements.List[ID]
        if not Achievement then
            print("[GMM] [WARN] ATTEMPT TO UNLOCK UNREGISTERED ACHIEVEMENT: [" .. tostring(ID) .. "]")
            return
        end

        local Unlocked = GetPlayerUnlockedTable(Player)
        if Unlocked[ID] then
            return
        end

        Unlocked[ID] = true
        SavePlayerUnlockedTable(Player, Unlocked)

        print("[GMM] [ACHIEVEMENT] PLAYER [" .. string.upper(Player:Nick()) .. "] UNLOCKED [" .. string.upper(ID) .. "]!")

        -- Оповещаем всех клиентов
        net.Start("gmm_achievement_unlock_notify")
        net.WriteEntity(Player)
        net.WriteString(ID)
        net.Broadcast()
    end

    -- ------------------------------------------------------------------
    -- RESET LOGIC
    -- ------------------------------------------------------------------
    GMM.Achievements.Reset = function(Player)
        if not IsValid(Player) then return end

        SavePlayerUnlockedTable(Player, {})

        net.Start("gmm_achievement_sync_data")
        net.WriteTable({})
        net.Send(Player)

        print("[GMM] [ACHIEVEMENT] PROGRESS HAS BEEN FULLY RESET FOR: [" .. string.upper(Player:Nick()) .. "]")
    end

    local function CommandResetAchievements(Player, Command, Arguments)
        if not IsValid(Player) then
            print("[GMM] [WARN] THIS COMMAND CAN ONLY BE EXECUTED BY A VALID PLAYER!")
            return
        end

        GMM.Achievements.Reset(Player)
        Player:ChatPrint("[GMM] YOUR ACHIEVEMENTS HAVE BEEN RESET.")
    end

    concommand.Add("gmm_reset_achievements", CommandResetAchievements)

    -- ------------------------------------------------------------------
    -- HOOKS (SERVER)
    -- ------------------------------------------------------------------
    hook.Add("PlayerInitialSpawn", "gmm_achievements_player_sync", function(Player)
        timer.Simple(1, function()
            if IsValid(Player) then
                local Unlocked = GetPlayerUnlockedTable(Player)
                net.Start("gmm_achievement_sync_data")
                net.WriteTable(Unlocked)
                net.Send(Player)
            end
        end)
    end)

    -- Периодическая проверка условий
    local LastConditionCheck = 0
    hook.Add("Think", "gmm_achievements_condition_evaluator", function()
        local CurrentTime = CurTime()
        if CurrentTime - LastConditionCheck < 1 then return end
        LastConditionCheck = CurrentTime

        local Players = player.GetAll()
        for i = 1, #Players do
            local Pl = Players[i]
            if IsValid(Pl) and Pl:Alive() then
                for ID, Data in pairs(GMM.Achievements.List) do
                    if isfunction(Data.Condition) then
                        if not GMM.Achievements.Has(Pl, ID) then
                            local Success = false
                            local Status, ErrorMessage = pcall(function()
                                Success = Data.Condition(Pl)
                            end)

                            if not Status then
                                print("[GMM] [ERROR] CONDITION EVALUATION FAILED FOR [" .. string.upper(ID) .. "]: " .. string.upper(tostring(ErrorMessage)))
                            elseif Success then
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
    GMM_C                     = GMM_C or {}
    GMM_C.Achievements        = GMM_C.Achievements or {}
    GMM_C.Achievements.Unlocked = GMM_C.Achievements.Unlocked or {}
    GMM_C.Achievements.Queue    = GMM_C.Achievements.Queue or {}
    GMM_C.Achievements.Current  = nil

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

    -- ------------------------------------------------------------------
    -- NET RECEIVERS
    -- ------------------------------------------------------------------
    net.Receive("gmm_achievement_sync_data", function()
        GMM_C.Achievements.Unlocked = net.ReadTable()
    end)

    net.Receive("gmm_achievement_unlock_notify", function()
        local UnlockedPlayer = net.ReadEntity()
        local AchievementID  = net.ReadString()
        local Achievement    = GMM.Achievements.Get(AchievementID)

        local TitleText = Achievement and Achievement.Title or AchievementID

        -- Оповещение в общий чат
        if IsValid(UnlockedPlayer) then
            chat.AddText(
                    Color(180, 180, 180), "[GMM] ",
                    Color(255, 215, 0), UnlockedPlayer:Nick(),
                    Color(255, 255, 255), " UNLOCKED ACHIEVEMENT: ",
                    Color(255, 200, 50), "[" .. TitleText .. "]"
            )
        end

        -- Всплывающее окно и звук для локального игрока
        if UnlockedPlayer == LocalPlayer() then
            GMM_C.Achievements.Unlocked[AchievementID] = true
            surface.PlaySound("woowz11/other/tada.wav")

            table.insert(GMM_C.Achievements.Queue, {
                ID        = AchievementID,
                Data      = Achievement,
                StartTime = -1
            })
        end
    end)

    -- ------------------------------------------------------------------
    -- RENDER HUD NOTIFICATION (BOTTOM-RIGHT POPUP)
    -- ------------------------------------------------------------------
    GMM_C.Achievements.RenderNotification = function()
        local CurrentItem = GMM_C.Achievements.Current

        -- Извлечение из очереди
        if CurrentItem == nil and #GMM_C.Achievements.Queue > 0 then
            CurrentItem = table.remove(GMM_C.Achievements.Queue, 1)
            CurrentItem.StartTime = RealTime()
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

        -- Вычисление скольжения
        local SlideFraction = 1
        if TimePassed < TransitionTime then
            SlideFraction = TimePassed / TransitionTime
        elseif TimePassed > (TotalDuration - TransitionTime) then
            SlideFraction = (TotalDuration - TimePassed) / TransitionTime
        end
        SlideFraction = math.Clamp(SlideFraction, 0, 1)

        local PanelWidth  = 300
        local PanelHeight = 64
        local MarginX     = 20
        local MarginY     = 20

        local TargetY = ScrH() - PanelHeight - MarginY
        local HiddenY = ScrH() + 10
        local DrawY   = Lerp(SlideFraction, HiddenY, TargetY)
        local DrawX   = ScrW() - PanelWidth - MarginX

        -- Подложка
        draw.RoundedBox(0, DrawX, DrawY, PanelWidth, PanelHeight, Color(12, 12, 12, 240))
        surface.SetDrawColor(180, 140, 40, 255)
        surface.DrawOutlinedRect(DrawX, DrawY, PanelWidth, PanelHeight)

        -- Иконка
        local IconMaterial = Material(CurrentItem.Data and CurrentItem.Data.Icon or "gui/info")
        surface.SetDrawColor(255, 255, 255, 255)
        surface.SetMaterial(IconMaterial)
        surface.DrawTexturedRect(DrawX + 8, DrawY + 8, 48, 48)

        surface.SetDrawColor(80, 80, 80, 255)
        surface.DrawOutlinedRect(DrawX + 8, DrawY + 8, 48, 48)

        -- Текстовая информация
        local TextX = DrawX + 66
        draw.SimpleText("ACHIEVEMENT UNLOCKED", "GMM_Achievement_Sub", TextX, DrawY + 8, Color(220, 160, 40, 255), TEXT_ALIGN_LEFT)

        local Title = CurrentItem.Data and CurrentItem.Data.Title or CurrentItem.ID
        draw.SimpleText(Title, "GMM_Achievement_Title", TextX, DrawY + 22, Color(240, 240, 240, 255), TEXT_ALIGN_LEFT)

        local Description = CurrentItem.Data and CurrentItem.Data.Description or ""
        draw.SimpleText(Description, "GMM_Achievement_Desc", TextX, DrawY + 42, Color(160, 160, 160, 255), TEXT_ALIGN_LEFT)
    end

    hook.Add("HUDPaint", "gmm_achievements_render_notification", function()
        GMM_C.Achievements.RenderNotification()
    end)
end

-- ======================================================================
-- DEFAULT ACHIEVEMENTS REGISTRATION
-- Arguments: ID, Title, Description, Hint, Icon, ConditionFunc
-- ======================================================================
GMM.Achievements.Register(
        "enter_the_void",
        "THE DEEPEST DREAM",
        "Fall beyond the boundaries of reality.",
        "Drop down into the deepest abyss beneath the world.",
        "icon16/world.png",
        function(Player)
            return Player:GetPos().z < -4500
        end
)

GMM.Achievements.Register(
        "first_awakening",
        "FIRST AWAKENING",
        "Connect and step into the empty halls.",
        "Spawn on any map and start walking around.",
        "icon16/door_in.png",
        function(Player)
            return Player:Alive() and (Player:GetVelocity():Length() > 50)
        end
)

GMM.Achievements.Register(
        "stare_into_abyss",
        "ANOMALOUS CONTACT",
        "Encounter an unexplainable entity.",
        "Find and look directly at an elusive anomaly.",
        "icon16/eye.png",
        nil
)