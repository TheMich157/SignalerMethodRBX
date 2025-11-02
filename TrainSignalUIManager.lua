--[[
    Train Signal UI Manager Module
    Author: Michal
    Location in Roblox:
    -> ReplicatedStorage
        -> TrainSignalShared
            -> TrainSignalUIManager (ModuleScript)
    
    This module manages all UI components and interactions.
    Must be placed within TrainSignalShared folder in ReplicatedStorage for both server and client access.
]]

local TrainSignalUIManager = {}

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
if RunService:IsServer() then return {} end
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")


-- Constants
local TWEEN_INFO = TweenInfo.new(
    0.3,                    -- Time
    Enum.EasingStyle.Quad,  -- EasingStyle
    Enum.EasingDirection.Out -- EasingDirection
)

-- UI Components
local uiComponents = {
    mainMenu = nil,
    notifications = nil,
    training = nil,
    rewards = nil,
    leaderboard = nil,
    dispatch = nil
}

-- Initialize core UI
function TrainSignalUIManager.Initialize()
    -- Create main ScreenGui
    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "TrainSignalUI"
    screenGui.ResetOnSpawn = false
    screenGui.Parent = playerGui
    -- Create main menu
    local mainMenu = Instance.new("Frame")
    mainMenu.Name = "MainMenu"
    mainMenu.Size = UDim2.new(0, 50, 1, 0)
    mainMenu.Position = UDim2.new(0, 0, 0, 0)
    mainMenu.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
    mainMenu.Parent = screenGui
    
    -- Create notification area
    local notifications = Instance.new("Frame")
    notifications.Name = "Notifications"
    notifications.Size = UDim2.new(0.3, 0, 1, 0)
    notifications.Position = UDim2.new(1, -300, 0, 0)
    notifications.BackgroundTransparency = 1
    notifications.Parent = screenGui
    
    -- Store references
    uiComponents.mainMenu = mainMenu
    uiComponents.notifications = notifications
    

    
    -- Initialize sub-components
    TrainSignalUIManager.InitializeMainMenu()
end

-- Initialize main menu
function TrainSignalUIManager.InitializeMainMenu()
    local menu = uiComponents.mainMenu
    local buttons = {
        {name = "Training", icon = "📚"},
        {name = "Dispatch", icon = "🚂"},
        {name = "Rewards", icon = "🏆"},
        {name = "Leaderboard", icon = "📊"},
        {name = "Settings", icon = "⚙️"}
    }
    
    -- Create buttons
    for i, btn in ipairs(buttons) do
        local button = Instance.new("TextButton")
        button.Name = btn.name .. "Button"
        button.Size = UDim2.new(1, 0, 0, 50)
        button.Position = UDim2.new(0, 0, 0, (i-1) * 60)
        button.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
        button.Text = btn.icon
        button.TextSize = 24
        button.Parent = menu
        
        -- Add hover effect
        button.MouseEnter:Connect(function()
            TweenService:Create(button, TWEEN_INFO, {
                BackgroundColor3 = Color3.fromRGB(80, 80, 80)
            }):Play()
        end)
        
        button.MouseLeave:Connect(function()
            TweenService:Create(button, TWEEN_INFO, {
                BackgroundColor3 = Color3.fromRGB(60, 60, 60)
            }):Play()
        end)
        
        -- Add click handling
        button.MouseButton1Click:Connect(function()
            TrainSignalUIManager.HandleMenuClick(btn.name)
        end)
    end
end

-- Handle menu button clicks
function TrainSignalUIManager.HandleMenuClick(menuName)
    -- Hide all panels first
    for _, component in pairs(uiComponents) do
        if component and component ~= uiComponents.mainMenu and component ~= uiComponents.notifications then
            component.Visible = false
        end
    end
    
    -- Show selected panel
    if menuName == "Training" and uiComponents.training then
        uiComponents.training.Visible = true
    elseif menuName == "Dispatch" and uiComponents.dispatch then
        uiComponents.dispatch.Visible = true
    elseif menuName == "Rewards" and uiComponents.rewards then
        uiComponents.rewards.Visible = true
    elseif menuName == "Leaderboard" and uiComponents.leaderboard then
        uiComponents.leaderboard.Visible = true
    end
end

-- Show notification
function TrainSignalUIManager.ShowNotification(title, message, notifType)
    local notifFrame = Instance.new("Frame")
    notifFrame.Size = UDim2.new(1, -20, 0, 80)
    notifFrame.Position = UDim2.new(0, 10, 1, 0)
    notifFrame.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
    
    -- Add title
    local titleLabel = Instance.new("TextLabel")
    titleLabel.Text = title
    titleLabel.Size = UDim2.new(1, 0, 0, 30)
    titleLabel.BackgroundTransparency = 1
    titleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    titleLabel.Parent = notifFrame
    
    -- Add message
    local messageLabel = Instance.new("TextLabel")
    messageLabel.Text = message
    messageLabel.Position = UDim2.new(0, 0, 0, 30)
    messageLabel.Size = UDim2.new(1, 0, 0, 50)
    messageLabel.BackgroundTransparency = 1
    messageLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
    messageLabel.Parent = notifFrame
    
    -- Add to notification area
    notifFrame.Parent = uiComponents.notifications
    
    -- Animate in
    notifFrame:TweenPosition(
        UDim2.new(0, 10, 0, #uiComponents.notifications:GetChildren() * 90),
        Enum.EasingDirection.Out,
        Enum.EasingStyle.Quad,
        0.5,
        true
    )
    
    -- Remove after delay
    spawn(function()
        wait(5)
        notifFrame:TweenPosition(
            UDim2.new(1, 0, notifFrame.Position.Y.Scale, notifFrame.Position.Y.Offset),
            Enum.EasingDirection.In,
            Enum.EasingStyle.Quad,
            0.5,
            true,
            function()
                notifFrame:Destroy()
            end
        )
    end)
end

-- Register UI component
function TrainSignalUIManager.RegisterComponent(name, component)
    uiComponents[name:lower()] = component
end

-- Get UI component
function TrainSignalUIManager.GetComponent(name)
    return uiComponents[name:lower()]
end

return TrainSignalUIManager