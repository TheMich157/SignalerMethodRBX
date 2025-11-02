--[[
    Train Tracking Module
    Author: Michal
    Location in Roblox:
    -> ServerScriptService
        -> TrainTracking (ModuleScript)
    
    This module handles real-time train position tracking and movement calculations.
    Must be placed in ServerScriptService for secure position management.
]]

local TrainTracking = {}

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Remote events
local trackingEvent = Instance.new("RemoteEvent")
trackingEvent.Name = "TrainTracking"
trackingEvent.Parent = ReplicatedStorage

-- Constants
local TRAIN_TYPES = {
    PASSENGER = {
        maxSpeed = 160,  -- km/h
        acceleration = 1.2,
        braking = 1.5,
        length = 200     -- meters
    },
    EXPRESS = {
        maxSpeed = 200,
        acceleration = 1.5,
        braking = 1.8,
        length = 180
    },
    FREIGHT = {
        maxSpeed = 120,
        acceleration = 0.8,
        braking = 1.0,
        length = 500
    }
}

local SPEED_RESTRICTIONS = {
    NORMAL = {
        straight = 160,
        curve = 120,
        junction = 80,
        platform = 40
    },
    WEATHER = {
        rain = 0.8,    -- 80% of normal speed
        fog = 0.6,     -- 60% of normal speed
        storm = 0.5    -- 50% of normal speed
    }
}

-- Tracking data
local activeTracks = {}
local activeTrains = {}
local platformStatus = {}

function TrainTracking.Initialize()
    -- Set up heartbeat for position updates
    RunService.Heartbeat:Connect(function(deltaTime)
        TrainTracking.UpdatePositions(deltaTime)
    end)
end

function TrainTracking.RegisterTrain(trainId, trainType)
    if not TRAIN_TYPES[trainType] then
        return false, "Invalid train type"
    end
    
    activeTrains[trainId] = {
        id = trainId,
        type = trainType,
        specs = TRAIN_TYPES[trainType],
        position = 0,
        speed = 0,
        acceleration = 0,
        status = "stopped",
        lastUpdate = os.time(),
        currentTrack = nil,
        nextStop = nil,
        schedule = {}
    }
    
    -- Notify clients
    trackingEvent:FireAllClients("train_registered", activeTrains[trainId])
    
    return activeTrains[trainId]
end

function TrainTracking.UpdateTrainPosition(trainId, position, speed)
    local train = activeTrains[trainId]
    if not train then return false, "Train not found" end
    
    local currentTime = os.time()
    local deltaTime = currentTime - train.lastUpdate
    
    -- Update position and speed
    train.position = position
    train.speed = speed
    train.lastUpdate = currentTime
    
    -- Check for speed restrictions
    local track = train.currentTrack
    if track then
        local maxSpeed = TrainTracking.GetSpeedLimit(track, train.type)
        if speed > maxSpeed then
            -- Alert system about speed violation
            trackingEvent:FireAllClients("speed_violation", {
                trainId = trainId,
                currentSpeed = speed,
                maxSpeed = maxSpeed
            })
        end
    end
    
    -- Update platform status if near a station
    TrainTracking.UpdatePlatformStatus(train)
    
    -- Notify clients of position update
    trackingEvent:FireAllClients("position_update", {
        trainId = trainId,
        position = position,
        speed = speed,
        status = train.status
    })
    
    return true
end

function TrainTracking.GetSpeedLimit(track, trainType)
    local baseLimit = SPEED_RESTRICTIONS.NORMAL[track.type] or SPEED_RESTRICTIONS.NORMAL.straight
    local weatherFactor = SPEED_RESTRICTIONS.WEATHER[track.weather] or 1
    
    -- Apply train type specific limits
    local trainLimit = TRAIN_TYPES[trainType].maxSpeed
    
    return math.min(baseLimit, trainLimit) * weatherFactor
end

function TrainTracking.UpdatePlatformStatus(train)
    for platformId, platform in pairs(platformStatus) do
        -- Check if train is at platform
        if math.abs(train.position - platform.position) < 10 then
            platform.occupied = true
            platform.trainId = train.id
            
            -- Notify platform system
            trackingEvent:FireAllClients("platform_update", {
                platformId = platformId,
                status = "occupied",
                trainId = train.id
            })
        end
    end
end

function TrainTracking.UpdateSchedule(trainId, schedule)
    local train = activeTrains[trainId]
    if not train then return false, "Train not found" end
    
    train.schedule = schedule
    train.nextStop = schedule[1]
    
    -- Notify clients
    trackingEvent:FireAllClients("schedule_update", {
        trainId = trainId,
        schedule = schedule
    })
    
    return true
end

function TrainTracking.RegisterPlatform(platformId, position)
    platformStatus[platformId] = {
        id = platformId,
        position = position,
        occupied = false,
        trainId = nil,
        lastUpdate = os.time()
    }
    
    return platformStatus[platformId]
end

function TrainTracking.GetTrainStatus(trainId)
    return activeTrains[trainId]
end

function TrainTracking.GetPlatformStatus(platformId)
    return platformStatus[platformId]
end

function TrainTracking.GetActiveTrains()
    return activeTrains
end

function TrainTracking.UpdatePositions(deltaTime)
    for trainId, train in pairs(activeTrains) do
        if train.status == "moving" then
            -- Update position based on physics
            local newPosition = train.position + (train.speed * deltaTime)
            local newSpeed = train.speed + (train.acceleration * deltaTime)
            
            TrainTracking.UpdateTrainPosition(trainId, newPosition, newSpeed)
        end
    end
end

-- Initialize the system
TrainTracking.Initialize()

return TrainTracking