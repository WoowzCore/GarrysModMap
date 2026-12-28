--[[
	GOLU // L-KERNEL
	PATCH: ANOMALY_WORLDBRUSH_CLIENT
	INTENT: SYNCHRONIZED FAKE WORLD BRUSH RENDERING WITH ARBITRARY SHAPES, SOURCE UV, LIGHTMAPPED-LIKE LIGHTING AND DISAPPEAR ANIMATION
	STATUS: OPTIMIZED
	SIGNATURE: L-KERNEL
]]
--[[ ======================================================================
    GMM ANOMALY CLIENT: WORLD BRUSH
    STRICT PURE LUA 5.1 ONLY.

    CLIENT
        GMM_C.WorldBrush: List of active synchronized fake brush entries.
        net "gmm_Anomaly_WorldBrush": ADDS A PROTRUSION ENTRY.
        PostDrawOpaqueRenderables "gmm_anomaly_worldbrush_draw": RENDERS
        PROCEDURAL CONVEX SHAPES (BOX, TAPERED, PYRAMID, PRISM) WITH
        MATERIAL TEXTURE, SOURCE WALL UV TRANSFORM, FACE LIGHTING,
        NO BACKFACE CULLING AND RETRACT/FADE DISAPPEAR ANIMATION.
====================================================================== ]]

local NetWorldBrush = "gmm_Anomaly_WorldBrush"
local FallbackMaterial = "dev/dev_measuregeneric01"

GMM_C = GMM_C or {}
GMM_C.WorldBrush = GMM_C.WorldBrush or { List = {} }

local W = GMM_C.WorldBrush
W.List = W.List or {}

local MatCache = {}
local MaterialIndex = 0
local FadeTime = 3.0
local FallbackCandidates = nil

local function Clamp(Value, MinValue, MaxValue)
    if Value < MinValue then return MinValue end
    if Value > MaxValue then return MaxValue end
    return Value
end
local StaticFallbackMaterials = {
    "brick/brickwall001a",
    "brick/brickwall004a",
    "concrete/concretewall001a",
    "concrete/concretewall004a",
    "plaster/plasterwall001a",
    "plaster/plasterwall002a"
}

local function NormalizeMaterialPath(Path)
    if not isstring(Path) or Path == "" then return nil end
    local Clean = string.gsub(Path, "\\", "/")
    Clean = string.gsub(Clean, "^materials/", "")
    Clean = string.gsub(Clean, "%.vmt$", "")
    if Clean == "" then return nil end
    return Clean
end

local function IsRejectedMaterial(Path)
    if not isstring(Path) or Path == "" then return true end
    local Lower = string.lower(Path)
    if string.find(Lower, "nodraw", 1, true) then return true end
    if string.find(Lower, "skybox", 1, true) then return true end
    if string.find(Lower, "toolstexture", 1, true) then return true end
    if string.find(Lower, "tools/tools", 1, true) then return true end
    if string.find(Lower, "dev/", 1, true) then return true end
    return false
end

local function IsMaterialUsable(Path)
    if not isstring(Path) or Path == "" then return false end
    local Mat = Material(Path)
    return Mat ~= nil and not Mat:IsError()
end

local function IsUsableSurfaceMaterial(Path)
    return Path ~= nil and not IsRejectedMaterial(Path) and IsMaterialUsable(Path)
end

local function EnsureFallbackCandidates()
    if FallbackCandidates ~= nil then return FallbackCandidates end

    local Out = {}
    local Seen = {}

    local function Add(Mat)
        local Clean = NormalizeMaterialPath(Mat)
        if not IsUsableSurfaceMaterial(Clean) then return end
        local Lower = string.lower(Clean)
        if Seen[Lower] then return end
        Seen[Lower] = true
        Out[#Out + 1] = Clean
    end

    local World = game.GetWorld()
    if World ~= nil and World ~= NULL then
        local Ok, Mats = pcall(function() return World:GetMaterials() end)
        if Ok and Mats ~= nil then
            for i = 1, #Mats do Add(Mats[i]) end
        end
    end

    for i = 1, #StaticFallbackMaterials do
        Add(StaticFallbackMaterials[i])
    end

    FallbackCandidates = Out
    return Out
end

local function PickFallbackMaterial()
    local Candidates = EnsureFallbackCandidates()
    if #Candidates == 0 then return FallbackMaterial end
    return Candidates[math.random(#Candidates)]
end

local SolidTraceMask = bit.bor(CONTENTS_SOLID, CONTENTS_MOVEABLE, CONTENTS_WINDOW, CONTENTS_MONSTER, CONTENTS_GRATE)

local function IsWaterTrace(Trace)
    if Trace == nil then return false end
    if Trace.HitWater then return true end
    local Ent = Trace.HitEntity
    if Ent ~= nil and Ent ~= NULL and IsValid(Ent) then
        local Class = string.lower(Ent:GetClass())
        if string.find(Class, "water", 1, true) then return true end
    end
    return false
end

local function TraceMaterialFromResult(Trace)
    if Trace == nil or not Trace.Hit or Trace.HitSky or IsWaterTrace(Trace) then return nil end
    local Ent = Trace.HitEntity
    if Ent ~= nil and Ent ~= NULL and IsValid(Ent) then
        local Stored = NormalizeMaterialPath(Ent:GetNWString("GMMWorldBrushMat", ""))
        if IsUsableSurfaceMaterial(Stored) then return Stored end
    end
    if Trace.HitPos ~= nil and Trace.Fraction > 0 then
        if isstring(Trace.HitTexture) and Trace.HitTexture ~= "" then
            return NormalizeMaterialPath(Trace.HitTexture)
        end
    end
    return nil
end

local function TraceSurfaceMaterial(Pos, Normal)
    local StartPos = Pos + Normal * 14
    local EndPos = Pos - Normal * 18
    local Trace = util.TraceLine({
        start  = StartPos,
        endpos = EndPos,
        mask   = SolidTraceMask,
        filter = player.GetAll()
    })
    return TraceMaterialFromResult(Trace)
end

local function TraceFarSurfaceMaterial(Pos, Normal, Depth)
    local Point = Pos + Normal * Depth
    local StartPos = Point - Normal * 14
    local EndPos = Point + Normal * 18
    local Trace = util.TraceLine({
        start  = StartPos,
        endpos = EndPos,
        mask   = SolidTraceMask,
        filter = player.GetAll()
    })
    return TraceMaterialFromResult(Trace)
end

local function ResolveEntryMaterial(Path, Pos, Normal, Depth)
    local Traced = TraceSurfaceMaterial(Pos, Normal)
    if IsUsableSurfaceMaterial(Traced) then
        return Traced
    end

    local Clean = NormalizeMaterialPath(Path)
    if IsUsableSurfaceMaterial(Clean) then
        return Clean
    end

    local FarTraced = TraceFarSurfaceMaterial(Pos, Normal, Depth)
    if IsUsableSurfaceMaterial(FarTraced) then
        return FarTraced
    end

    return PickFallbackMaterial()
end

local function SanitizeTextureName(Name)
    if not isstring(Name) then return nil end
    local Clean = string.gsub(Name, "\\", "/")
    Clean = string.gsub(Clean, "^materials/", "")
    Clean = string.gsub(Clean, "%.vtf$", "")
    Clean = string.gsub(Clean, "%.vmt$", "")
    if Clean == "" then return nil end
    return Clean
end

local function IsFiniteNumber(Value)
    return type(Value) == "number" and Value == Value
            and Value ~= math.huge and Value ~= -math.huge
end

local function ReadTextureTransform(Mat)
    if Mat == nil then return nil end

    local Ok, Fields = pcall(function()
        local Matrix = Mat:GetMatrix("$basetexturetransform")
        if Matrix == nil then return nil end
        return {
            Matrix:GetField(0, 0), Matrix:GetField(0, 1),
            Matrix:GetField(1, 0), Matrix:GetField(1, 1),
            Matrix:GetField(0, 3), Matrix:GetField(1, 3)
        }
    end)
    if not Ok or Fields == nil then return nil end

    for i = 1, 6 do
        if not IsFiniteNumber(Fields[i]) then return nil end
    end

    local M00, M01, M10, M11 = Fields[1], Fields[2], Fields[3], Fields[4]
    local TX, TY = Fields[5], Fields[6]
    local Det = M00 * M11 - M01 * M10
    if math.abs(Det) < 0.0001 then return nil end
    local ScaleNorm = math.abs(M00) + math.abs(M01) + math.abs(M10) + math.abs(M11)
    if ScaleNorm < 0.001 or ScaleNorm > 64 then return nil end
    if math.abs(TX) > 64 or math.abs(TY) > 64 then return nil end

    return { M00, M01, M10, M11, TX, TY }
end

local function BuildMaterialInfo(Path)
    local BaseMat = Material(Path)
    if BaseMat == nil or BaseMat:IsError() then
        BaseMat = Material(FallbackMaterial)
    end
    if BaseMat == nil or BaseMat:IsError() then
        BaseMat = nil
    end

    local TexName = nil
    local TexW = 128
    local TexH = 128
    local UVTransform = ReadTextureTransform(BaseMat)

    if BaseMat ~= nil then
        local Tex = nil
        pcall(function() Tex = BaseMat:GetTexture("$basetexture") end)
        if Tex == nil then
            pcall(function() Tex = BaseMat:GetTexture("$basetexture2") end)
        end
        if Tex ~= nil and not Tex:IsError() then
            pcall(function() TexName = SanitizeTextureName(Tex:GetName()) end)
            local OkW, WTex = pcall(function() return Tex:Width() end)
            if OkW and WTex ~= nil and WTex > 0 then TexW = WTex end
            local OkH, HTex = pcall(function() return Tex:Height() end)
            if OkH and HTex ~= nil and HTex > 0 then TexH = HTex end
        end
        if TexName == nil then
            local OkS, Str = pcall(function() return BaseMat:GetString("$basetexture") end)
            if OkS then TexName = SanitizeTextureName(Str) end
        end
    end

    local Info = nil
    if TexName ~= nil then
        MaterialIndex = MaterialIndex + 1
        local MatName = "gmm_anomaly_worldbrush_" .. MaterialIndex
        local Mat = CreateMaterial(MatName, "UnlitGeneric", {
            ["$basetexture"] = TexName,
            ["$vertexcolor"] = 1,
            ["$vertexalpha"] = 1,
            ["$translucent"] = 1,
            ["$nolod"] = 1
        })
        if Mat ~= nil and not Mat:IsError() then
            Info = {
                Mat         = Mat,
                TexW        = TexW,
                TexH        = TexH,
                UVScaleU    = 4 / TexW,
                UVScaleV    = 4 / TexH,
                UVTransform = UVTransform
            }
        end
    end

    if Info == nil then
        Info = {
            Mat         = BaseMat or Material(FallbackMaterial),
            TexW        = 128,
            TexH        = 128,
            UVScaleU    = 4 / 128,
            UVScaleV    = 4 / 128,
            UVTransform = UVTransform
        }
    end

    return Info
end

local function GetBrushMaterial(Path)
    if not isstring(Path) or Path == "" then Path = FallbackMaterial end
    local Cached = MatCache[Path]
    if Cached ~= nil then return Cached end
    local Info = BuildMaterialInfo(Path)
    MatCache[Path] = Info
    return Info
end

local function BuildBasis(Normal)
    local Right = Normal:Cross(Vector(0, 0, 1))
    if Right:LengthSqr() < 0.001 then
        Right = Normal:Cross(Vector(1, 0, 0))
    end
    Right = Right:GetNormalized()
    local Up = Right:Cross(Normal):GetNormalized()
    return Right, Up
end

local function BuildRolledBasis(Normal, Roll)
    local Right, Up = BuildBasis(Normal)
    if Roll == nil or Roll == 0 then return Right, Up end
    local C = math.cos(Roll)
    local S = math.sin(Roll)
    local NewRight = Right * C + Up * S
    local NewUp = Right * (-S) + Up * C
    return NewRight:GetNormalized(), NewUp:GetNormalized()
end

local function ProjectUV(Pos, FaceNormal, Info)
    local AbsX = math.abs(FaceNormal.x)
    local AbsY = math.abs(FaceNormal.y)
    local AbsZ = math.abs(FaceNormal.z)
    local U
    local V

    if AbsZ >= AbsX and AbsZ >= AbsY then
        U = Pos.x
        V = Pos.y
    elseif AbsX >= AbsY then
        U = Pos.y
        V = -Pos.z
    else
        U = Pos.x
        V = -Pos.z
    end

    U = U * Info.UVScaleU
    V = V * Info.UVScaleV

    local Transform = Info.UVTransform
    if Transform ~= nil then
        local OrigU = U
        local OrigV = V
        U = OrigU * Transform[1] + OrigV * Transform[2] + Transform[5]
        V = OrigU * Transform[3] + OrigV * Transform[4] + Transform[6]
    end

    return U, V
end

local function ComputePointLight(Pos, Normal)
    local Light = render.ComputeLighting(Pos, Normal)
    if Light == nil then return 255, 255, 255 end
    local R = Clamp(math.floor(Light.x * 255), 0, 255)
    local G = Clamp(math.floor(Light.y * 255), 0, 255)
    local B = Clamp(math.floor(Light.z * 255), 0, 255)
    return R, G, B
end

local function EmitLitVertex(Pos, FaceNormal, Info, R, G, B, A)
    local U, V = ProjectUV(Pos, FaceNormal, Info)
    mesh.Position(Pos)
    mesh.Normal(FaceNormal)
    mesh.TexCoord(0, U, V)
    mesh.Color(R, G, B, A)
    mesh.AdvanceVertex()
end

local function EmitTriangle(A, B, C, FaceNormal, Info, CR, CG, CB, CA)
    local Winding = (B - A):Cross(C - A):Dot(FaceNormal)
    if Winding > 0 then
        B, C = C, B
    end

    EmitLitVertex(A, FaceNormal, Info, CR, CG, CB, CA)
    EmitLitVertex(B, FaceNormal, Info, CR, CG, CB, CA)
    EmitLitVertex(C, FaceNormal, Info, CR, CG, CB, CA)
end

local function ToWorld(X, Y, Z, Right, Up, Normal, Base)
    return Base + Right * X + Up * Y + Normal * Z
end

local function ComputeFaceNormal(Verts)
    local Count = #Verts
    local NX, NY, NZ = 0, 0, 0
    for i = 1, Count do
        local A = Verts[i]
        local B = Verts[i % Count + 1]
        NX = NX + (A.y - B.y) * (A.z + B.z)
        NY = NY + (A.z - B.z) * (A.x + B.x)
        NZ = NZ + (A.x - B.x) * (A.y + B.y)
    end
    local Normal = Vector(NX, NY, NZ)
    if Normal:LengthSqr() < 0.000001 then return nil end
    return Normal:GetNormalized()
end

local function DrawProtrusion(Entry, Right, Up, Info, Fade, Now)
    local Ease = Fade * Fade * (3 - 2 * Fade)
    local DepthScale = Ease * Ease
    local SizeScale = math.sqrt(Fade)
    local Collapse = 1 - Fade
    local Jitter = Collapse * 4

    local Offset = Right * (math.sin(Now * 38 + Entry.Pos.x * 0.07) * Jitter)
            + Up * (math.cos(Now * 31 + Entry.Pos.y * 0.05) * Jitter * 0.6)

    local Base = Entry.Pos + Offset
    local Normal = Entry.Normal
    local Width = math.max(0.1, Entry.W * SizeScale)
    local Height = math.max(0.1, Entry.H * SizeScale)
    local Depth = math.max(0.05, Entry.D * DepthScale)
    local HalfW = Width * 0.5
    local HalfH = Height * 0.5
    local Kind = Entry.Kind or 1
    local TaperX = Clamp(Entry.TaperX or 1, 0.01, 2)
    local TaperY = Clamp(Entry.TaperY or 1, 0.01, 2)
    local ShiftX = Clamp(Entry.ShiftX or 0, -1.5, 1.5)
    local ShiftY = Clamp(Entry.ShiftY or 0, -1.5, 1.5)
    local Sides = Clamp(math.floor(Entry.Sides or 4), 5, 12)
    local Alpha = Clamp(math.floor(Fade * 255), 0, 255)

    local Faces = {}
    local function AddFace(Points)
        local World = {}
        for i = 1, #Points do
            local P = Points[i]
            World[i] = ToWorld(P[1], P[2], P[3], Right, Up, Normal, Base)
        end
        Faces[#Faces + 1] = World
    end

    if Kind == 3 then
        local b0 = {-HalfW, -HalfH, 0}
        local b1 = {HalfW, -HalfH, 0}
        local b2 = {HalfW, HalfH, 0}
        local b3 = {-HalfW, HalfH, 0}
        local Apex = {ShiftX * Width, ShiftY * Height, Depth}
        AddFace({b0, b1, b2, b3})
        AddFace({b0, b1, Apex})
        AddFace({b1, b2, Apex})
        AddFace({b2, b3, Apex})
        AddFace({b3, b0, Apex})
    elseif Kind == 4 then
        local Back = {}
        local Front = {}
        for i = 0, Sides - 1 do
            local Ang = (i / Sides) * math.pi * 2
            local Cx = math.cos(Ang)
            local Sy = math.sin(Ang)
            Back[#Back + 1] = {Cx * HalfW, Sy * HalfH, 0}
            Front[#Front + 1] = {
                Cx * HalfW * TaperX + ShiftX * Width,
                Sy * HalfH * TaperY + ShiftY * Height,
                Depth
            }
        end
        AddFace(Back)
        AddFace(Front)
        for i = 1, Sides do
            local j = (i % Sides) + 1
            AddFace({Back[i], Back[j], Front[j], Front[i]})
        end
    elseif Kind == 5 then
        local Seed = Entry.Seed or 1
        local function Fract(Value)
            return Value - math.floor(Value)
        end
        local Signs = {{-1, -1}, {1, -1}, {1, 1}, {-1, 1}}
        local Back = {}
        local Front = {}
        for i = 1, 4 do
            local SXSign = Signs[i][1]
            local SYSign = Signs[i][2]
            local J1 = (Fract(math.sin(Seed * 12.9898 + i * 78.233) * 43758.5453) - 0.5) * 0.55
            local J2 = (Fract(math.sin(Seed * 39.346 + i * 11.135) * 24634.6345) - 0.5) * 0.55
            Back[i] = {SXSign * HalfW, SYSign * HalfH, 0}
            Front[i] = {
                SXSign * HalfW * TaperX * (1 + J1) + ShiftX * Width + J1 * HalfW * 0.35,
                SYSign * HalfH * TaperY * (1 + J2) + ShiftY * Height + J2 * HalfH * 0.35,
                Depth
            }
        end
        AddFace({Back[1], Back[2], Back[3], Back[4]})
        AddFace({Front[1], Front[2], Front[3], Front[4]})
        AddFace({Back[1], Back[2], Front[2], Front[1]})
        AddFace({Back[2], Back[3], Front[3], Front[2]})
        AddFace({Back[3], Back[4], Front[4], Front[3]})
        AddFace({Back[4], Back[1], Front[1], Front[4]})
    else
        local FX = HalfW * TaperX
        local FY = HalfH * TaperY
        local OX = ShiftX * Width
        local OY = ShiftY * Height
        local b0 = {-HalfW, -HalfH, 0}
        local b1 = {HalfW, -HalfH, 0}
        local b2 = {HalfW, HalfH, 0}
        local b3 = {-HalfW, HalfH, 0}
        local f0 = {-FX + OX, -FY + OY, Depth}
        local f1 = {FX + OX, -FY + OY, Depth}
        local f2 = {FX + OX, FY + OY, Depth}
        local f3 = {-FX + OX, FY + OY, Depth}
        AddFace({b0, b1, b2, b3})
        AddFace({f0, f1, f2, f3})
        AddFace({b0, b1, f1, f0})
        AddFace({b1, b2, f2, f1})
        AddFace({b2, b3, f3, f2})
        AddFace({b3, b0, f0, f3})
    end

    local InteriorCenter = Vector(0, 0, 0)
    local VertCount = 0
    for i = 1, #Faces do
        local Verts = Faces[i]
        for j = 1, #Verts do
            InteriorCenter = InteriorCenter + Verts[j]
            VertCount = VertCount + 1
        end
    end
    if VertCount > 0 then
        InteriorCenter = InteriorCenter * (1 / VertCount)
    else
        InteriorCenter = Base + Normal * (Depth * 0.5)
    end

    local FaceData = {}
    local TotalTris = 0

    for i = 1, #Faces do
        local Verts = Faces[i]
        local FaceNormal = ComputeFaceNormal(Verts)
        if FaceNormal ~= nil then
            local FaceCenter = Vector(0, 0, 0)
            for j = 1, #Verts do
                FaceCenter = FaceCenter + Verts[j]
            end
            FaceCenter = FaceCenter * (1 / #Verts)
            if FaceNormal:Dot(FaceCenter - InteriorCenter) < 0 then
                FaceNormal = FaceNormal * (-1)
            end
            FaceData[#FaceData + 1] = {
                Verts  = Verts,
                Normal = FaceNormal,
                Center = FaceCenter
            }
            TotalTris = TotalTris + (#Verts - 2)
        end
    end

    if TotalTris <= 0 then return end

    local LightCenter = Base + Normal * (Depth * 0.5)
    local R, G, B = ComputePointLight(LightCenter, Normal)

    render.SetMaterial(Info.Mat)
    mesh.Begin(MATERIAL_TRIANGLES, TotalTris)

    for i = 1, #FaceData do
        local Face = FaceData[i]
        local Verts = Face.Verts
        for j = 2, #Verts - 1 do
            EmitTriangle(Verts[1], Verts[j], Verts[j + 1], Face.Normal, Info, R, G, B, Alpha)
        end
    end

    mesh.End()
end

net.Receive(NetWorldBrush, function()
    local Kind = net.ReadUInt(8)
    local Pos = net.ReadVector()
    local Normal = net.ReadVector()
    local Width = net.ReadFloat()
    local Height = net.ReadFloat()
    local Depth = net.ReadFloat()
    local Mat = net.ReadString()
    local Duration = net.ReadFloat()
    local Roll = net.ReadFloat()
    local TaperX = net.ReadFloat()
    local TaperY = net.ReadFloat()
    local ShiftX = net.ReadFloat()
    local ShiftY = net.ReadFloat()
    local Sides = net.ReadUInt(8)
    local Seed = net.ReadUInt(8)

    if Normal:LengthSqr() < 0.001 then return end
    if Width <= 0 or Height <= 0 or Depth <= 0 then return end

    Normal = Normal:GetNormalized()

    local Entry = {
        Kind    = Kind,
        Pos     = Pos,
        Normal  = Normal,
        W       = Width,
        H       = Height,
        D       = Depth,
        Mat     = ResolveEntryMaterial(Mat, Pos, Normal, Depth),
        EndTime = CurTime() + math.max(Duration, 0.1),
        Roll    = Roll,
        TaperX  = TaperX,
        TaperY  = TaperY,
        ShiftX  = ShiftX,
        ShiftY  = ShiftY,
        Sides   = Sides,
        Seed    = Seed
    }

    W.List[#W.List + 1] = Entry

    while #W.List > 256 do
        table.remove(W.List, 1)
    end
end)

hook.Add("PostDrawOpaqueRenderables", "gmm_anomaly_worldbrush_draw", function(Depth, Sky, Sky3D)
    if Depth or Sky or Sky3D then return end

    local List = W.List
    if #List == 0 then return end

    local Now = CurTime()
    for i = #List, 1, -1 do
        if Now >= List[i].EndTime then
            table.remove(List, i)
        end
    end

    if #List == 0 then return end

    render.SetColorModulation(1, 1, 1)
    render.SetBlend(1)

    for i = 1, #List do
        local Entry = List[i]
        local Remaining = Entry.EndTime - Now
        local Fade = 1
        if Remaining < FadeTime then
            Fade = Clamp(Remaining / FadeTime, 0, 1)
        end
        local Right, Up = BuildRolledBasis(Entry.Normal, Entry.Roll or 0)
        local Info = GetBrushMaterial(Entry.Mat)
        render.SetBlend(Fade)
        DrawProtrusion(Entry, Right, Up, Info, Fade, Now)
    end

    render.SetBlend(1)
end)

hook.Add("PostCleanupMap", "gmm_anomaly_worldbrush_cleanup", function()
    for i = #W.List, 1, -1 do
        W.List[i] = nil
    end
end)

hook.Add("ShutDown", "gmm_anomaly_worldbrush_shutdown", function()
    for i = #W.List, 1, -1 do
        W.List[i] = nil
    end
end)
