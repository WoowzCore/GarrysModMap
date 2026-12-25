GMM_C.Environment = {}

GMM_C.Environment.AmbientSounds = {}
GMM_C.Environment.Particles     = {}
GMM_C.Environment.Zones         = {}
GMM_C.Environment.Nav           = {}
GMM_C.Environment.RadioAudibleUntil = 0
GMM_C.Environment.ActiveRadios  = {} -- { [radio_entity] = { pos, range, expire } }

GMM_C.Environment.NotifyRadioAudible = function(Duration, RadioPos, RadioRange, RadioKey)
    local Until__ = RealTime() + (tonumber(Duration) or 0.4)
    if Until__ > GMM_C.Environment.RadioAudibleUntil then
        GMM_C.Environment.RadioAudibleUntil = Until__
    end
    if RadioPos and RadioRange then
        local Key = RadioKey or RadioPos
        GMM_C.Environment.ActiveRadios[Key] = {
            pos = RadioPos,
            range = RadioRange,
            expire = Until__
        }
    end
end

local MUSIC_RETRY_DELAY      = 5
local MUSIC_REQUEST_INTERVAL = 2

local AMBIENT_FADE_OUT_SPEED = 2
local AMBIENT_RETURN_DELAY   = 3
local AMBIENT_FADE_IN_SPEED  = 0.5
local AMBIENT_RADIO_FADE_OUT_SPEED = 1.2
local AMBIENT_RADIO_FADE_IN_SPEED  = 0.6
local AMBIENT_SILENCE_FADE_SPEED   = 2
local MUSIC_DUCK_FADE_OUT_SPEED    = 1.5
local MUSIC_DUCK_FADE_IN_SPEED     = 0.8

local Ambient = {
    CreateGeneration = 0,
    LastUpdate       = 0,
    Mute             = 1,
    ReturnAt         = 0,
    RadioMute        = 1,
    RadioReturnAt    = 0,
    SilenceMute      = 1,
    SilenceWasOn     = false
}

local Music = {
    Channel    = nil,
    OldChannel = nil,
    RequestId  = 0,
    Pending    = false,
    State      = nil,
    RetryAt    = 0,
    RequestAt  = 0,
    Duck       = 1,
    VoidMute   = 1,
    LengthSent = false
}

local ParticleSpawners = {
    Bubbles = function(Position)
        effects.Bubbles(Position, Position, 1, 200)
    end,
    Fly = function(Position)
        PrecacheParticleSystem("fly_child")
        ParticleEffect("fly_child", Position, Angle(0, 0, 0))
    end,
    Cockroach = function(Position)
        PrecacheParticleSystem("roach_fx_4")
        ParticleEffect("roach_fx_4", Position, Angle(0, 0, 0))
    end,
    Droplet = function(Position, AngleValue, Power)
        local FinalAngle = AngleValue
        if type(AngleValue) == "function" then
            FinalAngle = AngleValue()
        end
        GMM_C.Func.SpawnRainDrop(Position, nil, FinalAngle, Power)
    end
}

local function Approach(Current, Target, Speed, Delta)
    local Next = Current + (Target - Current) * math.Clamp(Delta * Speed, 0, 1)
    if math.abs(Next - Target) < 0.002 then return Target end
    return Next
end

local function SafeUrlEncode(Url)
    if type(Url) ~= "string" or Url == "" then return "" end
    return string.gsub(Url, "[^%w%-%_%.%~%!%*%'%(%);%:%@%&%=%+%$,%/%?%%%#]", function(Char)
        return string.format("%%%02X", string.byte(Char))
    end)
end

local function GetMusicVolume()
    if GMM.ConVars ~= nil and GMM.ConVars.GetInt ~= nil then
        local Ok, Value = pcall(GMM.ConVars.GetInt, "music_volume")
        if Ok and type(Value) == "number" then
            return math.Clamp(Value, 0, 200) / 100
        end
    end
    return 0.1
end

local function IsVoidActive()
    if GMM_C.Func == nil or GMM_C.Func.IsVoidActive == nil then return false end
    local Ok, Active = pcall(GMM_C.Func.IsVoidActive)
    return Ok and Active == true
end

local function GetSilenceTarget()
    local Silence = GMM_C.Silence
    if type(Silence) ~= "table" then return 0 end
    return Silence.Active == true and 1 or 0
end

local function SmoothStep(Value)
    Value = math.Clamp(Value, 0, 1)
    return Value * Value * (3 - 2 * Value)
end

local function IsChannelStopped(Channel)
    if not IsValid(Channel) then return false end
    if Channel.GetState == nil then return false end
    local Ok, State = pcall(Channel.GetState, Channel)
    return Ok and State == GMOD_CHANNEL_STOPPED
end

local function ResolveAmbientPosition(Target)
    if type(Target) ~= "number" then return Target, true end

    local Positions = GMM_C.Data and GMM_C.Data.Positions
    if not Positions then return GMM.Constant.ErrorPosition, true end

    local Position = Positions[Target]
    if Position == nil then return GMM.Constant.ErrorPosition, true end
    if TypeID(Position) ~= TYPE_VECTOR then return GMM.Constant.ErrorPosition, false end

    return Position, true
end

local function StartMusicTrack(State, IsRetry)
    if type(State) ~= "table" or type(State.Url) ~= "string" or State.Url == "" then return end

    Music.RequestId = Music.RequestId + 1
    local RequestId = Music.RequestId
    Music.Pending = true
    Music.RetryAt = 0
    Music.LengthSent = false

    if not IsRetry then
        if IsValid(Music.OldChannel) then Music.OldChannel:Stop() end
        Music.OldChannel = nil
        if IsValid(Music.Channel) then
            Music.OldChannel = Music.Channel
            Music.Channel = nil
        end
    end

    local Generation = State.Generation
    local Position = State.Position
    local EncodedUrl = SafeUrlEncode(State.Url)

    sound.PlayURL(EncodedUrl, "noblock", function(Channel, ErrID, ErrName)
        if RequestId ~= Music.RequestId then
            if IsValid(Channel) then Channel:Stop() end
            return
        end

        Music.Pending = false

        if not IsValid(Channel) then
            Music.RetryAt = RealTime() + MUSIC_RETRY_DELAY
            print("[GMM] [MAP_MUSIC] TRACK LOAD FAILED: " .. tostring(ErrID) .. " " .. tostring(ErrName))
            return
        end

        Channel:SetVolume(0)
        Channel:Play()

        local Length = Channel:GetLength()
        if Length > 1 and State.Elapsed > 1 then
            Channel:SetTime(math.min(State.Elapsed, Length - 0.5))
        end

        if IsValid(Music.Channel) and Music.Channel ~= Channel then
            Music.Channel:Stop()
        end
        Music.Channel = Channel

        if Length > 1 then
            Music.LengthSent = true
            net.Start("gmm_MapMusic_Length")
            net.WriteUInt(Generation, 32)
            net.WriteUInt(Position, 16)
            net.WriteFloat(Length)
            net.SendToServer()
        end
    end)
end

local function UpdateAmbientSounds(CurrentTime)
    local MaxMusicVolume = 0
    local AmbientSounds = GMM_C.Environment.AmbientSounds
    local CameraPosition = GMM_C.CameraPosition
    local SilenceOn = GetSilenceTarget() > 0.5

    for i = #AmbientSounds, 1, -1 do
        local Sound = AmbientSounds[i]
        local Channel = Sound.channel

        if not IsValid(Channel) then
            Sound.channel = nil
            Channel = nil
        end

        if Channel ~= nil then
            if IsChannelStopped(Channel) and Sound.startTime ~= nil then
                Sound.startTime = nil
            end
            if SilenceOn then
                Sound.startTime = nil
            else
                local Length = Channel:GetLength()
                if Sound.isUrl or Length == nil or Length <= 0 then
                    if Sound.startTime == nil then
                        Sound.startTime = CurrentTime
                        Channel:Play()
                    end
                elseif Sound.startTime == nil or (CurrentTime - Sound.startTime > ((Length / Sound.speed) + Sound.delay)) then
                    Sound.startTime = CurrentTime
                    Channel:Play()
                end
            end

            local Position, Valid = ResolveAmbientPosition(Sound.target)
            if not Valid and Sound.valid then
                print("[GMM] [ERROR] FAILED SET TARGET TO SOUND [" .. Sound.file .. "]! TARGET [" .. tostring(Sound.target) .. "] IS NOT VECTOR!")
                Sound.valid = false
            end

            local Distance = CameraPosition:Distance(Position)
            local SpatialVolume
            if Distance <= Sound.minDist then
                SpatialVolume = 1
            elseif Distance >= Sound.maxDist or Sound.maxDist <= Sound.minDist then
                SpatialVolume = 0
            else
                SpatialVolume = 1 - ((Distance - Sound.minDist) / (Sound.maxDist - Sound.minDist))
            end

            local RawVolume = SpatialVolume * Sound.volume
            if not Sound.valid or not Valid then RawVolume = 0 end
            Sound.rawVolume = RawVolume

            if Sound.music then
                local Level = math.Clamp(RawVolume, 0, 1)
                if Level > MaxMusicVolume then MaxMusicVolume = Level end
            end
        elseif Sound.RequestChannel ~= nil and CurrentTime >= (Sound.retryAt or 0) then
            Sound.startTime = nil
            Sound.rawVolume = 0
            Sound.RequestChannel()
        end
    end

    return MaxMusicVolume
end

local function UpdateAmbientMix(CurrentTime, Delta, MusicAudible, CameraPosition)
    if MusicAudible then
        Ambient.ReturnAt = CurrentTime + AMBIENT_RETURN_DELAY
        Ambient.Mute = Approach(Ambient.Mute, 0, AMBIENT_FADE_OUT_SPEED, Delta)
    elseif CurrentTime >= Ambient.ReturnAt then
        Ambient.Mute = Approach(Ambient.Mute, 1, AMBIENT_FADE_IN_SPEED, Delta)
    end

    Ambient.SilenceMute = Approach(Ambient.SilenceMute, GetSilenceTarget() > 0.5 and 0 or 1, AMBIENT_SILENCE_FADE_SPEED, Delta)

    local BestRadioMute = 1
    local HasActiveRadio = false
    local ActiveRadios = GMM_C.Environment.ActiveRadios or {}
    for _, Radio in pairs(ActiveRadios) do
        if CurrentTime < (Radio.expire or 0) and Radio.pos and Radio.range and Radio.range > 0 then
            HasActiveRadio = true
            local Dist = CameraPosition:Distance(Radio.pos)
            if Dist < Radio.range then
                local Factor = 1 - math.Clamp(Dist / Radio.range, 0, 1)
                local RadioMute = 1 - SmoothStep(Factor)
                if RadioMute < BestRadioMute then BestRadioMute = RadioMute end
            end
        end
    end

    for Key, Radio in pairs(ActiveRadios) do
        if CurrentTime >= (Radio.expire or 0) then
            ActiveRadios[Key] = nil
        end
    end

    if HasActiveRadio then
        Ambient.RadioReturnAt = CurrentTime + AMBIENT_RETURN_DELAY
        local Speed = BestRadioMute < Ambient.RadioMute and AMBIENT_RADIO_FADE_OUT_SPEED or AMBIENT_RADIO_FADE_IN_SPEED
        Ambient.RadioMute = Approach(Ambient.RadioMute, BestRadioMute, Speed, Delta)
    elseif CurrentTime >= Ambient.RadioReturnAt then
        Ambient.RadioMute = Approach(Ambient.RadioMute, 1, AMBIENT_RADIO_FADE_IN_SPEED, Delta)
    end

    local SilenceMute = Ambient.SilenceMute
    for _, Sound in ipairs(GMM_C.Environment.AmbientSounds) do
        local Channel = Sound.channel
        if IsValid(Channel) then
            local Volume = Sound.rawVolume or 0
            if not Sound.music then Volume = Volume * Ambient.Mute end
            Volume = Volume * Ambient.RadioMute * SilenceMute
            Channel:SetVolume(Volume)
        end
    end

    return 1 - Ambient.RadioMute
end

local function UpdateMusic(CurrentTime, Delta, MaxMusicVolume, RadioProximity)
    local SilenceOn = GetSilenceTarget() > 0.5
    Music.VoidMute = Approach(Music.VoidMute, IsVoidActive() and 0 or 1, 3, Delta)
    local Proximity = tonumber(RadioProximity)
    if Proximity == nil then Proximity = RadioProximity and 1 or 0 end
    Proximity = math.Clamp(Proximity, 0, 1)
    local DuckLevel = math.max(MaxMusicVolume * 1.5, Proximity)
    local DuckTarget = math.Clamp(1 - DuckLevel, 0, 1)
    local DuckSpeed = DuckTarget < Music.Duck and MUSIC_DUCK_FADE_OUT_SPEED or MUSIC_DUCK_FADE_IN_SPEED
    Music.Duck = Approach(Music.Duck, DuckTarget, DuckSpeed, Delta)

    local SilenceMute = Ambient.SilenceMute
    local TargetVolume = GetMusicVolume() * Music.VoidMute * Music.Duck * SilenceMute

    local Channel = Music.Channel
    if IsValid(Channel) and IsChannelStopped(Channel) then
        pcall(function() Channel:Stop() end)
        Music.Channel = nil
        Music.State = nil
        Channel = nil
    end

    if IsValid(Channel) then
        if not Music.LengthSent and Music.State ~= nil and not Music.State.Empty then
            local Length = Channel:GetLength()
            if Length > 1 then
                Music.LengthSent = true
                net.Start("gmm_MapMusic_Length")
                net.WriteUInt(Music.State.Generation, 32)
                net.WriteUInt(Music.State.Position, 16)
                net.WriteFloat(Length)
                net.SendToServer()
            end
        end

        local CurrentVolume = Channel:GetVolume()
        local NextVolume = Approach(CurrentVolume, TargetVolume, 2.5, Delta)
        Channel:SetVolume(math.Clamp(NextVolume, 0, 2))
    elseif not SilenceOn and Music.State ~= nil and not Music.State.Empty and not Music.Pending and CurrentTime >= Music.RetryAt then
        StartMusicTrack(Music.State, true)
    end

    if IsValid(Music.OldChannel) then
        if IsChannelStopped(Music.OldChannel) then
            pcall(function() Music.OldChannel:Stop() end)
            Music.OldChannel = nil
        elseif IsValid(Music.Channel) then
            local CurrentOld = Music.OldChannel:GetVolume()
            local NextVolume = CurrentOld - Delta * 1.2
            if SilenceMute < 0.999 then
                NextVolume = math.min(NextVolume, CurrentOld * SilenceMute)
            end
            if NextVolume <= 0.001 then
                Music.OldChannel:Stop()
                Music.OldChannel = nil
            else
                Music.OldChannel:SetVolume(NextVolume)
            end
        end
    end
end

local function UpdateParticles(CurrentTime)
    for i = #GMM_C.Environment.Particles, 1, -1 do
        local Particle = GMM_C.Environment.Particles[i]
        if Particle.startTime == nil or (CurrentTime - Particle.startTime > Particle.delay) then
            Particle.startTime = CurrentTime
            Particle.run()
        end
    end
end

local function UpdateZones()
    local CameraPosition = GMM_C.CameraPosition

    for _, Zone in ipairs(GMM_C.Environment.Zones) do
        local P1 = Zone.from
        local P2 = Zone.to

        local MinX, MaxX = math.min(P1.x, P2.x), math.max(P1.x, P2.x)
        local MinY, MaxY = math.min(P1.y, P2.y), math.max(P1.y, P2.y)
        local MinZ, MaxZ = math.min(P1.z, P2.z), math.max(P1.z, P2.z)

        local Center = (P1 + P2) / 2

        local IsNear = CameraPosition:DistToSqr(Center) < (2500 * 2500)
        local IsInside = (CameraPosition.x >= MinX and CameraPosition.x <= MaxX) and
            (CameraPosition.y >= MinY and CameraPosition.y <= MaxY) and
            (CameraPosition.z >= MinZ and CameraPosition.z <= MaxZ)

        if Zone.type == "Rain" and (IsNear or IsInside) then
            for _ = 1, Zone.density do
                GMM_C.Func.SpawnRainDrop(
                    Vector(
                        math.random(MinX, MaxX),
                        math.random(MinY, MaxY),
                        math.max(math.min(CameraPosition.z + 1000, MaxZ), MinZ)
                    ),
                    Zone.color
                )
            end
        end
    end
end

GMM_C.Environment.Create = function()
    for i = #GMM_C.Environment.AmbientSounds, 1, -1 do
        local Sound = GMM_C.Environment.AmbientSounds[i]
        if IsValid(Sound.channel) then Sound.channel:Stop() end
        table.remove(GMM_C.Environment.AmbientSounds, i)
    end

    GMM_C.Environment.AmbientSounds = {}
    GMM_C.Environment.Particles     = {}
    GMM_C.Environment.Zones         = {}
    GMM_C.Environment.Nav           = {}

    Ambient.CreateGeneration = Ambient.CreateGeneration + 1
    local Generation = Ambient.CreateGeneration

    local function ShouldSpawn(Maps)
        if type(Maps) == "string" then Maps = { Maps } end
        if type(Maps) ~= "table" then return false end

        for _, MapSuffix in ipairs(Maps) do
            if GMM.Maps.Goofy and MapSuffix ~= "Backrooms" then return true end
            if GMM.Maps[MapSuffix] then return true end
        end
        return false
    end

    local function CreateAmbient(Settings)
        if type(Settings) ~= "table" then
            print("[GMM] [ERROR] INVALID AMBIENT SOUND CONFIG")
            return
        end

        local RawSound = Settings.sound
        local RawUrl = Settings.url
        local IsUrl = false

        if type(RawUrl) == "string" and string.find(RawUrl, "^https?://") then
            IsUrl = true
        elseif type(RawSound) == "string" and string.find(RawSound, "^https?://") then
            RawUrl = RawSound
            IsUrl = true
        end

        if not IsUrl and (type(RawSound) ~= "string" or RawSound == "") then
            print("[GMM] [ERROR] INVALID AMBIENT SOUND CONFIG")
            return
        end

        local SoundFile = IsUrl and RawUrl or ("sound/" .. RawSound)
        local Playback = {
            channel = nil,
            pending = false,
            retryAt = 0,
            target = Settings.pos or GMM.Constant.ErrorPosition,
            volume = Settings.volume or 1,
            minDist = Settings.minDist or 100,
            maxDist = Settings.maxDist or 1500,
            delay = Settings.delay or 0,
            speed = Settings.speed or 1,
            music = Settings.music == true,
            file = SoundFile,
            isUrl = IsUrl,
            startTime = nil,
            valid = true,
            rawVolume = 0
        }

        local function RequestChannel()
            if Playback.pending then return end
            Playback.pending = true

            local function OnChannel(Channel, ErrID, ErrName)
                Playback.pending = false

                if Generation ~= Ambient.CreateGeneration then
                    if IsValid(Channel) then Channel:Stop() end
                    return
                end

                if ErrName or not IsValid(Channel) then
                    Playback.retryAt = RealTime() + MUSIC_RETRY_DELAY
                    local Loader = IsUrl and "PlayURL" or "PlayFile"
                    print("[GMM] [ERROR]: FAILED " .. Loader .. " AMBIENT SOUND [" .. SoundFile .. "]: " .. tostring(ErrID) .. " " .. tostring(ErrName))
                    return
                end

                if IsValid(Playback.channel) and Playback.channel ~= Channel then
                    pcall(function() Playback.channel:Stop() end)
                end

                Channel:SetPlaybackRate(Playback.speed)
                Playback.channel = Channel
                Playback.startTime = nil
                Playback.retryAt = 0
            end

            if IsUrl then
                sound.PlayURL(SafeUrlEncode(RawUrl), "noplay", OnChannel)
            else
                sound.PlayFile(SoundFile, "noplay", OnChannel)
            end
        end

        Playback.RequestChannel = RequestChannel
        table.insert(GMM_C.Environment.AmbientSounds, Playback)
        RequestChannel()
    end

    local function CreateParticle(Settings)
        local Spawn = ParticleSpawners[Settings.type]
        if Spawn == nil then
            print("[GMM] [ERROR] UNKNOWN PARTICLE TYPE [" .. tostring(Settings.type) .. "]")
            return
        end

        local AngleValue = Settings.angle or Angle(0, 0, 0)
        local Power = Settings.power or 0
        local Count = math.max(1, math.floor(tonumber(Settings.count) or 1))

        for _ = 1, Count do
            table.insert(GMM_C.Environment.Particles, {
                type = Settings.type,
                pos = Settings.pos,
                delay = Settings.delay or 0,
                run = function()
                    Spawn(Settings.pos, AngleValue, Power)
                end,
                angle = AngleValue,
                power = Power,
                startTime = nil
            })
        end
    end

    local function CreateZone(Settings)
        local From = Settings.from
        local To = Settings.to
        if From == nil or To == nil then
            print("[GMM] [ERROR] INVALID RAIN ZONE CONFIG")
            return
        end

        table.insert(GMM_C.Environment.Zones, {
            type = Settings.type,
            from = Vector(From.x, From.y, From.z - 2),
            to = Vector(To.x, To.y, To.z - 2),
            density = Settings.density or 5,
            color = Settings.color
        })
    end

    local function CreateNav(Settings)
        if Settings.pos == nil then return end
        table.insert(GMM_C.Environment.Nav, { pos = Settings.pos })
    end

    local Assets = GMM.Data and GMM.Data.MapAssets
    if type(Assets) ~= "table" then
        print("[GMM] [ENVIRONMENT] MAP ASSETS NOT LOADED")
        return
    end

    for _, Settings in ipairs(Assets.Sounds or {}) do
        if ShouldSpawn(Settings.maps) then CreateAmbient(Settings) end
    end

    for _, Settings in ipairs(Assets.Zones or {}) do
        if ShouldSpawn(Settings.maps) then CreateZone(Settings) end
    end

    for _, Settings in ipairs(Assets.Particles or {}) do
        if ShouldSpawn(Settings.maps) then CreateParticle(Settings) end
    end

    for _, Settings in ipairs(Assets.Navmesh or {}) do
        if ShouldSpawn(Settings.maps) then CreateNav(Settings) end
    end
end

GMM_C.Environment.Update = function()
    if GMM.Valid and IsValid(GMM_C.Player) then
        GMM_C.Player:SetDSP(3, true)
    end

    local CurrentTime = RealTime()
    local Delta = 0
    if Ambient.LastUpdate > 0 then
        Delta = math.Clamp(CurrentTime - Ambient.LastUpdate, 0, 0.25)
    end
    Ambient.LastUpdate = CurrentTime

    local SilenceOn = GetSilenceTarget() > 0.5
    if Ambient.SilenceWasOn and not SilenceOn then
        Music.RequestAt = 0
    end
    Ambient.SilenceWasOn = SilenceOn

    if not SilenceOn and Music.State == nil and CurrentTime >= Music.RequestAt then
        Music.RequestAt = CurrentTime + MUSIC_REQUEST_INTERVAL
        net.Start("gmm_MapMusic_Request")
        net.SendToServer()
    end

    local MaxMusicVolume = UpdateAmbientSounds(CurrentTime)
    local CameraPosition = GMM_C.CameraPosition or Vector(0, 0, 0)
    local RadioProximity = UpdateAmbientMix(CurrentTime, Delta, MaxMusicVolume > 0.01, CameraPosition)
    UpdateMusic(CurrentTime, Delta, MaxMusicVolume, RadioProximity)
    UpdateParticles(CurrentTime)
    UpdateZones()
end

net.Receive("gmm_MapMusic_Sync", function()
    local Generation = net.ReadUInt(32)
    local Position   = net.ReadUInt(16)
    local Total      = net.ReadUInt(16)
    local Url        = net.ReadString()
    local Elapsed    = net.ReadFloat()

    if Total == 0 or Url == "" then
        Music.RequestId = Music.RequestId + 1
        Music.Pending = false
        if IsValid(Music.Channel) then Music.Channel:Stop() end
        if IsValid(Music.OldChannel) then Music.OldChannel:Stop() end
        Music.Channel = nil
        Music.OldChannel = nil
        Music.State = { Empty = true }
        return
    end

    local State = {
        Generation = Generation,
        Position = Position,
        Url = Url,
        Elapsed = Elapsed or 0,
        Empty = false
    }

    local SameTrack = Music.State ~= nil and not Music.State.Empty
        and Music.State.Generation == State.Generation
        and Music.State.Position == State.Position

    if SameTrack and (IsValid(Music.Channel) or Music.Pending) then return end

    Music.State = State
    StartMusicTrack(State, SameTrack)
end)
