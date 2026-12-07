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

        if Count ~= self.__UnlockedCount then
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