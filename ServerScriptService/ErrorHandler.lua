--[[
    Error Handler Module
    Author: Michal
    Location in Roblox:
    -> ServerScriptService
        -> ErrorHandler (ModuleScript)
    
    This module provides centralized error handling and logging for all system components.
    Must be placed in ServerScriptService as it handles sensitive error data.
]]

local ErrorHandler = {}

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Configuration
local SignalSystemConfig = require(script.Parent.SignalSystemConfig)

-- Unique ID counter to prevent collisions
local uniqueIdCounter = 0

-- Remote event for error notifications
local errorEvent = Instance.new("RemoteEvent")
errorEvent.Name = SignalSystemConfig.REMOTE_EVENTS.ERROR  -- "TrainSignalError"
errorEvent.Parent = ReplicatedStorage

-- Error types and their severity levels
local ERROR_TYPES = {
    CRITICAL = {
        level = 3,
        requiresImmediate = true,
        notifyAdmin = true
    },
    MAJOR = {
        level = 2,
        requiresImmediate = true,
        notifyAdmin = true
    },
    MINOR = {
        level = 1,
        requiresImmediate = false,
        notifyAdmin = false
    }
}

-- Active errors tracking
local activeErrors = {}

-- Error handlers registry
local errorHandlers = {}

function ErrorHandler.RegisterHandler(moduleId, handler)
    errorHandlers[moduleId] = handler
end

function ErrorHandler.LogError(moduleId, errorType, message, context)
    uniqueIdCounter = uniqueIdCounter + 1
    local error = {
        id = string.format("%s_%s_%d", os.date("%Y%m%d%H%M%S"), moduleId, uniqueIdCounter),
        moduleId = moduleId,
        type = errorType,
        message = message,
        context = context,
        timestamp = os.time(),
        resolved = false
    }
    
    -- Add to active errors
    activeErrors[error.id] = error
    
    -- Get error type config
    local errorConfig = ERROR_TYPES[errorType]
    if not errorConfig then
        errorConfig = ERROR_TYPES.MINOR -- Default to minor if type not found
    end
    
    -- Call module-specific handler if registered
    if errorHandlers[moduleId] then
        pcall(function()
            errorHandlers[moduleId](error)
        end)
    end
    
    -- Notify clients based on severity
    if errorConfig.notifyAdmin then
        errorEvent:FireAllClients("new_error", error)
    end
    
    -- Log to output
    if errorConfig.level >= 2 then
        warn(string.format("[%s] %s Error: %s", moduleId, errorType, message))
    else
        print(string.format("[%s] %s Error: %s", moduleId, errorType, message))
    end
    
    return error
end

function ErrorHandler.ResolveError(errorId, resolution)
    local error = activeErrors[errorId]
    if not error then return false end
    
    error.resolved = true
    error.resolution = resolution
    error.resolvedAt = os.time()
    
    -- Remove from active errors
    activeErrors[errorId] = nil
    
    -- Notify about resolution
    errorEvent:FireAllClients("error_resolved", error)
    
    return true
end

function ErrorHandler.GetActiveErrors()
    return activeErrors
end

function ErrorHandler.GetErrorsByModule(moduleId)
    local moduleErrors = {}
    for _, error in pairs(activeErrors) do
        if error.moduleId == moduleId then
            table.insert(moduleErrors, error)
        end
    end
    return moduleErrors
end

function ErrorHandler.HasCriticalErrors()
    for _, error in pairs(activeErrors) do
        if ERROR_TYPES[error.type] and ERROR_TYPES[error.type].level >= 3 then
            return true
        end
    end
    return false
end

-- Auto-resolution for minor errors after timeout
task.spawn(function()
    while task.wait(60) do -- Check every minute
        local currentTime = os.time()
        for errorId, error in pairs(activeErrors) do
            if ERROR_TYPES[error.type] and ERROR_TYPES[error.type].level == 1 then
                if currentTime - error.timestamp > SignalSystemConfig.ERROR_HANDLING.MINOR_ERROR_TIMEOUT then
                    ErrorHandler.ResolveError(errorId, "Auto-resolved due to timeout")
                end
            end
        end
    end
end)

return ErrorHandler