--[[
    Train Signal Faults Module
    Author: Michal
    Location in Roblox:
    -> ServerScriptService
        -> TrainSignalFaults (ModuleScript)
    
    This module handles fault detection, simulation, and management.
    Must be placed in ServerScriptService as it affects core signal operations.
]]

local SignalFaults = {}

-- Services
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Unique ID counter to prevent collisions
local faultIdCounter = 0

-- Remote Events
local faultEvent = Instance.new("RemoteEvent")
faultEvent.Name = "SignalFaults"
faultEvent.Parent = ReplicatedStorage

-- Constants
local FAULT_TYPES = {
    LIGHTNING_STRIKE = {
        severity = "critical",
        duration = {min = 300, max = 1800}, -- 5-30 minutes
        affects = {"power", "signals", "communication"}
    },
    POWER_SURGE = {
        severity = "major",
        duration = {min = 120, max = 600}, -- 2-10 minutes
        affects = {"power", "signals"}
    },
    SIGNAL_MALFUNCTION = {
        severity = "moderate",
        duration = {min = 60, max = 300}, -- 1-5 minutes
        affects = {"signals"}
    },
    TRACK_CIRCUIT_FAILURE = {
        severity = "major",
        duration = {min = 180, max = 900}, -- 3-15 minutes
        affects = {"detection", "signals"}
    },
    COMMUNICATION_LOSS = {
        severity = "minor",
        duration = {min = 30, max = 180}, -- 30sec-3min
        affects = {"communication"}
    }
}

local WEATHER_CONDITIONS = {
    CLEAR = {
        faultProbability = 0.001, -- 0.1% chance per check
        affects = {"SIGNAL_MALFUNCTION", "COMMUNICATION_LOSS"}
    },
    RAIN = {
        faultProbability = 0.005, -- 0.5% chance
        affects = {"SIGNAL_MALFUNCTION", "TRACK_CIRCUIT_FAILURE", "COMMUNICATION_LOSS"}
    },
    STORM = {
        faultProbability = 0.02, -- 2% chance
        affects = {"LIGHTNING_STRIKE", "POWER_SURGE", "SIGNAL_MALFUNCTION", "TRACK_CIRCUIT_FAILURE", "COMMUNICATION_LOSS"}
    },
    LIGHTNING = {
        faultProbability = 0.05, -- 5% chance
        affects = {"LIGHTNING_STRIKE", "POWER_SURGE"}
    }
}

-- State
local activeFaults = {}
local currentWeather = "CLEAR"
local lastCheck = os.time()
local checkInterval = 30 -- Check for new faults every 30 seconds

function SignalFaults.Initialize()
    -- Start fault check loop
    RunService.Heartbeat:Connect(function(deltaTime)
        SignalFaults.CheckForNewFaults(deltaTime)
    end)
end

function SignalFaults.SetWeather(weather)
    if WEATHER_CONDITIONS[weather] then
        currentWeather = weather
        return true
    end
    return false
end

function SignalFaults.GenerateRandomFault()
    local weather = WEATHER_CONDITIONS[currentWeather]
    if not weather then return nil end
    
    -- Check if a fault should occur based on weather probability
    if math.random() > weather.faultProbability then
        return nil
    end
    
    -- Select a random fault type from those affected by current weather
    local possibleFaults = weather.affects
    local selectedFault = possibleFaults[math.random(1, #possibleFaults)]
    local faultType = FAULT_TYPES[selectedFault]
    
    -- Generate fault duration
    local duration = math.random(faultType.duration.min, faultType.duration.max)
    
    -- Create fault instance with unique ID
    faultIdCounter = faultIdCounter + 1
    local fault = {
        id = string.format("%s_%s_%d", os.date("%Y%m%d%H%M%S"), selectedFault, faultIdCounter),
        type = selectedFault,
        severity = faultType.severity,
        startTime = os.time(),
        duration = duration,
        affects = faultType.affects,
        location = SignalFaults.GenerateRandomLocation(),
        resolved = false
    }
    
    return fault
end

function SignalFaults.GenerateRandomLocation()
    -- Generate a random location in the signal network
    return {
        track = math.random(1, 10),
        section = math.random(1, 5),
        signal = math.random(1, 20)
    }
end

function SignalFaults.CheckForNewFaults(deltaTime)
    local currentTime = os.time()
    
    -- Check interval not reached yet
    if currentTime - lastCheck < checkInterval then
        return
    end
    
    lastCheck = currentTime
    
    -- Generate new faults
    local newFault = SignalFaults.GenerateRandomFault()
    if newFault then
        activeFaults[newFault.id] = newFault
        
        -- Notify about new fault
        SignalFaults.NotifyFault(newFault)
        
        -- Schedule automatic resolution
        task.delay(newFault.duration, function()
            SignalFaults.ResolveFault(newFault.id)
        end)
    end
    
    -- Update existing faults
    SignalFaults.UpdateActiveFaults()
end

function SignalFaults.NotifyFault(fault)
    -- Notify all clients about the fault
    faultEvent:FireAllClients("new_fault", {
        id = fault.id,
        type = fault.type,
        severity = fault.severity,
        location = fault.location,
        startTime = fault.startTime,
        duration = fault.duration,
        affects = fault.affects
    })
    
    -- Log fault for maintenance system
    if game.Workspace:FindFirstChild("TrainSignalMaintenance") then
        game.Workspace.TrainSignalMaintenance:LogFault(fault)
    end
end

function SignalFaults.ResolveFault(faultId)
    local fault = activeFaults[faultId]
    if not fault then return false end
    
    fault.resolved = true
    fault.resolveTime = os.time()
    
    -- Notify about resolution
    faultEvent:FireAllClients("fault_resolved", {
        id = fault.id,
        resolveTime = fault.resolveTime
    })
    
    -- Remove from active faults
    activeFaults[faultId] = nil
    
    return true
end

function SignalFaults.UpdateActiveFaults()
    local currentTime = os.time()
    
    for id, fault in pairs(activeFaults) do
        -- Check if fault should be auto-resolved
        if currentTime - fault.startTime >= fault.duration then
            SignalFaults.ResolveFault(id)
        end
    end
end

function SignalFaults.GetActiveFaults()
    return activeFaults
end

function SignalFaults.GetFaultById(faultId)
    return activeFaults[faultId]
end

-- Initialize the system
SignalFaults.Initialize()

return SignalFaults