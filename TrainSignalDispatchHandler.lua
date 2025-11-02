--[[
    Train Signal Dispatch Handler
    Author: Michal
    Location in Roblox:
    -> StarterPlayer
        -> StarterPlayerScripts
            -> TrainSignalDispatch
                -> TrainSignalDispatchHandler (LocalScript)
    
    This script handles dispatch panel interactions on the client side.
    Must be placed within TrainSignalDispatch folder in StarterPlayerScripts.
]]

local TrainSignalDispatchHandler = {}

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")

-- Get other modules
local UIManager = require(script.Parent.TrainSignalUIManager)

-- Remote events
local dispatchEvent = ReplicatedStorage:WaitForChild("TrainSignalDispatch")

-- UI Elements
local dispatchUI = {
    mainPanel = nil,
    signalMap = nil,
    routePanel = nil,
    statusPanel = nil,
    alertPanel = nil
}

-- Constants
local PANEL_COLORS = {
    normal = Color3.fromRGB(40, 40, 40),
    warning = Color3.fromRGB(150, 100, 0),
    danger = Color3.fromRGB(150, 40, 40),
    success = Color3.fromRGB(40, 120, 40)
}

function TrainSignalDispatchHandler.Initialize()
    -- Create main dispatch panel
    local panel = Instance.new("Frame")
    panel.Name = "DispatchPanel"
    panel.Size = UDim2.new(1, -100, 1, -50)
    panel.Position = UDim2.new(0, 80, 0, 25)
    panel.BackgroundColor3 = PANEL_COLORS.normal
    panel.Visible = false
    
    -- Create signal map area
    local map = Instance.new("ScrollingFrame")
    map.Name = "SignalMap"
    map.Size = UDim2.new(0.7, 0, 1, 0)
    map.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
    map.Parent = panel
    
    -- Create route management panel
    local routePanel = Instance.new("Frame")
    routePanel.Name = "RoutePanel"
    routePanel.Size = UDim2.new(0.3, 0, 0.4, 0)
    routePanel.Position = UDim2.new(0.7, 0, 0, 0)
    routePanel.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
    routePanel.Parent = panel
    
    -- Create status panel
    local statusPanel = Instance.new("Frame")
    statusPanel.Name = "StatusPanel"
    statusPanel.Size = UDim2.new(0.3, 0, 0.3, 0)
    statusPanel.Position = UDim2.new(0.7, 0, 0.4, 0)
    statusPanel.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
    statusPanel.Parent = panel
    
    -- Create alert panel
    local alertPanel = Instance.new("Frame")
    alertPanel.Name = "AlertPanel"
    alertPanel.Size = UDim2.new(0.3, 0, 0.3, 0)
    alertPanel.Position = UDim2.new(0.7, 0, 0.7, 0)
    alertPanel.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
    alertPanel.Parent = panel
    
    -- Store references
    dispatchUI.mainPanel = panel
    dispatchUI.signalMap = map
    dispatchUI.routePanel = routePanel
    dispatchUI.statusPanel = statusPanel
    dispatchUI.alertPanel = alertPanel
    
    -- Register with UI Manager
    UIManager.RegisterComponent("dispatch", panel)
    
    -- Initialize sub-components
    TrainSignalDispatchHandler.InitializeMap()
    TrainSignalDispatchHandler.InitializeRoutePanel()
    TrainSignalDispatchHandler.InitializeStatusPanel()
    TrainSignalDispatchHandler.InitializeAlertPanel()
end

function TrainSignalDispatchHandler.InitializeMap()
    local map = dispatchUI.signalMap
    -- Grid setup
    local gridLayout = Instance.new("UIGridLayout")
    gridLayout.CellSize = UDim2.new(0, 40, 0, 40)
    gridLayout.Parent = map
    
    -- Will be populated with signal points from server
end

function TrainSignalDispatchHandler.InitializeRoutePanel()
    local panel = dispatchUI.routePanel
    
    -- Add route list
    local routeList = Instance.new("ScrollingFrame")
    routeList.Size = UDim2.new(1, -20, 0.9, 0)
    routeList.Position = UDim2.new(0, 10, 0, 40)
    routeList.Parent = panel
    
    -- Add title
    local title = Instance.new("TextLabel")
    title.Text = "Active Routes"
    title.Size = UDim2.new(1, 0, 0, 30)
    title.BackgroundTransparency = 1
    title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.Parent = panel
end

function TrainSignalDispatchHandler.InitializeStatusPanel()
    local panel = dispatchUI.statusPanel
    
    -- Add status list
    local statusList = Instance.new("ScrollingFrame")
    statusList.Size = UDim2.new(1, -20, 0.9, 0)
    statusList.Position = UDim2.new(0, 10, 0, 40)
    statusList.Parent = panel
    
    -- Add title
    local title = Instance.new("TextLabel")
    title.Text = "System Status"
    title.Size = UDim2.new(1, 0, 0, 30)
    title.BackgroundTransparency = 1
    title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.Parent = panel
end

function TrainSignalDispatchHandler.InitializeAlertPanel()
    local panel = dispatchUI.alertPanel
    
    -- Add alert list
    local alertList = Instance.new("ScrollingFrame")
    alertList.Size = UDim2.new(1, -20, 0.9, 0)
    alertList.Position = UDim2.new(0, 10, 0, 40)
    alertList.Parent = panel
    
    -- Add title
    local title = Instance.new("TextLabel")
    title.Text = "Active Alerts"
    title.Size = UDim2.new(1, 0, 0, 30)
    title.BackgroundTransparency = 1
    title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.Parent = panel
end

function TrainSignalDispatchHandler.UpdateSignal(signalId, status)
    local signalPoint = dispatchUI.signalMap:FindFirstChild("Signal_" .. signalId)
    if signalPoint then
        -- Update signal point color and status
        local color = status == "danger" and PANEL_COLORS.danger
            or status == "warning" and PANEL_COLORS.warning
            or status == "success" and PANEL_COLORS.success
            or PANEL_COLORS.normal
            
        TweenService:Create(signalPoint, TweenInfo.new(0.3), {
            BackgroundColor3 = color
        }):Play()
    end
end

function TrainSignalDispatchHandler.AddAlert(alertType, message)
    local alertList = dispatchUI.alertPanel:FindFirstChildWhichIsA("ScrollingFrame")
    if alertList then
        local alert = Instance.new("Frame")
        alert.Size = UDim2.new(1, -10, 0, 60)
        alert.BackgroundColor3 = alertType == "danger" and PANEL_COLORS.danger
            or alertType == "warning" and PANEL_COLORS.warning
            or PANEL_COLORS.normal
            
        local messageLabel = Instance.new("TextLabel")
        messageLabel.Text = message
        messageLabel.Size = UDim2.new(1, -20, 1, -10)
        messageLabel.Position = UDim2.new(0, 10, 0, 5)
        messageLabel.BackgroundTransparency = 1
        messageLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
        messageLabel.Parent = alert
        
        alert.Parent = alertList
    end
end

-- Handle dispatch events
dispatchEvent.OnClientEvent:Connect(function(action, ...)
    local args = {...}
    if action == "update_signal" then
        TrainSignalDispatchHandler.UpdateSignal(args[1], args[2])
    elseif action == "add_alert" then
        TrainSignalDispatchHandler.AddAlert(args[1], args[2])
    end
end)

return TrainSignalDispatchHandler