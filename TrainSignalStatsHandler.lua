local TrainSignalStatsHandler = {}

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")

-- Get other modules
local UIManager = require(script.Parent.TrainSignalUIManager)

-- Remote events
local statsEvent = ReplicatedStorage:WaitForChild("TrainSignalStats")

-- UI Elements
local statsUI = {
    mainPanel = nil,
    performancePanel = nil,
    operationsPanel = nil,
    trainingPanel = nil,
    charts = {}
}

-- Initialize statistics display
function TrainSignalStatsHandler.Initialize()
    -- Create main stats panel
    local panel = Instance.new("Frame")
    panel.Name = "StatisticsPanel"
    panel.Size = UDim2.new(1, -100, 1, -50)
    panel.Position = UDim2.new(0, 80, 0, 25)
    panel.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
    panel.Visible = false
    
    -- Create performance stats panel
    local perfPanel = Instance.new("Frame")
    perfPanel.Name = "PerformanceStats"
    perfPanel.Size = UDim2.new(0.33, -10, 1, 0)
    perfPanel.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
    perfPanel.Parent = panel
    
    -- Create operations stats panel
    local opsPanel = Instance.new("Frame")
    opsPanel.Name = "OperationsStats"
    opsPanel.Size = UDim2.new(0.33, -10, 1, 0)
    opsPanel.Position = UDim2.new(0.33, 5, 0, 0)
    opsPanel.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
    opsPanel.Parent = panel
    
    -- Create training stats panel
    local trainPanel = Instance.new("Frame")
    trainPanel.Name = "TrainingStats"
    trainPanel.Size = UDim2.new(0.33, -10, 1, 0)
    trainPanel.Position = UDim2.new(0.66, 5, 0, 0)
    trainPanel.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
    trainPanel.Parent = panel
    
    -- Store references
    statsUI.mainPanel = panel
    statsUI.performancePanel = perfPanel
    statsUI.operationsPanel = opsPanel
    statsUI.trainingPanel = trainPanel
    
    -- Register with UI Manager
    UIManager.RegisterComponent("statistics", panel)
    
    -- Initialize sub-panels
    TrainSignalStatsHandler.InitializePerformanceStats()
    TrainSignalStatsHandler.InitializeOperationsStats()
    TrainSignalStatsHandler.InitializeTrainingStats()
end

function TrainSignalStatsHandler.CreateStatDisplay(parent, title, value, format)
    local container = Instance.new("Frame")
    container.Size = UDim2.new(1, -20, 0, 60)
    container.BackgroundTransparency = 1
    
    local titleLabel = Instance.new("TextLabel")
    titleLabel.Text = title
    titleLabel.Size = UDim2.new(1, 0, 0, 25)
    titleLabel.BackgroundTransparency = 1
    titleLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
    titleLabel.Parent = container
    
    local valueLabel = Instance.new("TextLabel")
    valueLabel.Text = format and string.format(format, value) or tostring(value)
    valueLabel.Size = UDim2.new(1, 0, 0, 35)
    valueLabel.Position = UDim2.new(0, 0, 0, 25)
    valueLabel.BackgroundTransparency = 1
    valueLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    valueLabel.TextSize = 24
    valueLabel.Parent = container
    
    return container
end

function TrainSignalStatsHandler.InitializePerformanceStats()
    local panel = statsUI.performancePanel
    
    -- Add title
    local title = Instance.new("TextLabel")
    title.Text = "Performance"
    title.Size = UDim2.new(1, 0, 0, 40)
    title.BackgroundTransparency = 1
    title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.Parent = panel
    
    -- Add stats container
    local container = Instance.new("ScrollingFrame")
    container.Size = UDim2.new(1, -20, 1, -50)
    container.Position = UDim2.new(0, 10, 0, 40)
    container.BackgroundTransparency = 1
    container.Parent = panel
    
    -- Add layout
    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 10)
    layout.Parent = container
    
    -- Create initial stats
    local stats = {
        {"Timing Accuracy", 0, "%.1f%%"},
        {"Safety Score", 0, "%.1f%%"},
        {"Response Time", 0, "%.2fs"},
        {"Efficiency Rating", 0, "%.1f"}
    }
    
    for _, stat in ipairs(stats) do
        local display = TrainSignalStatsHandler.CreateStatDisplay(container, stat[1], stat[2], stat[3])
        display.Parent = container
    end
end

function TrainSignalStatsHandler.InitializeOperationsStats()
    local panel = statsUI.operationsPanel
    
    -- Add title
    local title = Instance.new("TextLabel")
    title.Text = "Operations"
    title.Size = UDim2.new(1, 0, 0, 40)
    title.BackgroundTransparency = 1
    title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.Parent = panel
    
    -- Add stats container
    local container = Instance.new("ScrollingFrame")
    container.Size = UDim2.new(1, -20, 1, -50)
    container.Position = UDim2.new(0, 10, 0, 40)
    container.BackgroundTransparency = 1
    container.Parent = panel
    
    -- Add layout
    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 10)
    layout.Parent = container
    
    -- Create initial stats
    local stats = {
        {"Total Operations", 0, "%d"},
        {"Successful Operations", 0, "%d"},
        {"Incidents", 0, "%d"},
        {"Routes Managed", 0, "%d"}
    }
    
    for _, stat in ipairs(stats) do
        local display = TrainSignalStatsHandler.CreateStatDisplay(container, stat[1], stat[2], stat[3])
        display.Parent = container
    end
end

function TrainSignalStatsHandler.InitializeTrainingStats()
    local panel = statsUI.trainingPanel
    
    -- Add title
    local title = Instance.new("TextLabel")
    title.Text = "Training"
    title.Size = UDim2.new(1, 0, 0, 40)
    title.BackgroundTransparency = 1
    title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.Parent = panel
    
    -- Add stats container
    local container = Instance.new("ScrollingFrame")
    container.Size = UDim2.new(1, -20, 1, -50)
    container.Position = UDim2.new(0, 10, 0, 40)
    container.BackgroundTransparency = 1
    container.Parent = panel
    
    -- Add layout
    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 10)
    layout.Parent = container
    
    -- Create initial stats
    local stats = {
        {"Trainees Helped", 0, "%d"},
        {"Training Sessions", 0, "%d"},
        {"Average Rating", 0, "%.1f"},
        {"Training Hours", 0, "%.1f"}
    }
    
    for _, stat in ipairs(stats) do
        local display = TrainSignalStatsHandler.CreateStatDisplay(container, stat[1], stat[2], stat[3])
        display.Parent = container
    end
end

function TrainSignalStatsHandler.UpdateStats(category, stats)
    local panel
    if category == "performance" then
        panel = statsUI.performancePanel
    elseif category == "operations" then
        panel = statsUI.operationsPanel
    elseif category == "training" then
        panel = statsUI.trainingPanel
    end
    
    if panel then
        local container = panel:FindFirstChildWhichIsA("ScrollingFrame")
        if container then
            for statName, value in pairs(stats) do
                for _, child in ipairs(container:GetChildren()) do
                    if child:IsA("Frame") and child:FindFirstChild("TextLabel") and
                       child:FindFirstChild("TextLabel").Text == statName then
                        local valueLabel = child:FindFirstChild("TextLabel", true)
                        if valueLabel then
                            -- Animate value change
                            local currentValue = tonumber(valueLabel.Text:match("%d+%.?%d*"))
                            if currentValue then
                                local tween = TweenService:Create(valueLabel, TweenInfo.new(0.5), {
                                    TextTransparency = 0
                                })
                                tween:Play()
                                
                                -- Update value
                                valueLabel.Text = type(value) == "number" and
                                    string.format("%.1f", value) or tostring(value)
                            end
                        end
                    end
                end
            end
        end
    end
end

-- Handle stats events
statsEvent.OnClientEvent:Connect(function(category, stats)
    TrainSignalStatsHandler.UpdateStats(category, stats)
end)

return TrainSignalStatsHandler