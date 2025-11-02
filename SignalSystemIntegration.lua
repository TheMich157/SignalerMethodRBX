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
local TrainSignalSystem = require(script.Parent.TrainSignalSystem)
local TrainSignalMaintenance = require(script.Parent.TrainSignalMaintenance)
local TrainTracking = require(script.Parent.TrainTracking)
local SignalFaults = require(script.Parent.TrainSignalFaults)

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
    -- Connect Signal Faults to Maintenance System
    SignalFaults.OnFaultDetected = function(fault)
        -- Log fault in maintenance system
        TrainSignalMaintenance.ReportFault(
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
    TrainTracking.OnTrainPositionUpdate = function(trainId, position, speed)
        local train = TrainTracking.GetTrainStatus(trainId)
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
    TrainSignalMaintenance.OnMaintenanceStarted = function(maintenance)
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
            SignalFaults.SetWeather(currentWeather)
            
            -- Adjust speed restrictions based on weather
            if currentWeather == "STORM" then
                TrainTracking.SetGlobalSpeedRestriction(0.5) -- 50% of normal speed
            elseif currentWeather == "RAIN" then
                TrainTracking.SetGlobalSpeedRestriction(0.8) -- 80% of normal speed
            else
                TrainTracking.SetGlobalSpeedRestriction(1.0) -- Normal speed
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
    local trains = TrainTracking.GetActiveTrains()
    for trainId, _ in pairs(trains) do
        TrainTracking.EmergencyStop(trainId)
    end
    
    -- Notify maintenance system
    TrainSignalMaintenance.LogEvent("emergency_stop", "System-wide emergency stop activated")
    
    -- Notify clients
    integrationEvent:FireAllClients("emergency_stop", {
        timestamp = os.time(),
        reason = "Emergency Stop Activated"
    })
end

-- Initialize on load
SignalSystemIntegration.Initialize()

return SignalSystemIntegration