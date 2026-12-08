local Core = GMM_S.AnomalyCore

local SoundLevel        = 95
local SoundMinDist      = 250
local SoundMaxDist      = 900
local SoundSpread       = 35
local SoundWallPad      = 16
local SoundBehindChance = 0.5
local SoundStopAfter    = 60
local SoundEmitterModel = "models/props_junk/PopCan01a.mdl"

local function GetSoundPos(Target)
    local Aim = Target:GetAimVector()
    Aim.z = 0

    if Aim:LengthSqr() < 0.01 then
        Aim = Vector(1, 0, 0)
    else
        Aim:Normalize()
    end

    if math.random() < SoundBehindChance then Aim:Mul(-1) end

    local Dir = Aim:Angle()
    Dir.y = Dir.y + math.Rand(-SoundSpread, SoundSpread)

    local Eye   = Target:EyePos()
    local Start = Eye + Dir:Forward() * math.Rand(SoundMinDist, SoundMaxDist)

    local Trace = util.TraceLine({
        start  = Eye,
        endpos = Start,
        mask   = MASK_SOLID_BRUSHONLY
    })

    if Trace.Hit then return Trace.HitPos + Trace.HitNormal * SoundWallPad end

    return Start
end

local function CreateSoundEmitterOrNil(Pos)
    local Emitter = ents.Create("prop_dynamic")
    if not IsValid(Emitter) then return nil end

    Emitter:SetModel(SoundEmitterModel)
    Emitter:SetPos(Pos)
    Emitter:Spawn()
    Emitter:SetNoDraw(true)
    Emitter:SetNotSolid(true)
    Emitter:DrawShadow(false)

    return Emitter
end

GMM_S.Anomaly.PlaySound = function()
    local Target = Core.GetRandomPlayerOrNil()
    if Target == nil then return end

    local Pool
    if math.random() < 0.1 then
        Pool = GMM.Data.AnomalySounds.Rare
    else
        Pool = GMM.Data.AnomalySounds.Common
    end

    if Pool == nil or #Pool == 0 then
        print("[GMM] [WARN] ANOMALY SOUND POOL EMPTY!")
        return
    end

    local SoundPath = Pool[math.random(1, #Pool)]
    local Emitter = CreateSoundEmitterOrNil(GetSoundPos(Target))

    if Emitter == nil then
        print("[GMM] [ERROR] ANOMALY SOUND EMITTER FAILED! SOUND: " .. tostring(SoundPath))
        return
    end

    Emitter:EmitSound(SoundPath, SoundLevel, math.random(50, 150), math.Rand(0.3, 1), CHAN_AUTO)

    if GMM_S.Anomaly.CatchNear then
        GMM_S.Anomaly.CatchNear("PlaySound", Emitter:GetPos(), SoundMaxDist + 200)
    end

    local Life = SoundDuration(SoundPath)
    if Life <= 0 or Life > SoundStopAfter then
        Life = SoundStopAfter
    else
        Life = Life + 1
    end

    timer.Simple(Life, function()
        if not IsValid(Emitter) then return end

        Emitter:StopSound(SoundPath)
        Emitter:Remove()
    end)
end