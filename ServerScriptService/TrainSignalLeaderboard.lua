--[[
    Train Signal Leaderboard Module
    Author: Michal
    Location in Roblox:
    -> ServerScriptService
        -> TrainSignalCore
            -> TrainSignalLeaderboard (ModuleScript)
    
    This module manages leaderboards and player rankings.
    Must be placed within TrainSignalCore folder in ServerScriptService.
]]

local TrainSignalLeaderboard = {}

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local ServerScriptService = game:GetService("ServerScriptService")

-- Get other modules
local TrainSignalStats = require(ServerScriptService:WaitForChild("TrainSignalStats"))
local TrainSignalRanks = require(ServerScriptService:WaitForChild("TrainSignalRanks"))

-- Constants
local LEADERBOARD_CATEGORIES = {
    OVERALL = {
        name = "Overall Ranking",
        sortBy = "xp",
        updateInterval = 300, -- 5 minutes
        displayLimit = 100
    },
    OPERATIONS = {
        name = "Signal Operations",
        sortBy = "signalOperations",
        updateInterval = 120, -- 2 minutes
        displayLimit = 50
    },
    SAFETY = {
        name = "Safety Rating",
        sortBy = "safetyScore",
        updateInterval = 180, -- 3 minutes
        displayLimit = 50
    },
    TRAINING = {
        name = "Training Excellence",
        sortBy = "trainingRating",
        updateInterval = 300, -- 5 minutes
        displayLimit = 50
    },
    ROUTES = {
        name = "Route Mastery",
        sortBy = "routesCompleted",
        updateInterval = 240, -- 4 minutes
        displayLimit = 50
    },
    WEEKLY = {
        name = "Weekly Stars",
        sortBy = "weeklyScore",
        updateInterval = 600, -- 10 minutes
        displayLimit = 25,
        resetInterval = 604800 -- 1 week
    }
}

-- Cache for leaderboard data
local leaderboardCache = {
    -- [category] = {
    --     lastUpdate = timestamp,
    --     data = {...}
    -- }
}

-- Create RemoteEvent for leaderboard updates
local leaderboardEvent = ReplicatedStorage:FindFirstChild("TrainSignalLeaderboard")
if not leaderboardEvent then
    leaderboardEvent = Instance.new("RemoteEvent")
    leaderboardEvent.Name = "TrainSignalLeaderboard"
    leaderboardEvent.Parent = ReplicatedStorage
end

-- Try to require the server-side dispatch helper (optional)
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

-- Calculate player score for a category
local function CalculateScore(player, category)
    local stats = TrainSignalStats.GetStats(player)
    local data = TrainSignalRanks.LoadPlayerData(player)
    
    if category == "OVERALL" then
        return data.xp or 0
    elseif category == "OPERATIONS" then
        local ops = stats.OPERATIONS or {}
        return (ops.signalOperations or 0) + (ops.perfectTimings or 0) * 2
    elseif category == "SAFETY" then
        local perf = stats.PERFORMANCE or {}
        return perf.safetyScore or 0
    elseif category == "TRAINING" then
        local perf = stats.PERFORMANCE or {}
        return perf.trainingRating or 0
    elseif category == "ROUTES" then
        local routes = stats.ROUTES or {}
        return (routes.routesCompleted or 0) + (routes.onTimeArrivals or 0) * 1.5
    elseif category == "WEEKLY" then
        return data.weeklyScore or 0
    end
    
    return 0
end

-- Update leaderboard for a category
function TrainSignalLeaderboard.UpdateLeaderboard(category)
    if not LEADERBOARD_CATEGORIES[category] then return end
    
    local cache = leaderboardCache[category]
    if cache and os.time() - cache.lastUpdate < LEADERBOARD_CATEGORIES[category].updateInterval then
        return cache.data -- Return cached data if still valid
    end
    
    -- Collect scores for all online players
    local scores = {}
    for _, player in pairs(game:GetService("Players"):GetPlayers()) do
        local score = CalculateScore(player, category)
        table.insert(scores, {
            userId = player.UserId,
            name = player.Name,
            score = score,
            rank = (TrainSignalRanks.GetRank(player) or {id = 1}).id,
            displayData = {
                xp = TrainSignalRanks.LoadPlayerData(player).xp,
                achievements = #(TrainSignalRanks.LoadPlayerData(player).achievements or {})
            }
        })
    end
    
    -- Sort scores
    table.sort(scores, function(a, b)
        return a.score > b.score
    end)
    
    -- Limit to display amount
    if #scores > LEADERBOARD_CATEGORIES[category].displayLimit then
        for i = LEADERBOARD_CATEGORIES[category].displayLimit + 1, #scores do
            scores[i] = nil
        end
    end
    
    -- Cache the results
    leaderboardCache[category] = {
        lastUpdate = os.time(),
        data = scores
    }
    
    -- Notify all clients
    leaderboardEvent:FireAllClients("leaderboard_update", {
        category = category,
        data = scores,
        timestamp = os.time()
    })
    -- Notify dispatch (optional) so dispatch UI can show an alert
    if Dispatch then
        pcall(function()
            Dispatch.BroadcastAlert("info", "Leaderboard updated: " .. tostring(category))
        end)
    end
    
    return scores
end

-- Get leaderboard data
function TrainSignalLeaderboard.GetLeaderboard(category)
    if not LEADERBOARD_CATEGORIES[category] then
        return nil, "Invalid category"
    end
    
    return TrainSignalLeaderboard.UpdateLeaderboard(category)
end

-- Get player ranking in category
function TrainSignalLeaderboard.GetPlayerRanking(player, category)
    if not player or not LEADERBOARD_CATEGORIES[category] then
        return nil
    end
    
    local leaderboard = TrainSignalLeaderboard.GetLeaderboard(category)
    local playerScore = CalculateScore(player, category)
    
    -- Find player's position
    local position = 0
    for i, entry in ipairs(leaderboard) do
        if entry.userId == player.UserId then
            position = i
            break
        end
    end
    
    return {
        position = position,
        score = playerScore,
        total = #leaderboard
    }
end

-- Reset weekly leaderboard
function TrainSignalLeaderboard.ResetWeekly()
    local players = game:GetService("Players"):GetPlayers()
    for _, player in pairs(players) do
        local data = TrainSignalRanks.LoadPlayerData(player)
        data.weeklyScore = 0
        TrainSignalRanks.SavePlayerData(player)
    end
    
    -- Clear cache
    leaderboardCache["WEEKLY"] = nil
    
    -- Update leaderboard
    TrainSignalLeaderboard.UpdateLeaderboard("WEEKLY")
    
    -- Notify clients
    leaderboardEvent:FireAllClients("weekly_reset")
end

-- Award weekly prizes
function TrainSignalLeaderboard.AwardWeeklyPrizes()
    local leaderboard = TrainSignalLeaderboard.GetLeaderboard("WEEKLY")
    
    -- Award prizes based on position
    for position, entry in ipairs(leaderboard) do
        local player = game:GetService("Players"):GetPlayerByUserId(entry.userId)
        if player then
            local prize = 0
            if position == 1 then
                prize = 1000 -- 1st place
            elseif position == 2 then
                prize = 750 -- 2nd place
            elseif position == 3 then
                prize = 500 -- 3rd place
            elseif position <= 10 then
                prize = 250 -- Top 10
            elseif position <= 25 then
                prize = 100 -- Top 25
            end
            
            if prize > 0 then
                TrainSignalRanks.AwardXP(player, prize, "Weekly Leaderboard Reward - Position " .. position)
            end
        end
    end
end

-- Initialize weekly reset timer
do
    local function CheckWeeklyReset()
        local currentTime = os.time()
        local timeInfo = os.date("*t", currentTime)
        
        -- Reset on Sunday at midnight
        if timeInfo.wday == 1 and timeInfo.hour == 0 and timeInfo.min == 0 then
            TrainSignalLeaderboard.AwardWeeklyPrizes()
            TrainSignalLeaderboard.ResetWeekly()
        end
    end
    
    -- Check every minute
    spawn(function()
        while wait(60) do
            CheckWeeklyReset()
        end
    end)
end

-- Auto-update leaderboards
spawn(function()
    while wait(60) do -- Check every minute
        for category, config in pairs(LEADERBOARD_CATEGORIES) do
            local cache = leaderboardCache[category]
            if not cache or os.time() - cache.lastUpdate >= config.updateInterval then
                TrainSignalLeaderboard.UpdateLeaderboard(category)
            end
        end
    end
end)

return TrainSignalLeaderboard