local NetRenderGlitch = "gmm_Anomaly_RenderGlitch"

util.AddNetworkString(NetRenderGlitch)

local GlitchMinStrength = 0.6
local GlitchMaxStrength = 1.6

local GlitchDurationWeights = {
    { Weight = 65, Min = 0.8,  Max = 1.4  },
    { Weight = 22, Min = 3.5,  Max = 6.0  },
    { Weight = 10, Min = 8.0,  Max = 12.0 },
    { Weight = 3,  Min = 20.0, Max = 30.0 }
}

local function PickGlitchDuration()
    local Total = 0
    for i = 1, #GlitchDurationWeights do
        Total = Total + GlitchDurationWeights[i].Weight
    end

    local Roll = math.Rand(0, Total)
    for i = 1, #GlitchDurationWeights do
        local Entry = GlitchDurationWeights[i]
        Roll = Roll - Entry.Weight
        if Roll <= 0 then
            return math.Rand(Entry.Min, Entry.Max)
        end
    end

    return 1.2
end

local function PickGlitchOrigin()
    local AllPlayers   = player.GetAll()
    local AlivePlayers = {}

    for i = 1, #AllPlayers do
        local Ply = AllPlayers[i]
        if IsValid(Ply) and Ply:Alive() then
            AlivePlayers[#AlivePlayers + 1] = Ply
        end
    end

    if #AlivePlayers > 0 then
        local Picked = AlivePlayers[math.random(1, #AlivePlayers)]
        return Picked:EyePos()
    elseif #AllPlayers > 0 and IsValid(AllPlayers[1]) then
        return AllPlayers[1]:EyePos()
    end

    return Vector(0, 0, 0)
end

GMM_S = GMM_S or {}
GMM_S.Anomaly = GMM_S.Anomaly or {}

GMM_S.Anomaly.RenderGlitch = function()
    local StartTime = CurTime()
    local Duration  = PickGlitchDuration()
    local Strength  = math.Rand(GlitchMinStrength, GlitchMaxStrength)
    local Seed      = math.random(1, 2147483647)
    local Origin    = PickGlitchOrigin()

    net.Start(NetRenderGlitch)
    net.WriteBool(true)
    net.WriteFloat(StartTime)
    net.WriteFloat(Duration)
    net.WriteFloat(Strength)
    net.WriteUInt(Seed, 31)
    net.WriteVector(Origin)
    net.Broadcast()

    if GMM_S.Anomaly.CatchAll then
        GMM_S.Anomaly.CatchAll("RenderGlitch")
    end
end