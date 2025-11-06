--[[
    TrainSignalRemotes.lua
    Location: ServerScriptService
    
    Creates ALL RemoteEvents in one centralized place
    Other modules get remotes from this registry instead of creating their own
    
    This prevents duplicate RemoteEvent creation and ensures all remotes
    exist before any other module tries to use them.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SignalSystemConfig = require(script.Parent.SignalSystemConfig)

local Remotes = {}
local RemoteRegistry = {}

-- All RemoteEvents used by the system
local REMOTE_EVENTS = {
    -- From SignalSystemConfig
    "TrainSignalCommand",
    "TrainSignalStatus",
    "TrainSignalFault",
    "TrainSignalMaintenance",
    "TrainSignalAdmin",
    "TrainSignalWeather",
    "TrainSignalError",
    
    -- Additional system remotes
    "TrainSignalGetList",
    "TrainSignalGetStatus",
    "TrainSignalEmergency",
    "TrainSignalRanks",
    "TrainSignalAdminStatus",
    "TrainSignalAdminCommand",
    "TrainSignalLockUpdate",
    "TrainSignalAchievements",
    "TrainSignalLeaderboard",
    "TrainSignalRewards",
    "TrainSignalStats",
    "TrainSignalTraining",
    "TrainSignalRoutes",
    "TrainSignalChat",
    "TrainSignalChatMessage",
    "TrainSignalSettings",
    "TrainSignalDispatch",
    "SignalSystemIntegration",
    "SignalSystemErrors",
    "SignalFaults",
    "TrainTracking",
    "TrainSignalAdminPanel",  -- Comprehensive admin panel
    
    -- Client handlers
    "TrainSignalUIUpdate",
    "TrainSignalNotification"
}

-- RemoteFunctions that need to be created
local REMOTE_FUNCTIONS = {
    "TrainSignalAdminCommand"
}

-- Initialize all RemoteEvents
function Remotes.Initialize()
    print("[TrainSignalRemotes] Initializing all RemoteEvents...")
    
    -- Create RemoteEvents
    for _, remoteName in ipairs(REMOTE_EVENTS) do
        local existing = ReplicatedStorage:FindFirstChild(remoteName)
        if existing and existing:IsA("RemoteEvent") then
            RemoteRegistry[remoteName] = existing
            print(string.format("[TrainSignalRemotes] ✓ Found existing: %s", remoteName))
        else
            local remote = Instance.new("RemoteEvent")
            remote.Name = remoteName
            remote.Parent = ReplicatedStorage
            RemoteRegistry[remoteName] = remote
            print(string.format("[TrainSignalRemotes] ✓ Created: %s", remoteName))
        end
    end
    
    -- Create RemoteFunctions
    for _, functionName in ipairs(REMOTE_FUNCTIONS) do
        local existing = ReplicatedStorage:FindFirstChild(functionName)
        if existing and existing:IsA("RemoteFunction") then
            RemoteRegistry[functionName] = existing
            print(string.format("[TrainSignalRemotes] ✓ Found existing function: %s", functionName))
        else
            -- Only create if it doesn't exist as RemoteEvent
            if not RemoteRegistry[functionName] then
                local remoteFunc = Instance.new("RemoteFunction")
                remoteFunc.Name = functionName
                remoteFunc.Parent = ReplicatedStorage
                RemoteRegistry[functionName] = remoteFunc
                print(string.format("[TrainSignalRemotes] ✓ Created function: %s", functionName))
            end
        end
    end
    
    print(string.format("[TrainSignalRemotes] Initialized %d remotes total", 
        #REMOTE_EVENTS + #REMOTE_FUNCTIONS))
end

-- Get a remote by name
function Remotes.GetRemote(name)
    if RemoteRegistry[name] then
        return RemoteRegistry[name]
    end
    
    -- Fallback: try to find in ReplicatedStorage
    local remote = ReplicatedStorage:FindFirstChild(name)
    if remote then
        RemoteRegistry[name] = remote
        return remote
    end
    
    warn(string.format("[TrainSignalRemotes] Remote not found: %s", name))
    return nil
end

-- Wait for a remote to exist (with timeout)
function Remotes.WaitForRemote(name, timeout)
    timeout = timeout or 10
    
    -- Check registry first
    if RemoteRegistry[name] then
        return RemoteRegistry[name]
    end
    
    -- Wait for it in ReplicatedStorage
    local remote = ReplicatedStorage:WaitForChild(name, timeout)
    if remote then
        RemoteRegistry[name] = remote
        return remote
    end
    
    warn(string.format("[TrainSignalRemotes] Timeout waiting for remote: %s", name))
    return nil
end

-- Get all registered remotes
function Remotes.GetAllRemotes()
    return RemoteRegistry
end

-- Check if a remote exists
function Remotes.Exists(name)
    return RemoteRegistry[name] ~= nil or ReplicatedStorage:FindFirstChild(name) ~= nil
end

-- Add a new remote dynamically
function Remotes.AddRemote(name, remoteType)
    remoteType = remoteType or "RemoteEvent"
    
    if RemoteRegistry[name] then
        warn(string.format("[TrainSignalRemotes] Remote already exists: %s", name))
        return RemoteRegistry[name]
    end
    
    local existing = ReplicatedStorage:FindFirstChild(name)
    if existing then
        RemoteRegistry[name] = existing
        return existing
    end
    
    local remote
    if remoteType == "RemoteFunction" then
        remote = Instance.new("RemoteFunction")
    else
        remote = Instance.new("RemoteEvent")
    end
    
    remote.Name = name
    remote.Parent = ReplicatedStorage
    RemoteRegistry[name] = remote
    
    print(string.format("[TrainSignalRemotes] ✓ Added %s: %s", remoteType, name))
    return remote
end

-- Initialize on require
Remotes.Initialize()

return Remotes

