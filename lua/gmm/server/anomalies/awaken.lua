--[[
    Garry's Mod Modification - Anomaly Module: Awaken (Haunted Living Props & Ragdolls)
    Pure Lua 5.1 ONLY (No GLua C-syntax, No continue)
    Strict ALL CAPS English logging: [GMM] [<STATUS>] <TEXT>
]]

local NetAwakenSync = "gmm_anomaly_awaken_sync"

util.AddNetworkString(NetAwakenSync)

local AwakenActiveList = {}

local AI_PEACEFUL   = 1
local AI_STALKER    = 2
local AI_AGGRESSIVE = 3

local AwakenRadius       = 1000
local PermanentChance    = 0.04
local HaloChance         = 0.50
local DefaultDurationMin = 22
local DefaultDurationMax = 48

local HaloColors = {
    [AI_PEACEFUL]   = { Color(80, 220, 255), Color(100, 255, 130), Color(230, 230, 240) },
    [AI_STALKER]    = { Color(240, 220, 50), Color(255, 170, 30), Color(190, 70, 255) },
    [AI_AGGRESSIVE] = { Color(255, 30, 30), Color(200, 0, 40), Color(255, 0, 90) }
}

local function CalculateTotalMass(Ent)
    local TotalMass = 0
    local PhysCount = Ent:GetPhysicsObjectCount()
    if PhysCount > 0 then
        for b = 0, PhysCount - 1 do
            local Phys = Ent:GetPhysicsObjectNum(b)
            if IsValid(Phys) then
                TotalMass = TotalMass + Phys:GetMass()
            end
        end
    else
        local Phys = Ent:GetPhysicsObject()
        if IsValid(Phys) then
            TotalMass = Phys:GetMass()
        end
    end

    return math.Clamp(TotalMass, 1, 4000)
end

local function AnalyzeRagdollBones(Ragdoll)
    local Bones = {
        Pelvis    = nil,
        Spine     = nil,
        Head      = nil,
        LeftHand  = nil,
        RightHand = nil,
        LeftFoot  = nil,
        RightFoot = nil,
        All       = {}
    }

    local PhysCount = Ragdoll:GetPhysicsObjectCount()
    for b = 0, PhysCount - 1 do
        local Phys = Ragdoll:GetPhysicsObjectNum(b)
        if IsValid(Phys) then
            table.insert(Bones.All, Phys)
            local BoneIndex = Ragdoll:TranslatePhysBoneToBone(b)
            local BoneName = string.lower(Ragdoll:GetBoneName(BoneIndex) or "")

            if string.find(BoneName, "head") or string.find(BoneName, "face") then
                Bones.Head = Phys
            elseif string.find(BoneName, "pelvis") or string.find(BoneName, "hip") or string.find(BoneName, "root") then
                Bones.Pelvis = Phys
            elseif string.find(BoneName, "spine") or string.find(BoneName, "chest") or string.find(BoneName, "torso") then
                if Bones.Spine == nil then Bones.Spine = Phys end
            elseif string.find(BoneName, "l.*hand") or string.find(BoneName, "l.*wrist") or string.find(BoneName, "leftarm") or string.find(BoneName, "l_hand") then
                Bones.LeftHand = Phys
            elseif string.find(BoneName, "r.*hand") or string.find(BoneName, "r.*wrist") or string.find(BoneName, "rightarm") or string.find(BoneName, "r_hand") then
                Bones.RightHand = Phys
            elseif string.find(BoneName, "l.*foot") or string.find(BoneName, "l.*toe") or string.find(BoneName, "l.*calf") or string.find(BoneName, "l_foot") then
                Bones.LeftFoot = Phys
            elseif string.find(BoneName, "r.*foot") or string.find(BoneName, "r.*toe") or string.find(BoneName, "r.*calf") or string.find(BoneName, "r_foot") then
                Bones.RightFoot = Phys
            end
        end
    end

    if Bones.Pelvis == nil and #Bones.All > 0 then Bones.Pelvis = Bones.All[1] end
    if Bones.Head == nil and #Bones.All > 2 then Bones.Head = Bones.All[#Bones.All] end
    if Bones.Spine == nil and #Bones.All > 1 then Bones.Spine = Bones.All[2] end

    if (Bones.LeftHand == nil or Bones.RightHand == nil) and #Bones.All >= 4 then
        for i = 1, #Bones.All do
            local Phys = Bones.All[i]
            if Phys ~= Bones.Pelvis and Phys ~= Bones.Head and Phys ~= Bones.Spine then
                if Bones.LeftHand == nil then
                    Bones.LeftHand = Phys
                elseif Bones.RightHand == nil and Phys ~= Bones.LeftHand then
                    Bones.RightHand = Phys
                end
            end
        end
    end

    return Bones
end

local function IsPlayerLookingAt(Ply, TargetPos, TargetEnt)
    local EyePos = Ply:EyePos()
    local AimVec = Ply:GetAimVector()
    local Dir    = (TargetPos - EyePos):GetNormalized()

    if AimVec:Dot(Dir) > 0.60 then
        local Trace = util.TraceLine({
            start  = EyePos,
            endpos = TargetPos,
            filter = Ply,
            mask   = MASK_VISIBLE
        })

        if not Trace.Hit or Trace.Entity == TargetEnt then
            return true
        end
    end

    return false
end

local function DetectPropShape(Ent)
    local Model = string.lower(Ent:GetModel() or "")

    if string.find(Model, "barrel") or string.find(Model, "can") or string.find(Model, "bottle")
            or string.find(Model, "keg") or string.find(Model, "drum") or string.find(Model, "pipe")
            or string.find(Model, "wheel") or string.find(Model, "tire") or string.find(Model, "gascan") then
        return "cylinder"
    end

    if string.find(Model, "ball") or string.find(Model, "globe") or string.find(Model, "melon")
            or string.find(Model, "orange") then
        return "sphere"
    end

    local Mins, Maxs = Ent:OBBMins(), Ent:OBBMaxs()
    local Dims = Maxs - Mins
    local X, Y, Z = math.abs(Dims.x), math.abs(Dims.y), math.abs(Dims.z)
    local MaxDim = math.max(X, Y, Z)

    if math.abs(X - Y) < (MaxDim * 0.18) and math.abs(X - Z) < (MaxDim * 0.18) then
        return "cube"
    end

    if (math.abs(X - Y) < (MaxDim * 0.2) and Z > 1.4 * math.min(X, Y))
            or (math.abs(X - Z) < (MaxDim * 0.2) and Y > 1.4 * math.min(X, Z))
            or (math.abs(Y - Z) < (MaxDim * 0.2) and X > 1.4 * math.min(Y, Z)) then
        return "cylinder"
    end

    return "general"
end

local function NetworkAwakenState(Ent, IsActive, HaloCol)
    net.Start(NetAwakenSync)
    net.WriteEntity(Ent)
    net.WriteBool(IsActive)
    if IsActive then
        net.WriteBool(HaloCol ~= nil)
        if HaloCol ~= nil then
            net.WriteUInt(HaloCol.r, 8)
            net.WriteUInt(HaloCol.g, 8)
            net.WriteUInt(HaloCol.b, 8)
        end
    end
    net.Broadcast()
end

local function FindNearestPlayer(Pos)
    local Players = player.GetAll()
    local Nearest = nil
    local MinDist = math.huge

    for i = 1, #Players do
        local Ply = Players[i]
        if IsValid(Ply) and Ply:Alive() and Ply:GetObserverMode() == OBS_MODE_NONE then
            local DistSqr = Ply:GetPos():DistToSqr(Pos)
            if DistSqr < MinDist then
                MinDist = DistSqr
                Nearest = Ply
            end
        end
    end

    return Nearest, MinDist
end

local function UnregisterAwakenedEntity(Ent)
    if not IsValid(Ent) and AwakenActiveList[Ent] == nil then return end

    AwakenActiveList[Ent] = nil

    if IsValid(Ent) then
        Ent.GMM_IsAwakened = nil
        NetworkAwakenState(Ent, false)

        local Pos = Ent:WorldSpaceCenter()
        sound.Play("physics/flesh/flesh_squishy_impact_hard1.wav", Pos, 60, math.random(70, 85), 0.4)
    end
end

local function RegisterAwakenedEntity(Ent)
    if not IsValid(Ent) then return end
    -- Guarantee strictly one soul per entity
    if Ent.GMM_IsAwakened == true or AwakenActiveList[Ent] ~= nil then return end

    local IsRagdoll = Ent:IsRagdoll() or Ent:GetClass() == "prop_ragdoll"
    local PhysCount = Ent:GetPhysicsObjectCount()
    local MainPhys  = Ent:GetPhysicsObject()

    if not IsRagdoll and not IsValid(MainPhys) then return end
    if IsRagdoll and PhysCount == 0 then return end

    -- AI Rarity: Aggressive is very rare (7%), Stalker (18%), Peaceful (75%)
    local AIRoll = math.random()
    local AIType = AI_PEACEFUL

    if AIRoll < 0.07 then
        AIType = AI_AGGRESSIVE
    elseif AIRoll < 0.25 then
        AIType = AI_STALKER
    else
        AIType = AI_PEACEFUL
    end

    local IsPermanent = (math.random() < PermanentChance)
    local LifeTime    = IsPermanent and -1 or math.Rand(DefaultDurationMin, DefaultDurationMax)

    local HaloCol = nil
    if math.random() < HaloChance then
        local Pal = HaloColors[AIType]
        HaloCol = Pal[math.random(#Pal)]
    end

    local ShapeType    = IsRagdoll and "ragdoll" or DetectPropShape(Ent)
    local RagdollStyle = math.random() < 0.5 and "crawl" or "stand"
    local RagdollBones = nil

    if IsRagdoll then
        RagdollBones = AnalyzeRagdollBones(Ent)
    end

    for b = 0, PhysCount - 1 do
        local SubPhys = Ent:GetPhysicsObjectNum(b)
        if IsValid(SubPhys) then
            SubPhys:Wake()
            SubPhys:EnableMotion(true)
        end
    end

    local TotalMass = CalculateTotalMass(Ent)
    local BaseHealth = IsRagdoll and 90 or 45
    local EntityHealth = math.Clamp(math.floor(BaseHealth + TotalMass * 0.7), 25, 1200)

    -- Flag immediately to seal this soul slot
    Ent.GMM_IsAwakened = true

    AwakenActiveList[Ent] = {
        Entity        = Ent,
        IsRagdoll     = IsRagdoll,
        RagdollBones  = RagdollBones,
        Shape         = ShapeType,
        AI            = AIType,
        RagdollStyle  = RagdollStyle,
        HaloColor     = HaloCol,
        Permanent     = IsPermanent,
        DieTime       = IsPermanent and -1 or (CurTime() + LifeTime),
        NextStep      = CurTime() + math.Rand(0.3, 0.7),
        NextTwitch    = CurTime() + math.Rand(1.0, 2.5),
        NextSound     = CurTime() + math.Rand(3.0, 7.0),
        NextDmg       = 0,
        SpeedMul      = math.Rand(0.85, 1.1),
        LocoCycle     = math.Rand(0, 6.28),
        WanderTarget  = Ent:GetPos() + Vector(math.Rand(-250, 250), math.Rand(-250, 250), 0),
        NextWander    = CurTime() + math.Rand(5, 9),
        SeenLastFrame = false,
        PainUntil     = 0,
        TotalMass     = TotalMass,
        Health        = EntityHealth,
        MaxHealth     = EntityHealth
    }

    NetworkAwakenState(Ent, true, HaloCol)
end

-- ----------------------------------------------------------------------
-- Физическое управление пропом
-- ----------------------------------------------------------------------

local function StepLivingProp(Data, DeltaTime)
    local Ent  = Data.Entity
    local Phys = Ent:GetPhysicsObject()
    if not IsValid(Phys) then return false end

    local PropPos = Ent:WorldSpaceCenter()
    local NearestPly, DistSqr = FindNearestPlayer(PropPos)

    if CurTime() < Data.PainUntil then
        Phys:Wake()
        return true
    end

    local TargetPos  = nil
    local IsFreezing = false
    local MoveSpeed  = 34 * Data.SpeedMul

    if Data.AI == AI_PEACEFUL then
        if CurTime() >= Data.NextWander then
            Data.NextWander   = CurTime() + math.Rand(6, 11)
            Data.WanderTarget = PropPos + Vector(math.Rand(-250, 250), math.Rand(-250, 250), 0)
        end
        TargetPos = Data.WanderTarget
        MoveSpeed = 26 * Data.SpeedMul

    elseif Data.AI == AI_STALKER then
        if IsValid(NearestPly) then
            local IsSeen = IsPlayerLookingAt(NearestPly, PropPos, Ent)

            if IsSeen then
                IsFreezing = true
                if not Data.SeenLastFrame then
                    sound.Play("doors/door_metal_thin_move1.wav", PropPos, 50, math.random(130, 160), 0.2)
                end
            else
                TargetPos = NearestPly:GetPos()
                MoveSpeed = 44 * Data.SpeedMul
            end

            Data.SeenLastFrame = IsSeen
        end

    elseif Data.AI == AI_AGGRESSIVE then
        if IsValid(NearestPly) then
            TargetPos = NearestPly:EyePos() - Vector(0, 0, 20)
            MoveSpeed = 52 * Data.SpeedMul

            if DistSqr < (70 * 70) and CurTime() >= Data.NextDmg then
                local Vel = Phys:GetVelocity():Length()
                if Vel > 30 then
                    Data.NextDmg = CurTime() + 1.2

                    local Mass = Data.TotalMass
                    local MassRatio = math.Clamp(Mass / 40, 0.25, 4.5)
                    local SpeedRatio = math.Clamp(Vel / 80, 0.4, 1.8)
                    local DamageAmount = math.floor(math.Clamp(8 * MassRatio * SpeedRatio, 3, 90))

                    local Dmg = DamageInfo()
                    Dmg:SetDamage(DamageAmount)
                    Dmg:SetDamageType(DMG_CRUSH)
                    Dmg:SetAttacker(Ent)
                    Dmg:SetInflictor(Ent)
                    NearestPly:TakeDamageInfo(Dmg)

                    local PushDir = (NearestPly:GetPos() - PropPos):GetNormalized()
                    NearestPly:SetVelocity(PushDir * math.Clamp(Mass * 1.6, 60, 420) + Vector(0, 0, 70))
                    util.ScreenShake(NearestPly:GetPos(), math.Clamp(Mass / 35, 1, 7), 18, 0.3, 180)

                    sound.Play("physics/body/body_medium_impact_hard" .. math.random(1, 4) .. ".wav", PropPos, 68, math.random(90, 110), 0.75)
                end
            end
        end
    end

    if IsFreezing then
        Phys:SetVelocity(Phys:GetVelocity() * 0.7)
        Phys:SetAngleVelocity(Phys:GetAngleVelocity() * 0.7)
        return true
    end

    if TargetPos == nil then return true end

    local MoveDir = (TargetPos - PropPos)
    MoveDir.z     = 0
    local DistToTgt = MoveDir:Length()

    if DistToTgt > 25 then
        MoveDir:Normalize()
    else
        return true
    end

    Phys:Wake()

    -- Неестественные конвульсивные подёргивания
    if CurTime() >= Data.NextTwitch then
        Data.NextTwitch = CurTime() + math.Rand(1.8, 3.5)
        Phys:AddAngleVelocity(VectorRand() * math.Rand(25, 60))
    end

    -- 1. Цилиндры и шары — неспешно катятся
    if Data.Shape == "cylinder" or Data.Shape == "sphere" then
        local TorqueAxis = Vector(0, 0, 1):Cross(MoveDir)
        local RollRate   = MoveSpeed * 1.8

        Phys:AddAngleVelocity(TorqueAxis * RollRate * DeltaTime * 18)
        Phys:AddVelocity(MoveDir * (MoveSpeed * 0.32) * DeltaTime * 18)

        local ObstacleTrace = util.TraceLine({
            start  = PropPos,
            endpos = PropPos + MoveDir * 25,
            filter = Ent,
            mask   = MASK_SOLID
        })

        if ObstacleTrace.Hit and ObstacleTrace.HitNormal.z < 0.6 then
            Phys:AddVelocity(Vector(0, 0, 75))
        end

        -- 2. Кубы — медленно переворачиваются
    elseif Data.Shape == "cube" then
        if CurTime() >= Data.NextStep then
            Data.NextStep = CurTime() + math.Rand(0.9, 1.5)

            local FlipAxis = Vector(0, 0, 1):Cross(MoveDir)
            local UpForce  = (Data.AI == AI_AGGRESSIVE) and 125 or 95

            Phys:AddVelocity(MoveDir * MoveSpeed * 1.05 + Vector(0, 0, UpForce))
            Phys:AddAngleVelocity(FlipAxis * math.Rand(140, 190) + VectorRand() * 20)

            sound.Play("physics/wood/wood_box_impact_soft" .. math.random(1, 3) .. ".wav", PropPos, 55, math.random(80, 100), 0.35)
        end

        -- 3. Обычные пропы — неестественно ползут и скребут по полу
    else
        if CurTime() >= Data.NextStep then
            Data.NextStep = CurTime() + math.Rand(0.7, 1.2)

            local HopUp = (Data.AI == AI_AGGRESSIVE) and 85 or 55
            Phys:AddVelocity(MoveDir * MoveSpeed + Vector(0, 0, HopUp))
            Phys:AddAngleVelocity(Vector(math.Rand(-35, 35), math.Rand(-35, 35), math.Rand(-35, 35)))

            sound.Play("physics/metal/metal_solid_impact_soft" .. math.random(1, 3) .. ".wav", PropPos, 50, math.random(75, 105), 0.25)
        end
    end

    local CurVel = Phys:GetVelocity()
    local MaxSpd = MoveSpeed * 1.4
    if CurVel:Length() > MaxSpd then
        Phys:SetVelocity(CurVel:GetNormalized() * MaxSpd)
    end

    if CurTime() >= Data.NextSound then
        Data.NextSound = CurTime() + math.Rand(6, 13)
        sound.Play("ambient/materials/scrape_rough_wood" .. math.random(1, 3) .. ".wav", PropPos, 52, math.random(55, 80), 0.35)
    end

    return true
end

-- ----------------------------------------------------------------------
-- Физическое управление рэгдоллом: Ползание и Ходьба
-- ----------------------------------------------------------------------

local function StepLivingRagdoll(Data, DeltaTime)
    local Ent = Data.Entity
    local PhysCount = Ent:GetPhysicsObjectCount()
    if PhysCount == 0 then return false end

    -- Пробуждаем абсолютно все физические кости
    for b = 0, PhysCount - 1 do
        local BonePhys = Ent:GetPhysicsObjectNum(b)
        if IsValid(BonePhys) then
            BonePhys:Wake()
        end
    end

    local Bones = Data.RagdollBones
    if Bones == nil or not IsValid(Bones.Pelvis) then
        Bones = AnalyzeRagdollBones(Ent)
        Data.RagdollBones = Bones
    end

    local PelvisPhys = Bones.Pelvis
    if not IsValid(PelvisPhys) then return false end

    local CenterPos = PelvisPhys:GetPos()
    local NearestPly, DistSqr = FindNearestPlayer(CenterPos)

    if CurTime() < Data.PainUntil then
        return true
    end

    local TargetPos  = nil
    local IsFreezing = false
    local MoveSpeed  = 30 * Data.SpeedMul

    if Data.AI == AI_PEACEFUL then
        if CurTime() >= Data.NextWander then
            Data.NextWander   = CurTime() + math.Rand(6, 12)
            Data.WanderTarget = CenterPos + Vector(math.Rand(-250, 250), math.Rand(-250, 250), 0)
        end
        TargetPos = Data.WanderTarget
        MoveSpeed = 24 * Data.SpeedMul

    elseif Data.AI == AI_STALKER then
        if IsValid(NearestPly) then
            local IsSeen = IsPlayerLookingAt(NearestPly, CenterPos, Ent)
            if IsSeen then
                IsFreezing = true
            else
                TargetPos = NearestPly:GetPos()
                MoveSpeed = 38 * Data.SpeedMul
            end
            Data.SeenLastFrame = IsSeen
        end

    elseif Data.AI == AI_AGGRESSIVE then
        if IsValid(NearestPly) then
            TargetPos = NearestPly:GetPos()
            MoveSpeed = 44 * Data.SpeedMul

            if DistSqr < (65 * 65) and CurTime() >= Data.NextDmg then
                Data.NextDmg = CurTime() + 1.2

                local Mass = Data.TotalMass
                local DamageAmount = math.floor(math.Clamp((Mass / 10) + math.random(4, 9), 5, 45))

                local Dmg = DamageInfo()
                Dmg:SetDamage(DamageAmount)
                Dmg:SetDamageType(DMG_SLASH)
                Dmg:SetAttacker(Ent)
                Dmg:SetInflictor(Ent)
                NearestPly:TakeDamageInfo(Dmg)

                local PushDir = (NearestPly:GetPos() - CenterPos):GetNormalized()
                NearestPly:SetVelocity(PushDir * 140 + Vector(0, 0, 50))

                sound.Play("npc/zombie/claw_strike" .. math.random(1, 3) .. ".wav", CenterPos, 68, math.random(80, 100), 0.75)
            end
        end
    end

    if IsFreezing then
        for b = 0, PhysCount - 1 do
            local BonePhys = Ent:GetPhysicsObjectNum(b)
            if IsValid(BonePhys) then
                BonePhys:SetVelocity(BonePhys:GetVelocity() * 0.75)
            end
        end
        return true
    end

    -- Жуткое слежение головы за взглядом ближайшего игрока
    if IsValid(Bones.Head) and IsValid(NearestPly) then
        local EyePos = NearestPly:EyePos()
        local HeadPos = Bones.Head:GetPos()
        local LookAngle = (EyePos - HeadPos):Angle()
        local CurrentAngle = Bones.Head:GetAngles()
        local DiffAngle = (LookAngle - CurrentAngle)
        DiffAngle:Normalize()

        local HeadSpring = Vector(DiffAngle.p, DiffAngle.y, DiffAngle.r) * 2.8
        Bones.Head:AddAngleVelocity(HeadSpring - Bones.Head:GetAngleVelocity() * 0.4)
    end

    -- Случайные неестественные спазмы тела (ARG-эффект сломанного тела)
    if CurTime() >= Data.NextTwitch then
        Data.NextTwitch = CurTime() + math.Rand(1.6, 3.2)
        local RandomBoneIdx = math.random(0, PhysCount - 1)
        local TwitchBone = Ent:GetPhysicsObjectNum(RandomBoneIdx)
        if IsValid(TwitchBone) then
            TwitchBone:AddVelocity(VectorRand() * math.Rand(25, 55))
            TwitchBone:AddAngleVelocity(VectorRand() * math.Rand(40, 90))
        end
    end

    if TargetPos == nil then return true end

    local MoveDir = (TargetPos - CenterPos)
    MoveDir.z     = 0
    if MoveDir:Length() > 25 then
        MoveDir:Normalize()
    else
        return true
    end

    local SpinePhys = Bones.Spine
    local RightDir  = MoveDir:Cross(Vector(0, 0, 1)):GetNormalized()

    -- 1. СТИЛЬ: ПОЛЗТИ (Руки поочерёдно тянутся вперёд, цепляются и подтягивают тело)
    if Data.RagdollStyle == "crawl" then
        Data.LocoCycle = Data.LocoCycle + DeltaTime * 2.8
        local Cycle = Data.LocoCycle

        local LeftPhase  = math.sin(Cycle)
        local RightPhase = math.sin(Cycle + math.pi)

        -- Удержание таза близко к полу
        local GroundTrace = util.TraceLine({
            start  = CenterPos,
            endpos = CenterPos - Vector(0, 0, 35),
            filter = Ent,
            mask   = MASK_SOLID_BRUSHONLY
        })

        if GroundTrace.Hit then
            local HeightDiff = 12 - (GroundTrace.Fraction * 35)
            PelvisPhys:AddVelocity(Vector(0, 0, HeightDiff * 10 - PelvisPhys:GetVelocity().z * 0.4))
        end

        -- Левая рука: гребок вперед и подтягивание
        if IsValid(Bones.LeftHand) then
            Bones.LeftHand:Wake()
            if LeftPhase > 0 then
                local ReachPos = CenterPos + MoveDir * 36 - RightDir * 22 + Vector(0, 0, 6)
                local ReachForce = (ReachPos - Bones.LeftHand:GetPos()) * 5
                Bones.LeftHand:AddVelocity(ReachForce)
            else
                Bones.LeftHand:AddVelocity(-MoveDir * 38 - Vector(0, 0, 12))
                PelvisPhys:AddVelocity(MoveDir * (MoveSpeed * 0.65) + Vector(0, 0, 6))
                if IsValid(SpinePhys) then
                    SpinePhys:AddVelocity(MoveDir * (MoveSpeed * 0.55))
                end
            end
        else
            PelvisPhys:AddVelocity(MoveDir * (MoveSpeed * 0.5) + Vector(0, 0, 6))
        end

        -- Правая рука: противоположный гребок
        if IsValid(Bones.RightHand) then
            Bones.RightHand:Wake()
            if RightPhase > 0 then
                local ReachPos = CenterPos + MoveDir * 36 + RightDir * 22 + Vector(0, 0, 6)
                local ReachForce = (ReachPos - Bones.RightHand:GetPos()) * 5
                Bones.RightHand:AddVelocity(ReachForce)
            else
                Bones.RightHand:AddVelocity(-MoveDir * 38 - Vector(0, 0, 12))
                PelvisPhys:AddVelocity(MoveDir * (MoveSpeed * 0.65) + Vector(0, 0, 6))
                if IsValid(SpinePhys) then
                    SpinePhys:AddVelocity(MoveDir * (MoveSpeed * 0.55))
                end
            end
        end

        -- Ноги волочатся по полу
        if IsValid(Bones.LeftFoot) then
            Bones.LeftFoot:Wake()
            Bones.LeftFoot:AddVelocity(-MoveDir * 8)
        end
        if IsValid(Bones.RightFoot) then
            Bones.RightFoot:Wake()
            Bones.RightFoot:AddVelocity(-MoveDir * 8)
        end

        if math.sin(Cycle * 2) > 0.94 and CurTime() >= Data.NextStep then
            Data.NextStep = CurTime() + 0.48
            sound.Play("physics/body/body_medium_scrape" .. math.random(1, 3) .. ".wav", CenterPos, 54, math.random(80, 100), 0.4)
        end

        -- 2. СТИЛЬ: ХОДИТЬ (Жуткая походка марионетки, переставляющей ноги)
    else
        Data.LocoCycle = Data.LocoCycle + DeltaTime * 3.4
        local Cycle = Data.LocoCycle

        local FloorTrace = util.TraceLine({
            start  = CenterPos,
            endpos = CenterPos - Vector(0, 0, 75),
            filter = Ent,
            mask   = MASK_SOLID_BRUSHONLY
        })

        local StandingHeight = 42
        local CurrentHeight  = FloorTrace.Hit and (FloorTrace.Fraction * 75) or 42
        local HeightDiff     = StandingHeight - CurrentHeight

        if FloorTrace.Hit then
            local LiftForce = HeightDiff * 18 - PelvisPhys:GetVelocity().z * 0.4
            PelvisPhys:AddVelocity(Vector(0, 0, LiftForce))
        end

        -- Удержание вертикальной осанки марионетки
        local UpVec = Vector(0, 0, 1)
        local PelvisTilt = PelvisPhys:GetAngles():Up():Cross(UpVec)
        PelvisPhys:AddAngleVelocity(PelvisTilt * 28 - PelvisPhys:GetAngleVelocity() * 0.35)

        if IsValid(SpinePhys) then
            local SpineTilt = SpinePhys:GetAngles():Up():Cross(UpVec)
            SpinePhys:AddAngleVelocity(SpineTilt * 24 - SpinePhys:GetAngleVelocity() * 0.35)
        end

        PelvisPhys:AddVelocity(MoveDir * (MoveSpeed * 0.55))

        local LeftFootPhase  = math.sin(Cycle)
        local RightFootPhase = math.sin(Cycle + math.pi)

        -- Шаг левой ноги
        if IsValid(Bones.LeftFoot) then
            Bones.LeftFoot:Wake()
            if LeftFootPhase > 0 then
                Bones.LeftFoot:AddVelocity(MoveDir * 32 + Vector(0, 0, 14))
            else
                Bones.LeftFoot:AddVelocity(-MoveDir * 28 - Vector(0, 0, 10))
            end
        end

        -- Шаг правой ноги
        if IsValid(Bones.RightFoot) then
            Bones.RightFoot:Wake()
            if RightFootPhase > 0 then
                Bones.RightFoot:AddVelocity(MoveDir * 32 + Vector(0, 0, 14))
            else
                Bones.RightFoot:AddVelocity(-MoveDir * 28 - Vector(0, 0, 10))
            end
        end

        -- Руки висят и покачиваются в такт шагам
        if IsValid(Bones.LeftHand) then
            Bones.LeftHand:Wake()
            Bones.LeftHand:AddVelocity(-MoveDir * (LeftFootPhase * 16) - RightDir * 8)
        end
        if IsValid(Bones.RightHand) then
            Bones.RightHand:Wake()
            Bones.RightHand:AddVelocity(MoveDir * (LeftFootPhase * 16) + RightDir * 8)
        end

        if math.abs(LeftFootPhase) > 0.94 and CurTime() >= Data.NextStep then
            Data.NextStep = CurTime() + 0.44
            sound.Play("npc/footsteps/softshoe_generic" .. math.random(1, 6) .. ".wav", CenterPos, 56, math.random(80, 100), 0.45)
        end
    end

    if CurTime() >= Data.NextSound then
        Data.NextSound = CurTime() + math.Rand(7, 14)
        sound.Play("ambient/voices/cough" .. math.random(1, 4) .. ".wav", CenterPos, 52, math.random(55, 75), 0.35)
    end

    return true
end

-- ----------------------------------------------------------------------
-- Реакция на урон и получение боли
-- ----------------------------------------------------------------------

hook.Add("EntityTakeDamage", "gmm_anomaly_awaken_damage", function(Target, DmgInfo)
    local Data = AwakenActiveList[Target]
    if Data == nil then return end

    local Attacker = DmgInfo:GetAttacker()
    local ForceDir = DmgInfo:GetDamageForce():GetNormalized()

    if ForceDir:LengthSqr() < 0.1 then
        ForceDir = VectorRand()
    end

    Data.Health    = Data.Health - DmgInfo:GetDamage()
    Data.PainUntil = CurTime() + math.Rand(0.6, 1.1)

    local Center = Target:WorldSpaceCenter()

    if Data.Health <= 0 then
        sound.Play("ambient/energy/spark" .. math.random(1, 4) .. ".wav", Center, 68, math.random(70, 85), 0.8)

        local FX = EffectData()
        FX:SetOrigin(Center)
        FX:SetMagnitude(1)
        FX:SetScale(0.8)
        util.Effect("Sparks", FX, true, true)

        UnregisterAwakenedEntity(Target)
        return
    end

    if Data.IsRagdoll then
        sound.Play("npc/stalker/stalker_screech" .. math.random(1, 4) .. ".wav", Center, 68, math.random(110, 130), 0.7)
    else
        sound.Play("physics/metal/metal_box_strain" .. math.random(1, 3) .. ".wav", Center, 62, math.random(85, 115), 0.65)
    end

    local PhysCount = Target:GetPhysicsObjectCount()
    for b = 0, PhysCount - 1 do
        local BPhys = Target:GetPhysicsObjectNum(b)
        if IsValid(BPhys) then
            BPhys:Wake()
            BPhys:AddVelocity(ForceDir * math.Rand(50, 100) + Vector(0, 0, 30))
        end
    end

    if Data.AI == AI_PEACEFUL and IsValid(Attacker) then
        Data.WanderTarget = Center + (Center - Attacker:GetPos()):GetNormalized() * 350
    elseif Data.AI == AI_AGGRESSIVE and IsValid(Attacker) then
        Data.PainUntil = CurTime() + 0.35
    end
end)

-- ----------------------------------------------------------------------
-- Главный серверный цикл обновления
-- ----------------------------------------------------------------------

local LastTickTime = CurTime()

hook.Add("Think", "gmm_anomaly_awaken_think", function()
    local Now = CurTime()
    local DeltaTime = math.min(Now - LastTickTime, 0.1)
    LastTickTime = Now

    for Ent, Data in pairs(AwakenActiveList) do
        local Alive = true

        if not IsValid(Ent) then
            Alive = false
        elseif not Data.Permanent and Now >= Data.DieTime then
            Alive = false
        else
            if Data.IsRagdoll then
                Alive = StepLivingRagdoll(Data, DeltaTime)
            else
                Alive = StepLivingProp(Data, DeltaTime)
            end
        end

        if not Alive then
            UnregisterAwakenedEntity(Ent)
        end
    end
end)

hook.Add("EntityRemoved", "gmm_anomaly_awaken_entity_removed", function(Ent)
    if AwakenActiveList[Ent] ~= nil then
        UnregisterAwakenedEntity(Ent)
    end
end)

-- ----------------------------------------------------------------------
-- Точка запуска аномалии (Строго 1 душа за вызов)
-- ----------------------------------------------------------------------

GMM_S = GMM_S or {}
GMM_S.Anomaly = GMM_S.Anomaly or {}

GMM_S.Anomaly.Awaken = function()
    local Players = player.GetAll()
    local AlivePlayers = {}

    for i = 1, #Players do
        local Ply = Players[i]
        if IsValid(Ply) and Ply:Alive() then
            AlivePlayers[#AlivePlayers + 1] = Ply
        end
    end

    if #AlivePlayers == 0 then return end
    local TargetPly = AlivePlayers[math.random(#AlivePlayers)]
    local CenterPos = TargetPly:GetPos()

    local Candidates = {}
    local FoundEnts  = ents.FindInSphere(CenterPos, AwakenRadius)

    for i = 1, #FoundEnts do
        local Ent = FoundEnts[i]
        -- Строгая проверка: сущность ещё не имеет души и не захвачена игроком физганом
        if IsValid(Ent) and not Ent.GMM_IsAwakened and AwakenActiveList[Ent] == nil and not Ent:IsPlayerHolding() then
            local Class = Ent:GetClass()
            if Class == "prop_physics" or Class == "prop_physics_multiplayer" or Class == "prop_ragdoll" then
                Candidates[#Candidates + 1] = Ent
            end
        end
    end

    if #Candidates == 0 then return end

    -- Выбираем строго один случайный проп/рэгдолл для вселения души
    local PickedEnt = Candidates[math.random(#Candidates)]
    RegisterAwakenedEntity(PickedEnt)

    local Pos = PickedEnt:WorldSpaceCenter()
    sound.Play("ambient/energy/spark" .. math.random(1, 4) .. ".wav", Pos, 60, math.random(80, 110), 0.5)

    local SparkFX = EffectData()
    SparkFX:SetOrigin(Pos)
    SparkFX:SetMagnitude(1)
    SparkFX:SetScale(0.5)
    util.Effect("Sparks", SparkFX, true, true)

    if GMM_S.Anomaly.CatchNear then
        GMM_S.Anomaly.CatchNear("Awaken", CenterPos, AwakenRadius)
    end
end