--[[ ======================================================================
    GMM ANOMALY ENTITY: O SPHERE O
    STRICT PURE LUA 5.1. GARRY'S MOD ANIM ENTITY.

    OPEN API
    ENT:SetupDataTables()
        DECLARES NETWORK VAR Alert.
    ENT:Initialize(), ENT:SetupVolume(), ENT:PlaceAboveGround()
        MODEL, SKIN, COLLISION VOLUME, INITIAL HOVER POSITION.
    ENT:FindTarget(Now)
        SELECTS THE NEAREST VISIBLE OBSERVATION TARGET.
    ENT:UpdateMovement(Now)
        ULTRA SLOW HOVER MOVEMENT, DISTANCE CONTROL, BEHAVIOR VARIANTS.
    ENT:DetectTouch(Now), ENT:IsPlayerTouching(Player), ENT:ShockPlayer(Player)
        PHYSICAL COLLIDER CONTACT, ELECTRIC SHOCK RESPONSE.
    ENT:OnTakeDamage(Damage), ENT:OnInjured(Damage)
        IGNORES DAMAGE, NO REACTION.
    ENT:SyncVolume()
        SERVER TO CLIENT COLLISION VOLUME SNAPSHOT.
    ENT:SetAlert(State), ENT:GetAlert()
        NETWORKED SHORT FLASH STATE AFTER ELECTRIC CONTACT.

    ENGINE CONTRACT
        MOVETYPE_FLY, NO GRAVITY, SOLID_BBOX, ANIM TYPE.
====================================================================== ]]

AddCSLuaFile()

ENT.Type      = "anim"
ENT.Base      = "base_anim"
ENT.PrintName = "O SPHERE O"
ENT.Author    = "Woowz11"
ENT.Category  = "GMM"
ENT.Spawnable = GMM.Func.DoEntitiesUnlock()

ENT.Information = "Крупная глянцевая сфера-наблюдатель. Двигается почти беззвучно и очень медленно.\n" ..
        "Красная следит напрямую, зелёная обходит по орбите,\n" ..
        "жёлтая замирает, если на неё смотрят.\n\n" ..
        "Сферы не светятся и не наносят урон выстрелами.\n" ..
        "При касании коллайдером бьют током.\n" ..
        "На урон не реагируют. Физган разрешён."

local SphereModel = "models/woowz11/other/sphere.mdl"
local ClassName   = "gmm_sphere"

local FallbackRadius = 131
local FallbackMins   = Vector(-131, -131, -131)
local FallbackMaxs   = Vector(131, 131, 131)

local ShockDamage    = 12
local ShockCooldown  = 1.35
local AlertDuration  = 2.2
local SlowFactor     = 0.14
local StopDistance   = 42

local ObserverProfiles = {
    [0] = {
        Name     = "RED",
        Distance = 4.8,
        Speed    = 12,
        Orbit    = 0.0,
        Watchful = false
    },
    [1] = {
        Name     = "GREEN",
        Distance = 6.0,
        Speed    = 16,
        Orbit    = 0.12,
        Watchful = false
    },
    [2] = {
        Name     = "YELLOW",
        Distance = 5.2,
        Speed    = 9,
        Orbit    = 0.04,
        Watchful = true
    }
}

function ENT:SetupDataTables()
    self:NetworkVar("Bool", 0, "Alert")
end

if SERVER then
    local AiDisabledVar    = GetConVar("ai_disabled")
    local IgnorePlayersVar = GetConVar("ai_ignoreplayers")

    local function IsAiDisabled()
        return AiDisabledVar ~= nil and AiDisabledVar:GetBool()
    end

    local function IgnorePlayers()
        return IgnorePlayersVar ~= nil and IgnorePlayersVar:GetBool()
    end

    local function IsObserverPlayer(Ply)
        if not IsValid(Ply) or not Ply:IsPlayer() then return false end
        if not Ply:Alive() then return false end
        if Ply:IsFlagSet(FL_NOTARGET) then return false end
        if Ply:GetObserverMode() ~= OBS_MODE_NONE then return false end

        return true
    end

    function ENT:SyncVolume()
        self.SphereRadius = self.SphereRadius or FallbackRadius
        self.BoundsMins   = self.BoundsMins or FallbackMins
        self.BoundsMaxs   = self.BoundsMaxs or FallbackMaxs

        self.TouchRangeSqr = (self.SphereRadius + 40) ^ 2
        self.MaxTargetSqr  = (self.SphereRadius * 20) ^ 2
        self.HoverHeight   = self.SphereRadius * 1.9
    end

    function ENT:SetupVolume()
        local Min, Max = self:GetModelBounds()

        if Min == nil or Max == nil or (Max - Min):LengthSqr() < 16 then
            self.BoundsMins = Vector(FallbackMins.x, FallbackMins.y, FallbackMins.z)
            self.BoundsMaxs = Vector(FallbackMaxs.x, FallbackMaxs.y, FallbackMaxs.z)
            self.SphereRadius = FallbackRadius
        else
            self.BoundsMins = Vector(Min.x, Min.y, Min.z)
            self.BoundsMaxs = Vector(Max.x, Max.y, Max.z)

            local SizeX = Max.x - Min.x
            local SizeY = Max.y - Min.y
            local SizeZ = Max.z - Min.z

            self.SphereRadius = math.max(SizeX, SizeY, SizeZ) * 0.5
        end

        self:SetCollisionBounds(self.BoundsMins, self.BoundsMaxs)
        self:SyncVolume()
    end

    function ENT:PlaceAboveGround()
        local StartPos = self:GetPos()
        local Probe = util.TraceHull({
            start  = StartPos + Vector(0, 0, self.SphereRadius * 2),
            endpos = StartPos - Vector(0, 0, self.SphereRadius * 4),
            mins   = self.BoundsMins,
            maxs   = self.BoundsMaxs,
            filter = self,
            mask   = MASK_NPCSOLID
        })

        if Probe.Hit and not Probe.StartSolid then
            self:SetPos(Probe.HitPos + Vector(0, 0, 8))
        else
            self:SetPos(StartPos + Vector(0, 0, self.SphereRadius + 16))
        end

        self.HomePos = self:GetPos()
    end

    function ENT:Initialize()
        self:SetModel(SphereModel)
        self:SetModelScale(1, 0)
        self:SetSolid(SOLID_BBOX)
        self:SetMoveType(MOVETYPE_FLY)
        self:SetCollisionGroup(COLLISION_GROUP_NPC)
        self:SetGravity(0)
        self:SetHealth(25000)
        self:SetMaxHealth(25000)
        self:SetCycle(0)
        self:SetPlaybackRate(1)
        self:SetNoDraw(false)

        local Skins = self:SkinCount() or 3
        local Variant = math.random(0, math.min(2, math.max(0, Skins - 1)))

        self.SphereVariant = Variant
        self.Profile = ObserverProfiles[Variant] or ObserverProfiles[0]

        self:SetSkin(Variant)
        self:SetupVolume()
        self:PlaceAboveGround()

        self:SetAlert(false)

        self.TargetPlayer     = nil
        self.NextTargetScan   = 0
        self.NextTouchCheck   = 0
        self.NextWatchCheck   = 0
        self.WatchedByTarget  = false
        self.AlertUntil       = 0
        self.NextShock        = 0
        self.MyTurn           = math.random(0, 1) == 1 and 1 or -1
        self.MotionPhase      = math.random(0, 628) * 0.01
        self.HoverOffset      = math.Rand(-18, 18)

        self.ZeroVelocity   = Vector(0, 0, 0)
        self.MoveVelocity   = Vector(0, 0, 0)
        self.ProbeStart     = Vector(0, 0, 0)
        self.ProbeEnd       = Vector(0, 0, 0)
        self.MoveTrace      = {
            start  = self.ProbeStart,
            endpos = self.ProbeEnd,
            mins   = self.BoundsMins,
            maxs   = self.BoundsMaxs,
            filter = self,
            mask   = MASK_NPCSOLID
        }

        self.TargetPos = Vector(0, 0, 0)
    end

    function ENT:FindTarget(Now)
        if IgnorePlayers() then
            self.TargetPlayer = nil
            return
        end

        if Now < self.NextTargetScan then return end
        self.NextTargetScan = Now + 0.6

        if IsValid(self.TargetPlayer) and IsObserverPlayer(self.TargetPlayer) then
            if self.TargetPlayer:GetPos():DistToSqr(self:GetPos()) > self.MaxTargetSqr then
                self.TargetPlayer = nil
            end
        else
            self.TargetPlayer = nil
        end

        local MyPos = self:GetPos()
        local Best = nil
        local BestSqr = self.MaxTargetSqr

        for _, Ply in ipairs(player.GetAll()) do
            if IsObserverPlayer(Ply) then
                local DistSqr = MyPos:DistToSqr(Ply:GetPos())

                if DistSqr < BestSqr then
                    local Sight = util.TraceLine({
                        start  = MyPos,
                        endpos = Ply:EyePos(),
                        filter = self,
                        mask   = MASK_VISIBLE
                    })

                    if not Sight.Hit or Sight.Entity == Ply then
                        Best = Ply
                        BestSqr = DistSqr
                    end
                end
            end
        end

        if Best ~= nil then
            self.TargetPlayer = Best
        end
    end

    function ENT:IsWatchedBy(Ply)
        if not IsValid(Ply) then return false end

        local EyePos = Ply:EyePos()
        local Center = self:WorldSpaceCenter()
        local ToSphere = (Center - EyePos):GetNormalized()
        local Aim = Ply:GetAimVector()

        if Aim:Dot(ToSphere) < 0.55 then return false end

        local Sight = util.TraceLine({
            start  = EyePos,
            endpos = Center,
            filter = Ply,
            mask   = MASK_VISIBLE
        })

        return not Sight.Hit
    end

    function ENT:IsPlayerTouching(Ply)
        if not IsObserverPlayer(Ply) then return false end

        local Center = self:GetPos()
        local Radius = self.SphereRadius or FallbackRadius
        local PlyPos = Ply:GetPos()
        local Dz = math.abs(Center.z - PlyPos.z)

        if Dz > Radius + 72 then return false end

        local Dx = Center.x - PlyPos.x
        local Dy = Center.y - PlyPos.y
        local HorizontalSqr = Dx * Dx + Dy * Dy

        if HorizontalSqr <= self.TouchRangeSqr then
            return true
        end

        return Ply:WorldSpaceCenter():DistToSqr(Center) <= self.TouchRangeSqr
    end

    function ENT:ShockPlayer(Ply)
        if not IsValid(Ply) or not Ply:IsPlayer() then return end
        if not Ply:Alive() then return end
        if IgnorePlayers() or IsAiDisabled() then return end

        local Now = CurTime()
        if Now < (self.NextShock or 0) then return end
        if Now < (Ply.GMMSphereShockUntil or 0) then return end

        self.NextShock = Now + ShockCooldown
        Ply.GMMSphereShockUntil = Now + 0.6

        self.AlertUntil = Now + AlertDuration
        self:SetAlert(true)

        local Damage = DamageInfo()
        Damage:SetDamage(ShockDamage)
        Damage:SetAttacker(self)
        Damage:SetInflictor(self)
        Damage:SetDamageType(DMG_SHOCK)
        Damage:SetDamagePosition(Ply:WorldSpaceCenter())
        Ply:TakeDamageInfo(Damage)

        local Effect = EffectData()
        Effect:SetOrigin(Ply:WorldSpaceCenter())
        Effect:SetEntity(self)
        Effect:SetScale(2)
        util.Effect("cball_explode", Effect, true, true)
        util.Effect("StunstickImpact", Effect, true, true)

        util.ScreenShake(Ply:GetPos(), 3.0, 120, 0.5, 300)

        self:EmitSound("ambient/levels/citadel/weapon_disintegrate1.wav", 78, math.random(55, 70), 0.85)
        self:EmitSound("ambient/energy/whiteflash.wav", 74, math.random(85, 105), 0.7)
    end

    function ENT:DetectTouch(Now)
        if IgnorePlayers() or IsAiDisabled() then return end

        if Now >= (self.NextTouchCheck or 0) then
            self.NextTouchCheck = Now + 0.1

            for _, Ply in ipairs(player.GetAll()) do
                if self:IsPlayerTouching(Ply) then
                    self:ShockPlayer(Ply)
                end
            end
        end

        if self:GetAlert() and Now >= (self.AlertUntil or 0) then
            self:SetAlert(false)
        end
    end

    function ENT:UpdateMovement(Now)
        local Ply = nil
        local DesiredDistance = 0
        local SpeedCap = self.Profile.Speed
        local Orbit = self.Profile.Orbit
        local GoalX = 0
        local GoalY = 0
        local GoalZ = 0

        if IsValid(self.TargetPlayer) then
            Ply = self.TargetPlayer
            DesiredDistance = self.SphereRadius * self.Profile.Distance
        end

        local Watched = false

        if Ply ~= nil then
            if self.Profile.Watchful then
                if Now >= self.NextWatchCheck then
                    self.NextWatchCheck = Now + 0.25
                    self.WatchedByTarget = self:IsWatchedBy(Ply)
                end

                Watched = self.WatchedByTarget
            end

            local TargetPos = Ply:GetPos()
            local MyPos = self:GetPos()

            local Dx = MyPos.x - TargetPos.x
            local Dy = MyPos.y - TargetPos.y
            local LenSqr = Dx * Dx + Dy * Dy

            if LenSqr < 16 then
                Dx = self.MyTurn
                Dy = 0
                LenSqr = 1
            end

            local Len = math.sqrt(LenSqr)
            local NX = Dx / Len
            local NY = Dy / Len

            local Yaw = math.sin(Now * 0.18 + self.MotionPhase) * Orbit
            local CosYaw = math.cos(Yaw)
            local SinYaw = math.sin(Yaw)

            local RingX = NX * CosYaw - NY * SinYaw
            local RingY = NX * SinYaw + NY * CosYaw

            GoalX = TargetPos.x + RingX * DesiredDistance
            GoalY = TargetPos.y + RingY * DesiredDistance
            GoalZ = TargetPos.z + self.HoverHeight + self.HoverOffset
        else
            self.MotionPhase = self.MotionPhase + FrameTime() * 0.04

            local OrbitRadius = self.SphereRadius * 3.0
            local CosOrbit = math.cos(self.MotionPhase)
            local SinOrbit = math.sin(self.MotionPhase)

            GoalX = self.HomePos.x + CosOrbit * OrbitRadius
            GoalY = self.HomePos.y + SinOrbit * OrbitRadius
            GoalZ = self.HomePos.z + self.HoverHeight
            SpeedCap = 6
        end

        if Watched then
            self:SetVelocity(self.ZeroVelocity)
            return
        end

        local MyPos = self:GetPos()
        local DeltaX = GoalX - MyPos.x
        local DeltaY = GoalY - MyPos.y
        local DeltaZ = GoalZ - MyPos.z

        local Distance = math.sqrt(DeltaX * DeltaX + DeltaY * DeltaY + DeltaZ * DeltaZ)

        if Distance < StopDistance then
            self.MoveVelocity.x = self.MoveVelocity.x * 0.85
            self.MoveVelocity.y = self.MoveVelocity.y * 0.85
            self.MoveVelocity.z = self.MoveVelocity.z * 0.85

            self:SetVelocity(self.MoveVelocity)
            return
        end

        local Speed = math.min(SpeedCap, 4 + Distance * SlowFactor)
        local DirX = DeltaX / Distance
        local DirY = DeltaY / Distance
        local DirZ = DeltaZ / Distance

        self.ProbeStart.x = MyPos.x
        self.ProbeStart.y = MyPos.y
        self.ProbeStart.z = MyPos.z

        local ProbeDistance = math.min(Distance, self.SphereRadius * 1.6)

        self.ProbeEnd.x = MyPos.x + DirX * ProbeDistance
        self.ProbeEnd.y = MyPos.y + DirY * ProbeDistance
        self.ProbeEnd.z = MyPos.z + DirZ * ProbeDistance

        local Trace = util.TraceHull(self.MoveTrace)

        if Trace.StartSolid then
            self:SetVelocity(self.ZeroVelocity)
            self:SetPos(Vector(MyPos.x, MyPos.y, MyPos.z + 4))
            return
        end

        if Trace.Hit then
            local NX = Trace.HitNormal.x
            local NY = Trace.HitNormal.y
            local NZ = Trace.HitNormal.z

            local Dot = DirX * NX + DirY * NY + DirZ * NZ

            self.MoveVelocity.x = (DirX - NX * Dot) * Speed
            self.MoveVelocity.y = (DirY - NY * Dot) * Speed
            self.MoveVelocity.z = (DirZ - NZ * Dot) * Speed + 4

            self:SetVelocity(self.MoveVelocity)
            return
        end

        self.MoveVelocity.x = DirX * Speed
        self.MoveVelocity.y = DirY * Speed
        self.MoveVelocity.z = DirZ * Speed

        self:SetVelocity(self.MoveVelocity)
    end

    function ENT:Think()
        local Now = CurTime()

        if IsAiDisabled() then
            self:SetVelocity(self.ZeroVelocity)

            if self:GetAlert() then
                self:SetAlert(false)
            end

            self:NextThink(Now + 0.2)
            return true
        end

        self:FindTarget(Now)
        self:DetectTouch(Now)
        self:UpdateMovement(Now)

        self:NextThink(Now + 0.03)
        return true
    end

    function ENT:OnTakeDamage(Damage)
        return 0
    end

    function ENT:OnInjured(Damage)
        return 0
    end

    function ENT:PhysicsUpdate(Phys)
        Phys:Wake()
        Phys:EnableGravity(false)
    end

    function ENT:OnRemove()
        local Zero = self.ZeroVelocity or Vector(0, 0, 0)
        self:SetVelocity(Zero)
        self:SetAlert(false)
    end

    hook.Add("ShouldCollide", "gmm_sphere_collisions", function(EntA, EntB)
        if not IsValid(EntA) or not IsValid(EntB) then return end

        local AObserver = EntA:GetClass() == ClassName
        local BObserver = EntB:GetClass() == ClassName

        if AObserver and BObserver then
            return false
        end
    end)
end