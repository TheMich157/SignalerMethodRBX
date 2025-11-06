local TrainSignalRoutes = {}

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

-- Get other modules
local TrainSignalRanks = require(ServerScriptService:WaitForChild("TrainSignalRanks"))
local TrainSignalStats = require(ServerScriptService:WaitForChild("TrainSignalStats"))

-- Route complexity levels
local ROUTE_COMPLEXITY = {
    BASIC = {
        name = "Basic Route",
        xpMultiplier = 1,
        signalCount = {min = 2, max = 5},
        timeLimit = 300, -- 5 minutes
        requirements = {
            rank = 2, -- Operator
            completedRoutes = 0
        }
    },
    MEDIUM = {
        name = "Medium Route",
        xpMultiplier = 1.5,
        signalCount = {min = 4, max = 8},
        timeLimit = 600, -- 10 minutes
        requirements = {
            rank = 2, -- Operator
            completedRoutes = 10
        }
    },
    COMPLEX = {
        name = "Complex Route",
        xpMultiplier = 2,
        signalCount = {min = 6, max = 12},
        timeLimit = 900, -- 15 minutes
        requirements = {
            rank = 3, -- Senior Operator
            completedRoutes = 25
        }
    },
    EXPERT = {
        name = "Expert Route",
        xpMultiplier = 3,
        signalCount = {min = 10, max = 20},
        timeLimit = 1800, -- 30 minutes
        requirements = {
            rank = 3, -- Senior Operator
            completedRoutes = 50
        }
    }
}

-- Active routes
local activeRoutes = {}

-- Create RemoteEvent for route updates
local routeEvent = ReplicatedStorage:FindFirstChild("TrainSignalRoutes")
if not routeEvent then
    routeEvent = Instance.new("RemoteEvent")
    routeEvent.Name = "TrainSignalRoutes"
    routeEvent.Parent = ReplicatedStorage
end

-- Generate a route
function TrainSignalRoutes.GenerateRoute(complexity, signals)
    local route = {
        id = game:GetService("HttpService"):GenerateGUID(false),
        complexity = complexity,
        signals = {},
        sequence = {},
        timeLimit = ROUTE_COMPLEXITY[complexity].timeLimit,
        score = 0,
        status = "pending"
    }
    
    -- Select random signals from available pool
    local signalCount = math.random(
        ROUTE_COMPLEXITY[complexity].signalCount.min,
        ROUTE_COMPLEXITY[complexity].signalCount.max
    )
    
    -- Create sequence of signal states
    for i = 1, signalCount do
        local signal = signals[math.random(1, #signals)]
        table.insert(route.signals, signal)
        
        -- Generate sequence of states for this signal
        local states = {"stop", "vmax", "yellow", "doubleyellow", "greenyellow"}
        local stateCount = math.random(3, 6)
        
        for j = 1, stateCount do
            table.insert(route.sequence, {
                signalIndex = i,
                signal = signal,
                state = states[math.random(1, #states)],
                timing = math.random(10, 30) -- seconds between states
            })
        end
    end
    
    return route
end

-- Start a route for a player
function TrainSignalRoutes.StartRoute(player, complexity, signals)
    if not player then return false end
    
    -- Check requirements
    local rank = TrainSignalRanks.GetRank(player)
    local playerRank = rank and rank.id or 1
    local stats = TrainSignalStats.GetStats(player)
    
    if playerRank < ROUTE_COMPLEXITY[complexity].requirements.rank then
        return false, "Insufficient rank for this route complexity"
    end
    
    if (stats.ROUTES.routesCompleted or 0) < ROUTE_COMPLEXITY[complexity].requirements.completedRoutes then
        return false, "More route completions required for this complexity"
    end
    
    -- Generate new route
    local route = TrainSignalRoutes.GenerateRoute(complexity, signals)
    activeRoutes[player.UserId] = route
    
    -- Start route timer
    route.startTime = os.time()
    route.status = "active"
    
    -- Notify client
    routeEvent:FireClient(player, "route_started", {
        route = route,
        complexity = ROUTE_COMPLEXITY[complexity]
    })
    
    return true, route
end

-- Process signal state change in route
function TrainSignalRoutes.ProcessStateChange(player, signalName, state)
    if not player then return false end
    
    local route = activeRoutes[player.UserId]
    if not route or route.status ~= "active" then
        return false, "No active route"
    end
    
    -- Find current expected state in sequence
    local currentStep = route.currentStep or 1
    local expected = route.sequence[currentStep]
    
    if not expected then
        return false, "Route sequence completed"
    end
    
    -- Check if this is the correct signal and state
    if expected.signal.Name == signalName and expected.state == state then
        -- Calculate timing accuracy
        local timeSinceStart = os.time() - route.startTime
        local expectedTime = 0
        for i = 1, currentStep do
            expectedTime = expectedTime + route.sequence[i].timing
        end
        
        local timingAccuracy = math.max(0, 1 - math.abs(timeSinceStart - expectedTime) / expected.timing)
        
        -- Update route progress
        route.currentStep = currentStep + 1
        route.score = route.score + (100 * timingAccuracy)
        
        -- Check if route is complete
        if route.currentStep > #route.sequence then
            return TrainSignalRoutes.CompleteRoute(player, route)
        end
        
        -- Notify client of progress
        routeEvent:FireClient(player, "route_progress", {
            step = route.currentStep,
            total = #route.sequence,
            score = route.score,
            nextState = route.sequence[route.currentStep]
        })
        
        return true, {
            correct = true,
            timing = timingAccuracy,
            score = route.score
        }
    else
        -- Wrong signal or state
        route.score = math.max(0, route.score - 50)
        
        return false, "Incorrect signal or state"
    end
end

-- Complete a route
function TrainSignalRoutes.CompleteRoute(player, route)
    if not player or not route then return false end
    
    -- Calculate final score
    local timeUsed = os.time() - route.startTime
    local timeBonus = math.max(0, 1 - (timeUsed / route.timeLimit))
    route.score = route.score + (timeBonus * 100)
    
    -- Update route status
    route.status = "completed"
    route.completionTime = timeUsed
    route.finalScore = route.score
    
    -- Calculate rewards
    local complexity = ROUTE_COMPLEXITY[route.complexity]
    local xpMultiplier = complexity.xpMultiplier
    local XP_CONFIG = TrainSignalRanks.XP_CONFIG or {}
    local XP_REWARDS = XP_CONFIG.XP_REWARDS or {}
    local ROUTE_XP = XP_REWARDS.ROUTE_COMPLETION or {BASIC = 25, MEDIUM = 50, COMPLEX = 100}
    local baseXP = ROUTE_XP[route.complexity] or ROUTE_XP.BASIC or 25
    local bonusXP = math.floor(route.score / 100) * 10
    local totalXP = (baseXP * xpMultiplier) + bonusXP
    
    -- Record statistics
    TrainSignalStats.RecordRoute(player, route.complexity, true, {
        onTime = timeBonus > 0.5,
        score = route.score,
        timeUsed = timeUsed
    })
    
    -- Award XP
    TrainSignalRanks.AwardXP(player, totalXP, "Route completion: " .. complexity.name)
    
    -- Notify client
    routeEvent:FireClient(player, "route_completed", {
        route = route,
        rewards = {
            xp = totalXP,
            baseXP = baseXP,
            bonusXP = bonusXP,
            multiplier = xpMultiplier
        }
    })
    
    -- Clean up
    activeRoutes[player.UserId] = nil
    
    return true, {
        score = route.score,
        time = timeUsed,
        xp = totalXP
    }
end

-- Get available route complexities for player
function TrainSignalRoutes.GetAvailableComplexities(player)
    if not player then return {} end
    
    local available = {}
    local rank = TrainSignalRanks.GetRank(player)
    local playerRank = rank and rank.id or 1
    local stats = TrainSignalStats.GetStats(player)
    
    for complexity, data in pairs(ROUTE_COMPLEXITY) do
        if playerRank >= data.requirements.rank and
           (stats.ROUTES.routesCompleted or 0) >= data.requirements.completedRoutes then
            available[complexity] = data
        end
    end
    
    return available
end

-- Get active route for player
function TrainSignalRoutes.GetActiveRoute(player)
    if not player then return nil end
    return activeRoutes[player.UserId]
end

-- Clean up on player leave
game:GetService("Players").PlayerRemoving:Connect(function(player)
    activeRoutes[player.UserId] = nil
end)

return TrainSignalRoutes