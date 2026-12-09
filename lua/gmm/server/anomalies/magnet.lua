local Core = GMM_S.AnomalyCore
local NetMagnet = "gmm_Anomaly_Magnet"

util.AddNetworkString(NetMagnet)
util.AddNetworkString("gmm_AnomalyDiscovered")

local MagnetNextId = 1

local MagnetSpawnMinDist  = 1200
local MagnetSpawnMaxDist  = 2600
local MagnetStrengthMin   = 140
local MagnetStrengthMax   = 620
local MagnetRadiusMin     = 500
local MagnetRadiusMax     = 1100
local MagnetDurationMin   = 7.0
local MagnetDurationMax   = 14.0
local MagnetTickRate      = 0.05
local MagnetPushPropMul   = 1.2
local MagnetPushPlyMul    = 0.6
local MagnetCooldownMin   = 35
local MagnetCooldownMax   = 60
local MagnetNextAllowed   = 0

local function CanStudyAnomalies()
    if GMM ~= nil and GMM.Func ~= nil and isfunction(GMM.Func.CoreCompleted) then
        local Completed = GMM.Func.CoreCompleted()
        if not Completed then
            return false
        end
    end
    return true
end

local function AwardMagnetAnomaly()
    if not CanStudyAnomalies() then return end

    if GMM_S and GMM_S.Anomaly and isfunction(GMM_S.Anomaly.CatchAll) then
        GMM_S.Anomaly.CatchAll("Magnet")
    end

    net.Start("gmm_AnomalyDiscovered")
    net.WriteString("Magnet")
    net.Broadcast()
end

local function GetMagnetSpawnPos(Center)
    local MinDistSqr = MagnetSpawnMinDist * MagnetSpawnMinDist

    for i = 1, 35 do
        local Rad  = math.rad(math.random(0, 359))
        local Dist = math.Rand(MagnetSpawnMinDist, MagnetSpawnMaxDist)

        local TargetX = Center.x + math.cos(Rad) * Dist
        local TargetY = Center.y + math.sin(Rad) * Dist
        local StartZ  = Center.z + 300

        -- Прощупываем пол в найденном секторе
        local DownTrace = util.TraceLine({
            start  = Vector(TargetX, TargetY, StartZ),
            endpos = Vector(TargetX, TargetY, StartZ - 1200),
            mask   = MASK_SOLID_BRUSHONLY
        })

        if DownTrace.Hit and not DownTrace.StartSolid then
            local FloorPos = DownTrace.HitPos
            local HoverPos = FloorPos + Vector(0, 0, math.Rand(100, 180))

            if HoverPos:DistToSqr(Center) >= MinDistSqr then
                if util.IsInWorld(HoverPos) and (Core == nil or not Core.IsInSolid(HoverPos)) then
                    -- Проверяем, что шар не упирается в потолок
                    local CeilingTrace = util.TraceLine({
                        start  = FloorPos + Vector(0, 0, 10),
                        endpos = HoverPos + Vector(0, 0, 40),
                        mask   = MASK_SOLID_BRUSHONLY
                    })

                    if not CeilingTrace.Hit then
                        return HoverPos
                    end
                end
            end
        end
    end

    return nil
end

GMM_S.Anomaly.Magnet = function()
    if CurTime() < MagnetNextAllowed then return end

    local Target = Core.GetRandomPlayerOrNil()
    if Target == nil then return end

    local Pos = GetMagnetSpawnPos(Target:GetPos())
    if Pos == nil then
        -- Если подходящая дистанция заблокирована геометрией, пробуем снова чуть позже
        MagnetNextAllowed = CurTime() + 6
        return
    end

    MagnetNextAllowed = CurTime() + math.Rand(MagnetCooldownMin, MagnetCooldownMax)

    local MagnetId = MagnetNextId
    MagnetNextId   = MagnetNextId + 1

    local IsSuper = (math.random(1, 100) <= 8)

    local Power     = 0
    local IsAttract = true
    local Strength  = 0
    local Radius    = 0
    local Duration  = 0

    if IsSuper then
        Power     = 3.5
        IsAttract = true
        Strength  = math.Rand(2200, 3600)
        Radius    = math.Rand(2200, 3400)
        Duration  = math.Rand(11.0, 16.0)

        sound.Play("ambient/levels/citadel/portal_beam_shoot5.wav", Pos, 115, 60, 1)
        sound.Play("ambient/machines/teleport3.wav", Pos, 105, 75, 1)
        util.ScreenShake(Pos, 14, 8, 2.5, Radius)
    else
        Power     = math.random() ^ 2.4
        IsAttract = (math.random() < 0.65)
        Strength  = MagnetStrengthMin + (MagnetStrengthMax - MagnetStrengthMin) * Power
        Radius    = MagnetRadiusMin + (MagnetRadiusMax - MagnetRadiusMin) * Power
        Duration  = MagnetDurationMin + (MagnetDurationMax - MagnetDurationMin) * Power

        sound.Play("ambient/machines/teleport1.wav", Pos, 95, IsAttract and 80 or 120, 1)
    end

    local RadiusSqr = Radius * Radius
    local TimerName = "gmm_Anomaly_Magnet_" .. MagnetId

    AwardMagnetAnomaly()

    net.Start(NetMagnet)
    net.WriteUInt(MagnetId, 32)
    net.WriteBool(true)
    net.WriteVector(Pos)
    net.WriteFloat(Radius)
    net.WriteFloat(Duration)
    net.WriteBool(IsAttract)
    net.WriteFloat(Power)
    net.Broadcast()

    timer.Create(TimerName, MagnetTickRate, math.floor(Duration / MagnetTickRate), function()
        local Props = GMM_S.Func and GMM_S.Func.GetPhysicsProps() or ents.FindByClass("prop_physics*")

        for i = 1, #Props do
            local Prop = Props[i]
            if IsValid(Prop) then
                local PropPos = Prop:GetPos()
                local DistSqr = PropPos:DistToSqr(Pos)

                if DistSqr < RadiusSqr and DistSqr > 64 then
                    local Phys = Core.GetMovablePhysOrNil(Prop)
                    if Phys ~= nil then
                        local Dist   = math.sqrt(DistSqr)
                        local Factor = 1.0 - (Dist / Radius)
                        local Dir    = (Pos - PropPos):GetNormalized()

                        if not IsAttract then
                            Dir = Dir * -1
                        end

                        Phys:Wake()
                        local Force = Dir * (Strength * Factor * MagnetPushPropMul * MagnetTickRate)
                        Phys:AddVelocity(Force)
                    end
                end
            end
        end

        local Players = player.GetAll()
        for i = 1, #Players do
            local Ply = Players[i]
            if IsValid(Ply) and Ply:Alive() and Ply:GetMoveType() == MOVETYPE_WALK then
                local PlyPos  = Ply:GetPos() + Vector(0, 0, 32)
                local DistSqr = PlyPos:DistToSqr(Pos)

                if DistSqr < RadiusSqr and DistSqr > 64 then
                    local Dist   = math.sqrt(DistSqr)
                    local Factor = 1.0 - (Dist / Radius)
                    local Dir    = (Pos - PlyPos):GetNormalized()

                    if not IsAttract then
                        Dir = Dir * -1
                    end

                    Ply:SetVelocity(Dir * (Strength * Factor * MagnetPushPlyMul * MagnetTickRate))
                    AwardMagnetAnomaly()
                end
            end
        end
    end)

    timer.Simple(Duration, function()
        timer.Remove(TimerName)

        if IsSuper then
            sound.Play("ambient/explosions/explode_4.wav", Pos, 110, 85, 1)
            sound.Play("ambient/levels/labs/electric_explosion1.wav", Pos, 100, 70, 1)
            util.ScreenShake(Pos, 22, 12, 1.8, Radius)
        else
            sound.Play("ambient/levels/labs/electric_explosion1.wav", Pos, 90, math.random(85, 115), 1)
        end

        AwardMagnetAnomaly()

        net.Start(NetMagnet)
        net.WriteUInt(MagnetId, 32)
        net.WriteBool(false)
        net.Broadcast()
    end)
end