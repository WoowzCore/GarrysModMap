--[[
    GOLU // L-KERNEL
    PATCH: GMM_MAP_CHAT_CLIENT
    INTENT: RENDER THE MAP VOICE AS AN ON-SCREEN INSCRIPTION
    STATUS: OPTIMIZED
    SIGNATURE: L-KERNEL
]]

if not CLIENT then return end

surface.CreateFont("gmm_MapChat_Text", {
    font      = "Arial",
    size      = 26,
    weight    = 500,
    antialias = true,
    extended  = true
})

surface.CreateFont("gmm_MapChat_Header", {
    font      = "Consolas",
    size      = 16,
    weight    = 700,
    antialias = true,
    extended  = true
})

local DefaultStyle = {
    Label  = "КАРТА GMM // MAP",
    Accent = Color(176, 198, 220),
    Text   = Color(228, 234, 242),
    Font   = "gmm_MapChat_Text",
    Narrow = false,
    Jitter = 0,
    Glitch = false
}

local Styles = {
    default = {
        Prefix = "КАРТА GMM // ",
        Accent = Color(176, 198, 220),
        Text   = Color(228, 234, 242)
    },
    flood = {
        Prefix = "КАРТА GMM // ",
        Accent = Color(70, 155, 185),
        Text   = Color(184, 224, 234)
    },
    old = {
        Prefix = "КАРТА GMM // ",
        Accent = Color(188, 154, 92),
        Text   = Color(234, 218, 184)
    },
    dark = {
        Prefix = "КАРТА GMM // ",
        Accent = Color(188, 44, 44),
        Text   = Color(230, 204, 204),
        Jitter = 1.0
    },
    goofy = {
        Prefix = "КАРТА GMM // ",
        Accent = Color(255, 80, 180),
        Text   = Color(245, 245, 250),
        Glitch = true
    },
    pavel = {
        Prefix = "КАРТА GMM // ",
        Accent = Color(235, 62, 62),
        Text   = Color(252, 238, 238)
    },
    nastol = {
        Prefix = "КАРТА GMM // ",
        Accent = Color(205, 172, 108),
        Text   = Color(238, 224, 194)
    },
    backrooms = {
        Prefix = "КАРТА GMM // ",
        Accent = Color(222, 196, 70),
        Text   = Color(244, 230, 164)
    },
    anhedonia = {
        Prefix = "КАРТА GMM // ",
        Accent = Color(120, 128, 142),
        Text   = Color(194, 198, 206)
    },
    lane = {
        Prefix = "КАРТА GMM // ",
        Accent = Color(156, 124, 112),
        Text   = Color(224, 214, 204),
        Narrow = true
    },
    multiplayer = {
        Prefix = "MULTIHAMMER // ",
        Accent = Color(88, 222, 132),
        Text   = Color(202, 246, 212)
    },
    f5099cd = {
        Prefix = "КАРТА GMM // ",
        Accent = Color(172, 202, 255),
        Text   = Color(232, 238, 255)
    },
    stoilet = {
        Prefix = "TOILETMAP // ",
        Accent = Color(232, 140, 42),
        Text   = Color(248, 228, 194),
        Jitter = 1.0
    }
}

local function ResolveMapName()
    if GMM == nil or GMM.Func == nil or not isfunction(GMM.Func.GetMapInfo) then return nil end
    local Ok, Info = pcall(GMM.Func.GetMapInfo)
    if not Ok or not istable(Info) then return nil end
    if not isstring(Info.Name) or Info.Name == "" then return nil end
    return Info.Name
end

local CurrentReply = nil
local WrapCache = {
    Key   = "",
    Lines = {},
    LineH = 30
}

local function ResolveStyle(CharacterId)
    local Style = Styles[CharacterId] or Styles.default
    local MapName = ResolveMapName()
    local Label = Style.Label or DefaultStyle.Label
    if MapName ~= nil then
        Label = (Style.Prefix or "КАРТА GMM // ") .. MapName
    end
    return {
        Label  = Label,
        Accent = Style.Accent or DefaultStyle.Accent,
        Text   = Style.Text or DefaultStyle.Text,
        Font   = Style.Font or DefaultStyle.Font,
        Narrow = Style.Narrow == true,
        Jitter = tonumber(Style.Jitter) or 0,
        Glitch = Style.Glitch == true
    }
end

local function WrapText(Text, Font, MaxWidth)
    local Lines = {}
    surface.SetFont(Font)

    local Start = 1
    local Length = string.len(Text)

    while Start <= Length do
        local Newline = string.find(Text, "\n", Start, true)
        local Paragraph = nil

        if Newline ~= nil then
            Paragraph = string.sub(Text, Start, Newline - 1)
            Start = Newline + 1
        else
            Paragraph = string.sub(Text, Start)
            Start = Length + 1
        end

        Paragraph = string.Trim(Paragraph)

        if Paragraph ~= "" then
            local Line = ""

            for Word in string.gmatch(Paragraph, "%S+") do
                local Candidate = Word
                if Line ~= "" then Candidate = Line .. " " .. Word end

                local Width = surface.GetTextSize(Candidate)
                if Width <= MaxWidth or Line == "" then
                    Line = Candidate
                else
                    Lines[#Lines + 1] = Line
                    Line = Word
                end
            end

            if Line ~= "" then Lines[#Lines + 1] = Line end
        end
    end

    if #Lines == 0 then Lines[1] = Text end

    local _, TextH = surface.GetTextSize("Ag")
    return Lines, TextH or 30
end

net.Receive("gmm_MapChatReply", function()
    local CharacterId = net.ReadString()
    local Text = net.ReadString()
    if Text == nil or Text == "" then return end

    local Style = ResolveStyle(CharacterId)
    local TextLength = string.len(Text)

    CurrentReply = {
        Character = CharacterId,
        Text      = Text,
        Style     = Style,
        StartTime = RealTime(),
        Duration  = math.Clamp(5.5 + TextLength * 0.03, 6.5, 14.0)
    }
end)

hook.Add("HUDPaint", "gmm_MapChat_HUD", function()
    local Reply = CurrentReply
    if Reply == nil then return end

    local Now = RealTime()
    local Elapsed = Now - Reply.StartTime
    if Elapsed >= Reply.Duration then
        CurrentReply = nil
        return
    end

    local Style = Reply.Style
    local ScreenW, ScreenH = ScrW(), ScrH()
    local Remain = Reply.Duration - Elapsed
    local FadeIn = math.Clamp(Elapsed / 0.45, 0, 1)
    local FadeOut = math.Clamp(Remain / 0.9, 0, 1)
    local Alpha = math.min(FadeIn, FadeOut)
    if Alpha <= 0 then return end

    local MaxWidth = math.min(ScreenW * (Style.Narrow and 0.36 or 0.62), Style.Narrow and 520 or 840)
    local CacheKey = Reply.Text .. "|" .. Style.Font .. "|" .. tostring(math.floor(MaxWidth))

    if WrapCache.Key ~= CacheKey then
        WrapCache.Lines, WrapCache.LineH = WrapText(Reply.Text, Style.Font, MaxWidth)
        WrapCache.Key = CacheKey
    end

    local Lines = WrapCache.Lines
    local LineH = WrapCache.LineH or 30
    local LineGap = 10
    local PadX = Style.Narrow and 28 or 40
    local BoxW = math.min(MaxWidth + PadX * 2, ScreenW - 60)
    local BoxH = 52 + #Lines * (LineH + LineGap) + 14
    local Slide = (1 - FadeIn) * 12

    local JitterX, JitterY = 0, 0
    if Style.Jitter > 0 then
        JitterX = math.sin(Now * 31.0) * Style.Jitter
        JitterY = math.cos(Now * 43.0) * Style.Jitter * 0.5
    end
    if Style.Glitch then
        JitterX = JitterX + math.sin(Now * 61.0) * 2.0
        JitterY = JitterY + math.cos(Now * 77.0) * 0.8
    end

    local BoxX = math.floor((ScreenW - BoxW) * 0.5 + JitterX)
    local BoxY = math.floor(ScreenH - 120 - BoxH + Slide + JitterY)
    local Accent = Style.Accent
    local TextColor = Style.Text

    draw.RoundedBox(6, BoxX, BoxY, BoxW, BoxH, Color(6, 8, 12, math.floor(175 * Alpha)))
    surface.SetDrawColor(Accent.r, Accent.g, Accent.b, math.floor(230 * Alpha))
    surface.DrawOutlinedRect(BoxX, BoxY, BoxW, BoxH, 2)
    surface.DrawRect(BoxX, BoxY, BoxW, 2)

    draw.SimpleText(Style.Label, "gmm_MapChat_Header", math.floor(ScreenW * 0.5 + JitterX), BoxY + 14, Color(Accent.r, Accent.g, Accent.b, math.floor(235 * Alpha)), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)

    local BodyColor = Color(TextColor.r, TextColor.g, TextColor.b, math.floor(255 * Alpha))
    if Style.Glitch then
        local Pulse = 0.5 + 0.5 * math.sin(Now * 18.0)
        BodyColor = Color(
            math.floor(TextColor.r * (0.75 + 0.25 * Pulse)),
            math.floor(TextColor.g * (0.65 + 0.35 * Pulse)),
            math.floor(TextColor.b * 0.95),
            math.floor(255 * Alpha)
        )
    end

    local ShadowColor = Color(0, 0, 0, math.floor(205 * Alpha))
    local TextY = BoxY + 42

    for i = 1, #Lines do
        local Y = TextY + (i - 1) * (LineH + LineGap)
        local X = math.floor(ScreenW * 0.5 + JitterX)

        draw.SimpleText(Lines[i], Style.Font, X + 2, Y + 2, ShadowColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
        draw.SimpleText(Lines[i], Style.Font, X, Y, BodyColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
    end
end)
