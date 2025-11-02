-- TrainSignalTestRunner.lua
-- Server script for manual testing of TrainSignalSystem module
-- Place this in ServerScriptService (or run in Studio) to exercise the module on startup

local ServerScriptService = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")

-- Require module
local ok, TrainSignal = pcall(function()
    return require(ServerScriptService:WaitForChild("TrainSignalSystem"))
end)

if not ok or not TrainSignal then
    warn("[TrainSignalTestRunner] Could not require TrainSignalSystem module")
    return
end

-- Simple runner: print semaphores and toggle the first one
spawn(function()
    wait(3) -- give system a moment to initialize
    local list = TrainSignal.GetSemaphoreList()
    print("[TrainSignalTestRunner] Found semaphores:", #list)
    for i, name in ipairs(list) do
        print(" - ", name)
    end

    if #list > 0 then
        local semName = list[1]
        print("[TrainSignalTestRunner] Setting ", semName, "to VMAX")
        TrainSignal.ProcessCommand("vmax", semName, nil)
        wait(1)
        print("[TrainSignalTestRunner] Setting ", semName, "to YELLOW")
        TrainSignal.ProcessCommand("yellow", semName, nil)
        wait(1)
        print("[TrainSignalTestRunner] Setting ", semName, "to STOP")
        TrainSignal.ProcessCommand("stop", semName, nil)
    else
        print("[TrainSignalTestRunner] No semaphores available to test. Add models in workspace.Semaphores and re-run.")
    end
end)
