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
ENT.PrintName = "|||YK1"
ENT.Author    = "Woowz11"
ENT.Category  = "GMM"
ENT.Spawnable = GMM.Func.DoEntitiesUnlock()

ENT.Information = "В стеклянной капсуле спит рой, у которого одна воля на всех.\n" ..
        "Пока стекло цело, он только ждёт. Когда оно ломается, рой запоминает форму комнаты\n" ..
        "и начинает делить её на съедобное и несъедобное.\n\n" ..
        "Плоть, дерево, пластик и всё живое для него - пища; камень, металл и стекло он обходит.\n" ..
        "Вещи он ест иначе, чем людей, и следы после него остаются не только на полу.\n" ..
        "Огонь рой не любит. Голод он переносит хуже. Говорят, у колонии есть предел,\n" ..
        "за которым она начинает есть саму себя, - но что тогда выходит наружу, не записано."

if CLIENT then
    language.Add("gmm_bugs", "|||YK1 from dreams")
end

local ClassName        = "gmm_bugs"
local SphereModel      = "models/xqm/rails/gumball_1.mdl"
local CapsuleMaterial  = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/model/bugs_egg"
local BugMaterial      = "particle/fly/fly"
local BugClusterMaterial = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/particle/bugs"

local ModeCapsule      = 0
local ModeSwarm        = 1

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
local PropBite         = 0.022
local PropSearchPad    = 60
local MaxColonies      = 10
local MaxCells         = 500

local FireSensePad     = 260
local FireKillDist     = 140
local FireDrainRate    = 3.0
local BurnDurationBase = 4.0
local BurnDurationPerRadius = 0.006

local StarveDelay      = 30
local StarveRate       = 2.0
local StarveGrace      = 18

local PlayerTick       = 0.5
local PlayerDamagePerBug = 0.55

local DecalInterval    = 0.45

local OrganicWords = {
    "flesh", "bloodyflesh", "alienflesh", "zombieflesh", "antlion",
    "armorflesh", "meat", "blood", "gore", "food", "fruit", "watermelon",
    "bone", "chicken", "fish", "egg", "burger", "hotdog", "banana",
    "apple", "bread", "cheese", "gib", "pavel", "pisechnik", "sponge",
    "wood", "grass", "dirt", "mud", "leaves", "foliage", "hay", "straw",
    "plastic", "carpet", "fabric", "cloth", "paper"
}

local ForbiddenWords = {
    "metal", "concrete", "tile", "glass", "stone", "brick", "rock",
    "rubber",
    "cardboard", "drywall", "plaster", "ceramic", "porcelain", "marble",
    "asphalt", "grate", "steel", "iron", "copper", "gold", "silver",
    "vinyl", "foam", "insulation", "styrofoam", "wicker", "bamboo",
    "sand", "snow", "ice", "clay", "terracotta", "pottery", "earthenware",
    "stoneware", "flowerpot", "flower_pot", "plantpot", "plant_pot"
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

local function IsAiDisabled()
    if GMM ~= nil and GMM.Func ~= nil and GMM.Func.IsAiDisabled ~= nil then
        local Ok, Res = pcall(GMM.Func.IsAiDisabled)
        if Ok then return Res == true end
    end
    local ConVar__ = GetConVar("ai_disabled")
    return ConVar__ ~= nil and ConVar__:GetBool()
end

local function IsIgnorePlayers()
    if GMM ~= nil and GMM.Func ~= nil and GMM.Func.IsIgnorePlayers ~= nil then
        local Ok, Res = pcall(GMM.Func.IsIgnorePlayers)
        if Ok then return Res == true end
    end
    local ConVar__ = GetConVar("ai_ignoreplayers")
    return ConVar__ ~= nil and ConVar__:GetBool()
end

local function ApplyCapsuleModel(Ent)
    Ent:SetModel(SphereModel)
    Ent:SetMaterial(CapsuleMaterial)
end

function ENT:SetupDataTables()
    self:NetworkVar("Int",   0, "Mode")
    self:NetworkVar("Float", 0, "Radius")
    self:NetworkVar("Float", 1, "Starve")
    self:NetworkVar("Float", 2, "Burn")
    self:NetworkVar("Bool",  0, "Init")
    self:NetworkVar("Bool",  1, "Burning")
end

if SERVER then
    GMM_S = GMM_S or {}

    if not GMM_S.BugsNetInit then
        GMM_S.BugsNetInit = true
        net.Receive("gmm_bugs_touch", function(Len, Ply)
            local Ent = net.ReadEntity()
            local Count = net.ReadUInt(8)
            if not IsValid(Ent) or Ent.DamagePlayerFromTouch == nil then return end
            Ent:DamagePlayerFromTouch(Ply, Count)
        end)
    end

    util.AddNetworkString("gmm_bugs_touch")
    util.AddNetworkString("gmm_bugs_decalex")
    util.AddNetworkString("gmm_bugs_prop")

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

    local function GetPropMaterialNames(Ent)
        local Names = ""
        local Phys = Ent:GetPhysicsObject()
        if IsValid(Phys) and Phys.GetMaterial ~= nil then
            local Ok, Mat = pcall(Phys.GetMaterial, Phys)
            if Ok and isstring(Mat) then Names = Names .. string.lower(Mat) .. " " end
        end
        if Ent.GetMaterial ~= nil then
            local Mat = Ent:GetMaterial()
            if isstring(Mat) then Names = Names .. string.lower(Mat) end
        end
        return Names
    end

    local function IsEdibleProp(Ent, Self)
        if not IsFoodProp(Ent, Self) then return false end
        if Ent:IsNPC() or Ent:GetClass() == "prop_ragdoll" then return true end
        local Model = string.lower(Ent:GetModel() or "")
        local Mats = GetPropMaterialNames(Ent)
        if MatchWords(Model, ForbiddenWords) or MatchWords(Mats, ForbiddenWords) then
            return false
        end
        return true
    end

    if not GMM_S.BugsPropHook then
        GMM_S.BugsPropHook = true
        net.Receive("gmm_bugs_prop", function(Len, Ply)
            local Swarm = net.ReadEntity()
            local Prop = net.ReadEntity()
            if not IsValid(Swarm) or not IsValid(Prop) then return end
            if Swarm.GetMode == nil or Swarm:GetMode() ~= ModeSwarm then return end
            if not IsFoodProp(Prop, Swarm) then return end
            local Center = Swarm:GetPos()
            local Radius = Swarm:GetRadius() or StartRadius
            local MaxDist = Radius + PropSearchPad + 256
            if Prop:WorldSpaceCenter():DistToSqr(Center) > MaxDist * MaxDist then return end
            Swarm.TouchedProps = Swarm.TouchedProps or {}
            Swarm.TouchedProps[Prop] = CurTime()
        end)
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
        local Phys = self:GetPhysicsObject()
        if not IsValid(Phys) then
            print("[GMM] [ERROR] BUGS CAPSULE PHYSICS NOT FOUND!")
            return
        end

        Phys:SetMass(CapsuleMass)
        Phys:SetMaterial("glass")
        Phys:EnableGravity(true)
        Phys:EnableMotion(true)
        Phys:SetDamping(0.3, 0.5)
        Phys:Wake()
    end

    function ENT:ApplyModeServer()
        local Mode = self:GetMode()
        self.AppliedMode = Mode

        if Mode == ModeSwarm then
            self:SetMaterial("")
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
            return
        end

        ApplyCapsuleModel(self)
        self:PhysicsInit(SOLID_VPHYSICS)
        self:SetMoveType(MOVETYPE_VPHYSICS)
        self:SetSolid(SOLID_VPHYSICS)
        self:SetUseType(SIMPLE_USE)

        self:SetupCapsulePhysics()
        self:SetMaxHealth(CapsuleHealth)
        self:SetHealth(CapsuleHealth)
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
        self.TouchCooldown  = {}
        self.TouchedProps   = {}
        self.NextSurfaceTick = Now + SurfaceTick
        self.NextFireCheck  = Now + 0.3
        self.NextEggCheck   = Now + 0.5
        self.FoodPoint      = nil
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
        self:SetBurning(false)
        self:SetNWVector("GMMBugFood", Vector(0, 0, 0))
        self:SetNWVector("GMMBugBurnPos", Vector(0, 0, 0))
        self:SetNWVector("GMMBugOrigin", Vector(0, 0, 0))
        self:SetNWVector("GMMBugNormal", Vector(0, 0, 1))
    end

    function ENT:Initialize()
        if not self:GetInit() then
            self:SetMode(ModeCapsule)
            self:SetInit(true)
        end
        if self:GetMode() ~= ModeSwarm then
            self:SetMode(ModeCapsule)
        end

        self.SpawnTime = CurTime()
        self:ResetSwarmState()

        self.AppliedMode = self:GetMode()
        self:ApplyModeServer()

        if self:GetMode() == ModeSwarm then
            self:SetRadius(math.max(self:GetRadius() or 0, StartRadius))
        else
            self:SetRadius(0)
        end
    end

    function ENT:Use(Activator)
        if self:GetMode() ~= ModeCapsule then return end
        if not IsValid(Activator) or not Activator:IsPlayer() then return end
        if self:IsPlayerHolding() then return end
        Activator:PickupObject(self)
        self:SetMaterial(CapsuleMaterial)
    end

    local function RestoreCapsuleMaterial(Ply, Ent)
        if not IsValid(Ent) or Ent:GetClass() ~= ClassName then return end
        if Ent.GetMode ~= nil and Ent:GetMode() == ModeSwarm then return end
        Ent:SetMaterial(CapsuleMaterial)
    end

    hook.Add("PhysgunPickup", "gmm_bugs_material", RestoreCapsuleMaterial)
    hook.Add("GravGunOnPickedUp", "gmm_bugs_material", RestoreCapsuleMaterial)
    hook.Add("OnPlayerPhysicsPickup", "gmm_bugs_material", RestoreCapsuleMaterial)

    function ENT:BreakCapsule(HitPos, HitNormal)
        if self:GetMode() == ModeSwarm then return end
        if CountSwarms() >= MaxColonies then return end

        local Pos = self:WorldSpaceCenter()
        local BreakPos = Pos
        local Anchor = nil
        local AnchorNormal = nil

        if HitPos ~= nil and HitNormal ~= nil and HitNormal:LengthSqr() > 0.5 then
            local Normal = HitNormal:GetNormalized()
            local Tr = util.TraceLine({
                start  = HitPos + Normal * 16,
                endpos = HitPos - Normal * 32,
                mask   = MASK_SOLID,
                filter = self
            })
            if Tr.Hit and not Tr.StartSolid and Tr.HitNormal:LengthSqr() > 0.5 then
                Anchor = Tr.HitPos + Tr.HitNormal * 2
                AnchorNormal = Tr.HitNormal
            else
                local BackTr = util.TraceLine({
                    start  = HitPos - Normal * 16,
                    endpos = HitPos + Normal * 32,
                    mask   = MASK_SOLID,
                    filter = self
                })
                if BackTr.Hit and not BackTr.StartSolid and BackTr.HitNormal:LengthSqr() > 0.5 then
                    Anchor = BackTr.HitPos + BackTr.HitNormal * 2
                    AnchorNormal = BackTr.HitNormal
                else
                    Anchor = HitPos + Normal * 2
                    AnchorNormal = Normal
                end
            end
        end

        if Anchor == nil and HitPos ~= nil then
            local Tr = util.TraceLine({
                start  = HitPos + Vector(0, 0, 16),
                endpos = HitPos - Vector(0, 0, 320),
                mask   = MASK_SOLID,
                filter = self
            })
            Anchor = HitPos
            if Tr.Hit and not Tr.StartSolid and Tr.HitNormal:LengthSqr() > 0.5 then
                AnchorNormal = Tr.HitNormal
            else
                AnchorNormal = Vector(0, 0, 1)
            end
        end

        if Anchor == nil then
            local Tr = util.TraceLine({
                start  = Pos,
                endpos = Pos - Vector(0, 0, 320),
                mask   = MASK_SOLID_BRUSHONLY,
                filter = self
            })
            Anchor = self:GetPos()
            AnchorNormal = Vector(0, 0, 1)
            if Tr.Hit and not Tr.StartSolid and Tr.HitNormal:LengthSqr() > 0.5 then
                Anchor = Tr.HitPos + Tr.HitNormal * 2
                AnchorNormal = Tr.HitNormal
            end
        end

        self:SetMode(ModeSwarm)
        self:SetRadius(StartRadius)
        self:ResetSwarmState()
        self:SetNWVector("GMMBugOrigin", BreakPos)
        self:SetNWVector("GMMBugNormal", AnchorNormal)
        self:ApplyModeServer()
        self:SetPos(BreakPos)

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
            self:BreakCapsule(DamageInfo:GetDamagePosition())
        else
            self:SetHealth(NewHP)
        end
    end

    function ENT:PhysicsCollide(Data, Collider)
        if self:GetMode() ~= ModeCapsule then return end
        if CurTime() - (self.SpawnTime or 0) < 0.5 then return end
        if Data.Speed >= CapsuleBreakSpeed then
            self:BreakCapsule(Data.HitPos, Data.HitNormal)
        end
    end

    local function IsBurningEntity(Ent)
        if not IsValid(Ent) then return false end
        local Class = Ent:GetClass()
        if Class == "env_fire" or Class == "fire" or Class == "trigger_ignite" then
            return true
        end
        if Ent.IsOnFire ~= nil then
            local Ok, Res = pcall(Ent.IsOnFire, Ent)
            if Ok and Res then return true end
        end
        if Ent:IsFlagSet(FL_ONFIRE) then
            return true
        end
        return false
    end

    function ENT:FindFire()
        local Now = CurTime()
        local Touched = self.TouchedProps or {}
        for Ent, TouchTime in pairs(Touched) do
            if IsValid(Ent) and Now - TouchTime <= 1.2 and IsBurningEntity(Ent) then
                return Ent
            end
        end
        if IsValid(self.TargetProp) and IsBurningEntity(self.TargetProp) then
            return self.TargetProp
        end

        local Pos = self:GetPos()
        local Radius = (self:GetRadius() or StartRadius) + FireSensePad
        local Nearby = ents.FindInSphere(Pos, Radius)

        for i = 1, #Nearby do
            local Ent = Nearby[i]
            if IsValid(Ent) and Ent ~= self and IsBurningEntity(Ent) then
                return Ent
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

    local function IsSurfaceEntity(Ent, Self)
        if not IsValid(Ent) or Ent == Self then return true end
        local Class = Ent:GetClass()
        if Class == "worldspawn" or string.sub(Class, 1, 5) == "func_" or Class == "prop_static" then
            return true
        end
        if Ent:IsPlayer() or Ent:IsNPC() or Class == ClassName then return false end
        if Class == "prop_physics" or Class == "prop_physics_multiplayer" or
                Class == "prop_dynamic" or Class == "prop_ragdoll" then
            return false
        end
        return true
    end

    local function TraceSurfaceAt(Point, Normal, Self)
        local Tr = util.TraceLine({
            start  = Point + Normal * 48,
            endpos = Point - Normal * 256,
            mask   = MASK_SOLID,
            filter = Self
        })
        if not Tr.Hit or Tr.StartSolid or Tr.HitNormal:LengthSqr() < 0.5 then
            Tr = util.TraceLine({
                start  = Point + Vector(0, 0, 48),
                endpos = Point - Vector(0, 0, 512),
                mask   = MASK_SOLID,
                filter = Self
            })
        end
        if not Tr.Hit or Tr.StartSolid or Tr.HitNormal:LengthSqr() < 0.5 then return nil end
        if not IsSurfaceEntity(Tr.Entity, Self) then return nil end
        local SurfaceName = ""
        if Tr.SurfaceProps and Tr.SurfaceProps ~= 0 then
            SurfaceName = util.GetSurfacePropName(Tr.SurfaceProps) or ""
        end
        if not IsOrganicSurface(SurfaceName) then return nil end
        return Tr
    end

    function ENT:NibbleSurface()
        local Now = CurTime()
        local Anchor = self:GetPos()
        local Radius = self:GetRadius() or StartRadius

        local Normal = self:GetNWVector("GMMBugNormal", Vector(0, 0, 1))
        if Normal == nil or Normal:LengthSqr() < 0.5 then
            Normal = Vector(0, 0, 1)
        else
            Normal:Normalize()
        end

        local T1 = Normal:Cross(Vector(0, 0, 1))
        if T1:LengthSqr() < 0.001 then
            T1 = Normal:Cross(Vector(1, 0, 0))
        end
        T1:Normalize()
        local T2 = Normal:Cross(T1)
        if T2:LengthSqr() < 0.001 then
            T2 = Normal:Cross(Vector(0, 1, 0))
        end
        T2:Normalize()

        local Tr = nil
        local FoodPoint = self.FoodPoint
        if FoodPoint ~= nil then
            local Ang = math.Rand(0, math.pi * 2)
            local R = math.Rand(0, 80)
            local Point = FoodPoint + (T1 * math.cos(Ang) + T2 * math.sin(Ang)) * R
            Tr = TraceSurfaceAt(Point, Normal, self)
            if Tr == nil then
                self.FoodPoint = nil
            end
        end

        if Tr == nil then
            self.SurfaceToggle = not self.SurfaceToggle
            local Point = Anchor
            if not self.SurfaceToggle then
                local Ang = math.Rand(0, math.pi * 2)
                local R = Radius * math.sqrt(math.Rand(0.03, 1))
                Point = Anchor + (T1 * math.cos(Ang) + T2 * math.sin(Ang)) * R
            end
            Tr = TraceSurfaceAt(Point, Normal, self)
        end

        if Tr == nil then
            for i = 1, 10 do
                local Ang = math.Rand(0, math.pi * 2)
                local R = Radius * math.sqrt(math.Rand(0.03, 1))
                local Point = Anchor + (T1 * math.cos(Ang) + T2 * math.sin(Ang)) * R
                Tr = TraceSurfaceAt(Point, Normal, self)
                if Tr ~= nil then break end
            end
        end

        if Tr == nil then
            local SearchR = Radius + 120
            for ring = 1, 3 do
                for i = 1, 8 do
                    local Ang = (i / 8) * math.pi * 2 + ring * 0.4
                    local Point = Anchor + (T1 * math.cos(Ang) + T2 * math.sin(Ang)) * SearchR
                    Tr = TraceSurfaceAt(Point, Normal, self)
                    if Tr ~= nil then break end
                end
                if Tr ~= nil then break end
                SearchR = SearchR + 120
            end
        end

        if Tr == nil then return end

        self.FoodPoint = Tr.HitPos
        self.LastFoodSeen = Now
        self:SetNWVector("GMMBugFood", Tr.HitPos)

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
        if Remaining <= 0 then
            self.FoodPoint = nil
            return
        end

        local Bite = math.min(SurfaceBite, Remaining)
        self.Cells[Key] = Remaining - Bite
        self.Biomass = self.Biomass + Bite * 2.0
        self.LastMealTime = Now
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

        net.Start("gmm_bugs_decalex")
        net.WriteEntity(Target)
        net.WriteVector(Tr.HitPos)
        net.WriteVector(Tr.HitNormal)
        net.Broadcast()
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
        local Touched = self.TouchedProps or {}
        self.TouchedProps = Touched

        if self.TargetProp ~= nil and not IsValid(self.TargetProp) then
            self.TargetProp = nil
            self.PropProgress = 0
        end
        if IsValid(self.TargetProp) then
            local TouchTime = Touched[self.TargetProp]
            if TouchTime == nil or Now - TouchTime > 0.8 then
                self.TargetProp = nil
                self.PropProgress = 0
            end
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
                local TouchTime = Touched[Ent]
                if TouchTime ~= nil and Now - TouchTime <= 0.8 and IsEdibleProp(Ent, self) then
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

    function ENT:DamagePlayerFromTouch(Ply, Count)
        if self:GetMode() ~= ModeSwarm then return end
        if not IsValid(Ply) or not Ply:Alive() then return end
        if IsAiDisabled() or IsIgnorePlayers() then return end

        local Now = CurTime()
        local Cooldowns = self.TouchCooldown or {}
        self.TouchCooldown = Cooldowns
        if Now - (Cooldowns[Ply] or 0) < PlayerTick then return end

        local Pos = self:GetPos()
        local Radius = self:GetRadius() or StartRadius
        local MaxReach = Radius + 128
        if Ply:WorldSpaceCenter():DistToSqr(Pos) > MaxReach * MaxReach then return end

        Cooldowns[Ply] = Now

        local Attached = math.Clamp(math.floor(Count or 1), 1, 32)
        local Damage = PlayerDamagePerBug * Attached
        Ply:TakeDamage(Damage, self, self)

        self.LastMealTime = Now
        self.LastFoodSeen = Now
        self:SetNWVector("GMMBugFood", Ply:WorldSpaceCenter())

        local Eff = EffectData()
        Eff:SetOrigin(Ply:WorldSpaceCenter() + VectorRand() * 10)
        Eff:SetNormal(VectorRand())
        Eff:SetScale(0.7)
        Eff:SetColor(BLOOD_COLOR_RED)
        util.Effect("BloodImpact", Eff, true, true)
    end

    function ENT:StartBurning(Now, OriginPos)
        if self.Burning then return end
        self.Burning = true
        self.BurnStart = Now
        self.BurnProgress = 0
        local Radius = self:GetRadius() or StartRadius
        self.BurnDuration = BurnDurationBase + Radius * BurnDurationPerRadius
        self.LastBurnSent = 0
        self:SetBurn(0.01)
        self:SetBurning(true)
        if OriginPos ~= nil then
            self:SetNWVector("GMMBugBurnPos", OriginPos)
        end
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
            self:NextThink(Now + 0.25)
            return true
        end

        if IsAiDisabled() then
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
                local Reach = (self:GetRadius() or StartRadius) + FireKillDist
                if self:GetPos():DistToSqr(FirePos) <= Reach * Reach then
                    if not self.Burning then
                        self:StartBurning(Now, FirePos)
                    end
                else
                    self.Biomass = math.max(0, self.Biomass - FireDrainRate * 0.4)
                    self:UpdateRadius()
                end
            end
        end

        if Now >= (self.NextEggCheck or 0) then
            self.NextEggCheck = Now + 0.5
            local Radius = self:GetRadius() or StartRadius
            local Reach = Radius + PropSearchPad + 80
            local Nearby = ents.FindInSphere(self:GetPos(), Reach)
            for i = 1, #Nearby do
                local Ent = Nearby[i]
                if IsValid(Ent) and Ent ~= self and Ent.GetMode ~= nil and
                        Ent:GetMode() == ModeCapsule and Ent.BreakCapsule ~= nil then
                    Ent:BreakCapsule(Ent:WorldSpaceCenter(), nil)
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
            if Now >= (self.NextBurnSpread or 0) then
                self.NextBurnSpread = Now + 0.5
                local Nearby = ents.FindInSphere(self:GetPos(), 260)
                for i = 1, #Nearby do
                    local Ent = Nearby[i]
                    if IsValid(Ent) and Ent ~= self and Ent.GetMode ~= nil and
                            Ent:GetMode() == ModeSwarm and Ent.StartBurning ~= nil then
                        Ent:StartBurning(Now, self:GetPos())
                    end
                end
            end
            if BurnProgress >= 1 then
                self:Remove()
                return
            end
            self:NextThink(Now + 0.2)
            return true
        end

        local LastMeal = self.LastMealTime or Now
        local StarveRatio = 0
        if Now - LastMeal > StarveDelay then
            self.Biomass = math.max(0, self.Biomass - StarveRate * Dt)
            StarveRatio = math.Clamp((Now - LastMeal - StarveDelay) / StarveGrace, 0, 1)
            if StarveRatio >= 1 then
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

        self:NextThink(Now + 0.2)
        return true
    end
end

if CLIENT then
    local MaxParticles      = 540
    local ClusterBugCount   = 6
    local InitialBurstMin   = 5
    local InitialBurstMax   = 20
    local EmitBase          = 4
    local EmitPerRadius     = 0.12
    local EmitMax           = 120
    local ThinkInterval     = 0.075
    local CullDistSqr       = 2400 * 2400
    local ParticleLife      = 999999
    local FadeInTime        = 0.8
    local FadeOutTime       = 1.8
    local BurnFadeTime      = 0.9
    local CrawlSpeedMin     = 16
    local CrawlSpeedMax     = 42
    local JitterStrength    = 22
    local WanderTurnMin     = 1.2
    local WanderTurnMax     = 3.2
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
    local ClusterChance     = 0.03
    local ClusterSizeMin    = 3
    local ClusterSizeMax    = 6
    local ClusterMinNeighbors = 7
    local ClusterDensitySqr = 60 * 60
    local ClusterIsolationSqr = 42 * 42
    local SizeStarveFactor  = 1.0
    local MoundStartCount   = 220
    local MoundMaxLift      = 38
    local MoundRadius       = 180
    local MoundLiftSpeed    = 12
    local FoodAttractPad    = 220
    local SettledRadius     = 46
    local RollSpeedMin      = 8
    local RollSpeedMax      = 30
    local RollTurnMin       = 1.0
    local RollTurnMax       = 2.8
    local ClusterRollSpeedMin = 0
    local ClusterRollSpeedMax = 6
    local ClusterRollTurnMin = 3.5
    local ClusterRollTurnMax = 8.0
    local DecalSendInterval = 0.25
    local TouchRadius       = 26
    local TouchRadiusSqr    = TouchRadius * TouchRadius
    local TouchHeight       = 56
    local TouchHeightSqr    = TouchHeight * TouchHeight
    local TouchSendInterval = 0.2
    local PropTouchInterval = 0.2
    local PropTouchPad      = 20
    local StuckMinTime      = 5.0
    local StuckMaxTime      = 12.0
    local StuckChance       = 0.55
    local StuckTouchDist    = 24
    local StuckTouchDistSqr = StuckTouchDist * StuckTouchDist
    local FireSpreadRadius  = 44
    local FireSpreadRadiusSqr = FireSpreadRadius * FireSpreadRadius
    local FireBurnMin       = 2.5
    local FireBurnMax       = 4.5
    local FireRunSpeedMin   = 55
    local FireRunSpeedMax   = 95
    local EggBugCount       = 14
    local EggBugSizeMin     = 1.8
    local EggBugSizeMax     = 3.2
    local EggBugSpeedMin    = 8
    local EggBugSpeedMax    = 22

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

    local BugsDecalPath = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/bugs_decal"
    local BugsDecalMat = nil

    local function GetBugsDecalMat()
        if BugsDecalMat == nil then
            BugsDecalMat = Material(BugsDecalPath)
        end
        return BugsDecalMat
    end

    local function PlaceBugsDecal(Ent, Pos, Normal, WidthScale, HeightScale)
        local Mat = GetBugsDecalMat()
        if Mat == nil or Pos == nil or Normal == nil then return end
        if Normal:LengthSqr() < 0.0001 then return end
        if not IsValid(Ent) then Ent = game.GetWorld() end
        util.DecalEx(Mat, Ent, Pos, Normal, Color(255, 255, 255, 255),
                WidthScale or math.Rand(0.9, 1.5), HeightScale or math.Rand(0.9, 1.5))
    end

    net.Receive("gmm_bugs_decalex", function()
        local Ent = net.ReadEntity()
        local Pos = net.ReadVector()
        local Normal = net.ReadVector()
        if Pos == nil or Normal == nil then return end
        if Normal:LengthSqr() < 0.0001 then return end
        Normal:Normalize()
        PlaceBugsDecal(Ent, Pos + Normal * 0.5, Normal)
    end)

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

    local function IsStickableEntity(Ent)
        if not IsValid(Ent) then return false end
        if Ent:IsPlayer() then
            if IsAiDisabled() or IsIgnorePlayers() then return false end
            return true
        end
        local Class = Ent:GetClass()
        if Class == ClassName then return false end
        if Class == "prop_physics" or Class == "prop_physics_multiplayer" or
                Class == "prop_dynamic" or Class == "prop_ragdoll" then
            return true
        end
        if Ent:IsNPC() or string.sub(Class, 1, 4) == "npc_" then
            return true
        end
        return false
    end

    local function StickParticleToEntity(B, Ent, Pos, Normal, Now)
        if not IsStickableEntity(Ent) or Pos == nil or Normal == nil then return false end
        if Normal:LengthSqr() < 0.0001 then return false end
        Normal:Normalize()
        local LocalPos = Ent:WorldToLocal(Pos)
        local LocalTip = Ent:WorldToLocal(Pos + Normal)
        local LocalNormal = LocalTip - LocalPos
        if LocalNormal:LengthSqr() < 0.0001 then return false end
        local Dir = B.Dir or RandomTangent(Normal)
        local LocalDir = Ent:WorldToLocal(Pos + Dir) - LocalPos
        B.StuckEnt = Ent
        B.StuckLocal = LocalPos
        B.StuckNormal = LocalNormal
        B.StuckDir = LocalDir
        B.StuckUntil = Now + math.Rand(StuckMinTime, StuckMaxTime)
        B.InWind = false
        B.LongFall = false
        B.Settled = false
        B.WindVel = Vector(0, 0, 0)
        B.Jitter = Vector(0, 0, 0)
        B.GustAt = nil
        return true
    end

    local function IgniteBugParticle(B, Now)
        if B == nil or B.Dead or B.Burning then return end
        B.Burning = true
        B.BurnStart = Now
        B.BurnEnd = Now + math.Rand(FireBurnMin, FireBurnMax)
        B.NextFireSpread = Now + math.Rand(0.15, 0.35)
        B.Settled = false
        B.StuckEnt = nil
        B.StuckLocal = nil
        B.StuckNormal = nil
        B.StuckDir = nil
        B.InWind = false
        B.LongFall = false
        B.WindVel = Vector(0, 0, 0)
        B.GustAt = nil
        B.Speed = math.Rand(FireRunSpeedMin, FireRunSpeedMax)
        B.NextWanderTurn = Now
        if B.P.SetColor ~= nil then
            B.P:SetColor(255, math.random(115, 165), math.random(15, 40))
        end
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

    function ENT:InitEggParticles()
        self:ClearParticles()
        local Emitter = self:EnsureEmitter()
        if Emitter == nil then return end
        local Mins = self:OBBMins()
        local Maxs = self:OBBMaxs()
        local Center = (Mins + Maxs) * 0.5
        local Half = (Maxs - Mins) * 0.5
        if Half:LengthSqr() < 1 then Half = Vector(8, 8, 8) end
        local Now = CurTime()
        for i = 1, EggBugCount do
            local P = Emitter:Add(BugMaterial, self:LocalToWorld(Center))
            if P ~= nil then
                local Size = math.Rand(EggBugSizeMin, EggBugSizeMax)
                P:SetDieTime(999999)
                P:SetStartSize(Size)
                P:SetEndSize(Size)
                P:SetStartAlpha(255)
                P:SetEndAlpha(255)
                P:SetVelocity(Vector(0, 0, 0))
                P:SetGravity(Vector(0, 0, 0))
                P:SetColor(math.random(25, 60), math.random(22, 50), math.random(18, 40))
                local LocalPos = Vector(
                    Center.x + math.Rand(-0.6, 0.6) * Half.x,
                    Center.y + math.Rand(-0.6, 0.6) * Half.y,
                    Center.z + math.Rand(-0.6, 0.6) * Half.z
                )
                local Dir = VectorRand()
                if Dir:LengthSqr() < 0.001 then Dir = Vector(1, 0, 0) end
                Dir:Normalize()
                local Roll = math.Rand(0, 360)
                local RollSpeed = math.Rand(-40, 40)
                if P.SetRoll ~= nil then P:SetRoll(Roll) end
                if P.SetRollDelta ~= nil then P:SetRollDelta(RollSpeed) end
                self.Particles[#self.Particles + 1] = {
                    P = P,
                    InsideEgg = true,
                    LocalPos = LocalPos,
                    LocalVel = Dir * math.Rand(EggBugSpeedMin, EggBugSpeedMax),
                    Center = Center,
                    Half = Half,
                    Roll = Roll,
                    RollSpeed = RollSpeed,
                    NextTurn = Now + math.Rand(0.3, 1.0),
                    Dead = false
                }
            end
        end
    end

    function ENT:UpdateEggParticles(Now, Dt)
        local Particles = self.Particles
        if Particles == nil then return end
        local Mins = self:OBBMins()
        local Maxs = self:OBBMaxs()
        local Center = (Mins + Maxs) * 0.5
        local Half = (Maxs - Mins) * 0.5
        if Half:LengthSqr() < 1 then Half = Vector(8, 8, 8) end
        for i = 1, #Particles do
            local B = Particles[i]
            if B.InsideEgg then
                if Now >= (B.NextTurn or 0) then
                    B.NextTurn = Now + math.Rand(0.25, 0.8)
                    local Dir = VectorRand()
                    if Dir:LengthSqr() < 0.001 then Dir = Vector(1, 0, 0) end
                    Dir:Normalize()
                    B.LocalVel = Dir * math.Rand(EggBugSpeedMin, EggBugSpeedMax)
                end
                local Pos = B.LocalPos + B.LocalVel * Dt
                local Rel = Pos - Center
                local NX = Rel.x / math.max(Half.x, 0.1)
                local NY = Rel.y / math.max(Half.y, 0.1)
                local NZ = Rel.z / math.max(Half.z, 0.1)
                local LenSqr = NX * NX + NY * NY + NZ * NZ
                if LenSqr > 0.81 then
                    local Scale = 0.9 / math.sqrt(LenSqr)
                    Rel = Rel * Scale
                    Pos = Center + Rel
                    local Inward = -Rel
                    if Inward:LengthSqr() > 0.0001 then
                        Inward:Normalize()
                        B.LocalVel = Inward * math.Rand(EggBugSpeedMin, EggBugSpeedMax)
                    end
                    B.NextTurn = Now + math.Rand(0.2, 0.6)
                end
                B.LocalPos = Pos
                ParticleSetPos(B.P, self:LocalToWorld(Pos), Dt)
                if B.P.SetRoll ~= nil then
                    B.Roll = (B.Roll or 0) + (B.RollSpeed or 0) * Dt
                    B.P:SetRoll(B.Roll)
                end
            end
        end
    end

    function ENT:ApplyModeClient()
        local Mode = self:GetMode()
        local Prev = self.DrawnMode
        self.DrawnMode = Mode

        if Mode == ModeSwarm then
            if Prev ~= ModeSwarm then
                self:ClearParticles()
                self.Particles = self.Particles or {}
                self.EmitAccum = 0
                self.LastSizeScale = 1
                local Ang = math.Rand(0, math.pi * 2)
                self.SwarmDir = Vector(math.cos(Ang), math.sin(Ang), 0)
                self.WanderDir = self.SwarmDir
                self.NextSwarmTurn = CurTime() + math.Rand(2.0, 5.0)
                self.NextGust = CurTime() + math.Rand(GustMinInterval, GustMaxInterval)
                self.SpawnWarmupStart = CurTime()
                self:InitialBurst()
            end
            return
        end

        self:ClearParticles()
        ApplyCapsuleModel(self)
        self:SetColor(Color(255, 255, 255, 255))
        if Mode == ModeCapsule then
            self:InitEggParticles()
        end
    end

    function ENT:Initialize()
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

        local Life = ParticleLife
        local BaseSize = UseCluster and math.Rand(7.5, 12.0) or math.Rand(3.2, 5.6)
        local BaseEndSize = BaseSize * 0.8
        local SizeScale = 1
        local Burn = self:GetBurn() or 0
        if Burn > 0 then
            local BurnScale = 1 - Burn * 0.75
            BaseSize = BaseSize * BurnScale
            BaseEndSize = BaseEndSize * BurnScale
        end

        P:SetDieTime(Life)
        P:SetStartSize(0)
        P:SetEndSize(0)
        P:SetStartAlpha(255)
        P:SetEndAlpha(255)
        P:SetVelocity(Vector(0, 0, 0))
        P:SetGravity(Vector(0, 0, 0))
        P:SetColor(math.random(25, 60), math.random(22, 50), math.random(18, 40))
        ParticleSetNormal(P, Normal)

        local RollMin = RollSpeedMin
        local RollMax = RollSpeedMax
        local TurnMin = RollTurnMin
        local TurnMax = RollTurnMax
        if UseCluster then
            RollMin = ClusterRollSpeedMin
            RollMax = ClusterRollSpeedMax
            TurnMin = ClusterRollTurnMin
            TurnMax = ClusterRollTurnMax
        end

        local Roll = math.Rand(0, 360)
        local RollSpeed = math.Rand(RollMin, RollMax)
        if math.random() < 0.5 then RollSpeed = -RollSpeed end
        if P.SetRoll ~= nil then
            P:SetRoll(Roll)
        end
        if P.SetRollDelta ~= nil then
            P:SetRollDelta(RollSpeed)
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
            BornTime = Now,
            DieTime = Now + Life,
            FadeTime = FadeOutTime,
            CurrentSize = 0,
            Dying = false,
            IsCluster = UseCluster,
            InWind = false,
            LongFall = false,
            GustAt = nil,
            WindUntil = 0,
            WindVel = Vector(0, 0, 0),
            BurnT = BurnT,
            Burning = false,
            BurnStart = 0,
            BurnEnd = 0,
            NextFireSpread = 0,
            Dead = false,
            Lift = 0,
            Settled = false,
            HomePos = Pos,
            NextHomeTurn = Now + math.Rand(0.5, 1.5),
            HomeDir = Dir,
            Roll = Roll,
            RollSpeed = RollSpeed,
            NextRollTurn = Now + math.Rand(TurnMin, TurnMax),
            WanderDir = Dir,
            NextWanderTurn = Now + math.Rand(WanderTurnMin, WanderTurnMax),
            NextColonySpawn = 0,
            ColonySpawned = false
        }
        self.Particles[#self.Particles + 1] = State
        return State
    end

    function ENT:SpawnBugParticle(Now, Pos, Normal, Desired)
        return self:CreateBugState(Now, Pos, Normal, false, Desired or self.SwarmDir)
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
                start  = Pos + Normal * 8 + Off,
                endpos = Pos - Normal * 48 + Off,
                mask   = MASK_SOLID,
                filter = self
            })
            local CPos = Pos + Off
            local CNormal = Normal
            if CTr.Hit and not CTr.StartSolid and CTr.HitNormal:LengthSqr() > 0.5 then
                CPos = CTr.HitPos + CTr.HitNormal * 1.5
                CNormal = CTr.HitNormal
            end
            local S = self:CreateBugState(Now, CPos, CNormal, true, Desired)
            if S ~= nil and First == nil then First = S end
            if #self.Particles >= MaxParticles then break end
        end
        return First
    end

    function ENT:CountNearbyBugs(Pos, DistSqr)
        local Particles = self.Particles
        local Count = 0
        for i = 1, #Particles do
            local B = Particles[i]
            if not B.Dead and B.Pos:DistToSqr(Pos) <= DistSqr then
                Count = Count + 1
            end
        end
        return Count
    end

    function ENT:SpawnBugAtSurface(Center, Radius, Now, AllowCluster)
        if #self.Particles >= MaxParticles then return nil end

        local Normal = self:GetNWVector("GMMBugNormal", Vector(0, 0, 1))
        if Normal == nil or Normal:LengthSqr() < 0.5 then
            Normal = Vector(0, 0, 1)
        else
            Normal:Normalize()
        end

        local Dir = self.SwarmDir or Vector(1, 0, 0)
        Dir = Dir - Normal * Dir:Dot(Normal)
        if Dir:LengthSqr() < 0.001 then
            Dir = RandomTangent(Normal)
        else
            Dir:Normalize()
        end
        local Right = Normal:Cross(Dir)
        if Right:LengthSqr() < 0.001 then
            Right = RandomTangent(Normal)
        else
            Right:Normalize()
        end

        local Spread = math.min(Radius, 220)
        local Along = math.Rand(-0.15, 1.0) * Spread
        local SideOff = math.Rand(-0.5, 0.5) * math.min(Spread, 120)
        local Point = Center + Dir * Along + Right * SideOff

        local Tr = util.TraceLine({
            start  = Point + Normal * 48,
            endpos = Point - Normal * 192,
            mask   = MASK_SOLID,
            filter = self
        })
        if not Tr.Hit or Tr.StartSolid or Tr.HitNormal:LengthSqr() < 0.5 then
            Tr = util.TraceLine({
                start  = Point + Vector(0, 0, 48),
                endpos = Point - Vector(0, 0, 256),
                mask   = MASK_SOLID,
                filter = self
            })
        end
        if not Tr.Hit or Tr.StartSolid or Tr.HitNormal:LengthSqr() < 0.5 then return nil end

        local Pos = Tr.HitPos + Tr.HitNormal * 1.5
        if AllowCluster ~= false and math.random() < ClusterChance and
                self:CountNearbyBugs(Pos, ClusterDensitySqr) >= ClusterMinNeighbors then
            return self:SpawnBugCluster(Now, Pos, Tr.HitNormal, self.SwarmDir)
        end
        return self:SpawnBugParticle(Now, Pos, Tr.HitNormal)
    end

    function ENT:InitialBurst()
        local Now = CurTime()
        local Center = self:GetPos()
        local Emitter = self:EnsureEmitter()
        if Emitter ~= nil and Emitter.SetPos ~= nil then
            Emitter:SetPos(Center)
        end

        local Origin = self:GetNWVector("GMMBugOrigin", Center)
        if Origin == nil or Origin:LengthSqr() < 1 then
            Origin = Center
        end
        local Normal = self:GetNWVector("GMMBugNormal", Vector(0, 0, 1))
        if Normal == nil or Normal:LengthSqr() < 0.5 then
            Normal = Vector(0, 0, 1)
        else
            Normal:Normalize()
        end

        local SpawnPos = Origin
        local SpawnNormal = Normal

        local Units = math.random(InitialBurstMin, InitialBurstMax)
        for i = 1, Units do
            if #self.Particles >= MaxParticles then break end
            local Dir = RandomTangent(SpawnNormal)
            local S = self:SpawnBugParticle(Now, SpawnPos, SpawnNormal, Dir)
            if S ~= nil then
                S.BornTime = Now - FadeInTime
                S.CurrentSize = S.BaseSize * S.SizeScale
                if S.P.SetStartSize ~= nil then
                    S.P:SetStartSize(S.CurrentSize)
                end
                if S.P.SetEndSize ~= nil then
                    S.P:SetEndSize(S.CurrentSize)
                end
                S.Speed = math.Rand(CrawlSpeedMin * 2.0, CrawlSpeedMax * 2.0)
                S.NextWanderTurn = Now + math.Rand(1.0, 2.2)
                S.BurstUntil = Now + 1.4
                local Out = SpawnNormal * math.Rand(0.2, 0.8) + RandomTangent(SpawnNormal) * math.Rand(0.6, 1.0)
                if Out:LengthSqr() > 0.0001 then
                    Out:Normalize()
                    S.InWind = true
                    S.LongFall = false
                    S.WindStart = Now
                    S.WindUntil = Now + math.Rand(0.5, 1.0)
                    S.WindVel = Out * math.Rand(120, 220)
                    S.GustAt = nil
                end
            end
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
                    not B.IsCluster and not B.Settled and not B.Burning and B.GustAt == nil and not Picked[B] then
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
    end

    function ENT:UpdateParticles(Now, Dt, Center, Radius, SwarmDir, FoodPos)
        local Particles = self.Particles
        local Cohesion = math.min(Radius, CohesionMax)
        local CohesionSqr = Cohesion * Cohesion

        local Starve = self:GetStarve() or 0
        local Burn = self:GetBurn() or 0
        local SwarmBurning = (self.GetBurning ~= nil and self:GetBurning()) or Burn > 0
        local StarveScale = 1 - SizeStarveFactor * Starve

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
                if C.IsCluster and not C.Dead and not C.Dying then
                    Clusters[#Clusters + 1] = C
                end
            end
            for ci = 1, #Clusters do
                local A = Clusters[ci]
                local Near = 0
                for cj = 1, #Particles do
                    local B = Particles[cj]
                    if B ~= A and not B.Dead and A.Pos:DistToSqr(B.Pos) < ClusterIsolationSqr then
                        Near = Near + 1
                        break
                    end
                end
                if Near == 0 then
                    A.Dying = true
                    A.FadeTime = FadeOutTime
                    A.DieTime = math.min(A.DieTime, Now + FadeOutTime)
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
            if B.Dead or Now >= B.DieTime then
                if not B.Dead then
                    B.Dead = true
                    ParticleKill(B.P)
                end
                table.remove(Particles, i)
            else
                if SwarmBurning and not B.Burning then
                    IgniteBugParticle(B, Now)
                end
                if B.Burning and Now >= (B.BurnEnd or 0) then
                    B.Burning = false
                    if not B.Dying then
                        B.Dying = true
                        B.FadeTime = 0.5
                        B.DieTime = math.min(B.DieTime, Now + 0.5)
                    end
                end

                local Age = Now - (B.BornTime or Now)
                local FadeScale = 1
                if Age < FadeInTime then
                    FadeScale = math.Clamp(Age / FadeInTime, 0, 1)
                end
                local Remaining = B.DieTime - Now
                local EndFade = B.FadeTime or FadeOutTime
                if Remaining < EndFade then
                    local OutScale = math.Clamp(Remaining / EndFade, 0, 1)
                    if OutScale < FadeScale then FadeScale = OutScale end
                end
                local BurnScale = B.Burning and 1.25 or 1
                local DesiredSize = B.BaseSize * B.SizeScale * StarveScale * FadeScale * BurnScale
                if math.abs(DesiredSize - (B.CurrentSize or -1)) >= 0.08 then
                    B.CurrentSize = DesiredSize
                    if B.P.SetStartSize ~= nil then
                        B.P:SetStartSize(DesiredSize)
                    end
                    if B.P.SetEndSize ~= nil then
                        B.P:SetEndSize(DesiredSize)
                    end
                end

                local Pos = B.Pos
                local Normal = B.Normal

                if not B.InWind and not B.Settled and not B.IsCluster and not B.Burning and B.GustAt ~= nil and Now >= B.GustAt then
                    B.GustAt = nil
                    B.StuckEnt = nil
                    B.StuckLocal = nil
                    B.StuckNormal = nil
                    B.StuckDir = nil
                    B.InWind = true
                    B.LongFall = true
                    B.WindStart = Now
                    B.WindVel = Vector(0, 0, 0)
                    B.WindUntil = Now + 4.0
                end

                if Now >= (B.NextRollTurn or 0) then
                    local TurnMin = RollTurnMin
                    local TurnMax = RollTurnMax
                    local SpeedMin = RollSpeedMin
                    local SpeedMax = RollSpeedMax
                    if B.IsCluster then
                        TurnMin = ClusterRollTurnMin
                        TurnMax = ClusterRollTurnMax
                        SpeedMin = ClusterRollSpeedMin
                        SpeedMax = ClusterRollSpeedMax
                    end
                    B.NextRollTurn = Now + math.Rand(TurnMin, TurnMax)
                    local NewRollSpeed = math.Rand(SpeedMin, SpeedMax)
                    if math.random() < 0.5 then NewRollSpeed = -NewRollSpeed end
                    B.RollSpeed = NewRollSpeed
                    if B.P.SetRollDelta ~= nil then
                        B.P:SetRollDelta(NewRollSpeed)
                    end
                end
                if B.P.SetRollDelta == nil and B.P.SetRoll ~= nil then
                    B.Roll = (B.Roll or 0) + (B.RollSpeed or 0) * Dt
                    B.P:SetRoll(B.Roll)
                end

                if B.StuckEnt ~= nil then
                    local Ent = B.StuckEnt
                    if IsValid(Ent) and Now < (B.StuckUntil or 0) then
                        local WPos = Ent:LocalToWorld(B.StuckLocal)
                        local WTip = Ent:LocalToWorld(B.StuckLocal + B.StuckNormal)
                        local WNorm = WTip - WPos
                        if WNorm:LengthSqr() > 0.0001 then
                            WNorm:Normalize()
                            local WDir = Ent:LocalToWorld(B.StuckLocal + B.StuckDir) - WPos
                            WDir = WDir - WNorm * WDir:Dot(WNorm)
                            if WDir:LengthSqr() > 0.0001 then
                                WDir:Normalize()
                                B.Dir = WDir
                            end
                            B.Pos = WPos
                            B.Normal = WNorm
                            ParticleSetPos(B.P, WPos, Dt)
                            ParticleSetNormal(B.P, WNorm)
                        end
                    else
                        B.StuckEnt = nil
                        B.StuckLocal = nil
                        B.StuckNormal = nil
                        B.StuckDir = nil
                    end
                end

                if B.StuckEnt == nil then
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
                        if B.LongFall and Now - (B.WindStart or Now) < 12 then
                            B.WindUntil = Now + 0.6
                        end
                    end
                    Pos = Pos + Vel * Dt
                    B.WindVel = Vel

                    local Tr = util.TraceLine({
                        start  = Prev,
                        endpos = Pos,
                        mask   = MASK_SOLID,
                        filter = self
                    })
                    if Tr.Hit and not Tr.StartSolid and Tr.HitNormal:LengthSqr() > 0.5 then
                        B.InWind = false
                        B.LongFall = false
                        B.WindUntil = 0
                        Pos = Tr.HitPos + Tr.HitNormal * 1.5
                        Normal = Tr.HitNormal
                        B.Pos = Pos
                        B.Normal = Normal
                        B.Jitter = Vector(0, 0, 0)
                        B.Dir = RandomTangent(Normal)
                        ParticleSetPos(B.P, Pos, Dt)
                        ParticleSetNormal(B.P, Normal)

                        if not B.Burning and math.random() < StuckChance then
                            StickParticleToEntity(B, Tr.Entity, Pos, Normal, Now)
                        end

                        local SurfaceName = ""
                        if Tr.SurfaceProps and Tr.SurfaceProps ~= 0 then
                            SurfaceName = util.GetSurfacePropName(Tr.SurfaceProps) or ""
                        end
                        if B.StuckEnt == nil and IsOrganicSurface(SurfaceName) then
                            B.Settled = true
                            B.HomePos = Pos
                            B.HomeDir = B.Dir
                            B.NextHomeTurn = Now + math.Rand(0.4, 1.4)
                            B.NextColonySpawn = Now + math.Rand(1.5, 4.0)
                            B.ColonySpawned = false
                        end
                    elseif Now > B.WindUntil then
                        B.InWind = false
                        B.LongFall = false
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
                        if B.Burning then
                            B.Speed = math.Rand(FireRunSpeedMin, FireRunSpeedMax)
                        elseif B.BurstUntil ~= nil and Now < B.BurstUntil then
                            B.Speed = math.Rand(CrawlSpeedMin * 2.0, CrawlSpeedMax * 2.0)
                        elseif math.random() < 0.15 then
                            B.Speed = math.Rand(CrawlSpeedMin, CrawlSpeedMax)
                        end
                    end
                    if Now >= (B.NextWanderTurn or 0) then
                        B.NextWanderTurn = Now + math.Rand(WanderTurnMin, WanderTurnMax)
                        B.WanderDir = RandomTangent(Normal)
                    end

                    local Desired = nil
                    if B.Burning then
                        if Now >= (B.NextWanderTurn or 0) then
                            B.NextWanderTurn = Now + math.Rand(0.25, 0.6)
                            B.WanderDir = RandomTangent(Normal)
                        end
                        Desired = B.WanderDir or FlowDir
                        if Now >= (B.NextFireSpread or 0) then
                            B.NextFireSpread = Now + math.Rand(0.18, 0.4)
                            for j = 1, #Particles do
                                local O = Particles[j]
                                if O ~= B and not O.Dead and not O.Burning and
                                        O.Pos:DistToSqr(Pos) <= FireSpreadRadiusSqr then
                                    IgniteBugParticle(O, Now)
                                end
                            end
                        end
                    elseif B.Settled then
                        if not B.ColonySpawned and Now >= (B.NextColonySpawn or 0) then
                            B.ColonySpawned = true
                            if #self.Particles < MaxParticles then
                                local ColonyPos = B.HomePos or Pos
                                self:SpawnBugCluster(Now, ColonyPos, Normal, B.HomeDir or FlowDir)
                            end
                        end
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
                        local Wander = B.WanderDir
                        if Wander ~= nil then
                            Desired = FlowDir * 0.65 + Wander * 0.75
                            if Desired:LengthSqr() < 0.0001 then Desired = FlowDir end
                        else
                            Desired = FlowDir
                        end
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
                        start  = Pos + Normal * 4,
                        endpos = Pos - Normal * 72,
                        mask   = MASK_SOLID,
                        filter = self
                    })
                    if Tr.Hit and not Tr.StartSolid and Tr.HitNormal:LengthSqr() > 0.5 then
                        Pos = Tr.HitPos + Tr.HitNormal * (1.5 + Lift)
                        Normal = Tr.HitNormal
                        if not B.Burning and IsStickableEntity(Tr.Entity) and math.random() < StuckChance then
                            StickParticleToEntity(B, Tr.Entity, Pos, Normal, Now)
                        end
                    else
                        local Drop = util.TraceLine({
                            start  = Pos + Vector(0, 0, 32 + Lift),
                            endpos = Pos - Vector(0, 0, 600),
                            mask   = MASK_SOLID,
                            filter = self
                        })
                        if Drop.Hit and not Drop.StartSolid and Drop.HitNormal:LengthSqr() > 0.5 then
                            Lift = 0
                            B.Lift = 0
                            Pos = Drop.HitPos + Drop.HitNormal * 1.5
                            Normal = Drop.HitNormal
                        else
                            B.Dying = true
                            B.FadeTime = BurnFadeTime
                            B.DieTime = math.min(B.DieTime, Now + BurnFadeTime)
                            Pos = B.Pos
                            Normal = B.Normal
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
                    end
                end
                end
            end
        end
    end

    function ENT:SendPropTouch(Now)
        if Now < (self.NextPropTouch or 0) then return end
        local Particles = self.Particles
        local Count = #Particles
        if Count == 0 then return end
        self.NextPropTouch = Now + PropTouchInterval

        local Center = self:GetPos()
        local Radius = self:GetRadius() or StartRadius
        local Nearby = ents.FindInSphere(Center, Radius + PropSearchPad)
        for i = 1, #Nearby do
            local Ent = Nearby[i]
            if IsStickableEntity(Ent) then
                local Bounds = Ent:OBBMaxs() - Ent:OBBMins()
                local Bound = Bounds:Length() * 0.5 + PropTouchPad
                local BoundSqr = Bound * Bound
                local EntCenter = Ent:WorldSpaceCenter()
                local Touched = false
                for pi = 1, Count do
                    local B = Particles[pi]
                    if not B.Dead and not B.Burning and B.Pos:DistToSqr(EntCenter) <= BoundSqr then
                        local Near = Ent:NearestPoint(B.Pos)
                        local DistSqr = Near:DistToSqr(B.Pos)
                        if DistSqr <= PropTouchPad * PropTouchPad then
                            Touched = true
                            if B.StuckEnt == nil and DistSqr <= StuckTouchDistSqr and math.random() < StuckChance then
                                local Dir = B.Pos - Near
                                if Dir:LengthSqr() < 0.0001 then Dir = B.Normal end
                                StickParticleToEntity(B, Ent, Near, Dir, Now)
                            end
                            break
                        end
                    end
                end
                if Touched and not Ent:IsPlayer() then
                    net.Start("gmm_bugs_prop")
                    net.WriteEntity(self)
                    net.WriteEntity(Ent)
                    net.SendToServer()
                end
            end
        end
    end

    function ENT:SendSurfaceDecal(Now)
        if Now < (self.NextSurfaceDecalSend or 0) then return end
        local Particles = self.Particles
        local Count = #Particles
        if Count == 0 then return end
        self.NextSurfaceDecalSend = Now + DecalSendInterval

        for i = 1, 3 do
            local B = Particles[math.random(1, Count)]
            if B ~= nil and not B.Dead and not B.InWind and not B.Burning and B.Normal ~= nil then
                local Pos = B.Pos
                local Normal = B.Normal
                local Tr = util.TraceLine({
                    start  = Pos + Normal * 8,
                    endpos = Pos - Normal * 56,
                    mask   = MASK_SOLID,
                    filter = self
                })
                if Tr.Hit then
                    local SurfaceName = ""
                    if Tr.SurfaceProps and Tr.SurfaceProps ~= 0 then
                        SurfaceName = util.GetSurfacePropName(Tr.SurfaceProps) or ""
                    end
                    if IsOrganicSurface(SurfaceName) then
                        PlaceBugsDecal(Tr.Entity, Tr.HitPos + Tr.HitNormal * 0.5, Tr.HitNormal)
                        return
                    end
                end
            end
        end
    end

    function ENT:SendTouchDamage(Now)
        if IsAiDisabled() or IsIgnorePlayers() then return end
        if Now < (self.NextTouchSend or 0) then return end
        local Particles = self.Particles
        local Count = #Particles
        if Count == 0 then return end

        local Ply = LocalPlayer()
        if not IsValid(Ply) or not Ply:Alive() then return end
        local PlyCenter = Ply:WorldSpaceCenter()

        local TouchingCount = 0
        for i = 1, Count do
            local B = Particles[i]
            if not B.Dead and not B.Burning then
                local Pos = B.Pos
                local DX = Pos.x - PlyCenter.x
                local DY = Pos.y - PlyCenter.y
                local DZ = Pos.z - PlyCenter.z
                if B.StuckEnt == Ply or (DX * DX + DY * DY <= TouchRadiusSqr and DZ * DZ <= TouchHeightSqr) then
                    TouchingCount = TouchingCount + 1
                end
            end
        end
        if TouchingCount == 0 then return end

        self.NextTouchSend = Now + TouchSendInterval
        net.Start("gmm_bugs_touch")
        net.WriteEntity(self)
        net.WriteUInt(math.min(TouchingCount, 255), 8)
        net.SendToServer()
    end

    function ENT:Think()
        local Now = CurTime()
        local Mode = self:GetMode()

        if self.DrawnMode ~= Mode then
            self:ApplyModeClient()
        end

        if Mode == ModeCapsule then
            if IsAiDisabled() then
                self:NextThink(Now + 0.25)
                return true
            end
            local Dt = math.Clamp(Now - (self.LastClientThink or Now), 0, 0.2)
            self.LastClientThink = Now
            if self.Particles == nil or #self.Particles == 0 then
                self:InitEggParticles()
            end
            self:UpdateEggParticles(Now, Dt)
            self:NextThink(Now + 0.05)
            return true
        end

        if IsAiDisabled() then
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
        self:SendPropTouch(Now)
        self:SendSurfaceDecal(Now)
        self:SendTouchDamage(Now)

        self:NextThink(Now + ThinkInterval)
        return true
    end

    function ENT:Draw()
        if self:GetMode() == ModeSwarm then return end
        if self.DrawnMode ~= self:GetMode() then
            self:ApplyModeClient()
        end
        if self:GetMaterial() ~= CapsuleMaterial then
            self:SetMaterial(CapsuleMaterial)
        end
        self:DrawModel()
    end
end