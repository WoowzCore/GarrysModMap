--[[
	GOLU // L-KERNEL
	PATCH: ANOMALY_SILENCE
	INTENT: HIDDEN EVENT FOR THE CASE WHEN EVERY ANOMALY IS DISABLED
	STATUS: OPTIMIZED
	SIGNATURE: L-KERNEL
]]
--[[ ======================================================================
    GMM ANOMALY MODULE: SILENCE
    STRICT PURE LUA 5.1 ONLY.

    SERVER
        GMM_S.Anomaly.Silence: ADVANCES THE SILENCE LEVEL AND BROADCASTS THE EVENT.
        GMM_S.Anomaly.SilenceState: ACTIVE FLAG, LEVEL AND SEED.
        GMM_S.Anomaly.SilenceReset: STOPS THE EVENT AND BROADCASTS DEACTIVATION.
        SILENCE PERSISTS UNTIL ANOTHER ANOMALY IS FIRED OR THE MAP IS CLEANED.
====================================================================== ]]

local NetSilence = "gmm_Anomaly_Silence"

util.AddNetworkString(NetSilence)

local SilenceMaxLevel = 10

GMM_S = GMM_S or {}
GMM_S.Anomaly = GMM_S.Anomaly or {}

GMM_S.Anomaly.SilenceState = GMM_S.Anomaly.SilenceState or {
    Active    = false,
    Level     = 0,
    Seed      = 0
}

local function BroadcastSilence(Active, Level)
    net.Start(NetSilence)
    net.WriteBool(Active == true)
    net.WriteUInt(math.Clamp(math.floor(tonumber(Level) or 0), 0, SilenceMaxLevel), 8)
    net.WriteFloat(0)
    net.Broadcast()
end

GMM_S.Anomaly.SilenceReset = function(Broadcast)
    local State = GMM_S.Anomaly.SilenceState
    local WasActive = State.Active == true
    State.Active   = false
    State.Level    = 0

    if Broadcast and WasActive then
        BroadcastSilence(false, 0)
    end
end

GMM_S.Anomaly.Silence = function()
    local State = GMM_S.Anomaly.SilenceState

    if State.Active then
        State.Level = math.min(SilenceMaxLevel, (tonumber(State.Level) or 0) + 1)
    else
        State.Active = true
        State.Level  = 1
    end

    State.Seed = ((tonumber(State.Seed) or 0) + 1) % 2147483647

    BroadcastSilence(true, State.Level)

    print("[GMM] [ANOMALY] SILENCE EVENT TRIGGERED: ALL ANOMALIES ARE DISABLED. LEVEL: " .. tostring(State.Level))
end

hook.Add("PostCleanupMap", "gmm_anomaly_silence_cleanup", function()
    GMM_S.Anomaly.SilenceReset(true)
end)

hook.Add("ShutDown", "gmm_anomaly_silence_shutdown", function()
    GMM_S.Anomaly.SilenceReset(false)
end)

-- [L-KERNEL] END OF PATCH. SIMULATION CONTINUES.
