--[[
    GOLU // L-KERNEL
    PATCH: GMM_MAP_MUSIC_SERVER
    INTENT: SERVER-SIDE SHUFFLED PLAYLIST SYNC FOR MAP BACKGROUND MUSIC
    STATUS: OPTIMIZED
    SIGNATURE: L-KERNEL
]]

if not SERVER then return end

util.AddNetworkString("gmm_MapMusic_Sync")
util.AddNetworkString("gmm_MapMusic_Request")
util.AddNetworkString("gmm_MapMusic_Length")

local Order          = {}
local Position       = 0
local Generation     = 0
local TrackStartedAt = 0
local TrackEndsAt    = 0
local TrackLength    = 0
local FallbackLength = 60
local CrossfadeLead  = 5.5

local function Shuffle(List)
    local Out = {}
    for i = 1, #List do Out[i] = List[i] end

    for i = #Out, 2, -1 do
        local j = math.random(i)
        Out[i], Out[j] = Out[j], Out[i]
    end

    return Out
end

local function ReadTracks()
    if GMM.Data == nil or GMM.Data.MapAssets == nil then return {} end
    if not isfunction(GMM.Data.MapAssets.GetMusicList) then return {} end

    local Ok, List = pcall(GMM.Data.MapAssets.GetMusicList)
    if Ok and type(List) == "table" then return List end
    return {}
end

local function SendState(Ply)
    local Url = ""
    if Position >= 1 and Position <= #Order then Url = Order[Position] end

    local Elapsed = 0
    if Url ~= "" and TrackStartedAt > 0 then
        Elapsed = math.max(0, SysTime() - TrackStartedAt)
    end

    net.Start("gmm_MapMusic_Sync")
    net.WriteUInt(Generation, 32)
    net.WriteUInt(Position, 16)
    net.WriteUInt(#Order, 16)
    net.WriteString(Url)
    net.WriteFloat(Elapsed)

    if IsValid(Ply) then
        net.Send(Ply)
    else
        net.Broadcast()
    end
end

local function StartTrack(Broadcast)
    if #Order == 0 then
        Position = 0
        TrackStartedAt = 0
        TrackEndsAt = 0
        TrackLength = 0
        if Broadcast then SendState() end
        return
    end

    if Position < 1 or Position > #Order then Position = 1 end

    Generation = (Generation + 1) % 4294967296
    TrackStartedAt = SysTime()
    TrackLength = 0
    TrackEndsAt = TrackStartedAt + FallbackLength

    if Broadcast then SendState() end
end

local function Reset(Reshuffle)
    local Tracks = ReadTracks()

    if #Tracks == 0 then
        Order = {}
        Position = 0
        StartTrack(true)
        return
    end

    if Reshuffle or #Order ~= #Tracks then
        Order = Shuffle(Tracks)
    elseif #Order == 0 then
        Order = Tracks
    end

    Position = 1
    StartTrack(true)
end

local function NextTrack()
    if #Order == 0 then return end

    if Position >= #Order then
        local Tracks = ReadTracks()
        if #Tracks > 0 then Order = Shuffle(Tracks) end
        Position = 1
    else
        Position = Position + 1
    end

    StartTrack(true)
end

net.Receive("gmm_MapMusic_Request", function(_, Ply)
    if not IsValid(Ply) then return end

    if Position == 0 and #Order == 0 then
        Reset(false)
    else
        SendState(Ply)
    end
end)

net.Receive("gmm_MapMusic_Length", function(_, Ply)
    if not IsValid(Ply) then return end

    local Gen    = net.ReadUInt(32)
    local Pos    = net.ReadUInt(16)
    local Length = net.ReadFloat()

    if Gen ~= Generation or Pos ~= Position then return end
    if TrackLength > 0 then return end
    if type(Length) ~= "number" or Length <= 1 or Length > 7200 then return end

    TrackLength = Length
    local Lead = math.min(CrossfadeLead, Length * 0.25)
    TrackEndsAt = math.max(SysTime() + 0.5, TrackStartedAt + Length - Lead)
end)

hook.Add("PostCleanupMap", "gmm_MapMusic_Reset", function()
    Reset(true)
end)

timer.Create("gmm_MapMusic_Timer", 0.5, 0, function()
    if #Order == 0 then return end
    if TrackEndsAt > 0 and SysTime() >= TrackEndsAt then
        NextTrack()
    end
end)

Reset(true)

cvars.AddChangeCallback("gmm_convar_music_list", function()
    Reset(true)
end, "gmm_MapMusic_ListChange")
