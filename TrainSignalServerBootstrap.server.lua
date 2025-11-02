-- Server bootstrap that auto-loads ALL TrainSignal* ModuleScripts
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage   = game:GetService("ReplicatedStorage")

local function callLifecycle(mod)
	-- Call known lifecycle methods if they exist (non-fatal)
	if type(mod) == "table" then
		if type(mod.Init) == "function" then pcall(mod.Init) end
		if type(mod.Initialize) == "function" then pcall(mod.Initialize) end
		if type(mod.Start) == "function" then pcall(mod.Start) end
	end
end

local function safeRequire(moduleScript)
	local ok, mod = pcall(require, moduleScript)
	if not ok then
		warn(("[Bootstrap][SERVER] require failed for %s: %s"):format(moduleScript:GetFullName(), tostring(mod)))
		return nil
	end
	callLifecycle(mod)
	return mod
end

-- 1) Load TrainSignalSystem FIRST (if present)
local systemMod = ServerScriptService:FindFirstChild("TrainSignalSystem")
if not systemMod then
	-- fallback – in case someone dal System do ReplicatedStorage (neodporúčané)
	systemMod = ReplicatedStorage:FindFirstChild("TrainSignalSystem")
end
if systemMod and systemMod:IsA("ModuleScript") then
	safeRequire(systemMod)
end

-- 2) Load ALL other TrainSignal* modules in SSS (except TrainSignalSystem)
for _, inst in ipairs(ServerScriptService:GetChildren()) do
	if inst:IsA("ModuleScript") and inst.Name:match("^TrainSignal") and inst.Name ~= "TrainSignalSystem" then
		safeRequire(inst)
	end
end

print("[Bootstrap][SERVER] All TrainSignal server modules loaded.")
