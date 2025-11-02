--[[
    Train Signal Client Handler
    Author: Michal
    Location in Roblox:
    -> StarterPlayer
        -> StarterPlayerScripts
            -> TrainSignalClientHandler (LocalScript)
    
    This script handles general client-side functionality and UI.
    Must be placed in StarterPlayerScripts for proper client initialization.
]]

local TrainSignalClientHandler = {}

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
-- Get RemoteEvents
local trainingEvent = ReplicatedStorage:WaitForChild("TrainSignalTraining")
local chatEvent = ReplicatedStorage:WaitForChild("TrainSignalChat")
local RunService = game:GetService("RunService")
if RunService:IsServer() then return {} end


-- UI Elements
local trainingUI = {
    mainFrame = nil,
    tutorialFrame = nil,
    practiceFrame = nil
}

-- Initialize UI
ffunction TrainSignalClientHandler.InitializeUI()
    -- 🛡️ Prevent this from running on server
    local RunService = game:GetService("RunService")
    if RunService:IsServer() then return {} end

    -- 🎯 Get PlayerGui
    local Players = game:GetService("Players")
    local player = Players.LocalPlayer
    local playerGui = player:WaitForChild("PlayerGui")

    -- 🚫 Avoid duplicate UI creation
    local existing = playerGui:FindFirstChild("TrainSignalTrainingUI")
    if existing then
        trainingUI.mainFrame      = existing:FindFirstChild("TrainingMainFrame")
        trainingUI.tutorialFrame  = existing:FindFirstChild("TrainingMainFrame"):FindFirstChild("TutorialFrame")
        trainingUI.practiceFrame  = existing:FindFirstChild("TrainingMainFrame"):FindFirstChild("PracticeFrame")
        return
    end

    -- ✅ Create main GUI container
    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "TrainSignalTrainingUI"
    screenGui.ResetOnSpawn = false
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screenGui.Parent = playerGui

    -- 🖼️ Create main frame
    local mainFrame = Instance.new("Frame")
    mainFrame.Name = "TrainingMainFrame"
    mainFrame.Position = UDim2.new(0.5, -300, 0.5, -200)
    mainFrame.Size = UDim2.new(0, 600, 0, 400)
    mainFrame.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
    mainFrame.BackgroundTransparency = 0.1
    mainFrame.Visible = false
    mainFrame.Parent = screenGui

    -- 📚 Tutorial frame
    local tutorialFrame = Instance.new("Frame")
    tutorialFrame.Name = "TutorialFrame"
    tutorialFrame.Size = UDim2.new(1, 0, 1, 0)
    tutorialFrame.BackgroundTransparency = 1
    tutorialFrame.Visible = false
    tutorialFrame.Parent = mainFrame

    -- 🛠️ Practice frame
    local practiceFrame = Instance.new("Frame")
    practiceFrame.Name = "PracticeFrame"
    practiceFrame.Size = UDim2.new(1, 0, 1, 0)
    practiceFrame.BackgroundTransparency = 1
    practiceFrame.Visible = false
    practiceFrame.Parent = mainFrame

    -- 🔗 Store UI refs
    trainingUI.mainFrame = mainFrame
    trainingUI.tutorialFrame = tutorialFrame
    trainingUI.practiceFrame = practiceFrame
end

 

-- Show/Hide training UI
function TrainSignalClientHandler.ToggleTrainingUI(visible)
    if trainingUI.mainFrame then
        trainingUI.mainFrame.Visible = visible
    end
end

-- Handle tutorial progress
function TrainSignalClientHandler.UpdateTutorialProgress(data)
    -- Update tutorial UI with progress
    if trainingUI.tutorialFrame then
        -- Update progress indicators
        -- Add tutorial step information
        -- Show relevant instructions
    end
end

-- Handle practice session
function TrainSignalClientHandler.StartPracticeSession(data)
    if trainingUI.practiceFrame then
        trainingUI.practiceFrame.Visible = true
        trainingUI.tutorialFrame.Visible = false
        
        -- Set up practice scenario
        -- Add interactive elements
        -- Show objectives
    end
end

-- Handle training completion
function TrainSignalClientHandler.CompleteTraining(data)
    -- Show completion message
    local message = string.format(
        "Training Complete!\nScore: %d\nXP Earned: %d",
        data.score or 0,
        data.xp or 0
    )
    
    -- Send chat notification
    chatEvent:FireServer("training_complete", message)
    
    -- Hide training UI after delay
    wait(5)
    TrainSignalClientHandler.ToggleTrainingUI(false)
end

-- Connect to training events
trainingEvent.OnClientEvent:Connect(function(action, data)
    if action == "start_tutorial" then
        TrainSignalClientHandler.ToggleTrainingUI(true)
        TrainSignalClientHandler.UpdateTutorialProgress(data)
    elseif action == "update_progress" then
        TrainSignalClientHandler.UpdateTutorialProgress(data)
    elseif action == "start_practice" then
        TrainSignalClientHandler.StartPracticeSession(data)
    elseif action == "complete_training" then
        TrainSignalClientHandler.CompleteTraining(data)
    end
end)

-- Initialize when player is ready
Players.LocalPlayer.CharacterAdded:Connect(function()
    TrainSignalClientHandler.InitializeUI()
end)

return TrainSignalClientHandler