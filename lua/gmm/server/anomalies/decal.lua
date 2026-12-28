--[[
	GOLU // L-KERNEL
	PATCH: ANOMALY_DECAL
	INTENT: NETWORKED SURFACE DECAL ANOMALY WITH POPULAR AND RANDOM VARIANTS
	STATUS: OPTIMIZED
	SIGNATURE: L-KERNEL
]]
--[[ ======================================================================
    GMM ANOMALY SERVER: DECAL
    STRICT PURE LUA 5.1 ONLY.

    SERVER
        GMM_S.Anomaly.Decal: SPAWNS SYNCHRONIZED DECALS NEAR A RANDOM ALIVE
        PLAYER. SOURCE: POPULAR LIST OR ANY AVAILABLE DECAL. LAYOUT: SINGLE,
        SCATTERED PACK NEAR PLAYER OR PACK IN ONE SURFACE AREA.
        NET "gmm_Anomaly_Decal": DECAL BATCH.
====================================================================== ]]

local Core = GMM_S.AnomalyCore
local NetDecal = "gmm_Anomaly_Decal"

util.AddNetworkString(NetDecal)

local DecalRange             = 900
local DecalClusterRadius     = 95
local DecalBatchMin          = 8
local DecalBatchMax          = 18
local DecalClusterMin        = 10
local DecalClusterMax        = 22
local DecalBatchLimit        = 40
local DecalScaleMin          = 0.55
local DecalScaleMax          = 1.85
local DecalScanLimit         = 600
local DecalNormalOffset      = 0.35
local FallbackDecal          = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/decal/29"

local PopularDecalPaths = {
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/decal/2",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/decal/1",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/decal/3",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/decal/4",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/decal/5",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/decal/6",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/decal/8",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/decal/9",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/decal/10",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/decal/13",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/decal/14",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/decal/26",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/decal/30",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/decal/31",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/decal/32",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/decal/33",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/decal/35",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/decal/41",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/decal/43",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/decal/46",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/decal/48",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/decal/49",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/decal/50",

    "decals/bunker_decal02",
    "decals/bunker_decal03",
    "decals/bunker_decal04",
    "decals/decal_signroute004a",
    "decals/decal_signroute004b",
    "decals/decal_signroute006a",
    "decals/decal_signfire002a",
    "decals/decalgraffiti007a_cs",
    "decals/decalgraffiti002a",
    "decals/decalgraffiti014a",
    "decals/decalgraffiti015a",
    "decals/decalgraffiti022a",
    "decals/decalgraffiti020a",
    "decals/decalgraffiti025a",
    "decals/decalgraffiti028a",
    "decals/decalgraffiti041a",
    "decals/decalgraffiti039a",
    "decals/decalgraffiti051a",
    "decals/decalgraffiti053a",
    "decals/decalgraffiti062a",
    "decals/decalgraffiti065a",
    "decals/decalmetalgrate010a",
    "decals/decalmetalgrate011a",
    "decals/decalmetalgrate012a",
    "decals/decalmetalgrate017a",
    "decals/decalmetalgrate019a",
    "decals/decalmetalgrate020a",
    "decals/decalmetalhatch002a",
    "decals/decalmetalgrate025a",
    "decals/decalplaster001a",
    "decals/decalplaster002a",
    "decals/decalpoweroutlet001a",
    "decals/decalsigndanger002a",
    "decals/decalstain005a",
    "decals/decalstain006a",
    "decals/decalstain007a",
    "decals/decalstain008a",
    "decals/decalstain009a",
    "decals/decalstain010a",
    "decals/lambdaspray_1a",
    "decals/milflr002",
    "decals/miloutlet001",
    "decals/miloutlet002",
    "decals/milswitch001",
    "decals/milswitch002",
    "decals/milswitch003",
    "decals/offcertificatea",
    "decals/plaster001a",
    "decals/plaster004a",

}

local SourceModes = {
    { 90, 1 },
    { 10, 2 }
}

local LayoutModes = {
    { 85, 1 },
    { 10, 2 },
    { 5, 3 }
}

local AllDecals      = nil
local PopularDecals  = nil

local function AddDecalPath(List, Seen, Path)
    if Path == nil or Path == "" or not isstring(Path) then return end

    local Clean = string.lower(string.gsub(Path, "\\", "/"))
    Clean = string.gsub(Clean, "^materials/", "")
    Clean = string.gsub(Clean, "%.vmt$", "")

    if Clean == "" or Seen[Clean] then return end

    Seen[Clean] = true
    List[#List + 1] = Clean
end

local function CrawlDecalFolder(Folder, Seen, Out, Limit)
    local Files, Dirs = file.Find(Folder .. "/*", "GAME")

    if Files ~= nil then
        for i = 1, #Files do
            if #Out >= Limit then return end
            local FileName = Files[i]
            if string.sub(string.lower(FileName), -4) == ".vmt" then
                AddDecalPath(Out, Seen, Folder .. "/" .. FileName)
            end
        end
    end

    if Dirs ~= nil then
        for i = 1, #Dirs do
            if #Out >= Limit then return end
            CrawlDecalFolder(Folder .. "/" .. Dirs[i], Seen, Out, Limit)
        end
    end
end

local function EnsureDecalLists()
    if AllDecals ~= nil then return end

    AllDecals = {}
    PopularDecals = {}

    local Seen = {}
    CrawlDecalFolder("materials/decals", Seen, AllDecals, DecalScanLimit)
    if #AllDecals < 4 then
        CrawlDecalFolder("materials/decal", Seen, AllDecals, DecalScanLimit)
    end

    if #AllDecals == 0 then
        AddDecalPath(AllDecals, Seen, FallbackDecal)
    end

    local PopularSeen = {}
    for i = 1, #PopularDecalPaths do
        AddDecalPath(PopularDecals, PopularSeen, PopularDecalPaths[i])
    end

    if #PopularDecals == 0 then
        for i = 1, #AllDecals do
            PopularDecals[i] = AllDecals[i]
        end
    end
end

local function PickDecalPath(SourceMode)
    local List = AllDecals
    if SourceMode == 1 and #PopularDecals > 0 then
        List = PopularDecals
    end
    if List == nil or #List == 0 then return nil end
    return List[math.random(#List)]
end

local function TraceSurface(Start, Dir, Range, Filter)
    local Trace = util.TraceLine({
        start  = Start,
        endpos = Start + Dir * Range,
        mask   = MASK_SOLID_BRUSHONLY,
        filter = Filter
    })

    if not Trace.Hit or Trace.HitSky or Trace.HitNoDraw or Trace.StartSolid then return nil end
    if Trace.HitNormal == nil or Trace.HitNormal:LengthSqr() < 0.5 then return nil end
    if Start:DistToSqr(Trace.HitPos) < 24 * 24 then return nil end

    return Trace
end

local function FindDecalSpot(Ply, Range)
    local Eye = Ply:EyePos()
    local EyeAngles = Ply:EyeAngles()

    for Attempt = 1, 24 do
        local YawOffset
        local Pitch
        if Attempt <= 12 then
            YawOffset = math.Rand(-75, 75)
            Pitch = math.Rand(-30, 30)
        else
            YawOffset = math.Rand(-175, 175)
            Pitch = math.Rand(-50, 50)
        end

        local Dir = Angle(Pitch, EyeAngles.y + YawOffset, 0):Forward()
        local Trace = TraceSurface(Eye, Dir, Range, Ply)
        if Trace ~= nil then return Trace end
    end

    local FloorStart = Ply:GetPos() + Vector(0, 0, 56)
    local FloorTrace = util.TraceLine({
        start  = FloorStart,
        endpos = FloorStart - Vector(0, 0, 220),
        mask   = MASK_SOLID_BRUSHONLY,
        filter = Ply
    })

    if FloorTrace.Hit and not FloorTrace.HitSky and not FloorTrace.StartSolid
            and FloorTrace.HitNormal ~= nil and FloorTrace.HitNormal.z > 0.6 then
        return FloorTrace
    end

    return nil
end

local function MakeDecalEntry(Trace, MatPath)
    local Width = math.Rand(DecalScaleMin, DecalScaleMax)
    local Height = math.Rand(DecalScaleMin, DecalScaleMax)
    local Ent = Trace.Entity
    if not IsValid(Ent) then Ent = game.GetWorld() end

    return {
        Path   = MatPath,
        Pos    = Trace.HitPos + Trace.HitNormal * DecalNormalOffset,
        Normal = Trace.HitNormal,
        Ent    = Ent,
        W      = Width,
        H      = Height
    }
end

local function SendDecalBatch(DecalList)
    local Count = math.min(#DecalList, DecalBatchLimit)
    if Count <= 0 then return end

    net.Start(NetDecal)
    net.WriteUInt(Count, 6)

    for i = 1, Count do
        local Entry = DecalList[i]
        net.WriteString(Entry.Path)
        net.WriteVector(Entry.Pos)
        net.WriteVector(Entry.Normal)
        net.WriteFloat(Entry.W)
        net.WriteFloat(Entry.H)
        net.WriteEntity(Entry.Ent)
    end

    net.Broadcast()
end

local function BuildSingleDecal(Target, SourceMode)
    local Trace = FindDecalSpot(Target, DecalRange)
    if Trace == nil then return {} end

    local Path = PickDecalPath(SourceMode)
    if Path == nil then return {} end

    return { MakeDecalEntry(Trace, Path) }
end

local function BuildScatteredPack(Target, SourceMode)
    local Result = {}
    local Count = math.random(DecalBatchMin, DecalBatchMax)

    for i = 1, Count do
        local Trace = FindDecalSpot(Target, DecalRange)
        if Trace ~= nil then
            local Path = PickDecalPath(SourceMode)
            if Path ~= nil then
                Result[#Result + 1] = MakeDecalEntry(Trace, Path)
            end
        end
    end

    return Result
end

local function BuildClusterPack(Target, SourceMode)
    local BaseTrace = FindDecalSpot(Target, DecalRange)
    if BaseTrace == nil then return {} end

    local Normal = BaseTrace.HitNormal
    local Ref = Vector(0, 0, 1)
    if math.abs(Normal.z) >= 0.9 then Ref = Vector(1, 0, 0) end

    local TangentA = Normal:Cross(Ref):GetNormalized()
    local TangentB = Normal:Cross(TangentA):GetNormalized()
    local Count = math.random(DecalClusterMin, DecalClusterMax)
    local MaxDistSqr = (DecalClusterRadius * 1.8) * (DecalClusterRadius * 1.8)
    local Result = {}

    for i = 1, Count do
        local AngleRad = math.Rand(0, math.pi * 2)
        local Radius = math.sqrt(math.random()) * DecalClusterRadius
        local Offset = TangentA * (math.cos(AngleRad) * Radius) + TangentB * (math.sin(AngleRad) * Radius)
        local Start = BaseTrace.HitPos + Normal * 14 + Offset

        local Trace = util.TraceLine({
            start  = Start,
            endpos = Start - Normal * 32,
            mask   = MASK_SOLID_BRUSHONLY
        })

        if Trace.Hit and not Trace.HitSky and not Trace.StartSolid
                and Trace.HitNormal:Dot(Normal) > 0.72
                and Trace.HitPos:DistToSqr(BaseTrace.HitPos) < MaxDistSqr then
            local Path = PickDecalPath(SourceMode)
            if Path ~= nil then
                Result[#Result + 1] = MakeDecalEntry(Trace, Path)
            end
        end
    end

    if #Result == 0 then
        local Path = PickDecalPath(SourceMode)
        if Path ~= nil then
            Result[1] = MakeDecalEntry(BaseTrace, Path)
        end
    end

    return Result
end

GMM_S.Anomaly.Decal = function()
    local Target = Core.GetRandomPlayerOrNil()
    if Target == nil then return end

    EnsureDecalLists()
    if #AllDecals == 0 then return end

    local SourceMode = Core.PickWeighted(SourceModes)
    local LayoutMode = Core.PickWeighted(LayoutModes)
    local Decals = {}

    if LayoutMode == 1 then
        Decals = BuildSingleDecal(Target, SourceMode)
    elseif LayoutMode == 2 then
        Decals = BuildScatteredPack(Target, SourceMode)
    else
        Decals = BuildClusterPack(Target, SourceMode)
    end

    if #Decals == 0 then
        Decals = BuildSingleDecal(Target, SourceMode)
    end
    if #Decals == 0 then return end

    SendDecalBatch(Decals)

    if GMM_S.Anomaly.CatchNear then
        GMM_S.Anomaly.CatchNear("Decal", Decals[1].Pos, 1200)
    end
end
