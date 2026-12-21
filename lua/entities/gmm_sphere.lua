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

ENT.Information = "Глянцевая сфера, что висит над полом и смотрит так, будто её послали считать чужие шаги.\n" ..
        "Она почти не спешит и не знает усталости. Красная смотрит в упор и идёт напрямик, зелёная кружит вокруг, не решаясь приблизиться,\n" ..
        "а жёлтая замирает, пока на неё смотрят, и становится неподвижным отражением.\n\n" ..
        "Выстрелы ей всё равно: сфера не жалуется и не мстит, но и не светит в ответ.\n" ..
        "Тот, кто коснётся её края, будто хватается за оголённый провод — ток бьёт по телу\n" ..
        "и отталкивает всё живое и неживое вокруг. Иногда сфера срывается в стремительный рывок,\n" ..
        "и тогда за ней тянется цветной след.\n\n" ..
        "Говорят, в этот миг она видит то, чего не видно с пола; некоторые клянутся,\n" ..
        "что после этого в её глянце на секунду отражается чужое лицо.\n" ..
        "Её можно унести прочь и поставить где угодно — она не обидится."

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

local KnockDecayRate    = 1.8
local MaxKnockSpeed     = 900
local ShockPushSpeed    = 560
local ShockPushRadius   = 2.8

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

    -- Фильтр трасс: другие сферы не должны считаться препятствием
    -- (они и так отключены в ShouldCollide и могут стоять в одной точке).
    local function TraceFilter(Self, Extra)
        return function(Ent)
            if Ent == Self or (Extra ~= nil and Ent == Extra) then return false end
            if IsValid(Ent) and Ent:GetClass() == ClassName then return false end
            return true
        end
    end

    local TrailColors = {
        [0] = Color(255, 80, 90, 220),
        [1] = Color(90, 255, 140, 220),
        [2] = Color(255, 235, 110, 220)
    }

    local PhaseSpeedMul = {
        hover = 0.55,
        stalk = 1.25,
        weave = 2.40,
        dash  = 12.0
    }

    local PhaseDuration = {
        hover = { 1.4, 3.4 },
        stalk = { 2.0, 4.2 },
        weave = { 1.6, 3.0 },
        dash  = { 0.45, 0.95 }
    }

    local function PickNextPhase(Prev)
        local Roll = math.random()
        if Prev == "hover" then
            return Roll < 0.55 and "stalk" or "weave"
        elseif Prev == "stalk" then
            if Roll < 0.40 then return "dash" end
            if Roll < 0.75 then return "weave" end
            return "hover"
        elseif Prev == "weave" then
            if Roll < 0.38 then return "dash" end
            if Roll < 0.72 then return "stalk" end
            return "hover"
        end
        if Roll < 0.55 then return "hover" end
        return "weave"
    end

    local function RemoveTrail(Ent)
        if IsValid(Ent.Trail) then
            Ent.Trail:Remove()
        end
        Ent.Trail = nil
        Ent.TrailOn = false
    end

    local function UpdateTrail(Ent, Speed)
        local Threshold = Ent.TrailThreshold or 20
        local Should

        if Ent.TrailOn then
            Should = Speed >= Threshold * 0.72
        else
            Should = Speed >= Threshold
        end

        if Should == Ent.TrailOn then return end

        if Should then
            Ent.TrailOn = true
            local Width = math.max(36, (Ent.SphereRadius or FallbackRadius) * 0.55)
            Ent.Trail = util.SpriteTrail(
                Ent, 0,
                TrailColors[Ent.SphereVariant or 0] or TrailColors[0],
                true,
                Width, math.max(2, Width * 0.06),
                0.9,
                1 / (Width + 2) * 0.5,
                "trails/plasma"
            )
        else
            RemoveTrail(Ent)
        end
    end

    local function SetSphereVelocity(Ent, BaseVel)
        local Knock = Ent.KnockVelocity
        local Vel = BaseVel

        if Knock ~= nil and Knock:LengthSqr() > 0.01 then
            Vel = BaseVel + Knock
        end

        Ent:SetVelocity(Vel)
        UpdateTrail(Ent, Vel:Length())
    end

    local function DecayKnock(Ent, Now)
        local Knock = Ent.KnockVelocity

        if not Knock then
            Ent.KnockVelocity = Vector(0, 0, 0)
            Ent.LastMoveTick = Now
            return
        end

        local Last = Ent.LastMoveTick or Now
        local Dt = math.Clamp(Now - Last, 0, 0.12)
        Ent.LastMoveTick = Now

        if Knock:LengthSqr() > 0.01 then
            local Mul = math.exp(-KnockDecayRate * Dt)
            Knock.x = Knock.x * Mul
            Knock.y = Knock.y * Mul
            Knock.z = Knock.z * Mul

            if Knock:LengthSqr() < 4 then
                Knock.x = 0
                Knock.y = 0
                Knock.z = 0
            end
        end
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
            filter = TraceFilter(self),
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

        -- Физический объект создаём сразу после установки модели и границ,
        -- иначе коллизия с пропами/игроками появляется с задержкой.
        -- ВАЖНО: PhysicsInit должен идти ДО SetMoveType(MOVETYPE_FLY),
        -- иначе движок сбрасывает тип движения на VPHYSICS и сфера замирает.
        self:PhysicsInit(SOLID_BBOX)
        self:SetMoveType(MOVETYPE_FLY)
        self:SetSolid(SOLID_BBOX)
        self:SetCollisionGroup(COLLISION_GROUP_NPC)
        self:SetGravity(0)

        local Phys = self:GetPhysicsObject()
        if IsValid(Phys) then
            Phys:EnableGravity(false)
        end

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

        self.Phase            = "hover"
        self.PhaseStart       = CurTime()
        self.NextPhaseTime    = CurTime() + math.Rand(1.2, 2.8)
        self.PhaseSeed        = math.random(0, 628) * 0.01
        self.DashGoal         = nil
        self.DashSide         = self.MyTurn

        self.Trail            = nil
        self.TrailOn          = false
        self.TrailThreshold   = math.max(18, (self.Profile.Speed or 12) * 1.5)
        self.KnockVelocity    = Vector(0, 0, 0)
        self.LastMoveTick     = CurTime()

        self.ZeroVelocity   = Vector(0, 0, 0)
        self.MoveVelocity   = Vector(0, 0, 0)
        self.ProbeStart     = Vector(0, 0, 0)
        self.ProbeEnd       = Vector(0, 0, 0)
        self.MoveTrace      = {
            start  = self.ProbeStart,
            endpos = self.ProbeEnd,
            mins   = self.BoundsMins,
            maxs   = self.BoundsMaxs,
            filter = TraceFilter(self),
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
                        filter = TraceFilter(self),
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
            filter = TraceFilter(self, Ply),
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

    function ENT:AddKnockback(Dir, Speed, UpPush)
        if not Dir then return end

        local Len = Dir:Length()
        if Len < 0.001 then
            Dir = Vector(0, 0, 1)
        else
            Dir = Vector(Dir.x / Len, Dir.y / Len, Dir.z / Len)
        end

        local Knock = self.KnockVelocity
        if not Knock then
            Knock = Vector(0, 0, 0)
            self.KnockVelocity = Knock
        end

        Knock.x = Knock.x + Dir.x * Speed
        Knock.y = Knock.y + Dir.y * Speed
        Knock.z = Knock.z + Dir.z * Speed + (UpPush or 0)

        local NewLen = Knock:Length()
        if NewLen > MaxKnockSpeed then
            local Scale = MaxKnockSpeed / NewLen
            Knock.x = Knock.x * Scale
            Knock.y = Knock.y * Scale
            Knock.z = Knock.z * Scale
        end

        local Phys = self:GetPhysicsObject()
        if IsValid(Phys) then
            Phys:Wake()
        end
    end

    local function ShockPushEntity(Self, Center, Target, Strength)
        if not IsValid(Target) or Target == Self then return end

        local TargetCenter = Target:WorldSpaceCenter()
        local Dir = TargetCenter - Center
        local Len = Dir:Length()

        if Len < 1 then
            local Ang = math.random() * math.pi * 2
            Dir = Vector(math.cos(Ang), math.sin(Ang), 0.35)
        else
            Dir = Vector(Dir.x / Len, Dir.y / Len, Dir.z / Len)
        end

        if Target:IsPlayer() then
            local Vel = Target:GetVelocity()
            Target:SetVelocity(Vel * 0.3 + Dir * Strength + Vector(0, 0, 180))
            return
        end

        if Target:GetClass() == ClassName then
            if Target.AddKnockback then
                Target:AddKnockback(Dir, Strength * 1.15, Strength * 0.12)
            else
                Target:SetVelocity(Target:GetVelocity() + Dir * Strength)
            end
            Target.AlertUntil = CurTime() + AlertDuration
            if Target.SetAlert then Target:SetAlert(true) end
            return
        end

        local Phys = Target:GetPhysicsObject()
        if IsValid(Phys) and Phys:IsMotionEnabled() then
            local Mass = math.max(Phys:GetMass(), 1)
            local MassScale = math.Clamp(18 / Mass, 0.35, 1.4)
            local Push = Strength * MassScale
            Phys:Wake()
            Phys:SetVelocity(Phys:GetVelocity() * 0.35 + Dir * Push + Vector(0, 0, 120 * MassScale))
            return
        end

        if Target.SetVelocity and Target:GetMoveType() ~= MOVETYPE_NONE then
            Target:SetVelocity(Target:GetVelocity() * 0.35 + Dir * Strength * 0.7)
        end
    end

    function ENT:ShockPulse(ShockedTarget)
        local Center = self:GetPos()
        local Strength = ShockPushSpeed

        ShockPushEntity(self, Center, ShockedTarget, Strength)

        local Radius = math.max((self.SphereRadius or FallbackRadius) * ShockPushRadius, 320)

        for _, Ent in ipairs(ents.FindInSphere(Center, Radius)) do
            if IsValid(Ent) and Ent ~= self and Ent ~= ShockedTarget then
                local MoveType = Ent:GetMoveType()
                local Phys = Ent:GetPhysicsObject()
                local IsPhysics = IsValid(Phys) and Phys:IsMotionEnabled()

                if Ent:IsPlayer()
                    or Ent:GetClass() == ClassName
                    or IsPhysics
                    or MoveType == MOVETYPE_STEP
                    or MoveType == MOVETYPE_WALK then
                    ShockPushEntity(self, Center, Ent, Strength * 0.75)
                end
            end
        end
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

        self:ShockPulse(Ply)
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
        local BaseSpeed = self.Profile.Speed or 12
        local Orbit = self.Profile.Orbit or 0

        DecayKnock(self, Now)

        if IsValid(self.TargetPlayer) then
            Ply = self.TargetPlayer
            DesiredDistance = self.SphereRadius * self.Profile.Distance
        end

        local Watched = false
        if Ply ~= nil and self.Profile.Watchful then
            if Now >= self.NextWatchCheck then
                self.NextWatchCheck = Now + 0.25
                self.WatchedByTarget = self:IsWatchedBy(Ply)
            end
            Watched = self.WatchedByTarget
        end

        -- Смена стадий поведения
        local Phase = self.Phase or "hover"
        if Now >= (self.NextPhaseTime or 0) then
            Phase = PickNextPhase(Phase)
            self.Phase = Phase
            self.PhaseStart = Now
            local Dur = PhaseDuration[Phase] or PhaseDuration.hover
            self.NextPhaseTime = Now + math.Rand(Dur[1], Dur[2])
            self.DashGoal = nil
            if Phase == "dash" then
                self.DashSide = -(self.DashSide or self.MyTurn or 1)
                if self.DashSide == 0 then self.DashSide = 1 end
            end
        end

        if Watched then
            SetSphereVelocity(self, self.ZeroVelocity)
            return
        end

        local PhaseMul = PhaseSpeedMul[Phase] or 1
        local SpeedCap  = BaseSpeed * PhaseMul
        local MyPos     = self:GetPos()
        local PhaseSeed = self.PhaseSeed or 0
        local GoalX, GoalY, GoalZ

        if Ply ~= nil then
            local TargetPos = Ply:GetPos()
            local Dx = MyPos.x - TargetPos.x
            local Dy = MyPos.y - TargetPos.y
            local LenSqr = Dx * Dx + Dy * Dy

            if LenSqr < 16 then
                Dx = self.MyTurn or 1
                Dy = 0
                LenSqr = 1
            end

            local Len = math.sqrt(LenSqr)
            local NX = Dx / Len
            local NY = Dy / Len

            if Phase == "dash" then
                if self.DashGoal == nil then
                    local BaseAng = math.atan2(NY, NX)
                    local Side    = self.DashSide or 1
                    local Ang     = BaseAng + Side * (1.0 + math.sin(Now * 1.7 + PhaseSeed) * 0.2)
                    local R       = DesiredDistance * (0.45 + math.abs(math.sin(Now * 0.9 + PhaseSeed)) * 0.5)
                    self.DashGoal = Vector(
                        TargetPos.x + math.cos(Ang) * R,
                        TargetPos.y + math.sin(Ang) * R,
                        TargetPos.z + self.HoverHeight + math.sin(Now * 3.1 + PhaseSeed) * self.SphereRadius * 0.45
                    )
                end
                GoalX, GoalY, GoalZ = self.DashGoal.x, self.DashGoal.y, self.DashGoal.z
            elseif Phase == "weave" then
                local Yaw = Orbit + math.sin(Now * 1.15 + PhaseSeed) * 0.95
                local CosYaw = math.cos(Yaw)
                local SinYaw = math.sin(Yaw)
                local RingX = NX * CosYaw - NY * SinYaw
                local RingY = NX * SinYaw + NY * CosYaw
                local R = DesiredDistance * (1 + math.sin(Now * 1.9 + PhaseSeed * 2) * 0.16)
                GoalX = TargetPos.x + RingX * R
                GoalY = TargetPos.y + RingY * R
                GoalZ = TargetPos.z + self.HoverHeight + self.HoverOffset + math.sin(Now * 2.3 + PhaseSeed) * self.SphereRadius * 0.45
            elseif Phase == "hover" then
                local Yaw = Orbit + math.sin(Now * 0.35 + PhaseSeed) * 0.28 + PhaseSeed * 0.02
                local CosYaw = math.cos(Yaw)
                local SinYaw = math.sin(Yaw)
                local RingX = NX * CosYaw - NY * SinYaw
                local RingY = NX * SinYaw + NY * CosYaw
                local R = DesiredDistance * (1.04 + math.sin(Now * 0.6 + PhaseSeed) * 0.04)
                GoalX = TargetPos.x + RingX * R
                GoalY = TargetPos.y + RingY * R
                GoalZ = TargetPos.z + self.HoverHeight + self.HoverOffset + math.sin(Now * 0.9 + PhaseSeed) * self.SphereRadius * 0.12
            else
                local Yaw = math.sin(Now * 0.2 + PhaseSeed) * math.max(Orbit, 0.08)
                local CosYaw = math.cos(Yaw)
                local SinYaw = math.sin(Yaw)
                local RingX = NX * CosYaw - NY * SinYaw
                local RingY = NX * SinYaw + NY * CosYaw
                GoalX = TargetPos.x + RingX * DesiredDistance
                GoalY = TargetPos.y + RingY * DesiredDistance
                GoalZ = TargetPos.z + self.HoverHeight + self.HoverOffset
            end
        else
            local Home = self.HomePos or MyPos
            local OrbitRadius = self.SphereRadius * 3.0
            self.MotionPhase = (self.MotionPhase or 0) + FrameTime() * (Phase == "dash" and 0.8 or 0.12)

            if Phase == "dash" then
                if self.DashGoal == nil then
                    local Side = self.DashSide or 1
                    local Ang  = self.MotionPhase + Side * 1.3
                    self.DashGoal = Vector(
                        Home.x + math.cos(Ang) * OrbitRadius * 1.5,
                        Home.y + math.sin(Ang) * OrbitRadius * 1.5,
                        Home.z + self.HoverHeight + math.sin(Now * 2.3 + PhaseSeed) * self.SphereRadius * 0.5
                    )
                end
                GoalX, GoalY, GoalZ = self.DashGoal.x, self.DashGoal.y, self.DashGoal.z
            elseif Phase == "weave" then
                local Wave = self.MotionPhase * 2
                GoalX = Home.x + math.cos(Wave) * OrbitRadius * 1.35
                GoalY = Home.y + math.sin(Wave * 2) * OrbitRadius * 0.75
                GoalZ = Home.z + self.HoverHeight + math.sin(Now * 1.8 + PhaseSeed) * self.SphereRadius * 0.55
            elseif Phase == "hover" then
                GoalX = Home.x + math.cos(self.MotionPhase) * OrbitRadius * 0.6
                GoalY = Home.y + math.sin(self.MotionPhase) * OrbitRadius * 0.6
                GoalZ = Home.z + self.HoverHeight + math.sin(Now * 1.1 + PhaseSeed) * self.SphereRadius * 0.2
            else
                local CosOrbit = math.cos(self.MotionPhase)
                local SinOrbit = math.sin(self.MotionPhase)
                GoalX = Home.x + CosOrbit * OrbitRadius
                GoalY = Home.y + SinOrbit * OrbitRadius
                GoalZ = Home.z + self.HoverHeight
            end
        end

        local DeltaX = GoalX - MyPos.x
        local DeltaY = GoalY - MyPos.y
        local DeltaZ = GoalZ - MyPos.z
        local Distance = math.sqrt(DeltaX * DeltaX + DeltaY * DeltaY + DeltaZ * DeltaZ)
        local SlowDist = (Phase == "dash") and 48 or StopDistance

        if Distance < SlowDist then
            if Phase == "dash" then
                self.NextPhaseTime = Now
            end
            self.MoveVelocity.x = self.MoveVelocity.x * 0.82
            self.MoveVelocity.y = self.MoveVelocity.y * 0.82
            self.MoveVelocity.z = self.MoveVelocity.z * 0.82
            SetSphereVelocity(self, self.MoveVelocity)
            return
        end

        local Speed
        if Phase == "dash" then
            Speed = SpeedCap
        elseif Phase == "weave" then
            Speed = math.min(SpeedCap, 4 + Distance * SlowFactor * 2.2)
        else
            Speed = math.min(SpeedCap, 4 + Distance * SlowFactor)
        end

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
            SetSphereVelocity(self, self.ZeroVelocity)
            local Lift = math.max(8, self.SphereRadius * 0.15)
            self:SetPos(Vector(MyPos.x, MyPos.y, MyPos.z + Lift))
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

            SetSphereVelocity(self, self.MoveVelocity)
            return
        end

        self.MoveVelocity.x = DirX * Speed
        self.MoveVelocity.y = DirY * Speed
        self.MoveVelocity.z = DirZ * Speed

        SetSphereVelocity(self, self.MoveVelocity)
    end

    function ENT:Think()
        local Now = CurTime()

        if IsAiDisabled() then
            self:SetVelocity(self.ZeroVelocity)
            RemoveTrail(self)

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
        if not Damage then return 0 end

        local Center = self:WorldSpaceCenter()
        local Force = Damage:GetDamageForce()
        local ForceLen = Force and Force:Length() or 0
        local Dir = nil

        if ForceLen > 0.01 then
            Dir = Vector(Force.x / ForceLen, Force.y / ForceLen, Force.z / ForceLen)
        end

        if Dir == nil then
            local Attacker = Damage:GetAttacker()
            if IsValid(Attacker) then
                local Origin = Attacker:IsPlayer() and Attacker:EyePos() or Attacker:GetPos()
                Dir = Center - Origin
            end
        end

        if Dir == nil or Dir:LengthSqr() < 0.01 then
            local HitPos = Damage:GetDamagePosition()
            if HitPos and HitPos:LengthSqr() > 0.01 then
                Dir = Center - HitPos
            else
                Dir = Vector(0, 0, 1)
            end
        end

        local Len = Dir:Length()
        if Len > 0.001 then
            Dir = Vector(Dir.x / Len, Dir.y / Len, Dir.z / Len + 0.14)
        else
            Dir = Vector(0, 0, 1)
        end

        local Dmg = Damage:GetDamage() or 0
        local Strength = math.Clamp(240 + Dmg * 14 + ForceLen * 0.05, 260, 900)
        self:AddKnockback(Dir, Strength, 0)

        return 0
    end

    function ENT:OnInjured(Damage)
        return 0
    end

    function ENT:PhysicsUpdate(Phys)
        if not IsValid(Phys) then return end
        Phys:EnableGravity(false)
    end

    function ENT:OnRemove()
        local Zero = self.ZeroVelocity or Vector(0, 0, 0)
        self:SetVelocity(Zero)
        self:SetAlert(false)
        RemoveTrail(self)
    end

    hook.Add("ShouldCollide", "gmm_sphere_collisions", function(EntA, EntB)
        if not IsValid(EntA) or not IsValid(EntB) then return end

        local AObserver = EntA:GetClass() == ClassName
        local BObserver = EntB:GetClass() == ClassName

        if AObserver and BObserver then
            return false
        end
    end)

    hook.Add("GravGunPunt", "gmm_sphere_inertia", function(Ply, Ent)
        if not IsValid(Ent) or Ent:GetClass() ~= ClassName then return end
        if not IsValid(Ply) or not Ent.AddKnockback then return end

        Ent:AddKnockback(Ply:GetAimVector(), 680, 80)
    end)
end