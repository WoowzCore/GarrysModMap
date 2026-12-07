-- ======================================================================
-- GMM UTILITIES CONVARS TAB
-- ======================================================================

GMM_C = GMM_C or {}
GMM_C.ConVarsTab = GMM_C.ConVarsTab or {}

local UI = GMM_C.UI
local ConVarNamePrefix = "gmm_convar_"
local ServerConVarPending = {}

local function ConVarDecimals(Def)
    if Def.Type == "Int" then return 0 end
    if Def.Max - Def.Min <= 1 then return 3 end
    return 2
end

local function FormatFlags(Def, Text)
    local Mask  = tonumber(Text) or 0
    local Names = {}
    for i = 1, #Def.Flags do
        local Flag = Def.Flags[i]
        if bit.band(Mask, Flag.Value) ~= 0 then table.insert(Names, Flag.Name) end
    end
    if #Names == 0 then return Text .. " (ничего)" end
    return Text .. " (" .. table.concat(Names, ", ") .. ")"
end

local function FormatValue(Def, Text)
    if Def.Type == "Bool" then
        if (tonumber(Text) or 0) ~= 0 then return "TRUE" end
        return "FALSE"
    end
    if Def.Type == "Enum" then return Text .. " (" .. GMM.ConVars.GetDisplayText(Def, Text) .. ")" end
    if Def.Flags ~= nil then return FormatFlags(Def, Text) end
    if Text == "" then return "(nil)" end
    return Text
end

local function ApplyConVar(Def, Value, ForceInstant)
    if not Def.Server then
        RunConsoleCommand(Def.Name, tostring(Value))
        return
    end
    ServerConVarPending[Def.Name] = tostring(Value)
    local TimerName = "gmm_convar_apply_" .. Def.Name
    local SendServerValue = function()
        local PendingValue = ServerConVarPending[Def.Name]
        if PendingValue ~= nil then
            net.Start("gmm_SetServerConVar")
            net.WriteString(Def.Name)
            net.WriteString(PendingValue)
            net.SendToServer()
            ServerConVarPending[Def.Name] = nil
        end
    end
    if ForceInstant then
        timer.Remove(TimerName)
        SendServerValue()
        return
    end
    if not timer.Exists(TimerName) then
        SendServerValue()
        timer.Create(TimerName, 0.08, 1, function()
            if ServerConVarPending[Def.Name] ~= nil then
                SendServerValue()
            end
        end)
    end
end

local function SetRowText(Row, Text, ForceInstant)
    if Row.__ReadOnly then return end
    if Text == Row.__Text and not ForceInstant then return end
    Row.__Text     = Text
    Row.__ResyncAt = RealTime() + 1.2
    ApplyConVar(Row.__Def, Text, ForceInstant)
end

local function ApplyRowText(Row, Text)
    Row.__Text = Text
    local Control = Row.__Control
    if Control ~= nil and Control.__ApplyText ~= nil then Control:__ApplyText(Text) end
end

local function BuildBoolControl(Row)
    local Control = vgui.Create("DButton", Row)
    Control:SetText("")
    Control:SetTextColor(Color(0, 0, 0, 0))
    Row.__ControlHeight = 22
    Control.Paint = function(self, w, h)
        local IsOn = (tonumber(Row.__Text) or 0) ~= 0
        local Style = UI.ButtonStyles.Normal
        if self:IsHovered() then Style = UI.ButtonStyles.Hover end
        local BoxY = math.floor((h - 14) / 2)
        UI.DrawGlossBox(0, BoxY, 14, 14, Style, 2)
        if IsOn and not Row.__Locked then UI.DrawCheckMark(0, BoxY, UI.ColorCheck) end
        local Label      = "FALSE"
        local LabelColor = UI.ColorText
        if IsOn then Label = "TRUE" end
        if Row.__Locked then
            Label      = GMM.ConVars.GetGlitchText(Row.__Def.Name .. "_bool", 5)
            LabelColor = Row.__GlitchColor
        end
        draw.SimpleText(Label, "gmm_UI_Value", 24, h / 2, LabelColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end
    Control.DoClick = function()
        if (tonumber(Row.__Text) or 0) ~= 0 then
            SetRowText(Row, "0", true)
        else
            SetRowText(Row, "1", true)
        end
    end
    return Control
end

local function StyleEntry(Entry, Row)
    Entry:SetFont("gmm_UI_Value")
    Entry:SetUpdateOnType(false)
    Entry:SetEnabled(not Row.__ReadOnly)
    Entry.Paint = function(self, w, h)
        local Border = UI.ColorEntryBorder
        if self:HasFocus() then
            Border = UI.ColorEntryFocus
        elseif self:IsHovered() then
            Border = UI.ColorEntryHot
        end
        local Fill = UI.ColorEntryFill
        if Row.__ReadOnly then Fill = UI.ColorEntryReadOnly end
        draw.RoundedBox(2, 0, 0, w, h, Border)
        draw.RoundedBox(1, 1, 1, w - 2, h - 2, Fill)
        if Row.__Locked then
            draw.SimpleText(GMM.ConVars.GetGlitchText(Row.__Def.Name .. "_entry", 6), "gmm_UI_Value", 4, h / 2, Row.__GlitchColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            return
        end
        self:DrawTextEntryText(UI.ColorText, UI.ColorEntryFocus, UI.ColorText)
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

local function BuildSliderControl(Row)
    local Def      = Row.__Def
    local Decimals = ConVarDecimals(Def)
    local Range    = Def.Max - Def.Min
    local Control  = vgui.Create("DPanel", Row)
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
        SetRowText(Row, Text, true)
        self:SetValue(Text)
    end
    Control.PerformLayout = function(self, w, h)
        Entry:SetPos(w - UI.ValueW, 0)
        Entry:SetSize(UI.ValueW, h)
    end
    Control.__ApplyText = function(self, Text)
        if Entry:HasFocus() then return end
        Entry:SetValue(Text)
    end
    Control.__SetFromX = function(self, X, ForceInstant)
        local Span = self:GetWide() - UI.ValueW - 6 - 12
        if Span < 1 then return end
        local Fraction = math.Clamp((X - 6) / Span, 0, 1)
        local Value    = math.Round(Def.Min + Range * Fraction, Decimals)
        local Text     = tostring(Value)
        SetRowText(Row, Text, ForceInstant)
        Entry:SetValue(Text)
    end
    Control.Paint = function(self, w, h)
        local TrackW   = w - UI.ValueW - 6
        local Span     = TrackW - 12
        local Number   = tonumber(Row.__Text) or Def.Min
        local Fraction = 0
        if Range > 0 and not Row.__Locked then Fraction = math.Clamp((Number - Def.Min) / Range, 0, 1) end
        local CenterY = math.floor(h / 2)
        local ThumbX  = math.floor(Span * Fraction)
        draw.RoundedBox(2, 0, CenterY - 3, TrackW, 6, UI.ColorGrooveBorder)
        draw.RoundedBox(1, 1, CenterY - 2, TrackW - 2, 4, UI.ColorGrooveBack)
        surface.SetDrawColor(UI.ColorGrooveFill)
        surface.DrawRect(1, CenterY - 2, ThumbX + 6, 4)
        local Style = UI.ButtonStyles.Normal
        if self.__Dragging then
            Style = UI.ButtonStyles.Down
        elseif self:IsHovered() then
            Style = UI.ButtonStyles.Hover
        end
        UI.DrawGlossBox(ThumbX, CenterY - 10, 12, 20, Style, 3)
    end
    Control.Think = function(self)
        if self.__Dragging then
            if not input.IsMouseDown(MOUSE_LEFT) then
                self.__Dragging = false
                self:MouseCapture(false)
                SetRowText(Row, Row.__Text, true)
                return
            end
            local X = self:ScreenToLocal(gui.MouseX(), 0)
            self:__SetFromX(X, false)
        end
    end
    Control.OnMousePressed = function(self, Code)
        if Code ~= MOUSE_LEFT then return end
        if Row.__ReadOnly or Row.__Locked then return end
        if Entry:HasFocus() then Entry:KillFocus() end
        self.__Dragging = true
        self:MouseCapture(true)
        local X = self:ScreenToLocal(gui.MouseX(), 0)
        self:__SetFromX(X, false)
    end
    Control.OnCursorMoved = function(self, X, Y)
        if not self.__Dragging then return end
        self:__SetFromX(X, false)
    end
    Control.OnMouseReleased = function(self, Code)
        if Code == MOUSE_LEFT and self.__Dragging then
            self.__Dragging = false
            self:MouseCapture(false)
            SetRowText(Row, Row.__Text, true)
        end
    end
    return Control
end

local function BuildStringControl(Row)
    local Control = vgui.Create("DTextEntry", Row)
    StyleEntry(Control, Row)
    Row.__ControlHeight = 26
    Control.__Commit = function(self)
        SetRowText(Row, self:GetValue(), true)
    end
    Control.__ApplyText = function(self, Text)
        if self:HasFocus() then return end
        self:SetValue(Text)
    end
    return Control
end

local function BuildEnumControl(Row)
    local Def = Row.__Def
    local Control = vgui.Create("DPanel", Row)
    Control:SetPaintBackground(false)
    Control.__Buttons   = {}
    Row.__ControlHeight = #Def.Options * UI.EnumLineH
    for i = 1, #Def.Options do
        local Option = Def.Options[i]
        local Button = vgui.Create("DButton", Control)
        Button:SetText("")
        Button:SetTextColor(Color(0, 0, 0, 0))
        Button:SetPos(0, (i - 1) * UI.EnumLineH)
        Button:SetTall(UI.EnumLineH - 2)
        Button.Paint = function(self, w, h)
            local CanOption = GMM.ConVars.CanUseOption(Def, Option)
            local Selected  = CanOption and (tonumber(Row.__Text) == Option.Value)
            local Hot       = CanOption and self:IsHovered()
            if Selected then
                UI.DrawItemBox(0, 0, w, h, UI.ItemStyles.Selected)
            elseif Hot then
                UI.DrawItemBox(0, 0, w, h, UI.ItemStyles.Hover)
            end
            UI.DrawCheckBox(8, math.floor(h / 2) - 7, Selected, Hot)
            local OptName  = Option.Name
            local OptValue = tostring(Option.Value)
            local OptColor = UI.ColorText
            if not CanOption then
                OptName  = GMM.ConVars.GetGlitchText(Def.Name .. "_opt_" .. i, 10)
                OptValue = GMM.ConVars.GetGlitchText(Def.Name .. "_val_" .. i, 2)
                OptColor = GMM.ConVars.GetOptionGlitchColor(Def, Option)
            end
            draw.SimpleText(OptName , "gmm_UI_Value", 32   , h / 2, OptColor  , TEXT_ALIGN_LEFT , TEXT_ALIGN_CENTER)
            draw.SimpleText(OptValue, "gmm_UI_Small", w - 8, h / 2, UI.ColorDim, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        end
        Button.DoClick = function()
            if not GMM.ConVars.CanUseOption(Def, Option) then
                surface.PlaySound("buttons/button10.wav")
                return
            end
            SetRowText(Row, tostring(Option.Value), true)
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

local function BuildFlagsControl(Row)
    local Def = Row.__Def
    local Control = vgui.Create("DPanel", Row)
    Control:SetPaintBackground(false)
    Control.__Buttons   = {}
    Row.__ControlHeight = #Def.Flags * UI.EnumLineH
    for i = 1, #Def.Flags do
        local Flag = Def.Flags[i]
        local Button = vgui.Create("DButton", Control)
        Button:SetText("")
        Button:SetTextColor(Color(0, 0, 0, 0))
        Button:SetPos(0, (i - 1) * UI.EnumLineH)
        Button:SetTall(UI.EnumLineH - 2)
        Button.Paint = function(self, w, h)
            local Selected = (not Row.__Locked) and (bit.band(tonumber(Row.__Text) or 0, Flag.Value) ~= 0)
            local Hot      = (not Row.__Locked) and self:IsHovered()
            if Selected then
                UI.DrawItemBox(0, 0, w, h, UI.ItemStyles.Selected)
            elseif Hot then
                UI.DrawItemBox(0, 0, w, h, UI.ItemStyles.Hover)
            end
            UI.DrawCheckBox(8, math.floor(h / 2) - 7, Selected, Hot)
            local FlagName  = Flag.Name
            local FlagColor = UI.ColorText
            if Row.__Locked then
                FlagName  = GMM.ConVars.GetGlitchText(Def.Name .. "_flag_" .. i, 12)
                FlagColor = Row.__GlitchColor
            end
            draw.SimpleText(FlagName, "gmm_UI_Value", 32, h / 2, FlagColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
        Button.DoClick = function()
            local Mask = bit.bxor(tonumber(Row.__Text) or 0, Flag.Value)
            SetRowText(Row, tostring(Mask), true)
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

local function CreateRow(Panel, Def, Index, CanEdit)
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
        UI.StyleGlossButton(ResetButton, "Сбросить")
        ResetButton:SetEnabled(not Row.__Locked)
        ResetButton.DoClick = function()
            SetRowText(Row, Row.__DefaultText, true)
            ApplyRowText(Row, Row.__DefaultText)
        end
        Row.__ResetButton = ResetButton
    end

    Row.PerformLayout = function(self, w, h)
        if w < 60 then return end
        local InnerW = w - UI.Pad * 2
        if self.__WrapWidth ~= InnerW then
            self.__WrapWidth = InnerW
            self.__DescLines = UI.WrapLines(self.__Def.Description, "gmm_UI_Text", InnerW)
        end
        self.__DescY    = UI.PadY + UI.TitleH + UI.TagH + 2
        self.__ControlY = self.__DescY + #self.__DescLines * UI.LineH + UI.GapY
        self.__FooterY  = self.__ControlY + self.__ControlHeight + UI.GapY
        local Needed = self.__FooterY + UI.FooterH + UI.PadY + 2
        if self:GetTall() ~= Needed then self:SetTall(Needed) end
        self.__Control:SetPos(UI.Pad, self.__ControlY)
        self.__Control:SetSize(InnerW, self.__ControlHeight)
        if self.__ResetButton ~= nil then
            self.__ResetButton:SetPos(w - UI.Pad - UI.ResetW, self.__FooterY)
            self.__ResetButton:SetSize(UI.ResetW, UI.FooterH)
        end
    end

    Row.Think = function(self)
        if self.__Control ~= nil and self.__Control.__Dragging then return end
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
        if timer.Exists("gmm_convar_apply_" .. self.__Def.Name) then return end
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
        UI.DrawCardBack(w, h, Hot)
        local NameY        = UI.PadY + UI.TitleH / 2
        local ShortName    = self.__ShortName
        local Tag          = self.__Tag
        local DefaultShown = self.__DefaultShown
        local NameColor    = UI.ColorTitle
        if self.__Locked then
            ShortName    = GMM.ConVars.GetGlitchText(self.__ShortName, #self.__ShortName)
            Tag          = GMM.ConVars.GetGlitchText(self.__Tag, #self.__Tag)
            DefaultShown = GMM.ConVars.GetGlitchText(self.__DefaultShown, 8)
            NameColor    = self.__GlitchColor
        end
        draw.SimpleText(self.__PrefixText, "gmm_UI_Name", UI.Pad                 , NameY, UI.ColorPrefix, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText(ShortName        , "gmm_UI_Name", UI.Pad + self.__PrefixW, NameY, NameColor     , TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        local TagColor = UI.ColorDim
        if self.__ReadOnly then TagColor = self.__GlitchColor end
        draw.SimpleText(Tag, "gmm_UI_Small", UI.Pad, UI.PadY + UI.TitleH + UI.TagH / 2 - 2, TagColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        local Lines = self.__DescLines
        for i = 1, #Lines do
            local LineText  = Lines[i]
            local LineColor = UI.ColorText
            if self.__Locked then
                LineText  = GMM.ConVars.GetGlitchText(LineText)
                LineColor = self.__GlitchColor
            end
            draw.SimpleText(LineText, "gmm_UI_Text", UI.Pad, self.__DescY + (i - 1) * UI.LineH + UI.LineH / 2, LineColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
        local FooterColor = UI.ColorDim
        if self.__Locked then FooterColor = self.__GlitchColor end
        draw.SimpleText("По умолчанию: " .. DefaultShown, "gmm_UI_Small", UI.Pad, self.__FooterY + UI.FooterH / 2, FooterColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end

    Row.PaintOver = function(self, w, h)
        if not self.__ReadOnly then return end
        surface.SetDrawColor(UI.ColorDisabledVeil)
        surface.DrawRect(UI.Pad, self.__ControlY, w - UI.Pad * 2, self.__ControlHeight)
    end

    Panel:AddItem(Row)
    return Row
end

local function CreateHeader(Panel, Title, Count, Note, Warn)
    local Header = vgui.Create("DPanel")
    Header:SetPaintBackground(false)
    Header:SetTall(70)
    local NoteColor = UI.ColorText
    if Warn then NoteColor = UI.ColorWarn end
    Header.__Lines = {}
    Header.PerformLayout = function(self, w, h)
        if w < 60 then return end
        self.__Lines = UI.WrapLines(Note, "gmm_UI_Text", w - UI.Pad * 2)
        local Needed = UI.PadY + UI.TitleH + #self.__Lines * UI.LineH + UI.PadY + 2
        if self:GetTall() ~= Needed then self:SetTall(Needed) end
    end
    Header.Paint = function(self, w, h)
        UI.DrawGlassBack(w, h)
        local TitleY = UI.PadY + UI.TitleH / 2
        UI.DrawTitleText(Title, "gmm_UI_Title", UI.Pad, TitleY)
        UI.DrawBadge(tostring(Count), "gmm_UI_Small", w - UI.Pad, TitleY, UI.ColorBadgeFill, UI.ColorBadgeBorder)
        local Lines = self.__Lines
        for i = 1, #Lines do
            draw.SimpleText(Lines[i], "gmm_UI_Text", UI.Pad, UI.PadY + UI.TitleH + (i - 1) * UI.LineH + UI.LineH / 2, NoteColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
    end
    Panel:AddItem(Header)
    return Header
end

local function CreateResetAllButton(Panel, Rows)
    local Button = vgui.Create("DButton")
    Button:SetTall(28)
    UI.StyleGlossButton(Button, "Сбросить всё")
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
                SetRowText(Row, Row.__DefaultText, true)
                ApplyRowText(Row, Row.__DefaultText)
            end
        end
    end
    Button.Think = function(self)
        if self.__Label == nil then return end
        if RealTime() <= self.__ConfirmUntil then return end
        self.__Label = nil
    end
    Panel:AddItem(Button)
    return Button
end

function GMM_C.ConVarsTab.Build(Panel, Server)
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