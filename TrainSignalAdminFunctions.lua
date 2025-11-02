--[[
    Train Signal Admin Functions Module
    Author: Michal
    Location in Roblox:
    -> ServerScriptService
        -> TrainSignalAdmin
            -> TrainSignalAdminFunctions (ModuleScript)
    
    This module provides core admin functionality and permissions management.
    Must be placed within TrainSignalAdmin folder in ServerScriptService.
]]

local TrainSignalAdmin = {}

-- Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Services
local DataStoreService = game:GetService("DataStoreService")
local PlayerData = DataStoreService:GetDataStore("TrainSignalPlayerData")

-- Constants
local ADMIN_GROUP_ID = 12345  -- Replace with your actual admin group ID
local MIN_ADMIN_RANK = 100    -- Minimum rank to be considered admin

-- Rank and XP Constants
local RANKS = {
    [1] = {name = "Trainee", xpRequired = 0},
    [2] = {name = "Operator", xpRequired = 101},
    [3] = {name = "Senior Operator", xpRequired = 501},
    [4] = {name = "Instructor", xpRequired = 1501},
    [5] = {name = "Admin", xpRequired = 5001}
}

local XP_REWARDS = {
    SIGNAL_CHANGE = 10,
    SHUNTING = 15,
    EMERGENCY_STOP = -20,
    PERFECT_TIMING = 5,
    TRAINING_COMPLETE = 50,
    CERTIFICATION_PASS = 100,
    TEACHING = 25,
    SCENARIO_CREATION = 30,
    ROUTE_COMPLETION = {
        BASIC = 25,
        MEDIUM = 50,
        COMPLEX = 100
    }
}

-- Admin permission states
local adminPermissions = {
    -- [userId] = {
    --     isAdmin = true/false,
    --     bypassCooldown = true/false,
    --     canLockOthers = true/false,
    --     unlimitedDuration = true/false
    -- }
}

-- Lock states for controls
local controlLocks = {
    [userId] = {
         lockedBy = adminUserId,
        lockedAt = timestamp,
       duration = seconds,
        expiresAt = timestamp,
         reason = "reason string"
    }
}

-- Create or get admin status RemoteEvent
local adminStatusEvent = ReplicatedStorage:FindFirstChild("TrainSignalAdminStatus")
if not adminStatusEvent then
    adminStatusEvent = Instance.new("RemoteEvent")
    adminStatusEvent.Name = "TrainSignalAdminStatus"
    adminStatusEvent.Parent = ReplicatedStorage
end

-- Permission checks
function TrainSignalAdmin.GetPlayerRank(player)
    if not player then return 1 end -- Default to Trainee
    
    if not player.TrainSignalData then
        TrainSignalAdmin.LoadPlayerData(player)
    end
    
    return player.TrainSignalData.rank or 1
end

function TrainSignalAdmin.IsAdmin(player)
    if not player then return false end
    
    -- Check cached permissions
    if adminPermissions[player.UserId] then
        return adminPermissions[player.UserId].isAdmin
    end
    
    -- Check if player is in admin group with sufficient rank
    local isAdmin = false
    if ADMIN_GROUP_ID then
        local rank = player:GetRankInGroup(ADMIN_GROUP_ID)
        isAdmin = rank >= MIN_ADMIN_RANK
    end
    
    -- Also check player's training rank
    if not isAdmin and TrainSignalAdmin.GetPlayerRank(player) >= 5 then
        isAdmin = true
    end
    
    -- Cache the result
    adminPermissions[player.UserId] = {
        isAdmin = isAdmin,
        bypassCooldown = isAdmin,
        canLockOthers = isAdmin,
        unlimitedDuration = isAdmin
    }
    
    return isAdmin
end

function TrainSignalAdmin.IsInstructor(player)
    return TrainSignalAdmin.GetPlayerRank(player) >= 4
end

function TrainSignalAdmin.IsSeniorOperator(player)
    return TrainSignalAdmin.GetPlayerRank(player) >= 3
end

function TrainSignalAdmin.IsOperator(player)
    return TrainSignalAdmin.GetPlayerRank(player) >= 2
end

function TrainSignalAdmin.CanBypassCooldown(player)
    return TrainSignalAdmin.IsInstructor(player) or 
           (adminPermissions[player.UserId] and adminPermissions[player.UserId].bypassCooldown)
end

-- Lock player controls
function TrainSignalAdmin.LockPlayerControls(targetPlayer, adminPlayer, duration, reason)
    if not targetPlayer or not adminPlayer then return false, "Invalid players" end
    
    -- Check admin permissions
    if not TrainSignalAdmin.IsAdmin(adminPlayer) then
        return false, "Insufficient permissions"
    end
    
    -- Get admin permissions
    local adminPerms = adminPermissions[adminPlayer.UserId]
    if not adminPerms.canLockOthers then
        return false, "No lock permission"
    end
    
    -- Validate duration
    local maxDuration = adminPerms.unlimitedDuration and math.huge or 3600 -- 1 hour max for non-unlimited
    duration = math.min(duration or 300, maxDuration) -- Default 5 minutes, capped at max
    
    -- Set lock
    local now = tick()
    controlLocks[targetPlayer.UserId] = {
        lockedBy = adminPlayer.UserId,
        lockedAt = now,
        duration = duration,
        expiresAt = now + duration,
        reason = reason or "Administrative action"
    }
    
    -- Notify target player
    local lockEvent = ReplicatedStorage:FindFirstChild("TrainSignalLockUpdate")
    if lockEvent then
        lockEvent:FireClient(targetPlayer, true, duration)
    end
    
    return true, string.format("Locked controls for %s for %d seconds", targetPlayer.Name, duration)
end

-- Certification Management
function TrainSignalAdmin.GrantCertification(grantor, targetPlayer, certType)
    if not (TrainSignalAdmin.IsAdmin(grantor) or TrainSignalAdmin.IsInstructor(grantor)) then
        return false, "Insufficient permissions"
    end
    
    if not targetPlayer.TrainSignalData then
        TrainSignalAdmin.LoadPlayerData(targetPlayer)
    end
    
    targetPlayer.TrainSignalData.certifications[certType] = {
        grantedBy = grantor.Name,
        grantedAt = os.time(),
        active = true
    }
    
    TrainSignalAdmin.SavePlayerData(targetPlayer)
    adminStatusEvent:FireClient(targetPlayer, "certificationGranted", certType)
    TrainSignalAdmin.AwardXP(targetPlayer, XP_REWARDS.CERTIFICATION_PASS, "certification in " .. certType)
    return true
end

function TrainSignalAdmin.RevokeCertification(admin, targetPlayer, certType)
    if not TrainSignalAdmin.IsAdmin(admin) then
        return false, "Insufficient permissions"
    end
    
    if not targetPlayer.TrainSignalData then
        TrainSignalAdmin.LoadPlayerData(targetPlayer)
    end
    
    if targetPlayer.TrainSignalData.certifications[certType] then
        targetPlayer.TrainSignalData.certifications[certType].active = false
        targetPlayer.TrainSignalData.certifications[certType].revokedBy = admin.Name
        targetPlayer.TrainSignalData.certifications[certType].revokedAt = os.time()
    end
    
    TrainSignalAdmin.SavePlayerData(targetPlayer)
    adminStatusEvent:FireClient(targetPlayer, "certificationRevoked", certType)
    return true
end

-- Route Management
function TrainSignalAdmin.CompleteRoute(player, routeId, performance)
    if not player.TrainSignalData then
        TrainSignalAdmin.LoadPlayerData(player)
    end
    
    local xpReward = XP_REWARDS.ROUTE_COMPLETION.BASIC
    if performance == "medium" then
        xpReward = XP_REWARDS.ROUTE_COMPLETION.MEDIUM
    elseif performance == "complex" then
        xpReward = XP_REWARDS.ROUTE_COMPLETION.COMPLEX
    end
    
    player.TrainSignalData.stats.routesCompleted = player.TrainSignalData.stats.routesCompleted + 1
    TrainSignalAdmin.AwardXP(player, xpReward, "completing route " .. routeId)
    TrainSignalAdmin.CheckAchievements(player)
    
    return true
end

-- Signal Operation Stats
function TrainSignalAdmin.RecordSignalOperation(player, operationType)
    if not player.TrainSignalData then
        TrainSignalAdmin.LoadPlayerData(player)
    end
    
    player.TrainSignalData.stats.signalOperations = player.TrainSignalData.stats.signalOperations + 1
    
    local xpReward = XP_REWARDS.SIGNAL_CHANGE
    if operationType == "shunting" then
        xpReward = XP_REWARDS.SHUNTING
    elseif operationType == "emergency" then
        xpReward = XP_REWARDS.EMERGENCY_STOP
    end
    
    TrainSignalAdmin.AwardXP(player, xpReward, operationType .. " operation")
    TrainSignalAdmin.CheckAchievements(player)
    
    return true
end

-- Unlock player controls
function TrainSignalAdmin.UnlockPlayerControls(targetPlayer, adminPlayer)
    if not targetPlayer or not adminPlayer then return false, "Invalid players" end
    
    -- Check admin permissions
    if not TrainSignalAdmin.IsAdmin(adminPlayer) then
        return false, "Insufficient permissions"
    end
    
    -- Remove lock
    local lock = controlLocks[targetPlayer.UserId]
    if not lock then
        return false, "Player not locked"
    end
    
    -- Only the admin who locked or higher-ranked admins can unlock
    if lock.lockedBy ~= adminPlayer.UserId and not adminPermissions[adminPlayer.UserId].unlimitedDuration then
        return false, "Cannot unlock - locked by different admin"
    end
    
    controlLocks[targetPlayer.UserId] = nil
    
    -- Notify target player
    local lockEvent = ReplicatedStorage:FindFirstChild("TrainSignalLockUpdate")
    if lockEvent then
        lockEvent:FireClient(targetPlayer, false, 0)
    end
    
    return true, string.format("Unlocked controls for %s", targetPlayer.Name)
end

-- Check if player is locked
function TrainSignalAdmin.IsPlayerLocked(player)
    if not player then return false end
    
    local lock = controlLocks[player.UserId]
    if not lock then return false end
    
    -- Check if lock has expired
    if tick() >= lock.expiresAt then
        controlLocks[player.UserId] = nil
        return false
    end
    
    return true, lock
end

-- Grant temporary admin permissions
function TrainSignalAdmin.GrantTemporaryAdmin(targetPlayer, adminPlayer, duration)
    if not TrainSignalAdmin.IsAdmin(adminPlayer) then
        return false, "Insufficient permissions"
    end
    
    -- Set temporary admin permissions
    adminPermissions[targetPlayer.UserId] = {
        isAdmin = true,
        bypassCooldown = true,
        canLockOthers = true,
        unlimitedDuration = false,
        expiresAt = tick() + (duration or 3600) -- Default 1 hour
    }
    
    -- Notify the player
    adminStatusEvent:FireClient(targetPlayer, true, duration)
    
    return true, string.format("Granted temporary admin to %s for %d seconds", targetPlayer.Name, duration or 3600)
end

-- Player Data Management
function TrainSignalAdmin.CreateDefaultPlayerData()
    return {
        rank = 1,
        xp = 0,
        certifications = {},
        achievements = {},
        trainingSessions = {},
        stats = {
            signalOperations = 0,
            successfulTraining = 0,
            routesCompleted = 0,
            teachingHours = 0
        },
        cooldownRemoved = false
    }
end

function TrainSignalAdmin.SavePlayerData(player)
    local success, err = pcall(function()
        PlayerData:SetAsync(tostring(player.UserId), player.TrainSignalData)
    end)
    return success, err
end

function TrainSignalAdmin.LoadPlayerData(player)
    local success, data = pcall(function()
        return PlayerData:GetAsync(tostring(player.UserId))
    end)
    if success and data then
        player.TrainSignalData = data
        return data
    end
    player.TrainSignalData = TrainSignalAdmin.CreateDefaultPlayerData()
    return player.TrainSignalData
end

-- XP Management
function TrainSignalAdmin.AwardXP(player, amount, reason)
    if not player.TrainSignalData then
        TrainSignalAdmin.LoadPlayerData(player)
    end
    
    player.TrainSignalData.xp = player.TrainSignalData.xp + amount
    
    -- Check for rank up
    local newRank = player.TrainSignalData.rank
    for rank, info in pairs(RANKS) do
        if player.TrainSignalData.xp >= info.xpRequired and rank > newRank then
            newRank = rank
        end
    end
    
    if newRank > player.TrainSignalData.rank then
        player.TrainSignalData.rank = newRank
        adminStatusEvent:FireClient(player, "rankUp", RANKS[newRank].name)
    end
    
    TrainSignalAdmin.SavePlayerData(player)
    adminStatusEvent:FireClient(player, "xpGained", {amount = amount, reason = reason})
    return true
end

-- Training System
function TrainSignalAdmin.StartTraining(player, moduleType)
    if not player.TrainSignalData then
        TrainSignalAdmin.LoadPlayerData(player)
    end
    
    player.TrainSignalData.trainingSessions[moduleType] = {
        startTime = os.time(),
        progress = 0,
        complete = false
    }
    
    TrainSignalAdmin.SavePlayerData(player)
    adminStatusEvent:FireClient(player, "trainingStarted", moduleType)
    return true
end

function TrainSignalAdmin.CompleteTraining(player, moduleType)
    if not player.TrainSignalData then return false, "No player data" end
    
    if player.TrainSignalData.trainingSessions[moduleType] then
        player.TrainSignalData.trainingSessions[moduleType].complete = true
        player.TrainSignalData.trainingSessions[moduleType].completedAt = os.time()
        TrainSignalAdmin.AwardXP(player, XP_REWARDS.TRAINING_COMPLETE, "completing " .. moduleType .. " training")
    end
    
    TrainSignalAdmin.SavePlayerData(player)
    return true
end

-- Achievement System
function TrainSignalAdmin.CheckAchievements(player)
    if not player.TrainSignalData then return end
    
    local data = player.TrainSignalData
    
    -- Signal Master Achievement
    if data.stats.signalOperations >= 100 and not data.achievements.signalMaster then
        data.achievements.signalMaster = true
        TrainSignalAdmin.AwardXP(player, 200, "Signal Master Achievement")
    end
    
    -- Teacher's Pride Achievement
    if data.stats.successfulTraining >= 10 and not data.achievements.teachersPride then
        data.achievements.teachersPride = true
        TrainSignalAdmin.AwardXP(player, 300, "Teacher's Pride Achievement")
    end
    
    TrainSignalAdmin.SavePlayerData(player)
end

-- Handle player joining
Players.PlayerAdded:Connect(function(player)
    TrainSignalAdmin.LoadPlayerData(player)
end)

-- Handle player removing
Players.PlayerRemoving:Connect(function(player)
    -- Save player data
    if player.TrainSignalData then
        TrainSignalAdmin.SavePlayerData(player)
    end
    
    -- Clean up admin permissions
    adminPermissions[player.UserId] = nil
    -- Clean up locks
    controlLocks[player.UserId] = nil
end)

return TrainSignalAdmin