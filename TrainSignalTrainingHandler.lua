--[[
    Train Signal Training Handler
    Author: Michal
    Location in Roblox:
    -> StarterPlayer
        -> StarterPlayerScripts
            -> TrainSignalTraining
                -> TrainSignalTrainingHandler (LocalScript)
    
    This script handles training UI and interactions on the client side.
    Must be placed within TrainSignalTraining folder in StarterPlayerScripts.
]]
local RunService = game:GetService("RunService")
if RunService:IsServer() then return {} end
local Players = game:GetService("Players")
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local trainingEvent = ReplicatedStorage:WaitForChild("TrainSignalTraining")

-- Create Training UI
local function CreateTrainingUI()
    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "TrainSignalTrainingGui"
    screenGui.ResetOnSpawn = false
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screenGui.Parent = playerGui
    
    -- Main training frame
    local mainFrame = Instance.new("Frame")
    mainFrame.Name = "TrainingFrame"
    mainFrame.Size = UDim2.new(0, 500, 0, 400)
    mainFrame.Position = UDim2.new(0.5, -250, 0.5, -200)
    mainFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
    mainFrame.BorderSizePixel = 0
    mainFrame.Visible = false
    mainFrame.Parent = screenGui
   
    
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 12)
    corner.Parent = mainFrame
    
    -- Title bar
    local titleBar = Instance.new("Frame")
    titleBar.Name = "TitleBar"
    titleBar.Size = UDim2.new(1, 0, 0, 50)
    titleBar.BackgroundColor3 = Color3.fromRGB(40, 40, 45)
    titleBar.BorderSizePixel = 0
    titleBar.Parent = mainFrame
    
    local titleCorner = Instance.new("UICorner")
    titleCorner.CornerRadius = UDim.new(0, 12)
    titleCorner.Parent = titleBar
    
    local titleText = Instance.new("TextLabel")
    titleText.Size = UDim2.new(1, -20, 1, 0)
    titleText.Position = UDim2.new(0, 10, 0, 0)
    titleText.BackgroundTransparency = 1
    titleText.Text = "Signal Operator Training"
    titleText.TextColor3 = Color3.fromRGB(255, 255, 255)
    titleText.TextSize = 24
    titleText.Font = Enum.Font.GothamBold
    titleText.Parent = titleBar
    
    -- Progress bar
    local progressFrame = Instance.new("Frame")
    progressFrame.Name = "ProgressFrame"
    progressFrame.Size = UDim2.new(1, -40, 0, 30)
    progressFrame.Position = UDim2.new(0, 20, 0, 60)
    progressFrame.BackgroundColor3 = Color3.fromRGB(40, 40, 45)
    progressFrame.BorderSizePixel = 0
    progressFrame.Parent = mainFrame
    
    local progressCorner = Instance.new("UICorner")
    progressCorner.CornerRadius = UDim.new(0, 6)
    progressCorner.Parent = progressFrame
    
    local progressBar = Instance.new("Frame")
    progressBar.Name = "ProgressBar"
    progressBar.Size = UDim2.new(0, 0, 1, 0)
    progressBar.BackgroundColor3 = Color3.fromRGB(50, 150, 255)
    progressBar.BorderSizePixel = 0
    progressBar.Parent = progressFrame
    
    local progressBarCorner = Instance.new("UICorner")
    progressBarCorner.CornerRadius = UDim.new(0, 6)
    progressBarCorner.Parent = progressBar
    
    local progressText = Instance.new("TextLabel")
    progressText.Size = UDim2.new(1, 0, 1, 0)
    progressText.BackgroundTransparency = 1
    progressText.Text = "Question 1 of 10"
    progressText.TextColor3 = Color3.fromRGB(255, 255, 255)
    progressText.TextSize = 16
    progressText.Font = Enum.Font.GothamBold
    progressText.Parent = progressFrame
    
    -- Question area
    local questionFrame = Instance.new("Frame")
    questionFrame.Name = "QuestionFrame"
    questionFrame.Size = UDim2.new(1, -40, 0, 100)
    questionFrame.Position = UDim2.new(0, 20, 0, 100)
    questionFrame.BackgroundColor3 = Color3.fromRGB(40, 40, 45)
    questionFrame.BorderSizePixel = 0
    questionFrame.Parent = mainFrame
    
    local questionCorner = Instance.new("UICorner")
    questionCorner.CornerRadius = UDim.new(0, 8)
    questionCorner.Parent = questionFrame
    
    local questionText = Instance.new("TextLabel")
    questionText.Name = "QuestionText"
    questionText.Size = UDim2.new(1, -20, 1, 0)
    questionText.Position = UDim2.new(0, 10, 0, 0)
    questionText.BackgroundTransparency = 1
    questionText.Text = "Question text goes here..."
    questionText.TextColor3 = Color3.fromRGB(255, 255, 255)
    questionText.TextSize = 18
    questionText.TextWrapped = true
    questionText.Font = Enum.Font.Gotham
    questionText.TextXAlignment = Enum.TextXAlignment.Left
    questionText.TextYAlignment = Enum.TextYAlignment.Top
    questionText.Parent = questionFrame
    
    -- Answer buttons
    local answersFrame = Instance.new("Frame")
    answersFrame.Name = "AnswersFrame"
    answersFrame.Size = UDim2.new(1, -40, 0, 200)
    answersFrame.Position = UDim2.new(0, 20, 0, 210)
    answersFrame.BackgroundTransparency = 1
    answersFrame.Parent = mainFrame
    
    local function CreateAnswerButton(number)
        local button = Instance.new("TextButton")
        button.Name = "Answer" .. number
        button.Size = UDim2.new(1, 0, 0, 40)
        button.Position = UDim2.new(0, 0, 0, (number - 1) * 50)
        button.BackgroundColor3 = Color3.fromRGB(50, 50, 55)
        button.Text = "Answer option " .. number
        button.TextColor3 = Color3.fromRGB(255, 255, 255)
        button.TextSize = 16
        button.Font = Enum.Font.Gotham
        button.TextWrapped = true
        button.AutoButtonColor = false
        button.Parent = answersFrame
        
        local buttonCorner = Instance.new("UICorner")
        buttonCorner.CornerRadius = UDim.new(0, 6)
        buttonCorner.Parent = button
        
        -- Hover effect
        button.MouseEnter:Connect(function()
            TweenService:Create(button, TweenInfo.new(0.2),
                {BackgroundColor3 = Color3.fromRGB(60, 60, 65)}):Play()
        end)
        
        button.MouseLeave:Connect(function()
            TweenService:Create(button, TweenInfo.new(0.2),
                {BackgroundColor3 = Color3.fromRGB(50, 50, 55)}):Play()
        end)
        
        return button
    end
    
    -- Create answer buttons
    local answerButtons = {}
    for i = 1, 4 do
        answerButtons[i] = CreateAnswerButton(i)
    end
    
    -- Results frame (hidden initially)
    local resultsFrame = Instance.new("Frame")
    resultsFrame.Name = "ResultsFrame"
    resultsFrame.Size = UDim2.new(1, -40, 1, -80)
    resultsFrame.Position = UDim2.new(0, 20, 0, 60)
    resultsFrame.BackgroundColor3 = Color3.fromRGB(40, 40, 45)
    resultsFrame.BorderSizePixel = 0
    resultsFrame.Visible = false
    resultsFrame.Parent = mainFrame
    
    local resultsCorner = Instance.new("UICorner")
    resultsCorner.CornerRadius = UDim.new(0, 8)
    resultsCorner.Parent = resultsFrame
    
    -- Make UI draggable
    local dragging = false
    local dragStart = nil
    local startPos = nil
    
    titleBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            dragStart = input.Position
            startPos = mainFrame.Position
        end
    end)
    
    titleBar.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = false
        end
    end)
    
    titleBar.InputChanged:Connect(function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
            local delta = input.Position - dragStart
            mainFrame.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end)
    
    screenGui.Parent = player:WaitForChild("PlayerGui")
    
    return {
        frame = mainFrame,
        questionText = questionText,
        progressBar = progressBar,
        progressText = progressText,
        answerButtons = answerButtons,
        resultsFrame = resultsFrame
    }
end

-- Create UI instance
local ui = CreateTrainingUI()
local currentQuestion = nil

-- Handle server events
trainingEvent.OnClientEvent:Connect(function(action, data)
    if action == "question" then
        -- Show question
        ui.frame.Visible = true
        ui.resultsFrame.Visible = false
        currentQuestion = data
        
        -- Update progress
        ui.progressText.Text = string.format("Question %d of %d",
            data.questionNumber, data.totalQuestions)
        local progress = data.questionNumber / data.totalQuestions
        TweenService:Create(ui.progressBar, TweenInfo.new(0.3),
            {Size = UDim2.new(progress, 0, 1, 0)}):Play()
        
        -- Update question
        ui.questionText.Text = data.question
        
        -- Update answer buttons
        for i, button in ipairs(ui.answerButtons) do
            button.Text = data.options[i]
            button.BackgroundColor3 = Color3.fromRGB(50, 50, 55)
            
            -- Set up click handler
            button.MouseButton1Click:Connect(function()
                if currentQuestion then
                    trainingEvent:FireServer("submit_answer",
                        currentQuestion.questionNumber, i)
                end
            end)
        end
        
    elseif action == "results" then
        -- Show results
        ui.resultsFrame:ClearAllChildren()
        
        -- Create results display
        local resultTitle = Instance.new("TextLabel")
        resultTitle.Size = UDim2.new(1, -20, 0, 40)
        resultTitle.Position = UDim2.new(0, 10, 0, 10)
        resultTitle.BackgroundTransparency = 1
        resultTitle.Text = string.format("Training Complete - Score: %d%%",
            data.score)
        resultTitle.TextColor3 = data.passed and
            Color3.fromRGB(100, 255, 100) or
            Color3.fromRGB(255, 100, 100)
        resultTitle.TextSize = 24
        resultTitle.Font = Enum.Font.GothamBold
        resultTitle.Parent = ui.resultsFrame
        
        -- Show certification status if passed
        if data.passed then
            local certLabel = Instance.new("TextLabel")
            certLabel.Size = UDim2.new(1, -20, 0, 30)
            certLabel.Position = UDim2.new(0, 10, 0, 60)
            certLabel.BackgroundTransparency = 1
            certLabel.Text = "🎉 Certification Achieved!"
            certLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
            certLabel.TextSize = 18
            certLabel.Font = Enum.Font.GothamBold
            certLabel.Parent = ui.resultsFrame
        end
        
        ui.resultsFrame.Visible = true
    end
end)

-- Return the module
return {
    ShowUI = function() ui.frame.Visible = true end,
    HideUI = function() ui.frame.Visible = false end,
    IsVisible = function() return ui.frame.Visible end
}