--[[
	GOLU // L-KERNEL
	PATCH: ANOMALY_DECAL_CLIENT
	INTENT: SYNCHRONIZED DECAL RENDERING WITH SAFE MATERIAL UNHIDE
	STATUS: OPTIMIZED
	SIGNATURE: L-KERNEL
]]
--[[ ======================================================================
    GMM ANOMALY CLIENT: DECAL
    STRICT PURE LUA 5.1 ONLY.

    CLIENT
        GMM_C.Decal: ProcessedCount, LastBatch.
        net "gmm_Anomaly_Decal": RECEIVES SYNCED DECAL BATCH AND DRAWS IT
        THROUGH GMM.Func.RawDecalEx AFTER RESTORING HIDDEN DECAL MATERIALS.
====================================================================== ]]

local NetDecal = "gmm_Anomaly_Decal"

GMM_C = GMM_C or {}
GMM_C.Decal = GMM_C.Decal or { ProcessedCount = 0, LastBatch = 0 }

local D = GMM_C.Decal
local RestoredMats = {}

local function IsUsableDecalEntity(Ent)
    if Ent == nil or Ent == NULL then return false end
    local World = game.GetWorld()
    if Ent == World then return true end
    return IsValid(Ent)
end
local FallbackPaths = {
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/bugs_decal"
}

local function ResolveRawDecalEx()
    if GMM ~= nil and GMM.Func ~= nil and isfunction(GMM.Func.RawDecalEx) then
        return GMM.Func.RawDecalEx
    end
    if GMM ~= nil and isfunction(GMM.RawDecalEx) then
        return GMM.RawDecalEx
    end

    local Fn = util.DecalEx
    if not isfunction(Fn) then return nil end

    if debug ~= nil and debug.getupvalue ~= nil then
        for i = 1, 16 do
            local Name, Value = debug.getupvalue(Fn, i)
            if Name == nil then break end
            if Name == "OrigUtilDecalEx" and isfunction(Value) then
                return Value
            end
        end
    end

    return Fn
end

local RawDecalEx = ResolveRawDecalEx()

local function LoadDecalMaterial(Path)
    if not isstring(Path) or Path == "" then return nil, nil end

    local Mat = Material(Path)
    if Mat ~= nil and not Mat:IsError() then return Mat, Path end

    for i = 1, #FallbackPaths do
        local FallbackPath = FallbackPaths[i]
        local FallbackMat = Material(FallbackPath)
        if FallbackMat ~= nil and not FallbackMat:IsError() then
            return FallbackMat, FallbackPath
        end
    end

    return nil, nil
end

local function RestoreDecalMaterial(Path)
    local Mat, RealPath = LoadDecalMaterial(Path)
    if Mat == nil then return nil end

    local Flags = Mat:GetInt("$flags")
    local Alpha = Mat:GetFloat("$alpha")
    local HiddenFlag = (Flags ~= nil and bit.band(Flags, 4) ~= 0)
    local HiddenAlpha = (Alpha ~= nil and Alpha < 0.01)
    local NeedsRestore = HiddenFlag or HiddenAlpha

    if NeedsRestore then
        RestoredMats[RealPath] = true
        local NewFlags = Flags
        if Flags ~= nil then
            NewFlags = bit.band(Flags, bit.bnot(4))
            Mat:SetInt("$flags", NewFlags)
        end
        Mat:SetFloat("$alpha", 1)
        if Mat.SetMaterialVarFlag ~= nil and MATERIAL_VAR_NO_DRAW ~= nil then
            pcall(function() Mat:SetMaterialVarFlag(MATERIAL_VAR_NO_DRAW, false) end)
        end
        pcall(function() Mat:Recompute() end)
    end

    RestoredMats[RealPath] = true
    return Mat
end

net.Receive(NetDecal, function()
    local Count = math.Clamp(net.ReadUInt(6), 0, 40)
    local Batch = 0
    if not isfunction(RawDecalEx) then
        RawDecalEx = ResolveRawDecalEx()
    end

    for i = 1, Count do
        local Path = net.ReadString()
        local Pos = net.ReadVector()
        local Normal = net.ReadVector()
        local Width = net.ReadFloat()
        local Height = net.ReadFloat()
        local Ent = net.ReadEntity()

        if isfunction(RawDecalEx) then
            if not IsValid(Ent) then Ent = game.GetWorld() end
            if IsUsableDecalEntity(Ent) and Width > 0 and Height > 0 then
                local Mat = RestoreDecalMaterial(Path)
                if Mat ~= nil then
                    local Ok = pcall(RawDecalEx, Mat, Ent, Pos, Normal, Color(255, 255, 255, 255), Width, Height)
                    if Ok then
                        Batch = Batch + 1
                    end
                end
            end
        end
    end

    D.ProcessedCount = D.ProcessedCount + Batch
    D.LastBatch = Batch
end)
