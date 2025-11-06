--[[
    Train Signal Stats Module
    Author: Michal
    Location in Roblox:
    -> ServerScriptService
        -> TrainSignalCore
            -> TrainSignalStats (ModuleScript)
    
    This module tracks and manages player statistics.
    Must be placed within TrainSignalCore folder in ServerScriptService.
]]

local TrainSignalStats = {}

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

-- Get other modules
local TrainSignalRanks = require(ServerScriptService:WaitForChild("TrainSignalRanks"))
local TrainSignalAchievements = require(ServerScriptService:WaitForChild("TrainSignalAchievements"))

-- Constants
local STAT_CATEGORIES = {
    OPERATIONS = {
        signalOperations = 0,
        shuntingOperations = 0,
        emergencyStops = 0,
        perfectTimings = 0,
        incidents = 0
    },
    TRAINING = {
        modulesCompleted = 0,
        traineesHelped = 0,
        certificationsPassed = 0,
        teachingHours = 0
    },
    ROUTES = {
        routesCompleted = 0,
        onTimeArrivals = 0,
        schedulesManaged = 0,
        networkOptimizations = 0
    },
    PERFORMANCE = {
        timingAccuracy = 0,
        safetyScore = 100,
        efficiencyRating = 0,
        trainingRating = 0
    },
    MULTIPLIERS = {
        signalMultiplier = 1,
        trainingMultiplier = 1,
        routeMultiplier = 1
    }
}

-- Create RemoteEvent for stat updates
local statsEvent = ReplicatedStorage:FindFirstChild("TrainSignalStats")
if not statsEvent then
    statsEvent = Instance.new("RemoteEvent")
    statsEvent.Name = "TrainSignalStats"
    statsEvent.Parent = ReplicatedStorage
end

-- Initialize stats for new player
function TrainSignalStats.InitializeStats(player)
    local data = TrainSignalRanks.LoadPlayerData(player)
    if not data.stats then
        data.stats = {}
        for category, defaults in pairs(STAT_CATEGORIES) do
            data.stats[category] = table.clone(defaults)
        end
        TrainSignalRanks.SavePlayerData(player)
    end
    return data.stats
end

-- Record operation statistics
function TrainSignalStats.RecordOperation(player, operationType, success, details)
    if not player then return false end
    
    local data = TrainSignalRanks.LoadPlayerData(player)
    if not data.stats then
        TrainSignalStats.InitializeStats(player)
    end
    
    -- Update operation counts
    data.stats.OPERATIONS.signalOperations = data.stats.OPERATIONS.signalOperations + 1
    
    if operationType == "shunting" then
        data.stats.OPERATIONS.shuntingOperations = data.stats.OPERATIONS.shuntingOperations + 1
    elseif operationType == "emergency" then
        data.stats.OPERATIONS.emergencyStops = data.stats.OPERATIONS.emergencyStops + 1
    end
    
    -- Record timing accuracy if provided
    if details and details.timing then
        local timingAccuracy = details.timing
        data.stats.PERFORMANCE.timingAccuracy = 
            (data.stats.PERFORMANCE.timingAccuracy * (data.stats.OPERATIONS.signalOperations - 1) + timingAccuracy) 
            / data.stats.OPERATIONS.signalOperations
            
        if timingAccuracy >= 0.95 then
            data.stats.OPERATIONS.perfectTimings = data.stats.OPERATIONS.perfectTimings + 1
        end
    end
    
    -- Update incidents if operation failed
    if not success then
        data.stats.OPERATIONS.incidents = data.stats.OPERATIONS.incidents + 1
        -- Adjust safety score
        data.stats.PERFORMANCE.safetyScore = math.max(0, 
            data.stats.PERFORMANCE.safetyScore - (5 / math.max(1, data.stats.OPERATIONS.signalOperations)))
    end
    
    -- Calculate efficiency rating
    data.stats.PERFORMANCE.efficiencyRating = 
        (data.stats.OPERATIONS.perfectTimings / math.max(1, data.stats.OPERATIONS.signalOperations)) * 100
    
    -- Apply multipliers to XP rewards
    local XP_REWARDS = TrainSignalRanks.XP_CONFIG and TrainSignalRanks.XP_CONFIG.XP_REWARDS or {}
    local baseXP = XP_REWARDS[string.upper(operationType)] or (XP_REWARDS.SIGNAL_CHANGE or 10)
    local multipliedXP = baseXP * data.stats.MULTIPLIERS.signalMultiplier
    
    -- Award XP with multiplier
    if success then
        TrainSignalRanks.AwardXP(player, multipliedXP, operationType .. " operation")
    end
    
    -- Check achievements
    TrainSignalAchievements.CheckAchievements(player)
    
    -- Save updated stats
    TrainSignalRanks.SavePlayerData(player)
    
    -- Notify client
    statsEvent:FireClient(player, "stats_update", {
        category = "OPERATIONS",
        stats = data.stats.OPERATIONS,
        performance = data.stats.PERFORMANCE
    })
    
    return true
end

-- Record training statistics
function TrainSignalStats.RecordTraining(player, trainingType, success, details)
    if not player then return false end
    
    local data = TrainSignalRanks.LoadPlayerData(player)
    if not data.stats then
        TrainSignalStats.InitializeStats(player)
    end
    
    -- Update training stats
    if trainingType == "module_complete" then
        data.stats.TRAINING.modulesCompleted = data.stats.TRAINING.modulesCompleted + 1
    elseif trainingType == "certification_passed" then
        data.stats.TRAINING.certificationsPassed = data.stats.TRAINING.certificationsPassed + 1
    elseif trainingType == "trainee_helped" then
        data.stats.TRAINING.traineesHelped = data.stats.TRAINING.traineesHelped + 1
    end
    
    -- Update teaching hours if provided
    if details and details.hours then
        data.stats.TRAINING.teachingHours = data.stats.TRAINING.teachingHours + details.hours
    end
    
    -- Calculate training rating
    data.stats.PERFORMANCE.trainingRating = 
        (data.stats.TRAINING.traineesHelped * 10 + data.stats.TRAINING.modulesCompleted * 5) / 
        math.max(1, data.stats.TRAINING.teachingHours)
    
    -- Apply training multiplier to XP rewards
    local XP_REWARDS = TrainSignalRanks.XP_CONFIG and TrainSignalRanks.XP_CONFIG.XP_REWARDS or {}
    local baseXP = XP_REWARDS.TRAINING_COMPLETE or 50
    local multipliedXP = baseXP * data.stats.MULTIPLIERS.trainingMultiplier
    
    -- Award XP with multiplier
    if success then
        TrainSignalRanks.AwardXP(player, multipliedXP, trainingType)
    end
    
    -- Check achievements
    TrainSignalAchievements.CheckAchievements(player)
    
    -- Save updated stats
    TrainSignalRanks.SavePlayerData(player)
    
    -- Notify client
    statsEvent:FireClient(player, "stats_update", {
        category = "TRAINING",
        stats = data.stats.TRAINING,
        performance = data.stats.PERFORMANCE
    })
    
    return true
end

-- Record route statistics
function TrainSignalStats.RecordRoute(player, routeType, success, details)
    if not player then return false end
    
    local data = TrainSignalRanks.LoadPlayerData(player)
    if not data.stats then
        TrainSignalStats.InitializeStats(player)
    end
    
    -- Update route stats
    data.stats.ROUTES.routesCompleted = data.stats.ROUTES.routesCompleted + 1
    
    if details then
        if details.onTime then
            data.stats.ROUTES.onTimeArrivals = data.stats.ROUTES.onTimeArrivals + 1
        end
        if details.scheduleManaged then
            data.stats.ROUTES.schedulesManaged = data.stats.ROUTES.schedulesManaged + 1
        end
        if details.networkOptimized then
            data.stats.ROUTES.networkOptimizations = data.stats.ROUTES.networkOptimizations + 1
        end
    end
    
    -- Calculate route completion XP based on complexity
    local XP_REWARDS = TrainSignalRanks.XP_CONFIG and TrainSignalRanks.XP_CONFIG.XP_REWARDS or {}
    local ROUTE_XP = XP_REWARDS.ROUTE_COMPLETION or {BASIC = 25, MEDIUM = 50, COMPLEX = 100}
    local baseXP = ROUTE_XP[string.upper(routeType)] or ROUTE_XP.BASIC
    local multipliedXP = baseXP * data.stats.MULTIPLIERS.routeMultiplier
    
    -- Award XP with multiplier
    if success then
        TrainSignalRanks.AwardXP(player, multipliedXP, routeType .. " route completion")
    end
    
    -- Check achievements
    TrainSignalAchievements.CheckAchievements(player)
    
    -- Save updated stats
    TrainSignalRanks.SavePlayerData(player)
    
    -- Notify client
    statsEvent:FireClient(player, "stats_update", {
        category = "ROUTES",
        stats = data.stats.ROUTES
    })
    
    return true
end

-- Get player statistics
function TrainSignalStats.GetStats(player)
    if not player then return nil end
    
    local data = TrainSignalRanks.LoadPlayerData(player)
    if not data.stats then
        return TrainSignalStats.InitializeStats(player)
    end
    
    return data.stats
end

-- Get leaderboard for a specific category
function TrainSignalStats.GetLeaderboard(category, limit)
    local leaderboard = {}
    limit = limit or 100
    
    -- Collect stats from all online players
    for _, player in pairs(game:GetService("Players"):GetPlayers()) do
        local stats = TrainSignalStats.GetStats(player)
        if stats and stats[category] then
            table.insert(leaderboard, {
                player = player,
                stats = stats[category]
            })
        end
    end
    
    -- Sort based on relevant metric
    table.sort(leaderboard, function(a, b)
        if category == "OPERATIONS" then
            return (a.stats.signalOperations or 0) > (b.stats.signalOperations or 0)
        elseif category == "TRAINING" then
            return (a.stats.traineesHelped or 0) > (b.stats.traineesHelped or 0)
        elseif category == "ROUTES" then
            return (a.stats.routesCompleted or 0) > (b.stats.routesCompleted or 0)
        elseif category == "PERFORMANCE" then
            return (a.stats.efficiencyRating or 0) > (b.stats.efficiencyRating or 0)
        end
        return false
    end)
    
    -- Return top entries
    return table.move(leaderboard, 1, math.min(#leaderboard, limit), 1, {})
end

return TrainSignalStats