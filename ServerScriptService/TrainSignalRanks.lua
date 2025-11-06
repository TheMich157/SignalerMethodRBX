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

-- Create RemoteEvent for rank updates
local rankEvent = ReplicatedStorage:FindFirstChild("TrainSignalRanks")
if not rankEvent then
    rankEvent = Instance.new("RemoteEvent")
    rankEvent.Name = "TrainSignalRanks"
    rankEvent.Parent = ReplicatedStorage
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
    
    -- Check permission (with GROUP rank 240+ bypass)
    if setBy then
        -- GROUP RANK 240+ BYPASS: Admins can always set ranks
        local groupRank = 0
        pcall(function()
            groupRank = setBy:GetRankInGroup(35690715)
        end)
        
        if groupRank >= 240 then
            print("[TrainSignalRanks] ✅ GROUP rank", groupRank, "bypass - allowing SetRank")
            -- Bypass permission check
        else
            -- Regular XP rank permission check
            local setterRank = TrainSignalRanks.GetRank(setBy)
            if not setterRank or not setterRank.canPromote then
                return false, "No permission to set ranks"
            end
        end
    end
    local isAdmin = (rankName == "ADMIN")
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
    
    -- Set attribute for other systems (like chat tags) to detect changes
    player:SetAttribute("TrainSignalRank", rankName)
    player:SetAttribute("RankUpdated", os.time())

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
        -- Send admin status
        local isAdmin = data.rank == "ADMIN"
        adminStatusEvent:FireClient(player, isAdmin)
        
        -- Set attributes for other systems (chat tags, UI, etc.)
        player:SetAttribute("TrainSignalRank", data.rank)
        player:SetAttribute("TrainSignalXP", data.xp)
        player:SetAttribute("RankUpdated", os.time())
    end
end)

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

-- Award XP to player
function TrainSignalRanks.AwardXP(player, amount, reason)
    if not player then return false end
    
    local data = TrainSignalRanks.LoadPlayerData(player)
    local oldXP = data.xp
    data.xp = data.xp + amount
    
    local currentRankData = RANKS[data.rank]
    local rankedUp = false
    local newRankName = nil
    
    -- AUTO-PROMOTION: Check for rank up based on XP (simplified, no requirements check)
    for rankName, rankData in pairs(RANKS) do
        if data.xp >= rankData.xpRequired and currentRankData.id < rankData.id then
            -- Auto-promote to highest eligible rank
            if not newRankName or rankData.id > RANKS[newRankName].id then
                newRankName = rankName
            end
        end
    end
    
    -- Perform rank up if eligible
    if newRankName then
        data.rank = newRankName
        rankedUp = true
        
        -- Update attributes for other systems
        player:SetAttribute("TrainSignalRank", newRankName)
        player:SetAttribute("RankUpdated", os.time())
        
        print(string.format("[TrainSignalRanks] 🎉 AUTO-PROMOTION: %s → %s (XP: %d)", 
            player.Name, newRankName, data.xp))
    end
    
    -- Update XP attribute
    player:SetAttribute("TrainSignalXP", data.xp)
    
    -- Save progress
    TrainSignalRanks.SavePlayerData(player)
    
    -- Find next rank info
    local nextRankName = nil
    local nextRankXP = 999999
    for rankName, rankData in pairs(RANKS) do
        if rankData.id == currentRankData.id + 1 then
            nextRankName = rankName
            nextRankXP = rankData.xpRequired
            break
        end
    end
    
    -- Send XP notification to client (for XP progress bar)
    local notifyRemote = ReplicatedStorage:FindFirstChild("TrainSignalNotification")
    if notifyRemote then
        if rankedUp then
            -- Rank up notification
            notifyRemote:FireClient(player, "rank_up", {
                newRank = newRankName,
                oldRank = currentRankData.name,
                xp = data.xp
            })
        else
            -- XP gain notification
            notifyRemote:FireClient(player, "xp_gained", {
                xpGained = amount,
                currentXP = data.xp,
                xpRequired = nextRankXP,
                currentRank = data.rank,
                nextRank = nextRankName,
                reason = reason
            })
        end
    end
    
    -- Also send to old rank event for backward compatibility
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

-- Player leaving handler
Players.PlayerRemoving:Connect(function(player)
    -- Save and clean up cache
    TrainSignalRanks.SavePlayerData(player)
    playerData[player.UserId] = nil
end)

-- Check if player is admin (rank 5)
function TrainSignalRanks.IsAdmin(player)
	local rank = TrainSignalRanks.GetRank(player)
	return rank and rank.id >= 5
end

-- Check if player is instructor (rank 4+)
function TrainSignalRanks.IsInstructor(player)
	local rank = TrainSignalRanks.GetRank(player)
	return rank and rank.id >= 4
end

-- Check if player is senior operator (rank 3+)
function TrainSignalRanks.IsSeniorOperator(player)
	local rank = TrainSignalRanks.GetRank(player)
	return rank and rank.id >= 3
end

-- Export constants for other modules
TrainSignalRanks.XP_CONFIG = XP_CONFIG
TrainSignalRanks.RANKS = RANKS

return TrainSignalRanks