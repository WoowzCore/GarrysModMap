-- ======================================================================
-- GMM UTILITIES ACHIEVEMENTS TAB
-- ======================================================================

GMM_C = GMM_C or {}
GMM_C.AchievementsTab = GMM_C.AchievementsTab or {}

local UI = GMM_C.UI

local function CreateAchievementHeader(Panel, InitialUnlocked, TotalCount)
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

        if Count ~= self.__UnlockedCount or #Order ~= self.__TotalCount then
            self.__UnlockedCount = Count
            self.__TotalCount    = #Order
            if IsValid(Panel) and not Panel.__Rebuilding then
                Panel.__Rebuilding = true
                timer.Simple(0, function()
                    if IsValid(Panel) then
                        GMM_C.AchievementsTab.Build(Panel)
                        Panel.__Rebuilding = false
                    end
                end)
            end
        end
    end

    Header.Paint = function(self, w, h)
        UI.DrawGlassBack(w, h)
        local TitleY = UI.PadY + UI.TitleH / 2
        UI.DrawTitleText(":ACHIEVEMENTS:", "gmm_UI_Title", UI.Pad, TitleY)
        local Unlocked   = self.__UnlockedCount
        local Total      = self.__TotalCount
        local CountBadge = tostring(Unlocked) .. " / " .. tostring(Total)
        UI.DrawBadge(CountBadge, "gmm_UI_Small", w - UI.Pad, TitleY, UI.ColorBadgeGoldFill, UI.ColorBadgeGoldBorder)
        local Fraction = 0
        if Total > 0 then
            Fraction = math.Clamp(Unlocked / Total, 0, 1)
        end
        local PercentText = string.format("%.0f%% COMPLETED", Fraction * 100)
        draw.SimpleText(PercentText, "gmm_UI_Text", UI.Pad, 42, UI.ColorDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        UI.DrawProgress(UI.Pad, 56, w - UI.Pad * 2, 14, Fraction, UI.ColorBarGreen, 255)
    end

    Panel:AddItem(Header)
    return Header
end

local function CreateAllAchievementsPanel(Panel)
    local CompletePanel = vgui.Create("DPanel")
    CompletePanel:SetPaintBackground(false)
    CompletePanel:SetTall(104)
    CompletePanel.__WrapWidth = -1
    CompletePanel.__Line1 = {}
    CompletePanel.__Line2 = {}
    CompletePanel.__Line3 = {}
    CompletePanel.__Line4 = {}

    CompletePanel.PerformLayout = function(self, w, h)
        if w < 60 then return end
        local InnerW = math.max(w - UI.Pad * 2, 60)
        if self.__WrapWidth ~= InnerW then
            self.__WrapWidth = InnerW
            self.__Line1 = UI.WrapLines(
                "Ты прошёл все достижения GMM, теперь то ты напишешь автору?",
                "gmm_UI_Name", InnerW
            )
            self.__Line2 = UI.WrapLines(
                "Discord: god_of_lithium_universe",
                "gmm_UI_Value", InnerW
            )
            self.__Line3 = UI.WrapLines(
                "Если ты докажешь что ты открыл всё честно, то я добавлю 1 твою идею в мод. Если она не кринж конечно",
                "gmm_UI_Text", InnerW
            )
            self.__Line4 = UI.WrapLines(
                "Если открыл достижения по туториалу (полностью) - не добавлю",
                "gmm_UI_Text", InnerW
            )
        end
        local Needed = UI.PadY
        Needed = Needed + #self.__Line1 * UI.TitleLineH + 4
        Needed = Needed + #self.__Line2 * UI.LineH + 10
        Needed = Needed + #self.__Line3 * UI.LineH + 6
        Needed = Needed + #self.__Line4 * UI.LineH + UI.PadY
        Needed = math.ceil(Needed)
        if self:GetTall() ~= Needed then
            self:SetTall(Needed)
        end
    end

    CompletePanel.Paint = function(self, w, h)
        local T = RealTime()
        local Pulse = 0.5 + 0.5 * math.sin(T * 2.1)
        local Pulse2 = 0.5 + 0.5 * math.sin(T * 1.35 + 1.7)
        local CardH = h - 2

        -- Тёплое пульсирующее свечение и переливающаяся золотая рамка.
        draw.RoundedBox(UI.CornerRadius, 1, 2, w - 2, CardH, UI.ColorShadow)
        local BorderR = math.floor(155 + 95 * Pulse)
        local BorderG = math.floor(105 + 85 * Pulse)
        local BorderB = math.floor(18 + 42 * Pulse)
        draw.RoundedBox(UI.CornerRadius, 0, 0, w, CardH, Color(BorderR, BorderG, BorderB, 255))
        draw.RoundedBox(UI.CornerRadius - 1, 1, 1, w - 2, CardH - 2, Color(255, 236, 170, 120))

        -- Дышащий золотой градиент основы.
        local TopG = math.floor(236 + 18 * Pulse2)
        local TopB = math.floor(178 + 38 * Pulse)
        local BotG = math.floor(196 + 32 * Pulse2)
        local BotB = math.floor(92 + 48 * Pulse)
        UI.DrawGloss(2, 2, w - 4, CardH - 4, UI.CornerRadius - 2,
            Color(255, TopG, TopB, 255), Color(248, BotG, BotB, 255))

        -- Бегущий блик, как по полированному золоту.
        local Sweep = (T * 0.34) % 1
        local CenterX = -110 + Sweep * (w + 220)
        local ShineHalf = math.max(w * 0.16, 70)
        local Steps = 18
        local StepW = (ShineHalf * 2) / Steps
        for i = 1, Steps do
            local X = CenterX - ShineHalf + (i - 1) * StepW
            local Dist = math.abs((X + StepW * 0.5) - CenterX) / ShineHalf
            local K = math.max(0, 1 - Dist)
            local Alpha = math.floor((K * K) * (52 + 28 * Pulse))
            if Alpha > 0 then
                local X0 = math.max(X, 4)
                local X1 = math.min(X + StepW + 0.5, w - 4)
                local DrawW = math.floor(X1 - X0)
                if DrawW > 0 then
                    surface.SetDrawColor(255, 250, 205, Alpha)
                    surface.DrawRect(math.floor(X0), 4, DrawW, math.max(CardH - 8, 0))
                end
            end
        end

        -- Тонкие золотые искры, плавно пробегающие по панели.
        for i = 1, 7 do
            local SeedX = (i * 0.137 + T * (0.025 + i * 0.003)) % 1
            local SeedY = 0.18 + ((i * 37) % 100) / 100 * 0.64
            local Twinkle = 0.5 + 0.5 * math.sin(T * (2.2 + i * 0.35) + i * 1.9)
            local SX = math.floor(10 + SeedX * math.max(w - 20, 1))
            local SY = math.floor(6 + SeedY * math.max(CardH - 12, 1))
            local SparkAlpha = math.floor(35 + 105 * Twinkle * Twinkle)
            surface.SetDrawColor(255, 244, 190, SparkAlpha)
            surface.DrawRect(SX, SY, 2, 2)
            if Twinkle > 0.72 then
                surface.SetDrawColor(255, 255, 225, math.floor(SparkAlpha * 0.55))
                surface.DrawRect(SX - 2, SY + 0.5, 6, 1)
                surface.DrawRect(SX + 0.5, SY - 2, 1, 6)
            end
        end

        local Y = UI.PadY
        for i = 1, #self.__Line1 do
            draw.SimpleText(self.__Line1[i], "gmm_UI_Name", UI.Pad + 1,
                Y + UI.TitleLineH / 2 + 1, Color(255, 245, 205, 180), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            draw.SimpleText(self.__Line1[i], "gmm_UI_Name", UI.Pad,
                Y + UI.TitleLineH / 2, UI.ColorTitle, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            Y = Y + UI.TitleLineH
        end
        Y = Y + 4
        local DiscordCol = Color(
            math.floor(132 + 58 * Pulse),
            math.floor(82 + 45 * Pulse),
            math.floor(4 + 18 * Pulse),
            255
        )
        for i = 1, #self.__Line2 do
            draw.SimpleText(self.__Line2[i], "gmm_UI_Value", UI.Pad + 1,
                Y + UI.LineH / 2 + 1, Color(255, 248, 215, 170), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            draw.SimpleText(self.__Line2[i], "gmm_UI_Value", UI.Pad,
                Y + UI.LineH / 2, DiscordCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            Y = Y + UI.LineH
        end
        Y = Y + 10
        for i = 1, #self.__Line3 do
            draw.SimpleText(self.__Line3[i], "gmm_UI_Text", UI.Pad,
                Y + UI.LineH / 2, UI.ColorText, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            Y = Y + UI.LineH
        end
        Y = Y + 6
        for i = 1, #self.__Line4 do
            draw.SimpleText(self.__Line4[i], "gmm_UI_Text", UI.Pad,
                Y + UI.LineH / 2, Color(150, 32, 18, 255), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            Y = Y + UI.LineH
        end
    end

    Panel:AddItem(CompletePanel)
    return CompletePanel
end

local function CreateAchievementRow(Panel, Item, InitialUnlocked, Index)
    local Row = vgui.Create("DPanel")
    Row:SetPaintBackground(false)
    Row:SetTall(68)
    local IconMaterial = Material(Item.Icon or "gui/info")
    local IconSize     = 48

    Row.__ItemID       = Item.ID
    Row.__Item         = Item
    Row.__IsUnlocked   = InitialUnlocked
    Row.__IconMaterial = IconMaterial
    Row.__TitleLines   = {}
    Row.__DescLines    = {}
    Row.__WrapWidth    = -1
    Row.__NextCheck    = 0

    Row.PerformLayout = function(self, w, h)
        if w < 60 then return end
        local ContentX    = UI.Pad + IconSize + 12
        local RightBadgeW = 105
        local InnerW      = math.max(w - ContentX - RightBadgeW - UI.Pad, 60)
        if self.__WrapWidth ~= InnerW then
            self.__WrapWidth = InnerW
            local TitleText = self.__Item.Title or ""
            if not self.__IsUnlocked then
                TitleText = "???"
            end
            self.__TitleLines = UI.WrapLines(TitleText, "gmm_UI_Name", InnerW)
            local DescText = self.__Item.Description or ""
            if not self.__IsUnlocked then
                DescText = self.__Item.Hint or "Секретное условие."
            end
            self.__DescLines = UI.WrapLines(DescText, "gmm_UI_Text", InnerW)
        end
        local TitleLinesCount = #self.__TitleLines
        if TitleLinesCount < 1 then TitleLinesCount = 1 end
        local TitleTotalH = TitleLinesCount * UI.TitleLineH
        local DescTotalH = #self.__DescLines * UI.LineH
        local ContentH   = UI.PadY + TitleTotalH + 4 + DescTotalH + UI.PadY
        local Needed     = math.max(IconSize + UI.PadY * 2, ContentH)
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
            if IsValid(Panel) and not Panel.__Rebuilding then
                Panel.__Rebuilding = true
                timer.Simple(0, function()
                    if IsValid(Panel) then
                        GMM_C.AchievementsTab.Build(Panel)
                        Panel.__Rebuilding = false
                    end
                end)
            end
        end
    end

    Row.Paint = function(self, w, h)
        local Hot = self:IsHovered()
        UI.DrawCardBack(w, h, Hot)
        local IconX = UI.Pad
        local IconY = UI.PadY

        if self.__IsUnlocked then
            surface.SetDrawColor(255, 255, 255, 255)
            surface.SetMaterial(self.__IconMaterial)
            surface.DrawTexturedRect(IconX, IconY, IconSize, IconSize)
            surface.SetDrawColor(UI.ColorCardBorder)
            surface.DrawOutlinedRect(IconX, IconY, IconSize, IconSize)
        else
            draw.RoundedBox(2, IconX, IconY, IconSize, IconSize, Color(16, 16, 18, 255))
            surface.SetDrawColor(UI.ColorCardBorder)
            surface.DrawOutlinedRect(IconX, IconY, IconSize, IconSize)
            draw.SimpleText("?", "gmm_UI_Big", IconX + IconSize / 2, IconY + IconSize / 2, Color(180, 180, 180, 255), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end

        local ContentX = IconX + IconSize + 12
        local TitleCol = UI.ColorTitle
        local DescCol  = UI.ColorText
        if not self.__IsUnlocked then
            TitleCol = UI.ColorDim
            DescCol  = UI.ColorWarn
        end

        local TitleLines = self.__TitleLines
        local TitleStartY = UI.PadY + 1
        if #TitleLines == 0 then
            local FallbackTitle = self.__IsUnlocked and (self.__Item.Title or "") or "???"
            draw.SimpleText(FallbackTitle, "gmm_UI_Name", ContentX, TitleStartY + UI.TitleLineH / 2, TitleCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        else
            for i = 1, #TitleLines do
                draw.SimpleText(TitleLines[i], "gmm_UI_Name", ContentX, TitleStartY + (i - 1) * UI.TitleLineH + UI.TitleLineH / 2, TitleCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            end
        end

        local TitleLinesCount = #TitleLines
        if TitleLinesCount < 1 then TitleLinesCount = 1 end
        local TitleTotalH = TitleLinesCount * UI.TitleLineH
        local DescStartY = TitleStartY + TitleTotalH + 4
        local Lines      = self.__DescLines
        for i = 1, #Lines do
            draw.SimpleText(Lines[i], "gmm_UI_Text", ContentX, DescStartY + (i - 1) * UI.LineH + UI.LineH / 2, DescCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end

        if self.__IsUnlocked then
            UI.DrawBadge("UNLOCKED", "gmm_UI_Small", w - UI.Pad, h / 2, UI.ColorBadgeFill, UI.ColorBadgeBorder)
        else
            UI.DrawBadge("LOCKED", "gmm_UI_Small", w - UI.Pad, h / 2, Color(140, 140, 140, 255), Color(90, 90, 90, 255))
        end
    end

    Panel:AddItem(Row)
    return Row
end

function GMM_C.AchievementsTab.Build(Panel)
    Panel:ClearControls()
    if GMM.Achievements == nil or GMM.Achievements.GetAll == nil then
        local Header = vgui.Create("DPanel")
        Header:SetPaintBackground(false)
        Header:SetTall(70)
        Header.Paint = function(self, w, h)
            UI.DrawGlassBack(w, h)
            UI.DrawTitleText(":ACHIEVEMENTS:", "gmm_UI_Title", UI.Pad, UI.PadY + UI.TitleH / 2)
            draw.SimpleText("ACHIEVEMENTS SYSTEM NOT LOADED!", "gmm_UI_Text", UI.Pad, 46, UI.ColorWarn, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
        Panel:AddItem(Header)
        return
    end

    local List, Order = GMM.Achievements.GetAll()
    local TotalCount  = #Order
    local Ply         = LocalPlayer()
    local UnlockedItems = {}
    local LockedItems   = {}

    for i = 1, TotalCount do
        local ID = Order[i]
        local Item = List[ID]
        if Item ~= nil then
            if GMM.Achievements.Has(Ply, ID) then
                table.insert(UnlockedItems, Item)
            else
                table.insert(LockedItems, Item)
            end
        end
    end

    local UnlockedCount = #UnlockedItems
    CreateAchievementHeader(Panel, UnlockedCount, TotalCount)
    if TotalCount > 0 and UnlockedCount >= TotalCount then
        CreateAllAchievementsPanel(Panel)
    end

    table.sort(UnlockedItems, function(A, B)
        local TitleA = A.Title or A.ID or ""
        local TitleB = B.Title or B.ID or ""
        return TitleA < TitleB
    end)

    table.sort(LockedItems, function(A, B)
        local TitleA = A.Title or A.ID or ""
        local TitleB = B.Title or B.ID or ""
        return TitleA < TitleB
    end)

    local RowIndex = 1
    for i = 1, #UnlockedItems do
        CreateAchievementRow(Panel, UnlockedItems[i], true, RowIndex)
        RowIndex = RowIndex + 1
    end
    for i = 1, #LockedItems do
        CreateAchievementRow(Panel, LockedItems[i], false, RowIndex)
        RowIndex = RowIndex + 1
    end
end