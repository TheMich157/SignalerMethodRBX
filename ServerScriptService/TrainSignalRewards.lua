--[[
    Train Signal Rewards Module
    Author: Michal
    Location in Roblox:
    -> ServerScriptService
        -> TrainSignalCore
            -> TrainSignalRewards (ModuleScript)
    
    This module manages player rewards and bonuses.
    Must be placed within TrainSignalCore folder in ServerScriptService.
]]

local TrainSignalRewards = {}

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

-- Get other modules
local TrainSignalRanks = require(ServerScriptService:WaitForChild("TrainSignalRanks"))
local TrainSignalStats = require(ServerScriptService:WaitForChild("TrainSignalStats"))


-- Constants
local REWARD_TYPES = {
    DAILY = {
        name = "Daily Rewards",
        baseXP = 100,
        streakBonus = 20, -- Additional XP per day streak
        maxStreak = 7,
        resetHours = 24
    },
    MILESTONE = {
        OPERATIONS = {
            [100] = {xp = 200, title = "Signal Novice"},
            [500] = {xp = 500, title = "Signal Expert"},
            [1000] = {xp = 1000, title = "Signal Master"},
            [5000] = {xp = 2000, title = "Signal Legend"}
        },
        TRAINING = {
            [10] = {xp = 1000, title = "Mentor"},
            [50] = {xp = 8000, title = "Senior Instructor"},
            [100] = {xp = 15000, title = "Master Trainer"}
        },
        ROUTES = {
            [50] = {xp = 400, title = "Route Planner"},
            [200] = {xp = 10000, title = "Network Controller"},
            [500] = {xp = 20000, title = "Network Master"}
        }
    },
    SPECIAL = {
        PERFECT_DAY = {
            name = "Perfect Day",
            requirement = function(stats)
                return stats.PERFORMANCE.timingAccuracy >= 0.95 and
                       stats.OPERATIONS.incidents == 0 and
                       stats.OPERATIONS.signalOperations >= 10
            end,
            reward = {xp = 500, title = "Perfectionist"}
        },
        SAFETY_EXPERT = {
            name = "Safety Expert",
            requirement = function(stats)
                return stats.PERFORMANCE.safetyScore >= 95 and
                       stats.OPERATIONS.signalOperations >= 100
            end,
            reward = {xp = 750, title = "Safety Champion"}
        },
        MASTER_TRAINER = {
            name = "Master Trainer",
            requirement = function(stats)
                return stats.TRAINING.traineesHelped >= 20 and
                       stats.PERFORMANCE.trainingRating >= 90
            end,
            reward = {xp = 1000, title = "Training Master"}
        }
    }
}

-- Create RemoteEvent for reward updates
local rewardEvent = ReplicatedStorage:FindFirstChild("TrainSignalRewards")
if not rewardEvent then
    rewardEvent = Instance.new("RemoteEvent")
    rewardEvent.Name = "TrainSignalRewards"
    rewardEvent.Parent = ReplicatedStorage
end

-- Check and award daily rewards
function TrainSignalRewards.CheckDailyRewards(player)
    if not player then return false end
    
    local data = TrainSignalRanks.LoadPlayerData(player)
    if not data.rewards then
        data.rewards = {
            lastDaily = 0,
            streak = 0,
            claimedMilestones = {},
            titles = {}
        }
    end
    
    local currentTime = os.time()
    local lastDaily = data.rewards.lastDaily
    local hoursSinceLastDaily = (currentTime - lastDaily) / 3600
    
    -- Check if enough time has passed
    if hoursSinceLastDaily < REWARD_TYPES.DAILY.resetHours then
        return false, "Daily reward not yet available"
    end
    
    -- Check if streak should continue or reset
    if hoursSinceLastDaily > REWARD_TYPES.DAILY.resetHours * 2 then
        data.rewards.streak = 0
    end
    
    -- Calculate reward
    local streak = math.min(data.rewards.streak + 1, REWARD_TYPES.DAILY.maxStreak)
    local xpReward = REWARD_TYPES.DAILY.baseXP + 
                     (streak - 1) * REWARD_TYPES.DAILY.streakBonus
    
    -- Award XP
    TrainSignalRanks.AwardXP(player, xpReward, "Daily Reward (Day " .. streak .. ")")
    
    -- Update streak data
    data.rewards.lastDaily = currentTime
    data.rewards.streak = streak
    
    -- Save data
    TrainSignalRanks.SavePlayerData(player)
    
    -- Notify client
    rewardEvent:FireClient(player, "daily_reward", {
        xp = xpReward,
        streak = streak,
        nextReward = REWARD_TYPES.DAILY.baseXP + 
                    (math.min(streak, REWARD_TYPES.DAILY.maxStreak) * REWARD_TYPES.DAILY.streakBonus)
    })
    
    return true, {
        xp = xpReward,
        streak = streak
    }
end

-- Check and award milestone rewards
function TrainSignalRewards.CheckMilestones(player)
    if not player then return false end
    
    local data = TrainSignalRanks.LoadPlayerData(player)
    local stats = TrainSignalStats.GetStats(player)
    local rewards = {}
    
    if not data.rewards then
        data.rewards = {
            claimedMilestones = {},
            titles = {}
        }
    end
    
    -- Check each milestone category
    for category, milestones in pairs(REWARD_TYPES.MILESTONE) do
        local value = 0
        if category == "OPERATIONS" then
            value = stats.OPERATIONS.signalOperations
        elseif category == "TRAINING" then
            value = stats.TRAINING.traineesHelped
        elseif category == "ROUTES" then
            value = stats.ROUTES.routesCompleted
        end
        
        -- Check each milestone in category
        for threshold, reward in pairs(milestones) do
            local milestoneId = category .. "_" .. threshold
            if value >= threshold and not data.rewards.claimedMilestones[milestoneId] then
                -- Award milestone
                TrainSignalRanks.AwardXP(player, reward.xp, "Milestone: " .. reward.title)
                data.rewards.claimedMilestones[milestoneId] = true
                data.rewards.titles[reward.title] = true
                
                table.insert(rewards, {
                    category = category,
                    threshold = threshold,
                    xp = reward.xp,
                    title = reward.title
                })
            end
        end
    end
    
    -- Save if any rewards were given
    if #rewards > 0 then
        TrainSignalRanks.SavePlayerData(player)
        
        -- Notify client
        rewardEvent:FireClient(player, "milestone_rewards", rewards)
    end
    
    return true, rewards
end

-- Check and award special rewards
function TrainSignalRewards.CheckSpecialRewards(player)
    if not player then return false end
    
    local data = TrainSignalRanks.LoadPlayerData(player)
    local stats = TrainSignalStats.GetStats(player)
    local rewards = {}
    
    if not data.rewards then
        data.rewards = {
            claimedMilestones = {},
            titles = {}
        }
    end
    
    -- Check each special reward
    for id, special in pairs(REWARD_TYPES.SPECIAL) do
        if not data.rewards.claimedMilestones[id] and special.requirement(stats) then
            -- Award special reward
            TrainSignalRanks.AwardXP(player, special.reward.xp, "Special: " .. special.name)
            data.rewards.claimedMilestones[id] = true
            data.rewards.titles[special.reward.title] = true
            
            table.insert(rewards, {
                name = special.name,
                xp = special.reward.xp,
                title = special.reward.title
            })
        end
    end
    
    -- Save if any rewards were given
    if #rewards > 0 then
        TrainSignalRanks.SavePlayerData(player)
        
        -- Notify client
        rewardEvent:FireClient(player, "special_rewards", rewards)
    end
    
    return true, rewards
end

-- Get player titles
function TrainSignalRewards.GetPlayerTitles(player)
    if not player then return {} end
    
    local data = TrainSignalRanks.LoadPlayerData(player)
    return data.rewards and data.rewards.titles or {}
end

-- Get daily reward info
function TrainSignalRewards.GetDailyRewardInfo(player)
    if not player then return nil end
    
    local data = TrainSignalRanks.LoadPlayerData(player)
    if not data.rewards then return nil end
    
    local currentTime = os.time()
    local hoursSinceLastDaily = (currentTime - data.rewards.lastDaily) / 3600
    
    return {
        available = hoursSinceLastDaily >= REWARD_TYPES.DAILY.resetHours,
        streak = data.rewards.streak,
        nextReward = REWARD_TYPES.DAILY.baseXP + 
                    (math.min(data.rewards.streak + 1, REWARD_TYPES.DAILY.maxStreak) - 1) * 
                    REWARD_TYPES.DAILY.streakBonus,
        timeRemaining = math.max(0, REWARD_TYPES.DAILY.resetHours - hoursSinceLastDaily)
    }
end

-- Check rewards on interval
spawn(function()
    while wait(300) do -- Check every 5 minutes
        for _, player in pairs(game:GetService("Players"):GetPlayers()) do
            TrainSignalRewards.CheckMilestones(player)
            TrainSignalRewards.CheckSpecialRewards(player)
        end
    end
end)

return TrainSignalRewards