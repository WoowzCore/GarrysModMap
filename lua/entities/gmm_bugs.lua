-- ======================================================================
-- GMM ENTITY: BUGS CAPSULE (ЖУКИ)
-- STRICT PURE LUA 5.1 ONLY. NO GLUA OPERATORS.
-- ======================================================================
-- Рой жуков-репликаторов (grey goo) в стеклянной капсуле.
-- Капсулу нужно разбить (уроном или сильным ударом), после чего выходит
-- рой. Сервер считает одну оптимизированную колонию: биомассу, радиус,
-- поедание органических поверхностей и пропов, урон игрокам, огонь и
-- голод. Клиент рисует жуков собственной системой частиц на материале
-- "particle/fly/fly": частицы физичные, ползают по поверхностям,
-- прилипают к ним, дёргаются, иногда их уносит ветром.
-- ======================================================================

AddCSLuaFile()

ENT.Type      = "anim"
ENT.Base      = "base_anim"
ENT.PrintName = "ЖУКИ"
ENT.Author    = "Woowz11"
ENT.Category  = "GMM"
ENT.Spawnable = GMM.Func.DoEntitiesUnlock()

ENT.Information = "В стеклянной капсуле спит рой, у которого одна воля на всех.\n" ..
        "Пока стекло цело, он только ждёт. Когда оно ломается, рой запоминает форму комнаты\n" ..
        "и начинает делить её на съедобное и несъедобное.\n\n" ..
        "Плоть, дерево, пластик и всё живое для него — пища; камень, металл и стекло он обходит.\n" ..
        "Вещи он ест иначе, чем людей, и следы после него остаются не только на полу.\n" ..
        "Огонь рой не любит. Голод он переносит хуже. Говорят, у колонии есть предел,\n" ..
        "за которым она начинает есть саму себя, — но что тогда выходит наружу, не записано."

if CLIENT then
    language.Add("gmm_bugs", "ЖУКИ")
end

local ClassName        = "gmm_bugs"
local SphereModel      = "models/woowz11/other/sphere.mdl"
local CapsuleMaterial  = "woowz11/other/pavel_ebanoe_steklo"
local BugMaterial      = "particle/fly/fly"
local BugClusterMaterial = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/particle/bugs"

local ModeCapsule      = 0
local ModeSwarm        = 1

local CapsuleScale     = 0.095
local CapsuleBoneScale = Vector(0.9, 0.9, 1.9)
local CapsuleHealth    = 35
local CapsuleMass      = 3.5
local CapsuleBreakSpeed = 300

local StartRadius      = 40
local MaxRadius        = 1400
local RadiusScale      = 55
local MaxBiomass       = ((MaxRadius - StartRadius) / RadiusScale) ^ 2

local CellSize         = 48
local SurfaceTick      = 0.35
local SurfaceBite      = 0.55
local PropBite         = 0.055
local PropSearchPad    = 60
local MaxColonies      = 10
local MaxCells         = 10000

local FireSensePad     = 260
local FireKillDist     = 140
local FireDrainRate    = 3.0
local BurnDurationBase = 4.0
local BurnDurationPerRadius = 0.006

local StarveDelay      = 30
local StarveRate       = 2.0
local StarveGrace      = 18

local PlayerTick       = 0.5
local PlayerDamageBase = 3.0
local PlayerDamageDiv  = 70

local DecalInterval    = 0.45

local OrganicWords = {
    "flesh", "bloodyflesh", "alienflesh", "zombieflesh", "antlion",
    "armorflesh", "meat", "blood", "gore", "food", "fruit", "watermelon",
    "bone", "chicken", "fish", "egg", "burger", "hotdog", "banana",
    "apple", "bread", "cheese", "gib", "pavel", "pisechnik", "sponge",
    "wood", "grass", "dirt", "mud", "leaves", "foliage", "hay", "straw",
    "plastic"
}

local ForbiddenWords = {
    "metal", "concrete", "tile", "glass", "stone", "brick", "rock",
    "rubber", "carpet", "fabric", "cloth", "paper",
    "cardboard", "drywall", "plaster", "ceramic", "porcelain", "marble",
    "asphalt", "grate", "steel", "iron", "copper", "gold", "silver",
    "vinyl", "foam", "insulation", "styrofoam", "wicker", "bamboo",
    "sand", "snow", "ice"
}

local function MatchWords(Text, Words)
    if Text == nil or Text == "" then return false end
    for i = 1, #Words do
        if string.find(Text, Words[i], 1, true) ~= nil then
            return true
        end
    end
    return false
end

local function DebugLog(Scope, Message)
    print("[GMM] [BUGS][" .. Scope .. "] " .. string.format("%.3f", SysTime()) .. " " .. Message)
end

local function IsOrganicSurface(SurfaceName)
    local Mat = string.lower(SurfaceName or "")
    if Mat == "" then return false end
    if MatchWords(Mat, ForbiddenWords) then return false end
    return MatchWords(Mat, OrganicWords)
end

local function IsOrganicModel(ModelName)
    local Model = string.lower(ModelName or "")
    if Model == "" then return false end
    return MatchWords(Model, OrganicWords)
end

local function ApplyCapsuleModel(Ent)
    local Scope = SERVER and "SV" or "CL"
    local T0 = SysTime()
    Ent:SetModel(SphereModel)
    DebugLog(Scope, "ApplyCapsuleModel SetModel dt=" .. string.format("%.3f", SysTime() - T0))

    T0 = SysTime()
    Ent:SetModelScale(CapsuleScale, 0)
    DebugLog(Scope, "ApplyCapsuleModel SetModelScale dt=" .. string.format("%.3f", SysTime() - T0))

    if Ent.ManipulateBoneScale ~= nil then
        T0 = SysTime()
        local Ok, Err = pcall(Ent.ManipulateBoneScale, Ent, 0, CapsuleBoneScale)
        DebugLog(Scope, "ApplyCapsuleModel ManipulateBoneScale ok=" .. tostring(Ok) ..
                " dt=" .. string.format("%.3f", SysTime() - T0) .. " err=" .. tostring(Err))
    else
        DebugLog(Scope, "ApplyCapsuleModel ManipulateBoneScale unavailable")
    end
end

local function PickSurfaceDecal(SurfaceName)
    local Mat = string.lower(SurfaceName or "")
    if Mat == "" then return "BulletHole" end
    if string.find(Mat, "flesh", 1, true) or string.find(Mat, "blood", 1, true) or
            string.find(Mat, "meat", 1, true) or string.find(Mat, "gore", 1, true) then
        return "Blood"
    end
    if string.find(Mat, "wood", 1, true) then
        return "BulletHoleWood"
    end
    if string.find(Mat, "plastic", 1, true) then
        return "BulletHole"
    end
    if string.find(Mat, "grass", 1, true) or string.find(Mat, "dirt", 1, true) or
            string.find(Mat, "mud", 1, true) then
        return "BulletHole"
    end
    return "BulletHole"
end

function ENT:SetupDataTables()
    self:NetworkVar("Int",   0, "Mode")
    self:NetworkVar("Float", 0, "Radius")
    self:NetworkVar("Float", 1, "Starve")
    self:NetworkVar("Float", 2, "Burn")
    self:NetworkVar("Bool",  0, "Init")
end

if SERVER then
    GMM_S = GMM_S or {}

    local function IsFoodProp(Ent, Self)
        if not IsValid(Ent) or Ent == Self then return false end
        if Ent:IsPlayer() or Ent:IsWeapon() then return false end
        if Ent:GetClass() == ClassName then return false end

        local Class = Ent:GetClass()
        if Class == "prop_physics" or Class == "prop_physics_multiplayer" or
                Class == "prop_dynamic" or Class == "prop_ragdoll" then
            return true
        end
        if Ent:IsNPC() or string.sub(Class, 1, 4) == "npc_" then
            return true
        end
        return false
    end

    local function IsOrganicEntity(Ent)
        if not IsValid(Ent) then return false end
        if Ent:IsNPC() then return true end
        if Ent:GetClass() == "prop_ragdoll" then return true end
        return IsOrganicModel(Ent:GetModel())
    end

    local function CountSwarms()
        local Count = 0
        local All = ents.FindByClass(ClassName)
        for i = 1, #All do
            local Ent = All[i]
            if IsValid(Ent) and Ent.GetMode ~= nil and Ent:GetMode() == ModeSwarm then
                Count = Count + 1
            end
        end
        return Count
    end

    function ENT:SetupCapsulePhysics()
        DebugLog("SV", "SetupCapsulePhysics START")
        local Phys = self:GetPhysicsObject()
        if not IsValid(Phys) then
            DebugLog("SV", "SetupCapsulePhysics PHYSICS NOT FOUND")
            print("[GMM] [ERROR] BUGS CAPSULE PHYSICS NOT FOUND!")
            return
        end

        local T0 = SysTime()
        Phys:SetMass(CapsuleMass)
        Phys:SetMaterial("glass")
        Phys:EnableGravity(true)
        Phys:EnableMotion(true)
        Phys:SetDamping(0.3, 0.5)
        Phys:Wake()
        DebugLog("SV", "SetupCapsulePhysics done dt=" .. string.format("%.3f", SysTime() - T0))
    end

    function ENT:ApplyModeServer()
        local Mode = self:GetMode()
        self.AppliedMode = Mode
        DebugLog("SV", "ApplyModeServer START mode=" .. tostring(Mode))

        if Mode == ModeSwarm then
            self:SetMoveType(MOVETYPE_NONE)
            self:SetSolid(SOLID_NONE)
            local Phys = self:GetPhysicsObject()
            if IsValid(Phys) then
                Phys:EnableGravity(false)
                Phys:EnableMotion(false)
            end
            if (self:GetRadius() or 0) < StartRadius then
                self:SetRadius(StartRadius)
            end
            DebugLog("SV", "ApplyModeServer swarm done")
            return
        end

        local T0 = SysTime()
        ApplyCapsuleModel(self)
        DebugLog("SV", "ApplyModeServer ApplyCapsuleModel total dt=" .. string.format("%.3f", SysTime() - T0))

        T0 = SysTime()
        self:PhysicsInit(SOLID_VPHYSICS)
        DebugLog("SV", "ApplyModeServer PhysicsInit dt=" .. string.format("%.3f", SysTime() - T0))

        T0 = SysTime()
        self:SetMoveType(MOVETYPE_VPHYSICS)
        self:SetSolid(SOLID_VPHYSICS)
        self:SetUseType(SIMPLE_USE)
        DebugLog("SV", "ApplyModeServer move/solid/use dt=" .. string.format("%.3f", SysTime() - T0))

        self:SetupCapsulePhysics()
        self:SetMaxHealth(CapsuleHealth)
        self:SetHealth(CapsuleHealth)
        DebugLog("SV", "ApplyModeServer capsule done")
    end

    function ENT:ResetSwarmState()
        local Now = CurTime()
        self.Biomass        = 0
        self.Cells          = {}
        self.CellCount      = 0
        self.TargetProp     = nil
        self.PropProgress   = 0
        self.NextDecal      = 0
        self.NextSurfaceDecal = 0
        self.NextPlayerTick = Now
        self.NextSurfaceTick = Now + SurfaceTick
        self.NextFireCheck  = Now + 0.3
        self.LastMealTime   = Now
        self.LastFoodSeen   = 0
        self.LastSwarmThink = Now
        self.LastStarveSent = 0
        self.Burning = false
        self.BurnProgress = 0
        self.BurnStart = 0
        self.BurnDuration = 0
        self.LastBurnSent = 0
        self:SetStarve(0)
        self:SetBurn(0)
        self:SetNWVector("GMMBugFood", Vector(0, 0, 0))
        self:SetNWVector("GMMBugBurnPos", Vector(0, 0, 0))
    end

    function ENT:Initialize()
        local T0 = SysTime()
        DebugLog("SV", "Initialize START mode=" .. tostring(self:GetMode()) ..
                " init=" .. tostring(self:GetInit()))

        if not self:GetInit() then
            self:SetMode(ModeCapsule)
            self:SetInit(true)
        end
        if self:GetMode() ~= ModeSwarm then
            self:SetMode(ModeCapsule)
        end

        self.SpawnTime = CurTime()
        self:ResetSwarmState()
        DebugLog("SV", "Initialize ResetSwarmState dt=" .. string.format("%.3f", SysTime() - T0))

        self.AppliedMode = self:GetMode()
        self:ApplyModeServer()

        if self:GetMode() == ModeSwarm then
            self:SetRadius(math.max(self:GetRadius() or 0, StartRadius))
        else
            self:SetRadius(0)
        end
        DebugLog("SV", "Initialize END dt=" .. string.format("%.3f", SysTime() - T0))
    end

    function ENT:Use(Activator)
        if self:GetMode() ~= ModeCapsule then return end
        if not IsValid(Activator) or not Activator:IsPlayer() then return end
        if self:IsPlayerHolding() then return end
        Activator:PickupObject(self)
    end

    function ENT:BreakCapsule()
        if self:GetMode() == ModeSwarm then return end
        if CountSwarms() >= MaxColonies then return end

        local Pos = self:WorldSpaceCenter()
        local Tr = util.TraceLine({
            start  = Pos,
            endpos = Pos - Vector(0, 0, 320),
            mask   = MASK_SOLID_BRUSHONLY,
            filter = self
        })
        local Anchor = self:GetPos()
        if Tr.Hit then Anchor = Tr.HitPos + Tr.HitNormal * 2 end

        self:SetMode(ModeSwarm)
        self:SetRadius(StartRadius)
        self:ResetSwarmState()
        self:ApplyModeServer()
        self:SetPos(Anchor)

        sound.Play("physics/glass/glass_sheet_break1.wav", Pos, 85, 100, 1.0)
        local Eff = EffectData()
        Eff:SetOrigin(Pos)
        Eff:SetMagnitude(2.0)
        Eff:SetScale(1.5)
        util.Effect("GlassImpact", Eff, true, true)
    end

    function ENT:OnTakeDamage(DamageInfo)
        if self:GetMode() ~= ModeCapsule then return end

        local Dmg = DamageInfo:GetDamage()
        local NewHP = self:Health() - Dmg
        if NewHP <= 0 then
            self:SetHealth(0)
            self:BreakCapsule()
        else
            self:SetHealth(NewHP)
        end
    end

    function ENT:PhysicsCollide(Data, Collider)
        if self:GetMode() ~= ModeCapsule then return end
        if CurTime() - (self.SpawnTime or 0) < 0.5 then return end
        if Data.Speed >= CapsuleBreakSpeed then
            self:BreakCapsule()
        end
    end

    function ENT:FindFire()
        local Pos = self:GetPos()
        local Radius = (self:GetRadius() or StartRadius) + FireSensePad
        local Nearby = ents.FindInSphere(Pos, Radius)

        for i = 1, #Nearby do
            local Ent = Nearby[i]
            if IsValid(Ent) and Ent ~= self then
                local IsFire = false
                local Class = Ent:GetClass()
                if Class == "env_fire" or Class == "fire" or Class == "trigger_ignite" then
                    IsFire = true
                end
                if not IsFire and Ent.IsOnFire ~= nil then
                    local Ok, Res = pcall(Ent.IsOnFire, Ent)
                    if Ok and Res then IsFire = true end
                end
                if not IsFire and Ent:IsFlagSet(FL_ONFIRE) then
                    IsFire = true
                end
                if IsFire then return Ent end
            end
        end
        return nil
    end

    function ENT:UpdateRadius()
        if self.Biomass > MaxBiomass then self.Biomass = MaxBiomass end
        if self.Biomass < 0 then self.Biomass = 0 end

        local Radius = StartRadius + math.sqrt(self.Biomass) * RadiusScale
        if Radius > MaxRadius then Radius = MaxRadius end

        if math.abs(Radius - (self:GetRadius() or 0)) >= 0.75 then
            self:SetRadius(Radius)
        end
    end

    function ENT:NibbleSurface()
        local Now = CurTime()
        local Anchor = self:GetPos()
        local Radius = self:GetRadius() or StartRadius
        local X, Y

        self.SurfaceToggle = not self.SurfaceToggle
        if self.SurfaceToggle then
            X = Anchor.x
            Y = Anchor.y
        else
            local Ang = math.Rand(0, math.pi * 2)
            local R = Radius * math.sqrt(math.Rand(0.03, 1))
            X = Anchor.x + math.cos(Ang) * R
            Y = Anchor.y + math.sin(Ang) * R
        end

        local Tr = util.TraceLine({
            start  = Vector(X, Y, Anchor.z + 220),
            endpos = Vector(X, Y, Anchor.z - 320),
            mask   = MASK_SOLID,
            filter = self
        })
        if not Tr.Hit then return end

        local Ent = Tr.Entity
        if IsValid(Ent) and Ent ~= self and Ent:GetClass() ~= "worldspawn" then
            return
        end

        local SurfaceName = ""
        if Tr.SurfaceProps and Tr.SurfaceProps ~= 0 then
            SurfaceName = util.GetSurfacePropName(Tr.SurfaceProps) or ""
        end
        if not IsOrganicSurface(SurfaceName) then return end

        local Key = math.floor(Tr.HitPos.x / CellSize) .. ":" ..
                math.floor(Tr.HitPos.y / CellSize) .. ":" ..
                math.floor(Tr.HitPos.z / CellSize)
        local Remaining = self.Cells[Key]
        if Remaining == nil then
            if (self.CellCount or 0) >= MaxCells then return end
            Remaining = 4.0
            self.Cells[Key] = Remaining
            self.CellCount = (self.CellCount or 0) + 1
        end
        if Remaining <= 0 then return end

        local Bite = math.min(SurfaceBite, Remaining)
        self.Cells[Key] = Remaining - Bite
        self.Biomass = self.Biomass + Bite * 2.0
        self.LastMealTime = Now
        self.LastFoodSeen = Now
        self:SetNWVector("GMMBugFood", Tr.HitPos)

        if Now >= (self.NextSurfaceDecal or 0) then
            self.NextSurfaceDecal = Now + 0.18
            local DecalName = PickSurfaceDecal(SurfaceName)
            local Offset = Vector(math.Rand(-10, 10), math.Rand(-10, 10), math.Rand(-10, 10))
            Offset = Offset - Tr.HitNormal * Offset:Dot(Tr.HitNormal)
            local DecalPos = Tr.HitPos + Offset
            util.Decal(DecalName, DecalPos + Tr.HitNormal * 8, DecalPos - Tr.HitNormal * 8, self)
        end
    end

    function ENT:PlacePropDecal(Target)
        if not IsValid(Target) then return end

        local Center = Target:WorldSpaceCenter()
        local Dir = VectorRand()
        if Dir:LengthSqr() < 0.001 then Dir = Vector(1, 0, 0) end
        Dir:Normalize()

        local Bounds = Target:OBBMaxs() - Target:OBBMins()
        local Reach = math.max(Bounds.x, Bounds.y, Bounds.z) * 0.65 + 24
        local Start = Center + Dir * Reach
        local EndPos = Center

        local Tr = util.TraceLine({
            start  = Start,
            endpos = EndPos,
            mask   = MASK_SOLID,
            filter = self
        })
        if not Tr.Hit or Tr.Entity ~= Target then return end

        local DecalName = IsOrganicEntity(Target) and "Blood" or "Scorch"
        util.Decal(DecalName, Start, EndPos, self)
    end

    function ENT:PropDamageEffect(Target)
        if not IsValid(Target) then return end
        local Pos = Target:WorldSpaceCenter() + VectorRand() * 12
        local Eff = EffectData()
        Eff:SetOrigin(Pos)
        Eff:SetNormal(VectorRand())
        Eff:SetScale(0.8)
        if IsOrganicEntity(Target) then
            Eff:SetColor(BLOOD_COLOR_RED)
            util.Effect("BloodImpact", Eff, true, true)
        else
            Eff:SetMagnitude(1.5)
            util.Effect("GlassImpact", Eff, true, true)
        end
    end

    function ENT:DestroyProp(Target)
        if not IsValid(Target) then return end

        self:PropDamageEffect(Target)

        if Target:IsNPC() then
            Target:TakeDamage(9999, self, self)
        else
            pcall(Target.Fire, Target, "Break")
            Target:TakeDamage(9999, self, self)
            if IsValid(Target) then
                Target:Remove()
            end
        end
    end

    function ENT:NibbleProp()
        local Now = CurTime()
        local Anchor = self:GetPos()
        local Radius = self:GetRadius() or StartRadius

        if self.TargetProp ~= nil and not IsValid(self.TargetProp) then
            self.TargetProp = nil
            self.PropProgress = 0
        end
        if IsValid(self.TargetProp) then
            local TargetPos = self.TargetProp:WorldSpaceCenter()
            local MaxDist = Radius + PropSearchPad + 80
            if Anchor:DistToSqr(TargetPos) > MaxDist * MaxDist then
                self.TargetProp = nil
                self.PropProgress = 0
            end
        end

        if not IsValid(self.TargetProp) then
            local Nearby = ents.FindInSphere(Anchor, Radius + PropSearchPad)
            local Best = nil
            local BestD = math.huge
            for i = 1, #Nearby do
                local Ent = Nearby[i]
                if IsFoodProp(Ent, self) then
                    local D = Anchor:DistToSqr(Ent:WorldSpaceCenter())
                    if D < BestD then
                        BestD = D
                        Best = Ent
                    end
                end
            end
            if Best ~= nil then
                self.TargetProp = Best
                self.PropProgress = 0
                self.NextDecal = Now
            end
        end

        local Target = self.TargetProp
        if not IsValid(Target) then return end

        local Organic = IsOrganicEntity(Target)
        local Value = Organic and 1.2 or 0.8
        local Bite = PropBite * (1 + Radius / 800)
        self.PropProgress = self.PropProgress + Bite
        self.Biomass = self.Biomass + Bite * Value * 1.8
        self.LastMealTime = Now
        self.LastFoodSeen = Now
        self:SetNWVector("GMMBugFood", Target:WorldSpaceCenter())

        if Now >= (self.NextDecal or 0) then
            self.NextDecal = Now + DecalInterval
            self:PlacePropDecal(Target)
            if math.random() < 0.55 then
                self:PropDamageEffect(Target)
            end
        end

        if self.PropProgress >= 1 then
            self:DestroyProp(Target)
            self.Biomass = self.Biomass + (Organic and 5.0 or 3.0)
            self.TargetProp = nil
            self.PropProgress = 0
            self.NextDecal = Now + 0.2
        end
    end

    function ENT:AttackPlayers(Now)
        local Pos = self:GetPos()
        local Radius = self:GetRadius() or StartRadius
        local Damage = PlayerDamageBase + Radius / PlayerDamageDiv
        local Players = player.GetAll()
        local HitAny = false
        local FoodPos = Pos

        for i = 1, #Players do
            local Ply = Players[i]
            if IsValid(Ply) and Ply:Alive() then
                local Diff = Ply:WorldSpaceCenter() - Pos
                if Diff:LengthSqr() <= Radius * Radius and math.abs(Diff.z) <= 220 then
                    Ply:TakeDamage(Damage, self, self)
                    HitAny = true
                    FoodPos = Ply:WorldSpaceCenter()
                    if math.random() < 0.6 then
                        local Eff = EffectData()
                        Eff:SetOrigin(Ply:WorldSpaceCenter() + VectorRand() * 10)
                        Eff:SetNormal(VectorRand())
                        Eff:SetScale(0.7)
                        Eff:SetColor(BLOOD_COLOR_RED)
                        util.Effect("BloodImpact", Eff, true, true)
                    end
                end
            end
        end

        if HitAny then
            self.LastMealTime = Now
            self.LastFoodSeen = Now
            self:SetNWVector("GMMBugFood", FoodPos)
        end
    end

    function ENT:StartBurning(Now, OriginPos)
        if self.Burning then return end
        self.Burning = true
        self.BurnStart = Now
        self.BurnProgress = 0
        local Radius = self:GetRadius() or StartRadius
        self.BurnDuration = BurnDurationBase + Radius * BurnDurationPerRadius
        self.LastBurnSent = 0
        self:SetBurn(0)
        if OriginPos ~= nil then
            self:SetNWVector("GMMBugBurnPos", OriginPos)
        end
        DebugLog("SV", "StartBurning duration=" .. string.format("%.2f", self.BurnDuration))
    end

    function ENT:Think()
        local Now = CurTime()

        if self.AppliedMode ~= self:GetMode() then
            self:ApplyModeServer()
            if self:GetMode() == ModeSwarm then
                self:ResetSwarmState()
            end
        end

        if self:GetMode() ~= ModeSwarm then
            if not self.CapsuleThinkLogged then
                self.CapsuleThinkLogged = true
                DebugLog("SV", "First capsule Think")
            end
            self:NextThink(Now + 0.25)
            return true
        end

        local Dt = math.Clamp(Now - (self.LastSwarmThink or Now), 0, 0.5)
        self.LastSwarmThink = Now

        local Burning = false
        if self.IsOnFire ~= nil then
            local Ok, Res = pcall(self.IsOnFire, self)
            if Ok and Res then Burning = true end
        end
        if not Burning and self:IsFlagSet(FL_ONFIRE) then Burning = true end
        if Burning and not self.Burning then
            local FirePos = self:GetPos() + VectorRand() * 20
            self:StartBurning(Now, FirePos)
        end

        if Now >= (self.NextFireCheck or 0) then
            self.NextFireCheck = Now + 0.4
            local Fire = self:FindFire()
            if Fire ~= nil then
                local FirePos = Fire:WorldSpaceCenter()
                if self:GetPos():DistToSqr(FirePos) <= FireKillDist * FireKillDist then
                    if not self.Burning then
                        self:StartBurning(Now, FirePos)
                    end
                else
                    self.Biomass = math.max(0, self.Biomass - FireDrainRate * 0.4)
                    self:UpdateRadius()
                end
            end
        end

        if self.Burning then
            local BurnDur = self.BurnDuration or 4
            local BurnProgress = math.Clamp((Now - (self.BurnStart or Now)) / math.max(BurnDur, 0.1), 0, 1)
            self.BurnProgress = BurnProgress
            if math.abs(BurnProgress - (self.LastBurnSent or 0)) >= 0.02 then
                self.LastBurnSent = BurnProgress
                self:SetBurn(BurnProgress)
            end
            if self.Biomass > 0 then
                self.Biomass = math.max(0, self.Biomass - BurnDur * 0.1)
                self:UpdateRadius()
            end
            if BurnProgress >= 1 then
                self:Remove()
                return
            end
        end

        local LastMeal = self.LastMealTime or Now
        local StarveRatio = 0
        if Now - LastMeal > StarveDelay then
            self.Biomass = math.max(0, self.Biomass - StarveRate * Dt)
            StarveRatio = math.Clamp((Now - LastMeal - StarveDelay) / (StarveGrace + 30), 0, 1)
            if self.Biomass <= 0 and Now - LastMeal > StarveDelay + StarveGrace then
                self:Remove()
                return
            end
        end
        if math.abs(StarveRatio - (self.LastStarveSent or 0)) >= 0.02 then
            self.LastStarveSent = StarveRatio
            self:SetStarve(StarveRatio)
        end
        if self.LastFoodSeen > 0 and Now - self.LastFoodSeen > 5 then
            self.LastFoodSeen = 0
            self:SetNWVector("GMMBugFood", Vector(0, 0, 0))
        end

        if self.Biomass > MaxBiomass then self.Biomass = MaxBiomass end

        if Now >= (self.NextSurfaceTick or 0) then
            self.NextSurfaceTick = Now + SurfaceTick
            self:NibbleSurface()
            self:NibbleProp()
            self:UpdateRadius()
        end

        if Now >= (self.NextPlayerTick or 0) then
            self.NextPlayerTick = Now + PlayerTick
            self:AttackPlayers(Now)
        end

        self:NextThink(Now + 0.2)
        return true
    end
end

if CLIENT then
    local MaxParticles      = 540
    local ClusterBugCount   = 6
    local InitialBurstMin   = 5
    local InitialBurstMax   = 20
    local EmitBase          = 8
    local EmitPerRadius     = 0.30
    local EmitMax           = 270
    local ThinkInterval     = 0.075
    local CullDistSqr       = 2400 * 2400
    local ParticleMinLife   = 8
    local ParticleMaxLife   = 16
    local CrawlSpeedMin     = 8
    local CrawlSpeedMax     = 24
    local JitterStrength    = 18
    local GustMinInterval   = 12.0
    local GustMaxInterval   = 24.0
    local GustDurationMin   = 2.6
    local GustDurationMax   = 4.6
    local GustFractionMin   = 0.12
    local GustFractionMax   = 0.28
    local GustSpeedMin      = 140
    local GustSpeedMax      = 240
    local GustLiftMin       = 45
    local GustLiftMax       = 100
    local CohesionMax       = 260
    local ClusterChance     = 0.10
    local ClusterSizeMin    = 3
    local ClusterSizeMax    = 6
    local SizeStarveFactor  = 0.70
    local MoundStartCount   = 220
    local MoundMaxLift      = 38
    local MoundRadius       = 180
    local MoundLiftSpeed    = 12
    local FoodAttractPad    = 220
    local SettledRadius     = 46
    local SettledLife       = 120

    local function ParticleSetPos(P, Pos, Dt)
        if P.SetPos ~= nil then
            P:SetPos(Pos)
        elseif P.SetVelocity ~= nil and P.GetPos ~= nil then
            local Cur = P:GetPos()
            if Cur ~= nil then
                P:SetVelocity((Pos - Cur) / math.max(Dt, 0.01))
            end
        end
    end

    local function ParticleSetNormal(P, Normal)
        if P.SetNormal ~= nil then
            P:SetNormal(Normal)
        end
    end

    local function ParticleKill(P)
        if P ~= nil and P.SetDieTime ~= nil then
            P:SetDieTime(0)
        end
    end

    local function RandomTangent(Normal)
        local V = VectorRand()
        local D = V:Dot(Normal)
        V = V - Normal * D
        if V:LengthSqr() < 0.001 then
            V = Normal:Cross(Vector(0, 0, 1))
            if V:LengthSqr() < 0.001 then
                V = Normal:Cross(Vector(1, 0, 0))
            end
        end
        V:Normalize()
        return V
    end

    function ENT:EnsureEmitter()
        if self.Emitter == nil then
            self.Emitter = ParticleEmitter(self:GetPos(), false)
        end
        return self.Emitter
    end

    function ENT:ClearParticles()
        if self.Particles ~= nil then
            for i = 1, #self.Particles do
                ParticleKill(self.Particles[i].P)
            end
        end
        self.Particles = {}
    end

    function ENT:ApplyModeClient()
        local Mode = self:GetMode()
        local Prev = self.DrawnMode
        self.DrawnMode = Mode

        if Mode == ModeSwarm then
            if Prev ~= ModeSwarm then
                self.Particles = self.Particles or {}
                self.EmitAccum = 0
                self.LastSizeScale = 1
                local Ang = math.Rand(0, math.pi * 2)
                self.SwarmDir = Vector(math.cos(Ang), math.sin(Ang), 0)
                self.WanderDir = self.SwarmDir
                self.NextSwarmTurn = CurTime() + math.Rand(2.0, 5.0)
                self.NextGust = CurTime() + math.Rand(GustMinInterval, GustMaxInterval)
                self.SpawnWarmupStart = CurTime()
                local T0 = SysTime()
                self:InitialBurst()
                DebugLog("CL", "ApplyModeClient InitialBurst dt=" .. string.format("%.3f", SysTime() - T0))
            end
            return
        end

        self:ClearParticles()
        ApplyCapsuleModel(self)
        local T0 = SysTime()
        self:SetMaterial(CapsuleMaterial)
        local DtMat = SysTime() - T0
        T0 = SysTime()
        self:SetColor(Color(255, 255, 255, 255))
        DebugLog("CL", "ApplyModeClient SetMaterial dt=" .. string.format("%.3f", DtMat) ..
                " SetColor dt=" .. string.format("%.3f", SysTime() - T0))
    end

    hook.Add("NetworkEntityCreated", "gmm_bugs_debug_netcreate", function(Ent)
        if IsValid(Ent) and Ent:GetClass() == ClassName then
            DebugLog("CL", "NetworkEntityCreated")
        end
    end)

    function ENT:Initialize()
        local T0 = SysTime()
        self.DrawnMode = self:GetMode()
        self.Emitter = nil
        self.Particles = {}
        self.EmitAccum = 0
        self.NextEmit = 0
        self.NextGust = 0
        self.LastSizeScale = 1
        self.SwarmDir = Vector(1, 0, 0)
        self.WanderDir = Vector(1, 0, 0)
        self.NextSwarmTurn = 0
        self.EnvelopeTarget = nil
        self:ApplyModeClient()
        DebugLog("CL", "Initialize END dt=" .. string.format("%.3f", SysTime() - T0))
    end

    function ENT:OnRemove()
        self:ClearParticles()
        if self.Emitter ~= nil then
            self.Emitter:Finish()
            self.Emitter = nil
        end
    end

    function ENT:CreateBugState(Now, Pos, Normal, UseCluster, Desired)
        local Emitter = self:EnsureEmitter()
        if Emitter == nil then return nil end

        local Mat = UseCluster and BugClusterMaterial or BugMaterial
        local P = Emitter:Add(Mat, Pos)
        if P == nil then return nil end

        local Life = math.Rand(ParticleMinLife, ParticleMaxLife)
        local BaseSize = UseCluster and math.Rand(7.5, 12.0) or math.Rand(3.2, 5.6)
        local BaseEndSize = BaseSize * 0.8
        local SizeScale = 1 - SizeStarveFactor * (self:GetStarve() or 0)
        local Burn = self:GetBurn() or 0
        if Burn > 0 then
            local BurnScale = 1 - Burn * 0.75
            BaseSize = BaseSize * BurnScale
            BaseEndSize = BaseEndSize * BurnScale
        end

        P:SetDieTime(Life)
        P:SetStartSize(BaseSize * SizeScale)
        P:SetEndSize(BaseEndSize * SizeScale)
        P:SetStartAlpha(255)
        P:SetEndAlpha(0)
        P:SetVelocity(Vector(0, 0, 0))
        P:SetGravity(Vector(0, 0, 0))
        P:SetColor(math.random(25, 60), math.random(22, 50), math.random(18, 40))
        ParticleSetNormal(P, Normal)
        if P.SetRoll ~= nil then
            P:SetRoll(math.Rand(0, 360))
        end

        Desired = Desired or self.SwarmDir or Vector(1, 0, 0)
        local Dir = Desired - Normal * Desired:Dot(Normal)
        if Dir:LengthSqr() < 0.001 then
            Dir = RandomTangent(Normal)
        else
            Dir:Normalize()
            local Side = Normal:Cross(Dir)
            if Side:LengthSqr() > 0.001 then
                Side:Normalize()
                local Ang = math.Rand(-0.45, 0.45)
                Dir = Dir * math.cos(Ang) + Side * math.sin(Ang)
                Dir = Dir - Normal * Dir:Dot(Normal)
                Dir:Normalize()
            end
        end

        local BurnPos = self:GetNWVector("GMMBugBurnPos", Vector(0, 0, 0))
        local BurnT = 1.0
        if BurnPos ~= nil and BurnPos:LengthSqr() > 1 then
            local Center = self:GetPos()
            local Radius = self:GetRadius() or StartRadius
            local MaxD = math.max(Radius, 1) + 80
            local D = Pos:Distance(BurnPos) / MaxD
            BurnT = math.Clamp(D * 0.85 + math.Rand(-0.08, 0.08), 0, 1)
        end

        local State = {
            P = P,
            Pos = Pos,
            Normal = Normal,
            Dir = Dir,
            BaseSize = BaseSize,
            BaseEndSize = BaseEndSize,
            SizeScale = SizeScale,
            Speed = math.Rand(CrawlSpeedMin, CrawlSpeedMax),
            NextJitter = Now + math.Rand(0.04, 0.2),
            Jitter = Vector(0, 0, 0),
            DieTime = Now + Life,
            IsCluster = UseCluster,
            InWind = false,
            GustAt = nil,
            WindUntil = 0,
            WindVel = Vector(0, 0, 0),
            BurnT = BurnT,
            Dead = false,
            Lift = 0,
            Settled = false,
            HomePos = Pos,
            NextHomeTurn = Now + math.Rand(0.5, 1.5),
            HomeDir = Dir
        }
        self.Particles[#self.Particles + 1] = State
        return State
    end

    function ENT:SpawnBugParticle(Now, Pos, Normal)
        return self:CreateBugState(Now, Pos, Normal, false, self.SwarmDir)
    end

    function ENT:SpawnBugCluster(Now, Pos, Normal, Desired)
        local Count = math.random(ClusterSizeMin, ClusterSizeMax)
        local Side = RandomTangent(Normal)
        local Cross = Normal:Cross(Side)
        if Cross:LengthSqr() < 0.001 then Cross = RandomTangent(Normal) end
        Cross:Normalize()

        local First = nil
        for i = 1, Count do
            local Off = Side * math.Rand(-9, 9) + Cross * math.Rand(-9, 9)
            local CTr = util.TraceLine({
                start  = Pos + Normal * 14 + Off,
                endpos = Pos - Normal * 40 + Off,
                mask   = MASK_SOLID,
                filter = self
            })
            local CPos = Pos + Off
            local CNormal = Normal
            if CTr.Hit then
                CPos = CTr.HitPos + CTr.HitNormal * 1.5
                CNormal = CTr.HitNormal
            end
            local S = self:CreateBugState(Now, CPos, CNormal, true, Desired)
            if S ~= nil and First == nil then First = S end
            if #self.Particles >= MaxParticles then break end
        end
        return First
    end

    function ENT:SpawnBugAtSurface(Center, Radius, Now, AllowCluster)
        if #self.Particles >= MaxParticles then return nil end

        local Dir = self.SwarmDir or Vector(1, 0, 0)
        Dir = Vector(Dir.x, Dir.y, 0)
        if Dir:LengthSqr() < 0.001 then
            Dir = Vector(1, 0, 0)
        else
            Dir:Normalize()
        end
        local Right = Vector(-Dir.y, Dir.x, 0)

        local Spread = math.min(Radius, 220)
        local Along = math.Rand(-0.15, 1.0) * Spread
        local SideOff = math.Rand(-0.5, 0.5) * math.min(Spread, 120)
        local X = Center.x + Dir.x * Along + Right.x * SideOff
        local Y = Center.y + Dir.y * Along + Right.y * SideOff

        local Tr = util.TraceLine({
            start  = Vector(X, Y, Center.z + 180),
            endpos = Vector(X, Y, Center.z - 320),
            mask   = MASK_SOLID,
            filter = self
        })
        if not Tr.Hit then return nil end

        local Pos = Tr.HitPos + Tr.HitNormal * 1.5
        if AllowCluster ~= false and math.random() < ClusterChance then
            return self:SpawnBugCluster(Now, Pos, Tr.HitNormal, self.SwarmDir)
        end
        return self:SpawnBugParticle(Now, Pos, Tr.HitNormal)
    end

    function ENT:InitialBurst()
        local Now = CurTime()
        local Center = self:GetPos()
        local Radius = self:GetRadius() or StartRadius
        local Emitter = self:EnsureEmitter()
        if Emitter ~= nil and Emitter.SetPos ~= nil then
            Emitter:SetPos(Center)
        end

        local Units = math.random(InitialBurstMin, InitialBurstMax)
        for i = 1, Units do
            if #self.Particles >= MaxParticles then break end
            self:SpawnBugAtSurface(Center, Radius, Now, false)
        end
    end

    function ENT:StartWindGust(Now, Center)
        local Particles = self.Particles
        local Count = #Particles
        if Count < 8 then return end

        local Fraction = math.Rand(GustFractionMin, GustFractionMax)
        local LiftCount = math.max(3, math.floor(Count * Fraction))
        local Ang = math.Rand(0, math.pi * 2)
        local Spd = math.Rand(GustSpeedMin, GustSpeedMax)
        local GustDir = Vector(math.cos(Ang), math.sin(Ang), 0)
        local GustLife = math.Rand(GustDurationMin, GustDurationMax)

        local Picked = {}
        local Planned = 0
        local Tries = 0
        while Planned < LiftCount and Tries < LiftCount * 6 do
            Tries = Tries + 1
            local B = Particles[math.random(1, Count)]
            if B ~= nil and not B.InWind and not B.Dead and not B.PickedGust and
                    not B.IsCluster and not B.Settled and B.GustAt == nil and not Picked[B] then
                Picked[B] = true
                B.GustAt = Now + math.Rand(0, GustLife * 0.45)
                Planned = Planned + 1
            end
        end

        self.Gust = {
            Dir = GustDir,
            Start = Now,
            Duration = GustLife,
            Speed = Spd,
            Lift = math.Rand(GustLiftMin, GustLiftMax)
        }
        DebugLog("CL", "StartWindGust planned=" .. tostring(Planned) .. "/" .. tostring(Count) ..
                " duration=" .. string.format("%.2f", GustLife))
    end

    function ENT:UpdateParticles(Now, Dt, Center, Radius, SwarmDir, FoodPos)
        local Particles = self.Particles
        local MaxDist = Radius + 500
        local MaxDistSqr = MaxDist * MaxDist
        local Cohesion = math.min(Radius, CohesionMax)
        local CohesionSqr = Cohesion * Cohesion

        local Starve = self:GetStarve() or 0
        local Burn = self:GetBurn() or 0
        local SizeScale = 1 - SizeStarveFactor * Starve
        if math.abs(SizeScale - (self.LastSizeScale or 1)) >= 0.015 then
            self.LastSizeScale = SizeScale
            for i = 1, #Particles do
                local B = Particles[i]
                if B.P.SetStartSize ~= nil then
                    B.P:SetStartSize(B.BaseSize * B.SizeScale * SizeScale)
                    B.P:SetEndSize(B.BaseEndSize * B.SizeScale * SizeScale)
                end
            end
        end

        local Gust = self.Gust
        local GustEnv = 0
        if Gust ~= nil then
            local T = (Now - Gust.Start) / math.max(Gust.Duration, 0.1)
            if T >= 0 and T <= 1 then
                GustEnv = math.sin(math.pi * T)
                GustEnv = GustEnv * GustEnv
            else
                self.Gust = nil
                Gust = nil
            end
        end
        local GustActive = Gust ~= nil and GustEnv > 0.001
        local GustDir = nil
        if Gust ~= nil then GustDir = Gust.Dir end

        local Count = #Particles
        if Now >= (self.NextClusterCheck or 0) then
            self.NextClusterCheck = Now + 0.4
            local Clusters = {}
            for ci = 1, Count do
                local C = Particles[ci]
                if C.IsCluster and not C.Dead then
                    Clusters[#Clusters + 1] = C
                end
            end
            for ci = 1, #Clusters do
                local A = Clusters[ci]
                local Near = 0
                for cj = 1, #Clusters do
                    if ci ~= cj and A.Pos:DistToSqr(Clusters[cj].Pos) < 900 then
                        Near = Near + 1
                    end
                end
                if Near == 0 then
                    A.Dead = true
                    ParticleKill(A.P)
                end
            end
        end
        local MoundMax = 0
        if Count > MoundStartCount then
            MoundMax = math.min(MoundMaxLift, MoundMaxLift * ((Count - MoundStartCount) / 280))
        end
        local MoundSqr = MoundRadius * MoundRadius

        local HasFood = FoodPos ~= nil and FoodPos:LengthSqr() > 1
        local FoodSqr = 0
        if HasFood then
            local Attract = Radius + FoodAttractPad
            FoodSqr = Attract * Attract
        end

        local FlowDir = SwarmDir or Vector(1, 0, 0)

        for i = #Particles, 1, -1 do
            local B = Particles[i]
            local OutOfRange = (not B.Settled) and (not B.InWind) and Center:DistToSqr(B.Pos) > MaxDistSqr
            if B.Dead or Now >= B.DieTime or Burn > B.BurnT or OutOfRange then
                if not B.Dead then
                    B.Dead = true
                    ParticleKill(B.P)
                end
                table.remove(Particles, i)
            else
                local Pos = B.Pos
                local Normal = B.Normal

                if not B.InWind and not B.Settled and not B.IsCluster and B.GustAt ~= nil and Now >= B.GustAt then
                    B.GustAt = nil
                    B.InWind = true
                    B.WindVel = Vector(0, 0, 0)
                    B.WindUntil = Now + 4.0
                end

                if B.InWind then
                    local Prev = Pos
                    local Vel = B.WindVel
                    if GustActive then
                        local TargetX = GustDir.x * Gust.Speed * GustEnv
                        local TargetY = GustDir.y * Gust.Speed * GustEnv
                        local TargetZ = Gust.Lift * GustEnv
                        local Accel = math.Clamp(Dt * 3.5, 0, 1)
                        Vel.x = Vel.x + (TargetX + math.Rand(-18, 18) - Vel.x) * Accel
                        Vel.y = Vel.y + (TargetY + math.Rand(-18, 18) - Vel.y) * Accel
                        Vel.z = Vel.z + (TargetZ - Vel.z) * Accel
                        B.WindUntil = Now + 1.2
                    else
                        Vel.z = Vel.z - 70 * Dt
                        Vel.x = Vel.x * (1 - math.Clamp(Dt * 0.8, 0, 1))
                        Vel.y = Vel.y * (1 - math.Clamp(Dt * 0.8, 0, 1))
                    end
                    Pos = Pos + Vel * Dt
                    B.WindVel = Vel

                    local Tr = util.TraceLine({
                        start  = Prev,
                        endpos = Pos,
                        mask   = MASK_SOLID,
                        filter = self
                    })
                    if Tr.Hit then
                        B.InWind = false
                        B.WindUntil = 0
                        Pos = Tr.HitPos + Tr.HitNormal * 1.5
                        Normal = Tr.HitNormal
                        B.Pos = Pos
                        B.Normal = Normal
                        B.Jitter = Vector(0, 0, 0)
                        B.Dir = RandomTangent(Normal)
                        ParticleSetPos(B.P, Pos, Dt)
                        ParticleSetNormal(B.P, Normal)

                        local SurfaceName = ""
                        if Tr.SurfaceProps and Tr.SurfaceProps ~= 0 then
                            SurfaceName = util.GetSurfacePropName(Tr.SurfaceProps) or ""
                        end
                        if IsOrganicSurface(SurfaceName) then
                            B.Settled = true
                            B.HomePos = Pos
                            B.HomeDir = B.Dir
                            B.NextHomeTurn = Now + math.Rand(0.4, 1.4)
                            B.DieTime = Now + SettledLife
                        end
                    elseif Now > B.WindUntil then
                        B.InWind = false
                        B.WindVel = Vector(0, 0, 0)
                        B.Pos = Pos
                        ParticleSetPos(B.P, Pos, Dt)
                    else
                        B.Pos = Pos
                        ParticleSetPos(B.P, Pos, Dt)
                    end
                else
                    if Now >= B.NextJitter then
                        B.NextJitter = Now + math.Rand(0.05, 0.18)
                        local J = VectorRand() * JitterStrength
                        J = J - Normal * J:Dot(Normal)
                        B.Jitter = J
                        if math.random() < 0.15 then
                            B.Speed = math.Rand(CrawlSpeedMin, CrawlSpeedMax)
                        end
                    end

                    local Desired = nil
                    if B.Settled then
                        local Home = B.HomePos or Pos
                        local ToHome = Home - Pos
                        if ToHome:LengthSqr() > SettledRadius * SettledRadius then
                            Desired = ToHome
                        else
                            if Now >= (B.NextHomeTurn or 0) then
                                B.NextHomeTurn = Now + math.Rand(0.6, 2.0)
                                B.HomeDir = RandomTangent(Normal)
                            end
                            Desired = B.HomeDir or FlowDir
                        end
                    elseif HasFood and Pos:DistToSqr(FoodPos) <= FoodSqr then
                        Desired = FoodPos - Pos
                        if Desired:LengthSqr() < 1 then Desired = nil end
                    end
                    if Desired == nil then
                        Desired = FlowDir
                        local ToCenter = Center - Pos
                        if ToCenter:LengthSqr() > CohesionSqr then
                            Desired = Vector(ToCenter.x, ToCenter.y, 0)
                        end
                    end

                    local Tangent = Desired - Normal * Desired:Dot(Normal)
                    if Tangent:LengthSqr() > 0.0001 then
                        Tangent:Normalize()
                        local Blend = math.Clamp(Dt * 2.2, 0, 1)
                        local NewDir = B.Dir * (1 - Blend) + Tangent * Blend
                        if NewDir:LengthSqr() > 0.0001 then
                            NewDir:Normalize()
                            B.Dir = NewDir
                        else
                            B.Dir = Tangent
                        end
                    end

                    local Move = B.Dir * B.Speed + B.Jitter
                    Move = Move - Normal * Move:Dot(Normal)
                    Pos = Pos + Move * Dt

                    local Lift = B.Lift or 0
                    local TargetLift = 0
                    if MoundMax > 0 and not B.Settled then
                        local DSqr = Pos:DistToSqr(Center)
                        if DSqr < MoundSqr then
                            TargetLift = MoundMax * (1 - math.sqrt(DSqr) / MoundRadius)
                        end
                    end
                    Lift = Lift + math.Clamp(TargetLift - Lift, -MoundLiftSpeed * Dt, MoundLiftSpeed * Dt)
                    if Lift < 0.05 then Lift = 0 end
                    B.Lift = Lift

                    local Tr = util.TraceLine({
                        start  = Pos + Normal * (14 + Lift),
                        endpos = Pos - Normal * 36,
                        mask   = MASK_SOLID,
                        filter = self
                    })
                    if Tr.Hit then
                        Pos = Tr.HitPos + Tr.HitNormal * (1.5 + Lift)
                        Normal = Tr.HitNormal
                    else
                        local Drop = util.TraceLine({
                            start  = Pos + Vector(0, 0, 24 + Lift),
                            endpos = Pos - Vector(0, 0, 150),
                            mask   = MASK_SOLID,
                            filter = self
                        })
                        if Drop.Hit then
                            Pos = Drop.HitPos + Drop.HitNormal * (1.5 + Lift)
                            Normal = Drop.HitNormal
                        else
                            B.Dead = true
                            ParticleKill(B.P)
                            table.remove(Particles, i)
                            B = nil
                        end
                    end

                    if B ~= nil then
                        local Dir = B.Dir - Normal * B.Dir:Dot(Normal)
                        if Dir:LengthSqr() < 0.0001 then
                            Dir = RandomTangent(Normal)
                        end
                        Dir:Normalize()
                        B.Dir = Dir
                        B.Pos = Pos
                        B.Normal = Normal
                        ParticleSetPos(B.P, Pos, Dt)
                        ParticleSetNormal(B.P, Normal)
                        if B.P.SetRoll ~= nil then
                            B.P:SetRoll(math.atan2(Dir.y, Dir.x) + math.Rand(-0.25, 0.25))
                        end
                    end
                end
            end
        end
    end

    function ENT:Think()
        local Now = CurTime()
        local Mode = self:GetMode()

        if not self.FirstClientThinkLogged then
            self.FirstClientThinkLogged = true
            DebugLog("CL", "First client Think mode=" .. tostring(Mode))
        end

        if self.DrawnMode ~= Mode then
            self:ApplyModeClient()
        end

        if Mode == ModeCapsule then
            self:NextThink(Now + 0.25)
            return true
        end

        local Ply = LocalPlayer()
        if not IsValid(Ply) then
            self:NextThink(Now + 0.25)
            return true
        end

        local Center = self:GetPos()
        if Center:DistToSqr(Ply:GetPos()) > CullDistSqr then
            if #self.Particles > 0 then
                self:ClearParticles()
            end
            self:NextThink(Now + 0.5)
            return true
        end

        local Radius = self:GetRadius() or StartRadius
        local Emitter = self:EnsureEmitter()
        if Emitter ~= nil and Emitter.SetPos ~= nil then
            Emitter:SetPos(Center)
        end

        local Dt = math.Clamp(Now - (self.LastClientThink or Now), 0, 0.2)
        self.LastClientThink = Now

        local Food = self:GetNWVector("GMMBugFood", Vector(0, 0, 0))
        local Desired = nil
        if Food ~= nil and Food:LengthSqr() > 1 then
            local Diff = Food - Center
            Diff.z = 0
            if Diff:LengthSqr() > 9 then
                Desired = Diff:GetNormalized()
            end
        end
        if Desired == nil then
            if Now >= (self.NextSwarmTurn or 0) then
                self.NextSwarmTurn = Now + math.Rand(2.0, 5.0)
                local Ang = math.Rand(0, math.pi * 2)
                self.WanderDir = Vector(math.cos(Ang), math.sin(Ang), 0)
            end
            Desired = self.WanderDir or Vector(1, 0, 0)
        end
        local Cur = self.SwarmDir or Desired
        local Blend = math.Clamp(Dt * 1.2, 0, 1)
        local NewDir = Cur * (1 - Blend) + Desired * Blend
        NewDir.z = 0
        if NewDir:LengthSqr() < 0.001 then
            NewDir = Vector(Desired.x, Desired.y, 0)
        end
        if NewDir:LengthSqr() > 0.001 then
            NewDir:Normalize()
        else
            NewDir = Vector(1, 0, 0)
        end
        self.SwarmDir = NewDir

        if Now >= (self.NextGust or 0) then
            self.NextGust = Now + math.Rand(GustMinInterval, GustMaxInterval)
            self:StartWindGust(Now, Center)
        end

        local Rate = math.min(EmitMax, EmitBase + Radius * EmitPerRadius)
        local Warmup = math.Clamp(0.12 + (Now - (self.SpawnWarmupStart or Now)) / 8, 0.12, 1)
        Rate = Rate * Warmup
        self.EmitAccum = (self.EmitAccum or 0) + Dt * Rate
        local Attempts = 0
        while self.EmitAccum >= 1 and #self.Particles < MaxParticles and Attempts < 32 do
            self.EmitAccum = self.EmitAccum - 1
            Attempts = Attempts + 1
            self:SpawnBugAtSurface(Center, Radius, Now)
        end
        if self.EmitAccum > 32 then self.EmitAccum = 32 end

        self:UpdateParticles(Now, Dt, Center, Radius, self.SwarmDir, Food)

        self:NextThink(Now + ThinkInterval)
        return true
    end

    function ENT:Draw()
        if self:GetMode() == ModeSwarm then return end
        if self.DrawnMode ~= self:GetMode() then
            self:ApplyModeClient()
        end
        if not self.FirstDrawLogged then
            self.FirstDrawLogged = true
            DebugLog("CL", "First capsule Draw")
        end
        local T0 = SysTime()
        self:DrawModel()
        local Dt = SysTime() - T0
        if Dt > 0.05 then
            DebugLog("CL", "Slow DrawModel dt=" .. string.format("%.3f", Dt))
        end
    end
end
