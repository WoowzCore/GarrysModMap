-- ======================================================================
-- GMM UTILITIES ANOMALIES TAB (STRICT PURE VIEW)
-- STRICT PURE LUA 5.1 ONLY. NO GLUA OPERATORS.
-- ======================================================================

GMM_C              = GMM_C or {}
GMM_C.AnomaliesTab = GMM_C.AnomaliesTab or {}

surface.CreateFont("gmm_UI_FastBadge", {
    font      = "Arial",
    size      = 11,
    weight    = 900,
    antialias = true,
    extended  = true
})

-- ----------------------------------------------------------------------
-- СТИЛИ КНОПОК FAST (ОРАНЖЕВЫЕ) И STOP (ПОЛНОСТЬЮ КРАСНЫЕ ГЛЯНЦЕВЫЕ)
-- СТРОГО СОДЕРЖАТ: Border, Top, Bottom, Text ДЛЯ UI.DrawGlossBox
-- ----------------------------------------------------------------------
local FastOrangeStyles = {
    Normal   = {Border = Color(190, 100, 20 ), Top = Color(245, 155, 45 ), Bottom = Color(215, 105, 15 ), Text = Color(255, 255, 255)},
    Hover    = {Border = Color(225, 120, 25 ), Top = Color(255, 180, 75 ), Bottom = Color(235, 125, 25 ), Text = Color(255, 255, 255)},
    Down     = {Border = Color(150, 75 , 10 ), Top = Color(195, 95 , 10 ), Bottom = Color(165, 75 , 5  ), Text = Color(230, 230, 230)},
    Disabled = {Border = Color(173, 178, 181), Top = Color(235, 235, 235), Bottom = Color(215, 215, 215), Text = Color(150, 150, 150)}
}

local FastStopStyles = {
    Normal   = {Border = Color(160, 25 , 25 ), Top = Color(240, 55 , 55 ), Bottom = Color(185, 20 , 20 ), Text = Color(255, 255, 255)},
    Hover    = {Border = Color(195, 30 , 30 ), Top = Color(255, 80 , 80 ), Bottom = Color(215, 30 , 30 ), Text = Color(255, 255, 255)},
    Down     = {Border = Color(130, 15 , 15 ), Top = Color(175, 20 , 20 ), Bottom = Color(140, 10 , 10 ), Text = Color(230, 230, 230)},
    Disabled = {Border = Color(173, 178, 181), Top = Color(235, 235, 235), Bottom = Color(215, 215, 215), Text = Color(150, 150, 150)}
}

local function GetUI()
    return GMM_C.UI or (GMM and GMM.UI) or {}
end

local function GetAnomalyState()
    return GMM_C.AnomalyState or {}
end

local SilenceBarColor = Color(0, 0, 0, 255)

local function IsSilenceEffectActive()
    if GMM_C ~= nil and GMM_C.Silence ~= nil then
        local S = GMM_C.Silence
        if S.Active == true or (tonumber(S.FogAmount) or 0) > 0.01 then
            return true
        end
    end
    return false
end

local function CanManageAnomalies()
    local Ply = LocalPlayer()
    if not IsValid(Ply) then return false end
    if GMM ~= nil and GMM.Func ~= nil and isfunction(GMM.Func.IsAnomalyAdmin) then
        return GMM.Func.IsAnomalyAdmin(Ply) == true
    end
    if game.SinglePlayer() then return true end
    if Ply:IsListenServerHost() then return true end
    if GMM ~= nil and GMM.Constant ~= nil and Ply:SteamID() == GMM.Constant.Woowz11 then return true end
    if Ply:IsSuperAdmin() then return true end
    if Ply:IsAdmin() then return true end
    return false
end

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

local function GetRandomEligibleKeys(List, Mask)
    local Keys = {}
    local EnabledCount = 0
    Mask = Mask or 0

    for i = 1, #List do
        if bit.band(Mask, bit.lshift(1, i - 1)) == 0 then
            EnabledCount = EnabledCount + 1
            if IsAnomalyUnlocked(List[i].Key) then
                Keys[#Keys + 1] = List[i].Key
            end
        end
    end

    return Keys, EnabledCount
end

local AnomalyStatusInfo = {
    Locked          = {Tag = "LOCKED"         , Warn = true , Timer = false, Text = "Доступ закрыт. Пройдите квест в вкладке CORE до конца"},
    Unknown         = {Tag = "Connection..."  , Warn = false, Timer = false, Text = "Жду ответа сервера..."},
    NoReply         = {Tag = "NO LINK"        , Warn = true , Timer = false, Text = "СЕРВЕР УНИЧТОЖЕН! Проверьте загрузку shared/anomalies.lua"},
    Normal          = {Tag = "TIMER"          , Warn = false, Timer = true , Text = "Время до следующей аномалии"},
    Fast            = {Tag = "FAST"           , Warn = true , Timer = true , Text = "Одна и та же аномалия идёт подряд до конца таймера"},
    Rare            = {Tag = "RARE"           , Warn = false, Timer = false, Text = "Редкие аномалии случаются... (gmm_convar_anomalies_rare = 1)"},
    AllDisabled     = {Tag = "SILENCE"        , Warn = true , Timer = true , Text = "Все аномалии отключены - наступает SILENCE"},
    Disabled        = {Tag = "DISABLED"       , Warn = true , Timer = false, Text = "Аномалии отключены: gmm_convar_anomalies = 0 и gmm_convar_anomalies_rare = 0"},
    SpecialDisabled = {Tag = "SPECIALDISABLED", Warn = false, Timer = false, Text = "Аномалии специально отключены для этой карты, УВЫ"},
    NotOnMap        = {Tag = "NO"             , Warn = true , Timer = false, Text = "На этой карте нет аномалий, а редкие отключены (gmm_convar_anomalies_rare = 0)"},
    Empty           = {Tag = "EMPTY"          , Warn = true , Timer = false, Text = "ГДЕ СПИСОК АНОМАЛИЙ? Ошибка конфигурации карты."}
}

local AnomalySourceNames = {
    Timer   = "таймер",
    Fast    = "вспышка",
    Rare    = "редкая",
    Manual  = "вручную",
    Silence = "SILENCE"
}

local AnomalyListStatuses = {Normal = true, Fast = true, Rare = true, AllDisabled = true}

local function FindAnomalyTitle(Key)
    if Key == nil or Key == "" then return "" end
    local AnomalyState = GetAnomalyState()
    if AnomalyState.KnownTitles and AnomalyState.KnownTitles[Key] ~= nil then
        return AnomalyState.KnownTitles[Key]
    end
    local List = AnomalyState.List
    if List ~= nil then
        for i = 1, #List do
            if List[i].Key == Key then
                if AnomalyState.KnownTitles then
                    AnomalyState.KnownTitles[Key] = List[i].Title
                end
                return List[i].Title or Key
            end
        end
    end
    return Key
end

local function GetFastSubject()
    local AnomalyState = GetAnomalyState()
    local Key = AnomalyState.FastKey or ""
    if Key == "" then return "---" end
    if Key == "Silence" then
        return (GMM.Anomaly and GMM.Anomaly.SilenceTitle) or "SILENCE"
    end
    if not IsAnomalyUnlocked(Key) then
        return "???"
    end
    local Title = AnomalyState.FastTitle or ""
    if Title == "" then Title = FindAnomalyTitle(Key) end
    return Title .. " (" .. Key .. ")"
end

local function GetLastSubject()
    local AnomalyState = GetAnomalyState()
    local Key = AnomalyState.LastKey or ""
    if Key == "" then return "---" end
    if Key == "Silence" then
        return (GMM.Anomaly and GMM.Anomaly.SilenceTitle) or "SILENCE"
    end
    if not IsAnomalyUnlocked(Key) then
        return "???"
    end
    local Title = AnomalyState.LastTitle or ""
    if Title == "" then Title = FindAnomalyTitle(Key) end
    return Title .. " (" .. Key .. ")"
end

local function GetLastSourceText()
    local AnomalyState = GetAnomalyState()
    local Source = AnomalyState.LastSource or ""
    local Text = AnomalySourceNames[Source] or Source
    if Source == "Manual" and AnomalyState.LastWho ~= "" then
        Text = Text .. ": " .. tostring(AnomalyState.LastWho)
    end
    if not AnomalyState.LastOk then Text = Text .. " / ERROR!" end
    return Text
end

local function GetAnomalyStatusKey(Card, Now)
    if not IsAnomaliesUnlocked() then return "Locked" end
    local AnomalyState = GetAnomalyState()
    local Silence = Now - math.max(AnomalyState.LastReply or 0, Card and Card.__CreatedAt or 0)
    if Silence > 3.5 then return "NoReply" end
    return AnomalyState.Status or "Unknown"
end

local function GetAnomalyLayoutKey()
    if not IsAnomaliesUnlocked() then return "Locked" end
    local AnomalyState = GetAnomalyState()
    local Show = "N"
    if AnomalyListStatuses[AnomalyState.Status] then Show = "L" end
    local Count = AnomalyState.List and #AnomalyState.List or 0
    local UnlockedCount = 0
    if AnomalyState.List ~= nil then
        for i = 1, #AnomalyState.List do
            if IsAnomalyUnlocked(AnomalyState.List[i].Key) then
                UnlockedCount = UnlockedCount + 1
            end
        end
    end
    return Show .. Count .. ":" .. tostring(AnomalyState.DisabledMask or 0) .. ":" .. UnlockedCount
end

-- ----------------------------------------------------------------------
-- ТОЧНАЯ ОТРИСОВКА СКОШЕННОЙ КНОПКИ (45 ГРАДУСОВ С ЦЕНТРИРОВАНИЕМ VGUI)
-- ----------------------------------------------------------------------
local function DrawAngledButton(Btn, w, h, Label, Style)
    local UI = GetUI()
    if UI.DrawGlossBox ~= nil then
        UI.DrawGlossBox(0, 0, w, h, Style, UI.CornerRadius or 4)
    else
        surface.SetDrawColor(Style.Top)
        surface.DrawRect(0, 0, w, h)
    end

    local ScreenX, ScreenY = Btn:LocalToScreen(0, 0)
    local CenterX   = ScreenX + math.floor(w * 0.5)
    local CenterY   = ScreenY + math.floor(h * 0.5)
    local TextColor = Style.Text or Color(255, 255, 255)

    DisableClipping(true)
    local Mat = Matrix()
    Mat:Translate(Vector(CenterX, CenterY, 0))
    Mat:Rotate(Angle(0, -45, 0))
    Mat:Translate(Vector(-CenterX, -CenterY, 0))

    cam.PushModelMatrix(Mat)
    draw.SimpleText(Label, "gmm_UI_FastBadge", math.floor(w * 0.5), math.floor(h * 0.5), TextColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    cam.PopModelMatrix()
    DisableClipping(false)
end

-- ----------------------------------------------------------------------
-- КАРТОЧКА СОСТОЯНИЯ И ТАЙМЕРА
-- ----------------------------------------------------------------------
local function CreateAnomalyCard(Panel, Rebuild)
    local UI           = GetUI()
    local AnomalyState = GetAnomalyState()
    local Card         = vgui.Create("DPanel")
    Card:SetPaintBackground(false)
    Card:SetTall(160)
    local Now = RealTime()
    Card.__CreatedAt   = Now
    Card.__NextRequest = 0
    Card.__ShownKey    = GetAnomalyLayoutKey()
    Card.__StatusKey   = GetAnomalyStatusKey(Card, Now)
    Card.__Rebuilding  = false

    local CallNowW   = 128
    local CallNowH   = 22
    local CallNowBtn = vgui.Create("DButton", Card)
    CallNowBtn:SetText("")
    CallNowBtn:SetTextColor(Color(0, 0, 0, 0))
    CallNowBtn:SetCursor("hand")

    CallNowBtn.Paint = function(self, w, h)
        local Allowed = CanManageAnomalies()
        local State   = "Normal"
        if not Allowed then
            State = "Disabled"
        elseif self:IsDown() then
            State = "Down"
        elseif self:IsHovered() then
            State = "Hover"
        end

        local Style = (UI.ButtonStyles and UI.ButtonStyles[State]) or (UI.ButtonStyles and UI.ButtonStyles.Normal)
        if UI.DrawGlossBox ~= nil and Style ~= nil then
            UI.DrawGlossBox(0, 0, w, h, Style, UI.CornerRadius or 4)
        else
            draw.RoundedBox(4, 0, 0, w, h, Color(220, 226, 234, 255))
        end

        local TextColor = (Style and Style.Text) or (UI.ColorText or Color(34, 38, 46, 255))
        draw.SimpleText("Вызвать сейчас", "gmm_UI_Small", w * 0.5, h * 0.5, TextColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    CallNowBtn.DoClick = function(self)
        if not CanManageAnomalies() then return end
        AnomalyState.ResultOk   = true
        AnomalyState.ResultText = "Пропускаю таймер..."
        AnomalyState.ResultAt   = RealTime()
        net.Start("gmm_AnomalyFire")
        net.WriteString("")
        net.WriteUInt(3, 8)
        net.SendToServer()
    end

    Card.PerformLayout = function(self, w, h)
        if IsValid(CallNowBtn) then
            CallNowBtn:SetPos(w - (UI.Pad or 8) - CallNowW, h - CallNowH - 4)
            CallNowBtn:SetSize(CallNowW, CallNowH)
        end
    end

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
        if IsValid(CallNowBtn) then
            local Visible = StatusKey ~= "Disabled" and StatusKey ~= "SpecialDisabled" and StatusKey ~= "NotOnMap"
            if CallNowBtn:IsVisible() ~= Visible then
                CallNowBtn:SetVisible(Visible)
            end
        end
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
        if UI.DrawGlassBack then UI.DrawGlassBack(w, h) end

        local TitleY = (UI.PadY or 8) + (UI.TitleH or 20) / 2
        if UI.DrawTitleText then
            UI.DrawTitleText(":ANOMALIES:", "gmm_UI_Title", UI.Pad or 8, TitleY)
        end

        if UI.DrawBadge then
            if Info.Warn then
                UI.DrawBadge(Info.Tag, "gmm_UI_Small", w - (UI.Pad or 8), TitleY, UI.ColorBadgeWarnFill, UI.ColorBadgeWarnBorder)
            else
                UI.DrawBadge(Info.Tag, "gmm_UI_Small", w - (UI.Pad or 8), TitleY, UI.ColorBadgeFill, UI.ColorBadgeBorder)
            end
        end

        if Info.Timer then
            local Left = math.max((AnomalyState.EndsAt or 0) - CurrentTime, 0)
            local TimeColor = UI.ColorTitle or Color(255, 255, 255)
            local BarColor  = UI.ColorBarGreen or Color(60, 200, 60)
            if Info.Warn then
                TimeColor = UI.ColorWarn or Color(255, 120, 40)
                BarColor  = UI.ColorBarOrange or Color(245, 140, 20)
            end
            if self.__StatusKey == "AllDisabled" or IsSilenceEffectActive() then
                BarColor = SilenceBarColor
            end
            draw.SimpleText(string.format("%.2f", Left) .. " sec.", "gmm_UI_Big", UI.Pad or 8, 50, TimeColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            local Total    = AnomalyState.Total or 0
            local Fraction = 0
            if Fast then Total = AnomalyState.FastTotal or 0 end
            if Total > 0 then
                Fraction = math.Clamp(Left / Total, 0, 1)
                if not Fast then Fraction = 1 - Fraction end
                if UI.DrawProgress then
                    UI.DrawProgress(UI.Pad or 8, 68, w - (UI.Pad or 8) * 2, 10, Fraction, BarColor, 255)
                end
            else
                if UI.DrawProgress then
                    UI.DrawProgress(UI.Pad or 8, 68, w - (UI.Pad or 8) * 2, 10, 1, BarColor, 150 + 105 * math.abs(math.sin(CurrentTime * 6)))
                end
            end
        else
            draw.SimpleText(Info.Text, "gmm_UI_Text", UI.Pad or 8, 56, UI.ColorText or Color(200, 200, 200), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end

        if Fast then
            surface.SetFont("gmm_UI_Text")
            local SubW = surface.GetTextSize("Аномалия: ")
            draw.SimpleText("Аномалия: "     , "gmm_UI_Text", UI.Pad or 8       , 92, UI.ColorDim or Color(160, 160, 160), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            draw.SimpleText(GetFastSubject(), "gmm_UI_Name", (UI.Pad or 8) + SubW, 92, UI.ColorWarn or Color(255, 120, 40), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        elseif Info.Timer then
            draw.SimpleText(Info.Text, "gmm_UI_Text", UI.Pad or 8, 92, UI.ColorDim or Color(160, 160, 160), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end

        local HasLast = IsAnomaliesUnlocked() and (AnomalyState.LastClock or 0) > 0 and (self.__StatusKey ~= "NoReply")
        if HasLast then
            surface.SetFont("gmm_UI_Text")
            local LastW = surface.GetTextSize("Последняя: ")
            local IsStudied = IsAnomalyUnlocked(AnomalyState.LastKey)
            local SubColor  = UI.ColorTitle or Color(255, 255, 255)
            if not IsStudied then
                SubColor = UI.ColorDim or Color(160, 160, 160)
            elseif not AnomalyState.LastOk then
                SubColor = UI.ColorWarn or Color(255, 120, 40)
            end
            local Ago = math.max(CurrentTime - (AnomalyState.LastAt or 0), 0)
            local AgoStr = (UI.FormatAgo and UI.FormatAgo(Ago)) or (math.floor(Ago) .. "s ago")
            local ClockText = os.date("%H:%M:%S", AnomalyState.LastClock) .. " (" .. AgoStr .. ") / " .. GetLastSourceText()
            draw.SimpleText("Последняя: "   , "gmm_UI_Text" , UI.Pad or 8        , 120, UI.ColorDim or Color(160, 160, 160), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            draw.SimpleText(GetLastSubject(), "gmm_UI_Name" , (UI.Pad or 8) + LastW, 120, SubColor                          , TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            draw.SimpleText(ClockText       , "gmm_UI_Small", UI.Pad or 8        , 140, UI.ColorDim or Color(160, 160, 160), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        elseif (AnomalyState.ResultText or "") ~= "" and (self.__StatusKey ~= "Locked") then
            local ResultColor = AnomalyState.ResultOk and (UI.ColorDim or Color(160, 160, 160)) or (UI.ColorWarn or Color(255, 120, 40))
            draw.SimpleText(AnomalyState.ResultText, "gmm_UI_Small", UI.Pad or 8, 130, ResultColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
    end

    Panel:AddItem(Card)
    return Card
end

-- ----------------------------------------------------------------------
-- СТРОКА ОДНОЙ АНОМАЛИИ В СПИСКЕ
-- ----------------------------------------------------------------------
local function FormatCompactNumber(Value)
    if type(Value) ~= "number" then return tostring(Value or 0) end

    local Rounded = math.floor(Value * 100 + 0.5) / 100
    if math.abs(Rounded - math.floor(Rounded + 0.5)) < 0.001 then
        return string.format("%d", math.floor(Rounded + 0.5))
    end

    local Text = string.format("%.2f", Rounded)
    Text = string.gsub(Text, "0+$", "")
    Text = string.gsub(Text, "%.$", "")
    return Text
end

local function CreateAnomalyRow(Panel, Entry, Index, TotalWeight, CanFire)
    local UI           = GetUI()
    local AnomalyState = GetAnomalyState()
    local Row          = vgui.Create("DPanel")
    Row:SetPaintBackground(false)
    Row:SetTall(52)
    Row:SetTooltip("× — число вызовов за текущую сессию")

    local ActiveTotal = 0
    if AnomalyState.List ~= nil then
        local Mask = AnomalyState.DisabledMask or 0
        for i = 1, #AnomalyState.List do
            if bit.band(Mask, bit.lshift(1, i - 1)) == 0 then
                ActiveTotal = ActiveTotal + AnomalyState.List[i].Weight
            end
        end
    end

    local Percent = 0
    if ActiveTotal > 0 then
        Percent = Entry.Weight / ActiveTotal * 100
    end
    local PercentStr = FormatCompactNumber(Percent)
    local WeightStr  = FormatCompactNumber(Entry.Weight)
    local Mask = AnomalyState.DisabledMask or 0
    local IsDisabled = bit.band(Mask, bit.lshift(1, Index - 1)) ~= 0
    local StudiedTag = Entry.Key .. " / W: " .. WeightStr .. " / " .. (IsDisabled and "---" or PercentStr) .. "%"
    local LockedTag  = "Шанс появления: " .. PercentStr .. "%"

    local CheckBtn = vgui.Create("DButton", Row)
    CheckBtn:SetText("")
    CheckBtn:SetTextColor(Color(0, 0, 0, 0))
    CheckBtn:SetCursor("arrow")
    CheckBtn._Checked = not IsDisabled

    CheckBtn.Think = function(self)
        local Allowed = CanFire and IsAnomalyUnlocked(Entry.Key)
        local Cursor = Allowed and "hand" or "arrow"
        if self.__Cursor ~= Cursor then
            self.__Cursor = Cursor
            self:SetCursor(Cursor)
        end
    end

    CheckBtn.Paint = function(self, w, h)
        if not UI.DrawCheckBox then return end
        local IsStudied = IsAnomalyUnlocked(Entry.Key)
        if not IsStudied then return end

        local Allowed   = CanFire and IsStudied
        local On = self._Checked
        local Hot = Allowed and self:IsHovered()
        local Disabled = not Allowed
        UI.DrawCheckBox(math.floor((w - 14) / 2), math.floor((h - 14) / 2), On, Hot, Disabled)
    end

    CheckBtn.DoClick = function(self)
        if not CanFire or not IsAnomalyUnlocked(Entry.Key) then return end
        self._Checked = not self._Checked
        net.Start("gmm_AnomalyToggleDisabled")
        net.WriteString(Entry.Key)
        net.SendToServer()
    end

    local FastBtn = vgui.Create("DButton", Row)
    FastBtn:SetText("")
    FastBtn:SetTextColor(Color(0, 0, 0, 0))

    local RunBtn = vgui.Create("DButton", Row)
    RunBtn:SetText("")
    RunBtn:SetTextColor(Color(0, 0, 0, 0))

    Row.Paint = function(self, w, h)
        local IsStudied = IsAnomalyUnlocked(Entry.Key)
        local Allowed   = CanFire and IsStudied
        local Hot       = Allowed and (RunBtn:IsHovered() or FastBtn:IsHovered())
        if UI.DrawCardBack then UI.DrawCardBack(w, h, Hot) end

        local TitleText = Entry.Title
        local TagText   = StudiedTag
        local TitleCol  = UI.ColorTitle or Color(255, 255, 255)
        local TagCol    = UI.ColorDim or Color(160, 160, 160)

        if not IsStudied then
            if GMM ~= nil and GMM.ConVars ~= nil and isfunction(GMM.ConVars.GetGlitchText) then
                TitleText = GMM.ConVars.GetGlitchText(Entry.Key .. "_lock", 14) .. " [ANONYMOUS]"
            else
                TitleText = "??? [ANONYMOUS]"
            end
            TagText   = LockedTag
            TitleCol  = UI.ColorDim or Color(160, 160, 160)
            TagCol    = UI.ColorWarn or Color(255, 120, 40)
        elseif IsDisabled then
            TitleCol  = Color(120, 120, 120)
            TagCol    = Color(90, 90, 90)
        end

        local Count = AnomalyState.SessionCounts[Entry.Key] or 0
        if self.__SessionCount ~= Count or self.__TagBase ~= TagText then
            self.__SessionCount = Count
            self.__TagBase = TagText
            self.__TagText = TagText .. " / ×" .. Count
        end

        draw.SimpleText(TitleText     , "gmm_UI_Name" , UI.Pad or 8, 17, TitleCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText(self.__TagText, "gmm_UI_Small", UI.Pad or 8, 39, TagCol  , TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end

    FastBtn.Paint = function(self, w, h)
        local IsStudied  = IsAnomalyUnlocked(Entry.Key)
        local IsFastMode = (AnomalyState.Status == "Fast")
        local IsRareMode = (AnomalyState.Status == "Rare")
        local Allowed    = CanFire and IsStudied and (not IsFastMode) and (not IsRareMode)

        local State = "Normal"
        if not Allowed then
            State = "Disabled"
        elseif self:IsDown() then
            State = "Down"
        elseif self:IsHovered() then
            State = "Hover"
        end

        local Style = FastOrangeStyles[State]
        DrawAngledButton(self, w, h, "FAST", Style)
    end

    FastBtn.DoClick = function(self)
        local IsFastMode = (AnomalyState.Status == "Fast")
        local IsRareMode = (AnomalyState.Status == "Rare")
        if IsFastMode or IsRareMode then return end

        local IsStudied = IsAnomalyUnlocked(Entry.Key)
        if not CanFire then return end
        if not IsStudied then
            surface.PlaySound("buttons/button10.wav")
            return
        end

        AnomalyState.ResultOk   = true
        AnomalyState.ResultText = "Вспышка: " .. Entry.Title .. "..."
        AnomalyState.ResultAt   = RealTime()
        net.Start("gmm_AnomalyFire")
        net.WriteString(Entry.Key)
        net.WriteUInt(1, 8)
        net.SendToServer()
    end

    RunBtn.Paint = function(self, w, h)
        local IsStudied = IsAnomalyUnlocked(Entry.Key)
        local Allowed   = CanFire and IsStudied

        local State = "Normal"
        if not Allowed then
            State = "Disabled"
        elseif self:IsDown() then
            State = "Down"
        elseif self:IsHovered() then
            State = "Hover"
        end

        local Style = (UI.ButtonStyles and UI.ButtonStyles[State]) or FastOrangeStyles.Disabled
        local Label = "RUN"
        if not CanFire then
            Label = "ONLY ADMIN"
        elseif not IsStudied then
            Label = "LOCKED"
        end

        if UI.DrawGlossBox then
            UI.DrawGlossBox(0, 0, w, h, Style, UI.CornerRadius or 4)
        end
        draw.SimpleText(Label, "gmm_UI_Text", w * 0.5, h * 0.5, Style.Text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    RunBtn.DoClick = function(self)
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
        net.WriteUInt(0, 8)
        net.SendToServer()
    end

    Row.PerformLayout = function(self, w, h)
        local ButtonH = 26
        local ButtonY = 4
        local CheckW  = 20
        local FastW   = 28
        local RunW    = 76
        local Gap     = 4

        local RightEdge = w - (UI.Pad or 8)
        local RunX      = RightEdge - RunW
        local FastX     = RunX - Gap - FastW
        local CheckX    = FastX - Gap - CheckW

        if IsValid(RunBtn) then
            RunBtn:SetPos(RunX, ButtonY)
            RunBtn:SetSize(RunW, ButtonH)
        end
        if IsValid(FastBtn) then
            FastBtn:SetPos(FastX, ButtonY)
            FastBtn:SetSize(FastW, ButtonH)
        end
        if IsValid(CheckBtn) then
            CheckBtn:SetPos(CheckX, ButtonY)
            CheckBtn:SetSize(CheckW, ButtonH)
        end
    end

    Panel:AddItem(Row)
    return Row
end

-- ----------------------------------------------------------------------
-- ГЛАВНАЯ ФУНКЦИЯ ПОСТРОЕНИЯ (ВЫЗЫВАЕТСЯ ИЗ UTILITIES.LUA)
-- ----------------------------------------------------------------------
function GMM_C.AnomaliesTab.Build(Panel)
    Panel:ClearControls()
    CreateAnomalyCard(Panel, GMM_C.AnomaliesTab.Build)
    if not IsAnomaliesUnlocked() then return end

    local AnomalyState = GetAnomalyState()
    if not AnomalyListStatuses[AnomalyState.Status] then return end

    local List        = AnomalyState.List or {}
    local CanFire = CanManageAnomalies()
    local UI      = GetUI()

    -- ------------------------------------------------------------------
    -- ВЕРХНЯЯ ПАНЕЛЬ СЛУЧАЙНОЙ АНОМАЛИИ [ FAST / STOP ] [ RUN RANDOM ]
    -- ------------------------------------------------------------------
    local RandomBar = vgui.Create("DPanel")
    RandomBar:SetTall(28)
    RandomBar:SetPaintBackground(false)

    local RandFastBtn = vgui.Create("DButton", RandomBar)
    RandFastBtn:SetText("")
    RandFastBtn:SetTextColor(Color(0, 0, 0, 0))

    local RandRunBtn = vgui.Create("DButton", RandomBar)
    RandRunBtn:SetText("")
    RandRunBtn:SetTextColor(Color(0, 0, 0, 0))

    RandFastBtn.Paint = function(self, w, h)
        local EligibleKeys = GetRandomEligibleKeys(List, AnomalyState.DisabledMask or 0)

        local IsFast  = (AnomalyState.Status == "Fast")
        local IsRare  = (AnomalyState.Status == "Rare")
        local Allowed = CanFire and (not IsRare) and (IsFast or (#EligibleKeys > 0))

        local State = "Normal"
        if not Allowed then
            State = "Disabled"
        elseif self:IsDown() then
            State = "Down"
        elseif self:IsHovered() then
            State = "Hover"
        end

        local Style = IsFast and FastStopStyles[State] or FastOrangeStyles[State]
        local Label = IsFast and "STOP" or "FAST"

        DrawAngledButton(self, w, h, Label, Style)
    end

    RandFastBtn.DoClick = function(self)
        if not CanFire then return end
        if AnomalyState.Status == "Rare" then return end

        if AnomalyState.Status == "Fast" then
            AnomalyState.ResultOk   = true
            AnomalyState.ResultText = "Останавливаю вспышку..."
            AnomalyState.ResultAt   = RealTime()
            net.Start("gmm_AnomalyFire")
            net.WriteString("")
            net.WriteUInt(2, 8)
            net.SendToServer()
            return
        end

        local UnlockedKeys = GetRandomEligibleKeys(List, AnomalyState.DisabledMask or 0)

        if #UnlockedKeys == 0 then
            surface.PlaySound("buttons/button10.wav")
            return
        end

        local PickedKey  = UnlockedKeys[math.random(#UnlockedKeys)]
        local EntryTitle = FindAnomalyTitle(PickedKey)
        AnomalyState.ResultOk   = true
        AnomalyState.ResultText = "Вспышка: " .. EntryTitle .. "..."
        AnomalyState.ResultAt   = RealTime()
        net.Start("gmm_AnomalyFire")
        net.WriteString(PickedKey)
        net.WriteUInt(1, 8)
        net.SendToServer()
    end

    RandRunBtn.Paint = function(self, w, h)
        local EligibleKeys, EnabledCount = GetRandomEligibleKeys(List, AnomalyState.DisabledMask or 0)
        local UnlockedCount = #EligibleKeys

        local Allowed = CanFire and (UnlockedCount > 0)
        local State   = "Normal"
        if not Allowed then
            State = "Disabled"
        elseif self:IsDown() then
            State = "Down"
        elseif self:IsHovered() then
            State = "Hover"
        end

        local Style = (UI.ButtonStyles and UI.ButtonStyles[State]) or FastOrangeStyles.Disabled
        if UI.DrawGlossBox then
            UI.DrawGlossBox(0, 0, w, h, Style, UI.CornerRadius or 4)
        end

        local Label = "RUN RANDOM (" .. UnlockedCount .. "/" .. EnabledCount .. ")"
        if not CanFire then
            Label = "RANDOM (ONLY ADMIN)"
        end
        draw.SimpleText(Label, "gmm_UI_Text", w * 0.5, h * 0.5, Style.Text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    RandRunBtn.DoClick = function(self)
        if not CanFire then return end

        local UnlockedKeys = GetRandomEligibleKeys(List, AnomalyState.DisabledMask or 0)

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
        net.WriteUInt(0, 8)
        net.SendToServer()
    end

    RandomBar.PerformLayout = function(self, w, h)
        local FastW = 32
        local Gap   = 4
        if IsValid(RandFastBtn) then
            RandFastBtn:SetPos(0, 0)
            RandFastBtn:SetSize(FastW, h)
        end
        if IsValid(RandRunBtn) then
            RandRunBtn:SetPos(FastW + Gap, 0)
            RandRunBtn:SetSize(math.max(w - FastW - Gap, 10), h)
        end
    end

    Panel:AddItem(RandomBar)

    -- ------------------------------------------------------------------
    -- СТРОКИ АНОМАЛИЙ
    -- ------------------------------------------------------------------
    for i = 1, #List do
        CreateAnomalyRow(Panel, List[i], i, 0, CanFire)
    end
end
