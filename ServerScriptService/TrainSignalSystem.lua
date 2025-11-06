-- Train Signal System (no chat commands; UI/Remotes only)
-- Type checking: nonstrict for flexibility with _G globals

-- Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Colors
local GREEN  = Color3.fromRGB(0,255,0)
local YELLOW = Color3.fromRGB(255,255,0)
local RED    = Color3.fromRGB(255,0,0)
local BLACK  = Color3.fromRGB(0,0,0)
local WHITE  = Color3.fromRGB(255,255,255)

-- =================== Semaphore class ===================
local Semaphore = {} ; Semaphore.__index = Semaphore

function Semaphore.new(name: string, l1: BasePart?, l2: BasePart?, l3: BasePart?, l4: BasePart?, l5: BasePart?, ls1: BasePart?, ls2: BasePart?, ls3: BasePart?)
	local self = setmetatable({}, Semaphore)
	self.Name, self.Light1, self.Light2, self.Light3, self.Light4, self.Light5 = name, l1, l2, l3, l4, l5
	self.LightStrip1, self.LightStrip2, self.LightStrip3 = ls1, ls2, ls3
	self.CurrentState = "STOP"
	self._blinkTasks = {} :: { {light: BasePart, flag: {active: boolean}, onColor: Color3, offColor: Color3} }
	return self
end

local function SetLightColor(light: BasePart?, color: Color3, _semName: string?, _idx: number?)
	if not light or not light:IsA("BasePart") then return false end
	if not light.Anchored then light.Anchored = true end
	light.Color = color
	if color == BLACK then
		light.Material = Enum.Material.Plastic
		light.Transparency = 0.5
	else
		light.Material = Enum.Material.Neon
		light.Transparency = 0
	end
	return true
end

function Semaphore:_stopBlink(light: BasePart?)
	if not light then return end
	for i = #self._blinkTasks, 1, -1 do
		local e = self._blinkTasks[i]
		if e.light == light then
			e.flag.active = false
			table.remove(self._blinkTasks, i)
		end
	end
end

function Semaphore:_stopAllBlinks()
	for _, e in ipairs(self._blinkTasks) do e.flag.active = false end
	self._blinkTasks = {}
end

-- blink helper with chosen color
function Semaphore:_startBlinkColor(light: BasePart?, onColor: Color3, period: number?, offColor: Color3?)
	if not light then return end
	self:_stopBlink(light)
	local flag = {active = true}
	table.insert(self._blinkTasks, {light = light, flag = flag, onColor = onColor, offColor = offColor or BLACK})
	task.spawn(function()
		local p = period or 0.6
		local on = false
		while flag.active do
			on = not on
			if on then SetLightColor(light, onColor, self.Name) else SetLightColor(light, offColor or BLACK, self.Name) end
			task.wait(p)
		end
		SetLightColor(light, offColor or BLACK, self.Name)
	end)
end

-- Strip helper - 3 pásky (LightStrip1, 2, 3), všetky svietia rovnakou farbou (zelená/žltá/vypnutá)
function Semaphore:_setStrip(color: Color3)
	-- Nastav všetky 3 pásky na rovnakú farbu
	if self.LightStrip1 then SetLightColor(self.LightStrip1, color, self.Name) end
	if self.LightStrip2 then SetLightColor(self.LightStrip2, color, self.Name) end
	if self.LightStrip3 then SetLightColor(self.LightStrip3, color, self.Name) end
end

-- Legacy aliases (backward compatibility)
function Semaphore:_stripsOnGreen()
	self:_setStrip(GREEN)
end
function Semaphore:_stripsOff()
	self:_setStrip(BLACK)
end

function Semaphore:TurnOffAllLights()
	self:_stopAllBlinks()
	SetLightColor(self.Light1, BLACK, self.Name, 1)
	SetLightColor(self.Light2, BLACK, self.Name, 2)
	SetLightColor(self.Light3, BLACK, self.Name, 3)
	SetLightColor(self.Light4, BLACK, self.Name, 4)
	SetLightColor(self.Light5, BLACK, self.Name, 5)
	self:_setStrip(BLACK)
end

--[[
	╔══════════════════════════════════════════════════════════════════╗
	║        POLISH RAILWAY SIGNAL SYSTEM (PKP PLK)                    ║
	║  Based on: https://wiki.simrail.eu/en/Tips_and_Tricks/...       ║
	╚══════════════════════════════════════════════════════════════════╝
	
	LIGHT MAPPING:
	├─ Light1 = GREEN (Vmax)
	├─ Light2 = YELLOW (100 km/h - upper position)
	├─ Light3 = RED (Stop)
	├─ Light4 = YELLOW (40/60 km/h - lower position)
	├─ Light5 = WHITE (shunting)
	└─ LightStrip1, LightStrip2, LightStrip3 = 3 pásky pod signálom (všetky rovnaká farba):
	              • GREEN = Vmax/100 km/h signály (S2, S6, S7, S8)
	              • YELLOW = 40/60 km/h signály (S9, S11-S13a)
	              • OFF = STOP alebo bez pásku (S1, S3-S5, S10-S10a)
	
	SIGNAL TABLE (18 main signals):
	┌─────┬───────┬──────────┬────────────────────────────────┐
	│ ID  │ Speed │ Next     │ Lights & Strip                 │
	├─────┼───────┼──────────┼────────────────────────────────┤
	│ S1  │ 0     │ -        │ L3 RED, strip OFF              │
	│ S2  │ Vmax  │ Vmax     │ L1 GREEN, strip OFF            │
	│ S3  │ Vmax  │ 100      │ L1 GREEN blink, strip OFF      │
	│ S4  │ Vmax  │ 40/60    │ L2 YELLOW blink, strip OFF     │
	│ S5  │ Vmax  │ Stop     │ L1 G + L2 Y + L4 Y, strip OFF  │
	│ S6  │ 100   │ Vmax     │ L4 YELLOW, strip GREEN         │
	│ S7  │ 100   │ 100      │ L1 G blink + L4 Y, strip GREEN │
	│ S8  │ 100   │ 40/60    │ L2 Y blink + L4 Y, strip GREEN │
	│ S9  │ 100   │ Stop     │ L2 Y + L4 Y, strip YELLOW      │
	│ S10 │ 40    │ Vmax     │ L1 G + L2 Y, strip OFF         │
	│ S10a│ 60    │ Vmax     │ L1 G + L4 Y, strip OFF         │
	│ S11 │ 40    │ 100      │ L2 Y blink, strip YELLOW       │
	│ S11a│ 60    │ 100      │ L4 Y blink, strip YELLOW       │
	│ S12 │ 40    │ 40/60    │ L1 G blink + L2 Y, strip YELLOW│
	│ S12a│ 60    │ 40/60    │ L1 G blink + L4 Y, strip YELLOW│
	│ S13 │ 40    │ Stop     │ L2 YELLOW, strip YELLOW        │
	│ S13a│ 60    │ Stop     │ L4 YELLOW, strip YELLOW        │
	│ Sz  │ 40/20 │ Shunt    │ L3 RED + L5 WHITE blink, OFF   │
	└─────┴───────┴──────────┴────────────────────────────────┘
]]

-- ===== MAIN SIGNALS - PAGE 1 =====

-- S1: STOP (Speed: 0, Next: -) - RED, strip OFF
function Semaphore:SetS1()
	self:TurnOffAllLights()
	SetLightColor(self.Light3, RED, self.Name, 3)
	self.CurrentState = "S1"
end
function Semaphore:SetStop() self:SetS1() end

-- S2: VMAX (Speed: Vmax, Next: Vmax) - GREEN, strip OFF
function Semaphore:SetS2()
	self:TurnOffAllLights()
	SetLightColor(self.Light1, GREEN, self.Name, 1)
	self.CurrentState = "S2"
end
function Semaphore:SetVmax() self:SetS2() end

-- S3: Vmax→100 (Speed: Vmax, Next: 100) - GREEN BLINKING, strip OFF
function Semaphore:SetS3()
	self:TurnOffAllLights()
	self:_startBlinkColor(self.Light1, GREEN, 0.6)
	self.CurrentState = "S3"
end

-- S4: Vmax→40/60 (Speed: Vmax, Next: 40/60) - YELLOW BLINKING, strip OFF
function Semaphore:SetS4()
	self:TurnOffAllLights()
	self:_startBlinkColor(self.Light2, YELLOW, 0.6)
	self.CurrentState = "S4"
end

-- S5: Vmax→Stop (Speed: Vmax, Next: Stop) - GREEN + 2x YELLOW, strip OFF
function Semaphore:SetS5()
	self:TurnOffAllLights()
	SetLightColor(self.Light1, GREEN, self.Name, 1)
	SetLightColor(self.Light2, YELLOW, self.Name, 2)
	SetLightColor(self.Light4, YELLOW, self.Name, 4)
	self.CurrentState = "S5"
end

-- S6: 100→Vmax (Speed: 100, Next: Vmax) - YELLOW (L4), strip GREEN
function Semaphore:SetS6()
	self:TurnOffAllLights()
	SetLightColor(self.Light4, YELLOW, self.Name, 4)
	self:_setStrip(GREEN)  -- Pások zelený = ideme na Vmax
	self.CurrentState = "S6"
end

-- S7: 100→100 (Speed: 100, Next: 100) - GREEN BLINK + YELLOW, strip GREEN
function Semaphore:SetS7()
	self:TurnOffAllLights()
	self:_startBlinkColor(self.Light1, GREEN, 0.6)
	SetLightColor(self.Light4, YELLOW, self.Name, 4)
	self:_setStrip(GREEN)  -- Pások zelený = 100 km/h
	self.CurrentState = "S7"
end

-- S8: 100→40/60 (Speed: 100, Next: 40/60) - YELLOW BLINK + YELLOW, strip GREEN
function Semaphore:SetS8()
	self:TurnOffAllLights()
	self:_startBlinkColor(self.Light2, YELLOW, 0.6)
	SetLightColor(self.Light4, YELLOW, self.Name, 4)
	self:_setStrip(GREEN)  -- Pások zelený = 100 km/h
	self.CurrentState = "S8"
end

-- S9: 100→Stop (Speed: 100, Next: Stop) - 2x YELLOW, strip YELLOW
function Semaphore:SetS9()
	self:TurnOffAllLights()
	SetLightColor(self.Light2, YELLOW, self.Name, 2)
	SetLightColor(self.Light4, YELLOW, self.Name, 4)
	self:_setStrip(YELLOW)  -- Pások žltý = spomaľuj na stop
	self.CurrentState = "S9"
end

-- ===== MAIN SIGNALS - PAGE 2 =====

-- S10: 40→Vmax (Speed: 40, Next: Vmax) - GREEN + YELLOW, strip OFF
function Semaphore:SetS10()
	self:TurnOffAllLights()
	SetLightColor(self.Light1, GREEN, self.Name, 1)
	SetLightColor(self.Light2, YELLOW, self.Name, 2)
	self.CurrentState = "S10"
end

-- S10a: 60→Vmax (Speed: 60, Next: Vmax) - GREEN + YELLOW (L4), strip OFF
function Semaphore:SetS10a()
	self:TurnOffAllLights()
	SetLightColor(self.Light1, GREEN, self.Name, 1)
	SetLightColor(self.Light4, YELLOW, self.Name, 4)
	self.CurrentState = "S10a"
end

-- S11: 40→100 (Speed: 40, Next: 100) - YELLOW BLINKING, strip YELLOW
function Semaphore:SetS11()
	self:TurnOffAllLights()
	self:_startBlinkColor(self.Light2, YELLOW, 0.6)
	self:_setStrip(YELLOW)  -- Pások žltý = 40 km/h
	self.CurrentState = "S11"
end

-- S11a: 60→100 (Speed: 60, Next: 100) - YELLOW BLINK (L4), strip YELLOW
function Semaphore:SetS11a()
	self:TurnOffAllLights()
	self:_startBlinkColor(self.Light4, YELLOW, 0.6)
	self:_setStrip(YELLOW)  -- Pások žltý = 60 km/h
	self.CurrentState = "S11a"
end

-- S12: 40→40/60 (Speed: 40, Next: 40/60) - GREEN BLINK + YELLOW, strip YELLOW
function Semaphore:SetS12()
	self:TurnOffAllLights()
	self:_startBlinkColor(self.Light1, GREEN, 0.6)
	SetLightColor(self.Light2, YELLOW, self.Name, 2)
	self:_setStrip(YELLOW)  -- Pások žltý = 40 km/h
	self.CurrentState = "S12"
end

-- S12a: 60→40/60 (Speed: 60, Next: 40/60) - GREEN BLINK + YELLOW (L4), strip YELLOW
function Semaphore:SetS12a()
	self:TurnOffAllLights()
	self:_startBlinkColor(self.Light1, GREEN, 0.6)
	SetLightColor(self.Light4, YELLOW, self.Name, 4)
	self:_setStrip(YELLOW)  -- Pások žltý = 60 km/h
	self.CurrentState = "S12a"
end

-- S13: 40→Stop (Speed: 40, Next: Stop) - YELLOW, strip YELLOW
function Semaphore:SetS13()
	self:TurnOffAllLights()
	SetLightColor(self.Light2, YELLOW, self.Name, 2)
	self:_setStrip(YELLOW)  -- Pások žltý = 40 km/h, priprav sa na stop
	self.CurrentState = "S13"
end

-- S13a: 60→Stop (Speed: 60, Next: Stop) - YELLOW (L4), strip YELLOW
function Semaphore:SetS13a()
	self:TurnOffAllLights()
	SetLightColor(self.Light4, YELLOW, self.Name, 4)
	self:_setStrip(YELLOW)  -- Pások žltý = 60 km/h, priprav sa na stop
	self.CurrentState = "S13a"
end

-- ===== SHUNTING SIGNAL =====

-- Sz: SHUNTING (Speed: 40/20) - RED + WHITE BLINKING, strip OFF
function Semaphore:SetSz()
	self:TurnOffAllLights()
	SetLightColor(self.Light3, RED, self.Name, 3)
	self:_startBlinkColor(self.Light5, WHITE, 0.6)
	self.CurrentState = "Sz"
end
function Semaphore:SetSubstitute() self:SetSz() end

-- ===== LEGACY COMPATIBILITY =====

function Semaphore:SetYellow()
	self:TurnOffAllLights()
	SetLightColor(self.Light2, YELLOW, self.Name, 2)
	self.CurrentState = "YELLOW"
end

function Semaphore:SetDoubleYellow()
	self:TurnOffAllLights()
	SetLightColor(self.Light2, YELLOW, self.Name, 2)
	SetLightColor(self.Light4, YELLOW, self.Name, 4)
	self:_setStrip(GREEN)
	self.CurrentState = "DOUBLE YELLOW"
end

function Semaphore:SetGreenYellow()
	self:TurnOffAllLights()
	SetLightColor(self.Light1, GREEN, self.Name, 1)
	SetLightColor(self.Light4, YELLOW, self.Name, 4)
	self:_setStrip(GREEN)
	self.CurrentState = "GREEN+YELLOW"
end

-- =================== Registry / commands ===================
local semaphores: {[string]: any} = {}

local commandMap: {[string]: {method: string}} = {
	-- Polish PKP PLK signals (S1-S13a)
	s1             = {method="SetS1"},
	s2             = {method="SetS2"},
	s3             = {method="SetS3"},
	s4             = {method="SetS4"},
	s5             = {method="SetS5"},
	s6             = {method="SetS6"},
	s7             = {method="SetS7"},
	s8             = {method="SetS8"},
	s9             = {method="SetS9"},
	s10            = {method="SetS10"},
	s10a           = {method="SetS10a"},
	s11            = {method="SetS11"},
	s11a           = {method="SetS11a"},
	s12            = {method="SetS12"},
	s12a           = {method="SetS12a"},
	s13            = {method="SetS13"},
	s13a           = {method="SetS13a"},
	
	-- Shunting signal
	sz             = {method="SetSz"},
	
	-- Legacy aliases (backward compatibility)
	stop           = {method="SetStop"},
	vmax           = {method="SetVmax"},
	yellow         = {method="SetYellow"},
	doubleyellow   = {method="SetDoubleYellow"},
	greenyellow    = {method="SetGreenYellow"},
	subs           = {method="SetSubstitute"},
}

local aliasMap: {[string]: string} = {}
for cmd in pairs(commandMap) do aliasMap[cmd] = cmd end

local function InitializeSemaphores()
	local folder = workspace:FindFirstChild("Semaphores")
	if not folder then warn("[Train Signal] Semaphores folder missing"); return end

	for _, m in ipairs(folder:GetChildren()) do
		if m:IsA("Model") or m:IsA("Folder") then
			local l1 = m:FindFirstChild("Light1") :: BasePart?
			local l2 = m:FindFirstChild("Light2") :: BasePart?
			local l3 = m:FindFirstChild("Light3") :: BasePart?
			local l4 = m:FindFirstChild("Light4") :: BasePart?
			local l5 = m:FindFirstChild("Light5") :: BasePart?
			-- Hľadaj všetky 3 light stripy
			local ls1 = m:FindFirstChild("LightStrip1") :: BasePart?
			local ls2 = m:FindFirstChild("LightStrip2") :: BasePart?
			local ls3 = m:FindFirstChild("LightStrip3") :: BasePart?

			if l1 and l2 and l3 and l4 and l5 then
				-- ensure strips anchored if exist
				if ls1 and not ls1.Anchored then ls1.Anchored = true end
				if ls2 and not ls2.Anchored then ls2.Anchored = true end
				if ls3 and not ls3.Anchored then ls3.Anchored = true end
				
				semaphores[m.Name] = Semaphore.new(m.Name, l1, l2, l3, l4, l5, ls1, ls2, ls3)
				if not semaphores["default"] then semaphores["default"] = semaphores[m.Name] end
				semaphores[m.Name]:SetS1()  -- Default to S1 (STOP)
				
				local stripCount = (ls1 and 1 or 0) + (ls2 and 1 or 0) + (ls3 and 1 or 0)
				print("[Train Signal] ✓ " .. m.Name .. " initialized (strips: " .. stripCount .. "/3)")
			end
		end
	end
end

local function ProcessCommand(command: string, semName: string?, _player: Player?)
	command = string.lower(command or "")
	local real = aliasMap[command]
	if not real then return false, "Unknown command: "..tostring(command) end

	local sem = semaphores[semName or "Semaphore1"] or semaphores["default"]
	if not sem then return false, "No semaphore available" end

	local methodName = commandMap[real].method
	local method = sem[methodName]
	if not method then return false, "Method missing: "..methodName end

	local ok, err = pcall(method, sem)
	if not ok then return false, tostring(err) end
	return true, real
end

local function InitializeSystem()
	InitializeSemaphores()
end
InitializeSystem()

_G.TrainSignalSystem = {
	ProcessCommand = ProcessCommand,
	GetSemaphore = function(name: string) return semaphores[name] end,
	GetAllSemaphores = function() local r = {}; for k,v in pairs(semaphores) do r[k]=v end; return r end,
	GetSemaphoreList = function()
		local seen: {[string]: boolean} = {}
		local list: {string} = {}
		for _, sem in pairs(semaphores) do
			if sem and not seen[sem.Name] then
				seen[sem.Name] = true
				table.insert(list, sem.Name)
			end
		end
		table.sort(list)
		return list
	end,
}

-- ModuleScript must return a value
return _G.TrainSignalSystem