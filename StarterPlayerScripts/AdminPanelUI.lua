-- Admin Panel UI - Client-side interface for comprehensive admin tools
-- Rank-based access: Group rank 240+ required
-- Press F9 or INSERT to toggle

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Wait for RemoteEvent
local AdminPanelRemote = ReplicatedStorage:WaitForChild("TrainSignalAdminPanel", 10)
if not AdminPanelRemote then
	warn("[AdminPanel] RemoteEvent 'TrainSignalAdminPanel' not found! Admin panel disabled.")
	return
end

-- Forward declarations
local updatePlayerList
local updateSignalList
local updateDiagnostics
local updateAuditLog
local currentPlayerList
local currentSignalList
local currentDiagnosticsPanel
local currentAuditLogPanel
local selectedPlayer

-- UI Constants
local PANEL_SIZE = UDim2.fromOffset(900, 550)
local COLORS = {
	BG = Color3.fromRGB(25, 25, 30),
	TAB = Color3.fromRGB(35, 35, 40),
	ACTIVE_TAB = Color3.fromRGB(45, 120, 220),
	BUTTON = Color3.fromRGB(50, 130, 240),
	BUTTON_HOVER = Color3.fromRGB(60, 140, 250),
	DANGER = Color3.fromRGB(220, 50, 50),
	SUCCESS = Color3.fromRGB(50, 200, 100),
	WARNING = Color3.fromRGB(220, 180, 50),
	TEXT = Color3.fromRGB(255, 255, 255),
	TEXT_DIM = Color3.fromRGB(180, 180, 180)
}

-- State
local isPanelOpen = false
local currentTab = "Players"
local playerCache = {}

-- Create ScreenGui first (needed by showToast)
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "AdminPanelUI"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

-- Toast notification system
local function showToast(message, isSuccess)
	local toast = Instance.new("Frame")
	toast.Size = UDim2.fromOffset(400, 60)
	toast.Position = UDim2.new(0.5, -200, 0, -70)
	toast.BackgroundColor3 = isSuccess and COLORS.SUCCESS or COLORS.DANGER
	toast.BorderSizePixel = 0
	toast.ZIndex = 2000
	toast.Parent = screenGui
	
	local toastCorner = Instance.new("UICorner")
	toastCorner.CornerRadius = UDim.new(0, 10)
	toastCorner.Parent = toast
	
	local toastLabel = Instance.new("TextLabel")
	toastLabel.Size = UDim2.new(1, -20, 1, 0)
	toastLabel.Position = UDim2.fromOffset(10, 0)
	toastLabel.BackgroundTransparency = 1
	toastLabel.Font = Enum.Font.GothamBold
	toastLabel.Text = (isSuccess and "✅ " or "❌ ") .. message
	toastLabel.TextColor3 = COLORS.TEXT
	toastLabel.TextSize = 16
	toastLabel.TextWrapped = true
	toastLabel.Parent = toast
	
	-- Animate in
	TweenService:Create(toast, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, -200, 0, 20)
	}):Play()
	
	-- Animate out after 3 seconds
	task.delay(3, function()
		TweenService:Create(toast, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
			Position = UDim2.new(0.5, -200, 0, -70)
		}):Play()
		task.delay(0.4, function()
			toast:Destroy()
		end)
	end)
end

-- Listen for server responses
AdminPanelRemote.OnClientEvent:Connect(function(status, action, data)
	if status == "success" then
		print("[AdminPanel] ✅ Success:", action, "| Data:", tostring(data))
		
		-- Show toast for user actions
		if action == "promote" or action == "demote" or action == "kick" or action == "award_xp" or 
		   action == "blacklist" or action == "unblacklist" or action == "clear_signals" or 
		   action == "reset_signal" or action == "unstuck_signal" then
			showToast(tostring(data), true)
		end
		
		-- Handle data responses
		if action == "get_players" and data then
			playerCache = data
			if updatePlayerList then updatePlayerList(data) end
		elseif action == "get_signals" and data then
			if updateSignalList then updateSignalList(data) end
		elseif action == "get_diagnostics" and data then
			if updateDiagnostics then updateDiagnostics(data) end
		elseif action == "get_audit_log" and data then
			if updateAuditLog then updateAuditLog(data) end
		elseif action == "promote" or action == "demote" or action == "kick" or action == "award_xp" then
			-- Refresh player list after action
			AdminPanelRemote:FireServer("get_players")
		end
	elseif status == "error" then
		warn("[AdminPanel] ❌ Error:", tostring(data))
		showToast(tostring(data) or "Unknown error", false)
	end
end)

-- Main panel (screenGui already created at top)
local mainFrame = Instance.new("Frame")
mainFrame.Name = "MainPanel"
mainFrame.Size = PANEL_SIZE
mainFrame.Position = UDim2.new(0.5, -450, 0.5, -275)
mainFrame.BackgroundColor3 = COLORS.BG
mainFrame.BorderSizePixel = 0
mainFrame.Visible = false
mainFrame.Parent = screenGui

local mainCorner = Instance.new("UICorner")
mainCorner.CornerRadius = UDim.new(0, 12)
mainCorner.Parent = mainFrame

-- Title bar
local titleBar = Instance.new("Frame")
titleBar.Size = UDim2.new(1, 0, 0, 50)
titleBar.BackgroundColor3 = COLORS.TAB
titleBar.BorderSizePixel = 0
titleBar.Parent = mainFrame

local titleCorner = Instance.new("UICorner")
titleCorner.CornerRadius = UDim.new(0, 12)
titleCorner.Parent = titleBar

local titleLabel = Instance.new("TextLabel")
titleLabel.Size = UDim2.new(1, -100, 1, 0)
titleLabel.Position = UDim2.fromOffset(16, 0)
titleLabel.BackgroundTransparency = 1
titleLabel.Font = Enum.Font.GothamBold
titleLabel.Text = "🔧 ADMIN PANEL [FULL ACCESS]"
titleLabel.TextColor3 = COLORS.TEXT
titleLabel.TextSize = 18
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.Parent = titleBar

local closeButton = Instance.new("TextButton")
closeButton.Size = UDim2.fromOffset(40, 40)
closeButton.Position = UDim2.new(1, -45, 0, 5)
closeButton.BackgroundColor3 = COLORS.DANGER
closeButton.BorderSizePixel = 0
closeButton.Font = Enum.Font.GothamBold
closeButton.Text = "×"
closeButton.TextColor3 = COLORS.TEXT
closeButton.TextSize = 24
closeButton.Parent = titleBar

local closeBtnCorner = Instance.new("UICorner")
closeBtnCorner.CornerRadius = UDim.new(0, 8)
closeBtnCorner.Parent = closeButton

-- Tab container
local tabContainer = Instance.new("Frame")
tabContainer.Size = UDim2.new(1, 0, 0, 40)
tabContainer.Position = UDim2.fromOffset(0, 50)
tabContainer.BackgroundColor3 = COLORS.TAB
tabContainer.BorderSizePixel = 0
tabContainer.Parent = mainFrame

local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
tabLayout.Padding = UDim.new(0, 2)
tabLayout.Parent = tabContainer

-- Content frame
local contentFrame = Instance.new("Frame")
contentFrame.Size = UDim2.new(1, -20, 1, -110)
contentFrame.Position = UDim2.fromOffset(10, 100)
contentFrame.BackgroundTransparency = 1
contentFrame.Parent = mainFrame

-- Helper: Create button
local function createButton(text, color, parent, position, size)
	local btn = Instance.new("TextButton")
	btn.Size = size or UDim2.fromOffset(120, 32)
	btn.Position = position
	btn.BackgroundColor3 = color
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.GothamBold
	btn.Text = text
	btn.TextColor3 = COLORS.TEXT
	btn.TextSize = 14
	btn.Parent = parent
	
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = btn
	
	return btn
end

-- Tab functions
local function updateTabs()
	for _, tab in ipairs(tabContainer:GetChildren()) do
		if tab:IsA("TextButton") then
			tab.BackgroundColor3 = (tab.Text == currentTab) and COLORS.ACTIVE_TAB or COLORS.TAB
		end
	end
end

local function updateContent()
	-- Clear
	for _, child in ipairs(contentFrame:GetChildren()) do
		child:Destroy()
	end
	
	-- Load content
	if currentTab == "Players" then
		createPlayersTab()
	elseif currentTab == "Signals" then
		createSignalsTab()
	elseif currentTab == "Diagnostics" then
		createDiagnosticsTab()
	elseif currentTab == "Logs" then
		createLogsTab()
	end
end

local function createTab(name, order)
	local tab = Instance.new("TextButton")
	tab.Name = name .. "Tab"
	tab.Size = UDim2.fromOffset(140, 40)
	tab.BackgroundColor3 = COLORS.TAB
	tab.BorderSizePixel = 0
	tab.Font = Enum.Font.GothamBold
	tab.Text = name
	tab.TextColor3 = COLORS.TEXT
	tab.TextSize = 14
	tab.LayoutOrder = order
	tab.Parent = tabContainer
	
	tab.MouseButton1Click:Connect(function()
		currentTab = name
		updateTabs()
		updateContent()
	end)
	
	return tab
end

-- Update player list
function updatePlayerList(players)
	if not currentPlayerList then return end
	
	-- Clear existing
	for _, child in ipairs(currentPlayerList:GetChildren()) do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	
	-- Add players
	for _, playerData in ipairs(players) do
		local playerBtn = Instance.new("TextButton")
		playerBtn.Size = UDim2.new(1, -8, 0, 36)
		playerBtn.BackgroundColor3 = COLORS.TAB
		playerBtn.BorderSizePixel = 0
		playerBtn.Font = Enum.Font.Gotham
		playerBtn.Text = string.format("%s (%s) - XP: %d - Group: %d", 
			playerData.name, playerData.rank, playerData.xp, playerData.groupRank)
		playerBtn.TextColor3 = COLORS.TEXT
		playerBtn.TextSize = 12
		playerBtn.TextXAlignment = Enum.TextXAlignment.Left
		playerBtn.Parent = currentPlayerList
		
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 4)
		corner.Parent = playerBtn
		
		local padding = Instance.new("UIPadding")
		padding.PaddingLeft = UDim.new(0, 8)
		padding.Parent = playerBtn
		
		-- Click to select player
		playerBtn.MouseButton1Click:Connect(function()
			selectedPlayer = Players:GetPlayerByUserId(playerData.userId)
			if selectedPlayer then
				showPlayerActions(playerData)
			end
		end)
	end
end

-- Show player actions panel
function showPlayerActions(playerData)
	-- Create action panel
	local actionPanel = Instance.new("Frame")
	actionPanel.Size = UDim2.new(0.55, -10, 1, 0)
	actionPanel.Position = UDim2.new(0.45, 5, 0, 0)
	actionPanel.BackgroundColor3 = COLORS.TAB
	actionPanel.BorderSizePixel = 0
	actionPanel.Parent = contentFrame
	
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = actionPanel
	
	-- Player info
	local infoLabel = Instance.new("TextLabel")
	infoLabel.Size = UDim2.new(1, -20, 0, 80)
	infoLabel.Position = UDim2.fromOffset(10, 10)
	infoLabel.BackgroundTransparency = 1
	infoLabel.Font = Enum.Font.GothamBold
	infoLabel.Text = string.format("Selected: %s\nRank: %s (XP: %d)\nGroup Rank: %d\nBlacklisted: %s",
		playerData.name, playerData.rank, playerData.xp, playerData.groupRank,
		playerData.isBlacklisted and "YES" or "NO")
	infoLabel.TextColor3 = COLORS.TEXT
	infoLabel.TextSize = 14
	infoLabel.TextXAlignment = Enum.TextXAlignment.Left
	infoLabel.TextYAlignment = Enum.TextYAlignment.Top
	infoLabel.TextWrapped = true
	infoLabel.Parent = actionPanel
	
	-- Action buttons
	local y = 100
	
	-- Promote
	local promoteBtn = createButton("Promote", COLORS.SUCCESS, actionPanel, UDim2.fromOffset(10, y), UDim2.fromOffset(180, 36))
	promoteBtn.MouseButton1Click:Connect(function()
		AdminPanelRemote:FireServer("promote", selectedPlayer)
	end)
	
	-- Demote
	local demoteBtn = createButton("Demote", COLORS.WARNING, actionPanel, UDim2.fromOffset(200, y), UDim2.fromOffset(180, 36))
	demoteBtn.MouseButton1Click:Connect(function()
		AdminPanelRemote:FireServer("demote", selectedPlayer)
	end)
	
	y = y + 46
	
	-- Award XP
	local xpBtn = createButton("Award 100 XP", COLORS.BUTTON, actionPanel, UDim2.fromOffset(10, y), UDim2.fromOffset(180, 36))
	xpBtn.MouseButton1Click:Connect(function()
		AdminPanelRemote:FireServer("award_xp", selectedPlayer, 100, "Admin award")
	end)
	
	-- Kick
	local kickBtn = createButton("Kick Player", COLORS.DANGER, actionPanel, UDim2.fromOffset(200, y), UDim2.fromOffset(180, 36))
	kickBtn.MouseButton1Click:Connect(function()
		AdminPanelRemote:FireServer("kick", selectedPlayer, "Kicked by admin")
	end)
	
	y = y + 46
	
	-- Blacklist
	if not playerData.isBlacklisted then
		local blacklistBtn = createButton("Blacklist", COLORS.DANGER, actionPanel, UDim2.fromOffset(10, y), UDim2.fromOffset(370, 36))
		blacklistBtn.MouseButton1Click:Connect(function()
			AdminPanelRemote:FireServer("blacklist", playerData.userId, "Admin decision")
		end)
	else
		local unblacklistBtn = createButton("Unblacklist", COLORS.SUCCESS, actionPanel, UDim2.fromOffset(10, y), UDim2.fromOffset(370, 36))
		unblacklistBtn.MouseButton1Click:Connect(function()
			AdminPanelRemote:FireServer("unblacklist", playerData.userId)
		end)
	end
end

-- Players tab
function createPlayersTab()
	-- Left: Player list
	local listFrame = Instance.new("ScrollingFrame")
	listFrame.Size = UDim2.new(0.4, -5, 1, 0)
	listFrame.Position = UDim2.fromOffset(0, 0)
	listFrame.BackgroundColor3 = COLORS.TAB
	listFrame.BorderSizePixel = 0
	listFrame.ScrollBarThickness = 6
	listFrame.Parent = contentFrame
	
	currentPlayerList = listFrame
	
	local listCorner = Instance.new("UICorner")
	listCorner.CornerRadius = UDim.new(0, 8)
	listCorner.Parent = listFrame
	
	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 4)
	listLayout.Parent = listFrame
	
	listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		listFrame.CanvasSize = UDim2.fromOffset(0, listLayout.AbsoluteContentSize.Y + 10)
	end)
	
	-- Right: Instructions
	local infoLabel = Instance.new("TextLabel")
	infoLabel.Size = UDim2.new(0.55, -5, 1, 0)
	infoLabel.Position = UDim2.new(0.45, 5, 0, 0)
	infoLabel.BackgroundColor3 = COLORS.TAB
	infoLabel.BorderSizePixel = 0
	infoLabel.Font = Enum.Font.Gotham
	infoLabel.Text = "← Click on a player to see actions\n\nAvailable actions:\n• Promote/Demote\n• Award XP\n• Kick\n• Blacklist/Unblacklist"
	infoLabel.TextColor3 = COLORS.TEXT_DIM
	infoLabel.TextSize = 14
	infoLabel.TextWrapped = true
	infoLabel.TextYAlignment = Enum.TextYAlignment.Top
	infoLabel.Parent = contentFrame
	
	local infoCorner = Instance.new("UICorner")
	infoCorner.CornerRadius = UDim.new(0, 8)
	infoCorner.Parent = infoLabel
	
	local infoPadding = Instance.new("UIPadding")
	infoPadding.PaddingLeft = UDim.new(0, 16)
	infoPadding.PaddingTop = UDim.new(0, 16)
	infoPadding.Parent = infoLabel
	
	-- Request players
	AdminPanelRemote:FireServer("get_players")
end

-- Signals tab
function createSignalsTab()
	local signalList = Instance.new("ScrollingFrame")
	signalList.Size = UDim2.new(0.6, -5, 1, 0)
	signalList.BackgroundColor3 = COLORS.TAB
	signalList.BorderSizePixel = 0
	signalList.ScrollBarThickness = 6
	signalList.Parent = contentFrame
	
	currentSignalList = signalList
	
	local listCorner = Instance.new("UICorner")
	listCorner.CornerRadius = UDim.new(0, 8)
	listCorner.Parent = signalList
	
	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 4)
	listLayout.Parent = signalList
	
	listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		signalList.CanvasSize = UDim2.fromOffset(0, listLayout.AbsoluteContentSize.Y + 10)
	end)
	
	-- Actions panel
	local actionsPanel = Instance.new("Frame")
	actionsPanel.Size = UDim2.new(0.4, -5, 1, 0)
	actionsPanel.Position = UDim2.new(0.6, 5, 0, 0)
	actionsPanel.BackgroundColor3 = COLORS.TAB
	actionsPanel.BorderSizePixel = 0
	actionsPanel.Parent = contentFrame
	
	local actionsCorner = Instance.new("UICorner")
	actionsCorner.CornerRadius = UDim.new(0, 8)
	actionsCorner.Parent = actionsPanel
	
	local actionsTitle = Instance.new("TextLabel")
	actionsTitle.Size = UDim2.new(1, -20, 0, 30)
	actionsTitle.Position = UDim2.fromOffset(10, 10)
	actionsTitle.BackgroundTransparency = 1
	actionsTitle.Font = Enum.Font.GothamBold
	actionsTitle.Text = "Signal Actions"
	actionsTitle.TextColor3 = COLORS.TEXT
	actionsTitle.TextSize = 16
	actionsTitle.TextXAlignment = Enum.TextXAlignment.Left
	actionsTitle.Parent = actionsPanel
	
	-- Clear All button
	local clearAllBtn = createButton("Clear All Signals", COLORS.WARNING, actionsPanel, UDim2.fromOffset(10, 50), UDim2.new(1, -20, 0, 40))
	clearAllBtn.MouseButton1Click:Connect(function()
		AdminPanelRemote:FireServer("clear_signals")
		print("[AdminPanel] Clearing all signals...")
	end)
	
	-- Request signal list
	AdminPanelRemote:FireServer("get_signals")
end

-- Update signal list
function updateSignalList(signals)
	if not currentSignalList then return end
	
	-- Clear existing
	for _, child in ipairs(currentSignalList:GetChildren()) do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	
	-- Add signals
	for _, signalData in ipairs(signals) do
		local signalBtn = Instance.new("TextButton")
		signalBtn.Size = UDim2.new(1, -8, 0, 40)
		signalBtn.BackgroundColor3 = COLORS.TAB
		signalBtn.BorderSizePixel = 0
		signalBtn.Font = Enum.Font.Gotham
		signalBtn.Text = string.format("%s - %s", signalData.name, signalData.state)
		signalBtn.TextColor3 = COLORS.TEXT
		signalBtn.TextSize = 12
		signalBtn.TextXAlignment = Enum.TextXAlignment.Left
		signalBtn.Parent = currentSignalList
		
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 4)
		corner.Parent = signalBtn
		
		local padding = Instance.new("UIPadding")
		padding.PaddingLeft = UDim.new(0, 8)
		padding.Parent = signalBtn
		
		-- Actions container
		local actionsContainer = Instance.new("Frame")
		actionsContainer.Size = UDim2.fromOffset(180, 32)
		actionsContainer.Position = UDim2.new(1, -190, 0.5, -16)
		actionsContainer.BackgroundTransparency = 1
		actionsContainer.Parent = signalBtn
		
		-- Reset button
		local resetBtn = createButton("Reset", COLORS.WARNING, actionsContainer, UDim2.fromOffset(0, 0), UDim2.fromOffset(85, 32))
		resetBtn.MouseButton1Click:Connect(function()
			AdminPanelRemote:FireServer("reset_signal", signalData.name)
		end)
		
		-- Unstuck button
		local unstuckBtn = createButton("Unstuck", COLORS.BUTTON, actionsContainer, UDim2.fromOffset(95, 0), UDim2.fromOffset(85, 32))
		unstuckBtn.MouseButton1Click:Connect(function()
			AdminPanelRemote:FireServer("unstuck_signal", signalData.name)
		end)
	end
end

-- Diagnostics tab
function createDiagnosticsTab()
	local diagPanel = Instance.new("Frame")
	diagPanel.Size = UDim2.new(1, 0, 1, 0)
	diagPanel.BackgroundColor3 = COLORS.TAB
	diagPanel.BorderSizePixel = 0
	diagPanel.Parent = contentFrame
	
	currentDiagnosticsPanel = diagPanel
	
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = diagPanel
	
	local infoLabel = Instance.new("TextLabel")
	infoLabel.Size = UDim2.new(1, -20, 1, -20)
	infoLabel.Position = UDim2.fromOffset(10, 10)
	infoLabel.BackgroundTransparency = 1
	infoLabel.Font = Enum.Font.Code
	infoLabel.Text = "Loading diagnostics..."
	infoLabel.TextColor3 = COLORS.TEXT
	infoLabel.TextSize = 12
	infoLabel.TextXAlignment = Enum.TextXAlignment.Left
	infoLabel.TextYAlignment = Enum.TextYAlignment.Top
	infoLabel.TextWrapped = true
	infoLabel.Parent = diagPanel
	
	-- Request diagnostics
	AdminPanelRemote:FireServer("get_diagnostics")
end

-- Update diagnostics
function updateDiagnostics(data)
	if not currentDiagnosticsPanel then return end
	
	local infoLabel = currentDiagnosticsPanel:FindFirstChildOfClass("TextLabel")
	if infoLabel then
		local text = string.format([[
=== SYSTEM DIAGNOSTICS ===

Uptime: %d seconds (%d minutes)

Players:
  Total: %d
  By Rank: %s

Signals:
  Total: %d
  By State: %s

System:
  Emergency Active: %s
  Blacklisted Users: %d
]],
			data.uptime, math.floor(data.uptime / 60),
			data.players.total,
			tableToString(data.players.byRank),
			data.signals.total,
			tableToString(data.signals.byState),
			tostring(data.system.emergencyActive),
			data.system.blacklistedUsers
		)
		infoLabel.Text = text
	end
end

-- Logs tab
function createLogsTab()
	local logPanel = Instance.new("ScrollingFrame")
	logPanel.Size = UDim2.new(1, 0, 1, 0)
	logPanel.BackgroundColor3 = COLORS.TAB
	logPanel.BorderSizePixel = 0
	logPanel.ScrollBarThickness = 6
	logPanel.Parent = contentFrame
	
	currentAuditLogPanel = logPanel
	
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = logPanel
	
	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 4)
	listLayout.Parent = logPanel
	
	listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		logPanel.CanvasSize = UDim2.fromOffset(0, listLayout.AbsoluteContentSize.Y + 10)
	end)
	
	-- Request audit log
	AdminPanelRemote:FireServer("get_audit_log", 50)
end

-- Update audit log
function updateAuditLog(logs)
	if not currentAuditLogPanel then return end
	
	-- Clear existing
	for _, child in ipairs(currentAuditLogPanel:GetChildren()) do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	
	if #logs == 0 then
		local emptyLabel = Instance.new("TextLabel")
		emptyLabel.Size = UDim2.new(1, -20, 0, 40)
		emptyLabel.Position = UDim2.fromOffset(10, 10)
		emptyLabel.BackgroundTransparency = 1
		emptyLabel.Font = Enum.Font.Gotham
		emptyLabel.Text = "No audit log entries yet"
		emptyLabel.TextColor3 = COLORS.TEXT_DIM
		emptyLabel.TextSize = 14
		emptyLabel.Parent = currentAuditLogPanel
		return
	end
	
	-- Add logs
	for _, logEntry in ipairs(logs) do
		local logLabel = Instance.new("TextLabel")
		logLabel.Size = UDim2.new(1, -16, 0, 50)
		logLabel.BackgroundColor3 = Color3.fromRGB(40, 45, 52)
		logLabel.BorderSizePixel = 0
		logLabel.Font = Enum.Font.Code
		logLabel.Text = string.format("[%s] %s: %s\nTarget: %s | Details: %s",
			os.date("%H:%M:%S", logEntry.timestamp),
			logEntry.admin,
			logEntry.action,
			logEntry.target or "N/A",
			logEntry.details or "")
		logLabel.TextColor3 = COLORS.TEXT
		logLabel.TextSize = 11
		logLabel.TextXAlignment = Enum.TextXAlignment.Left
		logLabel.TextYAlignment = Enum.TextYAlignment.Top
		logLabel.TextWrapped = true
		logLabel.Parent = currentAuditLogPanel
		
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 4)
		corner.Parent = logLabel
		
		local padding = Instance.new("UIPadding")
		padding.PaddingLeft = UDim.new(0, 8)
		padding.PaddingTop = UDim.new(0, 4)
		padding.Parent = logLabel
	end
end

-- Helper: table to string
function tableToString(t)
	local parts = {}
	for k, v in pairs(t) do
		table.insert(parts, tostring(k) .. "=" .. tostring(v))
	end
	return table.concat(parts, ", ")
end

-- Create tabs
createTab("Players", 1)
createTab("Signals", 2)
createTab("Diagnostics", 3)
createTab("Logs", 4)

-- Toggle panel
local function togglePanel()
	isPanelOpen = not isPanelOpen
	mainFrame.Visible = isPanelOpen
	if isPanelOpen then
		updateTabs()
		updateContent()
	end
end

-- Keybind: F9 or INSERT
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.F9 or input.KeyCode == Enum.KeyCode.Insert then
		togglePanel()
	end
end)

-- Close button
closeButton.MouseButton1Click:Connect(togglePanel)

print("[AdminPanel] ✅ Client UI loaded")
print("[AdminPanel] Press F9 or INSERT to open")
print("[AdminPanel] GROUP rank 240+ required for access")
