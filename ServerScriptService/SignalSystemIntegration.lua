--[[
    Signal System Integration Module
    Author: Michal
    Location in Roblox:
    -> ServerScriptService
        -> SignalSystemIntegration (ModuleScript)
    
    This module integrates all signal system components and manages their interactions.
    Must be placed in ServerScriptService as it coordinates core system components.
]]

local SignalSystemIntegration = {}

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- References to other modules
-- NOTE: Lazy loading to avoid circular dependencies
local TrainSignalSystem = nil  -- Will be set from _G after initialization
local TrainSignalMaintenance = nil  -- Lazy loaded
local TrainTracking = nil  -- Lazy loaded
local TrainSignalFaults = nil  -- Lazy loaded

local function getMaintenanceModule()
	if not TrainSignalMaintenance then
		TrainSignalMaintenance = require(script.Parent:WaitForChild("TrainSignalMaintenance"))
	end
	return TrainSignalMaintenance
end

local function getTrackingModule()
	if not TrainTracking then
		TrainTracking = require(script.Parent:WaitForChild("TrainTracking"))
	end
	return TrainTracking
end

local function getFaultsModule()
	if not TrainSignalFaults then
		TrainSignalFaults = require(script.Parent:WaitForChild("TrainSignalFaults"))
	end
	return TrainSignalFaults
end

-- Remote Events
local integrationEvent = Instance.new("RemoteEvent")
integrationEvent.Name = "SignalSystemIntegration"
integrationEvent.Parent = ReplicatedStorage

-- System State
local systemState = {
    signals = {},
    trains = {},
    activeFaults = {},
    maintenanceStatus = {}
}

-- Initialize Signal Integration
function SignalSystemIntegration.Initialize()
    print("[SignalSystemIntegration] Initialize called")
    
    -- Get TrainSignalSystem from global (already initialized by Bootstrap)
    TrainSignalSystem = _G.TrainSignalSystem
    if not TrainSignalSystem then
        warn("[SignalSystemIntegration] TrainSignalSystem not available in _G!")
        return
    end
    
    print("[SignalSystemIntegration] ✓ TrainSignalSystem loaded from _G")
    
    -- Connect Signal Faults to Maintenance System
    local faults = getFaultsModule()
    faults.OnFaultDetected = function(fault)
        -- Log fault in maintenance system
        local maintenance = getMaintenanceModule()
        maintenance.ReportFault(
            fault.location.signal,
            fault.type,
            fault.description
        )
        
        -- Update system state
        systemState.activeFaults[fault.id] = fault
        
        -- Notify clients
        integrationEvent:FireAllClients("fault_detected", fault)
    end
    
    -- Connect Train Tracking to Signal System
    local tracking = getTrackingModule()
    tracking.OnTrainPositionUpdate = function(trainId, position, speed)
        local train = tracking.GetTrainStatus(trainId)
        if train then
            -- Update relevant signals based on train position
            local affectedSignals = SignalSystemIntegration.GetAffectedSignals(position)
            for _, signalId in ipairs(affectedSignals) do
                SignalSystemIntegration.UpdateSignalStatus(signalId, train)
            end
            
            -- Update system state
            systemState.trains[trainId] = train
        end
    end
    
    -- Connect Maintenance System to Signal Status
    local maintenanceMod = getMaintenanceModule()
    maintenanceMod.OnMaintenanceStarted = function(maintenance)
        local signalId = maintenance.signalId
        systemState.maintenanceStatus[signalId] = "in_maintenance"
        
        -- Update signal state
        TrainSignalSystem.ForceSetState(signalId, "stop", "Maintenance in progress")
        
        -- Lock signal controls
        TrainSignalSystem.LockPlayerControls(signalId, maintenance.duration, "Maintenance in progress")
    end
    
    -- Initialize weather monitoring
    SignalSystemIntegration.StartWeatherMonitoring()
end

-- Weather impact on signals
function SignalSystemIntegration.StartWeatherMonitoring()
    spawn(function()
        while wait(60) do -- Check weather every minute
            local currentWeather = SignalSystemIntegration.GetCurrentWeather()
            TrainSignalFaults.SetWeather(currentWeather)
            
            -- Adjust speed restrictions based on weather
            -- Set speed restrictions based on weather (if TrainTracking supports it)
            local trackingMod = getTrackingModule()
            if trackingMod and type(trackingMod.SetGlobalSpeedRestriction) == "function" then
                if currentWeather == "STORM" then
                    trackingMod.SetGlobalSpeedRestriction(0.5) -- 50% of normal speed
                elseif currentWeather == "RAIN" then
                    trackingMod.SetGlobalSpeedRestriction(0.8) -- 80% of normal speed
                else
                    trackingMod.SetGlobalSpeedRestriction(1.0) -- Normal speed
                end
            end
        end
    end)
end

-- Get affected signals based on train position
function SignalSystemIntegration.GetAffectedSignals(position)
    local affectedSignals = {}
    local signalList = TrainSignalSystem.GetAllSemaphores()
    
    for signalId, signal in pairs(signalList) do
        -- Calculate distance to signal
        local distance = math.abs(position - signal.position)
        if distance < 1000 then -- Within 1km
            table.insert(affectedSignals, signalId)
        end
    end
    
    return affectedSignals
end

-- Update signal status based on train position
function SignalSystemIntegration.UpdateSignalStatus(signalId, train)
    local signal = TrainSignalSystem.GetSemaphore(signalId)
    if not signal then return end
    
    -- Check for maintenance
    if systemState.maintenanceStatus[signalId] == "in_maintenance" then
        return -- Don't update signals under maintenance
    end
    
    -- Check for active faults
    for _, fault in pairs(systemState.activeFaults) do
        if fault.location.signal == signalId and not fault.resolved then
            -- Set signal to safe state if faulty
            TrainSignalSystem.ForceSetState(signalId, "stop", "Active fault")
            return
        end
    end
    
    -- Normal signal logic based on train position and speed
    local distance = math.abs(train.position - signal.position)
    
    if distance < 200 then -- Train very close
        TrainSignalSystem.ForceSetState(signalId, "stop", "Train in block")
    elseif distance < 500 then -- Train approaching
        TrainSignalSystem.ForceSetState(signalId, "yellow", "Train approaching")
    elseif distance < 1000 then -- Train in caution zone
        TrainSignalSystem.ForceSetState(signalId, "doubleyellow", "Train in caution zone")
    else -- Clear track
        TrainSignalSystem.ForceSetState(signalId, "vmax", "Track clear")
    end
end

-- Get current weather conditions (simplified)
function SignalSystemIntegration.GetCurrentWeather()
    -- This could be expanded to use actual weather data or game environment
    local conditions = {"CLEAR", "RAIN", "STORM"}
    local random = math.random(1, 100)
    
    if random <= 70 then
        return "CLEAR"
    elseif random <= 90 then
        return "RAIN"
    else
        return "STORM"
    end
end

-- System status report
function SignalSystemIntegration.GetSystemStatus()
    return {
        signals = systemState.signals,
        trains = systemState.trains,
        faults = systemState.activeFaults,
        maintenance = systemState.maintenanceStatus,
        weather = SignalSystemIntegration.GetCurrentWeather()
    }
end

-- Emergency stop all trains
function SignalSystemIntegration.EmergencyStop()
    -- Set all signals to stop
    local signals = TrainSignalSystem.GetAllSemaphores()
    for signalId, _ in pairs(signals) do
        TrainSignalSystem.ForceSetState(signalId, "stop", "Emergency Stop")
    end
    
    -- Stop all trains
    local trackingMod = getTrackingModule()
    local trains = trackingMod.GetActiveTrains()
    for trainId, _ in pairs(trains) do
        trackingMod.EmergencyStop(trainId)
    end
    
    -- Notify maintenance system
    local maintenanceMod = getMaintenanceModule()
    maintenanceMod.LogEvent("emergency_stop", "System-wide emergency stop activated")
    
    -- Notify clients
    integrationEvent:FireAllClients("emergency_stop", {
        timestamp = os.time(),
        reason = "Emergency Stop Activated"
    })
end

-- NOTE: Do NOT call Initialize() here! 
-- It will be called by Bootstrap after all modules are loaded
-- Calling it here causes recursive require errors

return SignalSystemIntegration