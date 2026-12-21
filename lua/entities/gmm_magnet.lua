AddCSLuaFile()

ENT.Type      = "anim"
ENT.Base      = "base_anim"
ENT.PrintName = "P0LAR1TY C0RE"
ENT.Author    = "Woowz11"
ENT.Category  = "GMM"
ENT.Spawnable = GMM.Func.DoEntitiesUnlock()

ENT.Information = "Сердце полярности в форме шара: оно не столько притягивает вещи, сколько\n" ..
        "напоминает им, что они не должны стоять на месте.\n" ..
        "Вокруг него всё начинает кружить, пока равновесие не станет невыносимым,\n" ..
        "а затем отпускает — иногда слишком резко.\n\n" ..
        "У сердца есть сон, резонанс, притяжение, заряд, отталкивание и нечто, что\n" ..
        "не попадёт ни в один перечень. Один и тот же шар может быть спокойным\n" ..
        "и невыносимым в зависимости от того, как долго ты рядом.\n" ..
        "Говорят, в момент отказа оно на миг перестаёт быть шаром. Смотреть на этот миг не советуют."

ENT.GMMFreezeImmune = true

-- ----------------------------------------------------------------------
-- Конфигурация и константы
-- ----------------------------------------------------------------------

local CoreModel = "models/xqm/rails/gumball_1.mdl"

local PHASE_SLEEP     = 0
local PHASE_RESONANCE = 1
local PHASE_ATTRACT   = 2
local PHASE_CHARGE    = 3
local PHASE_REPEL     = 4
local PHASE_ERRATIC   = 5

-- Радиусы магнитного поля (Уменьшены для компактности комнат)
local FieldBaseRadius   = 380
local FieldMaxRadius    = 520

-- Орбита аккреционного диска (Синхронизирована с визуальными кольцами)
local DiscOrbitRadius   = 110
local DiscTargetSpeed   = 165
local DiscVerticalTight = 8.5

-- Подвеска ховерборда
local HoverTargetHeight = 105
local HoverRayLength    = 170
local HoverSpringK      = 15.0
local HoverDamperC      = 2.4
local HoverMaxUpVel     = 220
local HoverMaxDownVel   = -260
local HoverGravityDrop  = 500

-- Горизонтальное отталкивание от стен
local WallCushionReach  = 75
local WallPushForce     = 340

-- Молекулярная кристаллическая решетка
local AtomBondMaxDist    = 400
local AtomBondMaxDistSqr = AtomBondMaxDist * AtomBondMaxDist
local AtomEquilibrium    = 195
local AtomSpringForce    = 14.0
local AtomDamping        = 2.2

local PhysTickInterval  = 0.05
local MaxAffectedProps  = 32

local SoundHum     = "ambient/energy/electric_loop.wav"
local SoundZap     = "ambient/energy/zap1.wav"
local SoundCharge  = "weapons/physcannon/physcannon_charge.wav"
local SoundDisch   = "weapons/physcannon/energy_sing_explosion2.wav"

local WallSensors = {
    Vector( 1.000,  0.000, 0),
    Vector(-1.000,  0.000, 0),
    Vector( 0.000,  1.000, 0),
    Vector( 0.000, -1.000, 0),
    Vector( 0.707,  0.707, 0),
    Vector(-0.707,  0.707, 0),
    Vector( 0.707, -0.707, 0),
    Vector(-0.707, -0.707, 0)
}

-- ----------------------------------------------------------------------
-- Network Vars
-- ----------------------------------------------------------------------

function ENT:SetupDataTables()
    self:NetworkVar("Int",   0, "Phase")
    self:NetworkVar("Float", 0, "FieldRadius")
    self:NetworkVar("Float", 1, "FieldPower")
end

-- ----------------------------------------------------------------------
-- Серверная часть
-- ----------------------------------------------------------------------

if SERVER then
    GMM_S = GMM_S or {}
    GMM_S.ActiveMagnets = GMM_S.ActiveMagnets or {}

    local function RegisterMagnet(Ent)
        for i = 1, #GMM_S.ActiveMagnets do
            if GMM_S.ActiveMagnets[i] == Ent then return end
        end
        GMM_S.ActiveMagnets[#GMM_S.ActiveMagnets + 1] = Ent
    end

    local function UnregisterMagnet(Ent)
        for i = #GMM_S.ActiveMagnets, 1, -1 do
            if GMM_S.ActiveMagnets[i] == Ent or not IsValid(GMM_S.ActiveMagnets[i]) then
                table.remove(GMM_S.ActiveMagnets, i)
            end
        end
    end

    local function CheckLineOfSight(StartPos, TargetEnt, EndPos)
        local Trace = util.TraceLine({
            start  = StartPos,
            endpos = EndPos,
            filter = TargetEnt,
            mask   = MASK_SOLID_BRUSHONLY
        })
        return not Trace.Hit
    end

    function ENT:Initialize()
        self:SetModel(CoreModel)
        self:PhysicsInit(SOLID_VPHYSICS)
        self:SetMoveType(MOVETYPE_VPHYSICS)
        self:SetSolid(SOLID_VPHYSICS)
        self:SetUseType(SIMPLE_USE)

        local Phys = self:GetPhysicsObject()
        if IsValid(Phys) then
            Phys:SetMass(28)
            Phys:EnableGravity(false)
            Phys:SetDamping(0.08, 1.5)
            Phys:Wake()
        else
            print("[GMM] [ERROR] MAGNET FAILED TO INITIALIZE PHYSICS!")
        end

        self:SetPhase(PHASE_RESONANCE)
        self:SetFieldRadius(FieldBaseRadius)
        self:SetFieldPower(0.5)

        self.TargetPower     = 0.5
        self.TargetRadius    = FieldBaseRadius
        self.NextPhaseChange = CurTime() + math.Rand(4, 7)
        self.NextPhysTick    = CurTime() + PhysTickInterval
        self.CurrentHumVol   = 0.0
        self.HumSoundPatch   = nil

        RegisterMagnet(self)
        self:StartHumSound()
    end

    function ENT:Use(Activator)
        if not IsValid(Activator) or not Activator:IsPlayer() then return end
        if self:IsPlayerHolding() then return end

        local Phys = self:GetPhysicsObject()
        if IsValid(Phys) then
            Activator:PickupObject(self)
        end
    end

    function ENT:StartHumSound()
        if self.HumSoundPatch == nil then
            self.HumSoundPatch = CreateSound(self, SoundHum)
            if self.HumSoundPatch then
                self.HumSoundPatch:PlayEx(0.01, 80)
            end
        end
    end

    function ENT:StopHumSound()
        if self.HumSoundPatch ~= nil then
            self.HumSoundPatch:Stop()
            self.HumSoundPatch = nil
        end
    end

    function ENT:OnRemove()
        self:StopHumSound()
        UnregisterMagnet(self)
    end

    function ENT:GetClusterNeighborCount()
        local Count = 0
        local MyPos = self:GetPos()

        for i = 1, #GMM_S.ActiveMagnets do
            local Other = GMM_S.ActiveMagnets[i]
            if IsValid(Other) and Other ~= self and Other:GetPhase() ~= PHASE_SLEEP then
                if MyPos:DistToSqr(Other:GetPos()) <= AtomBondMaxDistSqr then
                    Count = Count + 1
                end
            end
        end

        return Count
    end

    function ENT:CycleAutonomousPhase()
        local Current   = self:GetPhase()
        local Neighbors = self:GetClusterNeighborCount()

        local SleepChance = (Neighbors > 0) and 0.10 or 0.18
        if Current ~= PHASE_SLEEP and math.random() < SleepChance then
            self:SetPhase(PHASE_SLEEP)
            self.TargetPower  = 0.0
            self.TargetRadius = 0.0

            local Phys = self:GetPhysicsObject()
            if IsValid(Phys) then
                Phys:EnableGravity(true)
                Phys:SetDamping(0.3, 0.3)
                Phys:Wake()
            end

            self.NextPhaseChange = CurTime() + math.Rand(11, 18)
            return
        end

        if Current == PHASE_SLEEP then
            self:SetPhase(PHASE_RESONANCE)
            self.TargetPower  = 0.4
            self.TargetRadius = FieldBaseRadius

            local Phys = self:GetPhysicsObject()
            if IsValid(Phys) then
                Phys:EnableGravity(false)
                Phys:SetDamping(0.08, 1.5)
                Phys:Wake()
            end

            sound.Play(SoundZap, self:GetPos(), 70, 95, 0.6)
            self.NextPhaseChange = CurTime() + math.Rand(4, 6)
            return
        end

        if Current == PHASE_RESONANCE then
            self:SetPhase(PHASE_ATTRACT)
            self.TargetPower     = math.Rand(0.7, 0.9)
            self.TargetRadius    = FieldBaseRadius + math.random(0, 80)
            self.NextPhaseChange = CurTime() + math.Rand(9, 15)
        elseif Current == PHASE_ATTRACT then
            if math.random() < 0.22 then
                self:SetPhase(PHASE_ERRATIC)
                self.TargetPower     = 0.8
                self.NextPhaseChange = CurTime() + math.Rand(3, 5)
            else
                self:SetPhase(PHASE_CHARGE)
                self.TargetPower     = 1.0
                sound.Play(SoundCharge, self:GetPos(), 75, 120, 0.7)
                self.NextPhaseChange = CurTime() + 1.4
            end
        elseif Current == PHASE_CHARGE then
            self:SetPhase(PHASE_REPEL)
            self.TargetPower     = 0.95
            self.TargetRadius    = FieldMaxRadius
            sound.Play(SoundDisch, self:GetPos(), 80, math.random(90, 105), 1)
            self.NextPhaseChange = CurTime() + math.Rand(2.5, 4.0)
        elseif Current == PHASE_REPEL or Current == PHASE_ERRATIC then
            self:SetPhase(PHASE_RESONANCE)
            self.TargetPower     = 0.4
            self.TargetRadius    = FieldBaseRadius
            self.NextPhaseChange = CurTime() + math.Rand(4, 7)
        end
    end

    function ENT:UpdateMolecularLattice(Phys)
        local MyPos = self:WorldSpaceCenter()
        local MyVel = Phys:GetVelocity()

        for i = 1, #GMM_S.ActiveMagnets do
            local Other = GMM_S.ActiveMagnets[i]

            if IsValid(Other) and Other ~= self and Other:GetPhase() ~= PHASE_SLEEP then
                local OtherPos = Other:WorldSpaceCenter()
                local DistSqr  = MyPos:DistToSqr(OtherPos)

                if DistSqr <= AtomBondMaxDistSqr and DistSqr > 4 then
                    local Dist  = math.sqrt(DistSqr)
                    local Dir   = (OtherPos - MyPos) / Dist
                    local Delta = (Dist - AtomEquilibrium)

                    local BondForce = Dir * (Delta * AtomSpringForce)

                    local OtherPhys = Other:GetPhysicsObject()
                    if IsValid(OtherPhys) then
                        local RelVel = (MyVel - OtherPhys:GetVelocity())
                        BondForce = BondForce - RelVel * AtomDamping
                    end

                    Phys:AddVelocity(BondForce * PhysTickInterval)
                end
            end
        end
    end

    function ENT:UpdateHoverboard(Phys)
        if self:IsPlayerHolding() then return end

        local Pos        = self:WorldSpaceCenter()
        local CurrentVel = Phys:GetVelocity()

        -- 1. Подвеска над полом
        local FloorTrace = util.TraceLine({
            start  = Pos,
            endpos = Pos - Vector(0, 0, HoverRayLength),
            mask   = MASK_SOLID_BRUSHONLY,
            filter = self
        })

        if FloorTrace.Hit and not FloorTrace.StartSolid then
            local CurrentDist = FloorTrace.Fraction * HoverRayLength
            local HeightDelta = (HoverTargetHeight - CurrentDist)

            local SpringForce  = HeightDelta * HoverSpringK
            local DampingForce = CurrentVel.z * HoverDamperC
            local TotalZForce  = math.Clamp(SpringForce - DampingForce, HoverMaxDownVel, HoverMaxUpVel)

            Phys:AddVelocity(Vector(0, 0, TotalZForce * PhysTickInterval * 12))
        else
            Phys:AddVelocity(Vector(0, 0, -HoverGravityDrop * PhysTickInterval))
        end

        -- 2. Отталкивание от стен
        for i = 1, #WallSensors do
            local Dir = WallSensors[i]
            local WallTrace = util.TraceLine({
                start  = Pos,
                endpos = Pos + Dir * WallCushionReach,
                mask   = MASK_SOLID_BRUSHONLY,
                filter = self
            })

            if WallTrace.Hit and not WallTrace.StartSolid then
                local Penetration = 1.0 - WallTrace.Fraction
                local PushNormal  = WallTrace.HitNormal
                PushNormal.z = 0
                PushNormal:Normalize()

                local Dot = (CurrentVel.x * PushNormal.x + CurrentVel.y * PushNormal.y)
                if Dot < 0 then
                    Phys:AddVelocity(Vector(-PushNormal.x * Dot * 0.8, -PushNormal.y * Dot * 0.8, 0))
                end

                Phys:AddVelocity(PushNormal * (Penetration * WallPushForce * PhysTickInterval * 16))
            end
        end

        Phys:AddAngleVelocity(Vector(0, 0, 26 * self:GetFieldPower()))
    end

    function ENT:ApplyMagneticField()
        local Phase = self:GetPhase()
        if Phase == PHASE_SLEEP then return end

        local Origin    = self:WorldSpaceCenter()
        local Radius    = self:GetFieldRadius()
        local RadiusSqr = Radius * Radius
        local Power     = self:GetFieldPower()

        local Found = ents.FindInSphere(Origin, Radius)
        local OrbitingProps = {}

        for i = 1, #Found do
            local Ent = Found[i]

            local CanAffect = false
            if IsValid(Ent) and Ent ~= self then
                if Ent:GetClass() == "gmm_magnet" then
                    if Ent:GetPhase() == PHASE_SLEEP then
                        CanAffect = true
                    end
                elseif not Ent:IsNPC() and not Ent:IsWorld() then
                    CanAffect = true
                end
            end

            if CanAffect then
                local EntPos  = Ent:WorldSpaceCenter()
                local DistSqr = Origin:DistToSqr(EntPos)

                if DistSqr > 49 and DistSqr <= RadiusSqr then
                    if CheckLineOfSight(Origin, Ent, EntPos) then
                        local Dist     = math.sqrt(DistSqr)
                        local Fraction = 1.0 - (Dist / Radius)

                        -- --------------------------------------------------
                        -- 1. Воздействие на игроков (Ощутимое втягивание и левитация)
                        -- --------------------------------------------------
                        if Ent:IsPlayer() and Ent:Alive() and Ent:GetMoveType() == MOVETYPE_WALK then
                            local ToCenter = (Origin - EntPos)
                            local FlatDir  = Vector(ToCenter.x, ToCenter.y, 0)
                            local FlatDist = FlatDir:Length()

                            if FlatDist > 1 then
                                FlatDir:Normalize()
                            else
                                FlatDir = Vector(1, 0, 0)
                            end

                            local Tangent = Vector(-FlatDir.y, FlatDir.x, 0)

                            if Phase == PHASE_RESONANCE then
                                -- Мягкое подтягивание
                                Ent:SetGroundEntity(NULL)
                                local DesiredVel = FlatDir * (75 * Power)
                                local DeltaVel   = DesiredVel - Ent:GetVelocity()
                                Ent:SetVelocity(DeltaVel * 0.15)

                            elseif Phase == PHASE_ATTRACT or Phase == PHASE_CHARGE then
                                Ent:SetGroundEntity(NULL)

                                if FlatDist <= (DiscOrbitRadius * 1.45) then
                                    -- Вход в аккреционный диск: левитация на уровне ядра и вращение по кольцу
                                    local HeightDiff = Origin.z - EntPos.z
                                    local LiftSpeed  = math.Clamp(HeightDiff * 3.8, -90, 180)
                                    local RadDelta   = (FlatDist - DiscOrbitRadius)
                                    local OrbitVel   = Tangent * (DiscTargetSpeed * 1.1) + FlatDir * (RadDelta * 2.8)
                                    OrbitVel.z       = LiftSpeed

                                    local DeltaVel = OrbitVel - Ent:GetVelocity()
                                    Ent:SetVelocity(DeltaVel * 0.35)
                                else
                                    -- Дистанционное мощное притягивание (преодолевает шаг игрока)
                                    local PullSpeed  = math.Clamp(120 + Fraction * 240, 120, 360) * Power
                                    local DesiredVel = (FlatDir * PullSpeed) + Vector(0, 0, 40)
                                    local DeltaVel   = DesiredVel - Ent:GetVelocity()
                                    Ent:SetVelocity(DeltaVel * 0.28)
                                end

                            elseif Phase == PHASE_REPEL then
                                Ent:SetGroundEntity(NULL)
                                local RepelDir = (EntPos - Origin):GetNormalized()
                                RepelDir.z = 0.35
                                RepelDir:Normalize()
                                Ent:SetVelocity(RepelDir * (520 * Power) + Vector(0, 0, 120))

                            elseif Phase == PHASE_ERRATIC then
                                Ent:SetGroundEntity(NULL)
                                Ent:SetVelocity(VectorRand() * (220 * Power) + Vector(0, 0, 90))
                            end

                            -- --------------------------------------------------
                            -- 2. Воздействие на любые пропы (Карты и Спавна)
                            -- --------------------------------------------------
                        else
                            local Phys = Ent:GetPhysicsObject()
                            if IsValid(Phys) and not Ent:IsPlayerHolding() then
                                -- Принудительно размораживаем и будим заспавненные пропы игрока
                                if not Phys:IsMotionEnabled() then
                                    Phys:EnableMotion(true)
                                end
                                Phys:Wake()

                                local CurrentVel = Phys:GetVelocity()
                                local ToCenter   = (Origin - EntPos)
                                local FlatDir    = Vector(ToCenter.x, ToCenter.y, 0)
                                local FlatDist   = FlatDir:Length()

                                if FlatDist > 1 then
                                    FlatDir:Normalize()
                                else
                                    FlatDir = Vector(1, 0, 0)
                                end

                                local Tangent = Vector(-FlatDir.y, FlatDir.x, 0)

                                if Phase == PHASE_RESONANCE then
                                    local Wave      = math.sin(CurTime() * 2.5) * 35
                                    local PullForce = FlatDir * (Wave * Power)
                                    Phys:AddVelocity(PullForce * PhysTickInterval * 8)

                                elseif Phase == PHASE_ATTRACT or Phase == PHASE_CHARGE then
                                    -- Индивидуальная полоса орбиты (предотвращает схлопывание в одну линию)
                                    local LaneOffset   = ((Ent:EntIndex() * 19) % 24) - 12
                                    local TargetRadius = (Phase == PHASE_CHARGE) and (DiscOrbitRadius * 0.75 + LaneOffset) or (DiscOrbitRadius + LaneOffset)
                                    local TargetSpeed  = (Phase == PHASE_CHARGE) and (DiscTargetSpeed * 1.3) or DiscTargetSpeed

                                    if math.abs(FlatDist - TargetRadius) <= 35 then
                                        -- Захвачен в кольцо Сатурна
                                        OrbitingProps[#OrbitingProps + 1] = { Ent = Ent, Phys = Phys, Pos = EntPos }

                                        local RadialDelta = FlatDist - TargetRadius
                                        local RadialVel   = CurrentVel:Dot(FlatDir)
                                        local RadialForce = FlatDir * ((RadialDelta * 6.5) - (RadialVel * 2.2))

                                        local CurrentOrbitSpeed = CurrentVel:Dot(Tangent)
                                        local OrbitDiff         = TargetSpeed - CurrentOrbitSpeed
                                        local OrbitForce        = Tangent * (OrbitDiff * 4.2)

                                        local HeightDiff = Origin.z - EntPos.z
                                        local VertForce  = Vector(0, 0, (HeightDiff * DiscVerticalTight) - (CurrentVel.z * 2.6))

                                        local TotalAccel = (RadialForce + OrbitForce + VertForce) * Power
                                        Phys:AddVelocity(TotalAccel * PhysTickInterval * 10)
                                    else
                                        -- Зона подлёта: плавное втягивание с предварительным закручиванием
                                        local ApproachSpeed = math.Clamp((FlatDist - TargetRadius) * 2.2, 80, 240) * Power
                                        local DesiredVel    = (FlatDir * ApproachSpeed) + (Tangent * (TargetSpeed * 0.4))
                                        DesiredVel.z        = (Origin.z - EntPos.z) * 2.2
                                        local VelDiff       = DesiredVel - CurrentVel
                                        Phys:AddVelocity(VelDiff * (PhysTickInterval * 7.0))
                                    end

                                elseif Phase == PHASE_REPEL then
                                    local RepelDir = (EntPos - Origin):GetNormalized()
                                    RepelDir.z = 0.2
                                    RepelDir:Normalize()

                                    local BlowForce = RepelDir * (Fraction * 1400 * Power)
                                    Phys:AddVelocity(BlowForce * PhysTickInterval * 12)
                                    Phys:AddAngleVelocity(VectorRand() * 20)

                                elseif Phase == PHASE_ERRATIC then
                                    local ChaoticDir = Vector(math.Rand(-1, 1), math.Rand(-1, 1), math.Rand(-0.2, 0.2)):GetNormalized()
                                    Phys:AddVelocity(ChaoticDir * (180 * Power))
                                end

                                if #OrbitingProps >= MaxAffectedProps then
                                    break
                                end
                            end
                        end
                    end
                end
            end
        end

        -- ------------------------------------------------------------------
        -- 3. Межпроповое отталкивание (Равномерное распределение по кольцу)
        -- ------------------------------------------------------------------
        if #OrbitingProps > 1 then
            for a = 1, #OrbitingProps do
                local ItemA = OrbitingProps[a]
                for b = a + 1, #OrbitingProps do
                    local ItemB = OrbitingProps[b]
                    local Delta = ItemA.Pos - ItemB.Pos
                    Delta.z     = Delta.z * 0.2
                    local DistSq = Delta:LengthSqr()

                    if DistSq < (48 * 48) and DistSq > 1 then
                        local SepDist  = math.sqrt(DistSq)
                        local PushDir  = Delta / SepDist
                        local PushMult = (48 - SepDist) * 7.5 * PhysTickInterval

                        ItemA.Phys:AddVelocity(PushDir * PushMult)
                        ItemB.Phys:AddVelocity(-PushDir * PushMult)
                    end
                end
            end
        end
    end

    function ENT:Think()
        local CurrentTime = CurTime()

        local SmoothFactor = FrameTime() * 3.0
        self:SetFieldPower(Lerp(SmoothFactor, self:GetFieldPower(), self.TargetPower))
        self:SetFieldRadius(Lerp(SmoothFactor, self:GetFieldRadius(), self.TargetRadius))

        if CurrentTime >= self.NextPhaseChange then
            self:CycleAutonomousPhase()
        end

        if CurrentTime >= self.NextPhysTick then
            self.NextPhysTick = CurrentTime + PhysTickInterval

            local Phys = self:GetPhysicsObject()
            if IsValid(Phys) then
                if self:GetPhase() ~= PHASE_SLEEP then
                    self:UpdateHoverboard(Phys)
                    self:UpdateMolecularLattice(Phys)
                end
            end

            self:ApplyMagneticField()

            if self.HumSoundPatch ~= nil then
                local TargetVol   = (self:GetPhase() == PHASE_SLEEP) and 0.0 or (0.15 + self:GetFieldPower() * 0.45)
                local TargetPitch = (self:GetPhase() == PHASE_SLEEP) and 50 or (80 + self:GetFieldPower() * 45)

                self.CurrentHumVol = Lerp(0.1, self.CurrentHumVol, TargetVol)

                self.HumSoundPatch:ChangeVolume(math.Clamp(self.CurrentHumVol, 0.0, 1.0), 0.1)
                self.HumSoundPatch:ChangePitch(math.Clamp(TargetPitch, 50, 190), 0.1)
            end
        end

        self:NextThink(CurrentTime + 0.03)
        return true
    end
end

-- ----------------------------------------------------------------------
-- Клиентская часть (Атомные кольца и окрашивание модели)
-- ----------------------------------------------------------------------

if CLIENT then
    local BeamMat = Material("trails/electric")
    local RingMat = Material("effects/select_ring")

    local PhaseColors = {
        [PHASE_SLEEP]     = Color(40, 45, 55),
        [PHASE_RESONANCE] = Color(100, 215, 235),
        [PHASE_ATTRACT]   = Color(60, 140, 255),
        [PHASE_CHARGE]    = Color(255, 230, 80),
        [PHASE_REPEL]     = Color(255, 90, 30),
        [PHASE_ERRATIC]   = Color(80, 255, 130)
    }

    local AtomicRings = {
        { Pitch =  35, Yaw =   0, RollSpeed =  75, Scale = 0.90 },
        { Pitch = -40, Yaw =  60, RollSpeed = -85, Scale = 1.00 },
        { Pitch =  68, Yaw = 135, RollSpeed = 110, Scale = 1.08 },
        { Pitch = -25, Yaw = 220, RollSpeed = -60, Scale = 1.18 }
    }

    local WallProximityRays = {
        Vector( 1.000,  0.000, 0),
        Vector(-1.000,  0.000, 0),
        Vector( 0.000,  1.000, 0),
        Vector( 0.000, -1.000, 0),
        Vector( 0.707,  0.707, 0),
        Vector(-0.707,  0.707, 0),
        Vector( 0.707, -0.707, 0),
        Vector(-0.707, -0.707, 0)
    }

    function ENT:Initialize()
        self.CurR              = 100
        self.CurG              = 215
        self.CurB              = 235
        self.CurAlpha          = 0
        self.RingAdaptiveScale = 1.0
    end

    function ENT:Think()
        local Phase = self:GetPhase()
        local Power = self:GetFieldPower()
        local Dt    = FrameTime()

        local TargetCol   = PhaseColors[Phase] or PhaseColors[PHASE_RESONANCE]
        local TargetAlpha = (Phase == PHASE_SLEEP) and 0 or (45 + Power * 120)

        self.CurR     = Lerp(Dt * 3.5, self.CurR, TargetCol.r)
        self.CurG     = Lerp(Dt * 3.5, self.CurG, TargetCol.g)
        self.CurB     = Lerp(Dt * 3.5, self.CurB, TargetCol.b)
        self.CurAlpha = Lerp(Dt * 3.0, self.CurAlpha, TargetAlpha)

        -- Адаптивный масштаб колец по горизонтали
        local CenterPos       = self:WorldSpaceCenter()
        local MinObstacleDist = 180

        for i = 1, #WallProximityRays do
            local Trace = util.TraceLine({
                start  = CenterPos,
                endpos = CenterPos + WallProximityRays[i] * 180,
                mask   = MASK_SOLID_BRUSHONLY
            })
            if Trace.Hit then
                local HitDist = Trace.Fraction * 180
                if HitDist < MinObstacleDist then
                    MinObstacleDist = HitDist
                end
            end
        end

        local AllMagnets = ents.FindByClass("gmm_magnet")
        for i = 1, #AllMagnets do
            local Other = AllMagnets[i]
            if Other ~= self and IsValid(Other) and Other:GetPhase() ~= PHASE_SLEEP then
                local OtherDist = CenterPos:Distance(Other:WorldSpaceCenter()) * 0.55
                if OtherDist < MinObstacleDist then
                    MinObstacleDist = OtherDist
                end
            end
        end

        local DesiredScale = math.Clamp(MinObstacleDist / 140, 0.35, 1.0)
        self.RingAdaptiveScale = Lerp(Dt * 4.0, self.RingAdaptiveScale, DesiredScale)

        if self.CurAlpha > 5 then
            local Light = DynamicLight(self:EntIndex())
            if Light then
                Light.pos        = CenterPos
                Light.r          = math.floor(self.CurR)
                Light.g          = math.floor(self.CurG)
                Light.b          = math.floor(self.CurB)
                Light.brightness = (self.CurAlpha / 160) * 1.5
                Light.size       = 240 * (0.5 + Power * 0.5) * self.RingAdaptiveScale
                Light.decay      = 1000
                Light.dietime    = CurTime() + 0.08
            end
        end
    end

    function ENT:Draw()
        -- Окрашивание модели в цвет текущей фазы дисков
        local ModR = (self.CurR or 100) / 255
        local ModG = (self.CurG or 215) / 255
        local ModB = (self.CurB or 235) / 255

        render.SetColorModulation(ModR, ModG, ModB)
        self:DrawModel()
        render.SetColorModulation(1, 1, 1)
    end

    hook.Add("PostDrawTranslucentRenderables", "gmm_magnet_render_rings", function(Depth, Skybox)
        if Skybox then return end

        local Magnets = ents.FindByClass("gmm_magnet")
        if #Magnets == 0 then return end

        local CurrentTime = RealTime()

        -- 1. Отрисовка валентных связей между ядрами решетки
        render.SetMaterial(BeamMat)
        for i = 1, #Magnets do
            local Magnet = Magnets[i]
            if IsValid(Magnet) and Magnet:GetPhase() ~= PHASE_SLEEP then
                local PosA = Magnet:WorldSpaceCenter()

                for j = i + 1, #Magnets do
                    local Other = Magnets[j]
                    if IsValid(Other) and Other:GetPhase() ~= PHASE_SLEEP then
                        local PosB = Other:WorldSpaceCenter()
                        if PosA:DistToSqr(PosB) <= AtomBondMaxDistSqr then
                            local Scroll = CurrentTime * -4
                            render.DrawBeam(PosA, PosB, 10, Scroll, Scroll + 2, Color(120, 220, 255, 200))
                            render.DrawBeam(PosA, PosB, 20, Scroll * 0.5, Scroll * 0.5 + 1, Color(180, 240, 255, 80))
                        end
                    end
                end
            end
        end

        -- 2. Отрисовка 4 колец атома
        for i = 1, #Magnets do
            local Magnet = Magnets[i]

            if IsValid(Magnet) then
                local CenterPos = Magnet:WorldSpaceCenter()
                local Alpha     = Magnet.CurAlpha or 0

                if Alpha > 2 then
                    local Scale     = Magnet.RingAdaptiveScale or 1.0
                    local RingColor = Color(math.floor(Magnet.CurR), math.floor(Magnet.CurG), math.floor(Magnet.CurB), math.floor(Alpha))
                    render.SetMaterial(RingMat)

                    for r = 1, #AtomicRings do
                        local RingData = AtomicRings[r]
                        local BaseSize = DiscOrbitRadius * 2.2 * RingData.Scale * Scale

                        local OrbitAng = Angle(RingData.Pitch, RingData.Yaw + CurrentTime * (RingData.RollSpeed * 0.4), 0)
                        local Normal   = OrbitAng:Forward()
                        local SpinDeg  = (CurrentTime * RingData.RollSpeed) % 360

                        render.DrawQuadEasy(CenterPos,  Normal, BaseSize, BaseSize, RingColor, SpinDeg)
                        render.DrawQuadEasy(CenterPos, -Normal, BaseSize, BaseSize, RingColor, SpinDeg)
                    end
                end
            end
        end
    end)
end