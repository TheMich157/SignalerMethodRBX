local TrainSignalAdmin = {}

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

-- Constants
local GROUP_ID = 35690715  -- Replace with your actual group ID
local ADMIN_RANKS = {
    [255] = { 
        name = "SR-ADMIN",
        permissions = "all",
        commands = {
            "emergency_stop", "reset_all", "manage_staff", "view_all_logs",
            "manage_bans", "manage_system", "override_signals", "manage_permissions",
            "manage_training", "view_analytics", "full_override"
        }
    },
    [254] = { 
        name = "ADMIN",
        permissions = {
            "manage_signals", "manage_users", "view_logs", "manage_routes",
            "emergency_control", "ban_users", "manage_training", "view_analytics"
        },
        commands = {
            "emergency_stop", "reset_signals", "ban_user", "manage_trainers",
            "view_reports", "manage_routes", "override_signals"
        }
    },
    [253] = { 
        name = "MOD",
        permissions = {
            "view_signals", "moderate_users", "view_logs", "manage_basic_routes",
            "emergency_alert"
        },
        commands = {
            "alert_admin", "reset_basic_signals", "temporary_ban", "view_reports",
            "manage_basic_routes"
        }
    },
    [252] = { 
        name = "SUPPORT",
        permissions = {
            "view_signals", "help_users", "view_basic_logs", "report_issues"
        },
        commands = {
            "alert_mod", "view_status", "help_request", "report_issue"
        }
    }
}

-- Check if player has admin permissions
-- Rank cache to reduce repeated group API calls
local rankCache = {}

local function cleanRankCache()
    local now = os.time()
    for userId, entry in pairs(rankCache) do
        if now - entry.timestamp > 300 then -- 5 minutes cache
            rankCache[userId] = nil
        end
    end
end

-- Get player's rank in the configured group (cached)
function TrainSignalAdmin.GetPlayerRank(player)
    if not player or not player.UserId then return 0 end

    if GROUP_ID == 0 then
        warn("TrainSignalAdmin: GROUP_ID is not configured. Set GROUP_ID to your admin group id.")
        return 0
    end

    local cached = rankCache[player.UserId]
    if cached and os.time() - cached.timestamp < 300 then
        return cached.rank
    end

    cleanRankCache()
    local ok, rank = pcall(function()
        return player:GetRankInGroup(GROUP_ID)
    end)

    if ok and rank then
        rankCache[player.UserId] = { rank = rank, timestamp = os.time() }
        return rank
    end

    return 0
end

function TrainSignalAdmin.IsAdmin(player)
    local rank = TrainSignalAdmin.GetPlayerRank(player)
    return ADMIN_RANKS[rank] ~= nil
end

-- Get admin level name
-- Get admin level name
function TrainSignalAdmin.GetAdminLevel(player)
    local rank = TrainSignalAdmin.GetPlayerRank(player)
    if not rank or rank == 0 then return nil end
    return ADMIN_RANKS[rank] and ADMIN_RANKS[rank].name or nil
end

-- Check if player has specific permission
function TrainSignalAdmin.HasPermission(player, permission)
    local rank = TrainSignalAdmin.GetPlayerRank(player)
    local adminData = ADMIN_RANKS[rank]
    if not adminData then return false end

    if adminData.permissions == "all" or adminData.permissions == "ALL" then
        return true
    end

    if type(adminData.permissions) == "table" then
        return table.find(adminData.permissions, permission) ~= nil
    end

    return false
end

-- Utility: set the admin group id at runtime
function TrainSignalAdmin.SetGroupId(id)
    if type(id) ~= "number" then return false end
    GROUP_ID = id
    -- clear cache to ensure fresh ranks
    rankCache = {}
    return true
end

-- Utility: refresh the rank cache manually
function TrainSignalAdmin.RefreshRankCache()
    rankCache = {}
end

-- Handle admin commands
function TrainSignalAdmin.HandleCommand(player, command, ...)
    local rank = TrainSignalAdmin.GetPlayerRank(player)
    local adminData = ADMIN_RANKS[rank]
    
    if not adminData then
        return false, "You don't have staff permissions"
    end
    
    -- Check if player has access to this command
    local hasCommand = false
    if adminData.permissions == "all" then
        hasCommand = true
    else
        hasCommand = table.find(adminData.commands, command) ~= nil
    end
    
    if not hasCommand then
        return false, "You don't have permission to use this command"
    end
    
    local args = {...}
    
    -- SR-ADMIN exclusive commands
    if command == "full_override" or command == "manage_permissions" then
        if rank == 255 then  -- SR-ADMIN only
            -- Full system override logic here
            return true, command == "full_override" and "System override initiated" or "Permissions updated"
        end
        return false, "This command requires SR-ADMIN permissions"

    -- Emergency commands (SR-ADMIN and ADMIN only)
    elseif command == "emergency_stop" then
        if rank >= 254 then  -- SR-ADMIN and ADMIN
            -- Emergency stop logic here
            return true, "Emergency stop initiated"
        end
        return false, "This command requires ADMIN or higher"
    
    -- Signal management commands
    elseif command == "reset_signals" then
        if rank == 255 then  -- SR-ADMIN
            -- Full system reset logic
            return true, "Complete system reset successful"
        elseif rank == 254 then  -- ADMIN
            -- Standard signal reset logic
            return true, "All signals reset successfully"
        elseif rank == 253 then  -- MOD
            -- Basic signal reset logic
            return true, "Basic signals reset successfully"
        end
    
    -- User management commands
    elseif command == "ban_user" then
        if rank >= 254 then  -- ADMIN and SR-ADMIN
            -- Permanent ban logic
            return true, "User permanently banned"
        elseif rank == 253 then  -- MOD
            -- Temporary ban logic
            return true, "User temporarily banned"
        end
    
    -- Route management commands
    elseif command == "manage_routes" then
        if rank >= 254 then  -- ADMIN and SR-ADMIN
            -- Full route management
            return true, "Route management complete"
        elseif rank == 253 then  -- MOD
            -- Basic route management
            return true, "Basic route management complete"
        end
    
    -- Reporting commands (all staff)
    elseif command == "report_issue" then
        -- Log the report with staff rank
        local reportId = TrainSignalAdmin.LogReport(player, adminData.name, table.concat(args, " "))
        return true, "Report #" .. reportId .. " submitted"
    
    -- Alert commands
    elseif command == "alert_admin" then
        if rank >= 253 then  -- MOD and higher
            -- Send alert to admins
            return true, "Admins have been notified"
        end
    elseif command == "alert_mod" then
        if rank >= 252 then  -- SUPPORT and higher
            -- Send alert to mods
            return true, "Moderators have been notified"
        end
    
    -- View commands
    elseif command == "view_reports" then
        if rank >= 253 then  -- MOD and higher
            -- Show full reports
            return true, "Displaying all reports"
        elseif rank == 252 then  -- SUPPORT
            -- Show basic reports
            return true, "Displaying basic reports"
        end
    
    -- Help system commands
    elseif command == "help_request" then
        if rank >= 252 then  -- All staff
            -- Handle help request
            return true, "Help request processed"
        end
    end
    
    return false, "Unknown command"
end

-- Create RemoteFunction for admin commands
local adminFunction = Instance.new("RemoteFunction")
adminFunction.Name = "TrainSignalAdminCommand"
adminFunction.Parent = ReplicatedStorage

-- Handle remote calls
adminFunction.OnServerInvoke = function(player, command, ...)
    return TrainSignalAdmin.HandleCommand(player, command, ...)
end

return TrainSignalAdmin