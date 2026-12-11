--[[ ======================================================================
    GMM: WOOWZCORE JAVA MAP SUBSYSTEM
    STRICT PURE LUA 5.1. SHARED FILE.

    OPEN API
    GMM.Java.PlayerNormal
        SHARED BOOLEAN. TRUE MEANS NORMAL SUBJECT. DEFAULT FALSE.
        EVERY SUBJECT STARTS IN THE CAMERA MODE.
    GMM.Java.IsPlayerNormal(Ply)
        RETURNS THE SUBJECT MODE FOR Ply OR THE LOCAL SUBJECT.
    GMM.Java.SetPlayerNormal(Value, Ply)
        SERVER SETTER. CLIENT CALLS SEND A REQUEST TO THE SERVER.
    GMM.Java.TogglePlayerNormal(Ply)
        TOGGLES THE MODE AND RETURNS THE NEW VALUE.
    GMM.Java.ApplyPlayerNormal(Ply)
        SERVER. APPLIES WALK MODE OR THE FREE FLYING OBSERVER CAMERA.
    GMM.Java.SendNormalState(Ply)
        SERVER. SENDS THE MODE TO ONE PLAYER.
    GMM.Java.NormalState
        SERVER TABLE. PER PLAYER MODE STATE KEYED BY STEAMID.
    GMM.Java.CameraAngles
        CLIENT. RENDER ANGLES. ROLL 180 MEANS UPSIDE DOWN.
    GMM.Java.CameraPitch
        CLIENT. UNWRAPPED PITCH IN -180..180. BEYOND 90 THE CAMERA
        INVERTS AND CONTINUES TO ROTATE, SO IT FLIES UPSIDE DOWN.
    GMM.Java.CameraYaw
        CLIENT. WRAPPED YAW.
    GMM.Java.CameraPosition
        CLIENT. LOCAL CAMERA POSITION. DECOUPLED FROM THE BODY,
        SO SERVER POSITION CORRECTIONS NEVER SHAKE THE VIEW.
    GMM.Java.ViewFOV
        CLIENT. SMOOTHED RENDER FOV. LERPS BETWEEN MODES.
    GMM.Java.SyncViewModelFOV()
        CLIENT. NO-OP. THE VIEW MODEL IS RENDERED EXACTLY AS THE
        WEAPON DECLARES IT.
    GMM.Java.ApplyWeaponViewModelFOV()
        CLIENT. NO-OP. NO SWEP TABLE, NO ViewModelFOV FIELD AND NO
        FOV PROPERTY IS READ OR WRITTEN.
    GMM.Java.NormalFOV
        CLIENT. THE WALKING FOV PASSED TO CalcView. NORMAL MODE
        NEVER OVERRIDES THE VIEW OR ITS FOV, SO THE VIEW MODEL AND
        THE WORLD ALWAYS USE THE PLAYER SETTINGS.
    GMM.Java.GetMouseSensitivity()
        CLIENT. RETURNS sensitivity, m_yaw AND m_pitch. USED TO
        LEARN THE ENGINE PITCH AND YAW DELTA PER RAW MOUSE COUNT,
        SO THE SINGLE RAW TICK AFTER A FLIP MATCHES THE PLAYER
        SENSITIVITY AND THE ROTATION IS SEAMLESS.
    GMM.Java.SuppressPickupNotices()
        CLIENT. REPLACES HUDWeaponPickedUp, HUDItemPickedUp AND
        HUDWeaponAmmoPickedUp WITH NO-OPS AND SUPPRESSES CHudPickup
        THROUGH HUDShouldDraw. WEAPON AND AMMO PICKUP TEXTS DO
        NOT RENDER. RUN AGAIN AFTER EVERY MAP LOAD.
    CAMERA INPUT NOTES
        MOUSE ROTATION IS TAKEN FROM THE ENGINE Cmd VIEW ANGLES, SO
        SENSITIVITY, ACCELERATION AND RAW INPUT ARE EXACTLY THE
        PLAYER ONES. ARROWS ARE APPLIED IN THE SAME CreateMove TICK
        WITH engine.TickInterval, SO THEY NEVER LAG BEHIND.
        PITCH IS A CONTINUOUS CYCLE 0..360 AND NEVER CLAMPED:
        Cycle 0..90 IS UPRIGHT, 90..270 IS UPSIDE DOWN WITH ROLL 180
        AND REFLECTED PITCH, 270..360 IS UPRIGHT AGAIN. THE SEAM IS
        HANDLED BY KEEPING THE ACCUMULATED ANGLE AND SWITCHING TO
        RAW MOUSE COUNTS FOR ONE TICK AFTER EVERY FLIP, SO THE
        ENGINE CAN NEVER INJECT A 180 DEGREE JUMP. ROTATION FEELS
        INFINITE IN BOTH DIRECTIONS.
    GMM.Java.CamState.Pitch
        CONTINUOUS PITCH IN DEGREES, WRAPPED TO 0..360 ONLY WHEN
        STORED. THIS IS THE SOURCE OF THE SEAMLESS FLIP.
    GMM.Java.CanRotateCamera(Ply)
        CLIENT. FALSE WHILE THE PHYSGUN IS HELD WITH E PRESSED,
        SO GRABBING AND ROTATING A PROP DOES NOT TURN THE CAMERA.
    GMM.Java.ViewModelReferenceFOV
        CLIENT. INFORMATIONAL. THE PLAYER FOV CAPTURED AT START.
        IT IS NOT WRITTEN INTO ANY WEAPON.

    GMM.Java.CalcViewModel(...)
        CLIENT. CalcViewModelView PASS. RETURNS THE VIEW POSITION
        WITH ROLL FORCED TO ZERO, SO THE VIEW MODEL NEVER FLIPS
        UPSIDE DOWN WHEN THE CAMERA IS INVERTED.
    VIEWMODEL FOV
        viewmodel_fov IS READ FOR DIAGNOSTICS ONLY. IT IS NEVER
        WRITTEN, NEVER RESET AND NEVER FORCED BY THIS ADDON.
    GMM.Java.SetHandsVisible(Visible)
        CLIENT. HIDES OR SHOWS THE PLAYER HANDS ENTITY.
        THREE LAYERS: SetNoDraw, A TRANSPARENT TRANSALPHA COLOR AND
        HIDING HAND OR ARM CHILD ENTITIES. IN CAMERA MODE HANDS ARE
        HIDDEN, THE WEAPON STAYS. REFRESHED EVERY 0.25 SECONDS.
    GMM.Java.EnsureHandsWrapper()
        CLIENT. WRAPS GAMEMODE.PreDrawPlayerHands DIRECTLY. THE
        BASE GAMEMODE RETURNS FALSE, SO A PLAIN hook.Add RETURN
        CAN BE IGNORED. THE WRAPPER RUNS AFTER EVERY MAP LOAD.
    GMM.Java.HandsVisible
        CLIENT. CURRENT HANDS VISIBILITY STATE.
    GMM.Java.CameraFOV
        CLIENT. TARGET FOV IN DEGREES. IT STARTS AT THE CAPTURED
        PLAYER FOV. LIMITS 1..179. PRESERVED ACROSS MODE SWITCHES,
        SO ZOOM SURVIVES A RETURN TRIP TO THE WALKING SUBJECT.
    GMM.Java.CameraDefaultFOV
        CLIENT. THE RESPAWN AND HOME FOV. EQUALS THE PLAYER FOV
        CAPTURED AT START, NOT A FIXED 60.
    GMM.Java.CameraBaseSpeed
        CLIENT. BASE FLY SPEED IN UNITS PER SECOND. 300.
    GMM.Java.CameraBaseRotateSpeed
        CLIENT. BASE ARROW KEY ROTATION IN DEGREES PER SECOND. 90.
    GMM.Java.CameraMouseSensitivity
        CLIENT. UNUSED BY THE ROTATION PATH. THE ENGINE ROTATES THE
        VIEW WITH THE PLAYER SETTINGS, AND THE CAMERA ONLY READS
        THE RESULTING EyeAngles DELTA. SENSITIVITY IS THEREFORE
        EXACTLY THE SAME AS IN NORMAL MODE.
    GMM.Java.HomeHeld
        CLIENT. EDGE DETECTION FOR THE HOME KEY.
    GMM.Java.NormalFOV
        CLIENT. THE PLAYER FOV CAPTURED AT MAP START THROUGH
        Player:GetFOV. fov IS A COMMAND, NOT A CONVAR. IT MUST
        NEVER BE PASSED TO GetConVar, THAT SPAMS THE CONSOLE.
    GMM.Java.CapturePlayerFOV()
        CLIENT. COPIES THE PLAYER FOV INTO NormalFOV,
        CameraDefaultFOV AND ViewModelReferenceFOV ONCE AT START.
        THE CAMERA THEREFORE STARTS AT THE PLAYER FOV.
    GMM.Java.FovCaptured
        CLIENT. TRUE AFTER THE STARTUP FOV CAPTURE.
    GMM.Java.EmptyHandsClass
        SHARED. gmm_empty_hands. THE DEFAULT SLOT 0 WEAPON.
        IT HAS NO VIEW MODEL AND NO WORLD MODEL.
        AutoSwitchTo IS FALSE, SO RESTORING IT NEVER INTERRUPTS AN
        ACTIVE WEAPON. ONLY A SPAWN EXPLICITLY SELECTS IT.
    GMM.Java.EmptyHandsRegistered
        SHARED. TRUE AFTER THE RUNTIME SWEP REGISTRATION.
    GMM.Java.GiveEmptyHands(Ply, Select)
        SERVER. GIVES THE DEFAULT EMPTY HANDS WHEN MISSING.
        Select TRUE EQUIPS IT, USED ONLY ON SPAWN.
    GMM.Java.EnsureEmptyHands()
        SERVER. ONE PASS THAT RESTORES EMPTY HANDS FOR EVERY
        LIVING PLAYER. RUN FROM A ONE SECOND TIMER.
    GMM.Java.IsWeaponHeld()
        CLIENT. TRUE WHEN A REAL WEAPON IS ACTIVE. EMPTY HANDS
        AND HANDS-ONLY COUNT AS NO WEAPON. THE MOUSE WHEEL ONLY
        CHANGES THE CAMERA FOV WHEN THIS IS FALSE.
    GMM.Java.CameraSpeedMultiplier
        CLIENT. THE MULTIPLIER USED BY THE LAST FRAME.
        SHIFT 4. SHIFT+CAPSLOCK 0.25. CAPSLOCK 0.05.
        OTHERWISE 1. TAB IS NOT USED.
    GMM.Java.CameraPendingPitch
        CLIENT. LEGACY FIELD. ALWAYS ZERO. THE ENGINE OWNS THE VIEW.
    GMM.Java.CameraPendingYaw
        CLIENT. LEGACY FIELD. ALWAYS ZERO. THE ENGINE OWNS THE VIEW.
    GMM.Java.CameraRawPitch
        CLIENT. UNWRAPPED CAMERA PITCH. IT CAN PASS 90, WHICH
        FLIPS THE CAMERA UPSIDE DOWN THROUGH THE POLE.
    GMM.Java.CameraRawYaw
        CLIENT. WRAPPED CAMERA YAW.
    GMM.Java.CameraScroll
        CLIENT. PENDING MOUSE WHEEL STEPS FOR THE FOV ZOOM.
    GMM.Java.ApplyCameraDelta(PitchDelta, YawDelta)
        CLIENT. LEGACY DELTA HELPER, KEPT FOR API COMPATIBILITY.
        THE LIVE PATH IS GMM.Java.UpdateCamera.
    GMM.Java.GetCameraSpeedMultiplier()
        CLIENT. SHIFT CAPSLOCK 0.25, SHIFT 4, CAPSLOCK 0.05,
        OTHERWISE 1. TAB IS NOT USED.
    GMM.Java.ResetCamera()
        CLIENT. HOME. TELEPORTS TO ZERO, RESETS POSITION, VIEW,
        ROLL AND FOV.
    GMM.Java.RequestReset()
        CLIENT. ASKS THE SERVER TO MOVE THE BODY TO ZERO.
    GMM.Java.UpdateCamera()
        CLIENT. Think PASS. ONLY HANDLES CAMERA FOV KEYS AND THE
        UPSIDE DOWN STATE. ALL LOOK ROTATION AND ALL MOVEMENT ARE
        THE DEFAULT ONES: THE BODY IS A NOCLIP PLAYER AND THE
        ENGINE ROTATES THE VIEW WITH THE PLAYER SETTINGS.
        FOV IS CHANGED BY
        EQUAL AND MINUS. CreateMove ONLY COPIES THE FINAL ANGLES
        AND ZEROES THE MOVE COMMAND.
    GMM.Java.SyncCamera(Force)
        CLIENT. SENDS THE CAMERA POSITION AND VIEW TO THE SERVER.
        FORCE IS USED RIGHT BEFORE THE MODE SWITCH.
    GMM.Java.MoveFOV(Delta, Multiply)
        CLIENT. CHANGES THE FOV WITH THE 1..179 CLAMP.
    GMM.Java.CalcCameraView(Ply, Pos, Angles, Fov)
        CLIENT. CalcView PASS. RETURNS THE ROLL ANGLE SO THE
        CAMERA CAN BE UPSIDE DOWN.
    GMM.Hud.WoowzCoreJava()
        EMPTY INTERFACE STUB, KEPT FOR THE JAVA MAP.
    GMM.Hud.WoowzCoreJava_ShouldDraw(Name)
        RETURNS FALSE FOR SUPPRESSED DEFAULT HUD ELEMENTS.
    GMM.Hud.WoowzCoreJava_DrawDeathNotice()
        SUPPRESSES DEATH NOTICES.
    GMM.Hud.WoowzCoreJava_HUDDrawTargetID()
        SUPPRESSES TARGET ID.

    GMM.Java.SkyboxMaterialPathPNG
        FULL BACKGROUND PNG PATH.
    GMM.Java.SkyboxMaterialFlags
        IMPORT FLAGS. noclamp IS REQUIRED FOR PNG.
    GMM.Java.SkyboxColor
        SCREEN SPACE TINT. DEFAULT WHITE.
    GMM.Java.SkyboxVisible
        MASTER VISIBILITY FLAG FOR THE PNG AND THE SPHERE.
    GMM.Java.GetSkyboxMaterial()
        RETURNS THE IMPORTED PNG MATERIAL OR NIL.
    GMM.Java.DrawSkyboxScreen()
        SCREEN SPACE PASS. THE BACKGROUND IS SCALED BY THE CURRENT
        FOV: tan(NormalFOV / 2) / tan(ViewFOV / 2). A WIDER FOV
        SHRINKS THE IMAGE, A NARROWER FOV MAGNIFIES IT, EXACTLY AS
        A FIXED SIZE SKYBOX SURFACE WOULD BEHAVE.

    GMM.Java.SphereModel
        SKY SPHERE MODEL PATH.
    GMM.Java.SphereScale
        MANUAL SKY SPHERE MODEL SCALE. USED WHEN AUTO SCALE IS OFF.
    GMM.Java.SphereAutoScale
        WHEN TRUE THE SPHERE IS SCALED TO SphereRadius.
    GMM.Java.SphereRadius
        DESIRED SPHERE RADIUS IN UNITS. DEFAULT 8000.
    GMM.Java.SphereAngle
        FIXED WORLD ANGLE. DEFAULTS TO 180 YAW.
        NEVER FOLLOWS THE PLAYER VIEW.
    GMM.Java.SphereMaterialPathPNG
        FULL SKY SPHERE PNG PATH. DEFAULT sky2.png.
    GMM.Java.SphereMaterialFlags
        IMPORT FLAGS. SAME AS THE DESKTOP MATERIAL. noclamp IS REQUIRED.
    GMM.Java.SphereMaterialName
        LUA MATERIAL NAME. VertexLitGeneric IS REQUIRED FOR MODELS.
    GMM.Java.SphereMaterial
        CACHED IMaterial FOR THE SKY SPHERE. $translucent IS 1.
    GMM.Java.GetSphereMaterial()
        IMPORTS sky2.png WITH ITS OWN REAL WIDTH AND HEIGHT AND BUILDS
        THE gmm_java_sky2 MODEL MATERIAL FROM THAT TEXTURE.
    GMM.Java.ApplySphereMaterial(Sphere)
        APPLIES gmm_java_sky2 TO THE SPHERE SUB MATERIAL INDEX 0.
    GMM.Java.EnsureSphere()
        CREATES THE ClientsideModel WITH RETRIES WHILE CONTENT LOADS.
        VALIDATES THE FILE SET DIRECTLY AND DOES NOT USE util.IsValidModel.
    GMM.Java.MeasureSphere(Sphere)
        MEASURES THE MODEL BOUNDS AND APPLIES THE AUTO SCALE.
    GMM.Java.StartSphereRetry()
        STARTS OR RESTARTS THE CONTENT RETRY TIMER.
    GMM.Java.GetSphereEntity()
        RETURNS THE CACHED ClientsideModel OR NIL.
    GMM.Java.DrawSkyboxSphere()
        3D PASS. DRAWS THE SPHERE CENTERED ON THE CAMERA
        WITH A FIXED WORLD ANGLE. CAMERA USES THE PLAYER VIEW
        ANGLES, THE MODEL ITSELF NEVER FOLLOWS THE VIEW.
        RUNS ONLY FROM PostDraw2DSkyBox, BEFORE THE WORLD IS
        DRAWN. DEPTH WRITES ARE DISABLED, SO WORLD GEOMETRY
        AND TRANSLUCENT ENTITIES ALWAYS DRAW IN FRONT.
    GMM.Java.ResetSkybox()
        CLEARS THE CACHED PNG MATERIAL AND THE SKY SPHERE CACHE.

    MATERIAL RULES
        PNG MATERIALS MUST BE USED AS RETURNED BY Material().
        Material() ALREADY BUILDS THE SHADER AND SETS
        $realwidth AND $realheight FROM THE SOURCE IMAGE.
        DO NOT REBUILD THE MATERIAL WITH CreateMaterial AND
        SetTexture. THAT LOSES THE REAL IMAGE BOUNDS AND THE
        MAPPING SIZE, SO TEXTURE UVs SAMPLE WRONG AT THE EDGES.
        sky2.png HAS ITS OWN REAL WIDTH AND HEIGHT. THEY MUST
        NOT BE COPIED FROM desktop.png.
        THE SPHERE MATERIAL IS VertexLitGeneric AND HAS
        $translucent 1. TRANSLUCENCY IS RESOLVED IN THE SKY
        PASS. DEPTH IS NEVER WRITTEN.

    MODEL RULES
        GARRY'S MOD RENDERS THROUGH DX9. THE MODEL NEEDS A VALID
        .dx90.vtx. A .dx80.vtx ONLY MODEL MOUNTS BUT HAS NO GEOMETRY.
        THE SKY SPHERE MUST NOT USE $staticprop IN THE QC.
        SetModelScale IS IGNORED ON STATIC PROPS.

    RENDER PATH
        PostDraw2DSkyBox -> GMM.Java.DrawSkyboxScreen()
        PostDraw2DSkyBox -> GMM.Java.DrawSkyboxSphere()
        THIS HOOK RUNS BEFORE THE WORLD, SO THE SPHERE BEHAVES
        LIKE A SKYBOX. DEPTH WRITES ARE DISABLED AND THE SPHERE
        IS NEVER DRAWN IN THE OPAQUE OR TRANSLUCENT SCENE PASSES.

    DEFAULT WEAPON
        gmm_empty_hands IS A RUNTIME SWEP REGISTERED THROUGH
        weapons.Register. IT IS SLOT 0 AND ALWAYS RESTORED BY A
        ONE SECOND SERVER TIMER. IT CANNOT BE DROPPED, IT KEEPS ITS
        POSITION, AND IT IS SELECTED AFTER EVERY SPAWN.
    MODES
        NORMAL: WALKING PLAYER. THE INVENTORY IS EMPTY AFTER ANY
        SPAWN EXCEPT FOR THE EMPTY HANDS. WEAPONS CAN BE TAKEN FROM
        THE SPAWN MENU.
        CAMERA: THE SAME BODY IN NOCLIP WITH A HIDDEN MODEL.
        IT CANNOT BE SEEN, MOVES FREELY AND CAN STILL HOLD AND
        USE WEAPONS. THE SANDBOX SPAWN MENU AND THE FLASHLIGHT
        STAY AVAILABLE. THE BODY FOLLOWS THE CAMERA THROUGH THE
        CAMERA SYNC MESSAGE, SO THE TOOLS SPAWN AT THE CAMERA.
        MODE SWITCH
        THE BODY IS NEVER RESPAWNED. POSITION AND PITCH AND YAW
        ARE HANDED OVER IN BOTH DIRECTIONS: THE CAMERA STARTS AT
        THE PLAYER EYE AND THE PLAYER EYE STARTS AT THE CAMERA.
        ROLL CANNOT BE HANDED TO A WALKING PLAYER, SO AN UPSIDE
        DOWN CAMERA RETURNS LEVEL.
        CameraFOV IS PRESERVED ACROSS MODE SWITCHES. ONLY A SPAWN,
        A RESPAWN OR HOME RESTORES IT TO CameraDefaultFOV.
        FOV IS LERPED BETWEEN CameraFOV AND NormalFOV.
    CAMERA CONTROLS, PORTED FROM WOOWZCORE Camera.java
        WASD FLY. SPACE UP. LEFT CONTROL DOWN.
        ARROW KEYS ROTATE. THE MOUSE ALWAYS ROTATES THE VIEW,
        NO BUTTON IS REQUIRED. ROTATION USES COUNTS * m_yaw *
        sensitivity AND COUNTS * m_pitch * sensitivity, THE SAME
        SCALE THE ENGINE USES FOR THE NORMAL PLAYER LOOK.
        SHIFT 4X. SHIFT+CAPSLOCK 0.25X. CAPSLOCK 0.05X.
        OTHERWISE 1X. TAB IS NOT USED.
        EQUAL DECREASES FOV. MINUS INCREASES FOV AT 45 DEGREES PER
        SECOND, SCALED BY THE SPEED MULTIPLIER. MOUSE WHEEL ZOOMS
        WITH POWER = |STEPS|^2 / 20, BUT ONLY WHEN NO REAL WEAPON
        IS HELD. WHILE A WEAPON IS ACTIVE THE WHEEL KEEPS ITS
        NORMAL WEAPON SWITCH ROLE AND NEVER TOUCHES THE FOV.
        THE STARTING CAMERA FOV IS THE PLAYER FOV, CAPTURED ONCE
        THROUGH Player:GetFOV. LIMITS 1..179. THE WHEEL IS INVERTED:
        WHEEL UP ZOOMS IN, WHEEL DOWN ZOOMS OUT.
        HOME WORKS ONLY IN CAMERA MODE. IT TELEPORTS TO 0 0 0 AND
        RESETS POSITION, PITCH, YAW, ROLL AND FOV. IT IS POLLED
        THROUGH input.IsKeyDown, BECAUSE PlayerButtonDown DOES NOT
        FIRE FOR AN UNBOUND KEY.
        A SPAWN OR RESPAWN RESETS THE CAMERA VIEW AND RESTORES THE
        DEFAULT FOV. THE ACTIVE MODE IS KEPT.
        PASSING THE VERTICAL POLE FLIPS ROLL TO 180, SO THE
        CAMERA CAN FLY UPSIDE DOWN.
        NORMAL: STANDARD WALKING MOVEMENT.
    CAMERA MOTION
        CameraPosition IS CLIENT SIDE AND DRIVES CalcView. THE BODY
        FOLLOWS IT THROUGH gmm_wcj_camera_sync ONLY FOR TRACES AND
        TOOLS. SERVER POSITION CORRECTIONS THEREFORE NEVER SHAKE
        THE VIEW. CAMERA UPDATES RUN ONCE PER FRAME IN Think,
        NOT IN CreateMove, SO PREDICTION DOES NOT MULTIPLY THEM.
    VIEW MODEL
        CalcViewModelView RETURNS THE VIEW POSITION AND ANGLES
        UNCHANGED. THE DEFAULT ENGINE VIEW MODEL IS RENDERED.
        NO SWEP TABLE AND NO viewmodel_fov VALUE IS MODIFIED, SO
        EVERY WEAPON KEEPS THE VIEW MODEL FOV IT DECLARES.
        CalcView WORLD FOV IS LERPED THROUGH ViewFOV, WHICH GIVES
        THE SMOOTH ZOOM AND SMOOTH MODE TRANSITION.
        THE HANDS ENTITY IS HIDDEN IN THREE WAYS: SetNoDraw, A
        FULLY TRANSPARENT TRANSALPHA COLOR AND A PreDrawPlayerHands
        BLOCK. THE GAMEMODE FUNCTION IS WRAPPED DIRECTLY AS WELL,
        BECAUSE THE BASE GAMEMODE RETURNS FALSE AND A PLAIN
        hook.Add RETURN MAY BE IGNORED.
        ARMS BAKED INTO A THIRD PARTY VIEW MODEL CANNOT BE REMOVED
        WITHOUT EDITING THAT MODEL. THIS COVERS SEPARATE HANDS
        ENTITIES ONLY.
        THE EMPTY HANDS SWEP HAS NO VIEW MODEL AND NO WORLD MODEL,
        SO ITS HANDS CANNOT APPEAR EITHER.

    COMMAND
        gmm_woowzcore_changeplayerstate
        THE ONLY MODE SWITCH. NO KEY IS TOUCHED AND NO BIND IS
        CREATED OR MODIFIED. RUN IT IN THE CONSOLE.
        NO ARGUMENT TOGGLES THE MODE.
        normal OR 1 SWITCHES TO THE WALKING PLAYER.
        camera OR 0 SWITCHES TO THE FREE FLYING CAMERA.
        THE CLIENT COMMAND VALIDATES THE LOCAL PLAYER AND ASKS
        THE SERVER TO SWITCH THE MODE.

    NETWORK
        gmm_wcj_normal: BOOL SUBJECT MODE SENT TO ONE PLAYER.
        gmm_wcj_normal_request: BOOL REQUEST SENT TO THE SERVER.
        gmm_wcj_camera_sync: VECTOR POS, FLOAT PITCH, FLOAT YAW.
        SENT IN CAMERA MODE. THE SERVER ONLY ACCEPTS IT WHILE THE
        SUBJECT IS IN CAMERA MODE AND IS ALIVE.
====================================================================== ]]

GMM      = GMM or {}
GMM.Hud  = GMM.Hud or {}
GMM.Java = GMM.Java or {}

GMM.Java.PlayerNormal = false
GMM.Java.NormalState = GMM.Java.NormalState or {}
GMM.Java.CameraAngles = GMM.Java.CameraAngles or Angle(0, 0, 0)
GMM.Java.CameraPitch = 0
GMM.Java.CameraYaw = 0
GMM.Java.CameraRawPitch = 0
GMM.Java.CameraRawYaw = 0
GMM.Java.CameraPendingPitch = 0
GMM.Java.CameraPendingYaw = 0
GMM.Java.CameraScroll = 0
GMM.Java.CameraReady = false
GMM.Java.CameraPosition = Vector(0, 0, 0)
GMM.Java.CameraFOV = 90
GMM.Java.CameraDefaultFOV = 90
GMM.Java.CameraMinFOV = 1
GMM.Java.CameraMaxFOV = 179
GMM.Java.CameraBaseSpeed = 300
GMM.Java.CameraBaseRotateSpeed = 90
GMM.Java.CameraFOVRate = 45
GMM.Java.CameraMouseSensitivity = 1
GMM.Java.CameraSpeedMultiplier = 1
GMM.Java.CameraLastSync = 0
GMM.Java.NormalFOV = 90
GMM.Java.ViewFOV = 90
GMM.Java.FOVLerpSpeed = 6
GMM.Java.HomeHeld = false
GMM.Java.HandsVisible = true
GMM.Java.LastFOVValue = -1
GMM.Java.NormalFovInit = false

GMM.Java.LastViewModelFOV = -1
GMM.Java.ViewModelFovInit = false
GMM.Java.ViewModelReferenceFOV = 90
GMM.Java.WeaponVMFOVApplied = -1
GMM.Java.LastViewModelSignature = nil
GMM.Java.SensitivityConVar = nil
GMM.Java.MouseYawConVar = nil
GMM.Java.MousePitchConVar = nil
GMM.Java.OriginalViewModelFOV = GMM.Java.OriginalViewModelFOV or {}
GMM.Java.LastEngineAngles = nil
GMM.Java.PitchPerCount = nil
GMM.Java.VMDefaultsRestored = false
GMM.Java.PickupNoticesSuppressed = nil
GMM.Java.FovCaptured = false
GMM.Java.EmptyHandsClass = "gmm_empty_hands"
GMM.Java.EmptyHandsRegistered = false
GMM.Java.HandsWrappedGamemode = nil
GMM.Java.OriginalPreDrawPlayerHands = nil
GMM.Java.HandsCheckTime = 0
GMM.Java.HiddenHands = {}

local NetNormal = "gmm_wcj_normal"
local NetNormalRequest = "gmm_wcj_normal_request"
local NetCameraSync = "gmm_wcj_camera_sync"
local NetReset = "gmm_wcj_reset"

local function RegisterEmptyHands__()
    if GMM.Java.EmptyHandsRegistered then
        return true
    end

    if weapons == nil or weapons.Register == nil then
        return false
    end

    if weapons.GetStored ~= nil and weapons.GetStored(GMM.Java.EmptyHandsClass) ~= nil then
        GMM.Java.EmptyHandsRegistered = true
        return true
    end

    local BaseTable__ = nil

    if weapons.Get ~= nil then
        BaseTable__ = weapons.Get("weapon_base")
    end

    local Empty__ = BaseTable__ or {
        Base = "weapon_base"
    }

    Empty__.Base = "weapon_base"
    Empty__.PrintName = "!NULL"
    Empty__.Author = "GMM"
    Empty__.Contact = ""
    Empty__.Purpose = "Оружие по умолчанию. Его нельзя выбросить или удалить."
    Empty__.Category = "GMM"
    Empty__.Slot = 0
    Empty__.SlotPos = 1
    Empty__.Spawnable = false
    Empty__.AdminOnly = false
    Empty__.ViewModel = ""
    Empty__.WorldModel = ""
    Empty__.UseHands = false
    Empty__.HoldType = "normal"
    Empty__.Weight = 0
    Empty__.AutoSwitchTo = false
    Empty__.AutoSwitchFrom = false
    Empty__.AllowDrop = false
    Empty__.NeverDrop = true
    Empty__.DrawAmmo = false
    Empty__.DrawCrosshair = false
    Empty__.Primary = {
        Ammo = "",
        ClipSize = -1,
        Automatic = false
    }
    Empty__.Secondary = {
        Ammo = "",
        ClipSize = -1,
        Automatic = false
    }

    function Empty__:Initialize()
    end

    function Empty__:Deploy()
        return true
    end

    function Empty__:Holster()
        return true
    end

    function Empty__:PrimaryAttack()
    end

    function Empty__:SecondaryAttack()
    end

    function Empty__:Reload()
    end

    function Empty__:DrawWorldModel()
    end

    function Empty__:DrawWorldModelTranslucent()
    end

    function Empty__:ShouldDropOnDie()
        return false
    end

    function Empty__:CanBePickedUpByNPCs()
        return false
    end

    function Empty__:OnDrop()
        local Owner__ = nil

        if self.GetOwner ~= nil then
            Owner__ = self:GetOwner()
        end

        if SERVER and IsValid(Owner__) then
            timer.Simple(0, function()
                if IsValid(Owner__) then
                    GMM.Java.GiveEmptyHands(Owner__, false)
                end
            end)
        end
    end

    local Registered__ = pcall(weapons.Register, Empty__, GMM.Java.EmptyHandsClass, true)

    if Registered__ then
        if weapons.GetStored ~= nil then
            GMM.Java.EmptyHandsRegistered = weapons.GetStored(GMM.Java.EmptyHandsClass) ~= nil
        else
            GMM.Java.EmptyHandsRegistered = true
        end
    end

    return GMM.Java.EmptyHandsRegistered
end

RegisterEmptyHands__()

local function NormalKey(Ply__)
    if not IsValid(Ply__) then
        return nil
    end

    local SteamId__ = Ply__:SteamID64()

    if isstring(SteamId__) and SteamId__ ~= "" then
        return SteamId__
    end

    return tostring(Ply__:UserID())
end

function GMM.Java.IsPlayerNormal(Ply__)
    if SERVER and IsValid(Ply__) then
        local Key__ = NormalKey(Ply__)

        if Key__ == nil then
            return true
        end

        local State__ = GMM.Java.NormalState[Key__]

        if State__ == nil then
            return false
        end

        return State__ == true
    end

    return GMM.Java.PlayerNormal == true
end

function GMM.Java.SendNormalState(Ply__)
    if not SERVER or not IsValid(Ply__) then
        return
    end

    net.Start(NetNormal)
    net.WriteBool(GMM.Java.IsPlayerNormal(Ply__))
    net.Send(Ply__)
end

function GMM.Java.ApplyPlayerNormal(Ply__)
    if not SERVER or not IsValid(Ply__) then
        return
    end

    local Normal__ = GMM.Java.IsPlayerNormal(Ply__)

    if Normal__ then
        if Ply__:GetObserverMode() ~= OBS_MODE_NONE then
            Ply__:UnSpectate()
            Ply__:Spectate(OBS_MODE_NONE)
        end

        Ply__:SetObserverMode(OBS_MODE_NONE)
        Ply__:SetMoveType(MOVETYPE_NOCLIP)
        Ply__:SetSolid(SOLID_BBOX)
        Ply__:SetNotSolid(false)
        Ply__:SetNoDraw(false)
        Ply__:Freeze(false)

        if Ply__.SetNoCollision ~= nil then
            Ply__:SetNoCollision(false)
        end

        if not Ply__:Alive() and Ply__.Spawn ~= nil then
            Ply__:Spawn()
        end

        if Ply__.SetMoveType ~= nil then
            Ply__:SetMoveType(MOVETYPE_NOCLIP)
        end

        GMM.Java.GiveEmptyHands(Ply__, false)
    else
        if not Ply__:Alive() and Ply__.Spawn ~= nil then
            Ply__:Spawn()
        end

        GMM.Java.GiveEmptyHands(Ply__, false)

        if Ply__:GetObserverMode() ~= OBS_MODE_NONE then
            Ply__:UnSpectate()
            Ply__:Spectate(OBS_MODE_NONE)
        end

        Ply__:SetObserverMode(OBS_MODE_NONE)
        Ply__:SetMoveType(MOVETYPE_NOCLIP)
        Ply__:SetSolid(SOLID_NONE)
        Ply__:SetNotSolid(true)
        Ply__:SetNoDraw(true)
        Ply__:Freeze(false)
        Ply__:SetHealth(Ply__:Health())
    end

    GMM.Java.SendNormalState(Ply__)
end

function GMM.Java.GiveEmptyHands(Ply__, Select__)
    if not SERVER or not IsValid(Ply__) or not Ply__:Alive() then
        return false
    end

    if not GMM.Java.EmptyHandsRegistered then
        RegisterEmptyHands__()
    end

    local Weapon__ = Ply__:GetWeapon(GMM.Java.EmptyHandsClass)

    if not IsValid(Weapon__) then
        Ply__:Give(GMM.Java.EmptyHandsClass)
        Weapon__ = Ply__:GetWeapon(GMM.Java.EmptyHandsClass)
    end

    if not IsValid(Weapon__) then
        return false
    end

    if Select__ then
        timer.Simple(0, function()
            if not IsValid(Ply__) or not Ply__:Alive() then
                return
            end

            local Current__ = Ply__:GetWeapon(GMM.Java.EmptyHandsClass)

            if IsValid(Current__) then
                Ply__:SelectWeapon(GMM.Java.EmptyHandsClass)
            end
        end)
    end

    return true
end

function GMM.Java.EnsureEmptyHands()
    if not SERVER then
        return
    end

    for _, Ply__ in ipairs(player.GetAll()) do
        if IsValid(Ply__) and Ply__:Alive() then
            if not IsValid(Ply__:GetWeapon(GMM.Java.EmptyHandsClass)) then
                local Select__ = not IsValid(Ply__:GetActiveWeapon())

                GMM.Java.GiveEmptyHands(Ply__, Select__)
            end
        end
    end
end

function GMM.Java.SetPlayerNormal(Value__, Ply__)
    if SERVER then
        if IsValid(Ply__) then
            local Key__ = NormalKey(Ply__)

            if Key__ ~= nil then
                GMM.Java.NormalState[Key__] = Value__ == true
            end

            GMM.Java.PlayerNormal = Value__ == true
            GMM.Java.ApplyPlayerNormal(Ply__)

            return Value__ == true
        end

        GMM.Java.PlayerNormal = Value__ == true

        for _, Target__ in ipairs(player.GetAll()) do
            if IsValid(Target__) then
                local TargetKey__ = NormalKey(Target__)

                if TargetKey__ ~= nil then
                    GMM.Java.NormalState[TargetKey__] = Value__ == true
                end

                GMM.Java.ApplyPlayerNormal(Target__)
            end
        end

        return Value__ == true
    end

    net.Start(NetNormalRequest)
    net.WriteBool(Value__ == true)
    net.SendToServer()

    return Value__ == true
end

function GMM.Java.TogglePlayerNormal(Ply__)
    if SERVER and IsValid(Ply__) then
        return GMM.Java.SetPlayerNormal(not GMM.Java.IsPlayerNormal(Ply__), Ply__)
    end

    local NewValue__ = not GMM.Java.IsPlayerNormal()

    GMM.Java.SetPlayerNormal(NewValue__, Ply__)

    return NewValue__
end

if SERVER then
    util.AddNetworkString(NetNormal)
    util.AddNetworkString(NetNormalRequest)
    util.AddNetworkString(NetCameraSync)
    util.AddNetworkString(NetReset)

    net.Receive(NetNormalRequest, function(_, Ply__)
        local Value__ = net.ReadBool()

        GMM.Java.SetPlayerNormal(Value__, Ply__)
    end)

    net.Receive(NetReset, function(_, Ply__)
        if not IsValid(Ply__) or not Ply__:Alive() then
            return
        end

        Ply__:SetPos(Vector(0, 0, 0))
        Ply__:SetVelocity(Vector(0, 0, 0))
        Ply__:SetEyeAngles(Angle(0, 0, 0))
    end)

    net.Receive(NetCameraSync, function(_, Ply__)
        local Pos__ = net.ReadVector()
        local Pitch__ = net.ReadFloat()
        local Yaw__ = net.ReadFloat()

        if not IsValid(Ply__) or GMM.Java.IsPlayerNormal(Ply__) then
            return
        end

        if not isvector(Pos__) then
            return
        end

        if not Ply__:Alive() then
            return
        end

        if Pos__:Distance(Ply__:GetPos()) > 1 then
            Ply__:SetPos(Pos__)
            Ply__:SetVelocity(Vector(0, 0, 0))
        end

        Ply__:SetEyeAngles(Angle(math.Clamp(Pitch__, -89, 89), Yaw__, 0))
    end)
else
    if GMM.Java.NormalFovInit ~= true then
        GMM.Java.NormalFovInit = true

        local FovCvar__ = GetConVar("default_fov")

        if FovCvar__ ~= nil then
            local Value__ = FovCvar__:GetFloat()

            if isnumber(Value__) and Value__ > 0 then
                GMM.Java.NormalFOV = math.Clamp(Value__, 20, 170)
                GMM.Java.ViewFOV = GMM.Java.NormalFOV
            end
        end
    end

    net.Receive(NetNormal, function()
        local IsNormal__ = net.ReadBool()

        GMM.Java.PlayerNormal = IsNormal__
        GMM.Java.CameraReady = false
        GMM.Java.FlipPitch = 0
        GMM.Java.FlipOvershoot = 0
        GMM.Java.UpsideDown = false
        GMM.Java.ArrowPitch = 0
        GMM.Java.ArrowYaw = 0

        if IsNormal__ then
            GMM.Java.SetHandsVisible(true)
        else
            GMM.Java.SetHandsVisible(false)

            timer.Simple(0, function()
                GMM.Java.SetHandsVisible(false)
            end)

            timer.Simple(0.25, function()
                GMM.Java.SetHandsVisible(false)
            end)
        end
        GMM.Java.CameraSpeedMultiplier = 1
        GMM.Java.CameraPendingPitch = 0
        GMM.Java.CameraPendingYaw = 0
        GMM.Java.CameraScroll = 0
        GMM.Java.LastFOVValue = -1
        GMM.Java.LastViewModelFOV = -1
        GMM.Java.LastViewModelSignature = nil
        GMM.Java.WeaponVMFOVApplied = -1

        local Ply__ = LocalPlayer()

        if IsValid(Ply__) then
            Ply__:SetVelocity(Vector(0, 0, 0))
        end
    end)

    net.Receive(NetReset, function()
        GMM.Java.ClientResetView()
    end)
end

if SERVER then
    hook.Add("PlayerInitialSpawn", "gmm_java_mode_initial", function(Ply__)
        local Key__ = NormalKey(Ply__)

        if Key__ ~= nil then
            GMM.Java.NormalState[Key__] = false
        end

        timer.Simple(0.5, function()
            if IsValid(Ply__) then
                GMM.Java.ApplyPlayerNormal(Ply__)
                GMM.Java.GiveEmptyHands(Ply__, false)
            end
        end)
    end)

    hook.Add("PlayerSpawn", "gmm_java_mode_spawn", function(Ply__)
        timer.Simple(0, function()
            if not IsValid(Ply__) then
                return
            end

            Ply__:StripWeapons()
            GMM.Java.ApplyPlayerNormal(Ply__)
            GMM.Java.GiveEmptyHands(Ply__, true)

            net.Start(NetReset)
            net.Send(Ply__)
        end)
    end)

    hook.Add("InitPostEntity", "gmm_java_empty_hands_register", function()
        RegisterEmptyHands__()
        GMM.Java.EnsureEmptyHands()
    end)

    timer.Create("gmm_java_empty_hands", 1, 0, function()
        GMM.Java.EnsureEmptyHands()
    end)

    hook.Add("PlayerDroppedWeapon", "gmm_java_empty_hands_drop", function(Ply__, Weapon__)
        if not IsValid(Weapon__) or Weapon__:GetClass() ~= GMM.Java.EmptyHandsClass then
            return
        end

        local Pos__ = Weapon__:GetPos()
        Weapon__:Remove()

        timer.Simple(0, function()
            if IsValid(Ply__) then
                GMM.Java.GiveEmptyHands(Ply__, false)

                if isvector(Pos__) then
                    local Current__ = Ply__:GetWeapon(GMM.Java.EmptyHandsClass)

                    if IsValid(Current__) then
                        Current__:SetPos(Pos__)
                    end
                end
            end
        end)
    end)

    hook.Add("PlayerLoadout", "gmm_java_mode_loadout", function()
        return true
    end)

    hook.Add("Think", "gmm_java_mode_enforce", function()
        for _, Ply__ in ipairs(player.GetAll()) do
            if IsValid(Ply__) and Ply__:Alive() and not GMM.Java.IsPlayerNormal(Ply__) then
                if Ply__:GetMoveType() ~= MOVETYPE_NOCLIP then
                    Ply__:SetMoveType(MOVETYPE_NOCLIP)
                end

                if Ply__:GetNoDraw() == false then
                    Ply__:SetNoDraw(true)
                end
            end
        end
    end)

    hook.Add("PlayerDisconnected", "gmm_java_mode_leave", function(Ply__)
        local Key__ = NormalKey(Ply__)

        if Key__ ~= nil then
            GMM.Java.NormalState[Key__] = nil
        end
    end)

end

if CLIENT then
    function GMM.Java.ApplyCameraDelta(PitchDelta__, YawDelta__)
        local Pitch__ = GMM.Java.CameraPitch + PitchDelta__
        local Yaw__ = GMM.Java.CameraYaw + YawDelta__
        local RenderPitch__ = Pitch__
        local RenderYaw__ = Yaw__
        local Roll__ = 0

        Pitch__ = (Pitch__ + 180) % 360 - 180

        if Pitch__ > 90 then
            RenderPitch__ = 180 - Pitch__
            RenderYaw__ = Yaw__ + 180
            Roll__ = 180
        elseif Pitch__ < -90 then
            RenderPitch__ = -180 - Pitch__
            RenderYaw__ = Yaw__ + 180
            Roll__ = 180
        end

        RenderPitch__ = math.Clamp(RenderPitch__, -89, 89)
        RenderYaw__ = (RenderYaw__ + 180) % 360 - 180
        Yaw__ = (Yaw__ + 180) % 360 - 180

        GMM.Java.CameraPitch = Pitch__
        GMM.Java.CameraYaw = Yaw__
        GMM.Java.CameraAngles = Angle(RenderPitch__, RenderYaw__, Roll__)
    end

    function GMM.Java.MoveFOV(Delta__, Multiply__)
        local FOV__ = GMM.Java.CameraFOV

        if Multiply__ ~= nil then
            FOV__ = FOV__ * Multiply__
        else
            FOV__ = FOV__ + (Delta__ or 0)
        end

        GMM.Java.CameraFOV = math.Clamp(FOV__, GMM.Java.CameraMinFOV, GMM.Java.CameraMaxFOV)
    end

    function GMM.Java.GetCameraSpeedMultiplier()
        local Shift__ = input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT)
        local Caps__ = input.IsKeyDown(KEY_CAPSLOCK)

        if Shift__ then
            if Caps__ then
                return 0.25
            end

            return 4
        end

        if Caps__ then
            return 0.05
        end

        return 1
    end

    function GMM.Java.RequestReset()
        net.Start(NetReset)
        net.SendToServer()
    end

    function GMM.Java.SetHandsVisible(Visible__)
        local Ply__ = LocalPlayer()

        if not IsValid(Ply__) then
            return
        end

        local Hidden__ = Visible__ ~= true

        if Ply__.GetHands ~= nil then
            local Ok__, Hands__ = pcall(Ply__.GetHands, Ply__)

            if Ok__ and IsValid(Hands__) then
                Hands__:SetNoDraw(Hidden__)

                if Hidden__ then
                    Hands__:SetRenderMode(RENDERMODE_TRANSALPHA)
                    Hands__:SetColor(Color(255, 255, 255, 0))
                else
                    Hands__:SetRenderMode(RENDERMODE_NORMAL)
                    Hands__:SetColor(Color(255, 255, 255, 255))
                end
            end
        end

        for _, Child__ in ipairs(Ply__:GetChildren()) do
            if IsValid(Child__) then
                local Model__ = Child__:GetModel()

                if isstring(Model__)
                        and (string.find(Model__, "hand", 1, true) ~= nil
                        or string.find(Model__, "arm", 1, true) ~= nil) then
                    Child__:SetNoDraw(Hidden__)
                end
            end
        end

        if Hidden__ then
            for _, Hand__ in ipairs(ents.FindByClass("gmod_hands")) do
                if IsValid(Hand__) then
                    local Owner__ = nil

                    if Hand__.GetOwner ~= nil then
                        Owner__ = Hand__:GetOwner()
                    end

                    if Owner__ == nil or Owner__ == Ply__ then
                        Hand__:SetNoDraw(true)
                        Hand__:SetRenderMode(RENDERMODE_TRANSALPHA)
                        Hand__:SetColor(Color(255, 255, 255, 0))
                        GMM.Java.HiddenHands[Hand__] = true
                    end
                end
            end
        else
            for Hand__ in pairs(GMM.Java.HiddenHands) do
                if IsValid(Hand__) then
                    Hand__:SetNoDraw(false)
                    Hand__:SetRenderMode(RENDERMODE_NORMAL)
                    Hand__:SetColor(Color(255, 255, 255, 255))
                end
            end

            GMM.Java.HiddenHands = {}
        end

        GMM.Java.HandsVisible = Visible__ == true
    end

    function GMM.Java.IsWeaponHeld()
        local Ply__ = LocalPlayer()

        if not IsValid(Ply__) then
            return false
        end

        local Weapon__ = Ply__:GetActiveWeapon()

        if not IsValid(Weapon__) then
            return false
        end

        return Weapon__:GetClass() ~= GMM.Java.EmptyHandsClass
    end

    function GMM.Java.CapturePlayerFOV()
        local Ply__ = LocalPlayer()

        if not IsValid(Ply__) or Ply__.GetFOV == nil then
            return false
        end

        local Ok__, Value__ = pcall(Ply__.GetFOV, Ply__)

        if not Ok__ or not isnumber(Value__) or Value__ < 1 then
            return false
        end

        local Fov__ = math.Clamp(Value__, 10, 170)

        GMM.Java.NormalFOV = Fov__
        GMM.Java.ViewModelReferenceFOV = Fov__

        if not GMM.Java.FovCaptured then
            GMM.Java.FovCaptured = true
            GMM.Java.CameraDefaultFOV = Fov__
            GMM.Java.CameraFOV = Fov__
            GMM.Java.ViewFOV = Fov__
            GMM.Java.LastViewModelFOV = -1
        end

        return true
    end

    function GMM.Java.ApplyWeaponViewModelFOV()
        return
    end

    function GMM.Java.SyncViewModelFOV()
        return
    end

    function GMM.Java.GetMouseSensitivity()
        if GMM.Java.SensitivityConVar == nil then
            GMM.Java.SensitivityConVar = GetConVar("sensitivity")
            GMM.Java.MouseYawConVar = GetConVar("m_yaw")
            GMM.Java.MousePitchConVar = GetConVar("m_pitch")
        end

        local Sensitivity__ = 3
        local Yaw__ = 0.022
        local Pitch__ = 0.022

        if GMM.Java.SensitivityConVar ~= nil then
            local Value__ = GMM.Java.SensitivityConVar:GetFloat()

            if isnumber(Value__) and Value__ > 0 then
                Sensitivity__ = Value__
            end
        end

        if GMM.Java.MouseYawConVar ~= nil then
            local Value__ = GMM.Java.MouseYawConVar:GetFloat()

            if isnumber(Value__) then
                Yaw__ = Value__
            end
        end

        if GMM.Java.MousePitchConVar ~= nil then
            local Value__ = GMM.Java.MousePitchConVar:GetFloat()

            if isnumber(Value__) then
                Pitch__ = Value__
            end
        end

        return Sensitivity__, Yaw__, Pitch__
    end

    function GMM.Java.CanRotateCamera(Ply__)
        if not IsValid(Ply__) then
            return true
        end

        local Weapon__ = Ply__:GetActiveWeapon()

        if not IsValid(Weapon__) or Weapon__:GetClass() ~= "weapon_physgun" then
            return true
        end

        return not input.IsKeyDown(KEY_E)
    end

    function GMM.Java.CalcViewModel(_, _, _, _, Pos__, Ang__)
        if GMM.Java.IsPlayerNormal() then
            return
        end

        return Pos__, Ang__
    end

    function GMM.Java.ClientResetView()
        GMM.Java.CameraScroll = 0
        GMM.Java.FlipPitch = 0
        GMM.Java.FlipOvershoot = 0
        GMM.Java.UpsideDown = false
        GMM.Java.ArrowPitch = 0
        GMM.Java.ArrowYaw = 0
        GMM.Java.LastEyePitch = nil
        GMM.Java.CameraFOV = GMM.Java.CameraDefaultFOV
        GMM.Java.ViewFOV = GMM.Java.NormalFOV
        GMM.Java.HomeHeld = false
    end

    function GMM.Java.ResetCamera()
        if GMM.Java.IsPlayerNormal() then
            return
        end

        GMM.Java.ClientResetView()
        GMM.Java.RequestReset()
    end

    function GMM.Java.UpdateCamera()
        local Ply__ = LocalPlayer()

        if not IsValid(Ply__) then
            return
        end

        local Frame__ = math.min(FrameTime(), 0.1)
        local Multiplier__ = GMM.Java.GetCameraSpeedMultiplier()
        local Scroll__ = GMM.Java.CameraScroll or 0

        GMM.Java.CameraScroll = 0

        if Scroll__ ~= 0 then
            local Power__ = math.pow(math.abs(Scroll__), 2) / 20

            if Scroll__ > 0 then
                GMM.Java.MoveFOV(nil, 1 - Power__)
            else
                GMM.Java.MoveFOV(nil, 1 + Power__)
            end
        end

        if input.IsKeyDown(KEY_EQUAL) then
            GMM.Java.MoveFOV(-Multiplier__ * Frame__ * GMM.Java.CameraFOVRate)
        end

        if input.IsKeyDown(KEY_MINUS) then
            GMM.Java.MoveFOV(Multiplier__ * Frame__ * GMM.Java.CameraFOVRate)
        end

    end

    function GMM.Java.SuppressPickupNotices()
        if GAMEMODE == nil then
            return
        end

        if GMM.Java.PickupNoticesSuppressed == GAMEMODE then
            return
        end

        GMM.Java.PickupNoticesSuppressed = GAMEMODE

        local Silent__ = function()
            return true
        end

        GAMEMODE.HUDWeaponPickedUp = Silent__
        GAMEMODE.HUDItemPickedUp = Silent__
        GAMEMODE.HUDWeaponAmmoPickedUp = Silent__
    end

    GMM.Java.SuppressPickupNotices()

    hook.Add("InitPostEntity", "gmm_java_no_pickup_notices", function()
        GMM.Java.SuppressPickupNotices()
    end)

    hook.Add("HUDShouldDraw", "gmm_java_no_pickup_hud", function(Name__)
        if Name__ == "CHudPickup" or Name__ == "CHudInventoryPickup" then
            return false
        end
    end)

    hook.Add("PlayerBindPress", "gmm_java_null_hands_wheel", function(_, Bind__, Pressed__)
        if not Pressed__ then
            return
        end

        if Bind__ ~= "invnext" and Bind__ ~= "invprev" then
            return
        end

        local Ply__ = LocalPlayer()

        if not IsValid(Ply__) then
            return
        end

        if GMM.Java.IsPlayerNormal() and not GMM.Java.IsWeaponHeld() then
            return true
        end
    end)

    hook.Add("PlayerBindPress", "gmm_java_camera_scroll", function(_, Bind__, Pressed__)
        if not Pressed__ or GMM.Java.IsPlayerNormal() then
            return
        end

        if GMM.Java.IsWeaponHeld() then
            return
        end

        local Steps__ = nil

        if Bind__ == "invnext" then
            Steps__ = 1
        elseif Bind__ == "invprev" then
            Steps__ = -1
        end

        if Steps__ == nil then
            return
        end

        GMM.Java.CameraScroll = (GMM.Java.CameraScroll or 0) - Steps__

        return true
    end)

    function GMM.Java.CalcCameraView(_, Pos__, Angles__, _)
        if not isvector(Pos__) then
            return
        end

        if GMM.Java.IsPlayerNormal() then
            if isangle(Angles__) and math.abs(GMM.Java.ViewFOV - GMM.Java.NormalFOV) > 0.35 then
                return {
                    origin = Pos__,
                    angles = Angles__,
                    fov = GMM.Java.ViewFOV
                }
            end

            return
        end

        local Eye__ = EyeAngles()
        local ArrowPitch__ = GMM.Java.ArrowPitch or 0
        local ArrowYaw__ = GMM.Java.ArrowYaw or 0
        local Pitch__ = Eye__.p + ArrowPitch__
        local Yaw__ = Eye__.y + ArrowYaw__
        local Roll__ = 0

        if GMM.Java.UpsideDown then
            Roll__ = 180
        end

        Pitch__ = math.Clamp(Pitch__, -89, 89)
        Yaw__ = (Yaw__ + 180) % 360 - 180

        return {
            origin = Pos__,
            angles = Angle(Pitch__, Yaw__, Roll__),
            fov = GMM.Java.ViewFOV,
            drawviewer = false
        }
    end

    hook.Add("CalcViewModelView", "gmm_java_camera_viewmodel", function(Weapon__, ViewModel__, OldPos__, OldAng__, Pos__, Ang__)
        return GMM.Java.CalcViewModel(Weapon__, ViewModel__, OldPos__, OldAng__, Pos__, Ang__)
    end)

    hook.Add("PreDrawPlayerHands", "gmm_java_camera_hands_block", function()
        if not GMM.Java.IsPlayerNormal() then
            return true
        end
    end)

    function GMM.Java.EnsureHandsWrapper()
        if GAMEMODE == nil then
            return
        end

        if GMM.Java.HandsWrappedGamemode == GAMEMODE then
            return
        end

        if GAMEMODE.GMMHandsWrapper ~= nil and GAMEMODE.PreDrawPlayerHands == GAMEMODE.GMMHandsWrapper then
            GMM.Java.HandsWrappedGamemode = GAMEMODE
            return
        end

        GMM.Java.HandsWrappedGamemode = GAMEMODE
        GMM.Java.OriginalPreDrawPlayerHands = GAMEMODE.PreDrawPlayerHands

        local Wrapper__ = function(Self__, Hands__, ViewModel__, Ply__, Weapon__, Flags__)
            if not GMM.Java.IsPlayerNormal() then
                return true
            end

            if GMM.Java.OriginalPreDrawPlayerHands ~= nil then
                return GMM.Java.OriginalPreDrawPlayerHands(Self__, Hands__, ViewModel__, Ply__, Weapon__, Flags__)
            end

            return false
        end

        GAMEMODE.GMMHandsWrapper = Wrapper__
        GAMEMODE.PreDrawPlayerHands = Wrapper__
    end

    GMM.Java.EnsureHandsWrapper()

    hook.Add("InitPostEntity", "gmm_java_hands_wrapper", function()
        GMM.Java.EnsureHandsWrapper()
    end)

    hook.Add("OnViewModelChanged", "gmm_java_camera_hands_refresh", function()
        if not GMM.Java.IsPlayerNormal() then
            GMM.Java.SetHandsVisible(false)
        end
    end)

    hook.Add("PlayerSetHandsModel", "gmm_java_camera_hands_refresh", function()
        if not GMM.Java.IsPlayerNormal() then
            timer.Simple(0, function()
                GMM.Java.SetHandsVisible(false)
            end)
        end
    end)

    hook.Add("Think", "gmm_java_camera_update", function()
        if not GMM.Java.FovCaptured then
            GMM.Java.CapturePlayerFOV()
        end

        local Target__ = GMM.Java.NormalFOV
        local InCamera__ = not GMM.Java.IsPlayerNormal()

        if InCamera__ then
            GMM.Java.UpdateCamera()
            Target__ = GMM.Java.CameraFOV
        end

        local Frame__ = math.Clamp(FrameTime(), 0, 0.1)
        local Fraction__ = 1 - math.exp(-GMM.Java.FOVLerpSpeed * Frame__)

        GMM.Java.ViewFOV = GMM.Java.ViewFOV + (Target__ - GMM.Java.ViewFOV) * Fraction__

        if InCamera__ then
            local HandsNow__ = RealTime()

            if HandsNow__ - (GMM.Java.HandsCheckTime or 0) > 0.25 then
                GMM.Java.HandsCheckTime = HandsNow__
                GMM.Java.SetHandsVisible(false)
            end
        end
    end)

    hook.Add("Think", "gmm_java_camera_home", function()
        if not GMM.Java.IsPlayerNormal() then
            local Down__ = input.IsKeyDown(KEY_HOME)

            if Down__ and not GMM.Java.HomeHeld then
                if not gui.IsConsoleVisible() and not gui.IsGameUIVisible() then
                    GMM.Java.ResetCamera()
                end
            end

            GMM.Java.HomeHeld = Down__
        else
            GMM.Java.HomeHeld = false
        end
    end)

    hook.Add("CalcView", "gmm_java_camera_view", function(Ply__, Pos__, Angles__, Fov__)
        return GMM.Java.CalcCameraView(Ply__, Pos__, Angles__, Fov__)
    end)

    concommand.Add("gmm_woowzcore_changeplayerstate", function(_, _, Args__)
        local Arg__ = nil

        if istable(Args__) and Args__[1] ~= nil then
            Arg__ = string.lower(Args__[1])
        end

        local Ply__ = LocalPlayer()

        if not IsValid(Ply__) then
            return
        end

        local InCamera__ = not GMM.Java.IsPlayerNormal()
        local WantCamera__ = not InCamera__

        if Arg__ == "normal" or Arg__ == "1" then
            WantCamera__ = false
        elseif Arg__ == "camera" or Arg__ == "0" then
            WantCamera__ = true
        end

        if WantCamera__ == InCamera__ then
            return
        end

        GMM.Java.FlipPitch = 0
        GMM.Java.FlipOvershoot = 0
        GMM.Java.UpsideDown = false
        GMM.Java.ArrowPitch = 0
        GMM.Java.ArrowYaw = 0
        GMM.Java.CameraScroll = 0
        GMM.Java.FovCaptured = true

        if InCamera__ then
            GMM.Java.SetPlayerNormal(true)
            return
        end

        GMM.Java.SetPlayerNormal(false)
    end)

    timer.Simple(0, function()
        RegisterEmptyHands__()
        GMM.Java.CapturePlayerFOV()
    end)

    hook.Add("InitPostEntity", "gmm_java_client_fov_init", function()
        GMM.Java.FovCaptured = false
        GMM.Java.NormalFovInit = false
        RegisterEmptyHands__()
        GMM.Java.CapturePlayerFOV()
    end)

    timer.Create("gmm_java_fov_capture_retry", 1, 15, function()
        RegisterEmptyHands__()

        if GMM.Java.CapturePlayerFOV() and GMM.Java.FovCaptured then
            timer.Remove("gmm_java_fov_capture_retry")
        end
    end)
end

local SuppressedHud = {
    CHudHealth          = true,
    CHudBattery         = true,
    CHudSuitPower       = true,
    CHudAmmo            = true,
    CHudSecondaryAmmo   = true,
    CHudCrosshair       = true,
    CHudHistoryResource = true,
    CHudPickup          = true,
    CHudDeathNotice     = true,
    CHudZoom            = true
}

GMM.Hud.WoowzCoreJava = function()
end

GMM.Hud.WoowzCoreJava_ShouldDraw = function(Name)
    if SuppressedHud[Name] then return false end
end

GMM.Hud.WoowzCoreJava_DrawDeathNotice = function() return false end
GMM.Hud.WoowzCoreJava_HUDDrawTargetID = function() return false end

GMM.Java.SkyboxMaterialPathPNG = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/java/desktop.png"
GMM.Java.SkyboxMaterialFlags   = "noclamp smooth"
GMM.Java.SkyboxColor           = Color(255, 255, 255, 255)
GMM.Java.SkyboxVisible         = true
GMM.Java.SkyboxMaterial        = nil
GMM.Java.SkyboxMaterialTried   = false
GMM.Java.SphereModel           = "models/woowz11/other/skysphere.mdl"
GMM.Java.SphereScale           = 1
GMM.Java.SphereAngle           = Angle(0, 180, 0)
GMM.Java.SphereMaterialPathPNG = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/java/sky2.png"
GMM.Java.SphereMaterialFlags   = "noclamp smooth"
GMM.Java.SphereMaterialName    = "gmm_java_sky2"
GMM.Java.SphereSubMaterial     = "!gmm_java_sky2"
GMM.Java.SphereMaterial        = nil
GMM.Java.SphereMaterialTried   = false
GMM.Java.SphereMaterialApplied = false
GMM.Java.SphereEntity          = nil
GMM.Java.SphereMissingLogged   = false
GMM.Java.SphereAutoScale       = true
GMM.Java.SphereRadius          = 8000
GMM.Java.SphereBaseRadius      = nil
GMM.Java.SphereRetries         = 0
GMM.Java.SphereMaxRetries      = 120
GMM.Java.SphereDrawTime        = -1
GMM.Java.SphereRender          = nil

if SERVER then
    util.PrecacheModel(GMM.Java.SphereModel)
end

if CLIENT then
    local function SphereContentReady(Path__)
        if not isstring(Path__) or Path__ == "" then
            return false
        end

        local BasePath__ = string.gsub(Path__, "%.mdl$", "")

        if not file.Exists(Path__, "GAME") then
            return false
        end

        if not file.Exists(BasePath__ .. ".vvd", "GAME") then
            return false
        end

        return file.Exists(BasePath__ .. ".dx90.vtx", "GAME")
                or file.Exists(BasePath__ .. ".dx80.vtx", "GAME")
                or file.Exists(BasePath__ .. ".vtx", "GAME")
                or file.Exists(BasePath__ .. ".sw.vtx", "GAME")
                or file.Exists(BasePath__ .. ".360.vtx", "GAME")
    end

    function GMM.Java.GetSkyboxMaterial()
        if GMM.Java.SkyboxMaterial ~= nil and not GMM.Java.SkyboxMaterial:IsError() then
            return GMM.Java.SkyboxMaterial
        end

        if GMM.Java.SkyboxMaterialTried then
            return nil
        end

        GMM.Java.SkyboxMaterialTried = true

        local Mat__ = Material(GMM.Java.SkyboxMaterialPathPNG, GMM.Java.SkyboxMaterialFlags)

        if Mat__ == nil or Mat__:IsError() then
            return nil
        end

        GMM.Java.SkyboxMaterial = Mat__

        return Mat__
    end

    function GMM.Java.GetSphereMaterial()
        if GMM.Java.SphereMaterial ~= nil and not GMM.Java.SphereMaterial:IsError() then
            return GMM.Java.SphereMaterial
        end

        if GMM.Java.SphereMaterialTried then
            return nil
        end

        GMM.Java.SphereMaterialTried = true

        local Import__ = Material(GMM.Java.SphereMaterialPathPNG, GMM.Java.SphereMaterialFlags)

        if Import__ == nil or Import__:IsError() then
            return nil
        end

        local Texture__ = Import__:GetTexture("$basetexture")

        if Texture__ == nil then
            return nil
        end

        local Mat__ = CreateMaterial(GMM.Java.SphereMaterialName, "VertexLitGeneric", {
            ["$basetexture"] = Texture__:GetName(),
            ["$translucent"] = 1,
            ["$model"] = 1,
            ["$nocull"] = 1,
            ["$nolod"] = 1,
            ["$realwidth"] = tostring(Texture__:Width()),
            ["$realheight"] = tostring(Texture__:Height())
        })

        if Mat__ == nil or Mat__:IsError() then
            return nil
        end

        GMM.Java.SphereMaterial = Mat__
        GMM.Java.SphereSubMaterial = "!" .. GMM.Java.SphereMaterialName

        return Mat__
    end

    function GMM.Java.ApplySphereMaterial(Sphere__)
        if not IsValid(Sphere__) then return end

        if GMM.Java.GetSphereMaterial() == nil then
            return false
        end

        Sphere__:SetSubMaterial(0, GMM.Java.SphereSubMaterial)
        GMM.Java.SphereMaterialApplied = true

        return true
    end

    function GMM.Java.ResetSkybox()
        GMM.Java.SkyboxMaterial = nil
        GMM.Java.SkyboxMaterialTried = false
        GMM.Java.SphereMaterial = nil
        GMM.Java.SphereMaterialTried = false

        if IsValid(GMM.Java.SphereEntity) then
            GMM.Java.SphereEntity:Remove()
        end

        GMM.Java.SphereEntity = nil
        GMM.Java.SphereMaterialApplied = false
        GMM.Java.SphereMissingLogged = false
        GMM.Java.SphereBaseRadius = nil
        GMM.Java.SphereRetries = 0
        GMM.Java.SphereDrawTime = -1
        GMM.Java.SphereRender = nil
        timer.Remove("gmm_java_sky_sphere_wait")
    end

    local function ApplySphereScale(Sphere__)
        if not IsValid(Sphere__) then return end

        if not GMM.Java.SphereAutoScale then
            Sphere__:SetModelScale(GMM.Java.SphereScale or 1, 0)
            return
        end

        local BaseRadius__ = GMM.Java.SphereBaseRadius

        if BaseRadius__ == nil or BaseRadius__ <= 0 then
            return
        end

        Sphere__:SetModelScale((GMM.Java.SphereRadius or 8000) / BaseRadius__, 0)
    end

    function GMM.Java.MeasureSphere(Sphere__)
        if not IsValid(Sphere__) then return end

        local Mins__, Maxs__ = nil, nil

        if Sphere__.GetModelBounds ~= nil then
            Mins__, Maxs__ = Sphere__:GetModelBounds()
        end

        if (Mins__ == nil or Maxs__ == nil) and Sphere__.GetRenderBounds ~= nil then
            Mins__, Maxs__ = Sphere__:GetRenderBounds()
        end

        if Mins__ == nil or Maxs__ == nil then
            return false
        end

        local Radius__ = math.max(Mins__:Length(), Maxs__:Length())

        if Radius__ <= 0 then
            return false
        end

        GMM.Java.SphereBaseRadius = Radius__
        ApplySphereScale(Sphere__)

        return true
    end

    function GMM.Java.GetSphereEntity()
        if IsValid(GMM.Java.SphereEntity) then
            return GMM.Java.SphereEntity
        end

        return nil
    end

    function GMM.Java.EnsureSphere()
        if IsValid(GMM.Java.SphereEntity) then
            return GMM.Java.SphereEntity
        end

        if not SphereContentReady(GMM.Java.SphereModel) then
            GMM.Java.SphereRetries = GMM.Java.SphereRetries + 1

            if GMM.Java.SphereRetries >= GMM.Java.SphereMaxRetries
                    and not GMM.Java.SphereMissingLogged then
                GMM.Java.SphereMissingLogged = true
                timer.Remove("gmm_java_sky_sphere_wait")
            end

            return nil
        end

        local Sphere__ = ClientsideModel(GMM.Java.SphereModel, RENDERGROUP_OTHER)

        if not IsValid(Sphere__) then
            GMM.Java.SphereRetries = GMM.Java.SphereRetries + 1
            return nil
        end

        local AppliedModel__ = Sphere__:GetModel()

        if not isstring(AppliedModel__)
                or string.lower(AppliedModel__) ~= string.lower(GMM.Java.SphereModel) then
            Sphere__:Remove()
            GMM.Java.SphereRetries = GMM.Java.SphereRetries + 1
            return nil
        end

        Sphere__:SetNoDraw(true)
        Sphere__:SetModelScale(1, 0)
        Sphere__:SetRenderMode(RENDERMODE_NORMAL)
        Sphere__:SetAngles(GMM.Java.SphereAngle or Angle(0, 180, 0))

        GMM.Java.SphereEntity = Sphere__
        GMM.Java.SphereBaseRadius = nil

        GMM.Java.ApplySphereMaterial(Sphere__)

        local Attempts__ = 0

        local function TryMeasure__()
            if not IsValid(Sphere__) then return end

            if GMM.Java.MeasureSphere(Sphere__) then return end

            Attempts__ = Attempts__ + 1

            if Attempts__ < 20 then
                timer.Simple(0.1, TryMeasure__)
            end
        end

        timer.Simple(0.1, TryMeasure__)

        return Sphere__
    end

    function GMM.Java.StartSphereRetry()
        timer.Remove("gmm_java_sky_sphere_wait")

        GMM.Java.SphereRetries = 0
        GMM.Java.SphereMissingLogged = false

        timer.Create("gmm_java_sky_sphere_wait", 1, GMM.Java.SphereMaxRetries, function()
            if IsValid(GMM.Java.SphereEntity) then
                timer.Remove("gmm_java_sky_sphere_wait")
                return
            end

            GMM.Java.EnsureSphere()
        end)
    end

    function GMM.Java.DrawSkyboxSphere()
        if not GMM.Java.SkyboxVisible then return end

        local Now__ = RealTime()

        if Now__ - GMM.Java.SphereDrawTime < 0.001 then
            return
        end

        GMM.Java.SphereDrawTime = Now__

        local Sphere__ = GMM.Java.GetSphereEntity()

        if Sphere__ == nil then
            return
        end

        if not GMM.Java.SphereMaterialApplied then
            GMM.Java.ApplySphereMaterial(Sphere__)
        end

        ApplySphereScale(Sphere__)

        local View__ = render.GetViewSetup(true)
        local Origin__ = EyePos()
        local CameraAngles__ = EyeAngles()

        if View__ ~= nil then
            if isvector(View__.origin) then
                Origin__ = View__.origin
            end

            if isangle(View__.angles) then
                CameraAngles__ = View__.angles
            end
        end

        local Angles__ = GMM.Java.SphereAngle or Angle(0, 180, 0)

        if not isvector(Origin__) then
            Origin__ = Vector(0, 0, 0)
        end

        if not isangle(Angles__) then
            Angles__ = Angle(0, 180, 0)
        end

        local Render__ = GMM.Java.SphereRender

        if Render__ == nil then
            Render__ = {
                model = Sphere__:GetModel(),
                pos = Vector(0, 0, 0),
                angle = Angle(0, 0, 0)
            }

            GMM.Java.SphereRender = Render__
        end

        Render__.model = Sphere__:GetModel()
        Render__.pos = Origin__
        Render__.angle = Angles__

        Sphere__:SetPos(Origin__)
        Sphere__:SetAngles(Angles__)

        cam.Start3D(Origin__, CameraAngles__, math.Clamp(GMM.Java.ViewFOV or 90, 1, 179))
        render.OverrideDepthEnable(true, false)
        render.SetBlend(1)
        render.SetColorModulation(1, 1, 1)
        render.CullMode(MATERIAL_CULLMODE_NONE)
        render.SuppressEngineLighting(true)
        render.ResetModelLighting(1, 1, 1)
        render.SetLightingMode(2)
        render.Model(Render__, Sphere__)
        render.SetLightingMode(0)
        render.ResetModelLighting(1, 1, 1)
        render.SuppressEngineLighting(false)
        render.CullMode(MATERIAL_CULLMODE_CCW)
        render.SetColorModulation(1, 1, 1)
        render.OverrideDepthEnable(false)
        cam.End3D()
    end

    function GMM.Java.DrawSkyboxScreen()
        if not GMM.Java.SkyboxVisible then return end

        local W__   = math.max(math.floor(ScrW()), 1)
        local H__   = math.max(math.floor(ScrH()), 1)
        local Mat__ = GMM.Java.GetSkyboxMaterial()

        cam.Start2D()
        surface.SetDrawColor(0, 0, 0, 255)
        surface.DrawRect(0, 0, W__, H__)

        if Mat__ ~= nil then
            local Color__ = GMM.Java.SkyboxColor or Color(255, 255, 255, 255)

            surface.SetMaterial(Mat__)
            surface.SetDrawColor(Color__.r, Color__.g, Color__.b, Color__.a)
            surface.DrawTexturedRectUV(0, 0, W__, H__, 0, 0, 1, 1)
        end
        cam.End2D()
    end

    hook.Add("PostDraw2DSkyBox", "gmm_java_skybox_2d", function()
        GMM.Java.DrawSkyboxScreen()
        GMM.Java.DrawSkyboxSphere()
    end)

    hook.Add("InitPostEntity", "gmm_java_skybox_init", function()
        GMM.Java.ResetSkybox()
        GMM.Java.GetSkyboxMaterial()
        GMM.Java.StartSphereRetry()
        GMM.Java.EnsureSphere()
    end)

    hook.Add("ShutDown", "gmm_java_skybox_shutdown", function()
        GMM.Java.ResetSkybox()
    end)
end



--[[ ======================================================================
    GMM: CAMERA AND VIEW MODEL REWRITE
    THIS BLOCK IS AUTHORITATIVE. IT REPLACES EVERY EARLIER CAMERA AND
    VIEW MODEL IMPLEMENTATION IN THIS FILE.

    OPEN API
    GMM.Java.CamState
        TABLE. Init, Yaw, Pitch, RenderPitch, RenderYaw, Roll, Inverted,
        WrittenYaw, WrittenPitch, PitchPerCount, ArrowDeltaYaw,
        ArrowDeltaPitch, RawMouseY, Debug, DebugHUD, counters.
    GMM.Java.CamReset()
        RESETS CAMERA ANGLES, ARROWS AND THE UPSIDE DOWN STATE.
    GMM.Java.CamComputeRender()
        CONVERTS THE UNWRAPPED PITCH AND YAW INTO RENDER PITCH, YAW
        AND ROLL. ROLL IS 180 WHEN LOOKING PAST THE VERTICAL POLE.
    GMM.Java.CalcCameraView(Ply, Pos, Angles, Fov)
        ONLY ADDS ARROW OFFSETS, THE UPSIDE DOWN ROLL AND THE SMOOTH
        ViewFOV. VISUAL POSITION AND MOUSE SENSITIVITY ARE UNTOUCHED.
    GMM.Java.CalcViewModel(...)
        ALWAYS RETURNS NOTHING. THE DEFAULT ENGINE VIEW MODEL IS USED.
        ITS FOV IS NEVER WRITTEN OR RESCALED.
    GMM.Java.CamDump(Reason)
        PRINTS THE FULL CAMERA AND VIEW MODEL DIAGNOSTIC SNAPSHOT.
    GMM.Java.CamSetDebug(bool), GMM.Java.CamSetHUD(bool)
        TOGGLES THE HEARTBEAT LOG AND THE SCREEN OVERLAY.

    CONSOLE
        gmm_java_cam_debug <0|1>
        gmm_java_cam_dump
        gmm_java_cam_hud <0|1>

    ROTATION PATH
        THE ENGINE APPLIES THE MOUSE TO THE Cmd VIEW ANGLES WITH THE
        USER sensitivity, m_yaw AND m_pitch. CreateMove READS THAT
        APPLIED DELTA, ADDS THE ARROW KEYS DIRECTLY AND WRITES OUR
        ANGLES BACK IN THE SAME TICK. ARROWS USE engine.TickInterval,
        SO THEY ARE SYNCHRONIZED WITH THE CAMERA ONE TO ONE.
        AT THE ±89 POLE THE ENGINE CLAMPS PITCH, SO THE REMAINING
        MOUSE COUNTS ARE CONVERTED WITH THE LEARNED PitchPerCount.
        PAST 90 DEGREES THE CAMERA GOES UPSIDE DOWN: PITCH IS
        REFLECTED, YAW GETS +180, ROLL BECOMES 180 AND THE YAW DELTA
        IS INVERTED, SO THE MOUSE STILL TURNS THE VIEW THE SAME WAY.
    NORMAL MODE
        PILOT LEAVING THE CAMERA ENTERS MOVETYPE_NOCLIP DIRECTLY, SO
        FLIGHT IS ALREADY ENABLED WHILE THE BODY STAYS VISIBLE AND
        ALL WEAPONS AND TOOLS KEEP WORKING.
    VIEW MODEL
        SWEP TABLES, ViewModelFOV FIELDS, viewmodel_fov AND SetFOV ARE
        NEVER WRITTEN. THE CONVAR IS READ FOR THE DIAGNOSTIC DUMP
        ONLY. THE ENGINE RENDERS THE VIEW MODEL WITH WHATEVER VALUE
        THE PLAYER HAS.
        VALUE 89 CAME FROM AN OLD BUILD AND WAS NEVER RESTORED BY
        THE CONSOLE COMMAND IN TIME, SO THE USER SET 54 MANUALLY.
        THIS BUILD CONTAINS NO CODE THAT TOUCHES IT.
        CalcViewModelView RETURNS THE VIEW POSITION WITH ROLL 0, SO
        THE VIEW MODEL STAYS LEVEL WHILE THE WORLD IS UPSIDE DOWN.
====================================================================== ]]

if CLIENT then
    GMM.Java.CamState = GMM.Java.CamState or {}

    local Cam__ = GMM.Java.CamState

    Cam__.Init = false
    Cam__.ForceZero = false
    Cam__.Yaw = 0
    Cam__.Pitch = 0
    Cam__.RenderPitch = 0
    Cam__.RenderYaw = 0
    Cam__.Roll = 0
    Cam__.Inverted = false
    Cam__.WrittenYaw = 0
    Cam__.WrittenPitch = 0
    Cam__.PitchPerCount = nil
    Cam__.YawPerCount = nil
    Cam__.WasInverted = false
    Cam__.NextRaw = false
    Cam__.ArrowDeltaYaw = 0
    Cam__.ArrowDeltaPitch = 0
    Cam__.RawMouseX = 0
    Cam__.RawMouseY = 0
    Cam__.Debug = true
    Cam__.DebugHUD = true
    Cam__.DebugTime = 0
    Cam__.CalcViewCalls = 0
    Cam__.CalcViewModelCalls = 0
    Cam__.CreateMoveCalls = 0
    Cam__.LastCalcView = 0
    Cam__.LastCalcViewModel = 0
    Cam__.FlipLog = false

    local function Wrap360(Pitch__)
        return Pitch__ % 360
    end

    local function ShortestDelta(Current__, Previous__)
        local Delta__ = Current__ - Previous__

        if Delta__ > 180 then
            Delta__ = Delta__ - 360
        elseif Delta__ < -180 then
            Delta__ = Delta__ + 360
        end

        return Delta__
    end

    function GMM.Java.CamReset()
        local State__ = GMM.Java.CamState

        State__.Init = false
        State__.Yaw = 0
        State__.Pitch = 0
        State__.RenderPitch = 0
        State__.RenderYaw = 0
        State__.Roll = 0
        State__.Inverted = false
        State__.WrittenYaw = 0
        State__.WrittenPitch = 0
        State__.PitchPerCount = nil
        State__.YawPerCount = nil
        State__.ArrowDeltaYaw = 0
        State__.ArrowDeltaPitch = 0
        State__.RawMouseX = 0
        State__.RawMouseY = 0
        State__.NextRaw = false
        State__.FlipLog = false
    end

    function GMM.Java.CamComputeRender()
        local State__ = GMM.Java.CamState
        local Cycle__ = Wrap360(State__.Pitch)
        local RenderPitch__ = Cycle__
        local RenderYaw__ = State__.Yaw
        local Roll__ = 0
        local Inverted__ = false

        if Cycle__ > 90 and Cycle__ < 270 then
            RenderPitch__ = 180 - Cycle__
            RenderYaw__ = State__.Yaw + 180
            Roll__ = 180
            Inverted__ = true
        elseif Cycle__ >= 270 then
            RenderPitch__ = Cycle__ - 360
        end

        State__.RenderPitch = math.Clamp(RenderPitch__, -89, 89)
        State__.RenderYaw = (RenderYaw__ + 180) % 360 - 180
        State__.Roll = Roll__
        State__.Inverted = Inverted__

        if Inverted__ ~= State__.FlipLog then
            State__.FlipLog = Inverted__

            if State__.Debug then
                print(string.format(
                        "[GMM] [CAMERA] UPSIDE DOWN %s PITCH %.2f YAW %.2f ROLL %.0f",
                        Inverted__ and "TRUE" or "FALSE",
                        State__.Pitch,
                        State__.Yaw,
                        Roll__
                ))
            end
        end
    end

    function GMM.Java.CalcViewModel(_, _, _, _, Pos__, Ang__)
        local State__ = GMM.Java.CamState

        State__.CalcViewModelCalls = State__.CalcViewModelCalls + 1
        State__.LastCalcViewModel = RealTime()

        if GMM.Java.IsPlayerNormal() or not State__.Init then
            return
        end

        if not isvector(Pos__) or not isangle(Ang__) then
            return
        end

        return Pos__, Angle(State__.RenderPitch, State__.RenderYaw, 0)
    end

    function GMM.Java.ClientResetView()
        local State__ = GMM.Java.CamState

        GMM.Java.CamReset()
        GMM.Java.CameraScroll = 0
        GMM.Java.CameraFOV = GMM.Java.CameraDefaultFOV
        GMM.Java.ViewFOV = GMM.Java.NormalFOV
        GMM.Java.HomeHeld = false

        State__.ArrowDeltaYaw = 0
        State__.ArrowDeltaPitch = 0
    end

    function GMM.Java.ResetCamera()
        if GMM.Java.IsPlayerNormal() then
            return
        end

        GMM.Java.ClientResetView()
        GMM.Java.RequestReset()

        local State__ = GMM.Java.CamState

        State__.Init = true
        State__.ForceZero = true
        State__.Yaw = 0
        State__.Pitch = 0
        State__.WrittenYaw = 0
        State__.WrittenPitch = 0
        State__.WasInverted = false
        State__.PitchPerCount = nil

        GMM.Java.CamComputeRender()
    end

    function GMM.Java.UpdateCamera()
        local Ply__ = LocalPlayer()

        if not IsValid(Ply__) then
            return
        end

        local State__ = GMM.Java.CamState
        local Frame__ = math.min(FrameTime(), 0.1)
        local Multiplier__ = GMM.Java.GetCameraSpeedMultiplier()
        local Scroll__ = GMM.Java.CameraScroll or 0

        GMM.Java.CameraScroll = 0

        if Scroll__ ~= 0 then
            local Power__ = math.pow(math.abs(Scroll__), 2) / 20

            if Scroll__ > 0 then
                GMM.Java.MoveFOV(nil, 1 - Power__)
            else
                GMM.Java.MoveFOV(nil, 1 + Power__)
            end
        end

        if input.IsKeyDown(KEY_EQUAL) then
            GMM.Java.MoveFOV(-Multiplier__ * Frame__ * GMM.Java.CameraFOVRate)
        end

        if input.IsKeyDown(KEY_MINUS) then
            GMM.Java.MoveFOV(Multiplier__ * Frame__ * GMM.Java.CameraFOVRate)
        end

    end

    function GMM.Java.SyncCamera()
        return
    end

    local function GetWeaponInfo()
        local Ply__ = LocalPlayer()

        if not IsValid(Ply__) then
            return "NONE", "NIL", "NIL"
        end

        local Weapon__ = Ply__:GetActiveWeapon()

        if not IsValid(Weapon__) then
            return "NONE", "NIL", "NIL"
        end

        local Class__ = Weapon__:GetClass()
        local Stored__ = "NIL"
        local ViewModel__ = tostring(Weapon__.ViewModel or "NIL")

        if weapons ~= nil and weapons.GetStored ~= nil then
            local Table__ = weapons.GetStored(Class__)

            if istable(Table__) then
                Stored__ = tostring(Table__.ViewModelFOV)
                ViewModel__ = tostring(Table__.ViewModel)
            end
        end

        return Class__, Stored__, ViewModel__
    end

    function GMM.Java.CamDump(Reason__)
        local State__ = GMM.Java.CamState
        local Ply__ = LocalPlayer()
        local Eye__ = EyeAngles()
        local Sensitivity__ = 3
        local MouseYaw__ = 0.022
        local MousePitch__ = 0.022
        local Sens__ = GetConVar("sensitivity")
        local YawCvar__ = GetConVar("m_yaw")
        local PitchCvar__ = GetConVar("m_pitch")
        local ViewModelFov__ = GetConVar("viewmodel_fov")
        local WeaponClass__, StoredVmFov__, WeaponModel__ = GetWeaponInfo()

        if Sens__ ~= nil then Sensitivity__ = Sens__:GetFloat() end
        if YawCvar__ ~= nil then MouseYaw__ = YawCvar__:GetFloat() end
        if PitchCvar__ ~= nil then MousePitch__ = PitchCvar__:GetFloat() end

        print("[GMM] [CAMERA] DUMP BEGIN: " .. string.upper(tostring(Reason__ or "MANUAL")))
        print(string.format(
                "[GMM] [CAMERA] MODE NORMAL %s WHOLE %s INIT %s INVERTED %s",
                GMM.Java.IsPlayerNormal() and "TRUE" or "FALSE",
                GMM.Java.IsPlayerNormal(Ply__) and "TRUE" or "FALSE",
                State__.Init and "TRUE" or "FALSE",
                State__.Inverted and "TRUE" or "FALSE"
        ))
        print(string.format(
                "[GMM] [CAMERA] ENGINE PITCH %.3f YAW %.3f FOV %s",
                Eye__.p,
                Eye__.y,
                tostring(Ply__.GetFOV ~= nil and Ply__:GetFOV() or -1)
        ))
        print(string.format(
                "[GMM] [CAMERA] RAW PITCH %.3f YAW %.3f RENDER PITCH %.3f YAW %.3f ROLL %.0f",
                State__.Pitch,
                State__.Yaw,
                State__.RenderPitch,
                State__.RenderYaw,
                State__.Roll
        ))
        print(string.format(
                "[GMM] [CAMERA] WRITTEN PITCH %.3f YAW %.3f PITCH PER COUNT %s YAW PER COUNT %s",
                State__.WrittenPitch,
                State__.WrittenYaw,
                tostring(State__.PitchPerCount),
                tostring(State__.YawPerCount)
        ))
        print(string.format(
                "[GMM] [CAMERA] CYCLE %.2f NEXT RAW %s RAW MOUSE X %s Y %s",
                State__.Pitch % 360,
                State__.NextRaw and "TRUE" or "FALSE",
                tostring(State__.RawMouseX),
                tostring(State__.RawMouseY)
        ))
        print(string.format(
                "[GMM] [CAMERA] FOV VIEW %.3f CAMERA %.3f DEFAULT %.3f NORMAL %.3f",
                GMM.Java.ViewFOV,
                GMM.Java.CameraFOV,
                GMM.Java.CameraDefaultFOV,
                GMM.Java.NormalFOV
        ))
        print(string.format(
                "[GMM] [CAMERA] SENSITIVITY %.3f M YAW %.4f M PITCH %.4f",
                Sensitivity__,
                MouseYaw__,
                MousePitch__
        ))
        print(string.format(
                "[GMM] [CAMERA] VIEWMODEL FOV CONVAR %s DEFAULT %s",
                tostring(ViewModelFov__ ~= nil and ViewModelFov__:GetFloat() or "NIL"),
                tostring(ViewModelFov__ ~= nil and ViewModelFov__:GetDefault() or "NIL")
        ))
        print(string.format(
                "[GMM] [CAMERA] WEAPON %s STORED VIEWMODEL FOV %s MODEL %s",
                string.upper(WeaponClass__),
                string.upper(StoredVmFov__),
                string.upper(tostring(WeaponModel__))
        ))
        print(string.format(
                "[GMM] [CAMERA] COUNTERS CALCVIEW %s CALCVM %s CREATEMOVE %s",
                tostring(State__.CalcViewCalls),
                tostring(State__.CalcViewModelCalls),
                tostring(State__.CreateMoveCalls)
        ))
        print(string.format(
                "[GMM] [CAMERA] PHYSGUN BLOCK %s HANDS VISIBLE %s",
                GMM.Java.CanRotateCamera(Ply__) and "FALSE" or "TRUE",
                GMM.Java.HandsVisible and "TRUE" or "FALSE"
        ))
        print("[GMM] [CAMERA] DUMP END")
    end

    function GMM.Java.CamSetDebug(Enabled__)
        GMM.Java.CamState.Debug = Enabled__ == true
    end

    function GMM.Java.CamSetHUD(Enabled__)
        GMM.Java.CamState.DebugHUD = Enabled__ == true
    end

    concommand.Add("gmm_java_cam_debug", function(_, _, Args__)
        local Value__ = Args__ and Args__[1] or "1"
        GMM.Java.CamSetDebug(Value__ ~= "0")
        print("[GMM] [CAMERA] DEBUG " .. (GMM.Java.CamState.Debug and "ON" or "OFF"))
    end)

    concommand.Add("gmm_java_cam_hud", function(_, _, Args__)
        local Value__ = Args__ and Args__[1] or "1"
        GMM.Java.CamSetHUD(Value__ ~= "0")
        print("[GMM] [CAMERA] DEBUG HUD " .. (GMM.Java.CamState.DebugHUD and "ON" or "OFF"))
    end)

    concommand.Add("gmm_java_cam_dump", function()
        GMM.Java.CamDump("CONSOLE")
    end)

    hook.Remove("InputMouseApply", "gmm_java_camera_flip_track")
    hook.Remove("Think", "gmm_java_camera_update")
    hook.Remove("PlayerBindPress", "gmm_java_camera_arrow_keys")

    hook.Add("InputMouseApply", "gmm_java_camera_input", function(_, MouseX__, MouseY__, Angle__)
        local State__ = GMM.Java.CamState

        if GMM.Java.IsPlayerNormal() then
            State__.RawMouseX = 0
            State__.RawMouseY = 0
            return
        end

        if not GMM.Java.CanRotateCamera(LocalPlayer()) then
            State__.RawMouseX = 0
            State__.RawMouseY = 0
            return true
        end

        State__.RawMouseX = (State__.RawMouseX or 0) + (MouseX__ or 0)
        State__.RawMouseY = (State__.RawMouseY or 0) + (MouseY__ or 0)

        return
    end)

    hook.Add("CreateMove", "gmm_java_camera_create_move", function(Cmd__)
        if GMM.Java.IsPlayerNormal() then
            GMM.Java.CamState.Init = false
            return
        end

        local State__ = GMM.Java.CamState
        local Engine__ = Cmd__:GetViewAngles()

        State__.CreateMoveCalls = State__.CreateMoveCalls + 1

        if State__.ForceZero then
            State__.ForceZero = false
            State__.RawMouseX = 0
            State__.RawMouseY = 0
            State__.ArrowDeltaYaw = 0
            State__.ArrowDeltaPitch = 0
            GMM.Java.CamComputeRender()
            Cmd__:SetViewAngles(Angle(0, 0, 0))
            return
        end

        if not State__.Init then
            State__.Yaw = Wrap360(Engine__.y or 0)
            State__.Pitch = Wrap360(Engine__.p or 0)
            State__.WrittenYaw = Engine__.y or 0
            State__.WrittenPitch = Engine__.p or 0
            State__.NextRaw = false
            State__.Init = true
            GMM.Java.CamComputeRender()

            if State__.Debug then
                print(string.format(
                        "[GMM] [CAMERA] ATTACHED: ENGINE PITCH %.2f YAW %.2f FOV %s VIEWMODEL FOV %s",
                        State__.Pitch,
                        State__.Yaw,
                        tostring(GMM.Java.CameraFOV),
                        tostring(GetConVar("viewmodel_fov") ~= nil and GetConVar("viewmodel_fov"):GetFloat() or -1)
                ))
            end
        else
            local DeltaYaw__ = 0
            local DeltaPitch__ = 0
            local RawX__ = State__.RawMouseX or 0
            local RawY__ = State__.RawMouseY or 0
            local PrevInverted__ = State__.Inverted
            local ForceRaw__ = State__.NextRaw == true
            local Tick__ = engine.TickInterval()

            if Tick__ == nil or Tick__ <= 0 then
                Tick__ = math.max(FrameTime(), 0.001)
            end

            State__.RawMouseX = 0
            State__.RawMouseY = 0
            State__.NextRaw = false

            if GMM.Java.CanRotateCamera(LocalPlayer()) then
                local Sensitivity__, DefaultYaw__, DefaultPitch__ = GMM.Java.GetMouseSensitivity()
                local PitchScale__ = State__.PitchPerCount or (DefaultPitch__ * Sensitivity__)
                local YawScale__ = State__.YawPerCount or (DefaultYaw__ * Sensitivity__)
                local EngineYaw__ = Engine__.y or 0
                local EnginePitch__ = Engine__.p or 0
                local EngineYawDelta__ = ShortestDelta(EngineYaw__, State__.WrittenYaw)
                local EnginePitchDelta__ = EnginePitch__ - (State__.WrittenPitch or EnginePitch__)
                local NearPole__ = math.abs(EnginePitch__) >= 88

                if ForceRaw__ or math.abs(EngineYawDelta__) > 90 then
                    DeltaYaw__ = RawX__ * YawScale__
                else
                    DeltaYaw__ = EngineYawDelta__

                    if RawX__ ~= 0 and math.abs(DeltaYaw__) > 0.00001 then
                        State__.YawPerCount = DeltaYaw__ / RawX__
                    end
                end

                if ForceRaw__ or PrevInverted__ or NearPole__ or math.abs(EnginePitchDelta__) > 45 then
                    DeltaPitch__ = RawY__ * PitchScale__
                else
                    DeltaPitch__ = EnginePitchDelta__

                    if RawY__ ~= 0 and math.abs(DeltaPitch__) > 0.00001 then
                        State__.PitchPerCount = DeltaPitch__ / RawY__
                    end
                end

                if PrevInverted__ then
                    DeltaYaw__ = -DeltaYaw__
                end

                local ArrowStep__ = GMM.Java.CameraBaseRotateSpeed * (GMM.Java.GetCameraSpeedMultiplier() or 1) * Tick__

                if input.IsKeyDown(KEY_LEFT) then
                    State__.Yaw = State__.Yaw + ArrowStep__
                end

                if input.IsKeyDown(KEY_RIGHT) then
                    State__.Yaw = State__.Yaw - ArrowStep__
                end

                if input.IsKeyDown(KEY_UP) then
                    State__.Pitch = State__.Pitch - ArrowStep__
                end

                if input.IsKeyDown(KEY_DOWN) then
                    State__.Pitch = State__.Pitch + ArrowStep__
                end

                State__.Yaw = Wrap360(State__.Yaw + DeltaYaw__)
                State__.Pitch = Wrap360(State__.Pitch + DeltaPitch__)

                GMM.Java.CamComputeRender()

                if State__.Inverted ~= PrevInverted__ then
                    State__.NextRaw = true
                end

                State__.WrittenPitch = State__.RenderPitch
                State__.WrittenYaw = State__.RenderYaw
            end
        end

        Cmd__:SetViewAngles(Angle(
                State__.RenderPitch,
                State__.RenderYaw,
                0
        ))

        if input.IsKeyDown(KEY_UP) or input.IsKeyDown(KEY_DOWN) then
            Cmd__:SetForwardMove(0)
            Cmd__:SetSideMove(0)
        end

        State__.WrittenPitch = State__.RenderPitch
        State__.WrittenYaw = State__.RenderYaw
    end)

    function GMM.Java.CalcCameraView(_, Pos__, Angles__, Fov__)
        local State__ = GMM.Java.CamState

        State__.CalcViewCalls = State__.CalcViewCalls + 1
        State__.LastCalcView = RealTime()

        if not isvector(Pos__) then
            return
        end

        if GMM.Java.IsPlayerNormal() then
            if isangle(Angles__) and isnumber(Fov__) and math.abs(GMM.Java.ViewFOV - Fov__) > 0.35 then
                return {
                    origin = Pos__,
                    angles = Angles__,
                    fov = GMM.Java.ViewFOV
                }
            end

            return
        end

        if not State__.Init then
            return
        end

        return {
            origin = Pos__,
            angles = Angle(State__.RenderPitch, State__.RenderYaw, State__.Roll),
            fov = GMM.Java.ViewFOV,
            drawviewer = false
        }
    end

    hook.Add("CalcView", "gmm_java_camera_view", function(Ply__, Pos__, Angles__, Fov__)
        return GMM.Java.CalcCameraView(Ply__, Pos__, Angles__, Fov__)
    end)

    hook.Add("CalcViewModelView", "gmm_java_camera_viewmodel", function(Weapon__, ViewModel__, OldPos__, OldAng__, Pos__, Ang__)
        return GMM.Java.CalcViewModel(Weapon__, ViewModel__, OldPos__, OldAng__, Pos__, Ang__)
    end)

    hook.Add("PlayerBindPress", "gmm_java_camera_arrows", function(_, Bind__, Pressed__)
        if GMM.Java.IsPlayerNormal() then
            return
        end

        if Bind__ == "+left" or Bind__ == "+right" then
            return true
        end
    end)

    hook.Add("Think", "gmm_java_camera_think", function()
        if not GMM.Java.FovCaptured then
            GMM.Java.CapturePlayerFOV()
        end

        local State__ = GMM.Java.CamState
        local InCamera__ = not GMM.Java.IsPlayerNormal()
        local Target__ = GMM.Java.NormalFOV

        if InCamera__ then
            GMM.Java.UpdateCamera()
            Target__ = GMM.Java.CameraFOV
        end

        local Frame__ = math.Clamp(FrameTime(), 0, 0.1)
        local Fraction__ = 1 - math.exp(-GMM.Java.FOVLerpSpeed * Frame__)

        GMM.Java.ViewFOV = GMM.Java.ViewFOV + (Target__ - GMM.Java.ViewFOV) * Fraction__

        if InCamera__ then
            local HandsNow__ = RealTime()

            if HandsNow__ - (GMM.Java.HandsCheckTime or 0) > 0.25 then
                GMM.Java.HandsCheckTime = HandsNow__
                GMM.Java.SetHandsVisible(false)
            end

            if State__.Debug and RealTime() - State__.DebugTime > 2 then
                State__.DebugTime = RealTime()
                GMM.Java.CamDump("HEARTBEAT")
            end
        end
    end)

    hook.Add("HUDPaint", "gmm_java_camera_debug_hud", function()
        local State__ = GMM.Java.CamState

        if not State__.DebugHUD then
            return
        end

        local Eye__ = EyeAngles()
        local WeaponClass__, StoredVmFov__, _ = GetWeaponInfo()
        local ViewModelFov__ = GetConVar("viewmodel_fov")
        local Lines__ = {
            "GMM CAMERA DEBUG",
            string.format("MODE %s INVERTED %s INIT %s",
                    GMM.Java.IsPlayerNormal() and "NORMAL" or "CAMERA",
                    State__.Inverted and "YES" or "NO",
                    State__.Init and "YES" or "NO"),
            string.format("ENGINE P %.2f Y %.2f", Eye__.p, Eye__.y),
            string.format("RAW P %.2f Y %.2f", State__.Pitch, State__.Yaw),
            string.format("RENDER P %.2f Y %.2f R %.0f",
                    State__.RenderPitch,
                    State__.RenderYaw,
                    State__.Roll),
            string.format("FOV VIEW %.1f CAM %.1f NORMAL %.1f",
                    GMM.Java.ViewFOV,
                    GMM.Java.CameraFOV,
                    GMM.Java.NormalFOV),
            string.format("VIEWMODEL FOV %s WEAPON %s STORED %s",
                    tostring(ViewModelFov__ ~= nil and ViewModelFov__:GetFloat() or -1),
                    string.upper(WeaponClass__),
                    string.upper(StoredVmFov__)),
            string.format("CALCVIEW %d CALCVM %d CREATEMOVE %d",
                    State__.CalcViewCalls,
                    State__.CalcViewModelCalls,
                    State__.CreateMoveCalls)
        }

        surface.SetDrawColor(0, 0, 0, 200)
        surface.DrawRect(18, 18, 470, 18 + #Lines__ * 18)

        for Index__, Line__ in ipairs(Lines__) do
            draw.SimpleText(
                    Line__,
                    Index__ == 1 and "DermaDefaultBold" or "DermaDefault",
                    28,
                    24 + (Index__ - 1) * 18,
                    Index__ == 1 and Color(120, 220, 255) or Color(235, 235, 235)
            )
        end
    end)
end