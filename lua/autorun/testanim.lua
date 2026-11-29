-- Source Anim Studio: меню анимаций
-- Положить в garrysmod/lua/autorun/
-- Использование: зажать C, ПКМ по NPC или рэгдоллу -> "Запустить анимацию" / "Остановить анимацию"
-- Анимации должны быть скомпилированы внутри модели сущности ($sequence в её QC).

local NW = "SAS_AnimActive"
local TARGET_NPC   = true
local TARGET_RAG   = true
local MODEL_FILTER = ""      -- пусто = любая модель, у которой есть такая sequence
local RAG_METHOD   = "shadow"     -- "shadow" (мягко) или "teleport" (жёстко)

local ANIMS = {
    { name = "dance_hiphop", loop = true, rate = 1 },
}

local function findAnim(name)
    for _, a in ipairs(ANIMS) do
        if a.name == name then return a end
    end
end

local function canTarget(ent)
    if not IsValid(ent) then return false end
    if MODEL_FILTER ~= "" and string.lower(ent:GetModel() or "") ~= string.lower(MODEL_FILTER) then return false end
    if TARGET_NPC and ent:IsNPC() then return true end
    if TARGET_RAG and ent:GetClass() == "prop_ragdoll" then return true end
    return false
end

local startAnim, stopAnim

if SERVER then
    local active = {}

    stopAnim = function(ent)
        local d = active[ent]
        if not d then return end
        active[ent] = nil
        if IsValid(d.helper) then d.helper:Remove() end
        if not IsValid(ent) then return end
        ent:SetNWBool(NW, false)
        if d.kind == "npc" then
            ent:SetPlaybackRate(1)
            ent:SetNPCState(NPC_STATE_IDLE)
            local idle = ent:SelectWeightedSequence(ACT_IDLE)
            if idle and idle >= 0 then ent:ResetSequence(idle) end
        else
            for i = 0, ent:GetPhysicsObjectCount() - 1 do
                local p = ent:GetPhysicsObjectNum(i)
                if IsValid(p) then p:Wake() end
            end
        end
    end

    startAnim = function(ent, name)
        local a = findAnim(name)
        if not a or not canTarget(ent) then return end
        local seq = ent:LookupSequence(a.name)
        if not seq or seq < 0 then return end
        stopAnim(ent)

        local d = { seq = seq, loop = a.loop, rate = a.rate, cycle = 0 }
        if ent:IsNPC() then
            d.kind = "npc"
            ent:SetNPCState(NPC_STATE_SCRIPT)
            ent:ClearSchedule()
            ent:ResetSequence(seq)
            ent:SetCycle(0)
            ent:SetPlaybackRate(a.rate)
        else
            d.kind = "rag"
            local h = ents.Create("prop_dynamic")
            if not IsValid(h) then return end
            h:SetModel(ent:GetModel())
            h:SetPos(ent:GetPos())
            h:SetAngles(Angle(0, ent:GetAngles().y, 0))
            h:Spawn()
            h:SetNoDraw(true)
            h:SetNotSolid(true)
            h:ResetSequence(seq)
            h:SetPlaybackRate(0)   -- цикл ведём сами, так надёжнее
            h:SetCycle(0)
            d.helper = h
            d.dur = math.max(h:SequenceDuration(seq), 0.01)
        end
        active[ent] = d
        ent:SetNWBool(NW, true)
    end

    local function stepRagdoll(ent, d, dt)
        local h = d.helper
        if not IsValid(h) then return false end
        d.cycle = d.cycle + dt * d.rate / d.dur
        if d.cycle >= 1 then
            if not d.loop then return false end
            d.cycle = d.cycle % 1
        end
        h:SetCycle(d.cycle)
        for i = 0, ent:GetPhysicsObjectCount() - 1 do
            local phys = ent:GetPhysicsObjectNum(i)
            local bone = ent:TranslatePhysBoneToBone(i)
            if IsValid(phys) and bone and bone >= 0 then
                local pos, ang = h:GetBonePosition(bone)
                if pos and ang then
                    phys:Wake()
                    if RAG_METHOD == "teleport" then
                        phys:EnableMotion(true)
                        phys:SetPos(pos)
                        phys:SetAngles(ang)
                        phys:SetVelocity(vector_origin)
                        phys:AddAngleVelocity(-phys:GetAngleVelocity())
                    else
                        phys:ComputeShadowControl({
                            secondstoarrive = 0.03, pos = pos, angle = ang,
                            maxangular = 5000, maxangulardamp = 5000,
                            maxspeed = 100000, maxspeeddamp = 10000,
                            dampfactor = 0.8, teleportdistance = 0, deltatime = dt
                        })
                    end
                end
            end
        end
        return true
    end

    hook.Add("Think", "SAS_AnimThink", function()
        local dt = FrameTime()
        if dt <= 0 then return end
        for ent, d in pairs(active) do
            if not IsValid(ent) then
                if IsValid(d.helper) then d.helper:Remove() end
                active[ent] = nil
            elseif d.kind == "npc" then
                if ent:GetSequence() ~= d.seq then
                    ent:ResetSequence(d.seq)
                    ent:SetPlaybackRate(d.rate)
                end
                if not d.loop and ent:GetCycle() >= 0.98 then stopAnim(ent) end
            else
                if not stepRagdoll(ent, d, dt) then stopAnim(ent) end
            end
        end
    end)
end

local registered = false
local function register()
    if registered or not properties then return end
    registered = true

    properties.Add("sas_anim_play", {
        MenuLabel = "Запустить анимацию",
        Order = 1900,
        MenuIcon = "icon16/control_play_blue.png",
        Filter = function(self, ent, ply) return canTarget(ent) end,
        Action = function(self, ent) end,
        MenuOpen = function(self, option, ent, tr)
            local sub = option:AddSubMenu()
            local any = false
            for _, a in ipairs(ANIMS) do
                if ent:LookupSequence(a.name) >= 0 then
                    any = true
                    sub:AddOption(a.name, function()
                        self:MsgStart()
                        net.WriteEntity(ent)
                        net.WriteString(a.name)
                        self:MsgEnd()
                    end):SetIcon("icon16/film.png")
                end
            end
            if not any then
                sub:AddOption("(в модели нет этих анимаций)"):SetEnabled(false)
            end
        end,
        Receive = function(self, len, ply)
            local ent = net.ReadEntity()
            local name = net.ReadString()
            if not properties.CanBeTargeted(ent, ply) then return end
            if not self:Filter(ent, ply) then return end
            startAnim(ent, name)
        end
    })

    properties.Add("sas_anim_stop", {
        MenuLabel = "Остановить анимацию",
        Order = 1901,
        MenuIcon = "icon16/control_stop_blue.png",
        Filter = function(self, ent, ply)
            return canTarget(ent) and ent:GetNWBool(NW, false)
        end,
        Action = function(self, ent)
            self:MsgStart()
            net.WriteEntity(ent)
            self:MsgEnd()
        end,
        Receive = function(self, len, ply)
            local ent = net.ReadEntity()
            if not properties.CanBeTargeted(ent, ply) then return end
            if not self:Filter(ent, ply) then return end
            stopAnim(ent)
        end
    })
end

hook.Add("Initialize", "SAS_AnimProps", register)
register()
