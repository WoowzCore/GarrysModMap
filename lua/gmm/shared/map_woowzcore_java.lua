--[[ ======================================================================
    GMM: WOOWZCORE JAVA MAP SUBSYSTEM
    STRICT PURE LUA 5.1. SHARED FILE.

    OPEN API
    GMM.Java.IsPlayerNormal(Ply)
        RETURNS THE SUBJECT MODE FOR Ply OR THE LOCAL SUBJECT.
    GMM.Java.SetPlayerNormal(Value, Ply)
        SERVER SETTER. CLIENT CALLS SEND A REQUEST TO THE SERVER.
    GMM.Java.TogglePlayerNormal(Ply)
        TOGGLES THE MODE AND RETURNS THE NEW VALUE.
    GMM.Java.ApplyPlayerNormal(Ply)
        SERVER. APPLIES PLAYER MODE OR THE FREE CAMERA.
    GMM.Java.SendNormalState(Ply)
        SERVER. SENDS THE MODE TO ONE PLAYER.
    GMM.Java.GiveEmptyHands(Ply, Select)
        SERVER. GIVES THE DEFAULT EMPTY HANDS WHEN MISSING.
    GMM.Java.EnsureEmptyHands()
        SERVER. RESTORES EMPTY HANDS FOR EVERY LIVING PLAYER.
    GMM.Java.ForgetNpcEnemy(Ply)
        SERVER. CLEARS THE NPC ENEMY MEMORY POINTED AT Ply.
    GMM.Java.CapturePlayerFOV()
        CLIENT. COPIES THE PLAYER FOV INTO NormalFOV,
        CameraDefaultFOV AND ViewModelReferenceFOV ONCE AT START.
    GMM.Java.GetMouseSensitivity()
        CLIENT. RETURNS sensitivity, m_yaw AND m_pitch.
    GMM.Java.GetCameraSpeedMultiplier()
        CLIENT. ARROWS AND FOV: SHIFT 4, SHIFT+CAPSLOCK 0.25, CAPSLOCK 0.05, ELSE 1.
    GMM.Java.CameraBaseSpeed
        SHARED. CAMERA FLIGHT SPEED IN SOURCE UNITS PER SECOND.
    GMM.Java.CameraBoostSpeed
        SHARED. SHIFT+CTRL FLIGHT SPEED IN UNITS PER SECOND, CAMERA MODE ONLY.
    GMM.Java.CameraHomeYaw
        SHARED. SOURCE HEADING FOR THE JAVA CAMERA LOOKING ALONG +Z.
    GMM.Java.MoveFOV(Delta, Multiply)
        CLIENT. CHANGES THE FOV WITH THE 1..179 CLAMP.
    GMM.Java.CanRotateCamera(Ply)
        CLIENT. FALSE IN THE BRUSH WINDOW OR WHILE HOLDING E WITH THE PHYSGUN.
    GMM.Java.IsWeaponHeld()
        CLIENT. TRUE WHEN A REAL WEAPON IS ACTIVE.
    GMM.Java.ClearCameraRecoil(Ply)
        CLEARS VIEW PUNCH EVERY TICK IN CAMERA MODE, SO WEAPONS DO NOT
        KICK THE VIEW.
    GMM.Java.SetHandsVisible(Visible)
        CLIENT. HIDES OR SHOWS THE PLAYER HANDS ENTITY.
    GMM.Java.EnsureHandsWrapper()
        CLIENT. WRAPS GAMEMODE.PreDrawPlayerHands DIRECTLY.
    GMM.Java.EnsureViewModelWrapper()
        CLIENT. WRAPS GAMEMODE.PreDrawViewModel DIRECTLY, SO THE VIEW
        MODEL FREEZE RUNS AFTER EVERY SWEP HOOK AND CANNOT BE UNDONE.
    GMM.Java.SuppressPickupNotices()
        CLIENT. SUPPRESSES WEAPON AND AMMO PICKUP TEXTS.
    GMM.Java.SyncViewModelFOV()
        CLIENT. KEEPS THE VIEW MODEL APPARENT SIZE CONSTANT.
        DRIVES viewmodel_fov INVERSELY TO THE WORLD FOV SO THE MODEL
        ALWAYS LOOKS AS IT DOES AT ViewModelReferenceFOV.
    GMM.Java.CalcViewModel(Weapon, ViewModel, OldPos, OldAng, Pos, Ang)
        CLIENT. CalcViewModelView PASS. ANCHORS THE VIEW MODEL TO THE
        CLIENT CAMERA IN CAMERA MODE AND KEEPS ITS ROLL, SO IT FOLLOWS
        THE INVERTED WORLD EXACTLY AS THE CAMERA DOES.
    GMM.Java.CamState
        CLIENT. Init, Yaw, Pitch, RenderPitch, RenderYaw, Roll,
        Inverted, WrittenYaw, WrittenPitch, PitchPerCount,
        YawPerCount, NextRaw, RawMouseX, RawMouseY.
    GMM.Java.CamReset()
        RESETS CAMERA ANGLES, ARROWS AND THE UPSIDE DOWN STATE.
    GMM.Java.CamComputeRender()
        CONVERTS THE UNWRAPPED PITCH AND YAW INTO RENDER PITCH, YAW
        AND ROLL. ROLL IS 180 WHEN LOOKING PAST THE VERTICAL POLE.
    GMM.Java.ClientResetView()
        CLIENT. RESETS VIEW STATE, FOV AND HOME EDGE DETECTION.
    GMM.Java.ResetCamera()
        CLIENT. HOME. TELEPORTS TO ZERO AND RESETS THE VIEW.
    GMM.Java.RequestReset()
        CLIENT. ASKS THE SERVER TO MOVE THE BODY TO ZERO.
    GMM.Java.UpdateCamera()
        CLIENT. Think PASS. HANDLES WHEEL AND KEY FOV CHANGES.
    GMM.Java.ApplyViewClip(View)
        CLIENT. SETS THE CLIP PLANES OF THE CURRENT MAP VIEW.
    GMM.Java.CalcCameraView(Ply, Pos, Angles, Fov)
        CLIENT. CalcView PASS. ADDS THE UPSIDE DOWN ROLL AND THE
        SMOOTH ViewFOV.
    GMM.Hud.WoowzCoreJava()
        CLIENT. DRAWS THE WOOWZCORE JAVA WINDOW HUD: THE WINDOWGUI
        FRAME, BITMAP TITLE, FPS, DECORATIVE WINDOW BUTTONS, REAL TIME
        CLOCK, THE COMPASS AND CONTROLS FOR THE ACTIVE !NULL BRUSH.
        DRAWN ONLY WHEN THE JAVA HUD IS THE ACTIVE HUD (CONVAR hud OR MAP DEFAULT).
    GMM.Java.CubeSize
        SHARED. ONE JAVA UNIT IS ONE NATIVE WOOWZCORE CUBE, 64 SOURCE UNITS.
    GMM.Java.GetWorldPos(Ent)
        SHARED. ABSOLUTE SOURCE POSITION OF A PLAYER OR WORLD OBJECT ACROSS
        ORIGIN SHIFTS. THE ENGINE HANDLES ONLY THE LOCAL PHYSICS SPACE.
    GMM.Java.SphereRadius
        SHARED. CAMERA-CENTERED SKY RADIUS, LARGER THAN FIRSTSCENE.
    GMM.Hud.WoowzCoreJava_ShouldDraw(Name)
        RETURNS FALSE FOR SUPPRESSED DEFAULT HUD ELEMENTS.
    GMM.Hud.WoowzCoreJava_DrawDeathNotice()
        SUPPRESSES DEATH NOTICES.
    GMM.Hud.WoowzCoreJava_HUDDrawTargetID()
        SUPPRESSES TARGET ID.
    GMM.Java.GetSkyboxMaterial()
        RETURNS THE IMPORTED PNG MATERIAL OR NIL.
    GMM.Java.DrawSkyboxScreen()
        SCREEN SPACE PASS, EXACT FULLSCREEN STRETCH.
    GMM.Java.GetSphereMaterial()
        IMPORTS sky2.png AND BUILDS THE gmm_java_sky2 MODEL MATERIAL.
    GMM.Java.ApplySphereMaterial(Sphere)
        APPLIES gmm_java_sky2 TO THE SPHERE SUB MATERIAL INDEX 0.
    GMM.Java.EnsureSphere()
        CREATES THE ClientsideModel WITH RETRIES WHILE CONTENT LOADS.
    GMM.Java.MeasureSphere(Sphere)
        MEASURES THE MODEL BOUNDS AND APPLIES THE AUTO SCALE.
    GMM.Java.StartSphereRetry()
        STARTS OR RESTARTS THE CONTENT RETRY TIMER.
    GMM.Java.GetSphereEntity()
        RETURNS THE CACHED ClientsideModel OR NIL.
    GMM.Java.DrawSkyboxSphere()
        3D PASS. DRAWS THE SPHERE CENTERED ON THE CAMERA.
    GMM.Java.ResetSkybox()
        CLEARS THE CACHED PNG MATERIAL AND THE SKY SPHERE CACHE.
    GMM.Java.Models
        ENUM OF PORTED SCENE MODELS AND NATIVE BRUSH PROPS FOR GMM.Java.SpawnObject.
    GMM.Java.ModelTransforms
        MODEL PATHS, IMPORT SCALES, LOCAL AXES AND ORIGIN OFFSETS.
        OPTIONAL Skin AND Material FIELDS SET THE DEFAULTS FOR EACH MODEL.
    GMM.Java.MaxModelScale
        SERVER. OPTIONAL MAXIMUM GMOD MODEL SCALE APPLIED BY
        GMM.Java.SpawnObject, DEFAULT NIL (NO CLAMP) SO JAVA SIZES MATCH
        EXACTLY. SET A NUMBER TO LIMIT EXTREME MODEL SCALES.
    GMM.Java.SpawnObject(Model, Pos, Size, Rotation, Skin, Material)
        SERVER. SPAWNS A FROZEN PROP OR STATIC MAP GEOMETRY AT JAVA Pos WITH
        SCALAR OR PER-AXIS Size AND OPTIONAL JAVA XYZ ROTATION IN DEGREES.
        SIDES OVER 512 SOURCE UNITS USE CELL-LOCAL STATIC COLLISION,
        EXCEPT FOR CARS AND TEAPOTS WHICH STAY PHYSICS PROPS.
        MAPS JAVA (X, Y, Z) TO SOURCE (-X, -Z, Y) IN NATIVE CUBE UNITS.
        CORRECTS THE IMPORT SCALE, HANDEDNESS AND ORIGIN OFFSET.
        OPTIONAL Skin IS ZERO-BASED. Material IS A MODEL MATERIAL PATH
        OR A TABLE OF PATHS BY SLOT (0..31). IT CAN REPLACE Skin IN ARG 5.
    GMM.Java.HasScene()
        SERVER. TRUE WHEN ANY SCENE OBJECT EXISTS.
    GMM.Java.ClearScene()
        SERVER. REMOVES ALL SCENE OBJECTS AND THEIR COLLISION SURFACES.
    GMM.Java.SendScene(Ply)
        SERVER. SENDS EXACT SCENE TRANSFORMS TO ONE PLAYER OR TO ALL
        PLAYERS WHEN Ply IS NIL.
    GMM.Java.CreateScene()
        SERVER. REMOVES PREVIOUS OBJECTS AND BUILDS THE FIRST SCENE.
        CLIENT. TWO-SIDED PROPS WITH FIRSTSCENE AMBIENT AND ROTATING SUNLIGHT.

    CAMERA
        MOUSE ROTATION IS TAKEN FROM THE ENGINE Cmd VIEW ANGLES, SO
        SENSITIVITY, ACCELERATION AND RAW INPUT ARE EXACTLY THE PLAYER
        ONES. ARROWS ARE APPLIED IN THE SAME CreateMove TICK WITH
        engine.TickInterval, SO THEY NEVER LAG BEHIND.
        PITCH IS A CONTINUOUS CYCLE 0..360 AND NEVER CLAMPED:
        0..90 IS UPRIGHT, 90..270 IS UPSIDE DOWN WITH ROLL 180 AND
        REFLECTED PITCH, 270..360 IS UPRIGHT AGAIN. THE SEAM IS
        HANDLED BY KEEPING THE ACCUMULATED ANGLE AND SWITCHING TO RAW
        MOUSE COUNTS FOR ONE TICK AFTER EVERY FLIP.
        WASD FLY. SPACE UP. CTRL DOWN. SHIFT 4X. SHIFT+CTRL 50X WITHOUT DESCENT.
        ARROWS AND FOV: SHIFT 4X. SHIFT+CAPSLOCK 0.25X. CAPSLOCK 0.05X.
        EQUAL DECREASES FOV. MINUS INCREASES FOV AT 45 DEGREES PER
        SECOND, SCALED BY THE SPEED MULTIPLIER. THE WHEEL ZOOMS WITH
        POWER = |STEPS|^2 / 20 AND ONLY WHEN NO REAL WEAPON IS HELD.
        HOME WORKS ONLY IN CAMERA MODE AND RESETS POSITION AND VIEW.
        !NULL: SECONDARY OPENS THE 3D CATALOG AND WORLD SETTINGS.
        DRAG TO ORBIT, WHEEL TO ZOOM. CLEAN OWN SPAWNS OR EMPTY THE WORLD.
        PRIMARY PLACES ONE OBJECT AT THE CAMERA, THEN REPEATS AFTER A HALF-SECOND HOLD.

    VIEW MODEL
        PLAYER FOV IS NEVER TOUCHED. viewmodel_fov IS INVERTED AGAINST
        THE WORLD FOV:
        viewmodel_fov = base - ViewModelCompensation * (world - ref)
        WITH ViewModelCompensation 0.994 THE VIEW MODEL KEEPS THE SAME
        APPARENT SIZE IT HAS AT ViewModelReferenceFOV. THE REFERENCE IS
        THE PLAYER FOV CAPTURED AT MAP START, SO NORMAL MODE NEVER
        CHANGES viewmodel_fov. THE ORIGINAL VALUE IS RESTORED ON
        SHUTDOWN. THE ACTIVE WEAPON IS NEVER STRIPPED, SO THE VIEW
        MODEL STAYS IN HANDS IN BOTH MODES.
        CalcViewModelView RETURNS THE CAMERA POSITION AND ANGLES WITH
        ROLL, SO THE VIEW MODEL IS ANCHORED TO THE CAMERA AND FOLLOWS
        THE INVERTED WORLD.

    MODES
        NORMAL: VISIBLE SUBJECT IN NOCLIP. WEAPONS AND TOOLS WORK.
        CAMERA: THE SAME BODY IN NOCLIP WITH A HIDDEN MODEL. THE BODY
        FOLLOWS THE VIEW, SO TOOLS SPAWN AT THE CAMERA. NPCS FORGET
        THE SUBJECT AND IT HAS NO COLLISION WITH OTHER ENTITIES.
        THE ACTIVE WEAPON IS KEPT AND ITS CLIPS AND RESERVE AMMO ARE
        REFILLED EVERY TICK, SO RELOADING IS NEVER REQUIRED. FIRE AND
        SECONDARY DELAYS ARE CLAMPED TO CameraFireDelay ON BOTH REALMS.
        VIEW PUNCH IS CLEARED EVERY TICK, SO GUNS DO NOT KICK THE VIEW.
        THE VIEW MODEL IS HELD ON ITS IDLE POSE, SO FIRE AND RELOAD
        ANIMATIONS NEVER PLAY. THE FREEZE RUNS THROUGH THE GAMEMODE
        PreDrawViewModel CHAIN AFTER ANY SWEP HOOK, SO SWEP CODE CANNOT
        OVERRIDE IT.
        A PROP SPAWNED FURTHER THAN 512 UNITS FROM THE CAMERA IS MOVED
        CLOSE IN FRONT OF IT INSTEAD OF THE FAR TRACE ENDPOINT.
        MODE SWITCH NEVER RESPAWNS THE BODY. CameraFOV IS PRESERVED
        ACROSS SWITCHES AND IS LERPED THROUGH ViewFOV.
        A SPAWN OR RESPAWN RESETS THE VIEW AND RESTORES THE FOV.

    COMMAND
        gmm_woowzcore_changeplayerstate
        NO ARGUMENT TOGGLES THE MODE.
        normal OR 1 SWITCHES TO THE VISIBLE SUBJECT.
        camera OR 0 SWITCHES TO THE FREE FLYING CAMERA.
        CLIENT THINK POLLS THE PHYSICAL t KEY WITH EDGE DETECTION,
        SO THE MODE SWITCH NEVER TOUCHES THE PLAYER CONFIG. THE DEFAULT
        impulse 201 SPRAY IS BLOCKED ON t.

    NETWORK
        gmm_wcj_normal: BOOL SUBJECT MODE SENT TO ONE PLAYER.
        gmm_wcj_normal_request: BOOL REQUEST SENT TO THE SERVER.
        gmm_wcj_reset: RESET REQUEST SENT TO THE SERVER.
        gmm_wcj_brush: CAMERA BRUSH SELECTION FOR !NULL.
        gmm_wcj_cleanup: PERSONAL CLEANUP OR HOST/ADMIN WORLD WIPE.
        gmm_wcj_scene: BATCHED OBJECT SCALES AND FULL-PRECISION TRANSFORMS.
        gmm_wcj_scene_request: REQUEST THE CURRENT SCENE AFTER JOINING.
        gmm_wcj_cell: NW2 LOCAL ORIGIN IN WHOLE CELLS, NOT SOURCE UNITS.
====================================================================== ]]

GMM     = GMM or {}
GMM.Hud = GMM.Hud or {}

local HudPath__ = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/java/"
local JavaHud__ = {}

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

if CLIENT then
    local WoowzUnknownGlyph = { 0, 0, 1 }

    local WoowzGlyphs = {
        [" "]        = { -1, -1, 0.6 },
        ["!"]        = { 12, 1, 0.2 },
        ["\""]       = { 3, 1, 0.3 },
        ["#"]        = { 7, 2, 0.7 },
        ["$"]        = { 6, 2, 0.6 },
        ["%"]        = { 16, 0, 1 },
        ["&"]        = { 5, 2, 0.6 },
        ["'"]        = { 2, 1, 0.2 },
        ["("]        = { 14, 1, 0.3 },
        [")"]        = { 15, 1, 0.3 },
        ["*"]        = { 11, 0, 0.5 },
        ["+"]        = { 13, 0, 1 },
        [","]        = { 1, 1, 0.2 },
        ["-"]        = { 12, 0, 1 },
        ["."]        = { 0, 1, 0.2 },
        ["/"]        = { 10, 1, 0.6 },
        ["0"]        = { 1, 0, 0.6 },
        ["1"]        = { 2, 0, 0.6 },
        ["2"]        = { 3, 0, 0.6 },
        ["3"]        = { 4, 0, 0.6 },
        ["4"]        = { 5, 0, 0.6 },
        ["5"]        = { 6, 0, 0.6 },
        ["6"]        = { 7, 0, 0.6 },
        ["7"]        = { 8, 0, 0.6 },
        ["8"]        = { 9, 0, 0.6 },
        ["9"]        = { 10, 0, 0.6 },
        [":"]        = { 1, 2, 0.2 },
        [";"]        = { 2, 2, 0.2 },
        ["<"]        = { 6, 1, 1 },
        ["="]        = { 14, 0, 1 },
        [">"]        = { 7, 1, 1 },
        ["?"]        = { 13, 1, 0.3 },
        ["@"]        = { 3, 2, 1 },
        ["A"]        = { 0, 3, 0.6 },
        ["B"]        = { 1, 3, 0.6 },
        ["C"]        = { 2, 3, 0.6 },
        ["D"]        = { 3, 3, 0.6 },
        ["E"]        = { 4, 3, 0.6 },
        ["F"]        = { 5, 3, 0.6 },
        ["G"]        = { 6, 3, 0.6 },
        ["H"]        = { 7, 3, 0.6 },
        ["I"]        = { 8, 3, 0.3 },
        ["J"]        = { 9, 3, 0.6 },
        ["K"]        = { 10, 3, 0.6 },
        ["L"]        = { 11, 3, 0.6 },
        ["M"]        = { 12, 3, 0.6 },
        ["N"]        = { 13, 3, 0.6 },
        ["O"]        = { 14, 3, 0.6 },
        ["P"]        = { 15, 3, 0.6 },
        ["Q"]        = { 16, 3, 0.6 },
        ["R"]        = { 17, 3, 0.6 },
        ["S"]        = { 18, 3, 0.6 },
        ["T"]        = { 19, 3, 0.8 },
        ["U"]        = { 20, 3, 0.8 },
        ["V"]        = { 21, 3, 0.8 },
        ["W"]        = { 22, 3, 0.6 },
        ["X"]        = { 23, 3, 0.6 },
        ["Y"]        = { 24, 3, 0.6 },
        ["Z"]        = { 25, 3, 0.6 },
        ["["]        = { 16, 1, 0.3 },
        ["\\"]       = { 11, 1, 0.6 },
        ["]"]        = { 17, 1, 0.3 },
        ["^"]        = { 5, 1, 0.6 },
        ["_"]        = { 8, 1, 1 },
        ["`"]        = { 4, 1, 0.2 },
        ["a"]        = { 0, 4, 0.6 },
        ["b"]        = { 1, 4, 0.6 },
        ["c"]        = { 2, 4, 0.6 },
        ["d"]        = { 3, 4, 0.6 },
        ["e"]        = { 4, 4, 0.6 },
        ["f"]        = { 5, 4, 0.5 },
        ["g"]        = { 6, 4, 0.5 },
        ["h"]        = { 7, 4, 0.6 },
        ["i"]        = { 8, 4, 0.3 },
        ["j"]        = { 9, 4, 0.3 },
        ["k"]        = { 10, 4, 0.6 },
        ["l"]        = { 11, 4, 0.3 },
        ["m"]        = { 12, 4, 0.7 },
        ["n"]        = { 13, 4, 0.6 },
        ["o"]        = { 14, 4, 0.6 },
        ["p"]        = { 15, 4, 0.6 },
        ["q"]        = { 16, 4, 0.6 },
        ["r"]        = { 17, 4, 0.6 },
        ["s"]        = { 18, 4, 0.5 },
        ["t"]        = { 19, 4, 0.5 },
        ["u"]        = { 20, 4, 0.5 },
        ["v"]        = { 21, 4, 0.5 },
        ["w"]        = { 22, 4, 0.6 },
        ["x"]        = { 23, 4, 0.5 },
        ["y"]        = { 24, 4, 0.5 },
        ["z"]        = { 25, 4, 0.5 },
        ["{"]        = { 18, 1, 0.3 },
        ["|"]        = { 9, 1, 0.1 },
        ["}"]        = { 19, 1, 0.3 },
        ["~"]        = { 0, 2, 1 },
        ["§"]        = { 10, 5, 0.6 },
        ["©"]        = { 0, 5, 0.7 },
        ["«"]        = { 20, 1, 0.6 },
        ["¬"]        = { 8, 2, 1 },
        ["®"]        = { 7, 5, 0.7 },
        ["±"]        = { 17, 0, 1 },
        ["»"]        = { 21, 1, 0.6 },
        ["¼"]        = { 18, 0, 0.3 },
        ["½"]        = { 19, 0, 0.3 },
        ["¾"]        = { 20, 0, 0.3 },
        ["Ё"]        = { 5, 5, 0.6 },
        ["А"]        = { 0, 3, 0.6 },
        ["Б"]        = { 1, 5, 0.6 },
        ["В"]        = { 2, 5, 0.6 },
        ["Г"]        = { 3, 5, 0.6 },
        ["Д"]        = { 4, 5, 0.6 },
        ["Е"]        = { 4, 3, 0.6 },
        ["Ж"]        = { 6, 5, 0.8 },
        ["З"]        = { 4, 0, 0.6 },
        ["И"]        = { 8, 5, 0.6 },
        ["Й"]        = { 9, 5, 0.6 },
        ["К"]        = { 10, 3, 0.6 },
        ["Л"]        = { 11, 5, 0.6 },
        ["М"]        = { 12, 3, 0.6 },
        ["Н"]        = { 7, 3, 0.6 },
        ["О"]        = { 14, 3, 0.6 },
        ["П"]        = { 14, 5, 0.6 },
        ["Р"]        = { 15, 3, 0.6 },
        ["С"]        = { 2, 3, 0.6 },
        ["Т"]        = { 19, 3, 0.8 },
        ["У"]        = { 15, 5, 0.8 },
        ["Ф"]        = { 16, 5, 0.8 },
        ["Х"]        = { 23, 3, 0.6 },
        ["Ц"]        = { 17, 5, 0.6 },
        ["Ч"]        = { 18, 5, 0.6 },
        ["Ш"]        = { 19, 5, 0.6 },
        ["Щ"]        = { 20, 5, 0.6 },
        ["Ъ"]        = { 21, 5, 0.6 },
        ["Ы"]        = { 22, 5, 0.6 },
        ["Ь"]        = { 23, 5, 0.6 },
        ["Э"]        = { 24, 5, 0.6 },
        ["Ю"]        = { 25, 5, 0.6 },
        ["Я"]        = { 26, 5, 0.6 },
        ["а"]        = { 0, 6, 0.6 },
        ["б"]        = { 1, 6, 0.6 },
        ["в"]        = { 2, 6, 0.6 },
        ["г"]        = { 3, 6, 0.6 },
        ["д"]        = { 4, 6, 0.6 },
        ["е"]        = { 4, 4, 0.6 },
        ["ж"]        = { 6, 6, 0.6 },
        ["з"]        = { 7, 6, 0.6 },
        ["и"]        = { 8, 6, 0.6 },
        ["й"]        = { 9, 6, 0.6 },
        ["к"]        = { 10, 6, 0.6 },
        ["л"]        = { 11, 6, 0.6 },
        ["м"]        = { 12, 6, 0.6 },
        ["н"]        = { 13, 6, 0.6 },
        ["о"]        = { 14, 4, 0.6 },
        ["п"]        = { 14, 6, 0.6 },
        ["р"]        = { 15, 4, 0.6 },
        ["с"]        = { 2, 4, 0.6 },
        ["т"]        = { 15, 6, 0.6 },
        ["у"]        = { 24, 4, 0.6 },
        ["ф"]        = { 16, 6, 0.6 },
        ["х"]        = { 23, 4, 0.6 },
        ["ц"]        = { 17, 6, 0.6 },
        ["ч"]        = { 18, 6, 0.6 },
        ["ш"]        = { 19, 6, 0.6 },
        ["щ"]        = { 20, 6, 0.6 },
        ["ъ"]        = { 21, 6, 0.6 },
        ["ы"]        = { 22, 6, 0.6 },
        ["ь"]        = { 23, 6, 0.6 },
        ["э"]        = { 24, 6, 0.6 },
        ["ю"]        = { 25, 6, 0.6 },
        ["я"]        = { 26, 6, 0.6 },
        ["ё"]        = { 5, 6, 0.6 },
        ["№"]        = { 4, 2, 1 },
        ["≈"]        = { 15, 0, 1 }
    }

    local HudMaterials__ = {}
    local HudMaterialRetryAt__ = 0

    local function GetHudMaterial__(Name__)
        local Path__ = HudPath__ .. Name__
        local Mat__ = HudMaterials__[Path__]
        local Now__ = RealTime()

        if Mat__ ~= nil and not Mat__:IsError() then
            return Mat__
        end

        if Mat__ ~= nil and Mat__:IsError() and Now__ < HudMaterialRetryAt__ then
            return nil
        end

        local Import__ = Material(Path__, "noclamp point")

        if Import__ == nil or Import__:IsError() then
            HudMaterialRetryAt__ = Now__ + 1
            HudMaterials__[Path__] = Import__
            return nil
        end

        local Texture__ = Import__:GetTexture("$basetexture")

        if Texture__ == nil then
            HudMaterialRetryAt__ = Now__ + 1
            return nil
        end

        Mat__ = CreateMaterial("gmm_java_hud_" .. string.gsub(Name__, "[^%w]", "_"), "UnlitGeneric", {
            ["$basetexture"]         = Texture__:GetName(),
            ["$vertexcolor"]         = 1,
            ["$vertexalpha"]         = 1,
            ["$translucent"]         = 1,
            ["$nolod"]               = 1,
            ["$nomip"]               = 1,
            ["$pointsamplemagfilter"] = 1
        })

        if Mat__ == nil or Mat__:IsError() then
            HudMaterialRetryAt__ = Now__ + 1
            HudMaterials__[Path__] = Mat__
            return nil
        end

        HudMaterials__[Path__] = Mat__

        return Mat__
    end

    local function NextUtf8Char__(Text__, Index__)
        local Byte__ = string.byte(Text__, Index__)

        if Byte__ == nil then
            return nil, Index__
        end

        local Length__ = 1

        if Byte__ >= 240 then
            Length__ = 4
        elseif Byte__ >= 224 then
            Length__ = 3
        elseif Byte__ >= 192 then
            Length__ = 2
        end

        return string.sub(Text__, Index__, Index__ + Length__ - 1), Index__ + Length__
    end

    local function MeasureText__(Text__, Size__)
        local MaxWidth__ = 0
        local LineWidth__ = 0
        local Lines__ = 1
        local Index__ = 1

        while true do
            local Char__, Next__ = NextUtf8Char__(Text__, Index__)

            if Char__ == nil then
                break
            end

            Index__ = Next__

            if Char__ == "\n" then
                if LineWidth__ > MaxWidth__ then
                    MaxWidth__ = LineWidth__
                end

                LineWidth__ = 0
                Lines__ = Lines__ + 1
            else
                local Glyph__ = WoowzGlyphs[Char__] or WoowzUnknownGlyph

                LineWidth__ = LineWidth__ + Glyph__[3] * Size__
            end
        end

        if LineWidth__ > MaxWidth__ then
            MaxWidth__ = LineWidth__
        end

        return MaxWidth__, Lines__ * Size__ * 2
    end

    local function DrawBitmapText__(Text__, X__, Y__, Size__, Color__, AlignX__, AlignY__)
        if not isstring(Text__) or Text__ == "" or not isnumber(Size__) or Size__ <= 0 then
            return 0, 0
        end

        local Mat__ = GetHudMaterial__("font.png")

        if Mat__ == nil then
            return 0, 0
        end

        local Width__, Height__ = MeasureText__(Text__, Size__)
        local DrawX__ = X__
        local DrawY__ = Y__

        if AlignX__ == TEXT_ALIGN_CENTER then
            DrawX__ = DrawX__ - Width__ * 0.5
        elseif AlignX__ == TEXT_ALIGN_RIGHT then
            DrawX__ = DrawX__ - Width__
        end

        if AlignY__ == TEXT_ALIGN_CENTER then
            DrawY__ = DrawY__ - (Height__ - Size__) * 0.5
        elseif AlignY__ == TEXT_ALIGN_BOTTOM then
            DrawY__ = DrawY__ - (Height__ - Size__)
        end

        surface.SetMaterial(Mat__)
        surface.SetDrawColor(Color__.r or 255, Color__.g or 255, Color__.b or 255, Color__.a or 255)

        local CursorX__ = DrawX__
        local CursorY__ = DrawY__
        local Index__ = 1

        while true do
            local Char__, Next__ = NextUtf8Char__(Text__, Index__)

            if Char__ == nil then
                break
            end

            Index__ = Next__

            if Char__ == "\n" then
                CursorX__ = DrawX__
                CursorY__ = CursorY__ + Size__ * 2
            else
                local Glyph__ = WoowzGlyphs[Char__] or WoowzUnknownGlyph
                local Column__ = Glyph__[1]
                local Row__ = Glyph__[2]

                if Column__ >= 0 and Row__ >= 0 then
                    surface.DrawTexturedRectUV(
                            CursorX__,
                            CursorY__,
                            Size__,
                            Size__,
                            Column__ / 32,
                            Row__ / 8,
                            (Column__ + 1) / 32,
                            (Row__ + 1) / 8
                    )
                end

                CursorX__ = CursorX__ + Glyph__[3] * Size__
            end
        end

        return Width__, Height__
    end

    local function DrawWindowSlice__(Mat__, X__, Y__, Width__, Height__, SX__, SY__, SW__, SH__)
        if Width__ <= 0 or Height__ <= 0 then
            return
        end

        surface.SetMaterial(Mat__)
        surface.SetDrawColor(255, 255, 255, 255)
        surface.DrawTexturedRectUV(
                X__,
                Y__,
                Width__,
                Height__,
                SX__ / 800,
                SY__ / 600,
                (SX__ + SW__) / 800,
                (SY__ + SH__) / 600
        )
    end

    function JavaHud__.Window(ScreenW__, ScreenH__)
        local Mat__ = GetHudMaterial__("windowgui.png")
        if not Mat__ then return end

        local Scale__ = ScreenH__ / 600
        local Left__ = 80 * Scale__
        local Right__ = 80 * Scale__
        local Top__ = 128 * Scale__
        local Bottom__ = 88 * Scale__
        local TopRight__ = 210 * Scale__
        local TopEnd__ = 80 * Scale__
        local MiddleW__ = ScreenW__ - Left__ - TopEnd__ - TopRight__
        local BorderH__ = ScreenH__ - Top__ - Bottom__

        DrawWindowSlice__(Mat__, 0, 0, Left__, Top__, 0, 0, 80, 128)

        if MiddleW__ > 0 then
            DrawWindowSlice__(Mat__, Left__, 0, MiddleW__, Top__, 80, 0, 430, 128)
        end

        DrawWindowSlice__(Mat__, ScreenW__ - TopRight__ - TopEnd__, 0, TopEnd__, Top__, 510, 0, 80, 128)
        DrawWindowSlice__(Mat__, ScreenW__ - TopRight__, 0, TopRight__, Top__, 590, 0, 210, 128)

        if BorderH__ > 0 then
            DrawWindowSlice__(Mat__, 0, Top__, Left__, BorderH__, 0, 128, 80, 384)
            DrawWindowSlice__(Mat__, ScreenW__ - Right__, Top__, Right__, BorderH__, 720, 128, 80, 384)
        end

        local BottomY__ = ScreenH__ - Bottom__
        local BottomMiddleW__ = ScreenW__ - Left__ - Right__

        DrawWindowSlice__(Mat__, 0, BottomY__, Left__, Bottom__, 0, 512, 80, 88)

        if BottomMiddleW__ > 0 then
            DrawWindowSlice__(Mat__, Left__, BottomY__, BottomMiddleW__, Bottom__, 80, 512, 640, 88)
        end

        DrawWindowSlice__(Mat__, ScreenW__ - Right__, BottomY__, Right__, Bottom__, 720, 512, 80, 88)
    end

    local function DrawHudButton__(Mat__, Index__, CenterX__, CenterY__, Width__, Height__)
        if Mat__ == nil or Width__ <= 0 or Height__ <= 0 then
            return
        end

        surface.SetMaterial(Mat__)
        surface.SetDrawColor(255, 255, 255, 255)
        surface.DrawTexturedRectUV(
                CenterX__ - Width__ * 0.5,
                CenterY__ - Height__ * 0.5,
                Width__,
                Height__,
                Index__ / 3,
                0,
                (Index__ + 1) / 3,
                0.5
        )
    end

    function JavaHud__.CloseButton(W__, H__)
        local Mat__ = GetHudMaterial__("buttons.png")
        if not Mat__ then return false end

        DrawHudButton__(Mat__, 2, W__ / 2, H__ / 2, W__, H__)
        return true
    end

    function JavaHud__.Label(Text__, X__, Y__, Size__, Color__, Align__)
        Align__ = Align__ or TEXT_ALIGN_CENTER

        if DrawBitmapText__(Text__, X__, Y__, Size__, Color__, Align__, TEXT_ALIGN_CENTER) == 0 then
            draw.SimpleText(Text__, "DermaDefaultBold", X__, Y__, Color__, Align__, TEXT_ALIGN_CENTER)
        end
    end

    local function DrawClockHand__(CenterX__, CenterY__, Length__, Width__, Rotation__, Color__)
        if Length__ <= 0 or Width__ <= 0 then
            return
        end

        Length__ = math.max(Length__, 2)
        Width__  = math.max(Width__, 1)

        local Radians__ = math.rad(Rotation__)
        local DirX__   = math.sin(Radians__)
        local DirY__   = -math.cos(Radians__)
        local SideX__  = math.cos(Radians__)
        local SideY__  = math.sin(Radians__)
        local Half__   = Width__ * 0.5
        local TipX__   = CenterX__ + DirX__ * Length__
        local TipY__   = CenterY__ + DirY__ * Length__

        surface.SetDrawColor(Color__.r, Color__.g, Color__.b, Color__.a)
        draw.NoTexture()

        surface.DrawPoly({
            { x = CenterX__ - SideX__ * Half__, y = CenterY__ - SideY__ * Half__ },
            { x = TipX__ - SideX__ * Half__,    y = TipY__ - SideY__ * Half__ },
            { x = TipX__ + SideX__ * Half__,    y = TipY__ + SideY__ * Half__ },
            { x = CenterX__ + SideX__ * Half__, y = CenterY__ + SideY__ * Half__ }
        })
    end

    local CompassModel__ = nil
    local CompassModelRetryAt__ = 0

    local function EnsureCompassModel__()
        if IsValid(CompassModel__) then
            return CompassModel__
        end

        local Now__ = RealTime()

        if Now__ < CompassModelRetryAt__ then
            return nil
        end

        CompassModel__ = ClientsideModel(
                "models/woowz11/other/woowzcore_compass.mdl",
                RENDERGROUP_OTHER
        )

        if not IsValid(CompassModel__) then
            CompassModel__ = nil
            CompassModelRetryAt__ = Now__ + 1
            return nil
        end

        CompassModel__:SetNoDraw(true)
        CompassModel__:SetPos(Vector(0, 0, -20000))

        return CompassModel__
    end

    local function DrawCompass__(CenterX__, CenterY__, Size__, Yaw__, Pitch__)
        local Mdl__ = EnsureCompassModel__()

        if not IsValid(Mdl__) or Size__ <= 0 then
            return
        end

        local Fov__ = 20
        local ViewSize__ = math.max(math.ceil(Size__ * 2), 16)
        local Focal__ = (ViewSize__ * 0.5) / math.tan(math.rad(Fov__ * 0.5))
        local Distance__ = 44.72 * Focal__ / Size__
        local Base__ = Vector(0, 0, -20000)
        local RenderAng__ = Angle(0, 0, 0)

        RenderAng__:RotateAroundAxis(Vector(0, 0, 1), -Yaw__)
        RenderAng__:RotateAroundAxis(Vector(0, 1, 0), -Pitch__)

        Mdl__:SetPos(Base__)
        Mdl__:SetAngles(RenderAng__)

        cam.Start3D(
                Base__ + Vector(Distance__, 0, 0),
                Angle(0, 180, 0),
                Fov__,
                math.floor(CenterX__ - ViewSize__ * 0.5),
                math.floor(CenterY__ - ViewSize__ * 0.5),
                ViewSize__,
                ViewSize__,
                1,
                Distance__ * 4
        )

        render.SuppressEngineLighting(true)
        render.ResetModelLighting(1, 1, 1)
        render.SetModelLighting(BOX_FRONT, 1, 1, 1)
        render.SetModelLighting(BOX_BACK, 1, 1, 1)
        render.SetModelLighting(BOX_RIGHT, 1, 1, 1)
        render.SetModelLighting(BOX_LEFT, 1, 1, 1)
        render.SetModelLighting(BOX_TOP, 1, 1, 1)
        render.SetModelLighting(BOX_BOTTOM, 1, 1, 1)
        render.SetLightingMode(2)
        render.SetBlend(0.999)
        Mdl__:DrawModel()
        render.SetBlend(1)
        render.SetLightingMode(0)
        render.SuppressEngineLighting(false)

        cam.End3D()
        render.SetViewPort(0, 0, ScrW(), ScrH())
    end

    hook.Add("ShutDown", "gmm_java_hud_compass_shutdown", function()
        if IsValid(CompassModel__) then
            CompassModel__:Remove()
        end

        CompassModel__ = nil
    end)

    local FpsValue__ = 60
    local NextFpsAt__ = 0
    local ClockHour__ = 0
    local ClockMinute__ = 0
    local ClockSecond__ = 0
    local NextClockAt__ = 0

    local HudTextColor__       = Color(255, 255, 255, 255)
    local HudFpsBadColor__     = Color(255, 0, 0, 255)
    local HudClockHandColor__  = Color(20, 20, 25, 255)
    local HudClockSecondColor__ = Color(205, 45, 45, 255)
    local HintColor__ = Color(255, 232, 100)
    local HintShadow__ = Color(0, 0, 0, 220)

    local function BrushHint__(Text__, X__, Y__, S__, Color__)
        JavaHud__.Label(Text__, X__ + S__, Y__ + S__, 14 * S__, HintShadow__, TEXT_ALIGN_RIGHT)
        JavaHud__.Label(Text__, X__, Y__, 14 * S__, Color__, TEXT_ALIGN_RIGHT)
    end

    GMM.Hud.WoowzCoreJava = function()
        local Ply__ = LocalPlayer()

        if not IsValid(Ply__) then
            return
        end

        if not (GMM.Maps ~= nil and GMM.Maps.WoowzCoreJava) then
            if GMM_C == nil or GMM_C.HUD == nil or GMM_C.HUD.Active == nil
                    or GMM_C.HUD.Active ~= GMM.Constant.HUD.WoowzCoreJava then
                return
            end
        end

        local W__ = ScrW()
        local H__ = ScrH()

        if W__ <= 0 or H__ <= 0 then
            return
        end

        local S__ = H__ / 600
        local Now__ = RealTime()

        if Now__ >= NextFpsAt__ then
            NextFpsAt__ = Now__ + 0.2
            FpsValue__ = math.Clamp(math.Round(1 / math.max(FrameTime(), 0.0001)), 1, 9999)
        end

        if Now__ >= NextClockAt__ then
            NextClockAt__ = Now__ + 0.25

            local Time__ = os.date("*t")

            ClockHour__ = Time__.hour or 0
            ClockMinute__ = Time__.min or 0
            ClockSecond__ = Time__.sec or 0
        end

        JavaHud__.Window(W__, H__)

        DrawBitmapText__(
                "Woowzcore GMM EDITION",
                20 * S__,
                33 * S__,
                25 * S__,
                HudTextColor__,
                TEXT_ALIGN_LEFT,
                TEXT_ALIGN_BOTTOM
        )

        local FpsColor__ = HudTextColor__

        if FpsValue__ < 20 then
            FpsColor__ = HudFpsBadColor__
        end

        DrawBitmapText__(
                "FPS: " .. tostring(FpsValue__),
                40 * S__,
                120 * S__,
                25 * S__,
                FpsColor__,
                TEXT_ALIGN_LEFT,
                TEXT_ALIGN_BOTTOM
        )

        local ButtonsMat__ = GetHudMaterial__("buttons.png")

        if ButtonsMat__ ~= nil then
            local ButtonW__ = 57 * S__
            local ButtonH__ = 22 * S__
            local ButtonY__ = 23 * S__

            DrawHudButton__(ButtonsMat__, 0, W__ - 178 * S__, ButtonY__, ButtonW__, ButtonH__)
            DrawHudButton__(ButtonsMat__, 1, W__ - 109 * S__, ButtonY__, ButtonW__, ButtonH__)
            DrawHudButton__(ButtonsMat__, 2, W__ - 40 * S__, ButtonY__, ButtonW__, ButtonH__)
        end

        local ClockX__ = math.floor(38 * S__)
        local ClockY__ = math.floor(562 * S__)
        local HourAngle__ = ((ClockHour__ % 12) + ClockMinute__ / 60 + ClockSecond__ / 3600) * 30
        local MinuteAngle__ = (ClockMinute__ + ClockSecond__ / 60) * 6
        local SecondAngle__ = ClockSecond__ * 6

        DrawBitmapText__(
                string.format("%02d:%02d", ClockHour__, ClockMinute__),
                ClockX__,
                ClockY__,
                12.5 * S__,
                HudTextColor__,
                TEXT_ALIGN_CENTER,
                TEXT_ALIGN_CENTER
        )

        DrawClockHand__(ClockX__, ClockY__, 12 * S__, 3 * S__, HourAngle__, HudClockHandColor__)
        DrawClockHand__(ClockX__, ClockY__, 20 * S__, 2 * S__, MinuteAngle__, HudClockHandColor__)
        DrawClockHand__(ClockX__, ClockY__, 20 * S__, 1.2 * S__, SecondAngle__, HudClockSecondColor__)
        surface.DrawCircle(
                ClockX__,
                ClockY__,
                math.max(2 * S__, 2),
                HudClockHandColor__.r,
                HudClockHandColor__.g,
                HudClockHandColor__.b,
                255
        )

        local Yaw__ = 0
        local Pitch__ = 0

        if GMM.Java ~= nil and GMM.Java.CamState ~= nil and GMM.Java.IsPlayerNormal ~= nil
                and not GMM.Java.IsPlayerNormal() then
            Yaw__ = GMM.Java.CamState.RenderYaw or 0
            Pitch__ = GMM.Java.CamState.RenderPitch or 0
        else
            local Angles__ = Ply__:EyeAngles()

            if isangle(Angles__) then
                Yaw__ = Angles__.y or 0
                Pitch__ = Angles__.p or 0
            end
        end

        if GMM.Maps ~= nil and GMM.Maps.WoowzCoreJava then
            Yaw__ = Yaw__ - GMM.Java.CameraHomeYaw
        end

        DrawCompass__(W__ * 0.9, H__ * 0.2, 54 * S__, Yaw__, Pitch__)

        local NormalMode__ = not (GMM.Java ~= nil and GMM.Java.IsPlayerNormal ~= nil
                and not GMM.Java.IsPlayerNormal())
        local Wep__ = Ply__:GetActiveWeapon()
        local BrushHeld__ = GMM.Java and IsValid(Wep__) and Wep__:GetClass() == GMM.Java.EmptyHandsClass

        if BrushHeld__ and Ply__:Alive() then
            local Right__ = W__ - 48 * S__
            local Mode__ = NormalMode__ and "[T] Игрок > Камера" or "[T] Камера > Игрок"
            local Actions__ = NormalMode__ and "В камере: [ПКМ] Меню  [ЛКМ] Спавн" or "[ПКМ] Меню  [ЛКМ] Спавн"
            BrushHint__(Mode__, Right__, H__ - 60 * S__, S__, HintColor__)
            BrushHint__(Actions__, Right__, H__ - 39 * S__, S__, HudTextColor__)
        end

        if NormalMode__ and Ply__:Alive() then
            local function FormatAmmoPair__(Clip__, Reserve__)
                local HasClip__    = isnumber(Clip__) and Clip__ >= 0
                local HasReserve__ = isnumber(Reserve__) and Reserve__ >= 0

                if HasClip__ then
                    if HasReserve__ then
                        return tostring(Clip__) .. " / " .. tostring(Reserve__)
                    end
                    return tostring(Clip__)
                elseif HasReserve__ then
                    return tostring(Reserve__)
                end

                return nil
            end

            local Health__ = math.max(0, math.floor(Ply__:Health() or 0))
            local Armor__ = math.max(0, math.floor(Ply__:Armor() or 0))

            local HealthText__ = tostring(Health__)
            local ArmorText__  = tostring(Armor__)

            local HealthT__ = math.Clamp(Health__ / 100, 0, 1)
            local HealthColor__ = Color(255, math.floor(255 * HealthT__), math.floor(255 * HealthT__), 255)

            local ArmorT__ = math.Clamp(Armor__ / 100, 0, 1)
            local ArmorColor__ = Color(
                math.floor(120 * ArmorT__),
                math.floor(70 + 150 * ArmorT__),
                255,
                255
            )

            local AmmoColor__ = Color(255, 220, 60, 255)
            local AltAmmoColor__ = Color(190, 110, 255, 255)

            local PrimaryText__ = nil
            local SecondaryText__ = nil

            if IsValid(Wep__) and not BrushHeld__ then
                local PriType__ = Wep__:GetPrimaryAmmoType()
                local PriReserve__ = (PriType__ ~= nil and PriType__ > -1) and Ply__:GetAmmoCount(PriType__) or -1
                PrimaryText__ = FormatAmmoPair__(Wep__:Clip1(), PriReserve__)

                local SecType__ = Wep__:GetSecondaryAmmoType()
                local SecReserve__ = (SecType__ ~= nil and SecType__ > -1) and Ply__:GetAmmoCount(SecType__) or -1
                SecondaryText__ = FormatAmmoPair__(Wep__:Clip2(), SecReserve__)
            end

            local StatSize__ = 25 * S__
            local StatY__ = H__ - 34 * S__
            local StatGap__ = 24 * S__
            local LeftX__ = 96 * S__
            local RightX__ = W__ - 96 * S__

            local HealthW__ = DrawBitmapText__(
                HealthText__,
                LeftX__,
                StatY__,
                StatSize__,
                HealthColor__,
                TEXT_ALIGN_LEFT,
                TEXT_ALIGN_BOTTOM
            )

            if Armor__ > 0 then
                DrawBitmapText__(
                    ArmorText__,
                    LeftX__ + HealthW__ + StatGap__,
                    StatY__,
                    StatSize__,
                    ArmorColor__,
                    TEXT_ALIGN_LEFT,
                    TEXT_ALIGN_BOTTOM
                )
            end

            if PrimaryText__ ~= nil then
                local PrimaryW__ = DrawBitmapText__(
                    PrimaryText__,
                    RightX__,
                    StatY__,
                    StatSize__,
                    AmmoColor__,
                    TEXT_ALIGN_RIGHT,
                    TEXT_ALIGN_BOTTOM
                )

                if SecondaryText__ ~= nil then
                    DrawBitmapText__(
                        SecondaryText__,
                        RightX__ - PrimaryW__ - StatGap__,
                        StatY__,
                        StatSize__,
                        AltAmmoColor__,
                        TEXT_ALIGN_RIGHT,
                        TEXT_ALIGN_BOTTOM
                    )
                end
            elseif SecondaryText__ ~= nil then
                DrawBitmapText__(
                    SecondaryText__,
                    RightX__,
                    StatY__,
                    StatSize__,
                    AltAmmoColor__,
                    TEXT_ALIGN_RIGHT,
                    TEXT_ALIGN_BOTTOM
                )
            end
        end
    end
else
    GMM.Hud.WoowzCoreJava = function()
    end
end

GMM.Hud.WoowzCoreJava_ShouldDraw = function(Name)
    if SuppressedHud[Name] then return false end
end

GMM.Hud.WoowzCoreJava_DrawDeathNotice = function() return false end
GMM.Hud.WoowzCoreJava_HUDDrawTargetID = function() return false end

if not (GMM.Maps ~= nil and GMM.Maps.WoowzCoreJava) then
    return
end

GMM.Java = GMM.Java or {}

local CubeFit__ = 32
GMM.Java.CubeSize = CubeFit__ * 2
GMM.Java.SphereRadius = 2097152

GMM.Java.PlayerNormal         = false
GMM.Java.NormalState          = GMM.Java.NormalState or {}
GMM.Java.CameraScroll         = 0
GMM.Java.CameraFOV            = 90
GMM.Java.CameraDefaultFOV     = 90
GMM.Java.CameraMinFOV         = 1
GMM.Java.CameraMaxFOV         = 179
GMM.Java.CameraBaseSpeed      = 300
GMM.Java.CameraBoostSpeed     = GMM.Java.CameraBaseSpeed * 50
GMM.Java.CameraHomeYaw        = -90
GMM.Java.CameraBaseRotateSpeed = 90
GMM.Java.CameraFOVRate        = 45
GMM.Java.CameraSpeedMultiplier = 1
GMM.Java.NormalFOV            = 90
GMM.Java.ViewFOV              = 90
GMM.Java.FOVLerpSpeed         = 6
GMM.Java.HomeHeld             = false
GMM.Java.HandsVisible         = true
GMM.Java.NormalFovInit        = false
GMM.Java.FovCaptured          = false

GMM.Java.ViewModelFovConVar    = nil
GMM.Java.ViewModelBaseFOV      = 54
GMM.Java.ViewModelFovInit      = false
GMM.Java.ViewModelReferenceFOV = 90
GMM.Java.ViewModelCompensation = 0.994
GMM.Java.LastViewModelFOV      = -1

GMM.Java.SensitivityConVar = nil
GMM.Java.MouseYawConVar    = nil
GMM.Java.MousePitchConVar  = nil

GMM.Java.EmptyHandsClass      = "gmm_empty_hands"
GMM.Java.EmptyHandsRegistered = false
GMM.Java.CameraFireDelay      = 0.05
GMM.Java.ViewFarZ             = GMM.Java.SphereRadius * 1.25
GMM.Java.ViewNearZ            = 4

hook.Add("Move", "gmm_java_flight_boost", function(Ply__, Mv__)
    if GMM.Java.IsPlayerNormal(Ply__) or Ply__:GetMoveType() ~= MOVETYPE_NOCLIP then
        return
    end

    if not Ply__:Alive() or Ply__:IsFrozen() or Ply__:InVehicle() then
        return
    end

    local Fast__ = Mv__:KeyDown(IN_SPEED)
    local Down__ = Mv__:KeyDown(IN_DUCK)
    local Boost__ = Fast__ and Down__
    local Speed__ = Boost__ and GMM.Java.CameraBoostSpeed or GMM.Java.CameraBaseSpeed * (Fast__ and 4 or 1)
    local Forward__ = Mv__:GetForwardSpeed()
    local Side__ = Mv__:GetSideSpeed()
    local Up__ = (Mv__:KeyDown(IN_JUMP) and 1 or 0) - (Down__ and not Boost__ and 1 or 0)

    Mv__:SetVelocity(vector_origin)

    if Forward__ ~= 0 or Side__ ~= 0 or Up__ ~= 0 then
        local Step__ = Vector(Forward__, -Side__, 0)
        Step__:Rotate(Mv__:GetMoveAngles())
        Step__.z = Step__.z + Up__ * math.max(1, math.abs(Forward__), math.abs(Side__))
        Step__:Normalize()
        Step__:Mul(Speed__ * engine.TickInterval())
        Step__:Add(Mv__:GetOrigin())
        Mv__:SetOrigin(Step__)
    end

    return true
end)

hook.Remove("FinishMove", "gmm_java_world_wrap")
hook.Remove("Think", "gmm_java_world_cleanup")

local World__ = {
    Key = "gmm_wcj_cell",
    Step = 16384,
    Shift = 10240,
    Edge = 14336,
    Objects = GMM.Java.WorldObjects or {},
    RefreshAt = 0
}

local Geometry__ = { Class = "gmm_java_geometry", PropLimit = 512, TileSize = World__.Edge / 2 }
local Brush__ = { Icon = HudPath__ .. "null" }

GMM.Java.WorldObjects = World__.Objects

local function Inside__(Pos__, Limit__)
    return math.abs(Pos__.x) < Limit__ and math.abs(Pos__.y) < Limit__ and math.abs(Pos__.z) < Limit__
end

local function SameCell__(A__, B__)
    return A__.x == B__.x and A__.y == B__.y and A__.z == B__.z
end

local function InCell__(Pos__, From__, To__)
    if SameCell__(From__, To__) then
        return Pos__
    end

    return Pos__ + (From__ - To__) * World__.Step
end

local function SetCell__(Ent__, Cell__)
    local Old__ = Ent__.GMMJavaCell

    if Old__ ~= nil and SameCell__(Old__, Cell__) then
        return
    end

    Ent__.GMMJavaCell = Cell__

    if Old__ == nil then
        Ent__:SetCustomCollisionCheck(true)
    end

    Ent__:CollisionRulesChanged()

    if SERVER then
        Ent__:SetNW2Vector(World__.Key, Cell__)
    else
        World__.Objects[Ent__] = true
    end
end

function GMM.Java.GetWorldPos(Ent__)
    if not IsValid(Ent__) then
        return nil
    end

    local Data__ = Ent__.GMMJavaData

    if Data__ and Data__.Remote then
        return Data__.Position
    end

    local Pos__ = CLIENT and Ent__.GMMJavaTranslated and Ent__:GetNetworkOrigin() or Ent__:GetPos()
    return InCell__(Pos__, Ent__.GMMJavaCell or vector_origin, vector_origin)
end

local function SeparateCells__(A__, B__)
    if A__.GMMJavaSurface and B__.GMMJavaSurface then
        return false
    end

    if A__.GMMJavaCell and B__.GMMJavaCell and not SameCell__(A__.GMMJavaCell, B__.GMMJavaCell) then
        return false
    end
end

hook.Add("ShouldCollide", "gmm_java_world_collision", SeparateCells__)

local function BlockGeometry__(_, Ent__)
    if IsValid(Ent__) and Ent__:GetClass() == Geometry__.Class then
        return false
    end
end

hook.Add("PhysgunPickup", "gmm_java_world_pickup", function(Ply__, Ent__)
    if BlockGeometry__(Ply__, Ent__) == false then
        return false
    end

    return SeparateCells__(Ply__, Ent__)
end)

for _, Name__ in ipairs({"GravGunPickupAllowed", "GravGunPunt", "AllowPlayerPickup", "CanPlayerUnfreeze", "CanDrive"}) do
    hook.Add(Name__, "gmm_java_geometry_block", BlockGeometry__)
end

hook.Add("CanProperty", "gmm_java_geometry_property", function(Ply__, _, Ent__)
    return BlockGeometry__(Ply__, Ent__)
end)

hook.Add("CanTool", "gmm_java_geometry_tool", function(Ply__, Trace__)
    return BlockGeometry__(Ply__, Trace__.Entity)
end)

if CLIENT and properties and properties.GetHovered and not GMM.Java.OriginalGetHovered then
    GMM.Java.OriginalGetHovered = properties.GetHovered

    function properties.GetHovered(Pos__, Dir__)
        local Ent__, Trace__ = GMM.Java.OriginalGetHovered(Pos__, Dir__)

        if BlockGeometry__(nil, Ent__) ~= false then
            return Ent__, Trace__
        end
    end
end

hook.Add("EntityRemoved", "gmm_java_world_remove", function(Ent__)
    if World__.Objects[Ent__] then
        World__.Objects[Ent__] = nil
    end
end)

-- ----------------------------------------------------------------------

GMM.Java.HandsWrappedGamemode      = nil
GMM.Java.OriginalPreDrawPlayerHands = nil
GMM.Java.ViewModelWrapperGamemode  = nil
GMM.Java.OriginalPreDrawViewModel  = nil
GMM.Java.HandsCheckTime            = 0
GMM.Java.HiddenHands               = {}
GMM.Java.PickupNoticesSuppressed   = nil

local SphereHomeAngle__ = Angle(0, GMM.Java.CameraHomeYaw + 180, 0)

GMM.Java.SkyboxMaterialPathPNG = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/java/desktop.png"
GMM.Java.SkyboxMaterialFlags   = "noclamp smooth"
GMM.Java.SkyboxColor           = Color(255, 255, 255, 255)
GMM.Java.SkyboxVisible         = true
GMM.Java.SkyboxMaterial        = nil
GMM.Java.SkyboxMaterialTried   = false
GMM.Java.SphereModel           = "models/woowz11/other/skysphere.mdl"
GMM.Java.SphereScale           = 1
GMM.Java.SphereAngle           = SphereHomeAngle__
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
GMM.Java.SphereBaseRadius      = nil
GMM.Java.SphereRetries         = 0
GMM.Java.SphereMaxRetries      = 120
GMM.Java.SphereDrawTime        = -1
GMM.Java.SphereRender          = nil

local NetNormal        = "gmm_wcj_normal"
local NetNormalRequest = "gmm_wcj_normal_request"
local NetReset         = "gmm_wcj_reset"
local NetBrush         = "gmm_wcj_brush"
local NetCleanup       = "gmm_wcj_cleanup"
local NetScene         = "gmm_wcj_scene"
local NetSceneRequest  = "gmm_wcj_scene_request"

-- ----------------------------------------------------------------------

local function CanUseBrush__(Ply__, Weapon__)
    return IsValid(Ply__) and Ply__:IsPlayer() and Ply__:Alive() and not Ply__:InVehicle()
        and not Ply__:IsFrozen() and not GMM.Java.IsPlayerNormal(Ply__)
        and IsValid(Weapon__) and Weapon__:GetClass() == GMM.Java.EmptyHandsClass
        and Ply__:GetActiveWeapon() == Weapon__
end

local function CanClearWorld__(Ply__)
    return game.SinglePlayer() or Ply__:IsListenServerHost() or Ply__:IsAdmin()
end

local function RegisterEmptyHands__()
    if GMM.Java.EmptyHandsRegistered then
        return true
    end

    if weapons == nil or weapons.Register == nil then
        return false
    end

    local BaseTable__ = nil

    if weapons.Get ~= nil then
        BaseTable__ = weapons.Get("weapon_base")
    end

    local Empty__ = {
        Base = "weapon_base"
    }

    if istable(BaseTable__) then
        Empty__ = table.Copy(BaseTable__)
    end

    Empty__.Base            = "weapon_base"
    Empty__.PrintName       = "!NULL"
    Empty__.Author          = "GMM"
    Empty__.Contact         = ""
    Empty__.Purpose         = "Woowzcore 3D / Кисть !NULL"
    Empty__.Category        = "GMM"
    Empty__.Slot            = 0
    Empty__.SlotPos         = 0
    Empty__.Spawnable       = false
    Empty__.AdminOnly       = false
    Empty__.ViewModel       = ""
    Empty__.WorldModel      = ""
    Empty__.UseHands        = false
    Empty__.HoldType        = "normal"
    Empty__.Weight          = 0
    Empty__.AutoSwitchTo    = false
    Empty__.AutoSwitchFrom  = false
    Empty__.AllowDrop       = false
    Empty__.NeverDrop       = true
    Empty__.DrawAmmo        = false
    Empty__.DrawCrosshair   = false
    Empty__.IconOverride    = Brush__.Icon
    Empty__.DrawWeaponInfoBox = false
    Empty__.BounceWeaponIcon = false
    Empty__.Primary         = { Ammo = "", ClipSize = -1, Automatic = false }
    Empty__.Secondary       = { Ammo = "", ClipSize = -1, Automatic = false }

    if CLIENT then
        Empty__.WepSelectIcon = surface.GetTextureID(Brush__.Icon)
    end

    function Empty__:Initialize()
    end

    function Empty__:Deploy()
        return true
    end

    function Empty__:Holster()
        if SERVER then
            Brush__.Finish(self)
        end

        return true
    end

    function Empty__:PrimaryAttack()
        if not SERVER or self.GMMJavaStroke then
            return
        end

        local Ply__ = self:GetOwner()

        if CanUseBrush__(Ply__, self) then
            self.GMMJavaStroke = { Owner = Ply__, Next = CurTime() + 0.5 }
            Brush__.Place(self)
        end
    end

    function Empty__:SecondaryAttack()
        if not SERVER then
            return
        end

        Brush__.Finish(self)
        local Ply__ = self:GetOwner()

        if CanUseBrush__(Ply__, self) then
            self:SetNextSecondaryFire(CurTime() + 0.2)
            Brush__.Open(Ply__)
        end
    end

    function Empty__:Think()
        local Stroke__ = self.GMMJavaStroke

        if not SERVER or not Stroke__ then
            return
        end

        if not CanUseBrush__(Stroke__.Owner, self) or not Stroke__.Owner:KeyDown(IN_ATTACK) then
            Brush__.Finish(self)
        elseif CurTime() >= Stroke__.Next then
            Stroke__.Next = CurTime() + GMM.Java.CameraFireDelay
            Brush__.Place(self)
        end
    end

    function Empty__:OnRemove()
        if SERVER then
            Brush__.Finish(self)
        end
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
        if SERVER then
            Brush__.Finish(self)
        end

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

-- ----------------------------------------------------------------------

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

            if IsValid(Ply__:GetWeapon(GMM.Java.EmptyHandsClass)) then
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

function GMM.Java.ForgetNpcEnemy(Ply__)
    if not SERVER or not IsValid(Ply__) then
        return false
    end

    for _, Npc__ in ipairs(ents.FindByClass("npc_*")) do
        if IsValid(Npc__) and Npc__.GetEnemy ~= nil then
            local Enemy__ = Npc__:GetEnemy()

            if Enemy__ == Ply__ then
                if Npc__.ClearEnemyMemory ~= nil then
                    Npc__:ClearEnemyMemory()
                end

                if Npc__.SetEnemy ~= nil then
                    Npc__:SetEnemy(NULL)
                end

                if Npc__.ClearSchedule ~= nil then
                    Npc__:ClearSchedule()
                end
            end
        end
    end

    return true
end

local function ApplyViewOffset__(Ply__, Normal__)
    local Offset__ = Ply__:GetViewOffset()

    if Normal__ and Ply__:Crouching() then
        Offset__ = Ply__:GetViewOffsetDucked()
    end

    Ply__:SetCurrentViewOffset(Offset__)
end

function GMM.Java.ApplyPlayerNormal(Ply__)
    if not SERVER or not IsValid(Ply__) then
        return
    end

    local Normal__ = GMM.Java.IsPlayerNormal(Ply__)

    if Normal__ then
        local Weapon__ = Ply__:GetActiveWeapon()

        if IsValid(Weapon__) and Weapon__.GMMJavaStroke then
            Brush__.Finish(Weapon__)
        end

        if Ply__:GetObserverMode() ~= OBS_MODE_NONE then
            Ply__:UnSpectate()
            Ply__:Spectate(OBS_MODE_NONE)
        end

        Ply__:SetObserverMode(OBS_MODE_NONE)
        Ply__:SetMoveType(MOVETYPE_NOCLIP)
        Ply__:SetSolid(SOLID_BBOX)
        Ply__:SetNotSolid(false)
        Ply__:SetNoDraw(false)
        Ply__:SetNoTarget(false)
        Ply__:Freeze(false)

        if Ply__.SetNoCollision ~= nil then
            Ply__:SetNoCollision(false)
        end

        if not Ply__:Alive() and Ply__.Spawn ~= nil then
            Ply__:Spawn()
        end

        GMM.Java.GiveEmptyHands(Ply__, false)
    else
        if not Ply__:Alive() and Ply__.Spawn ~= nil then
            Ply__:Spawn()
        end

        if Ply__:GetObserverMode() ~= OBS_MODE_NONE then
            Ply__:UnSpectate()
            Ply__:Spectate(OBS_MODE_NONE)
        end

        Ply__:SetObserverMode(OBS_MODE_NONE)
        Ply__:SetMoveType(MOVETYPE_NOCLIP)
        Ply__:SetSolid(SOLID_NONE)
        Ply__:SetNotSolid(true)
        Ply__:SetNoDraw(true)
        Ply__:SetNoTarget(true)
        Ply__:Freeze(false)
        Ply__:SetHealth(Ply__:Health())

        if Ply__.SetNoCollision ~= nil then
            Ply__:SetNoCollision(true)
        end

        GMM.Java.ForgetNpcEnemy(Ply__)
    end

    ApplyViewOffset__(Ply__, Normal__)
    GMM.Java.SendNormalState(Ply__)
end

function GMM.Java.SetPlayerNormal(Value__, Ply__)
    if SERVER then
        if IsValid(Ply__) then
            local Key__ = NormalKey(Ply__)

            if Key__ ~= nil then
                GMM.Java.NormalState[Key__] = Value__ == true
            end

            GMM.Java.PlayerNormal = Value__ == true

            local Active__ = Ply__:GetActiveWeapon()
            local ActiveClass__ = nil

            if IsValid(Active__) then
                ActiveClass__ = Active__:GetClass()
            end

            GMM.Java.ApplyPlayerNormal(Ply__)

            if ActiveClass__ ~= nil then
                timer.Simple(0, function()
                    if not IsValid(Ply__) then
                        return
                    end

                    local Weapon__ = Ply__:GetWeapon(ActiveClass__)

                    if IsValid(Weapon__) and Ply__:GetActiveWeapon() ~= Weapon__ then
                        Ply__:SelectWeapon(ActiveClass__)
                    end
                end)
            end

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

-- ----------------------------------------------------------------------

local function ClampCameraFire(Ply__)
    if not IsValid(Ply__) then
        return
    end

    local Weapon__ = Ply__:GetActiveWeapon()

    if not IsValid(Weapon__) or Weapon__:GetClass() == GMM.Java.EmptyHandsClass then
        return
    end

    local Ammo1__ = Weapon__:GetPrimaryAmmoType()

    if not isnumber(Ammo1__) or Ammo1__ < 0 then
        return
    end

    local Now__ = CurTime()
    local Next1__ = Weapon__:GetNextPrimaryFire()

    if isnumber(Next1__) and Next1__ - Now__ > GMM.Java.CameraFireDelay then
        Weapon__:SetNextPrimaryFire(Now__ + GMM.Java.CameraFireDelay)
    end

    local Ammo2__ = Weapon__:GetSecondaryAmmoType()

    if isnumber(Ammo2__) and Ammo2__ >= 0 then
        local Next2__ = Weapon__:GetNextSecondaryFire()

        if isnumber(Next2__) and Next2__ - Now__ > GMM.Java.CameraFireDelay then
            Weapon__:SetNextSecondaryFire(Now__ + GMM.Java.CameraFireDelay)
        end
    end
end

function GMM.Java.ClearCameraRecoil(Ply__)
    if not IsValid(Ply__) then
        return
    end

    if GMM.Java.IsPlayerNormal(Ply__) then
        return
    end

    if Ply__.GetViewPunchAngles == nil or Ply__.SetViewPunchAngles == nil then
        return
    end

    local Punch__ = Ply__:GetViewPunchAngles()

    if not isangle(Punch__) then
        return
    end

    if math.abs(Punch__.p) > 0.001 or math.abs(Punch__.y) > 0.001 or math.abs(Punch__.r) > 0.001 then
        Ply__:SetViewPunchAngles(Angle(0, 0, 0))
    end
end

-- ----------------------------------------------------------------------

if SERVER then
    util.AddNetworkString(NetNormal)
    util.AddNetworkString(NetNormalRequest)
    util.AddNetworkString(NetReset)

    net.Receive(NetNormalRequest, function(_, Ply__)
        GMM.Java.SetPlayerNormal(net.ReadBool(), Ply__)
    end)

    net.Receive(NetReset, function(_, Ply__)
        if not IsValid(Ply__) or not Ply__:Alive() then
            return
        end

        SetCell__(Ply__, vector_origin)
        World__.RefreshAt = 0
        Ply__:SetPos(vector_origin)
        Ply__:SetLocalVelocity(vector_origin)
        Ply__:SetEyeAngles(Angle(0, GMM.Java.CameraHomeYaw, 0))
    end)

    hook.Add("PlayerInitialSpawn", "gmm_java_mode_initial", function(Ply__)
        World__.RefreshAt = 0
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
        SetCell__(Ply__, vector_origin)
        World__.RefreshAt = 0

        timer.Simple(0, function()
            if not IsValid(Ply__) then
                return
            end

            Ply__:StripWeapons()
            GMM.Java.ApplyPlayerNormal(Ply__)
            GMM.Java.GiveEmptyHands(Ply__, true)
            Ply__:SetEyeAngles(Angle(0, GMM.Java.CameraHomeYaw, 0))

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
            if not IsValid(Ply__) then
                return
            end

            GMM.Java.GiveEmptyHands(Ply__, false)

            if isvector(Pos__) then
                local Current__ = Ply__:GetWeapon(GMM.Java.EmptyHandsClass)

                if IsValid(Current__) then
                    Current__:SetPos(Pos__)
                end
            end
        end)
    end)

    hook.Add("PlayerLoadout", "gmm_java_mode_loadout", function()
        return true
    end)

    hook.Add("Think", "gmm_java_mode_enforce", function()
        local Now__ = CurTime()
        local CleanNpc__ = Now__ - (GMM.Java.NpcForgetTime or 0) > 0.5

        if CleanNpc__ then
            GMM.Java.NpcForgetTime = Now__
        end

        for _, Ply__ in ipairs(player.GetAll()) do
            if IsValid(Ply__) and Ply__:Alive() and not GMM.Java.IsPlayerNormal(Ply__) then
                if Ply__:GetMoveType() ~= MOVETYPE_NOCLIP then
                    Ply__:SetMoveType(MOVETYPE_NOCLIP)
                end

                if Ply__:GetNoDraw() == false then
                    Ply__:SetNoDraw(true)
                end

                Ply__:SetNoTarget(true)

                local Weapon__ = Ply__:GetActiveWeapon()

                if IsValid(Weapon__) and Weapon__:GetClass() ~= GMM.Java.EmptyHandsClass then
                    local Max1__ = Weapon__:GetMaxClip1()

                    if isnumber(Max1__) and Max1__ > 0 and Weapon__:Clip1() ~= Max1__ then
                        Weapon__:SetClip1(Max1__)
                    end

                    local Max2__ = Weapon__:GetMaxClip2()

                    if isnumber(Max2__) and Max2__ > 0 and Weapon__:Clip2() ~= Max2__ then
                        Weapon__:SetClip2(Max2__)
                    end

                    local Ammo1__ = Weapon__:GetPrimaryAmmoType()

                    if isnumber(Ammo1__) and Ammo1__ >= 0 and Ply__:GetAmmoCount(Ammo1__) < 9999 then
                        Ply__:SetAmmo(9999, Ammo1__)
                    end

                    local Ammo2__ = Weapon__:GetSecondaryAmmoType()

                    if isnumber(Ammo2__) and Ammo2__ >= 0 and Ply__:GetAmmoCount(Ammo2__) < 9999 then
                        Ply__:SetAmmo(9999, Ammo2__)
                    end
                end

                ClampCameraFire(Ply__)
                GMM.Java.ClearCameraRecoil(Ply__)
            end
        end

        if CleanNpc__ then
            for _, Ply__ in ipairs(player.GetAll()) do
                if IsValid(Ply__) and not GMM.Java.IsPlayerNormal(Ply__) then
                    GMM.Java.ForgetNpcEnemy(Ply__)
                end
            end
        end
    end)

    hook.Add("PlayerSpawnedProp", "gmm_java_camera_prop_spawn", function(Ply__, _, Prop__)
        if not IsValid(Ply__) or not IsValid(Prop__) or Prop__.GMMJavaScene then
            return
        end

        if GMM.Java.IsPlayerNormal(Ply__) and Inside__(Prop__:GetPos(), World__.Edge) then
            return
        end

        local Eye__ = Ply__:GetShootPos()

        if not isvector(Eye__) then
            return
        end

        if Eye__:DistToSqr(Prop__:GetPos()) <= 512 * 512 then
            return
        end

        local Forward__ = Ply__:EyeAngles():Forward()
        local Size__ = math.sqrt(Prop__:OBBMaxs():DistToSqr(Prop__:OBBMins())) * 0.5

        if not isnumber(Size__) or Size__ < 1 then
            Size__ = 32
        end

        local Distance__ = math.Clamp(Size__ + 48, 64, 192)
        local Phys__ = Prop__:GetPhysicsObject()

        Prop__:SetPos(Eye__ + Forward__ * Distance__)

        if IsValid(Phys__) then
            Phys__:SetVelocity(Vector(0, 0, 0))
            Phys__:Wake()
        end
    end)

    hook.Add("PlayerDisconnected", "gmm_java_mode_leave", function(Ply__)
        World__.RefreshAt = 0
        local Key__ = NormalKey(Ply__)

        if Key__ ~= nil then
            GMM.Java.NormalState[Key__] = nil
        end
    end)
end

-- ----------------------------------------------------------------------

if CLIENT then
    GMM.Java.CamState = GMM.Java.CamState or {}

    net.Receive(NetNormal, function()
        local IsNormal__ = net.ReadBool()

        GMM.Java.PlayerNormal = IsNormal__

        GMM.Java.CamReset()
        GMM.Java.CameraScroll = 0
        GMM.Java.LastViewModelFOV = -1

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

        local Ply__ = LocalPlayer()

        if IsValid(Ply__) then
            ApplyViewOffset__(Ply__, IsNormal__)
            Ply__:SetVelocity(Vector(0, 0, 0))
        end
    end)

    net.Receive(NetReset, function()
        GMM.Java.ClientResetView()
    end)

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

    function GMM.Java.MoveFOV(Delta__, Multiply__)
        local FOV__ = GMM.Java.CameraFOV

        if Multiply__ ~= nil then
            FOV__ = FOV__ * Multiply__
        else
            FOV__ = FOV__ + (Delta__ or 0)
        end

        GMM.Java.CameraFOV = math.Clamp(FOV__, GMM.Java.CameraMinFOV, GMM.Java.CameraMaxFOV)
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
        if IsValid(Brush__.Window) then
            return false
        end

        if not IsValid(Ply__) then
            return true
        end

        local Weapon__ = Ply__:GetActiveWeapon()

        if not IsValid(Weapon__) or Weapon__:GetClass() ~= "weapon_physgun" then
            return true
        end

        return not input.IsKeyDown(KEY_E)
    end

    function GMM.Java.SyncViewModelFOV()
        if not GMM.Java.ViewModelFovInit then
            local ConVar__ = GetConVar("viewmodel_fov")

            if ConVar__ ~= nil then
                GMM.Java.ViewModelFovInit = true
                GMM.Java.ViewModelFovConVar = ConVar__

                local Base__ = ConVar__:GetFloat()

                if isnumber(Base__) and Base__ > 0 then
                    GMM.Java.ViewModelBaseFOV = Base__
                end
            end
        end

        if not GMM.Java.ViewModelFovInit or GMM.Java.ViewModelFovConVar == nil then
            return
        end

        local Wanted__ = GMM.Java.ViewModelBaseFOV

        local World__ = math.Clamp(GMM.Java.ViewFOV, GMM.Java.CameraMinFOV, GMM.Java.CameraMaxFOV)
        local Reference__ = math.Clamp(GMM.Java.ViewModelReferenceFOV, 1, 179)

        Wanted__ = Wanted__ - GMM.Java.ViewModelCompensation * (World__ - Reference__)

        Wanted__ = math.Clamp(Wanted__, 10, 170)

        if math.abs(Wanted__ - (GMM.Java.LastViewModelFOV or -1)) < 0.5 then
            return
        end

        GMM.Java.LastViewModelFOV = Wanted__

        local Applied__ = false

        if GMM.Java.ViewModelFovConVar.SetFloat ~= nil then
            local Ok__ = pcall(
                    GMM.Java.ViewModelFovConVar.SetFloat,
                    GMM.Java.ViewModelFovConVar,
                    Wanted__
            )

            if Ok__ then
                local Now__ = GMM.Java.ViewModelFovConVar:GetFloat()
                Applied__ = math.abs(Now__ - Wanted__) < 1.5
            end
        end

        if not Applied__ then
            RunConsoleCommand("viewmodel_fov", string.format("%.2f", Wanted__))
        end
    end

    function GMM.Java.CamReset()
        local State__ = GMM.Java.CamState

        State__.Init          = false
        State__.ForceZero     = false
        State__.Yaw           = GMM.Java.CameraHomeYaw
        State__.Pitch         = 0
        State__.RenderPitch   = 0
        State__.RenderYaw     = State__.Yaw
        State__.Roll          = 0
        State__.Inverted      = false
        State__.WrittenYaw    = State__.Yaw
        State__.WrittenPitch  = 0
        State__.PitchPerCount = nil
        State__.YawPerCount   = nil
        State__.RawMouseX     = 0
        State__.RawMouseY     = 0
        State__.NextRaw       = false
    end

    GMM.Java.CamReset()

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
    end

    function GMM.Java.CalcViewModel(_, _, _, _, Pos__, Ang__)
        local State__ = GMM.Java.CamState

        if GMM.Java.IsPlayerNormal() or not State__.Init then
            return
        end

        if not isvector(Pos__) or not isangle(Ang__) then
            return
        end

        return Pos__, Angle(State__.RenderPitch, State__.RenderYaw, State__.Roll)
    end

    function GMM.Java.ClientResetView()
        GMM.Java.CamReset()
        GMM.Java.CameraScroll = 0
        GMM.Java.CameraFOV = GMM.Java.CameraDefaultFOV
        GMM.Java.ViewFOV = GMM.Java.NormalFOV
        GMM.Java.HomeHeld = false
        GMM.Java.LastViewModelFOV = -1

        GMM.Java.CamState.Init = true
        GMM.Java.CamState.ForceZero = true
    end

    function GMM.Java.ResetCamera()
        if GMM.Java.IsPlayerNormal() then
            return
        end

        GMM.Java.ClientResetView()
        GMM.Java.RequestReset()
    end

    function GMM.Java.ApplyViewClip(View__)
        View__ = View__ or {}
        View__.znear = GMM.Java.ViewNearZ
        View__.zfar = GMM.Java.ViewFarZ

        return View__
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

    function GMM.Java.CalcCameraView(Ply__, Pos__, Angles__, Fov__)
        local State__ = GMM.Java.CamState

        if not isvector(Pos__) then
            return
        end

        if GMM.Java.IsPlayerNormal() then
            local Base__ = GAMEMODE:CalcView(Ply__, Pos__, Angles__, Fov__, GMM.Java.ViewNearZ, GMM.Java.ViewFarZ)
            Base__ = Base__ or { origin = Pos__, angles = Angles__, fov = Fov__ }

            if isnumber(Fov__) and math.abs(GMM.Java.ViewFOV - Fov__) > 0.35 then
                Base__.fov = (Base__.fov or Fov__) + (GMM.Java.ViewFOV - Fov__)
            end

            return GMM.Java.ApplyViewClip(Base__)
        end

        return GMM.Java.ApplyViewClip({
            origin = Pos__,
            angles = State__.Init and Angle(State__.RenderPitch, State__.RenderYaw, State__.Roll) or Angles__,
            fov = GMM.Java.ViewFOV,
            drawviewer = false
        })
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

    local function ResolveIdleSequence__(ViewModel__)
        local Activities__ = {
            ACT_VM_IDLE,
            ACT_VM_IDLE_EMPTY,
            ACT_VM_IDLE_LOWERED,
            ACT_VM_FIDGET
        }

        for _, Activity__ in ipairs(Activities__) do
            local Sequence__ = ViewModel__:SelectWeightedSequence(Activity__)

            if isnumber(Sequence__) and Sequence__ >= 0 then
                return Sequence__
            end
        end

        local Names__ = { "idle", "Idle", "IDLE", "idle1", "ref" }

        for _, Name__ in ipairs(Names__) do
            local Sequence__ = ViewModel__:LookupSequence(Name__)

            if isnumber(Sequence__) and Sequence__ >= 0 then
                return Sequence__
            end
        end
    end

    local function FreezeCameraViewModel__(ViewModel__)
        if not IsValid(ViewModel__) then
            return
        end

        if GMM.Java.IsPlayerNormal() then
            if ViewModel__:GetPlaybackRate() == 0 then
                ViewModel__:SetPlaybackRate(1)
            end

            return
        end

        local Current__ = ViewModel__:GetSequence()
        local Activity__ = ViewModel__:GetSequenceActivity(Current__)

        if Activity__ == ACT_VM_DRAW or Activity__ == ACT_VM_DRAW_EMPTY
                or Activity__ == ACT_VM_HOLSTER or Activity__ == ACT_VM_HOLSTER_EMPTY then
            return
        end

        local Idle__ = ResolveIdleSequence__(ViewModel__)

        if isnumber(Idle__) and Idle__ >= 0 and Current__ ~= Idle__ then
            ViewModel__:SetSequence(Idle__)
        end

        ViewModel__:SetCycle(0)
        ViewModel__:SetPlaybackRate(0)

        if ViewModel__.RemoveAllGestures ~= nil then
            ViewModel__:RemoveAllGestures()
        end
    end

    function GMM.Java.EnsureViewModelWrapper()
        if GAMEMODE == nil then
            return
        end

        if GMM.Java.ViewModelWrapperGamemode == GAMEMODE then
            return
        end

        GMM.Java.ViewModelWrapperGamemode = GAMEMODE
        GMM.Java.OriginalPreDrawViewModel = GAMEMODE.PreDrawViewModel

        local Wrapper__ = function(Self__, ViewModel__, Ply__, Weapon__, Flags__)
            local Result__ = nil

            if GMM.Java.OriginalPreDrawViewModel ~= nil then
                Result__ = GMM.Java.OriginalPreDrawViewModel(Self__, ViewModel__, Ply__, Weapon__, Flags__)
            end

            FreezeCameraViewModel__(ViewModel__)

            return Result__
        end

        GAMEMODE.GMMViewModelWrapper = Wrapper__
        GAMEMODE.PreDrawViewModel = Wrapper__
    end

    function GMM.Java.EnsureHandsWrapper()
        if GAMEMODE == nil then
            return
        end

        if GMM.Java.HandsWrappedGamemode == GAMEMODE then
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

    -- ------------------------------------------------------------------

    hook.Add("CalcView", "gmm_java_camera_view", function(Ply__, Pos__, Angles__, Fov__)
        return GMM.Java.CalcCameraView(Ply__, Pos__, Angles__, Fov__)
    end)

    hook.Add("CalcViewModelView", "gmm_java_camera_viewmodel", function(Weapon__, ViewModel__, OldPos__, OldAng__, Pos__, Ang__)
        return GMM.Java.CalcViewModel(Weapon__, ViewModel__, OldPos__, OldAng__, Pos__, Ang__)
    end)

    hook.Add("InputMouseApply", "gmm_java_camera_input", function(_, MouseX__, MouseY__)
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
    end)

    hook.Add("CreateMove", "gmm_java_camera_create_move", function(Cmd__)
        if GMM.Java.IsPlayerNormal() then
            GMM.Java.CamState.Init = false
            return
        end

        local State__ = GMM.Java.CamState
        local Engine__ = Cmd__:GetViewAngles()

        if State__.ForceZero then
            State__.ForceZero = false
            State__.RawMouseX = 0
            State__.RawMouseY = 0
            GMM.Java.CamComputeRender()
            Cmd__:SetViewAngles(Angle(0, State__.RenderYaw, 0))
            State__.WrittenPitch = State__.RenderPitch
            State__.WrittenYaw = State__.RenderYaw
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

        GMM.Java.ClearCameraRecoil(LocalPlayer())
    end)

    hook.Add("PlayerBindPress", "gmm_java_camera_arrows", function(_, Bind__, Pressed__)
        if GMM.Java.IsPlayerNormal() then
            return
        end

        if Bind__ == "+left" or Bind__ == "+right" then
            return true
        end
    end)

    hook.Add("PlayerBindPress", "gmm_java_camera_scroll", function(_, Bind__, Pressed__)
        if not Pressed__ or GMM.Java.IsPlayerNormal() then
            return
        end

        if IsValid(Brush__.Window) and (Bind__ == "invnext" or Bind__ == "invprev") then
            return true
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

    hook.Add("PlayerBindPress", "gmm_java_null_hands_wheel", function(_, Bind__, Pressed__)
        if not Pressed__ then
            return
        end

        if Bind__ ~= "invnext" and Bind__ ~= "invprev" then
            return
        end

        if GMM.Java.IsPlayerNormal() and not GMM.Java.IsWeaponHeld() then
            return true
        end
    end)

    hook.Add("PlayerBindPress", "gmm_java_camera_reload_block", function(_, Bind__, Pressed__)
        if not Pressed__ or Bind__ ~= "+reload" then
            return
        end

        if not GMM.Java.IsPlayerNormal() then
            return true
        end
    end)

    hook.Add("Think", "gmm_java_camera_think", function()
        if not GMM.Java.FovCaptured then
            GMM.Java.CapturePlayerFOV()
        end

        local InCamera__ = not GMM.Java.IsPlayerNormal()
        local Target__ = GMM.Java.NormalFOV

        if InCamera__ then
            GMM.Java.UpdateCamera()
            Target__ = GMM.Java.CameraFOV
        end

        local Frame__ = math.Clamp(FrameTime(), 0, 0.1)
        local Fraction__ = 1 - math.exp(-GMM.Java.FOVLerpSpeed * Frame__)

        GMM.Java.ViewFOV = GMM.Java.ViewFOV + (Target__ - GMM.Java.ViewFOV) * Fraction__

        GMM.Java.SyncViewModelFOV()

        if InCamera__ then
            local HandsNow__ = RealTime()

            if HandsNow__ - (GMM.Java.HandsCheckTime or 0) > 0.25 then
                GMM.Java.HandsCheckTime = HandsNow__
                GMM.Java.SetHandsVisible(false)
            end

            ClampCameraFire(LocalPlayer())
            GMM.Java.ClearCameraRecoil(LocalPlayer())
        end
    end)

    hook.Add("Think", "gmm_java_camera_home", function()
        if GMM.Java.IsPlayerNormal() then
            GMM.Java.HomeHeld = false
            return
        end

        local Down__ = input.IsKeyDown(KEY_HOME)

        if Down__ and not GMM.Java.HomeHeld then
            if not gui.IsConsoleVisible() and not gui.IsGameUIVisible() then
                GMM.Java.ResetCamera()
            end
        end

        GMM.Java.HomeHeld = Down__
    end)

    hook.Add("PreDrawPlayerHands", "gmm_java_camera_hands_block", function()
        if not GMM.Java.IsPlayerNormal() then
            return true
        end
    end)

    hook.Add("HUDShouldDraw", "gmm_java_no_pickup_hud", function(Name__)
        if Name__ == "CHudPickup" or Name__ == "CHudInventoryPickup" then
            return false
        end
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

    hook.Add("Think", "gmm_java_mode_key", function()
        local Down__ = input.IsKeyDown(KEY_T)

        if Down__ and not GMM.Java.ModeKeyHeld then
            if not gui.IsConsoleVisible() and not gui.IsGameUIVisible() and vgui.GetKeyboardFocus() == nil then
                RunConsoleCommand("gmm_woowzcore_changeplayerstate")
            end
        end

        GMM.Java.ModeKeyHeld = Down__
    end)

    hook.Add("PlayerBindPress", "gmm_java_mode_key_spray_block", function(_, Bind__, Pressed__)
        if Pressed__ and Bind__ == "impulse 201" then
            return true
        end
    end)

    hook.Add("PreDrawViewModel", "gmm_java_camera_freeze_viewmodel", function(ViewModel__)
        FreezeCameraViewModel__(ViewModel__)
    end)

    hook.Add("InitPostEntity", "gmm_java_client_init", function()
        GMM.Java.FovCaptured = false
        GMM.Java.NormalFovInit = false
        RegisterEmptyHands__()
        GMM.Java.CapturePlayerFOV()
        GMM.Java.EnsureHandsWrapper()
        GMM.Java.EnsureViewModelWrapper()
        GMM.Java.SuppressPickupNotices()
    end)

    hook.Add("ShutDown", "gmm_java_viewmodel_restore", function()
        local ConVar__ = GMM.Java.ViewModelFovConVar

        if ConVar__ == nil then
            return
        end

        if math.abs(ConVar__:GetFloat() - GMM.Java.ViewModelBaseFOV) > 0.5 then
            RunConsoleCommand("viewmodel_fov", string.format("%.2f", GMM.Java.ViewModelBaseFOV))
        end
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

        GMM.Java.CamReset()
        GMM.Java.CameraScroll = 0
        GMM.Java.LastViewModelFOV = -1

        GMM.Java.SetPlayerNormal(not WantCamera__)
    end)

    timer.Simple(0, function()
        RegisterEmptyHands__()
        GMM.Java.CapturePlayerFOV()
    end)

    timer.Create("gmm_java_fov_capture_retry", 1, 15, function()
        RegisterEmptyHands__()

        if GMM.Java.CapturePlayerFOV() and GMM.Java.FovCaptured then
            timer.Remove("gmm_java_fov_capture_retry")
        end
    end)

    -- ------------------------------------------------------------------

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
            ["$model"]       = 1,
            ["$nocull"]      = 1,
            ["$nolod"]       = 1,
            ["$realwidth"]   = tostring(Texture__:Width()),
            ["$realheight"]  = tostring(Texture__:Height())
        })

        if Mat__ == nil or Mat__:IsError() then
            return nil
        end

        GMM.Java.SphereMaterial = Mat__
        GMM.Java.SphereSubMaterial = "!" .. GMM.Java.SphereMaterialName

        return Mat__
    end

    function GMM.Java.ApplySphereMaterial(Sphere__)
        if not IsValid(Sphere__) then
            return false
        end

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
        if not IsValid(Sphere__) then
            return
        end

        if not GMM.Java.SphereAutoScale then
            Sphere__:SetModelScale(GMM.Java.SphereScale or 1, 0)
            return
        end

        local BaseRadius__ = GMM.Java.SphereBaseRadius

        if BaseRadius__ == nil or BaseRadius__ <= 0 then
            return
        end

        Sphere__:SetModelScale(GMM.Java.SphereRadius / BaseRadius__, 0)
    end

    function GMM.Java.MeasureSphere(Sphere__)
        if not IsValid(Sphere__) then
            return false
        end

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

        local Radius__ = math.max(
            math.abs(Mins__.x), math.abs(Mins__.y), math.abs(Mins__.z),
            math.abs(Maxs__.x), math.abs(Maxs__.y), math.abs(Maxs__.z)
        )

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

            if GMM.Java.SphereRetries >= GMM.Java.SphereMaxRetries and not GMM.Java.SphereMissingLogged then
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
        Sphere__:SetAngles(GMM.Java.SphereAngle or SphereHomeAngle__)

        GMM.Java.SphereEntity = Sphere__
        GMM.Java.SphereBaseRadius = nil

        GMM.Java.ApplySphereMaterial(Sphere__)

        local Attempts__ = 0

        local function TryMeasure__()
            if not IsValid(Sphere__) then
                return
            end

            if GMM.Java.MeasureSphere(Sphere__) then
                return
            end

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
        if not GMM.Java.SkyboxVisible then
            return
        end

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

        local Angles__ = GMM.Java.SphereAngle

        if not isvector(Origin__) then
            Origin__ = Vector(0, 0, 0)
        end

        if not isangle(Angles__) then
            Angles__ = SphereHomeAngle__
        end

        local Render__ = GMM.Java.SphereRender

        if Render__ == nil then
            Render__ = {
                model = Sphere__:GetModel(),
                pos   = Vector(0, 0, 0),
                angle = Angle(0, 0, 0)
            }

            GMM.Java.SphereRender = Render__
        end

        Render__.model = Sphere__:GetModel()
        Render__.pos = Origin__
        Render__.angle = Angles__

        Sphere__:SetPos(Origin__)
        Sphere__:SetAngles(Angles__)

        cam.Start3D(Origin__, CameraAngles__, math.Clamp(GMM.Java.ViewFOV or 90, 1, 179),
            nil, nil, nil, nil, GMM.Java.ViewNearZ, GMM.Java.ViewFarZ)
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
        if not GMM.Java.SkyboxVisible then
            return
        end

        local W__ = math.max(math.floor(ScrW()), 1)
        local H__ = math.max(math.floor(ScrH()), 1)
        local Mat__ = GMM.Java.GetSkyboxMaterial()

        cam.Start2D()
        render.OverrideDepthEnable(true, false)
        surface.SetDrawColor(0, 0, 0, 255)
        surface.DrawRect(0, 0, W__, H__)

        if Mat__ ~= nil then
            local Color__ = GMM.Java.SkyboxColor or Color(255, 255, 255, 255)

            surface.SetMaterial(Mat__)
            surface.SetDrawColor(Color__.r, Color__.g, Color__.b, Color__.a)
            surface.DrawTexturedRectUV(0, 0, W__, H__, 0, 0, 1, 1)
        end

        render.OverrideDepthEnable(false)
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

-- ----------------------------------------------------------------------

GMM.Java.Models = {
    Cube      = 1,
    Square    = 2,
    Car       = 3,
    Teapot    = 4,
    Pear      = 5,
    Platonic  = 6,
    Statue    = 7,
    Blocky    = 8,
    Orb       = 9,
    SkySphere = 10,
    Compass   = 11,
    Sphere    = 12
}

local JavaX__ = Vector(-1, 0, 0)
local JavaY__ = Vector(0, 0, 1)
local JavaZ__ = Vector(0, -1, 0)
local MeshAxes__ = { JavaX__, JavaY__, -JavaZ__ }

local function MeshAxis__(Axis__)
    if Axis__ < 0 then
        return -MeshAxes__[-Axis__]
    end

    return MeshAxes__[Axis__]
end

local function ModelTransform__(Name__, FitScale__, Offset__, FitAxes__, Skin__, Material__)
    FitAxes__ = FitAxes__ or {3, 1, 2}

    return {
        Path = "models/woowz11/other/" .. Name__ .. ".mdl",
        Skin = Skin__,
        Material = Material__,
        FitScale = FitScale__,
        Offset = Offset__,
        Angle = MeshAxis__(FitAxes__[1]):AngleEx(MeshAxis__(FitAxes__[3])),
        Perm = {math.abs(FitAxes__[1]), math.abs(FitAxes__[2]), math.abs(FitAxes__[3])}
    }
end

local ModelInfo__ = {
    [GMM.Java.Models.Cube]      = ModelTransform__("woowzcore/cube", CubeFit__, Vector(0, 0, 0), {-3, -1, 2}),
    [GMM.Java.Models.Square]    = ModelTransform__("woowzcore/square", 32, Vector(0, 0, 0)),
    [GMM.Java.Models.Car]       = ModelTransform__("woowzcore/car", 1, Vector(-12.793, 0, -32.5247), {-2, 1, 3}),
    [GMM.Java.Models.Teapot]    = ModelTransform__("woowzcore/teapot", 0.25, Vector(0.277, -1.729, -1.2237)),
    [GMM.Java.Models.Pear]      = ModelTransform__("woowzcore/pear", 1, Vector(38.4592, -14.5518, -144.2361)),
    [GMM.Java.Models.Platonic]  = ModelTransform__("woowzcore/platonic", 0.25, Vector(-0.0004, -0.0002, 0.0001)),
    [GMM.Java.Models.Statue]    = ModelTransform__("woowzcore_statue", 39.72184972, Vector(-0.0926, 0, -35.8672)),
    [GMM.Java.Models.Blocky]    = ModelTransform__("woowzcore/blocky", 10, Vector(-102.25, -20.355, 0.05)),
    [GMM.Java.Models.Orb]       = ModelTransform__("woowzcore/orb", 0.99724976, Vector(-0.1573, -1.2517, -0.286)),
    [GMM.Java.Models.SkySphere] = ModelTransform__("skysphere", 0.5, Vector(0, 0, 0)),
    [GMM.Java.Models.Compass]   = ModelTransform__("woowzcore_compass", 20, Vector(0.1349, 0, 0)),
    [GMM.Java.Models.Sphere]    = ModelTransform__("sphere", 128, Vector(0, 0, 0), {2, 3, 1})
}

Brush__.Names = {
    "Куб.exe", "Square 2D", "Авто GT", "Чайник PRO", "Груша 98", "Platonic",
    "Статуя", "Blocky", "Orb №0", "Небо.zip", "Север GPS", "Шар BASIC"
}

do
    local function Prop__(Key__, Name__, Path__)
        local Index__ = #ModelInfo__ + 1
        GMM.Java.Models[Key__] = Index__
        Brush__.Names[Index__] = Name__
        ModelInfo__[Index__] = {
            Path = "models/" .. Path__ .. ".mdl", FitScale = CubeFit__,
            Offset = vector_origin, Angle = angle_zero, Perm = {1, 3, 2}
        }
    end

    Prop__("Barrel",       "Бочка ГОСТ",  "woowz11/barrel_metal")
    Prop__("Lid",          "Без бочки",   "woowz11/barrel_metal_lid")
    Prop__("OpenBox",      "Box 0%",      "woowz11/box_cardboard_open")
    Prop__("Neighbor",     "Сосед 2D",    "woowz11/cardboard_lifesize_person")
    Prop__("BreadBin",     "Хлеб SAFE",   "woowz11/product_metal_bread_bin")
    Prop__("Handbrake",    "Ручник",      "woowz11/product_metal_handbrake")
    Prop__("LongRing",     "Кольцо XL",   "woowz11/product_metal_ring_long")
    Prop__("BrokenStatue", "Статуя б/у",  "woowz11/other/broken_statue")
    Prop__("Briefcase",    "Дело №0",     "woowz11/other/source/briefcase001a_exploded")
    Prop__("Toilet",       "WC DELUXE",   "woowz11/other/source/toilet")
    Prop__("Skull",        "Череп HUD",   "golu/skull_hud")
    Prop__("Bird",         "Le птица",    "woowz_map/prikol/le_bird")

    Prop__("Door",         "Дверь №0",    "props_c17/door01_left")
    Prop__("TV",           "Канал -1",    "props_c17/tv_monitor01")
    Prop__("Receiver",     "Алло?",       "props_trainstation/payphone_reciever001a")
    Prop__("Watermelon",   "Арбуз HD",    "props_junk/watermelon01")
    Prop__("Egg",          "Egg PLUS",    "props_phx/misc/egg")
    Prop__("Potato",       "Картошка 3D", "props_phx/misc/potato")
    Prop__("Shoe",         "Кед LEFT",    "props_junk/shoe001a")
    Prop__("Bicycle",      "Bike б/у",    "props_junk/bicycle01a")
    Prop__("Cone",         "Конус VIP",   "props_junk/trafficcone001a")
    Prop__("Saw",          "Пила CD",     "props_junk/sawblade001a")
    Prop__("Camera",       "Камера VHS",  "maxofs2d/camera")
    Prop__("Rock",         "Камень OEM",  "props_junk/rock001a")
end

GMM.Java.ModelTransforms = ModelInfo__
GMM.Java.MaxModelScale = nil

local function ModelMeta__(Info__)
    if not Info__.Meta then
        local Meta__ = util.GetModelInfo(Info__.Path)

        if not Meta__ or not Meta__.HullMin or not Meta__.HullMax then
            return nil
        end

        Info__.Meta = { Min = Meta__.HullMin, Max = Meta__.HullMax, Skins = math.max(1, Meta__.SkinCount or 1) }
    end

    return Info__.Meta
end

local function ScaledBounds__(Scale__, Min__, Max__)
    local A__, B__ = Min__ * Scale__, Max__ * Scale__

    Min__ = Vector(math.min(A__.x, B__.x), math.min(A__.y, B__.y), math.min(A__.z, B__.z))
    Max__ = Vector(math.max(A__.x, B__.x), math.max(A__.y, B__.y), math.max(A__.z, B__.z))

    return Min__, Max__, math.max(Max__.x - Min__.x, Max__.y - Min__.y, Max__.z - Min__.z)
end

local function ScaleHull__(Ent__, Scale__, Hulls__, Material__)
    if not Hulls__ or #Hulls__ == 0 then
        return false
    end

    local Parts__ = {}

    for I__, Hull__ in ipairs(Hulls__) do
        if #Hull__ < 3 then return false end

        local Part__ = {}

        for J__, Vertex__ in ipairs(Hull__) do
            Part__[J__] = Vertex__.pos * Scale__
        end

        Parts__[I__] = Part__
    end

    return Ent__:PhysicsInitMultiConvex(Parts__, Material__)
end

-- ----------------------------------------------------------------------

do
    local Half__ = Geometry__.TileSize / 2
    local TileMax__ = Vector(Half__ + 1, Half__ + 1, Half__ + 1)
    local TileMin__ = -TileMax__
    local BoxFaces__ = {1,3,2, 2,3,4, 5,6,7, 6,8,7, 1,2,5, 2,6,5, 3,7,4, 4,7,8, 1,5,3, 3,5,7, 2,4,6, 4,8,6}

    local function ModelFaces__(Info__)
        if Info__.Faces then
            return Info__.Faces
        end

        local Faces__ = {}
        local Meshes__ = util.GetModelMeshes(Info__.Path, 0) or {}

        for _, Mesh__ in ipairs(Meshes__) do
            local Vertices__ = Mesh__.triangles or Mesh__

            for I__ = 1, #Vertices__ - 2, 3 do
                Faces__[#Faces__ + 1] = Vertices__[I__].pos
                Faces__[#Faces__ + 1] = Vertices__[I__ + 1].pos
                Faces__[#Faces__ + 1] = Vertices__[I__ + 2].pos
            end
        end

        if #Faces__ == 0 then
            local Meta__ = ModelMeta__(Info__)
            local Corners__ = {}

            for _, X__ in ipairs({Meta__.Min.x, Meta__.Max.x}) do
                for _, Y__ in ipairs({Meta__.Min.y, Meta__.Max.y}) do
                    for _, Z__ in ipairs({Meta__.Min.z, Meta__.Max.z}) do
                        Corners__[#Corners__ + 1] = Vector(X__, Y__, Z__)
                    end
                end
            end

            for I__, Corner__ in ipairs(BoxFaces__) do
                Faces__[I__] = Corners__[Corner__]
            end
        end

        Info__.Faces = Faces__
        return Faces__
    end

    local function ClipPlane__(Polygon__, Axis__, Sign__)
        local Result__ = {}
        local A__ = Polygon__[#Polygon__]
        local Da__ = Half__ - Sign__ * A__[Axis__]

        for _, B__ in ipairs(Polygon__) do
            local Db__ = Half__ - Sign__ * B__[Axis__]

            if (Da__ < 0) ~= (Db__ < 0) then
                Result__[#Result__ + 1] = A__ + (B__ - A__) * (Da__ / (Da__ - Db__))
            end

            if Db__ >= 0 then
                Result__[#Result__ + 1] = B__
            end

            A__, Da__ = B__, Db__
        end

        return Result__
    end

    local function AddFace__(List__, A__, B__, C__)
        if (B__ - A__):Cross(C__ - A__):DistToSqr(vector_origin) < 0.0001 then
            return
        end

        local I__ = #List__
        List__[I__ + 1], List__[I__ + 2], List__[I__ + 3] = A__, B__, C__
        List__[I__ + 4], List__[I__ + 5], List__[I__ + 6] = C__, B__, A__
    end

    local function ClipFace__(Piece__, A__, B__, C__)
        A__, B__, C__ = A__ - Piece__.Center, B__ - Piece__.Center, C__ - Piece__.Center

        if Inside__(A__, Half__) and Inside__(B__, Half__) and Inside__(C__, Half__) then
            AddFace__(Piece__.Faces, A__, B__, C__)
            return
        end

        local Polygon__ = {A__, B__, C__}

        for Axis__ = 1, 3 do
            Polygon__ = ClipPlane__(Polygon__, Axis__, 1)
            if #Polygon__ < 3 then return end
            Polygon__ = ClipPlane__(Polygon__, Axis__, -1)
            if #Polygon__ < 3 then return end
        end

        for I__ = 2, #Polygon__ - 1 do
            AddFace__(Piece__.Faces, Polygon__[1], Polygon__[I__], Polygon__[I__ + 1])
        end
    end

    local function TileRange__(A__, B__, C__, Offset__)
        local Start__ = math.floor((math.min(A__, B__, C__) + Offset__ + World__.Edge) / Geometry__.TileSize)
        local End__ = math.floor((math.max(A__, B__, C__) + Offset__ + World__.Edge) / Geometry__.TileSize)
        return math.max(0, Start__), math.min(3, End__)
    end

    local function CutTiles__(Data__, Info__, Pos__)
        local Vertices__ = Data__.Vertices

        if not Vertices__ then
            Vertices__ = {}

            for I__, Point__ in ipairs(ModelFaces__(Info__)) do
                local V__ = Point__ * Data__.Scale
                V__:Rotate(Data__.Angle)
                Vertices__[I__] = V__
            end

            Data__.Vertices = Vertices__
        end

        local Pieces__ = {}

        for I__ = 1, #Vertices__, 3 do
            local A__, B__, C__ = Vertices__[I__], Vertices__[I__ + 1], Vertices__[I__ + 2]
            local X1__, X2__ = TileRange__(A__.x, B__.x, C__.x, Pos__.x)
            local Y1__, Y2__ = TileRange__(A__.y, B__.y, C__.y, Pos__.y)
            local Z1__, Z2__ = TileRange__(A__.z, B__.z, C__.z, Pos__.z)

            for X__ = X1__, X2__ do
                for Y__ = Y1__, Y2__ do
                    for Z__ = Z1__, Z2__ do
                        local Index__ = 1 + X__ + Y__ * 4 + Z__ * 16
                        local Piece__ = Pieces__[Index__]

                        if not Piece__ then
                            local Center__ = Vector(X__ - 1.5, Y__ - 1.5, Z__ - 1.5) * Geometry__.TileSize
                            Piece__ = {Pos = Center__, Center = Center__ - Pos__, Faces = {}}
                            Pieces__[Index__] = Piece__
                        end

                        ClipFace__(Piece__, A__, B__, C__)
                    end
                end
            end
        end

        return Pieces__
    end

    function Geometry__.Pieces(Root__, Data__, Cell__)
        local Info__ = ModelInfo__[Data__.Model]
        local Meta__ = ModelMeta__(Info__)
        if not Meta__ then return {} end

        local Pos__ = InCell__(Data__.Position, vector_origin, Cell__)

        if not Data__.Low then
            Data__.Min, Data__.Max, Data__.Span = ScaledBounds__(Data__.Scale, Meta__.Min, Meta__.Max)
            Data__.Low, Data__.High = Root__:GetRotatedAABB(Data__.Min, Data__.Max)
        end

        local Low__, High__ = Pos__ + Data__.Low, Pos__ + Data__.High

        for Axis__ = 1, 3 do
            if Low__[Axis__] > World__.Edge or High__[Axis__] < -World__.Edge then
                return {}
            end
        end

        if Data__.Span <= Geometry__.TileSize and Inside__(Low__, World__.Edge) and Inside__(High__, World__.Edge) then
            return {[0] = {Pos = Pos__, Angle = Data__.Angle}}
        end

        return CutTiles__(Data__, Info__, Pos__)
    end

    local function SurfacePhysics__(Ent__, Faces__, Material__)
        if Ent__:PhysicsFromMesh(Faces__, Material__) then
            return true
        end

        local Hulls__ = {}

        for I__ = 1, #Faces__, 6 do
            local A__, B__, C__ = Faces__[I__], Faces__[I__ + 1], Faces__[I__ + 2]
            local N__ = (B__ - A__):Cross(C__ - A__)
            N__:Normalize()
            N__:Mul(0.25)
            Hulls__[#Hulls__ + 1] = {A__ + N__, B__ + N__, C__ + N__, A__ - N__, B__ - N__, C__ - N__}
        end

        return #Hulls__ > 0 and Ent__:PhysicsInitMultiConvex(Hulls__, Material__)
    end

    function Geometry__.Build(Ent__, Data__, Cell__, Piece__)
        local Min__, Max__ = TileMin__, TileMax__
        local Faces__ = Piece__.Faces
        Ent__:SetSolid(SOLID_VPHYSICS)

        if not Faces__ then
            Min__, Max__ = Data__.Min, Data__.Max
            local Points__ = ModelFaces__(ModelInfo__[Data__.Model])
            Faces__ = {}

            for I__ = 1, #Points__, 3 do
                AddFace__(Faces__, Points__[I__] * Data__.Scale, Points__[I__ + 1] * Data__.Scale, Points__[I__ + 2] * Data__.Scale)
            end
        end

        if #Faces__ == 0 or not SurfacePhysics__(Ent__, Faces__, "default") then
            return false
        end

        local Phys__ = Ent__:GetPhysicsObject()
        if not IsValid(Phys__) then return false end

        Ent__.GMMJavaSurface = true
        Ent__.GMMJavaCell = Cell__
        Ent__:SetSolid(SOLID_VPHYSICS)
        Ent__:SetMoveType(MOVETYPE_NONE)
        Ent__:SetCollisionBounds(Min__, Max__)
        Ent__:EnableCustomCollisions(true)
        Ent__:SetCustomCollisionCheck(true)
        Ent__:CollisionRulesChanged()
        Phys__:EnableMotion(false)

        return true
    end

    local MapPart__ = {
        Type = "anim", Base = "base_anim", PrintName = "Woowzcore",
        Spawnable = false, DisableDuplicator = true, DoNotDuplicate = true,
        PhysgunDisabled = true, m_tblToolsAllowed = {}
    }

    function MapPart__:SetupDataTables()
        self:NetworkVar("Entity", 0, "MapSource")
        self:NetworkVar("Vector", 0, "MapCell")
        self:NetworkVar("Int", 0, "MapPiece")
    end

    function MapPart__:Initialize()
        self:DrawShadow(false)

        if SERVER then
            self:SetUnFreezable(true)
            self:SetMoveType(MOVETYPE_NONE)
            self:SetSolid(SOLID_NONE)
        end
    end

    if CLIENT then
        MapPart__.RenderGroup = RENDERGROUP_OPAQUE

        function MapPart__:Draw(Flags__)
            if self.GMMJavaScene and not self.RenderOverride then
                self:DrawModel(Flags__)
            end
        end

        function MapPart__:Think()
            if self.GMMJavaSurface or self.GMMJavaScene or self:IsDormant() then return end

            local Root__ = self:GetMapSource()
            local Data__ = IsValid(Root__) and Root__.GMMJavaData
            if not Data__ then return end

            local Cell__ = self:GetMapCell()

            if not Data__.PieceCell or not SameCell__(Cell__, Data__.PieceCell) then
                Data__.PieceCell = Cell__
                Data__.Pieces = Geometry__.Pieces(Root__, Data__, Cell__)
            end

            local Piece__ = Data__.Pieces[self:GetMapPiece()]

            if Piece__ and not Geometry__.Build(self, Data__, Cell__, Piece__) then
                self:SetSolid(SOLID_NONE)
                self:SetNextClientThink(CurTime() + 1)
                return true
            end
        end
    end

    scripted_ents.Register(MapPart__, Geometry__.Class)
end

-- ----------------------------------------------------------------------

local function BrushSize__(Info__)
    local Meta__ = ModelMeta__(Info__)
    if not Meta__ then return 1 end

    local Span__ = Meta__.Max - Meta__.Min
    local Side__ = math.max(Span__.x, Span__.y, Span__.z) * CubeFit__ / Info__.FitScale
    return Side__ > Geometry__.PropLimit and GMM.Java.CubeSize / Side__ or 1
end

local function WriteBrush__(Choice__)
    net.WriteUInt(Choice__.Model, 8)
    net.WriteUInt(Choice__.Skin, 8)
    net.WriteUInt(Choice__.Material, 8)
    net.WriteBool(Choice__.Native)
end

local function ReadBrush__()
    return {
        Model = net.ReadUInt(8),
        Skin = net.ReadUInt(8),
        Material = net.ReadUInt(8),
        Native = net.ReadBool()
    }
end

if CLIENT then
    local Label__ = JavaHud__.Label
    local TabNames__ = {"01 JAVA", "02 СКЛАД", "03 TV SHOP", "Настройки мира"}
    local PageSize__ = 12
    local Ink__ = Color(241, 247, 255)
    local Dim__ = Color(164, 192, 224)
    local Back__ = Color(24, 32, 53, 250)
    local Face__ = Color(39, 52, 83)
    local Hover__ = Color(66, 84, 126)
    local Chosen__ = Color(57, 121, 172)
    local Line__ = Color(126, 164, 214)
    local Stage__ = Color(7, 10, 37)
    local GridColor__ = Color(45, 82, 161)
    local Ambient__ = Color(143, 158, 187)
    local Grid__ = {}

    for I__ = -96, 96, 12 do
        Grid__[#Grid__ + 1] = Vector(I__, -96, -48)
        Grid__[#Grid__ + 1] = Vector(I__, 96, -48)
        Grid__[#Grid__ + 1] = Vector(-96, I__, -48)
        Grid__[#Grid__ + 1] = Vector(96, I__, -48)
    end

    local function LayoutView__(View__)
        if View__.Spin or View__.Tile and View__.Tile:IsHovered() then
            View__.Orbit.y = (View__.Orbit.y + RealFrameTime() * (View__.Tile and 80 or 24)) % 360
        end

        local Eye__ = View__.Eye
        Eye__.x, Eye__.y, Eye__.z = -150 * View__.Zoom, 0, 0
        Eye__:Rotate(View__.Orbit)
    end

    local function BeforeView__(View__)
        if not View__.Tile then
            for I__ = 1, #Grid__, 2 do
                render.DrawLine(Grid__[I__], Grid__[I__ + 1], GridColor__)
            end
        end

        render.CullMode(MATERIAL_CULLMODE_NONE)
    end

    local function AfterView__()
        render.CullMode(MATERIAL_CULLMODE_CCW)
    end

    local function View__(Parent__, X__, Y__, W__, H__, S__, Tile__)
        local Panel__ = vgui.Create("DModelPanel", Parent__)
        Panel__:SetPos(X__ * S__, Y__ * S__)
        Panel__:SetSize(W__ * S__, H__ * S__)
        Panel__:SetMouseInputEnabled(not Tile__)
        Panel__:SetKeyboardInputEnabled(false)
        Panel__:SetAmbientLight(Ambient__)
        Panel__:SetFOV(Tile__ and 40 or 45)
        Panel__.Tile = Tile__ and Parent__ or nil
        Panel__.Eye = Vector()
        Panel__.Orbit = Angle(18, -145, 0)
        Panel__.Zoom = 1
        Panel__:SetCamPos(Panel__.Eye)
        Panel__:SetLookAng(Panel__.Orbit)
        Panel__.LayoutEntity = LayoutView__
        Panel__.PreDrawModel = BeforeView__
        Panel__.PostDrawModel = AfterView__
        return Panel__
    end

    local function ShowModel__(Panel__, Index__)
        if Panel__.Item == Index__ and IsValid(Panel__:GetEntity()) then return Panel__:GetEntity() end

        Panel__.Item = Index__
        Panel__:SetModel(ModelInfo__[Index__].Path)
        local Ent__ = Panel__:GetEntity()
        if not IsValid(Ent__) then return end

        local Min__, Max__ = Ent__:GetModelBounds()
        local Scale__ = 96 / math.max(math.sqrt(Min__:DistToSqr(Max__)), 0.01)
        Ent__:SetModelScale(Scale__, 0)
        Ent__:SetPos((Min__ + Max__) * (-0.5 * Scale__))
        Panel__.Orbit.p, Panel__.Orbit.y, Panel__.Zoom = 18, -145, 1
        return Ent__
    end

    local function OpenBrush__(Ply__, Weapon__, Choice__, Materials__)
        if IsValid(Brush__.Window) then Brush__.Window:Remove() end

        local S__ = math.min(ScrW() / 864, ScrH() / 648, 1.5)
        local Title__ = "!NULL / Woowzcore   " .. #ModelInfo__ .. " IN 1"
        local Selected__
        local Frame__ = vgui.Create("DFrame")
        Brush__.Window = Frame__
        Frame__:SetSize(800 * S__, 600 * S__)
        Frame__:SetTitle("")
        Frame__:ShowCloseButton(false)
        Frame__:SetDraggable(false)
        Frame__:Center()
        Frame__:MakePopup()

        function Frame__:Think()
            if not CanUseBrush__(Ply__, Weapon__) then self:Close() end
        end

        function Frame__:Paint(W__, H__)
            surface.SetDrawColor(Back__)
            surface.DrawRect(0, 0, W__, H__)
            JavaHud__.Window(W__, H__)
            Label__(Title__, 20 * S__, 22 * S__, 20 * S__, Ink__, TEXT_ALIGN_LEFT)
        end

        local function Button__(Parent__, Text__, X__, Y__, W__, H__, Click__)
            local Btn__ = vgui.Create("DButton", Parent__)
            Btn__:SetPos(X__ * S__, Y__ * S__)
            Btn__:SetSize(W__ * S__, H__ * S__)
            Btn__:SetText("")
            Btn__:SetDoubleClickingEnabled(false)
            Btn__.Caption = Text__
            Btn__.DoClick = Click__

            function Btn__:Paint(Width__, Height__)
                if self.CloseIcon and JavaHud__.CloseButton(Width__, Height__) then return end

                local Enabled__ = self:IsEnabled()
                local Active__ = self.Chosen or Enabled__ and self:IsDown()
                surface.SetDrawColor(Active__ and Chosen__ or Enabled__ and self:IsHovered() and Hover__ or Face__)
                surface.DrawRect(0, 0, Width__, Height__)
                surface.SetDrawColor(Line__)
                surface.DrawOutlinedRect(0, 0, Width__, Height__)
                Label__(self.Caption, Width__ / 2, self.View and Height__ - 14 * S__ or Height__ / 2, 14 * S__, Enabled__ and Ink__ or Dim__)
            end

            return Btn__
        end

        Button__(Frame__, "X", 731, 12, 57, 22, function() Frame__:Close() end).CloseIcon = true

        local function Pane__()
            local Area__ = vgui.Create("DPanel", Frame__)
            Area__:SetPos(36 * S__, 104 * S__)
            Area__:SetSize(728 * S__, 446 * S__)
            return Area__
        end

        local Catalog__, Settings__ = Pane__(), Pane__()
        local CanClear__ = CanClearWorld__(Ply__)

        function Settings__:Paint(W__)
            Label__("WORLD / Очистка", W__ / 2, 64 * S__, 20 * S__, Ink__)
            Label__("Твои предметы из !NULL и Sandbox", W__ / 2, 180 * S__, 14 * S__, Dim__)
            Label__("Вся сцена и предметы всех игроков", W__ / 2, 314 * S__, 14 * S__, Dim__)
            if not CanClear__ then
                Label__("Только для хоста и администраторов", W__ / 2, 338 * S__, 14 * S__, Dim__)
            end
        end

        local function Cleanup__(All__)
            if not CanUseBrush__(Ply__, Weapon__) or All__ and not CanClear__ then return end
            net.Start(NetCleanup)
            net.WriteBool(All__)
            net.SendToServer()
            Frame__:Close()
        end

        Button__(Settings__, "Очистить заспавненное", 164, 114, 400, 46, function() Cleanup__(false) end)
        Button__(Settings__, "Полная очистка мира", 164, 248, 400, 46, function() Cleanup__(true) end):SetEnabled(CanClear__)

        function Catalog__:Paint()
            Label__(Selected__, 404 * S__, 15 * S__, 16 * S__, Ink__, TEXT_ALIGN_LEFT)
            surface.SetDrawColor(Stage__)
            surface.DrawRect(404 * S__, 36 * S__, 324 * S__, 284 * S__)
        end

        local Preview__ = View__(Catalog__, 406, 38, 320, 280, S__)
        Preview__:SetCursor("sizeall")
        Preview__:SetTooltip("Тяни для поворота. Колесо: zoom.")
        Preview__.Spin = true

        local Auto__ = Button__(Catalog__, "AUTO", 578, 0, 70, 30, function(Self__)
            Preview__.Spin = not Preview__.Spin
            Self__.Chosen = Preview__.Spin
            if Preview__.Spin then
                Preview__.Orbit.p, Preview__.Zoom = 18, 1
            end
        end)
        Auto__.Chosen = true
        Auto__:SetTooltip("Автоповорот и сброс zoom")

        function Preview__:OnMousePressed(Key__)
            if Key__ ~= MOUSE_LEFT then return end
            self.Spin, Auto__.Chosen = false, false
            self.DragX, self.DragY = self:CursorPos()
            self:MouseCapture(true)
        end

        function Preview__:OnCursorMoved(X__, Y__)
            if not self.DragX then return end
            self.Orbit.y = (self.Orbit.y - (X__ - self.DragX) * 0.7 / S__) % 360
            self.Orbit.p = math.Clamp(self.Orbit.p + (Y__ - self.DragY) * 0.6 / S__, -89, 89)
            self.DragX, self.DragY = X__, Y__
        end

        function Preview__:OnMouseReleased(Key__)
            if Key__ ~= MOUSE_LEFT then return end
            self.DragX, self.DragY = nil, nil
            self:MouseCapture(false)
        end

        function Preview__:OnMouseWheeled(Delta__)
            self.Zoom = math.Clamp(self.Zoom * 0.85 ^ Delta__, 0.45, 2.5)
            return true
        end

        local Tiles__, Tabs__, Skins__ = {}, {}, 1
        local Skin__, Material__, Size__, Wire__

        local function Refresh__()
            local Ent__ = Preview__:GetEntity()
            local Path__ = Materials__[Choice__.Material]

            if IsValid(Ent__) then
                Ent__:SetSkin(Choice__.Skin)
                Ent__:SetMaterial(Wire__.Chosen and "models/wireframe" or Path__ or "")
            end

            local Name__ = Path__ and string.match(Path__, "[^/]+$") or "Родной"
            if #Name__ > 18 then Name__ = string.sub(Name__, 1, 15) .. "..." end
            Material__.Caption = "MAT: " .. Name__
            Material__:SetTooltip(Path__ or "Без замены материала")
            Skin__.Caption = "SKIN: " .. Choice__.Skin
            Skin__:SetEnabled(Skins__ > 1)
            Skin__.Prev:SetEnabled(Skins__ > 1)
            Skin__.Next:SetEnabled(Skins__ > 1)
            local Large__ = BrushSize__(ModelInfo__[Choice__.Model]) < 1
            Size__:SetEnabled(Large__)
            Size__.Caption = Large__ and not Choice__.Native and "SIZE: 64" or "SIZE: 1:1"
        end

        Wire__ = Button__(Catalog__, "X-RAY", 654, 0, 74, 30, function(Self__)
            Self__.Chosen = not Self__.Chosen
            Refresh__()
        end)
        Wire__:SetTooltip("Сетка только в просмотре")

        local function Page__(Bank__)
            for I__, Tab__ in ipairs(Tabs__) do Tab__.Chosen = I__ == Bank__ end

            local WorldPage__ = Bank__ == #TabNames__
            Settings__:SetVisible(WorldPage__)
            Catalog__:SetVisible(not WorldPage__)
            if WorldPage__ then return end

            for I__, Btn__ in ipairs(Tiles__) do
                local Index__ = (Bank__ - 1) * PageSize__ + I__
                Btn__.Item = Index__
                Btn__.Caption = Brush__.Names[Index__]
                Btn__.Chosen = Index__ == Choice__.Model
                ShowModel__(Btn__.View, Index__)
            end
        end

        local function Select__(Index__)
            if Choice__.Model ~= Index__ then Choice__.Skin = 0 end
            Choice__.Model = Index__
            Selected__ = string.format("№%02d  %s", Index__, Brush__.Names[Index__])
            Page__(math.ceil(Index__ / PageSize__))

            local Ent__ = ShowModel__(Preview__, Index__)
            Skins__ = IsValid(Ent__) and math.Clamp(Ent__:SkinCount(), 1, 256) or 1

            Choice__.Skin = Choice__.Skin % Skins__
            Refresh__()
        end

        for I__, Name__ in ipairs(TabNames__) do
            Tabs__[I__] = Button__(Frame__, Name__, 36 + (I__ - 1) * 184, 55, 176, 33, function() Page__(I__) end)
        end

        for I__ = 1, PageSize__ do
            local X__, Y__ = (I__ - 1) % 3, math.floor((I__ - 1) / 3)
            local Btn__ = Button__(Catalog__, "", X__ * 132, Y__ * 113, 128, 107, function(Self__) Select__(Self__.Item) end)
            Btn__.View = View__(Btn__, 26, 3, 76, 76, S__, true)
            Tiles__[I__] = Btn__
        end

        local function Selector__(Field__, X__, Y__, W__)
            local function Step__(Delta__)
                local Count__ = Field__ == "Skin" and Skins__ or #Materials__ + 1
                Choice__[Field__] = (Choice__[Field__] + Delta__) % Count__
                Wire__.Chosen = false
                Refresh__()
            end

            local Value__ = Button__(Catalog__, "", X__ + 34, Y__, W__ - 68, 32, function() Step__(1) end)
            Value__.Prev = Button__(Catalog__, "<", X__, Y__, 30, 32, function() Step__(-1) end)
            Value__.Next = Button__(Catalog__, ">", X__ + W__ - 30, Y__, 30, 32, function() Step__(1) end)
            Value__.OnMouseWheeled = function(_, Delta__) Step__(-Delta__) return true end
            return Value__
        end

        Material__ = Selector__("Material", 404, 328, 324)
        Skin__ = Selector__("Skin", 404, 366, 198)
        Size__ = Button__(Catalog__, "", 608, 366, 120, 32, function()
            Choice__.Native = not Choice__.Native
            Refresh__()
        end)
        Size__:SetTooltip("Крупные объекты: размер кисти или исходный масштаб")

        Button__(Catalog__, "???", 404, 406, 70, 40, function()
            Select__((Choice__.Model - 1 + math.random(1, #ModelInfo__ - 1)) % #ModelInfo__ + 1)
        end):SetTooltip("Случайная вещь")

        local function Apply__()
            if CanUseBrush__(Ply__, Weapon__) then
                net.Start(NetBrush)
                WriteBrush__(Choice__)
                net.SendToServer()
            end

            Frame__:Close()
        end

        Button__(Catalog__, "ЗАБРАТЬ / OK", 480, 406, 248, 40, Apply__).Chosen = true

        function Frame__:OnKeyCodePressed(Key__)
            if Key__ == KEY_ESCAPE then self:Close() end
            if Key__ == KEY_ENTER and Catalog__:IsVisible() then Apply__() end
        end

        Select__(Choice__.Model)
    end

    net.Receive(NetBrush, function()
        local Ply__ = LocalPlayer()
        local Weapon__ = IsValid(Ply__) and Ply__:GetActiveWeapon()
        if not CanUseBrush__(Ply__, Weapon__) then return end

        local Choice__, Materials__ = ReadBrush__(), {}
        for I__ = 1, net.ReadUInt(8) do Materials__[I__] = net.ReadString() end
        OpenBrush__(Ply__, Weapon__, Choice__, Materials__)
    end)
end

-- ----------------------------------------------------------------------

if CLIENT then
    local SceneData__ = {}
    local WorldMax__ = Vector(World__.Edge, World__.Edge, World__.Edge)
    local WorldMin__ = -WorldMax__
    local SunAxis__ = 1 / math.sqrt(2)
    local SunDirection__ = Vector(0, -SunAxis__, -SunAxis__)
    local SceneLights__ = {
        {
            type = MATERIAL_LIGHT_DIRECTIONAL,
            color = Vector(255, 255, 236) * (0.45 / (255 * SunAxis__)),
            dir = SunDirection__
        }
    }

    hook.Add("PreRender", "gmm_java_scene_sun", function()
        local Phase__ = CurTime() * (62.5 / 50)
        SunDirection__.x = -math.sin(Phase__) * SunAxis__
        SunDirection__.y = -math.cos(Phase__) * SunAxis__
    end)

    local function DrawBothSides__(Ent__, Flags__)
        render.CullMode(MATERIAL_CULLMODE_NONE)
        Ent__:DrawModel(Flags__)
        render.CullMode(MATERIAL_CULLMODE_CCW)
    end

    local function DrawSceneProp__(Ent__, Flags__)
        render.SuppressEngineLighting(true)
        render.ResetModelLighting(198 * 0.3 / 255, 221 * 0.3 / 255, 0.3)
        render.SetLocalModelLights(SceneLights__)

        DrawBothSides__(Ent__, Flags__)

        render.SetLocalModelLights()
        render.ResetModelLighting(1, 1, 1)
        render.SuppressEngineLighting(false)
    end

    local function SkipLocalDraw__() end

    local function UpdateRenderSpace__(Ent__, ViewCell__)
        local Data__ = Ent__.GMMJavaData
        local Cell__ = Ent__.GMMJavaCell or vector_origin
        local Parked__ = Data__ and Data__.Remote
        local Translated__ = Parked__ or not SameCell__(Cell__, ViewCell__)

        if Translated__ then
            if Parked__ then
                if Data__.ViewCell ~= ViewCell__ then
                    Data__.ViewCell = ViewCell__
                    Ent__:SetRenderOrigin(InCell__(Data__.Position, vector_origin, ViewCell__))
                    Ent__:SetRenderAngles(Data__.Angle)
                end
            else
                Ent__:SetRenderOrigin(InCell__(Ent__:GetNetworkOrigin(), Cell__, ViewCell__))

                if Data__ then
                    Ent__:SetRenderAngles(nil)
                end
            end

            if not Data__ then
                Ent__.GMMJavaBounds = Ent__.GMMJavaBounds or {Ent__:GetRenderBounds()}
                Ent__:SetRenderBoundsWS(WorldMin__, WorldMax__)
            end

            Ent__.GMMJavaTranslated = true
        elseif Ent__.GMMJavaTranslated then
            Ent__:SetRenderOrigin(nil)

            if Data__ then
                Ent__:SetRenderAngles(nil)
            end

            local Bounds__ = Ent__.GMMJavaBounds

            if Bounds__ then
                Ent__:SetRenderBounds(Bounds__[1], Bounds__[2])
                Ent__.GMMJavaBounds = nil
            end

            Ent__.GMMJavaTranslated = nil
        end

        if Data__ then
            local Manual__ = Translated__

            if Ent__.GMMJavaManual ~= Manual__ then
                Ent__.GMMJavaManual = Manual__
                Ent__.RenderOverride = Manual__ and SkipLocalDraw__ or DrawSceneProp__
            end
        end
    end

    hook.Add("EntityNetworkedVarChanged", "gmm_java_world_cell", function(Ent__, Key__, _, Value__)
        if Key__ == World__.Key and isvector(Value__) and IsValid(Ent__) then
            SetCell__(Ent__, Value__)
        end
    end)

    hook.Add("PreRender", "gmm_java_world_view", function()
        local Ply__ = LocalPlayer()

        if not IsValid(Ply__) then
            return
        end

        local ViewCell__ = Ply__.GMMJavaCell or vector_origin

        for Ent__ in pairs(World__.Objects) do
            if Ent__ ~= Ply__ and IsValid(Ent__) then
                UpdateRenderSpace__(Ent__, ViewCell__)
            end
        end
    end)

    hook.Add("PostDrawOpaqueRenderables", "gmm_java_scene_distant", function(Depth__, _, Sky3D__)
        if Depth__ or Sky3D__ then
            return
        end

        for Ent__ in pairs(World__.Objects) do
            if IsValid(Ent__) and Ent__.GMMJavaManual and not Ent__:GetNoDraw() then
                Ent__:SetupBones()
                Ent__.RenderOverride = nil
                DrawSceneProp__(Ent__, STUDIO_RENDER)
                Ent__.RenderOverride = SkipLocalDraw__
            end
        end
    end)

    local function BindSceneProp__(Ent__)
        if not IsValid(Ent__) then
            return
        end

        local Class__ = Ent__:GetClass()
        local Static__ = Class__ == Geometry__.Class
        local Cell__ = not Static__ and Ent__:GetNW2Var(World__.Key)

        if isvector(Cell__) then
            SetCell__(Ent__, Cell__)
        end

        local Data__ = SceneData__[Ent__:EntIndex()]

        if Data__ == nil or Ent__:GetCreationID() ~= Data__.CreationID or not (Static__ or Class__ == "prop_physics") then
            if string.sub(Class__, 1, 5) == "prop_" and not Ent__.RenderOverride then
                Ent__.RenderOverride = DrawBothSides__
            end

            return
        end

        if Ent__:GetModel() ~= ModelInfo__[Data__.Model].Path then
            return
        end

        Ent__.GMMJavaScene = true
        Ent__.GMMJavaModel = Data__.Model
        Ent__.GMMJavaData = Data__
        Data__.Static = Static__
        World__.Objects[Ent__] = true

        local Scale__ = Data__.Scale
        local Uniform__ = Ent__:GetModelScale()

        if not Static__ and Uniform__ ~= Data__.Uniform then
            Ent__:SetModelScale(Data__.Uniform, 0)
            Uniform__ = Ent__:GetModelScale()
        end

        local CustomScale__ = Scale__.x ~= Uniform__ or Scale__.y ~= Uniform__ or Scale__.z ~= Uniform__

        if CustomScale__ then
            local Mat__ = Matrix()
            Mat__:Scale(Scale__ / Uniform__)
            Ent__:EnableMatrix("RenderMultiply", Mat__)

            local Min__, Max__ = ScaledBounds__(Scale__, Ent__:GetModelBounds())
            Ent__:SetRenderBounds(Min__, Max__)
        end

        Data__.ViewCell = nil
        Ent__.GMMJavaManual = nil
        local Ply__ = LocalPlayer()
        UpdateRenderSpace__(Ent__, IsValid(Ply__) and Ply__.GMMJavaCell or vector_origin)
    end

    local function ReadSceneObject__(Index__, CreationID__, Model__)
        if Model__ == 0 then
            if SceneData__[Index__] and SceneData__[Index__].CreationID == CreationID__ then
                SceneData__[Index__] = nil
            end

            return
        end

        local Uniform__ = net.ReadFloat()
        local Scale__ = Vector(net.ReadFloat(), net.ReadFloat(), net.ReadFloat())
        local Data__ = {
            CreationID = CreationID__,
            Model = Model__,
            Uniform = Uniform__,
            Scale = Scale__,
            Remote = net.ReadBool()
        }

        if Data__.Remote then
            Data__.Position = Vector(net.ReadFloat(), net.ReadFloat(), net.ReadFloat())
            Data__.Angle = Angle(net.ReadFloat(), net.ReadFloat(), net.ReadFloat())
        end

        SceneData__[Index__] = Data__
        BindSceneProp__(Entity(Index__))
    end

    net.Receive(NetScene, function()
        if net.ReadBool() then
            SceneData__ = {}
        end

        for I__ = 1, net.ReadUInt(16) do
            ReadSceneObject__(net.ReadUInt(16), net.ReadUInt(24), net.ReadUInt(8))
        end
    end)

    hook.Add("NetworkEntityCreated", "gmm_java_scene_network", BindSceneProp__)

    hook.Add("NotifyShouldTransmit", "gmm_java_scene_transmit", function(Ent__, Transmit__)
        if Transmit__ then
            BindSceneProp__(Ent__)
        elseif Ent__.GMMJavaSurface then
            Ent__:PhysicsDestroy()
            Ent__:SetSolid(SOLID_NONE)
            Ent__.GMMJavaSurface = nil
            Ent__.GMMJavaCell = nil
            Ent__:CollisionRulesChanged()
        end
    end)

    hook.Add("InitPostEntity", "gmm_java_scene_request", function()
        net.Start(NetSceneRequest)
        net.SendToServer()
    end)
end

-- ----------------------------------------------------------------------

if SERVER then
    util.AddNetworkString(NetScene)
    util.AddNetworkString(NetSceneRequest)
    util.AddNetworkString(NetBrush)
    util.AddNetworkString(NetCleanup)

    GMM.Java.SceneObjects = GMM.Java.SceneObjects or {}

    local PhysicsBase__

    for _, Info__ in ipairs(ModelInfo__) do
        util.PrecacheModel(Info__.Path)
        Info__.HasPhysics = util.IsValidProp(Info__.Path)

        if Info__.HasPhysics and PhysicsBase__ == nil then
            PhysicsBase__ = Info__.Path
        end
    end

    if PhysicsBase__ == nil then
        PhysicsBase__ = "models/hunter/blocks/cube1x1x1.mdl"
        util.PrecacheModel(PhysicsBase__)
    end

    local function ObjectTransform__(Info__, Pos__, Size__, Rotation__)
        if Size__ == nil then
            Size__ = 1
        end

        if isnumber(Size__) then
            Size__ = Vector(Size__, Size__, Size__)
        end

        if not isvector(Size__) or Size__.x == 0 or Size__.y == 0 or Size__.z == 0 then
            return nil
        end

        local WorldUnit__ = GMM.Java.CubeSize
        local Unit__ = WorldUnit__ * 0.5 / Info__.FitScale
        local Uniform__ = Unit__ * math.abs(Size__.x * Size__.y * Size__.z) ^ (1 / 3)
        local Limit__ = GMM.Java.MaxModelScale

        if Limit__ ~= nil and Limit__ > 0 and Uniform__ > Limit__ then
            Unit__ = Unit__ * Limit__ / Uniform__
            Uniform__ = Limit__
        end

        local Perm__ = Info__.Perm
        local Scale__ = Vector(Size__[Perm__[1]], Size__[Perm__[2]], Size__[Perm__[3]]) * Unit__
        local Angles__ = Angle(Info__.Angle.p, Info__.Angle.y, Info__.Angle.r)

        if isvector(Rotation__) then
            Angles__:RotateAroundAxis(JavaZ__, -Rotation__.z)
            Angles__:RotateAroundAxis(JavaY__, -Rotation__.y)
            Angles__:RotateAroundAxis(JavaX__, -Rotation__.x)
        end

        local Offset__ = Info__.Offset * Scale__
        Offset__:Rotate(Angles__)

        return {
            Position = Vector(-Pos__.x, -Pos__.z, Pos__.y) * WorldUnit__ - Offset__,
            Angle = Angles__,
            Scale = Scale__,
            Uniform = Uniform__
        }
    end

    local function FreezeObject__(Ent__, Data__)
        local Min__, Max__ = ScaledBounds__(Data__.Scale, Ent__:GetModelBounds())
        local Car__ = Data__.Model == GMM.Java.Models.Car
        local Phys__ = Ent__:GetPhysicsObject()
        local Native__ = Data__.Scale.x == 1 and Data__.Scale.y == 1 and Data__.Scale.z == 1
        local Built__ = IsValid(Phys__) and (Native__ or ScaleHull__(Ent__, Data__.Scale, Phys__:GetMeshConvexes(), Phys__:GetMaterial()))

        if not Built__ then
            if Data__.Model == GMM.Java.Models.Sphere and math.abs(Data__.Scale.x) == math.abs(Data__.Scale.y)
                    and math.abs(Data__.Scale.x) == math.abs(Data__.Scale.z) then
                Ent__:PhysicsInitSphere(Max__.x)
            else
                Ent__:PhysicsInitBox(Min__, Max__, Car__ and "metal" or "default")
            end
        end

        Phys__ = Ent__:GetPhysicsObject()

        if not IsValid(Phys__) then
            return false
        end

        Ent__:SetCollisionBounds(Min__ / Data__.Uniform, Max__ / Data__.Uniform)
        Ent__:SetModelScale(Data__.Uniform, 0)
        Ent__:SetSolid(SOLID_VPHYSICS)
        Ent__:SetMoveType(MOVETYPE_VPHYSICS)
        Ent__:EnableCustomCollisions(true)
        Ent__:SetAngles(Data__.Angle)

        if Car__ then
            Phys__:SetMass(1200)
            Phys__:EnableDrag(false)
            Ent__:DrawShadow(false)
        end

        Phys__:EnableMotion(false)
        return true
    end

    local Pending__ = {}

    local function PruneScene__()
        local List__ = GMM.Java.SceneObjects

        for I__ = #List__, 1, -1 do
            if List__[I__].Removed or not IsValid(List__[I__].Ent) or List__[I__].Ent:IsMarkedForDeletion() then
                table.remove(List__, I__)
            end
        end
    end

    local function WriteSceneObject__(Data__)
        local Ent__ = Data__.Ent
        net.WriteUInt(Data__.Index or Ent__:EntIndex(), 16)
        net.WriteUInt(Data__.CreationID or Ent__:GetCreationID(), 24)

        if Data__.Removed or not IsValid(Ent__) or Ent__:IsMarkedForDeletion() then
            net.WriteUInt(0, 8)
            return
        end

        net.WriteUInt(Data__.Model, 8)
        net.WriteFloat(Data__.Uniform)
        net.WriteFloat(Data__.Scale.x)
        net.WriteFloat(Data__.Scale.y)
        net.WriteFloat(Data__.Scale.z)
        net.WriteBool(Data__.Remote)

        if Data__.Remote then
            net.WriteFloat(Data__.Position.x)
            net.WriteFloat(Data__.Position.y)
            net.WriteFloat(Data__.Position.z)
            net.WriteFloat(Data__.Angle.p)
            net.WriteFloat(Data__.Angle.y)
            net.WriteFloat(Data__.Angle.r)
        end
    end

    local function SendObjects__(List__, Ply__, Full__)
        for Start__ = 1, math.max(1, #List__), 512 do
            local Last__ = math.min(#List__, Start__ + 511)
            net.Start(NetScene)
            net.WriteBool(Full__ and Start__ == 1)
            net.WriteUInt(Last__ - Start__ + 1, 16)

            for I__ = Start__, Last__ do
                WriteSceneObject__(List__[I__])
            end

            if Ply__ == nil then
                net.Broadcast()
            else
                net.Send(Ply__)
            end
        end
    end

    function GMM.Java.SendScene(Ply__)
        PruneScene__()
        SendObjects__(GMM.Java.SceneObjects, Ply__, true)
    end

    local function FlushChanges__()
        if Pending__.Prune then
            PruneScene__()
        end

        for _, Data__ in ipairs(Pending__) do
            Data__.Queued = nil
        end

        SendObjects__(Pending__, nil, false)
        Pending__ = {}
    end

    local function QueueSceneSync__(Data__)
        if not Data__.Queued then
            Data__.Queued = true
            Pending__[#Pending__ + 1] = Data__
        end

        if not timer.Exists("gmm_java_scene_sync") then
            timer.Create("gmm_java_scene_sync", 0, 1, FlushChanges__)
        end
    end

    -- ----------------------------------------------------------------------

    local function NearestCell__(Pos__)
        return Vector(
            math.floor(Pos__.x / World__.Step + 0.5),
            math.floor(Pos__.y / World__.Step + 0.5),
            math.floor(Pos__.z / World__.Step + 0.5)
        )
    end

    local function ObjectSpace__(Pos__, Cell__, Players__, Holder__)
        local BestCell__, BestPos__, BestDist__

        for I__ = 1, math.max(1, #Players__) do
            local Ply__ = Players__[I__]
            local Target__ = Ply__ and Ply__.GMMJavaCell or vector_origin
            local Relative__ = InCell__(Pos__, Cell__, Target__)

            if Inside__(Relative__, World__.Edge) then
                if #Players__ <= 1 or Ply__ == Holder__ then
                    return Target__, Relative__, false
                end

                local Dist__ = Relative__:DistToSqr(Ply__:GetPos())

                if BestDist__ == nil or Dist__ < BestDist__ then
                    BestCell__, BestPos__, BestDist__ = Target__, Relative__, Dist__
                end
            end
        end

        if BestCell__ ~= nil then
            return BestCell__, BestPos__, false
        end

        local Offset__ = NearestCell__(Pos__)
        return Cell__ + Offset__, Pos__ - Offset__ * World__.Step, true
    end

    local function ActiveCells__(Players__)
        local Cells__ = {}

        for I__ = 1, math.max(1, #Players__) do
            local Cell__ = Players__[I__] and Players__[I__].GMMJavaCell or vector_origin
            Cells__[Cell__.x .. ":" .. Cell__.y .. ":" .. Cell__.z] = Cell__
        end

        return Cells__
    end

    local function SpawnSurface__(Data__, Cell__, Index__, Piece__)
        local Ent__ = ents.Create(Geometry__.Class)
        if not IsValid(Ent__) then return end

        Ent__.GMMJavaKeep = true
        Ent__:SetModel(ModelInfo__[Data__.Model].Path)
        Ent__:SetPos(Piece__.Pos)
        Ent__:SetAngles(Piece__.Angle or angle_zero)
        Ent__:Spawn()
        Ent__:Activate()
        Ent__:SetMapSource(Data__.Ent)
        Ent__:SetMapCell(Cell__)
        Ent__:SetMapPiece(Index__)
        Ent__:AddEFlags(EFL_IN_SKYBOX)

        if not Geometry__.Build(Ent__, Data__, Cell__, Piece__) then
            Ent__:Remove()
            return
        end

        return Ent__
    end

    local function RefreshSurfaces__(Data__, Cells__, Players__)
        local Surfaces__ = Data__.Surfaces

        for Key__, List__ in pairs(Surfaces__) do
            if not Cells__[Key__] then
                for _, Ent__ in ipairs(List__) do
                    if IsValid(Ent__) then Ent__:Remove() end
                end

                Surfaces__[Key__] = nil
            end
        end

        for Key__, Cell__ in pairs(Cells__) do
            local List__ = Surfaces__[Key__]

            if not List__ then
                List__ = {}
                Surfaces__[Key__] = List__

                for Index__, Piece__ in pairs(Geometry__.Pieces(Data__.Ent, Data__, Cell__)) do
                    if not Piece__.Faces or #Piece__.Faces > 0 then
                        List__[#List__ + 1] = SpawnSurface__(Data__, Cell__, Index__, Piece__)
                    end
                end
            end

            for _, Ent__ in ipairs(List__) do
                if IsValid(Ent__) then
                    for _, Ply__ in ipairs(Players__) do
                        Ent__:SetPreventTransmit(Ply__, not SameCell__(Cell__, Ply__.GMMJavaCell or vector_origin))
                    end
                end
            end
        end
    end

    local function RemoveSceneObject__(_, Data__)
        if Data__.Surfaces then
            RefreshSurfaces__(Data__, {})
        end

        Data__.Removed = true
        Pending__.Prune = true
        QueueSceneSync__(Data__)
    end

    local function ParkObject__(Ent__, Data__)
        local State__ = {
            Solid = Ent__:IsSolid(),
            Shadow = not Ent__:IsEffectActive(EF_NOSHADOW),
            Move = Ent__:GetMoveType()
        }

        Data__.Parked = State__
        Ent__:SetNotSolid(true)
        Ent__:DrawShadow(false)

        if State__.Move ~= MOVETYPE_VPHYSICS then
            Ent__:SetMoveType(MOVETYPE_NONE)
        end

        for I__ = 0, Ent__:GetPhysicsObjectCount() - 1 do
            local Phys__ = Ent__:GetPhysicsObjectNum(I__)

            if IsValid(Phys__) then
                local Body__ = { Motion = Phys__:IsMotionEnabled(), Collisions = Phys__:IsCollisionEnabled() }
                State__[I__] = Body__

                if Body__.Motion then
                    Body__.Velocity = Phys__:GetVelocity()
                    Body__.Spin = Phys__:GetAngleVelocity()
                    Phys__:EnableMotion(false)
                end

                Phys__:EnableCollisions(false)
            end
        end
    end

    local function ResumeObject__(Ent__, Data__)
        local State__ = Data__.Parked
        Data__.Parked = nil

        Ent__:SetNotSolid(not State__.Solid)
        Ent__:DrawShadow(State__.Shadow)

        if State__.Move ~= MOVETYPE_VPHYSICS then
            Ent__:SetMoveType(State__.Move)
        end

        for I__ = 0, Ent__:GetPhysicsObjectCount() - 1 do
            local Body__ = State__[I__]
            local Phys__ = Ent__:GetPhysicsObjectNum(I__)

            if Body__ and IsValid(Phys__) then
                Phys__:EnableCollisions(Body__.Collisions)

                if Body__.Motion then
                    Phys__:EnableMotion(true)
                    Phys__:SetVelocity(Body__.Velocity)
                    Phys__:SetAngleVelocity(Body__.Spin)
                    Phys__:Wake()
                end
            end
        end
    end

    local function TrackObject__(Ent__, Cell__, Data__)
        World__.Objects[Ent__] = Data__
        Ent__:AddEFlags(EFL_IN_SKYBOX)
        SetCell__(Ent__, Cell__)

        if Data__.Remote then
            ParkObject__(Ent__, Data__)
        end
    end

    local function MoveObject__(Ent__, Pos__, Target__)
        local Count__ = Ent__:GetPhysicsObjectCount()

        if Count__ <= 1 then
            Ent__:SetPos(Target__)
            return
        end

        local Delta__ = Target__ - Pos__

        for I__ = 0, Count__ - 1 do
            local Phys__ = Ent__:GetPhysicsObjectNum(I__)

            if IsValid(Phys__) then
                Phys__:SetPos(Phys__:GetPos() + Delta__, true)
            end
        end
    end

    local function UpdateObjectSpace__(Ent__, Data__, Players__)
        local Cell__ = Ent__.GMMJavaCell
        local Pos__ = Ent__:GetPos()
        local Target__, Relative__, Remote__ = ObjectSpace__(Pos__, Cell__, Players__, Data__.Holder)

        if Remote__ and not Data__.Remote then
            Data__.Position = InCell__(Pos__, Cell__, vector_origin)
            Data__.Angle = Ent__:GetAngles()
            ParkObject__(Ent__, Data__)
        end

        if not SameCell__(Cell__, Target__) then
            SetCell__(Ent__, Target__)
            MoveObject__(Ent__, Pos__, Relative__)
        end

        if Remote__ ~= Data__.Remote then
            if not Remote__ then
                ResumeObject__(Ent__, Data__)
            end

            Data__.Remote = Remote__

            if Ent__.GMMJavaScene then
                QueueSceneSync__(Data__)
            end
        end
    end

    local function ShiftPlayers__(Players__)
        local Changed__ = false

        for I__ = 1, #Players__ do
            local Ply__ = Players__[I__]

            if Ply__:Alive() and not Ply__:InVehicle() then
                local Pos__ = Ply__:GetPos()
                local Cell__ = Ply__.GMMJavaCell or vector_origin
                local Target__ = Cell__

                if not Inside__(Pos__, World__.Shift) then
                    Target__ = Cell__ + NearestCell__(Pos__)
                end

                for J__ = 1, I__ - 1 do
                    local Other__ = Players__[J__]
                    local Nearby__ = Other__.GMMJavaCell

                    if Nearby__ and not SameCell__(Nearby__, Target__) then
                        local Relative__ = InCell__(Pos__, Cell__, Nearby__)

                        if Inside__(Relative__, World__.Shift) and Relative__:DistToSqr(Other__:GetPos()) < 3072 * 3072 then
                            Target__ = Nearby__
                            break
                        end
                    end
                end

                if not SameCell__(Cell__, Target__) then
                    Ply__:SetPos(InCell__(Pos__, Cell__, Target__))
                    Changed__ = true
                end

                SetCell__(Ply__, Target__)
            end
        end

        return Changed__
    end

    hook.Add("Tick", "gmm_java_world_shift", function()
        local Players__ = player.GetAll()
        local Refresh__ = ShiftPlayers__(Players__) or World__.RefreshAt == 0
        local Now__ = CurTime()

        if not Refresh__ and Now__ < World__.RefreshAt then
            return
        end

        World__.RefreshAt = Now__ + 0.1
        local Cells__ = Refresh__ and ActiveCells__(Players__)

        for Ent__, Data__ in pairs(World__.Objects) do
            if not IsValid(Ent__) or Ent__:IsMarkedForDeletion() then
                World__.Objects[Ent__] = nil
            elseif Data__.Static then
                if Refresh__ then
                    RefreshSurfaces__(Data__, Cells__, Players__)
                end
            elseif Refresh__ or not Data__.Remote then
                local Parent__ = Ent__:GetParent()

                if IsValid(Parent__) then
                    SetCell__(Ent__, Parent__.GMMJavaCell or vector_origin)
                else
                    UpdateObjectSpace__(Ent__, Data__, Players__)
                end
            end
        end
    end)

    local function TrackSpawn__(Ply__, ModelOrEnt__, Spawned__)
        local Ent__ = Spawned__ or ModelOrEnt__

        if IsValid(Ply__) and IsValid(Ent__) and not World__.Objects[Ent__] then
            if not IsValid(Ent__:GetCreator()) then Ent__:SetCreator(Ply__) end
            TrackObject__(Ent__, Ply__.GMMJavaCell or vector_origin, {Remote = false})
        end
    end

    for _, Name__ in ipairs({"Prop", "Ragdoll", "NPC", "SENT", "Vehicle", "Effect"}) do
        hook.Add("PlayerSpawned" .. Name__, "gmm_java_world_spawn_" .. string.lower(Name__), TrackSpawn__)
    end

    hook.Add("OnPhysgunPickup", "gmm_java_world_hold", function(Ply__, Ent__)
        local Data__ = World__.Objects[Ent__]

        if Data__ then
            Data__.Holder = Ply__
        end
    end)

    hook.Add("PhysgunDrop", "gmm_java_world_drop", function(_, Ent__)
        local Data__ = World__.Objects[Ent__]

        if Data__ then
            Data__.Holder = nil
        end
    end)

    -- ----------------------------------------------------------------------

    local function ApplyAppearance__(Ent__, Info__, Skin__, Material__)
        if Material__ == nil and (isstring(Skin__) or istable(Skin__)) then
            Material__, Skin__ = Skin__, nil
        end

        Skin__ = Skin__ or Info__.Skin
        Material__ = Material__ or Info__.Material

        if isnumber(Skin__) and Skin__ >= 0 and Skin__ % 1 == 0 and Skin__ < Ent__:SkinCount() then
            Ent__:SetSkin(Skin__)
        end

        if isstring(Material__) then
            Ent__:SetMaterial(Material__)
        elseif istable(Material__) then
            for Slot__, Path__ in pairs(Material__) do
                if isnumber(Slot__) and Slot__ >= 0 and Slot__ < 32 and Slot__ % 1 == 0 and isstring(Path__) then
                    Ent__:SetSubMaterial(Slot__, Path__)
                end
            end
        end
    end

    local function SpawnSceneObject__(Model__, Data__, Skin__, Material__)
        local Info__ = ModelInfo__[Model__]
        local Meta__ = ModelMeta__(Info__)

        if not Data__ or not Meta__ then
            return nil
        end

        local _, _, Span__ = ScaledBounds__(Data__.Scale, Meta__.Min, Meta__.Max)
        local Static__ = Span__ > Geometry__.PropLimit and Model__ ~= GMM.Java.Models.Car and Model__ ~= GMM.Java.Models.Teapot
        local Ent__ = ents.Create(Static__ and Geometry__.Class or "prop_physics")

        if not IsValid(Ent__) then
            return nil
        end

        local Players__ = player.GetAll()
        local Cell__, LocalPos__, Remote__ = ObjectSpace__(Data__.Position, vector_origin, Players__)
        Data__.Ent = Ent__
        Data__.Model = Model__
        Data__.Static = Static__
        Data__.Remote = Static__ or Remote__
        Ent__.GMMJavaScene = true
        Ent__.GMMJavaKeep = true
        Ent__.GMMJavaModel = Model__
        Ent__.GMMJavaData = Data__
        Ent__:SetModel((Static__ or Info__.HasPhysics) and Info__.Path or PhysicsBase__)

        Ent__:SetPos(LocalPos__)
        Ent__:SetAngles(Data__.Angle)
        Ent__:Spawn()

        if not IsValid(Ent__) or Ent__:IsMarkedForDeletion() then
            return nil
        end

        Ent__:Activate()

        if Static__ then
            Data__.Surfaces = {}
            Ent__:AddEFlags(EFL_IN_SKYBOX)
            World__.Objects[Ent__] = Data__
            RefreshSurfaces__(Data__, ActiveCells__(Players__), Players__)
        else
            if not Info__.HasPhysics then
                Ent__:SetModel(Info__.Path)
                Ent__:PhysicsDestroy()
            end

            if not FreezeObject__(Ent__, Data__) then
                Ent__:Remove()
                return nil
            end

            TrackObject__(Ent__, Cell__, Data__)
        end

        ApplyAppearance__(Ent__, Info__, Skin__, Material__)
        Data__.Index = Ent__:EntIndex()
        Data__.CreationID = Ent__:GetCreationID()
        Ent__:CallOnRemove("gmm_java_scene_sync", RemoveSceneObject__, Data__)
        GMM.Java.SceneObjects[#GMM.Java.SceneObjects + 1] = Data__
        QueueSceneSync__(Data__)

        return Ent__
    end

    function GMM.Java.SpawnObject(Model__, Pos__, Size__, Rotation__, Skin__, Material__)
        local Info__ = ModelInfo__[Model__]

        if not Info__ or not isvector(Pos__) then
            return nil
        end

        return SpawnSceneObject__(Model__, ObjectTransform__(Info__, Pos__, Size__, Rotation__), Skin__, Material__)
    end

    -- ----------------------------------------------------------------------

    local DefaultBrush__ = { Model = GMM.Java.Models.Cube, Skin = 0, Material = 0, Native = false }
    local Materials__ = {}

    local function LoadMaterials__()
        local Seen__ = {}

        local function Add__(Path__)
            if not isstring(Path__) or Path__ == "" or #Materials__ >= 255 then return end
            Path__ = string.lower(string.gsub(Path__, "\\", "/"))
            Path__ = string.gsub(Path__, "%.vmt$", "")

            if not Seen__[Path__] and file.Exists("materials/" .. Path__ .. ".vmt", "GAME") then
                Seen__[Path__] = true
                Materials__[#Materials__ + 1] = Path__
            end
        end

        local Cube__ = ModelInfo__[GMM.Java.Models.Cube]
        local Meta__ = ModelMeta__(Cube__)

        if Meta__ then
            for Skin__ = 0, math.min(Meta__.Skins, 256) - 1 do
                for _, Mesh__ in ipairs(util.GetModelMeshes(Cube__.Path, 0, 0, Skin__) or {}) do
                    Add__(Mesh__.material)
                end
            end
        end

        Add__(HudPath__ .. "test8")
        Add__("models/debug/debugwhite")
        Add__("models/wireframe")
        Add__("models/shiny")
    end

    function Brush__.Open(Ply__)
        if #Materials__ == 0 then LoadMaterials__() end

        net.Start(NetBrush)
        WriteBrush__(Ply__.GMMJavaBrush or DefaultBrush__)
        net.WriteUInt(#Materials__, 8)

        for _, Path__ in ipairs(Materials__) do
            net.WriteString(Path__)
        end

        net.Send(Ply__)
    end

    net.Receive(NetBrush, function(_, Ply__)
        if not IsValid(Ply__) or not CanUseBrush__(Ply__, Ply__:GetActiveWeapon()) then return end

        local Choice__ = ReadBrush__()
        local Info__ = ModelInfo__[Choice__.Model]
        local Meta__ = Info__ and ModelMeta__(Info__)

        if Meta__ and Choice__.Skin < Meta__.Skins and Choice__.Material <= #Materials__ then
            Ply__.GMMJavaBrush = Choice__
        end
    end)

    function Brush__.Finish(Weapon__)
        local Stroke__ = Weapon__.GMMJavaStroke
        Weapon__.GMMJavaStroke = nil

        if not Stroke__ or not IsValid(Stroke__.Owner) or #Stroke__ == 0 then return end

        undo.Create("!NULL")
        undo.SetPlayer(Stroke__.Owner)

        for _, Ent__ in ipairs(Stroke__) do
            if IsValid(Ent__) then undo.AddEntity(Ent__) end
        end

        undo.Finish("!NULL")
    end

    function Brush__.Place(Weapon__)
        local Stroke__ = Weapon__.GMMJavaStroke
        local Ply__ = Stroke__.Owner
        local Choice__ = Ply__.GMMJavaBrush or DefaultBrush__
        local Info__ = ModelInfo__[Choice__.Model]

        if hook.Run("PlayerSpawnProp", Ply__, Info__.Path) == false then
            Brush__.Finish(Weapon__)
            return
        end

        local Size__ = Choice__.Native and 1 or BrushSize__(Info__)
        local Data__ = ObjectTransform__(Info__, vector_origin, Size__)
        Data__.Position = InCell__(Ply__:GetShootPos(), Ply__.GMMJavaCell or vector_origin, vector_origin)
        local Ent__ = SpawnSceneObject__(Choice__.Model, Data__, Choice__.Skin, Materials__[Choice__.Material])

        if not IsValid(Ent__) then
            Brush__.Finish(Weapon__)
            return
        end

        Stroke__[#Stroke__ + 1] = Ent__
        Ent__:SetCreator(Ply__)
        hook.Run("PlayerSpawnedProp", Ply__, Info__.Path, Ent__)
        Ply__:AddCleanup("props", Ent__)
    end

    -- ----------------------------------------------------------------------

    function GMM.Java.HasScene()
        for I__ = 1, #GMM.Java.SceneObjects do
            if IsValid(GMM.Java.SceneObjects[I__].Ent) then
                return true
            end
        end

        return false
    end

    function GMM.Java.ClearScene()
        for I__ = #GMM.Java.SceneObjects, 1, -1 do
            local Data__ = GMM.Java.SceneObjects[I__]

            if IsValid(Data__.Ent) then
                Data__.Ent:Remove()
            end

            GMM.Java.SceneObjects[I__] = nil
        end
    end

    function GMM.Java.CreateScene()
        GMM.Java.SceneCleared = false
        GMM.Java.ClearScene()

        local Models__ = GMM.Java.Models
        local Spawn__  = GMM.Java.SpawnObject

        for X__ = 0, 3 do
            for Y__ = 0, 3 do
                for Z__ = 0, 3 do
                    Spawn__(Models__.Cube, Vector(X__ * 4, Y__ * 4, Z__ * 4), 1, nil, 23)
                end
            end
        end

        do
            local CarRot__ = Vector(90, 0, 0)

            for X__ = 0, 19 do
                Spawn__(Models__.Car, Vector(X__ * 100, 0, 100), 1, CarRot__)
            end
        end

        Spawn__(Models__.Teapot, Vector(0, 300, 0), 1, nil, 2)

        Spawn__(Models__.Square, Vector(10, -100, 0), 1, nil, 22)
        Spawn__(Models__.Cube, Vector(15, -100, 0), 1, nil, 22)
        Spawn__(Models__.Statue, Vector(20, -100, 0), 1, nil, nil, "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/java/test8")
        Spawn__(Models__.Platonic, Vector(0, -500, 0), 1)
        Spawn__(Models__.Pear, Vector(0, -1000, 0), 1)
        Spawn__(Models__.Blocky, Vector(200, -100, 0), 1, nil, 22)
        Spawn__(Models__.Blocky, Vector(500, -100, 0), 100, nil, 22)
        Spawn__(Models__.Blocky, Vector(500, -500, 0), 500, nil, 22)
        Spawn__(Models__.Blocky, Vector(2000, -2000, 0), 1000, nil, 22)
        Spawn__(Models__.Orb, Vector(0, 0, 0), 100, nil, nil, "models/screenspace")

        local PhysicsPositions__ = {
            {0, -100, 10}, {1, -100, 10}, {2, -100, 10},
            {0, -100, 11}, {2, -100, 11},
            {0, -100, 12}, {1, -100, 12}, {2, -100, 12},
            {0, -99, 10}, {2, -99, 10},
            {0, -99, 12}, {2, -99, 12},
            {0, -98, 10}, {1, -98, 10}, {2, -98, 10},
            {0, -98, 11}, {2, -98, 11},
            {0, -98, 12}, {1, -98, 12}, {2, -98, 12}
        }

        for I__ = 1, #PhysicsPositions__ do
            local P__ = PhysicsPositions__[I__]
            Spawn__(Models__.Cube, Vector(P__[1], P__[2], P__[3]), 1, nil, 22)
        end

        for X__ = 0, 4 do
            for Y__ = 0, 4 do
                for Z__ = 0, 4 do
                    Spawn__(Models__.Sphere, Vector(X__ * 2 - 100, Y__ * 2 - 100, Z__ * 2 + 100), 1)
                end
            end
        end

        for I__ = 0, 9 do
            Spawn__(Models__.Sphere, Vector(I__ * 10 - 100, -100, -100), 5)
        end
    end

    net.Receive(NetSceneRequest, function(_, Ply__)
        if not IsValid(Ply__) or (Ply__.GMMJavaSceneRequestAt or 0) > CurTime() then
            return
        end

        Ply__.GMMJavaSceneRequestAt = CurTime() + 1
        GMM.Java.SendScene(Ply__)
    end)

    local function ClearPlayerSpawns__(Ply__)
        local Weapon__ = Ply__:GetActiveWeapon()
        if IsValid(Weapon__) and Weapon__:GetClass() == GMM.Java.EmptyHandsClass then
            Weapon__.GMMJavaStroke = nil
        end

        cleanup.CC_Cleanup(Ply__, "gmod_cleanup", {})
    end

    net.Receive(NetCleanup, function(_, Ply__)
        local All__ = net.ReadBool()
        if World__.Clearing or not IsValid(Ply__) or (Ply__.GMMJavaCleanupAt or 0) > CurTime() then return end

        if not CanUseBrush__(Ply__, Ply__:GetActiveWeapon()) or All__ and not CanClearWorld__(Ply__) then return end
        Ply__.GMMJavaCleanupAt = CurTime() + 0.25

        if All__ then
            World__.Clearing = true
            GMM.Java.SceneCleared = true

            for _, Player__ in ipairs(player.GetAll()) do
                ClearPlayerSpawns__(Player__)
            end

            game.CleanUpMap()
            return
        end

        ClearPlayerSpawns__(Ply__)

        for Ent__ in pairs(World__.Objects) do
            if IsValid(Ent__) and not Ent__:IsMarkedForDeletion() and Ent__:GetCreator() == Ply__ then
                Ent__:Remove()
            end
        end
    end)

    local function EnsureScene__()
        if not GMM.Java.SceneCleared and not GMM.Java.HasScene() then
            GMM.Java.CreateScene()
        end
    end

    hook.Add("InitPostEntity", "gmm_java_scene_init", EnsureScene__)
    hook.Add("PlayerInitialSpawn", "gmm_java_scene_player", EnsureScene__)
    hook.Add("PostCleanupMap", "gmm_java_scene_cleanup", function()
        if World__.Clearing then
            GMM.Java.ClearScene()
            World__.Clearing = nil
        else
            GMM.Java.CreateScene()
        end
    end)
end
