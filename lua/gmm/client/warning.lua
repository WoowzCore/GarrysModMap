-- lua/gmm/client/notices.lua
-- STRICT PURE LUA 5.1 ONLY (NO GLUA C-SYNTAX, NO CONTINUE)

-- ======================================================================
-- БЛОК 1: УВЕДОМЛЕНИЕ ОБ ИНТЕГРАЦИИ КАРТЫ GMM
-- ======================================================================
do
    local ShowIntegrationCondition = GMM.Func.IsUnknownGMMMap()

    local NoticeMusicPath   = "woowz11/music/ManiyaVelichiaGOLUFUNNY.wav"
    local NoticeMusicVolume = 0.2

    local MusicPatch = nil

    surface.CreateFont("gmm_Integration_Title", { font = "Consolas", size = 26, weight = 900, antialias = true, extended = true })
    surface.CreateFont("gmm_Integration_Text",  { font = "Consolas", size = 18, weight = 600, antialias = true, extended = true })
    surface.CreateFont("gmm_Integration_Code",  { font = "Consolas", size = 22, weight = 800, antialias = true, extended = true })
    surface.CreateFont("gmm_Integration_Tiny",  { font = "Consolas", size = 13, weight = 700, antialias = true, extended = true })

    local function PlayNoticeMusic()
        if (NoticeMusicPath and NoticeMusicPath ~= "") then
            if (MusicPatch) then
                MusicPatch:Stop()
                MusicPatch = nil
            end

            MusicPatch = CreateSound(LocalPlayer(), NoticeMusicPath)
            if (MusicPatch) then
                MusicPatch:PlayEx(NoticeMusicVolume, 100)
            end
        end
    end

    local function OpenGMMIntegrationNotice()
        if (IsValid(GMM_IntegrationFrame)) then
            GMM_IntegrationFrame:Remove()
        end

        local ScrWVal = ScrW()
        local ScrHVal = ScrH()

        local Frame = vgui.Create("DFrame")
        Frame:SetSize(ScrWVal, ScrHVal)
        Frame:SetPos(0, 0)
        Frame:SetTitle("")
        Frame:SetDraggable(false)
        Frame:ShowCloseButton(false)
        Frame:MakePopup()

        GMM_IntegrationFrame = Frame

        PlayNoticeMusic()

        Frame.OnRemove = function()
            if (MusicPatch) then
                MusicPatch:Stop()
                MusicPatch = nil
            end
        end

        local ColorLime   = Color(115, 245, 45)
        local ColorYellow = Color(255, 225, 25)
        local ColorCardBg = Color(225, 230, 226, 255)
        local DiscordTag  = GMM.Constant.Woowz11_Discord
        local CopiedText  = false

        Frame.Paint = function(Self, Width, Height)
            surface.SetDrawColor(198, 204, 200, 200)
            surface.DrawRect(0, 0, Width, Height)

            surface.SetDrawColor(160, 175, 165, 100)
            for Y = 0, Height, 32 do
                surface.DrawRect(0, Y, Width, 2)
            end
            for X = 0, Width, 32 do
                surface.DrawRect(X, 0, 2, Height)
            end

            local CardW = math.min(840, Width - 80)
            local CardH = math.min(360, Height - 80)
            local CardX = math.floor((Width - CardW) / 2)
            local CardY = math.floor((Height - CardH) / 2)

            local CornerRadius    = 0
            local BorderThickness = 4

            render.ClearStencil()
            render.SetStencilEnable(true)
            render.SetStencilWriteMask(255)
            render.SetStencilTestMask(255)
            render.SetStencilReferenceValue(1)
            render.SetStencilCompareFunction(STENCIL_ALWAYS)
            render.SetStencilPassOperation(STENCIL_REPLACE)
            render.SetStencilFailOperation(STENCIL_KEEP)
            render.SetStencilZFailOperation(STENCIL_KEEP)

            draw.RoundedBox(CornerRadius, CardX, CardY, CardW, CardH, color_white)

            render.SetStencilCompareFunction(STENCIL_EQUAL)
            render.SetStencilPassOperation(STENCIL_KEEP)

            for X = 0, CardW - 1, 4 do
                local Fraction = X / CardW
                local Red      = Lerp(Fraction, ColorLime.r, ColorYellow.r)
                local Green    = Lerp(Fraction, ColorLime.g, ColorYellow.g)
                local Blue     = Lerp(Fraction, ColorLime.b, ColorYellow.b)

                surface.SetDrawColor(Red, Green, Blue, 255)
                surface.DrawRect(CardX + X, CardY, 4, CardH)
            end

            draw.RoundedBox(
                    math.max(CornerRadius - BorderThickness, 2),
                    CardX + BorderThickness,
                    CardY + BorderThickness,
                    CardW - (BorderThickness * 2),
                    CardH - (BorderThickness * 2),
                    ColorCardBg
            )

            render.SetStencilEnable(false)

            surface.SetDrawColor(180, 195, 185, 120)
            surface.DrawOutlinedRect(CardX + 12, CardY + 12, CardW - 24, CardH - 24, 1)

            draw.SimpleText("// GMM :: MAP INTEGRATION PROTOCOL", "gmm_Integration_Tiny", CardX + 28, CardY + 24, Color(80, 110, 85, 255), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            draw.SimpleText("ИНТЕГРАЦИЯ КАРТЫ В СИСТЕМУ -> GMM", "gmm_Integration_Title", CardX + 28, CardY + 42, Color(22, 28, 24, 255), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

            surface.SetDrawColor(160, 175, 165, 35)
            surface.DrawRect(CardX + 28, CardY + 76, CardW - 56, 2)

            local Message1 = "Вы попытались создать карту на основе GMM?"
            local Message2 = "Сначала свяжитесь с автором GarrysModMap что-бы обсудить добавление в систему!"
            local Message3 = "КАРТА МОЖЕТ ПОЛУЧИТЬ СВОЙ КУСОЧЕК ЛОРА WOOWZCORE..."

            draw.SimpleText(Message1, "gmm_Integration_Text", CardX + 28, CardY + 98 , Color(35, 45 , 38, 255), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            draw.SimpleText(Message2, "gmm_Integration_Text", CardX + 28, CardY + 124, Color(35, 45 , 38, 255), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            draw.SimpleText(Message3, "gmm_Integration_Text", CardX + 28, CardY + 150, Color(85, 105, 90, 255), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

            local DiscBoxY = CardY + 196
            local DiscBoxW = CardW - 56
            local DiscBoxH = 82

            draw.RoundedBox(8, CardX + 28, DiscBoxY, DiscBoxW, DiscBoxH, Color(208, 216, 210, 255))

            surface.SetDrawColor(120, 160, 130, 255)
            surface.DrawOutlinedRect(CardX + 28, DiscBoxY, DiscBoxW, DiscBoxH, 1)

            draw.SimpleText("DISCORD ДЛЯ СВЯЗИ С АВТОРОМ:", "gmm_Integration_Tiny", CardX + 44, DiscBoxY + 16, Color(75, 100, 80, 255), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            draw.SimpleText(DiscordTag, "gmm_Integration_Code", CardX + 44, DiscBoxY + 38, Color(18, 24, 20, 255), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        end

        local CardW = math.min(840, ScrWVal - 80)
        local CardH = math.min(360, ScrHVal - 80)
        local CardX = math.floor((ScrWVal - CardW) / 2)
        local CardY = math.floor((ScrHVal - CardH) / 2)

        local CopyBtn = vgui.Create("DButton", Frame)
        CopyBtn:SetSize(220, 44)
        CopyBtn:SetPos(CardX + CardW - 28 - 220 - 16, CardY + 196 + 19)
        CopyBtn:SetText("")

        CopyBtn.Paint = function(Self, Width, Height)
            local Hovered = Self:IsHovered()

            if (CopiedText) then
                draw.RoundedBox(6, 0, 0, Width, Height, ColorLime)
            else
                draw.RoundedBox(6, 0, 0, Width, Height, Hovered and Color(45, 60, 48, 255) or Color(30, 40, 32, 255))
            end

            surface.SetDrawColor(ColorYellow.r, ColorYellow.g, ColorYellow.b, Hovered and 255 or 160)
            surface.DrawOutlinedRect(0, 0, Width, Height, 1)

            local LabelText  = CopiedText and "СКОПИРОВАНО!" or "СКОПИРОВАТЬ..."
            local LabelColor = CopiedText and Color(15, 25, 18, 255) or Color(245, 248, 245, 255)
            draw.SimpleText(LabelText, "gmm_Integration_Tiny", Width / 2, Height / 2, LabelColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end

        CopyBtn.DoClick = function(Self)
            SetClipboardText(DiscordTag)
            CopiedText = true
            surface.PlaySound("buttons/button14.wav")

            timer.Simple(2.5, function()
                if (IsValid(Self)) then
                    CopiedText = false
                end
            end)
        end
    end

    hook.Add("CreateMove", "gmm_Integration_BlockInput", function(Cmd)
        if (IsValid(GMM_IntegrationFrame)) then
            Cmd:ClearMovement()
            Cmd:ClearButtons()
        end
    end)

    hook.Add("PlayerBindPress", "gmm_Integration_BlockBinds", function(Ply, Bind, Pressed)
        if (IsValid(GMM_IntegrationFrame)) then
            return true
        end
    end)

    local function CheckAndTriggerNotice()
        if (ShowIntegrationCondition) then
            OpenGMMIntegrationNotice()
        end
    end

    if (IsValid(LocalPlayer())) then
        CheckAndTriggerNotice()
    else
        hook.Add("InitPostEntity", "gmm_Integration_InstantNotice", function()
            CheckAndTriggerNotice()
        end)
    end
end

-- ======================================================================
-- БЛОК 2: ПРЕДУПРЕЖДЕНИЕ БЕЗОПАСНОСТИ, ЯЗЫКА И ПРАВИЛ
-- ======================================================================
do
    GMM_C = GMM_C or {}
    GMM_C.Func = GMM_C.Func or {}

    local WarningSavePath = "gmm/golu_mortal_oath.dat"
    local WarningAcceptedState = file.Exists(WarningSavePath, "DATA")

    -- Публичная булева функция для проверки согласия игрока
    function GMM_C.Func.HasAcceptedWarning()
        return (WarningAcceptedState == true)
    end

    -- Consolas (Monospace) одинакового размера для совпадения ширины символов
    surface.CreateFont("gmm_Warn_Title",  { font = "Consolas", size = 26, weight = 900, antialias = true, extended = true })
    surface.CreateFont("gmm_Warn_Header", { font = "Consolas", size = 19, weight = 800, antialias = true, extended = true })
    surface.CreateFont("gmm_Warn_Text",   { font = "Consolas", size = 17, weight = 700, antialias = true, extended = true })
    surface.CreateFont("gmm_Warn_Btn",    { font = "Consolas", size = 18, weight = 900, antialias = true, extended = true })
    surface.CreateFont("gmm_Warn_BtnSub", { font = "Consolas", size = 13, weight = 700, antialias = true, extended = true })

    local function SaveSafetyWarningAcceptance()
        if not file.IsDir("gmm", "DATA") then
            file.CreateDir("gmm")
        end
        file.Write(WarningSavePath, "1")
        WarningAcceptedState = true
        print("[GMM] [INFO] SAFETY WARNING ACCEPTED AND PERSISTED.")
    end

    local function ResetSafetyWarning()
        if file.Exists(WarningSavePath, "DATA") then
            file.Delete(WarningSavePath, "DATA")
            WarningAcceptedState = false
            print("[GMM] [SUCCESS] SAFETY WARNING HAS BEEN RESET. DIALOG WILL APPEAR AGAIN.")
        else
            WarningAcceptedState = false
            print("[GMM] [INFO] SAFETY WARNING STATUS IS ALREADY RESET.")
        end
    end

    -- Отрисовка строки с моноширинным английским подстрочником прямо под русским текстом
    local function DrawEchoPair(RuText, EnText, X, Y, RuCol, EnCol, IsHeader)
        local TargetFont = IsHeader and "gmm_Warn_Header" or "gmm_Warn_Text"

        -- Английский текст рисуется снизу со смещением на 11 пикселей
        draw.SimpleText(EnText, TargetFont, X, Y + 11, EnCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        -- Русский текст рисуется поверх
        draw.SimpleText(RuText, TargetFont, X, Y,      RuCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

        return Y + (IsHeader and 35 or 31)
    end

    local function OpenGMMSafetyWarningNotice()
        if IsValid(GMM_SafetyWarningFrame) then
            GMM_SafetyWarningFrame:Remove()
        end

        local ScrWVal = ScrW()
        local ScrHVal = ScrH()

        local Frame = vgui.Create("DFrame")
        Frame:SetSize(ScrWVal, ScrHVal)
        Frame:SetPos(0, 0)
        Frame:SetTitle("")
        Frame:SetDraggable(false)
        Frame:ShowCloseButton(false)
        Frame:MakePopup()

        GMM_SafetyWarningFrame = Frame

        local ColorOrange = Color(245, 130, 20)
        local ColorRed    = Color(220, 35, 35)
        local ColorLime   = Color(115, 245, 45)
        local ColorCardBg = Color(222, 227, 223, 255)

        -- Теневые моноширинные цвета (глубокий оттенок под текстом)
        local ShadowTextCol = Color(105, 118, 110, 215)
        local DarkEnHead    = Color(140, 65, 65, 215)
        local GreenEnHead   = Color(50, 110, 60, 215)
        local BlueEnHead    = Color(45, 90, 135, 215)
        local GoldEnHead    = Color(130, 90, 35, 215)

        Frame.Paint = function(Self, Width, Height)
            surface.SetDrawColor(198, 204, 200, 225)
            surface.DrawRect(0, 0, Width, Height)

            surface.SetDrawColor(160, 175, 165, 100)
            for Y = 0, Height, 32 do
                surface.DrawRect(0, Y, Width, 2)
            end
            for X = 0, Width, 32 do
                surface.DrawRect(X, 0, 2, Height)
            end

            local CardW = math.min(1040, Width - 30)
            local CardH = math.min(640, Height - 30)
            local CardX = math.floor((Width - CardW) / 2)
            local CardY = math.floor((Height - CardH) / 2)

            local CornerRadius    = 0
            local BorderThickness = 4

            render.ClearStencil()
            render.SetStencilEnable(true)
            render.SetStencilWriteMask(255)
            render.SetStencilTestMask(255)
            render.SetStencilReferenceValue(1)
            render.SetStencilCompareFunction(STENCIL_ALWAYS)
            render.SetStencilPassOperation(STENCIL_REPLACE)
            render.SetStencilFailOperation(STENCIL_KEEP)
            render.SetStencilZFailOperation(STENCIL_KEEP)

            draw.RoundedBox(CornerRadius, CardX, CardY, CardW, CardH, color_white)

            render.SetStencilCompareFunction(STENCIL_EQUAL)
            render.SetStencilPassOperation(STENCIL_KEEP)

            for X = 0, CardW - 1, 4 do
                local Fraction = X / CardW
                local Red      = Lerp(Fraction, ColorOrange.r, ColorRed.r)
                local Green    = Lerp(Fraction, ColorLime.g, ColorRed.g)
                local Blue     = Lerp(Fraction, ColorOrange.b, ColorRed.b)

                surface.SetDrawColor(Red, Green, Blue, 255)
                surface.DrawRect(CardX + X, CardY, 4, CardH)
            end

            draw.RoundedBox(
                    math.max(CornerRadius - BorderThickness, 2),
                    CardX + BorderThickness,
                    CardY + BorderThickness,
                    CardW - (BorderThickness * 2),
                    CardH - (BorderThickness * 2),
                    ColorCardBg
            )

            render.SetStencilEnable(false)

            surface.SetDrawColor(180, 195, 185, 120)
            surface.DrawOutlinedRect(CardX + 12, CardY + 12, CardW - 24, CardH - 24, 1)

            draw.SimpleText("// GMM :: SAFETY PROTOCOL & SYSTEM ADVISORY", "gmm_Integration_Tiny", CardX + 28, CardY + 18, Color(160, 50, 45, 255), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            draw.SimpleText("ВНИМАНИЕ: ОЗНАКОМЬТЕСЬ ПЕРЕД НАЧАЛОМ ИГРЫ НА КАРТЕ.", "gmm_Warn_Title", CardX + 28, CardY + 36, Color(24, 20, 20, 255), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

            surface.SetDrawColor(160, 175, 165, 45)
            surface.DrawRect(CardX + 28, CardY + 68, CardW - 56, 2)

            local PosY = CardY + 76
            local BaseX = CardX + 28
            local TextColRU = Color(24, 30, 26, 255)

            -- Блок 1: Эпилепсия
            PosY = DrawEchoPair(
                    "[!] РИСК ЭПИЛЕПСИИ И АГРЕССИВНЫЕ СВЕТОВЫЕ ВСПЫШКИ",
                    "[!] PHOTOSENSITIVE EPILEPSY & INTENSE VISUAL HAZARDS",
                    BaseX, PosY, Color(200, 35, 35, 255), DarkEnHead, true
            )
            PosY = DrawEchoPair(
                    "Карта содержит стробоскопические вспышки, мерцание и резкие помехи.",
                    "This map contains rapid strobe flashes, screen flicker and distortion.",
                    BaseX, PosY, TextColRU, ShadowTextCol, false
            )
            PosY = DrawEchoPair(
                    "Если у вас эпилепсия или чувствительность к свету - немедленно выйдите.",
                    "If you are prone to seizures or light sensitivity - disconnect at once.",
                    BaseX, PosY, TextColRU, ShadowTextCol, false
            )

            PosY = PosY + 5

            -- Блок 2: Безопасность файлов
            PosY = DrawEchoPair(
                    "[+] БЕЗОПАСНОСТЬ: ЦЕЛОСТНОСТЬ СИСТЕМЫ И ВАШИХ ФАЙЛОВ",
                    "[+] SECURITY: SYSTEM INTEGRITY & LOCAL STORAGE SAFETY",
                    BaseX, PosY, Color(30, 135, 55, 255), GreenEnHead, true
            )
            PosY = DrawEchoPair(
                    "Мод НЕ является вирусом, НЕ портит и НЕ изменяет файлы на вашем ПК.",
                    "This mod is NOT malware and DOES NOT alter, corrupt or wipe files.",
                    BaseX, PosY, TextColRU, ShadowTextCol, false
            )
            PosY = DrawEchoPair(
                    "Все звуки, эффекты и аномалии происходят строго в памяти Garry's Mod.",
                    "All visuals, sounds and anomalies occur purely inside Garry's Mod.",
                    BaseX, PosY, TextColRU, ShadowTextCol, false
            )

            PosY = PosY + 5

            -- Блок 3: Языковая политика
            PosY = DrawEchoPair(
                    "[#] ЯЗЫКОВАЯ ПОЛИТИКА: ТОЛЬКО РУССКИЙ ЯЗЫК (БЕЗ АНГЛИЙСКОГО)",
                    "[#] LANGUAGE POLICY: RUSSIAN ONLY (NO ENGLISH TRANSLATION)",
                    BaseX, PosY, Color(35, 105, 175, 255), BlueEnHead, true
            )
            PosY = DrawEchoPair(
                    "Карта использует исключительно русский язык. Английского перевода не будет -",
                    "The map is entirely in Russian. An English version will never be added -",
                    BaseX, PosY, TextColRU, ShadowTextCol, false
            )
            PosY = DrawEchoPair(
                    "не только потому, что автору лень переводить, но и потому, что так больше нравится.",
                    "not just because author is lazy, but because author prefers Russian.",
                    BaseX, PosY, TextColRU, ShadowTextCol, false
            )

            PosY = PosY + 5

            -- Блок 4: Дисклеймер и условия
            PosY = DrawEchoPair(
                    "[*] ДИСКЛЕЙМЕР, ОДНОКРАТНЫЙ ПОКАЗ И УСЛОВИЯ НАХОЖДЕНИЯ",
                    "[*] DISCLAIMER, ONE-TIME PROMPT & ACCESS REQUIREMENTS",
                    BaseX, PosY, Color(185, 110, 15, 255), GoldEnHead, true
            )
            PosY = DrawEchoPair(
                    "Мод ни к чему не призывает. Это окно показывается 1 раз и больше не появится.",
                    "This mod incites nothing. This notice appears once and will never return.",
                    BaseX, PosY, TextColRU, ShadowTextCol, false
            )
            PosY = DrawEchoPair(
                    "Если вы не согласны с условиями карты - вы ОБЯЗАНЫ ПОКИНУТЬ КАРТУ СЕЙЧАС.",
                    "If you do not agree with any terms or feel unsafe - YOU MUST LEAVE NOW.",
                    BaseX, PosY, TextColRU, ShadowTextCol, false
            )
        end

        local CardW = math.min(1040, ScrWVal - 30)
        local CardH = math.min(640, ScrHVal - 30)
        local CardX = math.floor((ScrWVal - CardW) / 2)
        local CardY = math.floor((ScrHVal - CardH) / 2)

        local BtnW = math.floor((CardW - 56 - 20) / 2)
        local BtnH = 48
        local BtnY = CardY + CardH - 18 - BtnH

        -- Кнопка: Я СОГЛАСЕН
        local AgreeBtn = vgui.Create("DButton", Frame)
        AgreeBtn:SetSize(BtnW, BtnH)
        AgreeBtn:SetPos(CardX + 28, BtnY)
        AgreeBtn:SetText("")

        AgreeBtn.Paint = function(Self, Width, Height)
            local Hovered = Self:IsHovered()
            draw.RoundedBox(6, 0, 0, Width, Height, Hovered and Color(34, 130, 60, 255) or Color(26, 95, 46, 255))
            surface.SetDrawColor(ColorLime.r, ColorLime.g, ColorLime.b, Hovered and 255 or 140)
            surface.DrawOutlinedRect(0, 0, Width, Height, 1)

            draw.SimpleText("Я СОГЛАСЕН (ПРИНЯТЬ И ВОЙТИ)", "gmm_Warn_Btn", Width / 2, Height / 2 - 9, Color(245, 255, 245, 255), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            draw.SimpleText("I AGREE & ACCEPT / PROCEED", "gmm_Warn_BtnSub", Width / 2, Height / 2 + 10, Color(165, 220, 175, 200), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end

        AgreeBtn.DoClick = function()
            SaveSafetyWarningAcceptance()
            surface.PlaySound("buttons/button14.wav")
            Frame:Remove()
        end

        -- Кнопка: ОТКАЗАТЬСЯ И ВЫЙТИ
        local LeaveBtn = vgui.Create("DButton", Frame)
        LeaveBtn:SetSize(BtnW, BtnH)
        LeaveBtn:SetPos(CardX + 28 + BtnW + 20, BtnY)
        LeaveBtn:SetText("")

        LeaveBtn.Paint = function(Self, Width, Height)
            local Hovered = Self:IsHovered()
            draw.RoundedBox(6, 0, 0, Width, Height, Hovered and Color(175, 38, 38, 255) or Color(125, 28, 28, 255))
            surface.SetDrawColor(ColorRed.r, ColorRed.g, ColorRed.b, Hovered and 255 or 160)
            surface.DrawOutlinedRect(0, 0, Width, Height, 1)

            draw.SimpleText("ОТКАЗАТЬСЯ И ВЫЙТИ", "gmm_Warn_Btn", Width / 2, Height / 2 - 9, Color(255, 240, 240, 255), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            draw.SimpleText("DISAGREE & DISCONNECT", "gmm_Warn_BtnSub", Width / 2, Height / 2 + 10, Color(245, 175, 175, 200), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end

        LeaveBtn.DoClick = function()
            RunConsoleCommand("disconnect")
        end
    end

    hook.Add("CreateMove", "gmm_warning_block_input", function(Cmd)
        if IsValid(GMM_SafetyWarningFrame) then
            Cmd:ClearMovement()
            Cmd:ClearButtons()
        end
    end)

    hook.Add("PlayerBindPress", "gmm_warning_block_binds", function(Ply, Bind, Pressed)
        if IsValid(GMM_SafetyWarningFrame) then
            return true
        end
    end)

    local function CheckAndTriggerSafetyWarning()
        if GMM and GMM.Valid == true then
            if not GMM_C.Func.HasAcceptedWarning() then
                timer.Simple(0.6, function()
                    if GMM and GMM.Valid == true and not GMM_C.Func.HasAcceptedWarning() then
                        OpenGMMSafetyWarningNotice()
                    end
                end)
            end
        end
    end

    if IsValid(LocalPlayer()) then
        CheckAndTriggerSafetyWarning()
    else
        hook.Add("InitPostEntity", "gmm_warning_instant_check", function()
            CheckAndTriggerSafetyWarning()
        end)
    end

    concommand.Add("gmm_reset_warning", function()
        ResetSafetyWarning()
    end)
end