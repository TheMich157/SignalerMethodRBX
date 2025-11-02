-- Client bootstrap that auto-loads ALL TrainSignal* client modules from ReplicatedStorage
local RunService       = game:GetService("RunService")
if RunService:IsServer() then return end

local Players          = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function callLifecycle(mod)
	-- Try common lifecycle entry points on client-side UI modules
	if type(mod) == "table" then
		if type(mod.Init) == "function" then pcall(mod.Init) end
		if type(mod.Initialize) == "function" then pcall(mod.Initialize) end
		if type(mod.Start) == "function" then pcall(mod.Start) end
		if type(mod.InitializeUI) == "function" then pcall(mod.InitializeUI) end
	end
end

local function safeRequire(moduleScript)
	local ok, mod = pcall(require, moduleScript)
	if not ok then
		warn(("[Bootstrap][CLIENT] require failed for %s: %s"):format(moduleScript:GetFullName(), tostring(mod)))
		return nil
	end
	callLifecycle(mod)
	return mod
end

-- OPTIONAL: ensure PlayerGui exists before any UI tries to parent into it
local player = Players.LocalPlayer
player:WaitForChild("PlayerGui")

-- Load ALL TrainSignal* modules from ReplicatedStorage
for _, inst in ipairs(ReplicatedStorage:GetChildren()) do
	if inst:IsA("ModuleScript") and inst.Name:match("^TrainSignal") then
		safeRequire(inst)
	end
end

print("[Bootstrap][CLIENT] All TrainSignal client modules loaded.")
