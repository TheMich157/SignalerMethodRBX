--[[
    Train Signal Achievements Module
    Author: Michal
    Location in Roblox:
    -> ServerScriptService
        -> TrainSignalCore
            -> TrainSignalAchievements (ModuleScript)
    
    This module manages player achievements and rewards.
    Must be placed within TrainSignalCore folder in ServerScriptService.
]]

local TrainSignalAchievements = {}

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

-- Get other modules
local TrainSignalRanks = require(ServerScriptService:WaitForChild("TrainSignalRanks"))

-- Achievement definitions
local ACHIEVEMENTS = {
    SIGNAL_MASTER = {
        id = "signal_master",
        name = "Signal Master",
        description = "Successfully operate 100 signals",
        requirement = 100,
        xpReward = 200,
        checkFunction = function(stats)
            return stats.signalOperations >= 100
        end
    },
    SAFETY_FIRST = {
        id = "safety_first",
        name = "Safety First",
        description = "1000 operations without incidents",
        requirement = 1000,
        xpReward = 500,
        checkFunction = function(stats)
            return stats.signalOperations >= 1000 and stats.incidents == 0
        end
    },
    TEACHERS_PRIDE = {
        id = "teachers_pride",
        name = "Teacher's Pride",
        description = "Help 10 trainees get certified",
        requirement = 10,
        xpReward = 300,
        checkFunction = function(stats)
            return stats.successfulTraining >= 10
        end
    },
    NETWORK_NAVIGATOR = {
        id = "network_navigator",
        name = "Network Navigator",
        description = "Manage 50 different routes",
        requirement = 50,
        xpReward = 400,
        checkFunction = function(stats)
            return stats.routesCompleted >= 50
        end
    },
    PERFECT_TIMING = {
        id = "perfect_timing",
        name = "Perfect Timing",
        description = "Achieve 95% timing accuracy",
        requirement = 0.95,
        xpReward = 250,
        checkFunction = function(stats)
            return stats.timingAccuracy and stats.timingAccuracy >= 0.95
        end
    },
    SHUNTING_SPECIALIST = {
        id = "shunting_specialist",
        name = "Shunting Specialist",
        description = "Complete 100 successful shunting operations",
        requirement = 100,
        xpReward = 300,
        checkFunction = function(stats)
            return stats.shuntingOperations >= 100
        end
    },
    EMERGENCY_EXPERT = {
        id = "emergency_expert",
        name = "Emergency Expert",
        description = "Handle 50 emergency situations successfully",
        requirement = 50,
        xpReward = 350,
        checkFunction = function(stats)
            return stats.emergencyHandled >= 50
        end
    }
}

-- Create RemoteEvent for achievement updates
local achievementEvent = ReplicatedStorage:FindFirstChild("TrainSignalAchievements")
if not achievementEvent then
    achievementEvent = Instance.new("RemoteEvent")
    achievementEvent.Name = "TrainSignalAchievements"
    achievementEvent.Parent = ReplicatedStorage
end

-- Check achievements for a player
function TrainSignalAchievements.CheckAchievements(player)
    if not player then return end
    
    local data = TrainSignalRanks.LoadPlayerData(player)
    if not data.achievements then
        data.achievements = {}
    end
    
    -- Check each achievement
    for id, achievement in pairs(ACHIEVEMENTS) do
        if not data.achievements[id] and achievement.checkFunction(data.stats) then
            -- Award achievement
            data.achievements[id] = {
                earned = true,
                earnedAt = os.time()
            }
            
            -- Award XP
            TrainSignalRanks.AwardXP(player, achievement.xpReward, "Achievement: " .. achievement.name)
            
            -- Notify client
            achievementEvent:FireClient(player, "achievement_earned", {
                id = id,
                name = achievement.name,
                description = achievement.description,
                xpReward = achievement.xpReward
            })
            
            -- Special rewards based on achievement
            if id == "SIGNAL_MASTER" then
                data.stats.signalMultiplier = (data.stats.signalMultiplier or 1) + 0.1
            elseif id == "TEACHERS_PRIDE" then
                data.stats.trainingMultiplier = (data.stats.trainingMultiplier or 1) + 0.2
            end
        end
    end
    
    -- Save updated data
    TrainSignalRanks.SavePlayerData(player)
end

-- Get achievement progress for a player
function TrainSignalAchievements.GetProgress(player)
    if not player then return {} end
    
    local data = TrainSignalRanks.LoadPlayerData(player)
    local progress = {}
    
    for id, achievement in pairs(ACHIEVEMENTS) do
        local earned = data.achievements and data.achievements[id] and data.achievements[id].earned or false
        local currentValue = 0
        
        -- Calculate current progress
        if id == "SIGNAL_MASTER" then
            currentValue = data.stats.signalOperations or 0
        elseif id == "SAFETY_FIRST" then
            currentValue = data.stats.signalOperations or 0
        elseif id == "TEACHERS_PRIDE" then
            currentValue = data.stats.successfulTraining or 0
        elseif id == "NETWORK_NAVIGATOR" then
            currentValue = data.stats.routesCompleted or 0
        elseif id == "PERFECT_TIMING" then
            currentValue = data.stats.timingAccuracy or 0
        end
        
        progress[id] = {
            earned = earned,
            current = currentValue,
            required = achievement.requirement,
            progress = math.min(currentValue / achievement.requirement * 100, 100)
        }
    end
    
    return progress
end

-- Get all achievement definitions
function TrainSignalAchievements.GetAchievements()
    return ACHIEVEMENTS
end

-- Award specific achievement (admin function)
function TrainSignalAchievements.AwardAchievement(player, achievementId, adminPlayer)
    if not player or not ACHIEVEMENTS[achievementId] then return false end
    
    -- Check if admin has permission
    if adminPlayer and not TrainSignalRanks.IsAdmin(adminPlayer) then
        return false, "Insufficient permissions"
    end
    
    local data = TrainSignalRanks.LoadPlayerData(player)
    if not data.achievements then
        data.achievements = {}
    end
    
    -- Award achievement if not already earned
    if not data.achievements[achievementId] then
        data.achievements[achievementId] = {
            earned = true,
            earnedAt = os.time(),
            awardedBy = adminPlayer and adminPlayer.UserId or nil
        }
        
        -- Award XP
        TrainSignalRanks.AwardXP(player, ACHIEVEMENTS[achievementId].xpReward, 
            "Achievement awarded: " .. ACHIEVEMENTS[achievementId].name)
        
        -- Notify client
        achievementEvent:FireClient(player, "achievement_earned", {
            id = achievementId,
            name = ACHIEVEMENTS[achievementId].name,
            description = ACHIEVEMENTS[achievementId].description,
            xpReward = ACHIEVEMENTS[achievementId].xpReward
        })
        
        TrainSignalRanks.SavePlayerData(player)
        return true
    end
    
    return false, "Achievement already earned"
end

return TrainSignalAchievements