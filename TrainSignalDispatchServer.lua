--[[
    Train Signal Dispatch Server
    Author: Assistant (generated)
    Location in Roblox:
    -> ServerScriptService
        -> TrainSignalDispatch
            -> TrainSignalDispatchServer (ModuleScript)

    Purpose:
    - Ensure RemoteEvents used by the dispatch UI exist in ReplicatedStorage.
    - Expose simple helper functions for server modules to broadcast dispatch updates and alerts to clients.
    - Provide a LockControls helper that notifies clients when UI controls should be locked.
    - Try to automatically hook into common server modules (best-effort, non-fatal).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")

-- Create or get RemoteEvent for dispatch messages
local dispatchEvent = ReplicatedStorage:FindFirstChild("TrainSignalDispatch")
if not dispatchEvent then
    dispatchEvent = Instance.new("RemoteEvent")
    dispatchEvent.Name = "TrainSignalDispatch"
    dispatchEvent.Parent = ReplicatedStorage
end

-- Create or get RemoteEvent for locking controls (clients listen for TrainSignalLockUpdate)
local lockEvent = ReplicatedStorage:FindFirstChild("TrainSignalLockUpdate")
if not lockEvent then
    lockEvent = Instance.new("RemoteEvent")
    lockEvent.Name = "TrainSignalLockUpdate"
    lockEvent.Parent = ReplicatedStorage
end

local Dispatch = {}

--- Broadcast a signal update to all clients.
-- action: "update_signal", args: signalId, status
function Dispatch.BroadcastUpdate(signalId, status)
    if not dispatchEvent then return end
    dispatchEvent:FireAllClients("update_signal", signalId, status)
end

--- Broadcast an alert to all clients.
-- action: "add_alert", args: alertType, message
function Dispatch.BroadcastAlert(alertType, message)
    if not dispatchEvent then return end
    dispatchEvent:FireAllClients("add_alert", alertType, message)
end

--- Lock controls for all clients for a given duration (seconds).
-- This will fire TrainSignalLockUpdate with (true, duration), and then (false, 0) after duration.
function Dispatch.LockControls(duration)
    duration = tonumber(duration) or 0
    if not lockEvent then return end
    lockEvent:FireAllClients(true, duration)

    -- Unlock after duration (non-blocking)
    spawn(function()
        if duration > 0 then
            wait(duration)
        end
        if lockEvent then
            lockEvent:FireAllClients(false, 0)
        end
    end)
end

-- Helper: best-effort integration with server modules
-- If your server modules expose events (SignalChanged, OnAlert, etc.), this will try to connect and forward them.
local function tryHookModule(moduleName)
    local ok, mod = pcall(function()
        local obj = ServerScriptService:FindFirstChild(moduleName) or ServerScriptService:FindFirstChild(moduleName .. ".lua")
        if obj and obj:IsA("ModuleScript") then
            return require(obj)
        end
        -- fallback: attempt to require by waiting for child then requiring
        local waited = ServerScriptService:WaitForChild(moduleName, 2)
        if waited and waited:IsA("ModuleScript") then
            return require(waited)
        end
    end)
    if not ok or type(mod) ~= "table" then
        return nil
    end
    return mod
end

-- Known module hooks (non-fatal)
local candidates = {"TrainSignalSystem", "SignalSystemIntegration", "TrainTracking", "ErrorHandler", "TrainSignalFaults"}
for _, name in ipairs(candidates) do
    local mod = tryHookModule(name)
    if mod then
        -- If module exposes SignalChanged (RBX Event or Bindable), try to connect
        if mod.SignalChanged and type(mod.SignalChanged.Connect) == "function" then
            pcall(function()
                mod.SignalChanged:Connect(function(id, state)
                    Dispatch.BroadcastUpdate(id, state)
                end)
            end)
        end

        -- If module exposes AlertRaised
        if mod.AlertRaised and type(mod.AlertRaised.Connect) == "function" then
            pcall(function()
                mod.AlertRaised:Connect(function(alertType, message)
                    Dispatch.BroadcastAlert(alertType, message)
                end)
            end)
        end

        -- If module exposes LockControls or similar, don't override, but you can call Dispatch.LockControls from there.
    end
end

-- Provide a short remote-callable test function for server-side quick checks
function Dispatch.TestBroadcasts()
    Dispatch.BroadcastAlert("info", "Dispatch server online")
    Dispatch.BroadcastUpdate("TestSignal", "STOP")
end

print("[TrainSignalDispatchServer] Module initialized — dispatch RemoteEvent available")

return Dispatch
