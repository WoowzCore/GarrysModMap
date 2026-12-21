-- ======================================================================
-- GMM CLIENT UTILITIES MANAGER
-- ======================================================================

GMM_C = GMM_C or {}
GMM_C.UI = GMM_C.UI or {}

-- Инициализация шрифтов интерфейса
surface.CreateFont("gmm_UI_Big"  , {font = "Consolas", size = 30, weight = 400, extended = true})
surface.CreateFont("gmm_UI_Title", {font = "Consolas", size = 20, weight = 500, extended = true})
surface.CreateFont("gmm_UI_Name" , {font = "Consolas", size = 17, weight = 600, extended = true})
surface.CreateFont("gmm_UI_Value", {font = "Consolas", size = 16, weight = 500, extended = true})
surface.CreateFont("gmm_UI_Text" , {font = "Consolas", size = 15, weight = 400, extended = true})
surface.CreateFont("gmm_UI_Small", {font = "Consolas", size = 13, weight = 400, extended = true})

-- ----------------------------------------------------------------------
-- Экспорт единой палитры оформления в GMM_C.UI
-- ----------------------------------------------------------------------
local UI = GMM_C.UI

UI.ColorText            = Color(34 , 38 , 46 , 255)
UI.ColorTitle           = Color(30 , 57 , 91 , 255)
UI.ColorTitleGlow       = Color(255, 255, 255, 200)
UI.ColorDim             = Color(98 , 108, 122, 255)
UI.ColorPrefix          = Color(124, 138, 158, 255)
UI.ColorWarn            = Color(176, 90 , 0  , 255)
UI.ColorWhite           = Color(255, 255, 255, 255)
UI.ColorCardFill        = Color(252, 253, 255, 255)
UI.ColorCardFillHot     = Color(243, 249, 255, 255)
UI.ColorCardBorder      = Color(163, 181, 204, 255)
UI.ColorCardBorderHot   = Color(100, 150, 200, 255)
UI.ColorInnerLight      = Color(255, 255, 255, 255)
UI.ColorShadow          = Color(40 , 70 , 110, 38)
UI.ColorGlassTop        = Color(241, 248, 255, 255)
UI.ColorGlassBottom     = Color(212, 228, 247, 255)
UI.ColorDisabledVeil    = Color(252, 253, 255, 150)
UI.ColorCheck           = Color(33 , 87 , 160, 255)
UI.ColorGrooveBorder    = Color(160, 168, 178, 255)
UI.ColorGrooveBack      = Color(232, 236, 240, 255)
UI.ColorGrooveFill      = Color(110, 175, 228, 255)
UI.ColorEntryBorder     = Color(171, 173, 179, 255)
UI.ColorEntryHot        = Color(87 , 148, 191, 255)
UI.ColorEntryFocus      = Color(51 , 153, 255, 255)
UI.ColorEntryFill       = Color(255, 255, 255, 255)
UI.ColorEntryReadOnly   = Color(240, 240, 240, 255)
UI.ColorProgressBorder  = Color(172, 172, 172, 255)
UI.ColorProgressBack    = Color(232, 232, 232, 255)
UI.ColorBarGreen        = Color(6  , 176, 37 , 255)
UI.ColorBarOrange       = Color(240, 160, 30 , 255)
UI.ColorBadgeFill       = Color(74 , 144, 200, 255)
UI.ColorBadgeBorder     = Color(44 , 98 , 139, 255)
UI.ColorBadgeWarnFill   = Color(228, 43 , 24 , 255)
UI.ColorBadgeWarnBorder = Color(160, 90 , 10 , 255)
UI.ColorBadgeGoldFill   = Color(210, 150, 20 , 255)
UI.ColorBadgeGoldBorder = Color(140, 95 , 10 , 255)

UI.ButtonStyles = {
    Normal   = {Border = Color(112, 112, 112), Top = Color(242, 242, 242), Bottom = Color(219, 219, 219), Text = UI.ColorText},
    Hover    = {Border = Color(60 , 127, 177), Top = Color(234, 246, 253), Bottom = Color(167, 217, 245), Text = UI.ColorText},
    Down     = {Border = Color(44 , 98 , 139), Top = Color(196, 229, 246), Bottom = Color(104, 179, 219), Text = UI.ColorText},
    Disabled = {Border = Color(173, 178, 181), Top = Color(244, 244, 244), Bottom = Color(244, 244, 244), Text = Color(131, 131, 131)}
}

UI.ItemStyles = {
    Selected = {Border = Color(125, 162, 206), Top = Color(220, 235, 252), Bottom = Color(193, 219, 252)},
    Hover    = {Border = Color(184, 214, 251), Top = Color(250, 252, 255), Bottom = Color(235, 244, 253)}
}

UI.Pad          = 12
UI.PadY         = 10
UI.TitleH       = 26
UI.TagH         = 16
UI.LineH        = 17
UI.TitleLineH   = 20
UI.GapY         = 8
UI.FooterH      = 24
UI.EnumLineH    = 26
UI.ValueW       = 70
UI.CornerRadius = 4
UI.ResetW       = 84

-- ----------------------------------------------------------------------
-- Экспорт общих функций отрисовки
-- ----------------------------------------------------------------------
function UI.FormatAgo(Seconds)
    local Total = math.floor(Seconds)
    if Total < 60 then return Total .. " с назад" end
    if Total < 3600 then return math.floor(Total / 60) .. " мин назад" end
    return math.floor(Total / 3600) .. " ч назад"
end

function UI.WrapLines(Text, Font, MaxWidth)
    surface.SetFont(Font)
    local Lines = {}
    local Line  = ""
    for Word in string.gmatch(Text, "%S+") do
        local Candidate = Word
        if Line ~= "" then Candidate = Line .. " " .. Word end
        local CandidateW = surface.GetTextSize(Candidate)
        if CandidateW > MaxWidth and Line ~= "" then
            table.insert(Lines, Line)
            Line = Word
        else
            Line = Candidate
        end
    end
    if Line ~= "" then table.insert(Lines, Line) end
    return Lines
end

function UI.DrawGloss(X, Y, W, H, Radius, TopColor, BottomColor)
    local HalfH = math.floor(H / 2)
    draw.RoundedBoxEx(Radius, X, Y, W, HalfH, TopColor, true, true, false, false)
    draw.RoundedBoxEx(Radius, X, Y + HalfH, W, H - HalfH, BottomColor, false, false, true, true)
end

function UI.DrawGlossBox(X, Y, W, H, Style, Radius)
    draw.RoundedBox(Radius, X, Y, W, H, Style.Border)
    draw.RoundedBox(math.max(Radius - 1, 1), X + 1, Y + 1, W - 2, H - 2, UI.ColorInnerLight)
    UI.DrawGloss(X + 2, Y + 2, W - 4, H - 4, math.max(Radius - 2, 1), Style.Top, Style.Bottom)
end

function UI.DrawItemBox(X, Y, W, H, Style)
    draw.RoundedBox(3, X, Y, W, H, Style.Border)
    UI.DrawGloss(X + 1, Y + 1, W - 2, H - 2, 2, Style.Top, Style.Bottom)
end

function UI.DrawCardBack(w, h, Hot)
    local CardH = h - 2
    draw.RoundedBox(UI.CornerRadius, 1, 2, w - 2, CardH, UI.ColorShadow)
    if Hot then
        draw.RoundedBox(UI.CornerRadius, 0, 0, w, CardH, UI.ColorCardBorderHot)
        draw.RoundedBox(UI.CornerRadius - 1, 1, 1, w - 2, CardH - 2, UI.ColorCardFillHot)
    else
        draw.RoundedBox(UI.CornerRadius, 0, 0, w, CardH, UI.ColorCardBorder)
        draw.RoundedBox(UI.CornerRadius - 1, 1, 1, w - 2, CardH - 2, UI.ColorCardFill)
    end
end

function UI.DrawGlassBack(w, h)
    local CardH = h - 2
    draw.RoundedBox(UI.CornerRadius, 1, 2, w - 2, CardH, UI.ColorShadow)
    draw.RoundedBox(UI.CornerRadius, 0, 0, w, CardH, UI.ColorCardBorder)
    UI.DrawGloss(1, 1, w - 2, CardH - 2, UI.CornerRadius - 1, UI.ColorGlassTop, UI.ColorGlassBottom)
end

function UI.DrawTitleText(Text, Font, X, Y)
    draw.SimpleText(Text, Font, X + 1, Y + 1, UI.ColorTitleGlow, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    draw.SimpleText(Text, Font, X    , Y    , UI.ColorTitle    , TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
end

function UI.DrawBadge(Text, Font, RightX, CenterY, Fill, Border)
    surface.SetFont(Font)
    local TW, TH = surface.GetTextSize(Text)
    local W = TW + 18
    local H = TH + 4
    local X = math.floor(RightX - W)
    local Y = math.floor(CenterY - H / 2)
    local R = math.floor(H / 2)
    draw.RoundedBox(R, X, Y, W, H, Border)
    draw.RoundedBox(R - 1, X + 1, Y + 1, W - 2, H - 2, Fill)
    draw.SimpleText(Text, Font, X + W / 2, Y + H / 2, UI.ColorWhite, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

function UI.DrawCheckMark(X, Y, ColorMark)
    surface.SetDrawColor(ColorMark)
    surface.DrawLine(X + 3, Y + 7 , X + 6 , Y + 10)
    surface.DrawLine(X + 3, Y + 8 , X + 6 , Y + 11)
    surface.DrawLine(X + 6, Y + 10, X + 11, Y + 4)
    surface.DrawLine(X + 6, Y + 11, X + 11, Y + 5)
end

function UI.DrawCheckBox(X, Y, Checked, Hot, Disabled)
    local Style = UI.ButtonStyles.Normal
    if Disabled then
        Style = UI.ButtonStyles.Disabled
    elseif Hot then
        Style = UI.ButtonStyles.Hover
    end
    UI.DrawGlossBox(X, Y, 14, 14, Style, 2)
    if Checked then
        local CheckColor = UI.ColorCheck
        if Disabled then
            CheckColor = Color(140, 145, 152, 255)
        end
        UI.DrawCheckMark(X, Y, CheckColor)
    end
end

function UI.DrawProgress(X, Y, W, H, Fraction, Fill, Alpha)
    draw.RoundedBox(3, X, Y, W, H, UI.ColorProgressBorder)
    draw.RoundedBox(2, X + 1, Y + 1, W - 2, H - 2, UI.ColorProgressBack)
    local FillW = math.floor((W - 2) * Fraction)
    if FillW < 1 then return end
    surface.SetDrawColor(Fill.r, Fill.g, Fill.b, Alpha)
    surface.DrawRect(X + 1, Y + 1, FillW, H - 2)
    if Fill.r > 20 or Fill.g > 20 or Fill.b > 20 then
        surface.SetDrawColor(255, 255, 255, 70)
        surface.DrawRect(X + 1, Y + 1, FillW, math.floor((H - 2) / 2))
    end
end

function UI.StyleGlossButton(Button, Text)
    Button:SetText("")
    Button:SetTextColor(Color(0, 0, 0, 0))
    Button.Paint = function(self, w, h)
        local State = "Normal"
        if not self:IsEnabled() then
            State = "Disabled"
        elseif self:IsDown() then
            State = "Down"
        elseif self:IsHovered() then
            State = "Hover"
        end
        local Style = UI.ButtonStyles[State]
        UI.DrawGlossBox(0, 0, w, h, Style, UI.CornerRadius)
        draw.SimpleText(self.__Label or Text, "gmm_UI_Text", w / 2, h / 2, Style.Text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
end

-- ----------------------------------------------------------------------
-- Подключение модулей вкладок
-- ----------------------------------------------------------------------
include("utilities_core.lua")
include("utilities_convars.lua")
include("utilities_anomalies.lua")
include("utilities_achievements.lua")

-- ----------------------------------------------------------------------
-- Кастомный рендер табов в дереве Utilities
-- ----------------------------------------------------------------------
local function IsAnomaliesUnlocked()
    if GMM ~= nil and GMM.Func ~= nil and isfunction(GMM.Func.CoreCompleted) then
        return (GMM.Func.CoreCompleted() == true)
    end
    return false
end

local ToolItemSpecs = {
    ["01_CORE"] = {
        Title     = ":: CORE ::",
        Badge     = "KERNEL",
        BadgeFill = Color(0, 0, 255, 255),
        BadgeBord = UI.ColorBadgeBorder,
        Draw      = function(Panel, w, h, Spec)
            local Pulse     = math.abs(math.sin(RealTime() * 3))
            local TextColor = UI.ColorTitle
            if Panel:IsHovered() then
                TextColor = Color(20 + math.floor(Pulse * 40), 90, 180, 255)
            end
            local YOffset = 0
            if Panel:IsDown() then YOffset = 1 end
            draw.SimpleText(Spec.Title, "gmm_UI_Name", 8, math.floor(h / 2) + YOffset, TextColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            UI.DrawBadge(Spec.Badge, "gmm_UI_Small", w - 8, math.floor(h / 2) + YOffset, Spec.BadgeFill, Spec.BadgeBord)
        end
    },
    ["02_ANOMALIES"] = {
        Title     = "! ANOMALIES",
        Badge     = "WARN",
        BadgeFill = UI.ColorBadgeWarnFill,
        BadgeBord = UI.ColorBadgeWarnBorder,
        Draw      = function(Panel, w, h, Spec)
            local Pulse     = math.abs(math.sin(RealTime() * 5))
            local Alpha     = 180 + math.floor(Pulse * 75)
            local TextColor = Color(220, 40 + math.floor(Pulse * 50), 30, Alpha)
            local TitleText = Spec.Title
            if not IsAnomaliesUnlocked() then
                TitleText = GMM.ConVars.GetGlitchText("ANOMALIES_LOCKED", 11)
            end
            local YOffset = 0
            if Panel:IsDown() then YOffset = 1 end
            draw.SimpleText(TitleText, "gmm_UI_Name", 8, math.floor(h / 2) + YOffset, TextColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            UI.DrawBadge(Spec.Badge, "gmm_UI_Small", w - 8, math.floor(h / 2) + YOffset, Spec.BadgeFill, Spec.BadgeBord)
        end
    },
    ["03_CONVAR_CLIENT"] = {
        Title     = ".config Client",
        Badge     = "CL",
        BadgeFill = Color(222, 169, 9, 255),
        BadgeBord = Color(40, 95 , 70 , 255),
        Draw      = function(Panel, w, h, Spec)
            local YOffset = 0
            if Panel:IsDown() then YOffset = 1 end
            draw.SimpleText(Spec.Title, "gmm_UI_Text", 8, math.floor(h / 2) + YOffset, UI.ColorText, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            UI.DrawBadge(Spec.Badge, "gmm_UI_Small", w - 8, math.floor(h / 2) + YOffset, Spec.BadgeFill, Spec.BadgeBord)
        end
    },
    ["04_CONVAR_SERVER"] = {
        Title     = ".config Server",
        Badge     = "SV",
        BadgeFill = Color(3, 169, 244, 255),
        BadgeBord = Color(35, 75 , 120, 255),
        Draw      = function(Panel, w, h, Spec)
            local YOffset = 0
            if Panel:IsDown() then YOffset = 1 end
            draw.SimpleText(Spec.Title, "gmm_UI_Text", 8, math.floor(h / 2) + YOffset, UI.ColorText, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            UI.DrawBadge(Spec.Badge, "gmm_UI_Small", w - 8, math.floor(h / 2) + YOffset, Spec.BadgeFill, Spec.BadgeBord)
        end
    },
    ["05_ACHIEVEMENTS"] = {
        Title     = "? ACHIEV.",
        Badge     = "LIST",
        BadgeFill = Color(128, 128, 128, 255),
        BadgeBord = UI.ColorBadgeGoldBorder,
        Draw      = function(Panel, w, h, Spec)
            local YOffset = 0
            if Panel:IsDown() then YOffset = 1 end
            draw.SimpleText(Spec.Title, "gmm_UI_Name", 8, math.floor(h / 2) + YOffset, UI.ColorTitle, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            UI.DrawBadge(Spec.Badge, "gmm_UI_Small", w - 8, math.floor(h / 2) + YOffset, Spec.BadgeFill, Spec.BadgeBord)
        end
    },
}

local function MatchToolSpec(Panel)
    if not IsValid(Panel) then return nil end
    local CurrentText = Panel.__GMMOrigText
    if CurrentText == nil and Panel.GetText ~= nil then
        CurrentText = Panel:GetText()
    end
    if CurrentText ~= nil and CurrentText ~= "" then
        local Spec = ToolItemSpecs[CurrentText]
        if Spec ~= nil then return Spec end
    end
    return nil
end

local function InstallToolOverlay(Panel, Spec)
    if not IsValid(Panel) then return end
    if Panel.__GMMDecorated then return end
    Panel.__GMMDecorated = true
    Panel.__GMMOrigText  = Panel:GetText()
    Panel:SetText("")
    Panel:SetTextColor(Color(0, 0, 0, 0))
    Panel:SetTall(24)

    Panel.Paint = function(self, w, h)
        if self:IsDown() then
            UI.DrawItemBox(0, 0, w, h, UI.ItemStyles.Selected)
        elseif self:IsHovered() then
            UI.DrawItemBox(0, 0, w, h, UI.ItemStyles.Hover)
        end
        Spec.Draw(self, w, h, Spec)
    end
    Panel.PaintOver = function(self, w, h) end
end

local function ScanToolPanel(Panel)
    if not IsValid(Panel) then return end
    local Spec = MatchToolSpec(Panel)
    if Spec ~= nil then
        InstallToolOverlay(Panel, Spec)
    end
    local Children = Panel:GetChildren()
    if Children ~= nil then
        for i = 1, #Children do
            ScanToolPanel(Children[i])
        end
    end
end

local function ScanAllToolMenus()
    if not IsValid(g_SpawnMenu) then return end
    local Root = nil
    if g_SpawnMenu.GetToolMenu ~= nil then
        Root = g_SpawnMenu:GetToolMenu()
    end
    if not IsValid(Root) and g_SpawnMenu.ToolMenu ~= nil then
        Root = g_SpawnMenu.ToolMenu
    end
    if IsValid(Root) then
        ScanToolPanel(Root)
    end
end

hook.Add("SpawnMenuCreated", "gmm_menu_overlay_created", function()
    timer.Simple(0, ScanAllToolMenus)
end)

hook.Add("PostReloadToolsMenu", "gmm_menu_overlay_reload", function()
    timer.Simple(0, ScanAllToolMenus)
end)

hook.Add("OnSpawnMenuOpen", "gmm_menu_overlay_open", function()
    timer.Simple(0, ScanAllToolMenus)
end)

timer.Create("gmm_menu_overlay_scanner", 1, 0, function()
    if IsValid(g_SpawnMenu) and g_SpawnMenu:IsVisible() then
        ScanAllToolMenus()
    end
end)

-- ----------------------------------------------------------------------
-- Регистрация табов в панели спавн-меню
-- ----------------------------------------------------------------------
hook.Add("PopulateToolMenu", "gmm_populate_tools", function()
    if GMM_C.DoSettingsUnlock ~= nil and not GMM_C.DoSettingsUnlock() then return end

    spawnmenu.AddToolMenuOption("Utilities", "GMM", "gmm_Menu_Main", "01_CORE", "", "", function(Panel)
        if GMM_C.CoreTab ~= nil and isfunction(GMM_C.CoreTab.Build) then
            GMM_C.CoreTab.Build(Panel)
        else
            Panel:Help("CORE TAB FAILED TO LOAD!")
        end
    end)

    if IsAnomaliesUnlocked() then
        spawnmenu.AddToolMenuOption("Utilities", "GMM", "gmm_Menu_Anomalies", "02_ANOMALIES", "", "", function(Panel)
            if GMM_C.AnomaliesTab ~= nil and isfunction(GMM_C.AnomaliesTab.Build) then
                GMM_C.AnomaliesTab.Build(Panel)
            else
                Panel:Help("ANOMALIES TAB FAILED TO LOAD!")
            end
        end)
    end

    spawnmenu.AddToolMenuOption("Utilities", "GMM", "gmm_Menu_ClientConVars", "03_CONVAR_CLIENT", "", "", function(Panel)
        if GMM_C.ConVarsTab ~= nil and isfunction(GMM_C.ConVarsTab.Build) then
            GMM_C.ConVarsTab.Build(Panel, false)
        else
            Panel:Help("CONVARS TAB FAILED TO LOAD!")
        end
    end)

    spawnmenu.AddToolMenuOption("Utilities", "GMM", "gmm_Menu_ServerConVars", "04_CONVAR_SERVER", "", "", function(Panel)
        if GMM_C.ConVarsTab ~= nil and isfunction(GMM_C.ConVarsTab.Build) then
            GMM_C.ConVarsTab.Build(Panel, true)
        else
            Panel:Help("CONVARS TAB FAILED TO LOAD!")
        end
    end)

    spawnmenu.AddToolMenuOption("Utilities", "GMM", "gmm_Menu_Achievements", "05_ACHIEVEMENTS", "", "", function(Panel)
        if GMM_C.AchievementsTab ~= nil and isfunction(GMM_C.AchievementsTab.Build) then
            GMM_C.AchievementsTab.Build(Panel)
        else
            Panel:Help("ACHIEVEMENTS TAB FAILED TO LOAD!")
        end
    end)

    timer.Simple(0, function()
        ScanAllToolMenus()
    end)
end)