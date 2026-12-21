-- ======================================================================
-- GMM ENTITY: SENTIENT GLASS PLATE (L-VITRUM)
-- STRICT PURE LUA 5.1 ONLY. NO GLUA OPERATORS.
-- ======================================================================
-- GMM_S.RegisterGlassPlate(Ent) : Registers active entity in server tracker
-- GMM_S.UnregisterGlassPlate(Ent) : Removes entity from server tracker
-- ENT:WakeUp() : Activates autonomous levitation and physics dampening
-- ENT:GoToSleep() : Disables flight, restores standard gravity and drops to ground
-- ENT:Shatter(DamageInfo) : Destroys plate into physical shards and reports killfeed
-- ENT:OnTakeDamage(DamageInfo) : Handles health subtraction, audio, and impact FX
-- ======================================================================

AddCSLuaFile()

ENT.Type      = "anim"
ENT.Base      = "base_anim"
ENT.PrintName = "S3NT13NT GL.4SS"
ENT.Author    = "Woowz11"
ENT.Category  = "GMM"
ENT.Spawnable = GMM.Func.DoEntitiesUnlock()

ENT.Information = "Стеклянная пластина, которая слишком долго лежала среди вещей и однажды решила, что тоже живая.\n" ..
        "Большую часть времени она неотличима от обычного стекла, но стоит подойти ближе, задеть её или поднять —\n" ..
        "и пластина всплывает над полом, будто её больше не держит тяжесть мира.\n\n" ..
        "Проснувшись, она бродит по комнатам, разглядывает чужие вещи и людей, а потом снова ищет тихий угол,\n" ..
        "чтобы уснуть до следующего раза. Её песня — тихий стеклянный звон на грани слуха.\n" ..
        "Если её разбить, она не умирает, а рассыпается осколками, и некоторые клянутся,\n" ..
        "что осколки ещё немного помнят, куда хотели лететь.\n\n" ..
        "Редко среди таких стёкол встречается тёмное. Оно не наблюдает и не прячется: говорят,\n" ..
        "тёмная пластина выбирает себе жертву и бьёт её на полном ходу, пока стекло не треснет.\n" ..
        "Такие экземпляры лучше не поднимать."

ENT.GMMFreezeImmune = false

if CLIENT then
    language.Add("gmm_sentient_glass", "S3NT13NT GL4SS")
end

-- ----------------------------------------------------------------------
local PlateModel        = "models/props_phx/construct/metal_plate1.mdl"
local PlateMaterial     = "woowz11/other/pavel_ebanoe_steklo"
local HunterMaterial    = "woowz11/other/pavel_ebanoe_steklo_hunter"
local ShardModel        = "models/hunter/triangles/025x025.mdl"
local MaxPlateHealth    = 70

local STATE_DORMANT    = 0
local STATE_ROAM       = 1
local STATE_OBSERVE    = 2
local STATE_INSPECT    = 3
local STATE_SEEK_SLEEP = 4
local STATE_HUNT       = 5

local SpeedRoam    = 85
local SpeedObserve = 100
local SpeedInspect = 45
local SpeedFlee    = 130

local WallAvoidanceDist  = 65
local WallPushForce      = 180
local PlayerObserveMin   = 95
local PlayerObserveMax   = 170
local PlayerObserveMinSq = PlayerObserveMin * PlayerObserveMin
local PlayerObserveMaxSq = PlayerObserveMax * PlayerObserveMax
local NoticePlayerDistSq = 700 * 700
local WakePlayerDistSq   = 110 * 110

local TickInterval = 0.05

local VariantNormal = 0
local VariantHunter = 1
local HunterChance  = 0.05

local HunterSpeedMult   = 1.85
local HunterTurnMult    = 1.7
local HunterAccelMult   = 2.0
local HunterChargeSpeed = 760
local HunterChargeGain  = 4.5
local HunterRamSpeed    = 240
local HunterRamCooldown = 0.75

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

local GlassSounds = {
    "physics/glass/glass_strain1.wav",
    "physics/glass/glass_strain2.wav",
    "physics/glass/glass_strain3.wav",
    "physics/glass/glass_strain4.wav"
}

local GlassHitSounds = {
    "physics/glass/glass_impact_bullet1.wav",
    "physics/glass/glass_impact_bullet2.wav",
    "physics/glass/glass_impact_bullet3.wav",
    "physics/glass/glass_impact_bullet4.wav"
}

local GlassShatterSounds = {
    "physics/glass/glass_sheet_break1.wav",
    "physics/glass/glass_sheet_break2.wav",
    "physics/glass/glass_sheet_break3.wav"
}

-- ----------------------------------------------------------------------
function ENT:SetupDataTables()
    self:NetworkVar("Int",    0, "PlateState")
    self:NetworkVar("Entity", 0, "TargetEntity")
    self:NetworkVar("Vector", 0, "FocusPosition")
    self:NetworkVar("Int",    1, "Variant")
    self:NetworkVar("Bool",   0, "Init")
end

function ENT:ApplyVariant()
    if self:GetVariant() == VariantHunter then
        self:SetMaterial(HunterMaterial)
    else
        self:SetMaterial(PlateMaterial)
    end
    self:SetColor(Color(255, 255, 255, 255))
end

-- ----------------------------------------------------------------------
if SERVER then
    GMM_S = GMM_S or {}
    GMM_S.ActiveGlassPlates = GMM_S.ActiveGlassPlates or {}

    -- ----------------------------------------------------------------------
    GMM_S.RegisterGlassPlate = function(Ent)
        for i = 1, #GMM_S.ActiveGlassPlates do
            if GMM_S.ActiveGlassPlates[i] == Ent then return end
        end
        GMM_S.ActiveGlassPlates[#GMM_S.ActiveGlassPlates + 1] = Ent
    end

    -- ----------------------------------------------------------------------
    GMM_S.UnregisterGlassPlate = function(Ent)
        for i = #GMM_S.ActiveGlassPlates, 1, -1 do
            if GMM_S.ActiveGlassPlates[i] == Ent or not IsValid(GMM_S.ActiveGlassPlates[i]) then
                table.remove(GMM_S.ActiveGlassPlates, i)
            end
        end
    end

    -- ----------------------------------------------------------------------
    local function CheckLineOfSight(StartPos, EndPos, FilterEnt)
        local Trace = util.TraceLine({
            start  = StartPos,
            endpos = EndPos,
            filter = FilterEnt,
            mask   = MASK_SOLID_BRUSHONLY
        })
        return not Trace.Hit
    end

    -- ----------------------------------------------------------------------
    function ENT:Initialize()
        self:SetModel(PlateModel)
        self:SetMaterial(PlateMaterial)
        self:PhysicsInit(SOLID_VPHYSICS)
        self:SetMoveType(MOVETYPE_VPHYSICS)
        self:SetSolid(SOLID_VPHYSICS)
        self:SetUseType(SIMPLE_USE)

        local Phys = self:GetPhysicsObject()
        if IsValid(Phys) then
            Phys:SetMass(18)
            Phys:SetMaterial("glass")
            Phys:EnableGravity(true)
            Phys:SetDamping(0.2, 0.4)
            Phys:Wake()
        else
            print("[GMM] [ERROR] GLASS PLATE FAILED TO INITIALIZE PHYSICS!")
        end

        self:SetMaxHealth(MaxPlateHealth)
        self:SetHealth(MaxPlateHealth)
        self.IsShattered = false

        if not self:GetInit() then
            local SelectedVariant = VariantNormal
            if math.random() < HunterChance then
                SelectedVariant = VariantHunter
            end
            self:SetVariant(SelectedVariant)
            self:SetInit(true)
        end
        self:ApplyVariant()

        local Now = CurTime()

        self:SetPlateState(STATE_DORMANT)
        self:SetFocusPosition(self:GetPos() + self:GetForward() * 100)

        self.TargetDestination = self:GetPos()
        self.InspectFocusPos   = self:GetPos()
        self.NextStateDecision = Now + math.Rand(6, 12)
        self.NextPhysicsTick   = Now + TickInterval
        self.NextChirpSound    = Now + math.Rand(10, 25)
        self.HeldByPlayer      = false
        self.ObserveStartTime  = 0
        self.ObserveDuration   = 0
        self.AwakeUntil        = 0
        self.NextNaturalWake   = Now + math.Rand(35, 80)
        self.PlayerCooldowns   = {}
        self.NextLunge         = 0
        self.NextRamDamage     = 0
        self.AppliedVariant    = self:GetVariant()

        GMM_S.RegisterGlassPlate(self)
    end

    -- ----------------------------------------------------------------------
    function ENT:Shatter(DamageInfo)
        if self.IsShattered then return end
        self.IsShattered = true

        local Pos = self:WorldSpaceCenter()

        local SoundPath = GlassShatterSounds[math.random(#GlassShatterSounds)]
        sound.Play(SoundPath, Pos, 82, math.random(95, 110), 1.0)

        local ShatterEffect = EffectData()
        ShatterEffect:SetOrigin(Pos)
        ShatterEffect:SetMagnitude(2.0)
        ShatterEffect:SetScale(1.5)
        util.Effect("GlassImpact", ShatterEffect, true, true)

        local Attacker  = (DamageInfo and DamageInfo:GetAttacker()) or NULL
        local Inflictor = (DamageInfo and DamageInfo:GetInflictor()) or NULL

        if IsValid(Attacker) and Attacker:IsPlayer() then
            local TrueInflictor = Inflictor
            if not IsValid(TrueInflictor) then
                TrueInflictor = Attacker
            end
            if TrueInflictor == Attacker and IsValid(Attacker:GetActiveWeapon()) then
                TrueInflictor = Attacker:GetActiveWeapon()
            end

            hook.Run("OnNPCKilled", self, Attacker, TrueInflictor)
            if gamemode and gamemode.Call then
                gamemode.Call("PlayerKilledNPC", self, Attacker, TrueInflictor)
            end
        end

        local ShardCount   = math.random(11, 17)
        local DmgForce     = (DamageInfo and DamageInfo:GetDamageForce()) or Vector(0, 0, 0)
        local DmgForceNorm = DmgForce:GetNormalized()
        local DmgSpeed     = math.Clamp(DmgForce:Length() * 0.05, 45, 230)

        local ShardMaterial = PlateMaterial
        if self:GetVariant() == VariantHunter then ShardMaterial = HunterMaterial end

        for i = 1, ShardCount do
            local Shard = ents.Create("prop_physics")
            if IsValid(Shard) then
                local Offset = (self:GetRight() * math.Rand(-24, 24)) + (self:GetForward() * math.Rand(-24, 24)) + (self:GetUp() * math.Rand(-3, 3))
                Shard:SetModel(ShardModel)
                Shard:SetMaterial(ShardMaterial)
                Shard:SetPos(Pos + Offset)
                Shard:SetAngles(AngleRand())
                Shard:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
                Shard:Spawn()

                local ShardPhys = Shard:GetPhysicsObject()
                if IsValid(ShardPhys) then
                    ShardPhys:SetMass(2)
                    ShardPhys:SetMaterial("glass")
                    local BurstVel = (DmgForceNorm * DmgSpeed) + (VectorRand() * math.Rand(50, 150))
                    ShardPhys:SetVelocity(BurstVel)
                    ShardPhys:AddAngleVelocity(VectorRand() * math.Rand(180, 480))
                end

                SafeRemoveEntityDelayed(Shard, math.Rand(6, 12))
            end
        end

        self:Remove()
    end

    -- ----------------------------------------------------------------------
    function ENT:OnTakeDamage(DamageInfo)
        if self.IsShattered then return end

        local Damage    = DamageInfo:GetDamage()
        local NewHealth = self:Health() - Damage

        local HitPos = DamageInfo:GetDamagePosition()
        if HitPos:DistToSqr(vector_origin) < 1 then
            HitPos = self:WorldSpaceCenter()
        end

        local HitSound = GlassHitSounds[math.random(#GlassHitSounds)]
        sound.Play(HitSound, HitPos, 72, math.random(110, 135), 0.85)

        local HitEffect = EffectData()
        HitEffect:SetOrigin(HitPos)
        HitEffect:SetNormal(-DamageInfo:GetDamageForce():GetNormalized())
        HitEffect:SetMagnitude(1.0)
        HitEffect:SetScale(1.0)
        util.Effect("GlassImpact", HitEffect, true, true)

        if self:GetPlateState() == STATE_DORMANT then
            self:WakeUp()
        end

        if NewHealth <= 0 then
            self:SetHealth(0)
            self:Shatter(DamageInfo)
        else
            self:SetHealth(NewHealth)

            local Phys = self:GetPhysicsObject()
            if IsValid(Phys) then
                local PushForce = DamageInfo:GetDamageForce() * 0.08
                Phys:AddVelocity(PushForce)
            end
        end
    end

    -- ----------------------------------------------------------------------
    function ENT:WakeUp()
        local Phys = self:GetPhysicsObject()
        if not IsValid(Phys) then return end

        Phys:EnableGravity(false)
        if self:GetVariant() == VariantHunter then
            Phys:SetDamping(0.2, 0.5)
        else
            Phys:SetDamping(0.8, 1.2)
        end
        Phys:Wake()

        local Now = CurTime()
        self:SetPlateState(STATE_ROAM)
        self.AwakeUntil        = Now + math.Rand(65, 140)
        self.TargetDestination = self:SelectRandomRoamTarget(250, 600, -45, 45)
        if self:GetVariant() == VariantHunter then
            self.NextStateDecision = Now + 0.2
        else
            self.NextStateDecision = Now + math.Rand(8, 14)
        end

        local SoundPath = GlassSounds[math.random(#GlassSounds)]
        sound.Play(SoundPath, self:WorldSpaceCenter(), 68, math.random(130, 155), 0.6)
    end

    -- ----------------------------------------------------------------------
    function ENT:GoToSleep()
        local Phys = self:GetPhysicsObject()
        if IsValid(Phys) then
            Phys:EnableGravity(true)
            Phys:SetDamping(0.3, 0.6)
            Phys:Wake()
        end

        local Now = CurTime()
        self:SetPlateState(STATE_DORMANT)
        self:SetTargetEntity(NULL)
        self.NextNaturalWake = Now + math.Rand(30, 75)

        local SoundPath = GlassSounds[math.random(#GlassSounds)]
        sound.Play(SoundPath, self:WorldSpaceCenter(), 62, math.random(85, 100), 0.5)
    end

    -- ----------------------------------------------------------------------
    function ENT:Use(Activator)
        if not IsValid(Activator) or not Activator:IsPlayer() then return end
        if self:IsPlayerHolding() then return end

        if self:GetPlateState() == STATE_DORMANT and math.random() < 0.60 then
            self:WakeUp()
        end

        local Phys = self:GetPhysicsObject()
        if IsValid(Phys) then
            Activator:PickupObject(self)
        end
    end

    -- ----------------------------------------------------------------------
    function ENT:OnRemove()
        GMM_S.UnregisterGlassPlate(self)
    end

    -- ----------------------------------------------------------------------
    function ENT:FindNearestPlayer()
        local Now      = CurTime()
        local Center   = self:WorldSpaceCenter()
        local BestPly  = nil
        local BestDist = NoticePlayerDistSq
        local Hunter   = (self:GetVariant() == VariantHunter)
        if Hunter then BestDist = 1500 * 1500 end

        local Players = player.GetAll()
        for i = 1, #Players do
            local Ply = Players[i]
            local IsBored = (not Hunter) and (self.PlayerCooldowns[Ply] ~= nil and self.PlayerCooldowns[Ply] > Now)
            if not IsBored and IsValid(Ply) and Ply:Alive() and not Ply:IsFlagSet(FL_NOTARGET) then
                local DistSq = Center:DistToSqr(Ply:EyePos())
                if DistSq < BestDist and CheckLineOfSight(Center, Ply:EyePos(), self) then
                    BestDist = DistSq
                    BestPly  = Ply
                end
            end
        end

        return BestPly
    end

    -- ----------------------------------------------------------------------
    function ENT:FindInspectionTarget()
        local Origin   = self:WorldSpaceCenter()
        local BestPos  = nil
        local BestEnt  = nil
        local NearEnts = ents.FindInSphere(Origin, 500)

        for i = 1, #NearEnts do
            local Ent = NearEnts[i]
            if IsValid(Ent) and Ent ~= self and not Ent:IsPlayer() then
                local Class = Ent:GetClass()
                if Class == "prop_physics" or Class == "prop_dynamic" or Class == "prop_door_rotating" or string.sub(Class, 1, 4) == "gmm_" or Ent:IsNPC() then
                    local DistSq = Origin:DistToSqr(Ent:WorldSpaceCenter())
                    if DistSq > (45 * 45) and DistSq < (420 * 420) and CheckLineOfSight(Origin, Ent:WorldSpaceCenter(), self) then
                        BestEnt = Ent
                        BestPos = Ent:WorldSpaceCenter()
                        break
                    end
                end
            end
        end

        if not BestPos then
            for i = 1, 8 do
                local RandDir = VectorRand():GetNormalized()
                local Trace   = util.TraceLine({
                    start  = Origin,
                    endpos = Origin + RandDir * 350,
                    mask   = MASK_SOLID_BRUSHONLY,
                    filter = self
                })
                if Trace.Hit and not Trace.StartSolid then
                    BestPos = Trace.HitPos
                    break
                end
            end
        end

        return BestPos, BestEnt
    end

    -- ----------------------------------------------------------------------
    function ENT:SelectRandomRoamTarget(MinDist, MaxDist, MinPitch, MaxPitch)
        local Origin   = self:WorldSpaceCenter()
        local MinD     = MinDist or 200
        local MaxD     = MaxDist or 550
        local PitchMin = MinPitch or -45
        local PitchMax = MaxPitch or 45

        for i = 1, 10 do
            local PitchRad = math.rad(math.random(PitchMin, PitchMax))
            local YawRad   = math.rad(math.random(0, 359))
            local Distance = math.Rand(MinD, MaxD)

            local Dir = Vector(
                    math.cos(PitchRad) * math.cos(YawRad),
                    math.cos(PitchRad) * math.sin(YawRad),
                    math.sin(PitchRad)
            )

            local ProbePos = Origin + Dir * Distance

            local Trace = util.TraceLine({
                start  = Origin,
                endpos = ProbePos,
                mask   = MASK_SOLID_BRUSHONLY,
                filter = self
            })

            if not Trace.Hit then
                return ProbePos
            elseif Trace.Fraction > 0.40 then
                return Trace.HitPos + Trace.HitNormal * 45
            end
        end

        return Origin + VectorRand() * 60
    end

    -- ----------------------------------------------------------------------
    function ENT:CyclePlateDecision()
        local CurrentState = self:GetPlateState()
        if CurrentState == STATE_DORMANT then return end

        local Now = CurTime()

        if Now >= self.AwakeUntil and CurrentState ~= STATE_SEEK_SLEEP then
            self:SetPlateState(STATE_SEEK_SLEEP)
            self.TargetDestination = self:SelectRandomRoamTarget(400, 750, -55, -15)
            self:SetTargetEntity(NULL)
            self.NextStateDecision = Now + math.Rand(8, 14)
            return
        end

        if CurrentState == STATE_HUNT then
            local HuntTarget = self:GetTargetEntity()
            if self:GetVariant() == VariantHunter and IsValid(HuntTarget) and HuntTarget:Alive() then
                self.NextStateDecision = Now + math.Rand(3, 6)
                return
            end
            self:SetPlateState(STATE_ROAM)
            self:SetTargetEntity(NULL)
            self.TargetDestination = self:SelectRandomRoamTarget(250, 550, -45, 45)
            self.NextStateDecision = Now + math.Rand(5, 9)
            return
        end

        if CurrentState == STATE_OBSERVE then
            if (Now - self.ObserveStartTime) >= self.ObserveDuration then
                local OldTarget = self:GetTargetEntity()
                if IsValid(OldTarget) then
                    self.PlayerCooldowns[OldTarget] = Now + math.Rand(25, 45)
                end

                self:SetPlateState(STATE_ROAM)
                self.TargetDestination = self:SelectRandomRoamTarget(350, 650, -45, 45)
                self:SetTargetEntity(NULL)
                self.NextStateDecision = Now + math.Rand(8, 16)
                return
            end
            return
        end

        if CurrentState == STATE_SEEK_SLEEP then
            self:GoToSleep()
            return
        end

        if self:GetVariant() == VariantHunter then
            local HuntPly = self:FindNearestPlayer()
            if IsValid(HuntPly) then
                self:SetPlateState(STATE_HUNT)
                self:SetTargetEntity(HuntPly)
                self.NextStateDecision = Now + math.Rand(4, 8)
                return
            end
        end

        local NearestPly = self:FindNearestPlayer()
        if IsValid(NearestPly) and math.random() < 0.55 then
            self:SetPlateState(STATE_OBSERVE)
            self:SetTargetEntity(NearestPly)
            self.ObserveStartTime  = Now
            self.ObserveDuration   = math.Rand(10, 20)
            self.NextStateDecision = Now + self.ObserveDuration
            return
        end

        local Roll = math.random()
        if Roll < 0.55 then
            self:SetPlateState(STATE_ROAM)
            self:SetTargetEntity(NULL)
            self.TargetDestination = self:SelectRandomRoamTarget(250, 550, -45, 45)
            self:SetFocusPosition(self.TargetDestination)
            self.NextStateDecision = Now + math.Rand(8, 15)
        else
            local FocusPos, FocusEnt = self:FindInspectionTarget()
            if FocusPos then
                self:SetPlateState(STATE_INSPECT)
                self:SetTargetEntity(FocusEnt or NULL)
                self.InspectFocusPos   = FocusPos
                self:SetFocusPosition(FocusPos)

                local Origin  = self:WorldSpaceCenter()
                local AwayDir = (Origin - FocusPos)
                AwayDir.z = AwayDir.z * 0.4
                if AwayDir:LengthSqr() < 1 then
                    AwayDir = Vector(1, 0, 0)
                else
                    AwayDir:Normalize()
                end

                self.TargetDestination = FocusPos + AwayDir * math.Rand(70, 110) + Vector(0, 0, math.Rand(10, 30))
                self.NextStateDecision = Now + math.Rand(6, 11)
            else
                self:SetPlateState(STATE_ROAM)
                self:SetTargetEntity(NULL)
                self.TargetDestination = self:SelectRandomRoamTarget(250, 550, -45, 45)
                self:SetFocusPosition(self.TargetDestination)
                self.NextStateDecision = Now + math.Rand(8, 15)
            end
        end
    end

    -- ----------------------------------------------------------------------
    function ENT:UpdateAltitude(Phys, Pos, Vel)
        local DownTrace = util.TraceLine({
            start  = Pos,
            endpos = Pos - Vector(0, 0, 44),
            mask   = MASK_SOLID_BRUSHONLY,
            filter = self
        })

        if DownTrace.Hit and not DownTrace.StartSolid then
            local FloorDist = DownTrace.Fraction * 44
            if FloorDist < 32 then
                local PushZ = (32 - FloorDist) * 8.0
                if Vel.z < 0 then
                    PushZ = PushZ - (Vel.z * 1.5)
                end
                Phys:AddVelocity(Vector(0, 0, PushZ * TickInterval * 5.0))
            end
        end

        local UpTrace = util.TraceLine({
            start  = Pos,
            endpos = Pos + Vector(0, 0, 44),
            mask   = MASK_SOLID_BRUSHONLY,
            filter = self
        })

        if UpTrace.Hit and not UpTrace.StartSolid then
            local CeilDist = UpTrace.Fraction * 44
            if CeilDist < 32 then
                local PushZ = (32 - CeilDist) * 8.0
                if Vel.z > 0 then
                    PushZ = PushZ + (Vel.z * 1.5)
                end
                Phys:AddVelocity(Vector(0, 0, -PushZ * TickInterval * 5.0))
            end
        end
    end

    -- ----------------------------------------------------------------------
    function ENT:UpdateWallRepulsion(Phys, Pos, Vel)
        for i = 1, #WallSensors do
            local SensorDir = WallSensors[i]
            local WallTrace = util.TraceLine({
                start  = Pos,
                endpos = Pos + SensorDir * WallAvoidanceDist,
                mask   = MASK_SOLID_BRUSHONLY,
                filter = self
            })

            if WallTrace.Hit and not WallTrace.StartSolid then
                local Penetration = 1.0 - WallTrace.Fraction
                local PushNormal  = WallTrace.HitNormal
                PushNormal.z = 0
                PushNormal:Normalize()

                local MovingIn = (Vel.x * PushNormal.x + Vel.y * PushNormal.y)
                if MovingIn < 0 then
                    Phys:AddVelocity(Vector(-PushNormal.x * MovingIn * 0.5, -PushNormal.y * MovingIn * 0.5, 0))
                end

                Phys:AddVelocity(PushNormal * (Penetration * WallPushForce * TickInterval * 5))
            end
        end
    end

    -- ----------------------------------------------------------------------
    function ENT:FaceTowardsTarget(Phys, LookPos)
        local MyPos     = self:WorldSpaceCenter()
        local TargetDir = (LookPos - MyPos)
        local DistSq    = TargetDir:LengthSqr()

        if DistSq < 4 then return end

        TargetDir:Normalize()

        local WorldUp = Vector(0, 0, 1)
        if math.abs(TargetDir.z) > 0.95 then
            WorldUp = Vector(1, 0, 0)
        end

        local TargUp    = TargetDir
        local TargRight = TargUp:Cross(WorldUp):GetNormalized()
        local TargFwd   = TargRight:Cross(TargUp):GetNormalized()

        local CurrFwd   = self:GetForward()
        local CurrRight = self:GetRight()
        local CurrUp    = self:GetUp()

        local TurnMult = 1
        if self:GetVariant() == VariantHunter then TurnMult = HunterTurnMult end
        local Torque = (CurrFwd:Cross(TargFwd) + CurrRight:Cross(TargRight) + CurrUp:Cross(TargUp)) * 28.65 * TurnMult
        local CurAngVel = Phys:GetAngleVelocity()
        local AngAccel  = (Torque * 7.5) - (CurAngVel * 4.2)

        local AngLimit = 900
        if self:GetVariant() == VariantHunter then AngLimit = 1500 end
        AngAccel.x = math.Clamp(AngAccel.x, -AngLimit, AngLimit)
        AngAccel.y = math.Clamp(AngAccel.y, -AngLimit, AngLimit)
        AngAccel.z = math.Clamp(AngAccel.z, -AngLimit, AngLimit)

        Phys:AddAngleVelocity(AngAccel * TickInterval)
    end

    -- ----------------------------------------------------------------------
    function ENT:PerformAutonomousMovement(Phys)
        local Pos   = self:WorldSpaceCenter()
        local Vel   = Phys:GetVelocity()
        local State = self:GetPlateState()

        if State == STATE_DORMANT then return end

        local SpeedScale = 1
        local AccelScale = 1
        if self:GetVariant() == VariantHunter then
            SpeedScale = HunterSpeedMult
            AccelScale = HunterAccelMult
        end

        self:UpdateAltitude(Phys, Pos, Vel)
        self:UpdateWallRepulsion(Phys, Pos, Vel)

        if State == STATE_OBSERVE then
            local Target = self:GetTargetEntity()
            if IsValid(Target) and Target:Alive() then
                local TargetPos = Target:EyePos()
                self:SetFocusPosition(TargetPos)

                local Diff    = (TargetPos - Pos)
                local DistSq  = Diff:LengthSqr()
                local MoveDir = Diff:GetNormalized()

                if DistSq > PlayerObserveMaxSq then
                    local DiffVel = (MoveDir * (SpeedObserve * SpeedScale)) - Vel
                    Phys:AddVelocity(DiffVel * TickInterval * 2.2 * AccelScale)
                elseif DistSq < PlayerObserveMinSq then
                    local DiffVel = (-MoveDir * (SpeedObserve * 0.6 * SpeedScale)) - Vel
                    Phys:AddVelocity(DiffVel * TickInterval * 2.2 * AccelScale)
                else
                    local StrafeDir = Vector(-MoveDir.y, MoveDir.x, math.sin(CurTime() * 1.2) * 0.4):GetNormalized()
                    local StrafeVel = StrafeDir * (math.sin(CurTime() * 0.9) * 24 * SpeedScale)
                    local DiffVel   = StrafeVel - (Vel * 0.35)
                    Phys:AddVelocity(DiffVel * TickInterval * 1.5 * AccelScale)
                end

                self:FaceTowardsTarget(Phys, TargetPos)
            else
                self:SetPlateState(STATE_ROAM)
            end

        elseif State == STATE_ROAM then
            local Dest   = self.TargetDestination or Pos
            local DistSq = Pos:DistToSqr(Dest)

            if DistSq > (45 * 45) then
                local Dir     = (Dest - Pos):GetNormalized()
                local DiffVel = (Dir * (SpeedRoam * SpeedScale)) - Vel
                Phys:AddVelocity(DiffVel * TickInterval * 1.8 * AccelScale)
                self:FaceTowardsTarget(Phys, Dest)
            else
                self.TargetDestination = self:SelectRandomRoamTarget(250, 550, -45, 45)
            end

        elseif State == STATE_INSPECT then
            local Target    = self:GetTargetEntity()
            local Focus     = (IsValid(Target) and Target:WorldSpaceCenter()) or self.InspectFocusPos or self.TargetDestination or Pos
            local HoverSpot = self.TargetDestination or Pos

            local DistSq = Pos:DistToSqr(HoverSpot)
            if DistSq > (28 * 28) then
                local Dir     = (HoverSpot - Pos):GetNormalized()
                local DiffVel = (Dir * (SpeedInspect * SpeedScale)) - Vel
                Phys:AddVelocity(DiffVel * TickInterval * 2.0 * AccelScale)
            else
                local BobVel  = Vector(0, 0, math.sin(CurTime() * 1.6) * 8)
                local DiffVel = BobVel - (Vel * 0.35)
                Phys:AddVelocity(DiffVel * TickInterval * 1.2 * AccelScale)
            end

            self:FaceTowardsTarget(Phys, Focus)

        elseif State == STATE_SEEK_SLEEP then
            local Dest   = self.TargetDestination or Pos
            local DistSq = Pos:DistToSqr(Dest)

            if DistSq > (50 * 50) then
                local Dir     = (Dest - Pos):GetNormalized()
                local DiffVel = (Dir * (SpeedFlee * SpeedScale)) - Vel
                Phys:AddVelocity(DiffVel * TickInterval * 2.0 * AccelScale)
                self:FaceTowardsTarget(Phys, Dest)
            else
                self:GoToSleep()
            end

        elseif State == STATE_HUNT then
            local Target = self:GetTargetEntity()
            if IsValid(Target) and Target:Alive() then
                local Now       = CurTime()
                local TargetPos = Target:WorldSpaceCenter()
                local TargetVel = Target:GetVelocity()
                local Lead      = TargetPos + TargetVel * 0.18
                local Diff      = Lead - Pos
                local DistSq    = Diff:LengthSqr()
                local MoveDir   = Diff:GetNormalized()

                self:SetFocusPosition(Target:EyePos())

                if DistSq > (55 * 55) then
                    if Now >= (self.NextLunge or 0) and DistSq < (520 * 520) then
                        self.NextLunge = Now + math.Rand(1.8, 2.6)
                        local LungeVel = MoveDir * HunterChargeSpeed
                        LungeVel.z = LungeVel.z + 35
                        Phys:SetVelocity(LungeVel)
                    else
                        local DiffVel = (MoveDir * HunterChargeSpeed) - Vel
                        Phys:AddVelocity(DiffVel * TickInterval * HunterChargeGain)
                    end
                end

                local CurVel   = Phys:GetVelocity()
                local SpeedNow = CurVel:Length()
                local MaxSpeed = HunterChargeSpeed * 1.25
                if SpeedNow > MaxSpeed then
                    Phys:SetVelocity(CurVel * (MaxSpeed / SpeedNow))
                end

                self:FaceTowardsTarget(Phys, TargetPos)
            else
                self:SetPlateState(STATE_ROAM)
                self:SetTargetEntity(NULL)
                self.TargetDestination = self:SelectRandomRoamTarget(250, 550, -45, 45)
                self.NextStateDecision = CurTime() + math.Rand(5, 9)
            end
        end
    end

    -- ----------------------------------------------------------------------
    function ENT:Think()
        local Now = CurTime()

        if self.AppliedVariant ~= self:GetVariant() then
            self.AppliedVariant = self:GetVariant()
            self:ApplyVariant()
        end

        local IsHeld = self:IsPlayerHolding()
        if IsHeld then
            if not self.HeldByPlayer then
                self.HeldByPlayer = true
            end
            self:NextThink(Now + 0.1)
            return true
        end

        if self.HeldByPlayer then
            self.HeldByPlayer = false
            if self:GetPlateState() == STATE_DORMANT and math.random() < 0.65 then
                self:WakeUp()
            end
        end

        if self:GetPlateState() == STATE_DORMANT then
            if Now >= self.NextNaturalWake then
                self:WakeUp()
                self:NextThink(Now + 0.05)
                return true
            end

            local Center = self:WorldSpaceCenter()
            local Players = player.GetAll()
            for i = 1, #Players do
                local Ply = Players[i]
                if IsValid(Ply) and Ply:Alive() and Center:DistToSqr(Ply:GetPos()) <= WakePlayerDistSq then
                    if math.random() < 0.20 then
                        self:WakeUp()
                        break
                    end
                end
            end

            self:NextThink(Now + 0.4)
            return true
        end

        if Now >= self.NextStateDecision then
            self:CyclePlateDecision()
        end

        if Now >= self.NextPhysicsTick then
            self.NextPhysicsTick = Now + TickInterval

            local Phys = self:GetPhysicsObject()
            if IsValid(Phys) then
                self:PerformAutonomousMovement(Phys)
            end
        end

        if Now >= self.NextChirpSound then
            self.NextChirpSound = Now + math.Rand(9, 22)
            local SoundPath = GlassSounds[math.random(#GlassSounds)]
            sound.Play(SoundPath, self:WorldSpaceCenter(), 60, math.random(120, 155), 0.35)
        end

        self:NextThink(Now + 0.03)
        return true
    end

    -- ----------------------------------------------------------------------
    function ENT:PhysicsCollide(Data, Collider)
        if Data.Speed > 50 then
            local SoundPath = GlassSounds[math.random(#GlassSounds)]
            sound.Play(SoundPath, Data.HitPos, 66, math.random(90, 115), 0.6)

            if self:GetPlateState() == STATE_DORMANT then
                if math.random() < 0.40 then
                    self:WakeUp()
                end
            end
        end

        if self:GetVariant() == VariantHunter and Data.Speed >= HunterRamSpeed then
            local Victim = Data.HitEntity
            if IsValid(Victim) and Victim:IsPlayer() and Victim:Alive() then
                local Now = CurTime()
                if Now >= (self.NextRamDamage or 0) then
                    self.NextRamDamage = Now + HunterRamCooldown

                    local Damage = math.Clamp(Data.Speed * 0.055, 14, 60)
                    local Dir    = Data.OurOldVelocity or Vector(0, 0, 0)
                    if Dir:LengthSqr() < 1 then
                        Dir = Victim:WorldSpaceCenter() - self:WorldSpaceCenter()
                    end
                    Dir = Dir:GetNormalized()

                    local DmgInfo = DamageInfo()
                    DmgInfo:SetDamage(Damage)
                    DmgInfo:SetAttacker(self)
                    DmgInfo:SetInflictor(self)
                    DmgInfo:SetDamageType(DMG_CRUSH)
                    DmgInfo:SetDamagePosition(Data.HitPos or Victim:WorldSpaceCenter())
                    DmgInfo:SetDamageForce(Dir * 9000)
                    Victim:TakeDamageInfo(DmgInfo)

                    local VictimPhys = Victim:GetPhysicsObject()
                    if IsValid(VictimPhys) then
                        VictimPhys:ApplyForceCenter(Dir * 12000)
                    end
                    Victim:SetVelocity(Victim:GetVelocity() + Dir * (Data.Speed * 0.45) + Vector(0, 0, 140))

                    local HitSound = GlassHitSounds[math.random(#GlassHitSounds)]
                    sound.Play(HitSound, Victim:WorldSpaceCenter(), 80, math.random(95, 115), 0.9)
                end
            end
        end
    end
end

-- ----------------------------------------------------------------------
if CLIENT then
    function ENT:Initialize()
        self:SetMaterial(PlateMaterial)
        self.AppliedVariant = self:GetVariant()
        self:ApplyVariant()
    end

    -- ----------------------------------------------------------------------
    function ENT:Draw()
        if self.AppliedVariant ~= self:GetVariant() then
            self.AppliedVariant = self:GetVariant()
            self:ApplyVariant()
        end
        self:DrawModel()
    end
end