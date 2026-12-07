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