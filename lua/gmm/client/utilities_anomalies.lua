-- ======================================================================
-- GMM UTILITIES ANOMALIES TAB (STRICT PURE VIEW)
-- STRICT PURE LUA 5.1 ONLY. NO GLUA OPERATORS.
-- ======================================================================

GMM_C = GMM_C or {}
GMM_C.AnomaliesTab = GMM_C.AnomaliesTab or {}

local UI = GMM_C.UI
local AnomalyState = GMM_C.AnomalyState

local function IsAnomaliesUnlocked()
    if GMM ~= nil and GMM.Func ~= nil and isfunction(GMM.Func.CoreCompleted) then
        return (GMM.Func.CoreCompleted() == true)
    end
    return false
end

local function IsAnomalyUnlocked(Key)
    if Key == nil or Key == "" then return false end
    if GMM_C.Anomaly ~= nil and isfunction(GMM_C.Anomaly.IsDiscovered) then
        return (GMM_C.Anomaly.IsDiscovered(Key) == true)
    end
    return false
end

local AnomalyStatusInfo = {
    Locked   = {Tag = "LOCKED"       , Warn = true , Timer = false, Text = "Доступ закрыт. Пройдите квест в вкладке CORE до конца."},
    Unknown  = {Tag = "Connection...", Warn = false, Timer = false, Text = "Жду ответа сервера..."},
    NoReply  = {Tag = "NO LINK"      , Warn = true , Timer = false, Text = "СЕРВЕР УНИЧТОЖЕН! Проверьте загрузку shared/anomalies.lua."},
    Normal   = {Tag = "TIMER"        , Warn = false, Timer = true , Text = "Время до следующей аномалии."},
    Fast     = {Tag = "FAST"         , Warn = true , Timer = true , Text = "Одна и та же аномалия идёт подряд до конца таймера."},
    Rare     = {Tag = "RARE"         , Warn = false, Timer = false, Text = "Редкие аномалии случаются... (gmm_convar_anomalies_rare = 1)"},
    Disabled = {Tag = "DISABLED"     , Warn = true , Timer = false, Text = "Аномалии отключены: gmm_convar_anomalies = 0 и gmm_convar_anomalies_rare = 0."},
    NotOnMap = {Tag = "NO"           , Warn = true , Timer = false, Text = "На этой карте нет аномалий, а редкие отключены (gmm_convar_anomalies_rare = 0)"},
    Empty    = {Tag = "EMPTY"        , Warn = true , Timer = false, Text = "ГДЕ СПИСОК АНОМАЛИЙ? Ошибка конфигурации карты."}
}

local AnomalySourceNames = {
    Timer  = "таймер",
    Fast   = "вспышка",
    Rare   = "редкая",
    Manual = "вручную"
}

local AnomalyListStatuses = {Normal = true, Fast = true, Rare = true}

local function FindAnomalyTitle(Key)
    if Key == nil or Key == "" then return "" end
    if AnomalyState.KnownTitles[Key] ~= nil then
        return AnomalyState.KnownTitles[Key]
    end
    local List = AnomalyState.List
    if List ~= nil then
        for i = 1, #List do
            if List[i].Key == Key then
                AnomalyState.KnownTitles[Key] = List[i].Title
                return List[i].Title or Key
            end
        end
    end
    return Key
end

local function GetFastSubject()
    local Key = AnomalyState.FastKey
    if Key == "" then return "---" end
    if not IsAnomalyUnlocked(Key) then
        return "???"
    end
    local Title = AnomalyState.FastTitle
    if Title == "" then Title = FindAnomalyTitle(Key) end
    return Title .. " (" .. Key .. ")"
end

local function GetLastSubject()
    local Key = AnomalyState.LastKey
    if Key == "" then return "---" end
    if not IsAnomalyUnlocked(Key) then
        return "???"
    end
    local Title = AnomalyState.LastTitle
    if Title == "" then Title = FindAnomalyTitle(Key) end
    return Title .. " (" .. Key .. ")"
end

local function GetLastSourceText()
    local Text = AnomalySourceNames[AnomalyState.LastSource] or AnomalyState.LastSource
    if AnomalyState.LastSource == "Manual" and AnomalyState.LastWho ~= "" then
        Text = Text .. ": " .. AnomalyState.LastWho
    end
    if not AnomalyState.LastOk then Text = Text .. " / ERROR!" end
    return Text
end

local function GetAnomalyStatusKey(Card, Now)
    if not IsAnomaliesUnlocked() then return "Locked" end
    local Silence = Now - math.max(AnomalyState.LastReply, Card and Card.__CreatedAt or 0)
    if Silence > 3.5 then return "NoReply" end
    return AnomalyState.Status
end

local function GetAnomalyLayoutKey()
    if not IsAnomaliesUnlocked() then return "Locked" end
    local Show = "N"
    if AnomalyListStatuses[AnomalyState.Status] then Show = "L" end
    return Show .. #AnomalyState.List
end

local function CreateAnomalyCard(Panel, Rebuild)
    local Card = vgui.Create("DPanel")
    Card:SetPaintBackground(false)
    Card:SetTall(160)
    local Now = RealTime()
    Card.__CreatedAt   = Now
    Card.__NextRequest = 0
    Card.__ShownKey    = GetAnomalyLayoutKey()
    Card.__StatusKey   = GetAnomalyStatusKey(Card, Now)
    Card.__Rebuilding  = false

    Card.Think = function(self)
        local CurrentTime = RealTime()
        local Unlocked    = IsAnomaliesUnlocked()
        if Unlocked and CurrentTime >= self.__NextRequest then
            self.__NextRequest = CurrentTime + 0.3
            net.Start("gmm_AnomalyStateRequest")
            net.WriteBool(not AnomalyState.ListReceived)
            net.SendToServer()
        end

        local StatusKey = GetAnomalyStatusKey(self, CurrentTime)
        self.__StatusKey = StatusKey
        if self.__Rebuilding then return end

        local CurrentLayout = GetAnomalyLayoutKey()
        if CurrentLayout ~= self.__ShownKey then
            self.__ShownKey   = CurrentLayout
            self.__Rebuilding = true
            timer.Simple(0, function()
                if IsValid(self) and IsValid(Panel) then Rebuild(Panel) end
            end)
        end
    end

    Card.Paint = function(self, w, h)
        local CurrentTime = RealTime()
        local Info        = AnomalyStatusInfo[self.__StatusKey] or AnomalyStatusInfo.Unknown
        local Fast        = (self.__StatusKey == "Fast")
        UI.DrawGlassBack(w, h)
        local TitleY = UI.PadY + UI.TitleH / 2
        UI.DrawTitleText(":ANOMALIES:", "gmm_UI_Title", UI.Pad, TitleY)

        if Info.Warn then
            UI.DrawBadge(Info.Tag, "gmm_UI_Small", w - UI.Pad, TitleY, UI.ColorBadgeWarnFill, UI.ColorBadgeWarnBorder)
        else
            UI.DrawBadge(Info.Tag, "gmm_UI_Small", w - UI.Pad, TitleY, UI.ColorBadgeFill, UI.ColorBadgeBorder)
        end

        if Info.Timer then
            local Left = math.max(AnomalyState.EndsAt - CurrentTime, 0)
            local TimeColor = UI.ColorTitle
            local BarColor  = UI.ColorBarGreen
            if Info.Warn then
                TimeColor = UI.ColorWarn
                BarColor  = UI.ColorBarOrange
            end
            draw.SimpleText(string.format("%.2f", Left) .. " sec.", "gmm_UI_Big", UI.Pad, 50, TimeColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            local Total    = AnomalyState.Total
            local Fraction = 0
            if Fast then Total = AnomalyState.FastTotal end
            if Total > 0 then
                Fraction = math.Clamp(Left / Total, 0, 1)
                if not Fast then Fraction = 1 - Fraction end
                UI.DrawProgress(UI.Pad, 68, w - UI.Pad * 2, 10, Fraction, BarColor, 255)
            else
                UI.DrawProgress(UI.Pad, 68, w - UI.Pad * 2, 10, 1, BarColor, 150 + 105 * math.abs(math.sin(CurrentTime * 6)))
            end
        else
            draw.SimpleText(Info.Text, "gmm_UI_Text", UI.Pad, 56, UI.ColorText, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end

        if Fast then
            surface.SetFont("gmm_UI_Text")
            local SubW = surface.GetTextSize("Аномалия: ")
            draw.SimpleText("Аномалия: "     , "gmm_UI_Text", UI.Pad       , 92, UI.ColorDim , TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            draw.SimpleText(GetFastSubject(), "gmm_UI_Name", UI.Pad + SubW, 92, UI.ColorWarn, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        elseif Info.Timer then
            draw.SimpleText(Info.Text, "gmm_UI_Text", UI.Pad, 92, UI.ColorDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end

        local HasLast = IsAnomaliesUnlocked() and AnomalyState.LastClock > 0 and (self.__StatusKey ~= "NoReply")
        if HasLast then
            surface.SetFont("gmm_UI_Text")
            local LastW = surface.GetTextSize("Последняя: ")
            local IsStudied = IsAnomalyUnlocked(AnomalyState.LastKey)
            local SubColor  = UI.ColorTitle
            if not IsStudied then
                SubColor = UI.ColorDim
            elseif not AnomalyState.LastOk then
                SubColor = UI.ColorWarn
            end
            local Ago = math.max(CurrentTime - AnomalyState.LastAt, 0)
            local ClockText = os.date("%H:%M:%S", AnomalyState.LastClock) .. " (" .. UI.FormatAgo(Ago) .. ") / " .. GetLastSourceText()
            draw.SimpleText("Последняя: "   , "gmm_UI_Text" , UI.Pad        , 120, UI.ColorDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            draw.SimpleText(GetLastSubject(), "gmm_UI_Name" , UI.Pad + LastW, 120, SubColor   , TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            draw.SimpleText(ClockText       , "gmm_UI_Small", UI.Pad        , 140, UI.ColorDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        elseif AnomalyState.ResultText ~= "" and (self.__StatusKey ~= "Locked") then
            local ResultColor = AnomalyState.ResultOk and UI.ColorDim or UI.ColorWarn
            draw.SimpleText(AnomalyState.ResultText, "gmm_UI_Small", UI.Pad, 130, ResultColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
    end

    Panel:AddItem(Card)
    return Card
end

local function CreateAnomalyRow(Panel, Entry, Index, TotalWeight, CanFire)
    local Row = vgui.Create("DButton")
    Row:SetText("")
    Row:SetTextColor(Color(0, 0, 0, 0))
    Row:SetTall(52)

    local Percent = 0
    if TotalWeight > 0 then
        Percent = Entry.Weight / TotalWeight * 100
    end
    local PercentStr = (Percent % 1 == 0) and string.format("%.0f", Percent) or string.format("%.1f", Percent)
    local StudiedTag = Entry.Key .. " / W: " .. Entry.Weight .. " / " .. PercentStr .. "%"
    local LockedTag  = "Шанс появления: " .. PercentStr .. "%"

    Row.Paint = function(self, w, h)
        local IsStudied = IsAnomalyUnlocked(Entry.Key)
        local Allowed   = CanFire and IsStudied
        local Hot       = Allowed and self:IsHovered()
        UI.DrawCardBack(w, h, Hot)

        local TitleText = Entry.Title
        local TagText   = StudiedTag
        local TitleCol  = UI.ColorTitle
        local TagCol    = UI.ColorDim

        if not IsStudied then
            TitleText = GMM.ConVars.GetGlitchText(Entry.Key .. "_lock", 14) .. " [ANONYMOUS]"
            TagText   = LockedTag
            TitleCol  = UI.ColorDim
            TagCol    = UI.ColorWarn
        end

        draw.SimpleText(TitleText, "gmm_UI_Name" , UI.Pad, 17, TitleCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText(TagText  , "gmm_UI_Small", UI.Pad, 36, TagCol  , TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

        local State = "Normal"
        if not Allowed then
            State = "Disabled"
        elseif self:IsDown() then
            State = "Down"
        elseif Hot then
            State = "Hover"
        end

        local Style   = UI.ButtonStyles[State]
        local ButtonW = 104
        local ButtonH = 26
        local ButtonX = w - UI.Pad - ButtonW
        local ButtonY = math.floor((h - 2 - ButtonH) / 2)
        local Label = "RUN"
        if not CanFire then
            Label = "ONLY ADMIN"
        elseif not IsStudied then
            Label = "LOCKED"
        end

        UI.DrawGlossBox(ButtonX, ButtonY, ButtonW, ButtonH, Style, UI.CornerRadius)
        draw.SimpleText(Label, "gmm_UI_Text", ButtonX + ButtonW / 2, ButtonY + ButtonH / 2, Style.Text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    Row.DoClick = function(self)
        local IsStudied = IsAnomalyUnlocked(Entry.Key)
        if not CanFire then return end
        if not IsStudied then
            surface.PlaySound("buttons/button10.wav")
            return
        end

        AnomalyState.ResultOk   = true
        AnomalyState.ResultText = "Запускаю: " .. Entry.Title .. "..."
        AnomalyState.ResultAt   = RealTime()
        net.Start("gmm_AnomalyFire")
        net.WriteString(Entry.Key)
        net.SendToServer()
    end

    Panel:AddItem(Row)
    return Row
end

function GMM_C.AnomaliesTab.Build(Panel)
    Panel:ClearControls()
    CreateAnomalyCard(Panel, GMM_C.AnomaliesTab.Build)
    if not IsAnomaliesUnlocked() then return end
    if not AnomalyListStatuses[AnomalyState.Status] then return end

    local List        = AnomalyState.List
    local TotalWeight = 0
    for i = 1, #List do
        TotalWeight = TotalWeight + List[i].Weight
    end

    local Ply     = LocalPlayer()
    local CanFire = IsValid(Ply) and Ply:IsAdmin()

    local RandomButton = vgui.Create("DButton")
    RandomButton:SetText("")
    RandomButton:SetTextColor(Color(0, 0, 0, 0))
    RandomButton:SetTall(28)

    RandomButton.Paint = function(self, w, h)
        local UnlockedCount = 0
        for i = 1, #List do
            if IsAnomalyUnlocked(List[i].Key) then
                UnlockedCount = UnlockedCount + 1
            end
        end

        local Allowed = CanFire and (UnlockedCount > 0)
        local State   = "Normal"
        if not Allowed then
            State = "Disabled"
        elseif self:IsDown() then
            State = "Down"
        elseif self:IsHovered() then
            State = "Hover"
        end

        local Style = UI.ButtonStyles[State]
        UI.DrawGlossBox(0, 0, w, h, Style, UI.CornerRadius)
        local Label = "RUN RANDOM (" .. UnlockedCount .. "/" .. #List .. ")"
        draw.SimpleText(Label, "gmm_UI_Text", w / 2, h / 2, Style.Text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    RandomButton.DoClick = function(self)
        if not CanFire then return end

        local UnlockedKeys = {}
        for i = 1, #List do
            if IsAnomalyUnlocked(List[i].Key) then
                UnlockedKeys[#UnlockedKeys + 1] = List[i].Key
            end
        end

        if #UnlockedKeys == 0 then
            surface.PlaySound("buttons/button10.wav")
            return
        end

        local PickedKey  = UnlockedKeys[math.random(#UnlockedKeys)]
        local EntryTitle = FindAnomalyTitle(PickedKey)
        AnomalyState.ResultOk   = true
        AnomalyState.ResultText = "Запускаю: " .. EntryTitle .. "..."
        AnomalyState.ResultAt   = RealTime()
        net.Start("gmm_AnomalyFire")
        net.WriteString(PickedKey)
        net.SendToServer()
    end
    Panel:AddItem(RandomButton)

    for i = 1, #List do
        CreateAnomalyRow(Panel, List[i], i, TotalWeight, CanFire)
    end
end