--[[
    Train Signal Rank System Module
    Author: Michal
    Location in Roblox:
    -> ServerScriptService
        -> TrainSignalAdmin
            -> TrainSignalRanks (ModuleScript)
    
    This module handles player ranks and permissions management.
    Must be placed within TrainSignalAdmin folder in ServerScriptService.
]]

local TrainSignalRanks = {}
local playerRanks = {}


-- Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")

-- RemoteEvent na posielanie admin statusu klientovi
local adminStatusEvent = ReplicatedStorage:FindFirstChild("TrainSignalAdminStatus")
if not adminStatusEvent then
    adminStatusEvent = Instance.new("RemoteEvent")
    adminStatusEvent.Name = "TrainSignalAdminStatus"
    adminStatusEvent.Parent = ReplicatedStorage
end

-- (voliteľne) RemoteFunction na okamžité overenie z klienta
local adminCheckFn = ReplicatedStorage:FindFirstChild("TrainSignalAdminCheck")
if not adminCheckFn then
    adminCheckFn = Instance.new("RemoteFunction")
    adminCheckFn.Name = "TrainSignalAdminCheck"
    adminCheckFn.Parent = ReplicatedStorage
end

-- Pomocná funkcia: má hráč admin rank?
local function IsAdmin(player)
    local data = TrainSignalRanks.LoadPlayerData(player)
    return data and data.rank == "Admin"
end

-- Serverové overenie pre RemoteFunction (ak klient chce okamžitú odpoveď)
adminCheckFn.OnServerInvoke = function(player)
    return IsAdmin(player)
end

-- Constants
local XP_CONFIG = {
    LEVEL_THRESHOLDS = {
        [1] = 0,      -- Trainee
        [2] = 101,    -- Operator
        [3] = 501,    -- Senior Operator
        [4] = 1501,   -- Instructor
        [5] = 5001    -- Admin
    },
    XP_REWARDS = {
        SIGNAL_CHANGE = 10,
        SHUNTING = 15,
        EMERGENCY_STOP = 20,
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
}

local RANKS = {
    TRAINEE = {
        id = 1,
        name = "Trainee",
        canControl = false,
        canTrain = true,
        hasCooldown = true,
        requiresCert = false,
        xpRequired = XP_CONFIG.LEVEL_THRESHOLDS[1],
        color = Color3.fromRGB(150, 150, 150)
    },
    OPERATOR = {
        id = 2,
        name = "Operator",
        canControl = true,
        canTrain = false,
        hasCooldown = true,
        requiresCert = true,
        xpRequired = XP_CONFIG.LEVEL_THRESHOLDS[2],
        requirements = {
            certifications = {"basic"},
            operations = 0,
            trainingModules = {"basic_operations"}
        },
        color = Color3.fromRGB(50, 150, 255)
    },
    SENIOR_OPERATOR = {
        id = 3,
        name = "Senior Operator",
        canControl = true,
        canTrain = false,
        hasCooldown = false,
        requiresCert = true,
        canShunt = true,
        xpRequired = XP_CONFIG.LEVEL_THRESHOLDS[3],
        requirements = {
            certifications = {"basic", "advanced"},
            operations = 50,
            trainingModules = {"basic_operations", "advanced_operations"}
        },
        color = Color3.fromRGB(50, 200, 50)
    },
    INSTRUCTOR = {
        id = 4,
        name = "Instructor",
        canControl = true,
        canTrain = true,
        hasCooldown = false,
        requiresCert = false,
        canCertify = true,
        xpRequired = XP_CONFIG.LEVEL_THRESHOLDS[4],
        requirements = {
            certifications = {"basic", "advanced", "instructor"},
            operations = 200,
            trainingModules = {"basic_operations", "advanced_operations", "instructor_training"},
            successfulTrainees = 5
        },
        color = Color3.fromRGB(255, 200, 50)
    },
    ADMIN = {
        id = 5,
        name = "Admin",
        canControl = true,
        canTrain = true,
        hasCooldown = false,
        requiresCert = false,
        canCertify = true,
        canPromote = true,
        xpRequired = XP_CONFIG.LEVEL_THRESHOLDS[5],
        requirements = {
            certifications = {"basic", "advanced", "instructor", "admin"},
            operations = 1000,
            trainingModules = {"basic_operations", "advanced_operations", "instructor_training", "admin_training"},
            successfulTrainees = 20,
            routesCompleted = 50
        },
        color = Color3.fromRGB(255, 100, 100)
    }
}

-- DataStore for persistent ranks and XP
local rankStore = DataStoreService:GetDataStore("TrainSignalRanks")
local progressStore = DataStoreService:GetDataStore("TrainSignalProgress")

-- Cache for player data
local playerData = {
    -- [userId] = {
    --     rank = "TRAINEE",
    --     xp = 0,
    --     stats = {
    --         operations = 0,
    --         trainingModules = {},
    --         certifications = {},
    --         successfulTrainees = 0,
    --         routesCompleted = 0
    --     }
    -- }
}
-- Get rank data
function TrainSignalRanks.GetRank(player)
    if not player then return nil end
    local data = TrainSignalRanks.LoadPlayerData(player)
    return RANKS[data.rank]
end

-- Set player rank
function TrainSignalRanks.SetRank(player, rankName, setBy)
    if not player or not RANKS[rankName] then return false, "Invalid rank" end
    if setBy then
        local setterRank = TrainSignalRanks.GetRank(setBy)
        if not setterRank or not setterRank.canPromote then
            return false, "No permission to set ranks"
        end
    end
    local isAdmin = (rankName == "Admin")
    adminStatusEvent:FireClient(player, isAdmin)
    local data = TrainSignalRanks.LoadPlayerData(player)
    data.rank = rankName  -- ✅ store in persistent data
    pcall(function()
        rankStore:SetAsync(tostring(player.UserId), rankName)
    end)

    rankEvent:FireClient(player, "rank_update", {
        rank = rankName,
        data = RANKS[rankName]
    })

    TrainSignalRanks.SavePlayerData(player)
    return true
end

-- Player joined handler (send actual saved rank, not playerRanks)
Players.PlayerAdded:Connect(function(player)
    local data = TrainSignalRanks.LoadPlayerData(player)
    if data then
        rankEvent:FireClient(player, "rank_update", {
            rank = data.rank,
            data = RANKS[data.rank]
        })
    end
end)
local isAdmin = IsAdmin(player)
adminStatusEvent:FireClient(player, isAdmin)
-- Create RemoteEvent for rank updates
local rankEvent = ReplicatedStorage:FindFirstChild("TrainSignalRanks")
if not rankEvent then
    rankEvent = Instance.new("RemoteEvent")
    rankEvent.Name = "TrainSignalRanks"
    rankEvent.Parent = ReplicatedStorage
end

-- Load player data
function TrainSignalRanks.LoadPlayerData(player)
    if not player then return nil end
    
    local userId = player.UserId
    if not playerData[userId] then
        -- Try to load from DataStore
        local success, data = pcall(function()
            return progressStore:GetAsync(tostring(userId))
        end)
        
        if success and data then
            playerData[userId] = data
        else
            -- Create new player data
            playerData[userId] = {
                rank = "TRAINEE",
                xp = 0,
                stats = {
                    operations = 0,
                    trainingModules = {},
                    certifications = {},
                    successfulTrainees = 0,
                    routesCompleted = 0
                }
            }
        end
    end
    
    return playerData[userId]
end

-- Save player data
function TrainSignalRanks.SavePlayerData(player)
    if not player then return false end
    
    local userId = player.UserId
    if playerData[userId] then
        pcall(function()
            progressStore:SetAsync(tostring(userId), playerData[userId])
        end)
        return true
    end
    return false
end

-- Get rank data
function TrainSignalRanks.GetRank(player)
    if not player then return nil end
    
    local data = TrainSignalRanks.LoadPlayerData(player)
    return RANKS[data.rank]
end

-- Set player rank
function TrainSignalRanks.SetRank(player, rankName, setBy)
    if not player or not RANKS[rankName] then return false, "Invalid rank" end
    
    -- Check if setter has permission
    if setBy then
        local setterRank = TrainSignalRanks.GetRank(setBy)
        if not setterRank or not setterRank.canPromote then
            return false, "No permission to set ranks"
        end
    end
    
    local userId = player.UserId
    playerRanks[userId] = rankName
    
    -- Save to DataStore
    pcall(function()
        rankStore:SetAsync(tostring(userId), rankName)
    end)
    
    -- Notify client
    rankEvent:FireClient(player, "rank_update", {
        rank = rankName,
        data = RANKS[rankName]
    })
    
    return true
end

-- Check permission
function TrainSignalRanks.HasPermission(player, permission)
    local rank = TrainSignalRanks.GetRank(player)
    if not rank then return false end
    
    return rank[permission] or false
end

-- Check if player needs cooldown
function TrainSignalRanks.NeedsCooldown(player)
    local rank = TrainSignalRanks.GetRank(player)
    if not rank then return true end
    
    return rank.hasCooldown
end

-- Get all ranks
function TrainSignalRanks.GetRanks()
    return RANKS
end

-- Player joined handler
Players.PlayerAdded:Connect(function(player)
    local rank = TrainSignalRanks.GetRank(player)
    if rank then
        rankEvent:FireClient(player, "rank_update", {
            rank = playerRanks[player.UserId],
            data = rank
        })
    end
end)

-- Award XP to player
function TrainSignalRanks.AwardXP(player, amount, reason)
    if not player then return false end
    
    local data = TrainSignalRanks.LoadPlayerData(player)
    data.xp = data.xp + amount
    
    -- Check for rank up
    for rankName, rankData in pairs(RANKS) do
        if data.xp >= rankData.xpRequired and RANKS[data.rank].id < rankData.id then
            -- Check if player meets other requirements
            if TrainSignalRanks.CheckRankRequirements(player, rankName) then
                data.rank = rankName
                -- Notify client
                rankEvent:FireClient(player, "rank_up", {
                    rank = rankName,
                    data = rankData
                })
            end
        end
    end
    
    -- Save progress
    TrainSignalRanks.SavePlayerData(player)
    
    -- Notify client
    rankEvent:FireClient(player, "xp_gained", {
        amount = amount,
        reason = reason,
        total = data.xp
    })
    
    return true
end

-- Check if player meets rank requirements
function TrainSignalRanks.CheckRankRequirements(player, rankName)
    local data = TrainSignalRanks.LoadPlayerData(player)
    local rankData = RANKS[rankName]
    
    if not rankData.requirements then return true end
    
    -- Check certifications
    if rankData.requirements.certifications then
        for _, cert in ipairs(rankData.requirements.certifications) do
            if not data.stats.certifications[cert] then
                return false
            end
        end
    end
    
    -- Check operations count
    if rankData.requirements.operations and data.stats.operations < rankData.requirements.operations then
        return false
    end
    
    -- Check training modules
    if rankData.requirements.trainingModules then
        for _, module in ipairs(rankData.requirements.trainingModules) do
            if not data.stats.trainingModules[module] then
                return false
            end
        end
    end
    
    -- Check successful trainees
    if rankData.requirements.successfulTrainees and data.stats.successfulTrainees < rankData.requirements.successfulTrainees then
        return false
    end
    
    -- Check routes completed
    if rankData.requirements.routesCompleted and data.stats.routesCompleted < rankData.requirements.routesCompleted then
        return false
    end
    
    return true
end

-- Get player progression data
function TrainSignalRanks.GetProgression(player)
    if not player then return nil end
    
    local data = TrainSignalRanks.LoadPlayerData(player)
    local currentRank = RANKS[data.rank]
    local nextRankName = nil
    local nextRank = nil
    
    -- Find next rank
    for rankName, rankData in pairs(RANKS) do
        if rankData.id == currentRank.id + 1 then
            nextRankName = rankName
            nextRank = rankData
            break
        end
    end
    
    -- Calculate progression
    local progression = {
        currentRank = currentRank,
        nextRank = nextRank,
        xp = data.xp,
        xpToNext = nextRank and (nextRank.xpRequired - data.xp) or 0,
        progress = nextRank and (data.xp / nextRank.xpRequired * 100) or 100,
        stats = data.stats,
        requirements = nextRank and nextRank.requirements or nil
    }
    
    return progression
end

-- Record operation
function TrainSignalRanks.RecordOperation(player, operationType)
    if not player then return false end
    
    local data = TrainSignalRanks.LoadPlayerData(player)
    data.stats.operations = data.stats.operations + 1
    
    -- Award XP based on operation type
    local xpAmount = XP_CONFIG.XP_REWARDS.SIGNAL_CHANGE
    if operationType == "shunting" then
        xpAmount = XP_CONFIG.XP_REWARDS.SHUNTING
    elseif operationType == "emergency" then
        xpAmount = XP_CONFIG.XP_REWARDS.EMERGENCY_STOP
    end
    
    TrainSignalRanks.AwardXP(player, xpAmount, operationType .. " operation")
    TrainSignalRanks.SavePlayerData(player)
    
    return true
end

-- Player joining handler
Players.PlayerAdded:Connect(function(player)
    local data = TrainSignalRanks.LoadPlayerData(player)
    if data then
        rankEvent:FireClient(player, "data_update", {
            rank = data.rank,
            xp = data.xp,
            stats = data.stats
        })
    end
end)

-- Player leaving handler
Players.PlayerRemoving:Connect(function(player)
    -- Save and clean up cache
    TrainSignalRanks.SavePlayerData(player)
    playerData[player.UserId] = nil
end)

return TrainSignalRanks