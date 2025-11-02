--[[
    Train Signal Admin Server Module
    Author: Michal
    Location in Roblox:
    -> ServerScriptService
        -> TrainSignalAdmin
            -> TrainSignalAdminServer (ModuleScript)
    
    This module handles server-side admin operations and data management.
    Must be placed within TrainSignalAdmin folder in ServerScriptService.
]]

local TrainSignalAdminServer = {}

-- Services
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")

-- Admin DataStore
local adminStore = DataStoreService:GetDataStore("TrainSignalAdmin")
local logsStore = DataStoreService:GetDataStore("TrainSignalLogs")

-- Remote events
local adminEvent = Instance.new("RemoteEvent")
adminEvent.Name = "TrainSignalAdmin"
adminEvent.Parent = ReplicatedStorage

-- Security settings
local SECURITY_SETTINGS = {
    maxFailedAttempts = 3,
    lockoutDuration = 300, -- 5 minutes
    sessionDuration = 3600, -- 1 hour
    requiredRank = 3, -- Minimum rank for basic admin
    superAdminRank = 4, -- Rank for all privileges
    ipRateLimit = 10, -- Max requests per minute per IP
    actionRateLimit = 5, -- Max admin actions per minute
    sensitiveActions = {
        "emergency_stop",
        "reset_progress",
        "ban_user",
        "clear_logs",
        "reset_signals",
        "backup_data",
        "restore_data"
    }
}

-- Security tracking
local securityCache = {
    failedAttempts = {},
    lockedAccounts = {},
    activeSessions = {},
    actionCounts = {},
    ipRequests = {}
}

-- Admin permissions
local ADMIN_PERMISSIONS = {
    [3] = { -- Basic admin
        "view_users",
        "view_logs",
        "view_analytics",
        "system_status",
        "schedule_maintenance"
    },
    [4] = { -- Super admin
        "all" -- Has access to everything
    }
}

-- Initialize admin system
function TrainSignalAdminServer.Initialize()
    -- Load admin configurations
    local success, adminConfig = pcall(function()
        return adminStore:GetAsync("config")
    end)
    
    if success and adminConfig then
        -- Update security settings from stored config
        for key, value in pairs(adminConfig.security or {}) do
            if SECURITY_SETTINGS[key] then
                SECURITY_SETTINGS[key] = value
            end
        end
    end
    
    -- Start cleanup tasks
    TrainSignalAdminServer.StartCleanupTasks()
end

-- Security Functions

function TrainSignalAdminServer.ValidateAdminAccess(player, action)
    -- Check if player exists
    if not player then return false, "Invalid player" end
    
    -- Get player's admin data
    local adminData = TrainSignalAdminServer.GetAdminData(player)
    if not adminData then return false, "Not an admin" end
    
    -- Check for account lockout
    if securityCache.lockedAccounts[player.UserId] then
        local timeLeft = securityCache.lockedAccounts[player.UserId] - os.time()
        if timeLeft > 0 then
            return false, string.format("Account locked for %d seconds", timeLeft)
        else
            securityCache.lockedAccounts[player.UserId] = nil
        end
    end
    
    -- Check session validity
    if not TrainSignalAdminServer.ValidateSession(player) then
        return false, "Session expired"
    end
    
    -- Check action rate limiting
    if not TrainSignalAdminServer.CheckActionRateLimit(player) then
        return false, "Action rate limit exceeded"
    end
    
    -- Check IP rate limiting
    if not TrainSignalAdminServer.CheckIPRateLimit(player) then
        return false, "IP rate limit exceeded"
    end
    
    -- Check permission for specific action
    if not TrainSignalAdminServer.HasPermission(player, action) then
        return false, "Insufficient permissions"
    end
    
    -- Additional validation for sensitive actions
    if table.find(SECURITY_SETTINGS.sensitiveActions, action) then
        if not TrainSignalAdminServer.ValidateSensitiveAction(player, action) then
            return false, "Additional verification required"
        end
    end
    
    return true
end

function TrainSignalAdminServer.ValidateSession(player)
    local session = securityCache.activeSessions[player.UserId]
    if not session then return false end
    
    -- Check session expiration
    if os.time() - session.startTime > SECURITY_SETTINGS.sessionDuration then
        securityCache.activeSessions[player.UserId] = nil
        return false
    end
    
    return true
end

function TrainSignalAdminServer.CheckActionRateLimit(player)
    local actions = securityCache.actionCounts[player.UserId]
    if not actions then
        securityCache.actionCounts[player.UserId] = {
            count = 0,
            lastReset = os.time()
        }
        return true
    end
    
    -- Reset counter if minute has passed
    if os.time() - actions.lastReset >= 60 then
        actions.count = 0
        actions.lastReset = os.time()
        return true
    end
    
    -- Check limit
    if actions.count >= SECURITY_SETTINGS.actionRateLimit then
        return false
    end
    
    actions.count = actions.count + 1
    return true
end

function TrainSignalAdminServer.CheckIPRateLimit(player)
    -- Implementation would depend on how you track IPs
    -- This is a simplified version
    return true
end

function TrainSignalAdminServer.ValidateSensitiveAction(player, action)
    -- Require super admin for sensitive actions
    local adminData = TrainSignalAdminServer.GetAdminData(player)
    return adminData.rank >= SECURITY_SETTINGS.superAdminRank
end

function TrainSignalAdminServer.HasPermission(player, action)
    local adminData = TrainSignalAdminServer.GetAdminData(player)
    if not adminData then return false end
    
    -- Super admins have all permissions
    if adminData.rank >= SECURITY_SETTINGS.superAdminRank then
        return true
    end
    
    -- Check specific permission
    local permissions = ADMIN_PERMISSIONS[adminData.rank] or {}
    return table.find(permissions, action) ~= nil
end

-- Admin Data Management

function TrainSignalAdminServer.GetAdminData(player)
    local success, data = pcall(function()
        return adminStore:GetAsync("admin_" .. player.UserId)
    end)
    
    if success and data then
        return data
    end
    return nil
end

function TrainSignalAdminServer.LogAction(player, action, details)
    local logEntry = {
        timestamp = os.time(),
        userId = player.UserId,
        username = player.Name,
        action = action,
        details = details
    }
    
    -- Store in memory for immediate access
    local logs = TrainSignalAdminServer.GetRecentLogs()
    table.insert(logs, 1, logEntry)
    
    -- Persist to DataStore
    spawn(function()
        pcall(function()
            local key = os.date("!%Y-%m-%d")
            local dayLogs = logsStore:GetAsync(key) or {}
            table.insert(dayLogs, logEntry)
            logsStore:SetAsync(key, dayLogs)
        end)
    end)
end

-- Admin Action Handlers

function TrainSignalAdminServer.HandleAdminAction(player, action, ...)
    local args = {...}
    
    -- Validate admin access
    local success, message = TrainSignalAdminServer.ValidateAdminAccess(player, action)
    if not success then
        TrainSignalAdminServer.NotifyError(player, message)
        return
    end
    
    -- Handle different actions
    if action == "view_users" then
        TrainSignalAdminServer.HandleViewUsers(player)
    elseif action == "edit_permissions" then
        TrainSignalAdminServer.HandleEditPermissions(player, unpack(args))
    elseif action == "system_status" then
        TrainSignalAdminServer.HandleSystemStatus(player)
    elseif action == "emergency_stop" then
        TrainSignalAdminServer.HandleEmergencyStop(player)
    elseif action == "view_logs" then
        TrainSignalAdminServer.HandleViewLogs(player, unpack(args))
    -- Add more action handlers
    end
    
    -- Log the action
    TrainSignalAdminServer.LogAction(player, action, args)
end

function TrainSignalAdminServer.HandleViewUsers(player)
    local users = {}
    for _, p in ipairs(Players:GetPlayers()) do
        local userData = TrainSignalAdminServer.GetUserData(p)
        table.insert(users, {
            id = p.UserId,
            name = p.Name,
            rank = userData.rank,
            status = userData.status
        })
    end
    
    adminEvent:FireClient(player, "users_list", users)
end

function TrainSignalAdminServer.HandleSystemStatus(player)
    local status = {
        uptime = os.time() - _G.SystemStartTime,
        activeSignals = #workspace.Signals:GetChildren(),
        activeRoutes = #workspace.Routes:GetChildren(),
        connectedPlayers = #Players:GetPlayers(),
        systemLoad = TrainSignalAdminServer.GetSystemLoad()
    }
    
    adminEvent:FireClient(player, "system_status", status)
end

function TrainSignalAdminServer.HandleEmergencyStop(player)
    -- Implement emergency stop logic
    -- This should coordinate with the main signal system
    _G.EmergencyStop = true
    
    -- Notify all clients
    for _, p in ipairs(Players:GetPlayers()) do
        adminEvent:FireClient(p, "emergency_stop", {
            initiator = player.Name,
            timestamp = os.time()
        })
    end
end

function TrainSignalAdminServer.HandleViewLogs(player, filter)
    local logs = TrainSignalAdminServer.GetRecentLogs(filter)
    adminEvent:FireClient(player, "logs", logs)
end

-- Cleanup Tasks

function TrainSignalAdminServer.StartCleanupTasks()
    spawn(function()
        while wait(60) do
            -- Clean up expired sessions
            for userId, session in pairs(securityCache.activeSessions) do
                if os.time() - session.startTime > SECURITY_SETTINGS.sessionDuration then
                    securityCache.activeSessions[userId] = nil
                end
            end
            
            -- Clean up rate limit counters
            for userId, actions in pairs(securityCache.actionCounts) do
                if os.time() - actions.lastReset >= 60 then
                    securityCache.actionCounts[userId] = nil
                end
            end
            
            -- Clean up lockouts
            for userId, lockTime in pairs(securityCache.lockedAccounts) do
                if os.time() - lockTime >= SECURITY_SETTINGS.lockoutDuration then
                    securityCache.lockedAccounts[userId] = nil
                end
            end
        end
    end)
end

-- Error Handling

function TrainSignalAdminServer.NotifyError(player, message)
    adminEvent:FireClient(player, "error", {
        message = message,
        timestamp = os.time()
    })
end

-- Connect RemoteEvent
adminEvent.OnServerEvent:Connect(function(player, action, ...)
    TrainSignalAdminServer.HandleAdminAction(player, action, ...)
end)

-- Initialize on server start
TrainSignalAdminServer.Initialize()

return TrainSignalAdminServer