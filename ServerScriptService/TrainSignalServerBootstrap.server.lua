-- Server bootstrap with proper dependency ordering
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage   = game:GetService("ReplicatedStorage")

print("[Bootstrap][SERVER] Starting Train Signal System initialization...")

local function callLifecycle(mod)
	-- Call known lifecycle methods if they exist (non-fatal)
	if type(mod) == "table" then
		if type(mod.Init) == "function" then pcall(mod.Init) end
		if type(mod.Initialize) == "function" then pcall(mod.Initialize) end
		if type(mod.Start) == "function" then pcall(mod.Start) end
	end
end

local function safeRequire(moduleScript, moduleName)
	local name = moduleName or (moduleScript and moduleScript.Name) or "Unknown"
	local ok, mod = pcall(require, moduleScript)
	if not ok then
		warn(string.format("[Bootstrap][SERVER] ✗ Failed to load %s: %s", name, tostring(mod)))
		return nil
	end
	callLifecycle(mod)
	print(string.format("[Bootstrap][SERVER] ✓ Loaded %s", name))
	return mod
end

-- PHASE 1: Core Configuration & Infrastructure (Critical - Load First)
print("[Bootstrap][SERVER] Phase 1: Loading core infrastructure...")

local Config = safeRequire(ServerScriptService:WaitForChild("SignalSystemConfig", 5), "SignalSystemConfig")
if not Config then
	warn("[Bootstrap][SERVER] CRITICAL: SignalSystemConfig not found!")
end

local Remotes = safeRequire(ServerScriptService:WaitForChild("TrainSignalRemotes", 5), "TrainSignalRemotes")
if not Remotes then
	warn("[Bootstrap][SERVER] CRITICAL: TrainSignalRemotes not found!")
end

-- PHASE 2: Core Signal System (Required before other modules)
print("[Bootstrap][SERVER] Phase 2: Loading signal system core...")

local TrainSignalSystem = safeRequire(ServerScriptService:WaitForChild("TrainSignalSystem", 5), "TrainSignalSystem")
if TrainSignalSystem then
	_G.TrainSignalSystem = TrainSignalSystem  -- Set global for RemoteHandler
else
	warn("[Bootstrap][SERVER] CRITICAL: TrainSignalSystem not found!")
end

-- PHASE 3: Data Management & Player Systems (Required for other modules)
print("[Bootstrap][SERVER] Phase 3: Loading data management...")

-- TrainSignalRanks is the single source of truth for player data
local PlayerDataModules = {
	"TrainSignalRanks"
}

for _, moduleName in ipairs(PlayerDataModules) do
	local mod = ServerScriptService:FindFirstChild(moduleName)
	if mod and mod:IsA("ModuleScript") then
		safeRequire(mod, moduleName)
	end
end

-- PHASE 4: Core Functionality Modules
print("[Bootstrap][SERVER] Phase 4: Loading core functionality...")

local CoreModules = {
	"ErrorHandler",
	"TrainSignalFaults",
	"TrainSignalMaintenance",
	"TrainTracking"
}

for _, moduleName in ipairs(CoreModules) do
	local mod = ServerScriptService:FindFirstChild(moduleName)
	if mod and mod:IsA("ModuleScript") then
		safeRequire(mod, moduleName)
	end
end

-- PHASE 5: Player Features (Stats, Achievements, Rewards, etc.)
print("[Bootstrap][SERVER] Phase 5: Loading player features...")

local FeatureModules = {
	"TrainSignalStats",
	"TrainSignalAchievements",
	"TrainSignalRewards",
	"TrainSignalLeaderboard",
	"TrainSignalTraining",
	"TrainSignalRoutes"
	-- Note: Chat tags handled by Chattag.server.lua
}

for _, moduleName in ipairs(FeatureModules) do
	local mod = ServerScriptService:FindFirstChild(moduleName)
	if mod and mod:IsA("ModuleScript") then
		safeRequire(mod, moduleName)
	end
end

-- PHASE 6: Integration & Server Admin
print("[Bootstrap][SERVER] Phase 6: Loading integration modules...")

local IntegrationModules = {
	"SignalSystemIntegration",
	"TrainSignalDispatchServer",
	"AdminPanelServer"  -- Comprehensive admin panel (group rank 240+)
}

local SignalSystemIntegration = nil

for _, moduleName in ipairs(IntegrationModules) do
	local mod = ServerScriptService:FindFirstChild(moduleName)
	if mod and mod:IsA("ModuleScript") then
		local result = safeRequire(mod, moduleName)
		if moduleName == "SignalSystemIntegration" and result then
			SignalSystemIntegration = result
		end
	end
end

-- Initialize SignalSystemIntegration AFTER all modules are loaded
if SignalSystemIntegration and type(SignalSystemIntegration.Initialize) == "function" then
	pcall(function()
		SignalSystemIntegration.Initialize()
		print("[Bootstrap][SERVER] ✓ SignalSystemIntegration initialized")
	end)
end

-- PHASE 7: Any remaining TrainSignal* modules not explicitly loaded
print("[Bootstrap][SERVER] Phase 7: Loading remaining modules...")

local loadedModules = {
	SignalSystemConfig = true,
	TrainSignalRemotes = true,
	TrainSignalSystem = true,
	TrainSignalRanks = true,
	ErrorHandler = true,
	TrainSignalFaults = true,
	TrainSignalMaintenance = true,
	TrainTracking = true,
	TrainSignalStats = true,
	TrainSignalAchievements = true,
	TrainSignalRewards = true,
	TrainSignalLeaderboard = true,
	TrainSignalTraining = true,
	TrainSignalRoutes = true,
	SignalSystemIntegration = true,
	TrainSignalDispatchServer = true,
	AdminPanelServer = true,
	TrainSignalServerBootstrap = true,  -- Don't load self
	Chattag = true,  -- Chat tag system (loads separately)
	TrainSignalRemoteHandler = true  -- Remote handler (loads as Script, not Module)
}

for _, inst in ipairs(ServerScriptService:GetChildren()) do
	if inst:IsA("ModuleScript") and not loadedModules[inst.Name] then
		if inst.Name:match("^TrainSignal") or inst.Name:match("^Signal") then
			safeRequire(inst, inst.Name)
		end
	end
end

print("[Bootstrap][SERVER] ✓ All modules loaded successfully!")
print("[Bootstrap][SERVER] Train Signal System ready.")
