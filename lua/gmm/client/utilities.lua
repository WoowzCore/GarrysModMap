-- ======================================================================
-- GMM Engine - Utilities, ConVar Panels & Menu Overlays
-- Pure Standard Lua Syntax (No GLua C-Operators)
-- ======================================================================

surface.CreateFont("gmm_UI_Big"  , {font = "Consolas", size = 30, weight = 400, extended = true})
surface.CreateFont("gmm_UI_Title", {font = "Consolas", size = 20, weight = 500, extended = true})
surface.CreateFont("gmm_UI_Name" , {font = "Consolas", size = 17, weight = 600, extended = true})
surface.CreateFont("gmm_UI_Value", {font = "Consolas", size = 16, weight = 500, extended = true})
surface.CreateFont("gmm_UI_Text" , {font = "Consolas", size = 15, weight = 400, extended = true})
surface.CreateFont("gmm_UI_Small", {font = "Consolas", size = 13, weight = 400, extended = true})

local ColorText            = Color(34 , 38 , 46 , 255)
local ColorTitle           = Color(30 , 57 , 91 , 255)
local ColorTitleGlow       = Color(255, 255, 255, 200)
local ColorDim             = Color(98 , 108, 122, 255)
local ColorPrefix          = Color(124, 138, 158, 255)
local ColorWarn            = Color(176, 90 , 0  , 255)
local ColorWhite           = Color(255, 255, 255, 255)
local ColorCardFill        = Color(252, 253, 255, 255)
local ColorCardFillHot     = Color(243, 249, 255, 255)
local ColorCardBorder      = Color(163, 181, 204, 255)
local ColorCardBorderHot   = Color(100, 150, 200, 255)
local ColorInnerLight      = Color(255, 255, 255, 255)
local ColorShadow          = Color(40 , 70 , 110, 38)
local ColorGlassTop        = Color(241, 248, 255, 255)
local ColorGlassBottom     = Color(212, 228, 247, 255)
local ColorDisabledVeil    = Color(252, 253, 255, 150)
local ColorCheck           = Color(33 , 87 , 160, 255)
local ColorGrooveBorder    = Color(160, 168, 178, 255)
local ColorGrooveBack      = Color(232, 236, 240, 255)
local ColorGrooveFill      = Color(110, 175, 228, 255)
local ColorEntryBorder     = Color(171, 173, 179, 255)
local ColorEntryHot        = Color(87 , 148, 191, 255)
local ColorEntryFocus      = Color(51 , 153, 255, 255)
local ColorEntryFill       = Color(255, 255, 255, 255)
local ColorEntryReadOnly   = Color(240, 240, 240, 255)
local ColorProgressBorder  = Color(172, 172, 172, 255)
local ColorProgressBack    = Color(232, 232, 232, 255)
local ColorBarGreen        = Color(6  , 176, 37 , 255)
local ColorBarOrange       = Color(240, 160, 30 , 255)
local ColorBadgeFill       = Color(74 , 144, 200, 255)
local ColorBadgeBorder     = Color(44 , 98 , 139, 255)
local ColorBadgeWarnFill   = Color(228, 43 , 24 , 255)
local ColorBadgeWarnBorder = Color(160, 90 , 10 , 255)
local ColorBadgeGoldFill   = Color(210, 150, 20 , 255)
local ColorBadgeGoldBorder = Color(140, 95 , 10 , 255)

local ButtonStyles = {
    Normal   = {Border = Color(112, 112, 112), Top = Color(242, 242, 242), Bottom = Color(219, 219, 219), Text = ColorText},
    Hover    = {Border = Color(60 , 127, 177), Top = Color(234, 246, 253), Bottom = Color(167, 217, 245), Text = ColorText},
    Down     = {Border = Color(44 , 98 , 139), Top = Color(196, 229, 246), Bottom = Color(104, 179, 219), Text = ColorText},
    Disabled = {Border = Color(173, 178, 181), Top = Color(244, 244, 244), Bottom = Color(244, 244, 244), Text = Color(131, 131, 131)}
}

local ItemStyles = {
    Selected = {Border = Color(125, 162, 206), Top = Color(220, 235, 252), Bottom = Color(193, 219, 252)},
    Hover    = {Border = Color(184, 214, 251), Top = Color(250, 252, 255), Bottom = Color(235, 244, 253)}
}

local Pad              = 12
local PadY             = 10
local TitleH           = 26
local TagH             = 16
local LineH            = 17
local GapY             = 8
local FooterH          = 24
local EnumLineH        = 26
local ValueW           = 70
local CornerRadius     = 4
local ResetW           = 84
local ConVarNamePrefix = "gmm_convar_"

-- ----------------------------------------------------------------------
-- Общие функции форматирования и отрисовки контролов
-- ----------------------------------------------------------------------

local function ConVarDecimals(Def)
    if Def.Type == "Int" then return 0 end
    if Def.Max - Def.Min <= 1 then return 3 end
    return 2
end

local FormatFlags = function(Def, Text)
    local Mask  = tonumber(Text) or 0
    local Names = {}
    for i = 1, #Def.Flags do
        local Flag = Def.Flags[i]
        if bit.band(Mask, Flag.Value) ~= 0 then table.insert(Names, Flag.Name) end
    end
    if #Names == 0 then return Text .. " (ничего)" end
    return Text .. " (" .. table.concat(Names, ", ") .. ")"
end

local FormatValue = function(Def, Text)
    if Def.Type == "Bool" then
        if (tonumber(Text) or 0) ~= 0 then return "TRUE" end
        return "FALSE"
    end
    if Def.Type == "Enum" then return Text .. " (" .. GMM.ConVars.GetDisplayText(Def, Text) .. ")" end
    if Def.Flags ~= nil then return FormatFlags(Def, Text) end
    if Text == "" then return "(nil)" end
    return Text
end

local FormatAgo = function(Seconds)
    local Total = math.floor(Seconds)
    if Total < 60 then return Total .. " с назад" end
    if Total < 3600 then return math.floor(Total / 60) .. " мин назад" end
    return math.floor(Total / 3600) .. " ч назад"
end

local WrapLines = function(Text, Font, MaxWidth)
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

local DrawGloss = function(X, Y, W, H, Radius, TopColor, BottomColor)
    local HalfH = math.floor(H / 2)
    draw.RoundedBoxEx(Radius, X, Y, W, HalfH, TopColor, true, true, false, false)
    draw.RoundedBoxEx(Radius, X, Y + HalfH, W, H - HalfH, BottomColor, false, false, true, true)
end

local DrawGlossBox = function(X, Y, W, H, Style, Radius)
    draw.RoundedBox(Radius, X, Y, W, H, Style.Border)
    draw.RoundedBox(math.max(Radius - 1, 1), X + 1, Y + 1, W - 2, H - 2, ColorInnerLight)
    DrawGloss(X + 2, Y + 2, W - 4, H - 4, math.max(Radius - 2, 1), Style.Top, Style.Bottom)
end

local DrawItemBox = function(X, Y, W, H, Style)
    draw.RoundedBox(3, X, Y, W, H, Style.Border)
    DrawGloss(X + 1, Y + 1, W - 2, H - 2, 2, Style.Top, Style.Bottom)
end

local DrawCardBack = function(w, h, Hot)
    local CardH = h - 2
    draw.RoundedBox(CornerRadius, 1, 2, w - 2, CardH, ColorShadow)
    if Hot then
        draw.RoundedBox(CornerRadius, 0, 0, w, CardH, ColorCardBorderHot)
        draw.RoundedBox(CornerRadius - 1, 1, 1, w - 2, CardH - 2, ColorCardFillHot)
    else
        draw.RoundedBox(CornerRadius, 0, 0, w, CardH, ColorCardBorder)
        draw.RoundedBox(CornerRadius - 1, 1, 1, w - 2, CardH - 2, ColorCardFill)
    end
end

local DrawGlassBack = function(w, h)
    local CardH = h - 2
    draw.RoundedBox(CornerRadius, 1, 2, w - 2, CardH, ColorShadow)
    draw.RoundedBox(CornerRadius, 0, 0, w, CardH, ColorCardBorder)
    DrawGloss(1, 1, w - 2, CardH - 2, CornerRadius - 1, ColorGlassTop, ColorGlassBottom)
end

local DrawTitleText = function(Text, Font, X, Y)
    draw.SimpleText(Text, Font, X + 1, Y + 1, ColorTitleGlow, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    draw.SimpleText(Text, Font, X    , Y    , ColorTitle    , TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
end

local DrawBadge = function(Text, Font, RightX, CenterY, Fill, Border)
    surface.SetFont(Font)
    local TW, TH = surface.GetTextSize(Text)
    local W = TW + 18
    local H = TH + 4
    local X = math.floor(RightX - W)
    local Y = math.floor(CenterY - H / 2)
    local R = math.floor(H / 2)
    draw.RoundedBox(R, X, Y, W, H, Border)
    draw.RoundedBox(R - 1, X + 1, Y + 1, W - 2, H - 2, Fill)
    draw.SimpleText(Text, Font, X + W / 2, Y + H / 2, ColorWhite, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

local DrawCheckMark = function(X, Y, Color)
    surface.SetDrawColor(Color)
    surface.DrawLine(X + 3, Y + 7 , X + 6 , Y + 10)
    surface.DrawLine(X + 3, Y + 8 , X + 6 , Y + 11)
    surface.SetDrawColor(Color)
    surface.DrawLine(X + 6, Y + 10, X + 11, Y + 4)
    surface.DrawLine(X + 6, Y + 11, X + 11, Y + 5)
end

local DrawCheckBox = function(X, Y, Checked, Hot)
    local Style = ButtonStyles.Normal
    if Hot then Style = ButtonStyles.Hover end
    DrawGlossBox(X, Y, 14, 14, Style, 2)
    if Checked then DrawCheckMark(X, Y, ColorCheck) end
end

local DrawProgress = function(X, Y, W, H, Fraction, Fill, Alpha)
    draw.RoundedBox(3, X, Y, W, H, ColorProgressBorder)
    draw.RoundedBox(2, X + 1, Y + 1, W - 2, H - 2, ColorProgressBack)
    local FillW = math.floor((W - 2) * Fraction)
    if FillW < 1 then return end
    surface.SetDrawColor(Fill.r, Fill.g, Fill.b, Alpha)
    surface.DrawRect(X + 1, Y + 1, FillW, H - 2)
    surface.SetDrawColor(255, 255, 255, 70)
    surface.DrawRect(X + 1, Y + 1, FillW, math.floor((H - 2) / 2))
end

local StyleGlossButton = function(Button, Text)
    Button:SetText("")
    Button.Paint = function(self, w, h)
        local State = "Normal"
        if not self:IsEnabled() then
            State = "Disabled"
        elseif self:IsDown() then
            State = "Down"
        elseif self:IsHovered() then
            State = "Hover"
        end
        local Style = ButtonStyles[State]
        DrawGlossBox(0, 0, w, h, Style, CornerRadius)
        draw.SimpleText(self.__Label or Text, "gmm_UI_Text", w / 2, h / 2, Style.Text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
end

-- ----------------------------------------------------------------------
-- Логика ConVar Controls
-- ----------------------------------------------------------------------

local ApplyConVarLater = function(Def, Value)
    local Delay = 0.05
    if Def.Server then Delay = 0.3 end
    timer.Create("gmm_ConVarApply_" .. Def.Name, Delay, 1, function()
        if Def.Server then
            net.Start("gmm_SetServerConVar")
            net.WriteString(Def.Name)
            net.WriteString(tostring(Value))
            net.SendToServer()
        else
            RunConsoleCommand(Def.Name, tostring(Value))
        end
    end)
end

local SetRowText = function(Row, Text)
    if Row.__ReadOnly then return end
    if Text == Row.__Text then return end
    Row.__Text     = Text
    Row.__ResyncAt = RealTime() + 1.2
    ApplyConVarLater(Row.__Def, Text)
end

local ApplyRowText = function(Row, Text)
    Row.__Text = Text
    local Control = Row.__Control
    if Control ~= nil and Control.__ApplyText ~= nil then Control:__ApplyText(Text) end
end

local BuildBoolControl = function(Row)
    local Control = vgui.Create("DButton", Row)
    Control:SetText("")
    Row.__ControlHeight = 22
    Control.Paint = function(self, w, h)
        local IsOn = (tonumber(Row.__Text) or 0) ~= 0
        local Style = ButtonStyles.Normal
        if self:IsHovered() then Style = ButtonStyles.Hover end
        local BoxY = math.floor((h - 14) / 2)
        DrawGlossBox(0, BoxY, 14, 14, Style, 2)
        if IsOn and not Row.__Locked then DrawCheckMark(0, BoxY, ColorCheck) end
        local Label      = "FALSE"
        local LabelColor = ColorText
        if IsOn then Label = "TRUE" end
        if Row.__Locked then
            Label      = GMM.ConVars.GetGlitchText(Row.__Def.Name .. "_bool", 5)
            LabelColor = Row.__GlitchColor
        end
        draw.SimpleText(Label, "gmm_UI_Value", 24, h / 2, LabelColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end
    Control.DoClick = function()
        if (tonumber(Row.__Text) or 0) ~= 0 then
            SetRowText(Row, "0")
        else
            SetRowText(Row, "1")
        end
    end
    return Control
end

local StyleEntry = function(Entry, Row)
    Entry:SetFont("gmm_UI_Value")
    Entry:SetUpdateOnType(false)
    Entry:SetEnabled(not Row.__ReadOnly)
    Entry.Paint = function(self, w, h)
        local Border = ColorEntryBorder
        if self:HasFocus() then
            Border = ColorEntryFocus
        elseif self:IsHovered() then
            Border = ColorEntryHot
        end
        local Fill = ColorEntryFill
        if Row.__ReadOnly then Fill = ColorEntryReadOnly end
        draw.RoundedBox(2, 0, 0, w, h, Border)
        draw.RoundedBox(1, 1, 1, w - 2, h - 2, Fill)
        if Row.__Locked then
            draw.SimpleText(GMM.ConVars.GetGlitchText(Row.__Def.Name .. "_entry", 6), "gmm_UI_Value", 4, h / 2, Row.__GlitchColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            return
        end
        self:DrawTextEntryText(ColorText, ColorEntryFocus, ColorText)
    end
    local BaseLoseFocus = Entry.OnLoseFocus
    Entry.OnLoseFocus = function(self)
        if BaseLoseFocus ~= nil then BaseLoseFocus(self) end
        if self.__Commit ~= nil then self:__Commit() end
    end
    Entry.OnEnter = function(self)
        if self.__Commit ~= nil then self:__Commit() end
    end
end

local BuildSliderControl = function(Row)
    local Def      = Row.__Def
    local Decimals = ConVarDecimals(Def)
    local Range    = Def.Max - Def.Min
    local Control = vgui.Create("DPanel", Row)
    Control:SetPaintBackground(false)
    Control:SetCursor("hand")
    Row.__ControlHeight = 26
    local Entry = vgui.Create("DTextEntry", Control)
    StyleEntry(Entry, Row)
    Control.__Entry = Entry
    Entry.__Commit = function(self)
        local Number = tonumber(self:GetValue())
        if Number == nil then
            self:SetValue(Row.__Text)
            return
        end
        Number = math.Round(math.Clamp(Number, Def.Min, Def.Max), Decimals)
        local Text = tostring(Number)
        SetRowText(Row, Text)
        self:SetValue(Text)
    end
    Control.PerformLayout = function(self, w, h)
        Entry:SetPos(w - ValueW, 0)
        Entry:SetSize(ValueW, h)
    end
    Control.__ApplyText = function(self, Text)
        if Entry:HasFocus() then return end
        Entry:SetValue(Text)
    end
    Control.__SetFromX = function(self, X)
        local Span = self:GetWide() - ValueW - 6 - 12
        if Span < 1 then return end
        local Fraction = math.Clamp((X - 6) / Span, 0, 1)
        local Value    = math.Round(Def.Min + Range * Fraction, Decimals)
        SetRowText(Row, tostring(Value))
        Entry:SetValue(tostring(Value))
    end
    Control.Paint = function(self, w, h)
        local TrackW   = w - ValueW - 6
        local Span     = TrackW - 12
        local Number   = tonumber(Row.__Text) or Def.Min
        local Fraction = 0
        if Range > 0 and not Row.__Locked then Fraction = math.Clamp((Number - Def.Min) / Range, 0, 1) end
        local CenterY = math.floor(h / 2)
        local ThumbX  = math.floor(Span * Fraction)
        draw.RoundedBox(2, 0, CenterY - 3, TrackW, 6, ColorGrooveBorder)
        draw.RoundedBox(1, 1, CenterY - 2, TrackW - 2, 4, ColorGrooveBack)
        surface.SetDrawColor(ColorGrooveFill)
        surface.DrawRect(1, CenterY - 2, ThumbX + 6, 4)
        local Style = ButtonStyles.Normal
        if self.__Dragging then
            Style = ButtonStyles.Down
        elseif self:IsHovered() then
            Style = ButtonStyles.Hover
        end
        DrawGlossBox(ThumbX, CenterY - 10, 12, 20, Style, 3)
    end
    Control.OnMousePressed = function(self, Code)
        if Code ~= MOUSE_LEFT then return end
        if Entry:HasFocus() then Entry:KillFocus() end
        self.__Dragging = true
        self:MouseCapture(true)
        local X = self:ScreenToLocal(gui.MouseX(), 0)
        self:__SetFromX(X)
    end
    Control.OnCursorMoved = function(self, X, Y)
        if not self.__Dragging then return end
        self:__SetFromX(X)
    end
    Control.OnMouseReleased = function(self, Code)
        self.__Dragging = false
        self:MouseCapture(false)
    end
    return Control
end

local BuildStringControl = function(Row)
    local Control = vgui.Create("DTextEntry", Row)
    StyleEntry(Control, Row)
    Row.__ControlHeight = 26
    Control.__Commit = function(self)
        SetRowText(Row, self:GetValue())
    end
    Control.__ApplyText = function(self, Text)
        if self:HasFocus() then return end
        self:SetValue(Text)
    end
    return Control
end

local BuildEnumControl = function(Row)
    local Def = Row.__Def
    local Control = vgui.Create("DPanel", Row)
    Control:SetPaintBackground(false)
    Control.__Buttons   = {}
    Row.__ControlHeight = #Def.Options * EnumLineH
    for i = 1, #Def.Options do
        local Option = Def.Options[i]
        local Button = vgui.Create("DButton", Control)
        Button:SetText("")
        Button:SetPos(0, (i - 1) * EnumLineH)
        Button:SetTall(EnumLineH - 2)
        Button.Paint = function(self, w, h)
            local CanOption = GMM.ConVars.CanUseOption(Def, Option)
            local Selected  = CanOption and (tonumber(Row.__Text) == Option.Value)
            local Hot       = CanOption and self:IsHovered()
            if Selected then
                DrawItemBox(0, 0, w, h, ItemStyles.Selected)
            elseif Hot then
                DrawItemBox(0, 0, w, h, ItemStyles.Hover)
            end
            DrawCheckBox(8, math.floor(h / 2) - 7, Selected, Hot)
            local OptName  = Option.Name
            local OptValue = tostring(Option.Value)
            local OptColor = ColorText
            if not CanOption then
                OptName  = GMM.ConVars.GetGlitchText(Def.Name .. "_opt_" .. i, 10)
                OptValue = GMM.ConVars.GetGlitchText(Def.Name .. "_val_" .. i, 2)
                OptColor = GMM.ConVars.GetOptionGlitchColor(Def, Option)
            end
            draw.SimpleText(OptName , "gmm_UI_Value", 32   , h / 2, OptColor, TEXT_ALIGN_LEFT , TEXT_ALIGN_CENTER)
            draw.SimpleText(OptValue, "gmm_UI_Small", w - 8, h / 2, ColorDim, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        end
        Button.DoClick = function()
            if not GMM.ConVars.CanUseOption(Def, Option) then
                surface.PlaySound("buttons/button10.wav")
                return
            end
            SetRowText(Row, tostring(Option.Value))
        end
        table.insert(Control.__Buttons, Button)
    end
    Control.PerformLayout = function(self, w, h)
        for i = 1, #self.__Buttons do
            self.__Buttons[i]:SetWide(w)
        end
    end
    return Control
end

local BuildFlagsControl = function(Row)
    local Def = Row.__Def
    local Control = vgui.Create("DPanel", Row)
    Control:SetPaintBackground(false)
    Control.__Buttons   = {}
    Row.__ControlHeight = #Def.Flags * EnumLineH
    for i = 1, #Def.Flags do
        local Flag = Def.Flags[i]
        local Button = vgui.Create("DButton", Control)
        Button:SetText("")
        Button:SetPos(0, (i - 1) * EnumLineH)
        Button:SetTall(EnumLineH - 2)
        Button.Paint = function(self, w, h)
            local Selected = (not Row.__Locked) and (bit.band(tonumber(Row.__Text) or 0, Flag.Value) ~= 0)
            local Hot      = (not Row.__Locked) and self:IsHovered()
            if Selected then
                DrawItemBox(0, 0, w, h, ItemStyles.Selected)
            elseif Hot then
                DrawItemBox(0, 0, w, h, ItemStyles.Hover)
            end
            DrawCheckBox(8, math.floor(h / 2) - 7, Selected, Hot)
            local FlagName  = Flag.Name
            local FlagColor = ColorText
            if Row.__Locked then
                FlagName  = GMM.ConVars.GetGlitchText(Def.Name .. "_flag_" .. i, 12)
                FlagColor = Row.__GlitchColor
            end
            draw.SimpleText(FlagName, "gmm_UI_Value", 32, h / 2, FlagColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
        Button.DoClick = function()
            local Mask = bit.bxor(tonumber(Row.__Text) or 0, Flag.Value)
            SetRowText(Row, tostring(Mask))
        end
        table.insert(Control.__Buttons, Button)
    end
    Control.PerformLayout = function(self, w, h)
        for i = 1, #self.__Buttons do
            self.__Buttons[i]:SetWide(w)
        end
    end
    return Control
end

local CreateRow = function(Panel, Def, Index, CanEdit)
    local Row = vgui.Create("DPanel")
    Row:SetPaintBackground(false)
    Row:SetTall(100)
    local PrefixText = ""
    local ShortName  = Def.Name
    if string.StartWith(Def.Name, ConVarNamePrefix) then
        PrefixText = ConVarNamePrefix
        ShortName  = string.sub(Def.Name, #ConVarNamePrefix + 1)
    end
    surface.SetFont("gmm_UI_Name")
    local PrefixW = surface.GetTextSize(PrefixText)
    local RealmText = "CLIENT"
    if Def.Server then RealmText = "SERVER" end
    local TypeText = Def.Type
    if Def.Flags ~= nil then TypeText = "Flags" end
    local Tag = TypeText .. " / " .. RealmText
    if not CanEdit then Tag = Tag .. " / ONLY READ" end
    local DefaultText = Def.ConVar:GetDefault()
    local Locked        = not GMM.ConVars.CanUse(Def)
    Row.__Def           = Def
    Row.__Index         = Index
    Row.__CanEdit       = CanEdit
    Row.__Locked        = Locked
    Row.__GlitchColor   = GMM.ConVars.GetGlitchColor(Def)
    Row.__ReadOnly      = (not CanEdit) or Locked
    Row.__PrefixText    = PrefixText
    Row.__ShortName     = ShortName
    Row.__PrefixW       = PrefixW
    Row.__Tag           = Tag
    Row.__DefaultText   = DefaultText
    Row.__DefaultShown  = FormatValue(Def, DefaultText)
    Row.__Text          = Def.ConVar:GetString()
    Row.__LastText      = Row.__Text
    Row.__NextCheck     = 0
    Row.__ResyncAt      = nil
    Row.__DescLines     = {}
    Row.__WrapWidth     = -1
    Row.__DescY         = 0
    Row.__ControlY      = 0
    Row.__FooterY       = 0
    Row.__ControlHeight = 24
    Row.__ResetButton   = nil

    if Def.Flags ~= nil then
        Row.__Control = BuildFlagsControl(Row)
    elseif Def.Type == "Bool" then
        Row.__Control = BuildBoolControl(Row)
    elseif Def.Type == "Enum" then
        Row.__Control = BuildEnumControl(Row)
    elseif Def.Type == "String" then
        Row.__Control = BuildStringControl(Row)
    else
        Row.__Control = BuildSliderControl(Row)
    end

    Row.__Control:SetMouseInputEnabled(not Row.__ReadOnly)
    if Row.__Control.__ApplyText ~= nil then Row.__Control:__ApplyText(Row.__Text) end

    if CanEdit then
        local ResetButton = vgui.Create("DButton", Row)
        StyleGlossButton(ResetButton, "Сбросить")
        ResetButton:SetEnabled(not Row.__Locked)
        ResetButton.DoClick = function() SetRowText(Row, Row.__DefaultText) end
        Row.__ResetButton = ResetButton
    end

    Row.PerformLayout = function(self, w, h)
        if w < 60 then return end
        local InnerW = w - Pad * 2
        if self.__WrapWidth ~= InnerW then
            self.__WrapWidth = InnerW
            self.__DescLines = WrapLines(self.__Def.Description, "gmm_UI_Text", InnerW)
        end
        self.__DescY    = PadY + TitleH + TagH + 2
        self.__ControlY = self.__DescY + #self.__DescLines * LineH + GapY
        self.__FooterY  = self.__ControlY + self.__ControlHeight + GapY
        local Needed = self.__FooterY + FooterH + PadY + 2
        if self:GetTall() ~= Needed then self:SetTall(Needed) end
        self.__Control:SetPos(Pad, self.__ControlY)
        self.__Control:SetSize(InnerW, self.__ControlHeight)
        if self.__ResetButton ~= nil then
            self.__ResetButton:SetPos(w - Pad - ResetW, self.__FooterY)
            self.__ResetButton:SetSize(ResetW, FooterH)
        end
    end

    Row.Think = function(self)
        local Now = RealTime()
        if Now < self.__NextCheck then return end
        self.__NextCheck = Now + 0.2
        local Locked = not GMM.ConVars.CanUse(self.__Def)
        if Locked ~= self.__Locked then
            self.__Locked      = Locked
            self.__GlitchColor = GMM.ConVars.GetGlitchColor(self.__Def)
            self.__ReadOnly    = (not self.__CanEdit) or Locked
            self.__Control:SetMouseInputEnabled(not self.__ReadOnly)
            if self.__Control.__Entry ~= nil then self.__Control.__Entry:SetEnabled(not self.__ReadOnly) end
            if self.__Def.Type == "String" then self.__Control:SetEnabled(not self.__ReadOnly) end
            if self.__ResetButton ~= nil then self.__ResetButton:SetEnabled(not self.__ReadOnly) end
        end
        if timer.Exists("gmm_ConVarApply_" .. self.__Def.Name) then return end
        local Forced = false
        if self.__ResyncAt ~= nil and Now >= self.__ResyncAt then
            self.__ResyncAt = nil
            Forced = true
        end
        local Text = self.__Def.ConVar:GetString()
        if Text == self.__LastText and not Forced then return end
        self.__LastText = Text
        ApplyRowText(self, Text)
    end

    Row.Paint = function(self, w, h)
        local Hot = self:IsHovered() or self:IsChildHovered()
        DrawCardBack(w, h, Hot)
        local NameY        = PadY + TitleH / 2
        local ShortName    = self.__ShortName
        local Tag          = self.__Tag
        local DefaultShown = self.__DefaultShown
        local NameColor    = ColorTitle
        if self.__Locked then
            ShortName    = GMM.ConVars.GetGlitchText(self.__ShortName, #self.__ShortName)
            Tag          = GMM.ConVars.GetGlitchText(self.__Tag, #self.__Tag)
            DefaultShown = GMM.ConVars.GetGlitchText(self.__DefaultShown, 8)
            NameColor    = self.__GlitchColor
        end
        draw.SimpleText(self.__PrefixText, "gmm_UI_Name", Pad                 , NameY, ColorPrefix, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText(ShortName        , "gmm_UI_Name", Pad + self.__PrefixW, NameY, NameColor  , TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        local TagColor = ColorDim
        if self.__ReadOnly then TagColor = self.__GlitchColor end
        draw.SimpleText(Tag, "gmm_UI_Small", Pad, PadY + TitleH + TagH / 2 - 2, TagColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        local Lines = self.__DescLines
        for i = 1, #Lines do
            local LineText  = Lines[i]
            local LineColor = ColorText
            if self.__Locked then
                LineText  = GMM.ConVars.GetGlitchText(LineText)
                LineColor = self.__GlitchColor
            end
            draw.SimpleText(LineText, "gmm_UI_Text", Pad, self.__DescY + (i - 1) * LineH + LineH / 2, LineColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
        local FooterColor = ColorDim
        if self.__Locked then FooterColor = self.__GlitchColor end
        draw.SimpleText("По умолчанию: " .. DefaultShown, "gmm_UI_Small", Pad, self.__FooterY + FooterH / 2, FooterColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end

    Row.PaintOver = function(self, w, h)
        if not self.__ReadOnly then return end
        surface.SetDrawColor(ColorDisabledVeil)
        surface.DrawRect(Pad, self.__ControlY, w - Pad * 2, self.__ControlHeight)
    end

    Panel:AddItem(Row)
    return Row
end

local CreateHeader = function(Panel, Title, Count, Note, Warn)
    local Header = vgui.Create("DPanel")
    Header:SetPaintBackground(false)
    Header:SetTall(70)
    local NoteColor = ColorText
    if Warn then NoteColor = ColorWarn end
    Header.__Lines = {}
    Header.PerformLayout = function(self, w, h)
        if w < 60 then return end
        self.__Lines = WrapLines(Note, "gmm_UI_Text", w - Pad * 2)
        local Needed = PadY + TitleH + #self.__Lines * LineH + PadY + 2
        if self:GetTall() ~= Needed then self:SetTall(Needed) end
    end
    Header.Paint = function(self, w, h)
        DrawGlassBack(w, h)
        local TitleY = PadY + TitleH / 2
        DrawTitleText(Title, "gmm_UI_Title", Pad, TitleY)
        DrawBadge(tostring(Count), "gmm_UI_Small", w - Pad, TitleY, ColorBadgeFill, ColorBadgeBorder)
        local Lines = self.__Lines
        for i = 1, #Lines do
            draw.SimpleText(Lines[i], "gmm_UI_Text", Pad, PadY + TitleH + (i - 1) * LineH + LineH / 2, NoteColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
    end
    Panel:AddItem(Header)
    return Header
end

local CreateButton = function(Panel, Text, DoClick)
    local Button = vgui.Create("DButton")
    Button:SetTall(28)
    StyleGlossButton(Button, Text)
    Button.DoClick = DoClick
    Panel:AddItem(Button)
    return Button
end

local CreateResetAllButton = function(Panel, Rows)
    local Button = CreateButton(Panel, "Сбросить всё", function() end)
    Button.__ConfirmUntil = 0
    Button.DoClick = function(self)
        local Now = RealTime()
        if Now > self.__ConfirmUntil then
            self.__ConfirmUntil = Now + 3
            self.__Label        = "Точно? Нажми ещё раз"
            return
        end
        self.__ConfirmUntil = 0
        self.__Label        = nil
        for i = 1, #Rows do
            local Row = Rows[i]
            if not Row.__ReadOnly then
                SetRowText(Row, Row.__DefaultText)
                ApplyRowText(Row, Row.__DefaultText)
            end
        end
    end
    Button.Think = function(self)
        if self.__Label == nil then return end
        if RealTime() <= self.__ConfirmUntil then return end
        self.__Label = nil
    end
    return Button
end

local function FillConVarPanel(Panel, Server)
    Panel:ClearControls()
    local List  = GMM.ConVars[Server and "Server" or "Client"]
    local Title = ".client settings"
    if Server then Title = ".server settings" end
    local CanEdit = true
    local Note    = "Изменения применяются сразу. Если менять ConVar в консоли, значение здесь обновится само."
    local Warn    = false
    if Server then
        local Ply = LocalPlayer()
        CanEdit = IsValid(Ply) and Ply:IsSuperAdmin()
        if not CanEdit then
            Note = "Менять серверные настройки может только SUPERADMIN. Ниже текущие значения."
            Warn = true
        end
    end
    if #List == 0 then
        CreateHeader(Panel, Title, 0, "LIST IS EMPTY!", true)
        return
    end
    CreateHeader(Panel, Title, #List, Note, Warn)
    local Rows = {}
    for i = 1, #List do
        table.insert(Rows, CreateRow(Panel, List[i], i, CanEdit))
    end
    if CanEdit then CreateResetAllButton(Panel, Rows) end
end

-- ----------------------------------------------------------------------
-- Логика состояния аномалий и исследований (Anomaly Subsystem)
-- ----------------------------------------------------------------------

local IsAnomaliesUnlocked = function()
    if GMM_C ~= nil and GMM_C.Func ~= nil and isfunction(GMM_C.Func.CoreCompleted) then
        return GMM_C.Func.CoreCompleted() == true
    end
    return false
end

local AnomalyStatusInfo = {
    Locked   = {Tag = "LOCKED"       , Warn = true , Timer = false, Text = "Доступ закрыт. Пройдите квест в вкладке CORE до конца."},
    Unknown  = {Tag = "Connection...", Warn = false, Timer = false, Text = "Жду ответа сервера..."},
    NoReply  = {Tag = "NO LINK"      , Warn = true , Timer = false, Text = "СЕРВЕР УНИЧТОЖЕН! Скрипт: gmm/server/network_anomaly.lua загружен ли?"},
    Normal   = {Tag = "TIMER"        , Warn = false, Timer = true , Text = "Время до следующей аномалии."},
    Fast     = {Tag = "FAST"         , Warn = true , Timer = true , Text = "Одна и та же аномалия идёт подряд до конца таймера."},
    Rare     = {Tag = "RARE"         , Warn = false, Timer = false, Text = "Редкие аномалии случаются... (gmm_convar_anomalies_rare = 1)"},
    Disabled = {Tag = "DISABLED"     , Warn = true , Timer = false, Text = "Аномалии отключены: gmm_convar_anomalies = 0 и gmm_convar_anomalies_rare = 0."},
    NotOnMap = {Tag = "NO"           , Warn = true , Timer = false, Text = "На этой карте нет аномалий, а редкие отключены (gmm_convar_anomalies_rare = 0)"},
    Empty    = {Tag = "EMPTY"        , Warn = true , Timer = false, Text = "ГДЕ СУКА СПИСОК АНОМАЛИЙ А?! ТЫ ЧЁ СДЕЛАЛ УПЫРЬ?"}
}

local AnomalySourceNames = {
    Timer  = "таймер",
    Fast   = "вспышка",
    Rare   = "редкая",
    Manual = "вручную"
}

local AnomalyListStatuses = {Normal = true, Fast = true, Rare = true}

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
    ResultAt        = 0,
    Unlocked        = {},
    UnlockedVersion = 0
}

local AnomalyState = GMM_C.AnomalyState
local FillAnomalyPanel

local function IsAnomalyUnlocked(Key)
    if Key == nil or Key == "" then return false end
    return AnomalyState.Unlocked[Key] == true
end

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

-- ----------------------------------------------------------------------
-- Локальное сохранение изученных аномалий клиента (Client-Side Storage)
-- ----------------------------------------------------------------------

local ClientSaveDir  = "gmm"
local ClientSaveFile = "gmm/studied_anomalies.json"

local function LoadStudiedAnomalies()
    AnomalyState.Unlocked    = AnomalyState.Unlocked or {}
    AnomalyState.KnownTitles = AnomalyState.KnownTitles or {}

    if not file.Exists(ClientSaveFile, "DATA") then return end

    local RawData = file.Read(ClientSaveFile, "DATA")
    if RawData == nil or RawData == "" then return end

    local Decoded = util.JSONToTable(RawData)
    if istable(Decoded) then
        for Key, Value in pairs(Decoded) do
            AnomalyState.Unlocked[Key] = true
            if isstring(Value) and Value ~= "" then
                AnomalyState.KnownTitles[Key] = Value
            end
        end
    end
end

local function SaveStudiedAnomalies()
    if not file.IsDir(ClientSaveDir, "DATA") then
        file.CreateDir(ClientSaveDir)
    end

    local ExportTable = {}
    for Key, Unlocked in pairs(AnomalyState.Unlocked) do
        if Unlocked == true then
            ExportTable[Key] = AnomalyState.KnownTitles[Key] or true
        end
    end

    file.Write(ClientSaveFile, util.TableToJSON(ExportTable, true))
end

local function SendStudiedAnomaliesToServer()
    LoadStudiedAnomalies()

    local Keys = {}
    for Key, Unlocked in pairs(AnomalyState.Unlocked) do
        if Unlocked == true then
            table.insert(Keys, Key)
        end
    end

    local HasCore = IsAnomaliesUnlocked()

    net.Start("gmm_AnomalyCoreState")
    net.WriteBool(HasCore)
    net.WriteUInt(#Keys, 8)
    for i = 1, #Keys do
        net.WriteString(Keys[i])
    end
    net.SendToServer()
end

LoadStudiedAnomalies()

hook.Add("InitPostEntity", "gmm_Anomaly_ClientInit", function()
    LoadStudiedAnomalies()
    timer.Simple(1, SendStudiedAnomaliesToServer)

    timer.Simple(1.5, function()
        net.Start("gmm_AnomalyStateRequest")
        net.WriteBool(true)
        net.SendToServer()
    end)
end)

hook.Add("OnSpawnMenuOpen", "gmm_Anomaly_SyncOnMenu", function()
    SendStudiedAnomaliesToServer()
end)

-- ----------------------------------------------------------------------
-- Сетевой прием сигнала обнаружения аномалии
-- ----------------------------------------------------------------------

net.Receive("gmm_AnomalyDiscovered", function()
    local Key   = net.ReadString()
    local Title = net.ReadString()

    if Key == nil or Key == "" then return end

    if AnomalyState.Unlocked[Key] == true then
        return
    end

    if Title ~= nil and Title ~= "" then
        AnomalyState.KnownTitles[Key] = Title
    else
        Title = FindAnomalyTitle(Key)
    end

    AnomalyState.Unlocked[Key] = true
    SaveStudiedAnomalies()
    SendStudiedAnomaliesToServer()

    surface.PlaySound("ambient/energy/zap1.wav")
    surface.PlaySound("buttons/bell1.wav")

    chat.AddText(Color(100, 200, 255), "[GMM] ", Color(255, 230, 90), "NEW ANOMALY DETECTED: ", Color(255, 255, 255), Title)
end)

local GetFastSubject = function()
    local Key = AnomalyState.FastKey
    if Key == "" then return "---" end
    if not IsAnomalyUnlocked(Key) then
        return "??? [НЕ ИЗУЧЕНО]"
    end
    local Title = AnomalyState.FastTitle
    if Title == "" then Title = FindAnomalyTitle(Key) end
    return Title .. " (" .. Key .. ")"
end

local GetLastSubject = function()
    local Key = AnomalyState.LastKey
    if Key == "" then return "---" end
    if not IsAnomalyUnlocked(Key) then
        return "??? [НЕ ИЗУЧЕНО]"
    end
    local Title = AnomalyState.LastTitle
    if Title == "" then Title = FindAnomalyTitle(Key) end
    return Title .. " (" .. Key .. ")"
end

local GetLastSourceText = function()
    local Text = AnomalySourceNames[AnomalyState.LastSource] or AnomalyState.LastSource
    if AnomalyState.LastSource == "Manual" and AnomalyState.LastWho ~= "" then
        Text = Text .. ": " .. AnomalyState.LastWho
    end
    if not AnomalyState.LastOk then Text = Text .. " / ERROR!" end
    return Text
end

local GetAnomalyStatusKey = function(Card, Now)
    if not IsAnomaliesUnlocked() then return "Locked" end
    local Silence = Now - math.max(AnomalyState.LastReply, Card and Card.__CreatedAt or 0)
    if Silence > 3.5 then return "NoReply" end
    return AnomalyState.Status
end

local GetAnomalyLayoutKey = function()
    if not IsAnomaliesUnlocked() then return "Locked" end
    local Show = "N"
    if AnomalyListStatuses[AnomalyState.Status] then Show = "L" end
    return Show .. #AnomalyState.List
end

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
        local Key    = net.ReadString()
        local Title  = net.ReadString()
        local Weight = net.ReadUInt(16)
        List[i] = {Key = Key, Title = Title, Weight = Weight}
        AnomalyState.KnownTitles[Key] = Title
    end
    AnomalyState.List         = List
    AnomalyState.ListReceived = true
end)

net.Receive("gmm_AnomalyFireResult", function()
    local Key   = net.ReadString()
    local Ok    = net.ReadBool()
    local Text  = net.ReadString()
    local Title = FindAnomalyTitle(Key)
    if Key == "" then
        Title = "RANDOM"
    elseif not IsAnomalyUnlocked(Key) then
        Title = "???"
    end

    AnomalyState.ResultOk = Ok
    AnomalyState.ResultAt = RealTime()
    if Ok then
        AnomalyState.ResultText = Title .. ": Successfully launched!"
        return
    end
    AnomalyState.ResultText = "ERROR! " .. Title .. ": " .. Text
    print("[GMM] ANOMALY FIRE ERROR! KEY: " .. Key .. ", TEXT: " .. Text)
end)

-- ----------------------------------------------------------------------
-- Верхняя карточка статуса аномалий
-- ----------------------------------------------------------------------

local CreateAnomalyCard = function(Panel, Rebuild)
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
        local Fast        = self.__StatusKey == "Fast"

        DrawGlassBack(w, h)

        local TitleY = PadY + TitleH / 2
        DrawTitleText(":ANOMALIES:", "gmm_UI_Title", Pad, TitleY)
        if Info.Warn then
            DrawBadge(Info.Tag, "gmm_UI_Small", w - Pad, TitleY, ColorBadgeWarnFill, ColorBadgeWarnBorder)
        else
            DrawBadge(Info.Tag, "gmm_UI_Small", w - Pad, TitleY, ColorBadgeFill, ColorBadgeBorder)
        end

        if Info.Timer then
            local Left = math.max(AnomalyState.EndsAt - CurrentTime, 0)
            local TimeColor = ColorTitle
            local BarColor  = ColorBarGreen
            if Info.Warn then
                TimeColor = ColorWarn
                BarColor  = ColorBarOrange
            end

            draw.SimpleText(string.format("%.2f", Left) .. " sec.", "gmm_UI_Big", Pad, 50, TimeColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

            local Total    = AnomalyState.Total
            local Fraction = 0
            if Fast then Total = AnomalyState.FastTotal end
            if Total > 0 then
                Fraction = math.Clamp(Left / Total, 0, 1)
                if not Fast then Fraction = 1 - Fraction end
                DrawProgress(Pad, 68, w - Pad * 2, 10, Fraction, BarColor, 255)
            else
                DrawProgress(Pad, 68, w - Pad * 2, 10, 1, BarColor, 150 + 105 * math.abs(math.sin(CurrentTime * 6)))
            end
        else
            draw.SimpleText(Info.Text, "gmm_UI_Text", Pad, 56, ColorText, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end

        if Fast then
            surface.SetFont("gmm_UI_Text")
            local SubW = surface.GetTextSize("Аномалия: ")
            draw.SimpleText("Аномалия: "      , "gmm_UI_Text", Pad       , 92, ColorDim , TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            draw.SimpleText(GetFastSubject() , "gmm_UI_Name", Pad + SubW, 92, ColorWarn, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        elseif Info.Timer then
            draw.SimpleText(Info.Text, "gmm_UI_Text", Pad, 92, ColorDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end

        local HasLast = IsAnomaliesUnlocked() and AnomalyState.LastClock > 0 and self.__StatusKey ~= "NoReply"
        if HasLast then
            surface.SetFont("gmm_UI_Text")
            local LastW = surface.GetTextSize("Последняя: ")

            local IsStudied = IsAnomalyUnlocked(AnomalyState.LastKey)
            local SubColor  = ColorTitle
            if not IsStudied then
                SubColor = ColorDim
            elseif not AnomalyState.LastOk then
                SubColor = ColorWarn
            end

            local Ago = math.max(CurrentTime - AnomalyState.LastAt, 0)
            local ClockText = os.date("%H:%M:%S", AnomalyState.LastClock) .. " (" .. FormatAgo(Ago) .. ") / " .. GetLastSourceText()

            draw.SimpleText("Последняя: "      , "gmm_UI_Text" , Pad        , 120, ColorDim , TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            draw.SimpleText(GetLastSubject()   , "gmm_UI_Name" , Pad + LastW, 120, SubColor , TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            draw.SimpleText(ClockText          , "gmm_UI_Small", Pad        , 140, ColorDim , TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        elseif AnomalyState.ResultText ~= "" and self.__StatusKey ~= "Locked" then
            local ResultColor = AnomalyState.ResultOk and ColorDim or ColorWarn
            draw.SimpleText(AnomalyState.ResultText, "gmm_UI_Small", Pad, 130, ResultColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
    end

    Panel:AddItem(Card)
    return Card
end

local CreateAnomalyRow = function(Panel, Entry, Index, TotalWeight, CanFire)
    local Row = vgui.Create("DButton")
    Row:SetText("")
    Row:SetTall(52)

    local Percent = 0
    if TotalWeight > 0 then Percent = Entry.Weight / TotalWeight * 100 end
    local StudiedTag = Entry.Key .. " / W: " .. Entry.Weight .. " / " .. string.format("%.0f", Percent) .. "%"
    local LockedTag  = "??? / ANONYMOUS ANOMALY"

    Row.Paint = function(self, w, h)
        local IsStudied = AnomalyState.Unlocked[Entry.Key] == true
        local Allowed   = CanFire and IsStudied
        local Hot       = Allowed and self:IsHovered()

        DrawCardBack(w, h, Hot)

        local TitleText = Entry.Title
        local TagText   = StudiedTag
        local TitleCol  = ColorTitle
        local TagCol    = ColorDim

        if not IsStudied then
            TitleText = GMM.ConVars.GetGlitchText(Entry.Key .. "_lock", 14) .. " [ANONYMOUS]"
            TagText   = LockedTag
            TitleCol  = ColorDim
            TagCol    = ColorWarn
        end

        draw.SimpleText(TitleText, "gmm_UI_Name" , Pad, 17, TitleCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText(TagText  , "gmm_UI_Small", Pad, 36, TagCol  , TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

        local State = "Normal"
        if not Allowed then
            State = "Disabled"
        elseif self:IsDown() then
            State = "Down"
        elseif Hot then
            State = "Hover"
        end

        local Style   = ButtonStyles[State]
        local ButtonW = 104
        local ButtonH = 26
        local ButtonX = w - Pad - ButtonW
        local ButtonY = math.floor((h - 2 - ButtonH) / 2)

        local Label = "RUN"
        if not CanFire then
            Label = "ONLY ADMIN"
        elseif not IsStudied then
            Label = "LOCKED"
        end

        DrawGlossBox(ButtonX, ButtonY, ButtonW, ButtonH, Style, CornerRadius)
        draw.SimpleText(Label, "gmm_UI_Text", ButtonX + ButtonW / 2, ButtonY + ButtonH / 2, Style.Text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    Row.DoClick = function(self)
        local IsStudied = AnomalyState.Unlocked[Entry.Key] == true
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

FillAnomalyPanel = function(Panel)
    Panel:ClearControls()
    CreateAnomalyCard(Panel, FillAnomalyPanel)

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
    RandomButton:SetTall(28)
    RandomButton.Paint = function(self, w, h)
        local UnlockedCount = 0
        for i = 1, #List do
            if AnomalyState.Unlocked[List[i].Key] then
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

        local Style = ButtonStyles[State]
        DrawGlossBox(0, 0, w, h, Style, CornerRadius)
        local Label = "RUN RANDOM (" .. UnlockedCount .. "/" .. #List .. ")"
        draw.SimpleText(Label, "gmm_UI_Text", w / 2, h / 2, Style.Text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    RandomButton.DoClick = function(self)
        if not CanFire then return end

        local UnlockedKeys = {}
        for i = 1, #List do
            if AnomalyState.Unlocked[List[i].Key] then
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

-- ----------------------------------------------------------------------
-- Вкладка Достижений (Achievements UI Subsystem - Dynamic & Live)
-- ----------------------------------------------------------------------

local CreateAchievementHeader = function(Panel, InitialUnlocked, TotalCount)
    local Header = vgui.Create("DPanel")
    Header:SetPaintBackground(false)
    Header:SetTall(86)

    Header.__UnlockedCount = InitialUnlocked
    Header.__TotalCount    = TotalCount
    Header.__NextCheck     = 0

    Header.Think = function(self)
        local Now = RealTime()
        if Now < self.__NextCheck then return end
        self.__NextCheck = Now + 0.3

        local Ply = LocalPlayer()
        if not IsValid(Ply) then return end

        if GMM.Achievements == nil or GMM.Achievements.GetAll == nil then return end

        local List, Order = GMM.Achievements.GetAll()
        local Count = 0
        for i = 1, #Order do
            if GMM.Achievements.Has(Ply, Order[i]) then
                Count = Count + 1
            end
        end

        self.__UnlockedCount = Count
        self.__TotalCount    = #Order
    end

    Header.Paint = function(self, w, h)
        DrawGlassBack(w, h)
        local TitleY = PadY + TitleH / 2
        DrawTitleText(":ACHIEVEMENTS:", "gmm_UI_Title", Pad, TitleY)

        local Unlocked   = self.__UnlockedCount
        local Total      = self.__TotalCount
        local CountBadge = tostring(Unlocked) .. " / " .. tostring(Total)
        DrawBadge(CountBadge, "gmm_UI_Small", w - Pad, TitleY, ColorBadgeGoldFill, ColorBadgeGoldBorder)

        local Fraction = 0
        if Total > 0 then
            Fraction = math.Clamp(Unlocked / Total, 0, 1)
        end

        local PercentText = string.format("%.0f%% COMPLETED", Fraction * 100)
        draw.SimpleText(PercentText, "gmm_UI_Text", Pad, 42, ColorDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

        DrawProgress(Pad, 56, w - Pad * 2, 14, Fraction, ColorBarGreen, 255)
    end

    Panel:AddItem(Header)
    return Header
end

local CreateAchievementRow = function(Panel, Item, InitialUnlocked, Index)
    local Row = vgui.Create("DPanel")
    Row:SetPaintBackground(false)
    Row:SetTall(68)

    local IconMaterial = Material(Item.Icon or "gui/info")
    local IconSize     = 48

    Row.__ItemID       = Item.ID
    Row.__Item         = Item
    Row.__IsUnlocked   = InitialUnlocked
    Row.__IconMaterial = IconMaterial
    Row.__DescLines    = {}
    Row.__WrapWidth    = -1
    Row.__NextCheck    = 0

    Row.PerformLayout = function(self, w, h)
        if w < 60 then return end
        local ContentX    = Pad + IconSize + 12
        local RightBadgeW = 105
        local InnerW      = math.max(w - ContentX - RightBadgeW - Pad, 60)

        if self.__WrapWidth ~= InnerW then
            self.__WrapWidth = InnerW
            local Text = self.__Item.Description
            if not self.__IsUnlocked then
                Text = self.__Item.Hint or "Секретное условие."
            end
            self.__DescLines = WrapLines(Text, "gmm_UI_Text", InnerW)
        end

        local ContentH = PadY + TitleH + #self.__DescLines * LineH + PadY
        local Needed   = math.max(IconSize + PadY * 2, ContentH)
        if self:GetTall() ~= Needed then
            self:SetTall(Needed)
        end
    end

    Row.Think = function(self)
        local Now = RealTime()
        if Now < self.__NextCheck then return end
        self.__NextCheck = Now + 0.3

        local Ply = LocalPlayer()
        if not IsValid(Ply) then return end

        if GMM.Achievements == nil or GMM.Achievements.Has == nil then return end

        local Unlocked = GMM.Achievements.Has(Ply, self.__ItemID)
        if Unlocked ~= self.__IsUnlocked then
            self.__IsUnlocked = Unlocked
            self.__WrapWidth  = -1
            self:InvalidateLayout(true)
        end
    end

    Row.Paint = function(self, w, h)
        local Hot = self:IsHovered()
        DrawCardBack(w, h, Hot)

        local IconX = Pad
        local IconY = PadY

        -- Отрисовка иконки
        if self.__IsUnlocked then
            surface.SetDrawColor(255, 255, 255, 255)
            surface.SetMaterial(self.__IconMaterial)
            surface.DrawTexturedRect(IconX, IconY, IconSize, IconSize)

            surface.SetDrawColor(ColorCardBorder)
            surface.DrawOutlinedRect(IconX, IconY, IconSize, IconSize)
        else
            -- Чёрный квадрат со знаком вопроса
            draw.RoundedBox(2, IconX, IconY, IconSize, IconSize, Color(16, 16, 18, 255))
            surface.SetDrawColor(ColorCardBorder)
            surface.DrawOutlinedRect(IconX, IconY, IconSize, IconSize)

            draw.SimpleText("?", "gmm_UI_Big", IconX + IconSize / 2, IconY + IconSize / 2, Color(180, 180, 180, 255), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end

        -- Текстовые данные
        local ContentX  = IconX + IconSize + 12
        local TitleText = self.__Item.Title
        local TitleCol  = ColorTitle
        local DescCol   = ColorText

        if not self.__IsUnlocked then
            TitleText = "??? [LOCKED]"
            TitleCol  = ColorDim
            DescCol   = ColorWarn
        end

        draw.SimpleText(TitleText, "gmm_UI_Name", ContentX, PadY + 11, TitleCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

        -- Отрисовка перенесённых строк подсказки / описания
        local Lines      = self.__DescLines
        local DescStartY = PadY + TitleH + 2
        for i = 1, #Lines do
            draw.SimpleText(Lines[i], "gmm_UI_Text", ContentX, DescStartY + (i - 1) * LineH + LineH / 2, DescCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end

        -- Бейдж статуса справа (центрирован по высоте ячейки)
        if self.__IsUnlocked then
            DrawBadge("UNLOCKED", "gmm_UI_Small", w - Pad, h / 2, ColorBadgeFill, ColorBadgeBorder)
        else
            DrawBadge("LOCKED", "gmm_UI_Small", w - Pad, h / 2, Color(140, 140, 140, 255), Color(90, 90, 90, 255))
        end
    end

    Panel:AddItem(Row)
    return Row
end

local function FillAchievementsPanel(Panel)
    Panel:ClearControls()

    if GMM.Achievements == nil or GMM.Achievements.GetAll == nil then
        CreateHeader(Panel, ":ACHIEVEMENTS:", 0, "ACHIEVEMENTS SYSTEM NOT LOADED!", true)
        return
    end

    local List, Order   = GMM.Achievements.GetAll()
    local TotalCount    = #Order
    local UnlockedCount = 0

    local Ply = LocalPlayer()
    for i = 1, TotalCount do
        local ID = Order[i]
        if GMM.Achievements.Has(Ply, ID) then
            UnlockedCount = UnlockedCount + 1
        end
    end

    CreateAchievementHeader(Panel, UnlockedCount, TotalCount)

    -- Отрисовываем достижения в порядке их регистрации
    for i = 1, TotalCount do
        local ID   = Order[i]
        local Item = List[ID]
        if Item ~= nil then
            local IsUnlocked = GMM.Achievements.Has(Ply, ID)
            CreateAchievementRow(Panel, Item, IsUnlocked, i)
        end
    end
end

-- ----------------------------------------------------------------------
-- Кастомный рендер пунктов GMM в меню Utilities
-- ----------------------------------------------------------------------

local ToolItemSpecs = {
    ["01_CORE"] = {
        Title     = ":: CORE ::",
        Badge     = "KERNEL",
        BadgeFill = Color(0, 0, 255, 255),
        BadgeBord = ColorBadgeBorder,
        Draw      = function(Panel, w, h, Spec)
            local Pulse     = math.abs(math.sin(RealTime() * 3))
            local TextColor = ColorTitle
            if Panel:IsHovered() then
                TextColor = Color(20 + math.floor(Pulse * 40), 90, 180, 255)
            end
            local YOffset = 0
            if Panel:IsDown() then YOffset = 1 end
            draw.SimpleText(Spec.Title, "gmm_UI_Name", 8, math.floor(h / 2) + YOffset, TextColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            DrawBadge(Spec.Badge, "gmm_UI_Small", w - 8, math.floor(h / 2) + YOffset, Spec.BadgeFill, Spec.BadgeBord)
        end
    },
    ["02_ANOMALIES"] = {
        Title     = "! ANOMALIES",
        Badge     = "WARN",
        BadgeFill = ColorBadgeWarnFill,
        BadgeBord = ColorBadgeWarnBorder,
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
            DrawBadge(Spec.Badge, "gmm_UI_Small", w - 8, math.floor(h / 2) + YOffset, Spec.BadgeFill, Spec.BadgeBord)
        end
    },
    ["03_CONVAR_SERVER"] = {
        Title     = ".config Server",
        Badge     = "SV",
        BadgeFill = Color(3, 169, 244, 255),
        BadgeBord = Color(35, 75 , 120, 255),
        Draw      = function(Panel, w, h, Spec)
            local YOffset = 0
            if Panel:IsDown() then YOffset = 1 end
            draw.SimpleText(Spec.Title, "gmm_UI_Text", 8, math.floor(h / 2) + YOffset, ColorText, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            DrawBadge(Spec.Badge, "gmm_UI_Small", w - 8, math.floor(h / 2) + YOffset, Spec.BadgeFill, Spec.BadgeBord)
        end
    },
    ["04_CONVAR_CLIENT"] = {
        Title     = ".config Client",
        Badge     = "CL",
        BadgeFill = Color(222, 169, 9, 255),
        BadgeBord = Color(40, 95 , 70 , 255),
        Draw      = function(Panel, w, h, Spec)
            local YOffset = 0
            if Panel:IsDown() then YOffset = 1 end
            draw.SimpleText(Spec.Title, "gmm_UI_Text", 8, math.floor(h / 2) + YOffset, ColorText, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            DrawBadge(Spec.Badge, "gmm_UI_Small", w - 8, math.floor(h / 2) + YOffset, Spec.BadgeFill, Spec.BadgeBord)
        end
    },
    ["05_ACHIEVEMENTS"] = {
        Title     = "? ACHIEV.",
        Badge     = "LIST",
        BadgeFill = Color(128, 128, 128, 255),
        BadgeBord = ColorBadgeGoldBorder,
        Draw      = function(Panel, w, h, Spec)
            local YOffset = 0
            if Panel:IsDown() then YOffset = 1 end
            draw.SimpleText(Spec.Title, "gmm_UI_Name", 8, math.floor(h / 2) + YOffset, ColorTitle, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            DrawBadge(Spec.Badge, "gmm_UI_Small", w - 8, math.floor(h / 2) + YOffset, Spec.BadgeFill, Spec.BadgeBord)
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
    Panel:SetTall(24)

    local OldPaintOver = Panel.PaintOver
    Panel.PaintOver = function(self, w, h)
        if OldPaintOver ~= nil then
            OldPaintOver(self, w, h)
        end
        Spec.Draw(self, w, h, Spec)
    end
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

hook.Add("SpawnMenuCreated", "gmm_MenuOverlay_Created", function()
    timer.Simple(0, ScanAllToolMenus)
end)

hook.Add("PostReloadToolsMenu", "gmm_MenuOverlay_Reload", function()
    timer.Simple(0, ScanAllToolMenus)
end)

hook.Add("OnSpawnMenuOpen", "gmm_MenuOverlay_Open", function()
    timer.Simple(0, ScanAllToolMenus)
end)

timer.Create("gmm_MenuOverlay_Scanner", 1, 0, function()
    if IsValid(g_SpawnMenu) and g_SpawnMenu:IsVisible() then
        ScanAllToolMenus()
    end
end)

-- ----------------------------------------------------------------------
-- Регистрация пунктов меню
-- ----------------------------------------------------------------------

hook.Add("PopulateToolMenu", "gmm_PopulateTools", function()
    if not GMM.DoSettingsUnlock() then return end

    spawnmenu.AddToolMenuOption("Utilities", "GMM", "gmm_Menu_Main", "01_CORE", "", "", function(Panel)
        if GMM_C.CoreTab == nil then
            Panel:Help("CORE TAB FAILED TO LOAD!")
            return
        end
        GMM_C.CoreTab.Build(Panel)
    end)

    if IsAnomaliesUnlocked() then
        spawnmenu.AddToolMenuOption("Utilities", "GMM", "gmm_Menu_Anomalies", "02_ANOMALIES", "", "", function(Panel)
            FillAnomalyPanel(Panel)
        end)
    end
    
    spawnmenu.AddToolMenuOption("Utilities", "GMM", "gmm_Menu_ServerConVars", "03_CONVAR_SERVER", "", "", function(Panel)
        FillConVarPanel(Panel, true)
    end)

    spawnmenu.AddToolMenuOption("Utilities", "GMM", "gmm_Menu_ClientConVars", "04_CONVAR_CLIENT", "", "", function(Panel)
        FillConVarPanel(Panel, false)
    end)
    
    spawnmenu.AddToolMenuOption("Utilities", "GMM", "gmm_Menu_Achievements", "05_ACHIEVEMENTS", "", "", function(Panel)
        FillAchievementsPanel(Panel)
    end)

    timer.Simple(0, function()
        ScanAllToolMenus()
    end)
end)