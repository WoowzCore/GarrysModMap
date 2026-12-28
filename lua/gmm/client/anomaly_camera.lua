--[[
	GOLU // L-KERNEL
	PATCH: ANOMALY_CAMERA_CLIENT
	INTENT: CLIENT-SIDE CAMERA MANIPULATION FOR MILD AND STRONG VARIANTS
	STATUS: OPTIMIZED
	SIGNATURE: L-KERNEL
]]
--[[ ======================================================================
    GMM ANOMALY CLIENT: CAMERA
    STRICT PURE LUA 5.1 ONLY.

    CLIENT
        GMM_C.Camera: ACTIVE STATE, MODE, STRENGTH, FOCUS AND OFFSETS.
        net "gmm_Anomaly_Camera": STARTS SYNCHRONIZED CAMERA MANIPULATION.
        CreateMove "gmm_anomaly_camera": APPLIES ROTATIONS; MILD VARIANTS CAN
        BE RESISTED BY MOUSE INPUT, STRONG VARIANTS LOCK THE VIEW, MODE 6
        CONTINUOUSLY TRACKS THE FOCUS ENTITY EVERY TICK.
====================================================================== ]]

local NetCamera = "gmm_Anomaly_Camera"

GMM_C = GMM_C or {}
GMM_C.Camera = GMM_C.Camera or {}

local C = GMM_C.Camera

C.Active = false
C.Mode = 0
C.Strength = 1
C.Duration = 0
C.StartTime = 0
C.EndTime = 0
C.Value1 = 0
C.Value2 = 0
C.Seed = 0
C.FocusPos = Vector(0, 0, 0)
C.FocusEnt = nil
C.Initialized = false
C.BasePitch = 0
C.BaseYaw = 0
C.OffsetPitch = 0
C.OffsetYaw = 0
C.SnapIndex = -1
C.SnapPitch = 0
C.SnapYaw = 0
C.LastOffsetPitch = 0
C.LastOffsetYaw = 0
C.LastOutPitch = 0
C.LastOutYaw = 0
C.PrevRawPitch = nil
C.PrevRawYaw = nil
C.LastTick = 0
C.RemovePending = false

local function NormalizePitch(Pitch)
    if Pitch > 89 then return 89 end
    if Pitch < -89 then return -89 end
    return Pitch
end

local function AngleDiff(A, B)
    return math.NormalizeAngle(A - B)
end

local function PseudoRandom(Seed, Index)
    local Value = math.sin(Seed * 12.9898 + Index * 78.233) * 43758.5453
    return Value - math.floor(Value)
end

local function ClampOffset(Value, Target)
    if Target >= 0 then
        if Value < 0 then return 0 end
        if Value > Target then return Target end
    else
        if Value > 0 then return 0 end
        if Value < Target then return Target end
    end
    return Value
end

local function ResetMotion()
    C.Initialized = false
    C.OffsetPitch = 0
    C.OffsetYaw = 0
    C.SnapIndex = -1
    C.SnapPitch = 0
    C.SnapYaw = 0
    C.PrevRawPitch = nil
    C.PrevRawYaw = nil
end

local function ClearCamera(RemoveOffset)
    C.Active = false
    C.Mode = 0
    C.Initialized = false
    C.PrevRawPitch = nil
    C.PrevRawYaw = nil
    if RemoveOffset then
        C.LastOffsetPitch = 0
        C.LastOffsetYaw = 0
        C.RemovePending = false
    end
end

local function ResetAllCamera()
    C.Active = false
    C.Mode = 0
    ResetMotion()
    if C.LastOffsetPitch ~= 0 or C.LastOffsetYaw ~= 0 then
        C.RemovePending = true
    end
end

net.Receive(NetCamera, function()
    C.Mode = net.ReadUInt(8)
    C.Strength = net.ReadUInt(8)
    C.Duration = net.ReadFloat()
    C.FocusPos = net.ReadVector()
    C.FocusEnt = net.ReadEntity()
    C.Value1 = net.ReadFloat()
    C.Value2 = net.ReadFloat()
    C.Seed = net.ReadFloat()

    if not IsValid(C.FocusEnt) or C.FocusEnt == game.GetWorld() then C.FocusEnt = nil end

    C.Active = true
    C.StartTime = CurTime()
    C.EndTime = C.StartTime + math.max(C.Duration, 0.1)
    C.LastTick = C.StartTime
    C.RemovePending = false
    ResetMotion()
end)

hook.Add("CreateMove", "gmm_anomaly_camera", function(Cmd)
    if not C.Active then
        if C.RemovePending then
            local CmdAng = Cmd:GetViewAngles()
            local RawPitch = NormalizePitch(CmdAng.p - C.LastOffsetPitch)
            local RawYaw = math.NormalizeAngle(CmdAng.y - C.LastOffsetYaw)
            Cmd:SetViewAngles(Angle(RawPitch, RawYaw, CmdAng.r))
            C.LastOffsetPitch = 0
            C.LastOffsetYaw = 0
            C.RemovePending = false
        end
        return
    end

    local Ply = LocalPlayer()
    if not IsValid(Ply) or not Ply:Alive() then
        ClearCamera(true)
        return
    end

    local Now = CurTime()
    local CmdAng = Cmd:GetViewAngles()
    local RawPitch = NormalizePitch(CmdAng.p - C.LastOffsetPitch)
    local RawYaw = math.NormalizeAngle(CmdAng.y - C.LastOffsetYaw)

    if Now >= C.EndTime then
        local FinalPitch = RawPitch
        local FinalYaw = RawYaw
        if C.Initialized then
            FinalPitch = C.LastOutPitch
            FinalYaw = C.LastOutYaw
        end
        Cmd:SetViewAngles(Angle(FinalPitch, FinalYaw, CmdAng.r))
        ClearCamera(true)
        return
    end

    if not C.Initialized then
        C.Initialized = true
        C.BasePitch = RawPitch
        C.BaseYaw = RawYaw
        C.LastOutPitch = RawPitch
        C.LastOutYaw = RawYaw
        C.PrevRawPitch = RawPitch
        C.PrevRawYaw = RawYaw
        C.LastTick = Now
    end

    local UserPitch = 0
    local UserYaw = 0
    if C.PrevRawPitch ~= nil then
        UserPitch = RawPitch - C.PrevRawPitch
        UserYaw = AngleDiff(RawYaw, C.PrevRawYaw)
    end
    C.PrevRawPitch = RawPitch
    C.PrevRawYaw = RawYaw

    local Dt = Now - C.LastTick
    if Dt < 0 or Dt > 0.1 then Dt = 0.016 end
    C.LastTick = Now

    local Elapsed = Now - C.StartTime
    local Progress = math.Clamp(Elapsed / math.max(C.Duration, 0.01), 0, 1)
    local IsStrong = C.Strength == 2
    local Mode = C.Mode
    local TargetPitch = 0
    local TargetYaw = 0
    local DirectFocus = false

    if Mode == 1 then
        local Appear = math.min(Elapsed / 0.25, 1)
        TargetYaw = C.Value1 * Appear
        TargetPitch = C.Value2 * Appear
    elseif Mode == 2 then
        local Smooth = Progress * Progress * (3 - 2 * Progress)
        TargetYaw = C.Value1 * Smooth
        TargetPitch = C.Value2 * Smooth
    elseif Mode == 3 or Mode == 6 then
        local FocusPos = C.FocusPos
        if IsValid(C.FocusEnt) and C.FocusEnt ~= game.GetWorld() then
            local Ok, Center = pcall(function() return C.FocusEnt:WorldSpaceCenter() end)
            if Ok and Center ~= nil then
                FocusPos = Center
                C.FocusPos = Center
            end
        end

        local Dir = FocusPos - Ply:EyePos()
        if Dir:LengthSqr() > 1 then
            local Horiz = math.sqrt(Dir.x * Dir.x + Dir.y * Dir.y)
            local DesiredPitch = NormalizePitch(-math.deg(math.atan2(Dir.z, Horiz)))
            local DesiredYaw = math.deg(math.atan2(Dir.y, Dir.x))
            if IsStrong or Mode == 6 then
                TargetPitch = DesiredPitch
                TargetYaw = DesiredYaw
                DirectFocus = true
            else
                TargetPitch = NormalizePitch(DesiredPitch - RawPitch)
                TargetYaw = AngleDiff(DesiredYaw, RawYaw)
            end
        end
    elseif Mode == 4 then
        TargetYaw = C.Value1 * Elapsed
        TargetPitch = C.Value2 * math.sin(Elapsed * 2.6)
    elseif Mode == 5 then
        local Interval = math.max(C.Value1, 0.05)
        local Index = math.floor(Elapsed / Interval)
        if Index ~= C.SnapIndex then
            C.SnapIndex = Index
            local R1 = PseudoRandom(C.Seed, Index * 2 + 1)
            local R2 = PseudoRandom(C.Seed, Index * 2 + 2)
            local YawMag = C.Value2 * (0.55 + R1 * 0.75)
            local PitchMag = C.Value2 * 0.55 * (0.55 + R2 * 0.75)
            if R1 < 0.5 then YawMag = -YawMag end
            if R2 < 0.5 then PitchMag = -PitchMag end
            C.SnapYaw = YawMag
            C.SnapPitch = PitchMag
            if not IsStrong then
                C.OffsetYaw = C.SnapYaw
                C.OffsetPitch = C.SnapPitch
            end
        end
        TargetYaw = C.SnapYaw
        TargetPitch = C.SnapPitch
    end

    local OutPitch
    local OutYaw

    if IsStrong or Mode == 6 then
        if DirectFocus then
            OutPitch = TargetPitch
            OutYaw = TargetYaw
        else
            OutPitch = C.BasePitch + TargetPitch
            OutYaw = C.BaseYaw + TargetYaw
        end
    else
        if Mode == 4 then
            local Pull = math.min(Dt * 4.0, 1)
            C.OffsetYaw = C.OffsetYaw + (TargetYaw - C.OffsetYaw) * Pull - UserYaw * 0.95
            C.OffsetPitch = C.OffsetPitch + (TargetPitch - C.OffsetPitch) * Pull - UserPitch * 0.95
        elseif Mode == 5 then
            C.OffsetYaw = ClampOffset(C.OffsetYaw - UserYaw * 0.9, TargetYaw)
            C.OffsetPitch = ClampOffset(C.OffsetPitch - UserPitch * 0.9, TargetPitch)
        else
            C.OffsetYaw = C.OffsetYaw - UserYaw * 0.9
            C.OffsetPitch = C.OffsetPitch - UserPitch * 0.9
            local Pull = math.min(Dt * 2.5, 1)
            C.OffsetYaw = C.OffsetYaw + (TargetYaw - C.OffsetYaw) * Pull
            C.OffsetPitch = C.OffsetPitch + (TargetPitch - C.OffsetPitch) * Pull
            C.OffsetYaw = ClampOffset(C.OffsetYaw, TargetYaw)
            C.OffsetPitch = ClampOffset(C.OffsetPitch, TargetPitch)
        end
        OutPitch = RawPitch + C.OffsetPitch
        OutYaw = RawYaw + C.OffsetYaw
    end

    OutPitch = NormalizePitch(OutPitch)
    OutYaw = math.NormalizeAngle(OutYaw)

    C.LastOutPitch = OutPitch
    C.LastOutYaw = OutYaw
    Cmd:SetViewAngles(Angle(OutPitch, OutYaw, CmdAng.r))
    C.LastOffsetPitch = OutPitch - RawPitch
    C.LastOffsetYaw = AngleDiff(OutYaw, RawYaw)
end)

hook.Add("PostCleanupMap", "gmm_anomaly_camera_cleanup", ResetAllCamera)
hook.Add("ShutDown", "gmm_anomaly_camera_shutdown", ResetAllCamera)
