--[[
    Train Signal Maintenance Module
    Author: Michal
    Location in Roblox:
    -> ServerScriptService
        -> TrainSignalMaintenance (ModuleScript)
    
    This module handles all maintenance operations and scheduling.
    Must be placed in ServerScriptService as it uses DataStore services.
]]

local TrainSignalMaintenance = {}

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local ServerScriptService = game:GetService("ServerScriptService")

-- Remote events
local maintenanceEvent = Instance.new("RemoteEvent")
maintenanceEvent.Name = "TrainSignalMaintenance"
maintenanceEvent.Parent = ReplicatedStorage

-- DataStore
local maintenanceStore = DataStoreService:GetDataStore("TrainSignalMaintenance")

-- Optional: require server-side dispatch helper so maintenance can notify the dispatch UI
local Dispatch = nil
do
    local ok, mod = pcall(function()
        local obj = ServerScriptService:FindFirstChild("TrainSignalDispatchServer") or ServerScriptService:WaitForChild("TrainSignalDispatchServer", 1)
        if obj then
            return require(obj)
        end
        return nil
    end)
    if ok and type(mod) == "table" then
        Dispatch = mod
    end
end

-- Constants
local MAINTENANCE_TYPES = {
    ROUTINE = {
        interval = 24 * 3600, -- Daily checks
        duration = 1800,      -- 30 minutes
        priority = 3          -- Low priority
    },
    PREVENTIVE = {
        interval = 7 * 24 * 3600, -- Weekly
        duration = 3600,          -- 1 hour
        priority = 2              -- Medium priority
    },
    EMERGENCY = {
        interval = 0,    -- On-demand
        duration = 1800, -- 30 minutes
        priority = 1     -- High priority
    }
}

local FAULT_TYPES = {
    MECHANICAL = {
        severity = 3,
        requiresSpecialist = true
    },
    ELECTRICAL = {
        severity = 3,
        requiresSpecialist = true
    },
    SOFTWARE = {
        severity = 2,
        requiresSpecialist = false
    },
    CALIBRATION = {
        severity = 1,
        requiresSpecialist = false
    }
}

-- Maintenance tracking
local activeMaintenance = {}
local scheduledMaintenance = {}
local faultReports = {}

function TrainSignalMaintenance.Initialize()
    -- Load maintenance history
    local success, data = pcall(function()
        return maintenanceStore:GetAsync("maintenance_history")
    end)
    
    if success and data then
        scheduledMaintenance = data.scheduled or {}
        faultReports = data.faults or {}
    end
    
    -- Start maintenance check loop
    spawn(function()
        while wait(300) do -- Check every 5 minutes
            TrainSignalMaintenance.CheckScheduledMaintenance()
        end
    end)
end

function TrainSignalMaintenance.ScheduleMaintenance(signalId, maintenanceType, priority)
    local schedule = {
        signalId = signalId,
        type = maintenanceType,
        priority = priority or MAINTENANCE_TYPES[maintenanceType].priority,
        scheduledTime = os.time() + MAINTENANCE_TYPES[maintenanceType].interval,
        duration = MAINTENANCE_TYPES[maintenanceType].duration,
        status = "scheduled"
    }
    
    table.insert(scheduledMaintenance, schedule)
    
    -- Save to DataStore
    spawn(function()
        pcall(function()
            maintenanceStore:UpdateAsync("maintenance_history", function(data)
                data = data or {}
                data.scheduled = scheduledMaintenance
                return data
            end)
        end)
    end)
    
    return schedule
end

-- Notify dispatch when maintenance is scheduled
do
    local origSchedule = TrainSignalMaintenance.ScheduleMaintenance
    TrainSignalMaintenance.ScheduleMaintenance = function(signalId, maintenanceType, priority)
        local schedule = origSchedule(signalId, maintenanceType, priority)
        if Dispatch then
            pcall(function()
                Dispatch.BroadcastAlert("info", string.format("Maintenance scheduled: %s on %s", maintenanceType, tostring(signalId)))
            end)
        end
        return schedule
    end
end

function TrainSignalMaintenance.ReportFault(signalId, faultType, description)
    local fault = {
        id = #faultReports + 1,
        signalId = signalId,
        type = faultType,
        severity = FAULT_TYPES[faultType].severity,
        description = description,
        reportTime = os.time(),
        status = "reported",
        requiresSpecialist = FAULT_TYPES[faultType].requiresSpecialist
    }
    
    table.insert(faultReports, fault)
    
    -- If emergency fault, schedule immediate maintenance
    if fault.severity == 3 then
        TrainSignalMaintenance.ScheduleMaintenance(signalId, "EMERGENCY", 1)
    end
    
    -- Save to DataStore
    spawn(function()
        pcall(function()
            maintenanceStore:UpdateAsync("maintenance_history", function(data)
                data = data or {}
                data.faults = faultReports
                return data
            end)
        end)
    end)
    
    -- Notify relevant staff
    maintenanceEvent:FireAllClients("new_fault", fault)

    -- Notify dispatch UI about the fault
    if Dispatch then
        pcall(function()
            local alertType = (fault.severity == 3) and "danger" or ((fault.severity == 2) and "warning" or "info")
            Dispatch.BroadcastAlert(alertType, string.format("Fault reported on %s: %s", tostring(signalId), fault.type))
            if fault.severity == 3 then
                -- Emergency: lock controls for the expected maintenance duration
                Dispatch.LockControls(FAULT_TYPES[fault.type] and (MAINTENANCE_TYPES.EMERGENCY and MAINTENANCE_TYPES.EMERGENCY.duration or 30) or 30)
            end
        end)
    end
    
    return fault
end

function TrainSignalMaintenance.StartMaintenance(signalId, maintenanceId)
    local maintenance = {
        id = maintenanceId,
        signalId = signalId,
        startTime = os.time(),
        status = "in_progress",
        technician = nil
    }
    
    activeMaintenance[signalId] = maintenance
    
    -- Update signal status
    local TrainSignalSystem = require(script.Parent.TrainSignalSystem)
    TrainSignalSystem.SetSignalStatus(signalId, "maintenance")
    
    -- Notify clients
    maintenanceEvent:FireAllClients("maintenance_started", maintenance)

    -- Notify dispatch UI
    if Dispatch then
        pcall(function()
            Dispatch.BroadcastUpdate(signalId, "maintenance")
            Dispatch.BroadcastAlert("warning", string.format("Maintenance started on %s", tostring(signalId)))
        end)
    end
    
    return maintenance
end

function TrainSignalMaintenance.CompleteMaintenance(signalId, results)
    local maintenance = activeMaintenance[signalId]
    if not maintenance then return end
    
    maintenance.status = "completed"
    maintenance.completionTime = os.time()
    maintenance.results = results
    
    -- Clear from active maintenance
    activeMaintenance[signalId] = nil
    
    -- Update signal status
    local TrainSignalSystem = require(script.Parent.TrainSignalSystem)
    TrainSignalSystem.SetSignalStatus(signalId, "operational")
    
    -- Save completion record
    spawn(function()
        pcall(function()
            maintenanceStore:UpdateAsync("maintenance_history", function(data)
                data = data or {}
                data.completed = data.completed or {}
                table.insert(data.completed, maintenance)
                return data
            end)
        end)
    end)
    
    -- Notify clients
    maintenanceEvent:FireAllClients("maintenance_completed", maintenance)

    -- Notify dispatch UI
    if Dispatch then
        pcall(function()
            Dispatch.BroadcastUpdate(signalId, "operational")
            Dispatch.BroadcastAlert("info", string.format("Maintenance completed on %s", tostring(signalId)))
        end)
    end
    
    return maintenance
end

function TrainSignalMaintenance.CheckScheduledMaintenance()
    local currentTime = os.time()
    
    for i, schedule in ipairs(scheduledMaintenance) do
        if schedule.status == "scheduled" and currentTime >= schedule.scheduledTime then
            -- Start maintenance
            TrainSignalMaintenance.StartMaintenance(schedule.signalId, i)
            schedule.status = "in_progress"
        end
    end
end

function TrainSignalMaintenance.GetMaintenanceHistory(signalId)
    local success, data = pcall(function()
        return maintenanceStore:GetAsync("maintenance_history")
    end)
    
    if success and data then
        local history = {
            completed = {},
            faults = {}
        }
        
        -- Get completed maintenance
        for _, maintenance in ipairs(data.completed or {}) do
            if maintenance.signalId == signalId then
                table.insert(history.completed, maintenance)
            end
        end
        
        -- Get fault reports
        for _, fault in ipairs(data.faults or {}) do
            if fault.signalId == signalId then
                table.insert(history.faults, fault)
            end
        end
        
        return history
    end
    
    return nil
end

-- Initialize on script load
TrainSignalMaintenance.Initialize()

return TrainSignalMaintenance