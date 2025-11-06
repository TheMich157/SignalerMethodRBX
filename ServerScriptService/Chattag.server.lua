--!strict
-- ServerScriptService/Chattag.server.lua
-- Integrated with TrainSignalRanks for signal system ranks

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

-- Load TrainSignalRanks for signal system integration
local TrainSignalRanks = nil
task.delay(1, function()
	local ok, module = pcall(function()
		return require(ServerScriptService:WaitForChild("TrainSignalRanks", 5))
	end)
	if ok then
		TrainSignalRanks = module
		print("[Chattag] ✓ TrainSignalRanks integrated")
	else
		warn("[Chattag] TrainSignalRanks not found - signal ranks won't show")
	end
end)

-- RemoteEvent na spracovanie /tag z klienta
local TAG_EVENT: RemoteEvent = (function()
	local e = ReplicatedStorage:FindFirstChild("TagCommand")
	if not e then
		e = Instance.new("RemoteEvent")
		e.Name = "TagCommand"
		e.Parent = ReplicatedStorage
	end
	return e :: RemoteEvent
end)()

-------------------------------------------------
-- TYPES
-------------------------------------------------
type Tag = { tag: string, color: string }
type Rule = { tag: string, color: string, minRank: number?, roleName: string?, userId: number? }

-------------------------------------------------
-- CONFIG
-------------------------------------------------
local GROUP_ID = 35690715
local GROUP_STAFF_MIN_RANK = 252
local OWNER_USER_ID = 2477405921
local TESTER_ID = 2869608226

local SINGLE_GROUP_TAG = true
local OWNER_CROWN_CONSUMES_SLOT = false

-- Highest → lowest. Crown first. (SR-ADMIN above ADMIN)
local GROUP_TAG_RULES: {Rule} = {
	{ userId = OWNER_USER_ID, tag = "👑",       color = "#FFD700" },
	{ minRank = 255,          tag = "SR-ADMIN", color = "#FFA500" },
	{ minRank = 250,          tag = "ADMIN",    color = "#FFD700" },
	{ minRank = 150,          tag = "MOD",      color = "#FFDD55" },
	{ minRank = 100,          tag = "SUPPORT",  color = "#89CFF0" },
	{ userId = TESTER_ID,   tag = "TESTER",     color = "#FF00F7" },
	{ userID = TESTER_ID,    tag = "VIP",    color = "#FF0000" },
}

local TEAM_TAGS: {[string]: Tag} = {
	["Driver"]      = { tag = "D",    color = "#7DB7FF" },
	["Staff"]       = { tag = "S",    color = "#C7A1FF" },
	["Control"]     = { tag = "CTRL", color = "#9FE870" },
	["Maintenance"] = { tag = "MNT",  color = "#FFB86C" },
	["Conductor"]   = { tag = "COND", color = "#FF7C7C" },
}

-- Signal System Rank Tags (from TrainSignalRanks)
local SIGNAL_RANK_TAGS: {[string]: Tag} = {
	["TRAINEE"]         = { tag = "TRAINEE",     color = "#969696" },  -- Gray
	["OPERATOR"]        = { tag = "OPERATOR",    color = "#3296FF" },  -- Blue
	["SENIOR_OPERATOR"] = { tag = "SENIOR OP",   color = "#32C832" },  -- Green
	["INSTRUCTOR"]      = { tag = "INSTRUCTOR",  color = "#FFC832" },  -- Yellow
	["ADMIN"]           = { tag = "SIG-ADMIN",   color = "#FF6464" },  -- Red (renamed to avoid conflict)
}

local function EXTRA_TAGS_PROVIDER(player: Player): {Tag}
	local extraTags: {Tag} = {}
	
	-- Add signal system rank if TrainSignalRanks is loaded
	if TrainSignalRanks then
		local rank = TrainSignalRanks.GetRank(player)
		if rank then
			-- Convert rank name to tag key (e.g., "Senior Operator" → "SENIOR_OPERATOR")
			local rankKey = string.upper(rank.name):gsub(" ", "_")
			local signalTag = SIGNAL_RANK_TAGS[rankKey]
			if signalTag then
				table.insert(extraTags, signalTag)
			end
		end
	end
	
	return extraTags
end

-- Order of tags (highest priority first)
-- Group tags, then signal system ranks, then team tags
local OUTPUT_ORDER = { 
	"👑",          -- Owner crown
	"SR-ADMIN",    -- Group: Senior Admin
	"ADMIN",       -- Group: Admin
	"MOD",         -- Group: Moderator
	"SUPPORT",     -- Group: Support
	"SIG-ADMIN",   -- Signal System: Admin (5001+ XP)
	"INSTRUCTOR",  -- Signal System: Instructor (1501-5000 XP)
	"SENIOR OP",   -- Signal System: Senior Operator (501-1500 XP)
	"OPERATOR",    -- Signal System: Operator (101-500 XP)
	"TRAINEE",     -- Signal System: Trainee (0-100 XP)
	"CTRL",        -- Team: Control
	"S",           -- Team: Staff
	"D",           -- Team: Driver
	"MNT",         -- Team: Maintenance
	"COND",        -- Team: Conductor
	"VIP",         -- Special: VIP
	"TESTER"       -- Special: Tester
}
local MAX_TAGS = 3 -- group + signal rank + team (crown won't eat a slot)

-- Attributes replicated to client
local ATTR_TAG_HIDDEN = "TagHidden"               -- boolean
local ATTR_OVERHEAD_RICH = "OverheadPrefixRich"   -- string
local ATTR_CHAT_PREFIX = "ChatPrefixRich"         -- string
-- Farbiace atribúty (replikované na klientov)
local ATTR_RANK_COLOR_PRESET = "RankColorPreset"   -- string (napr. "red" | "blue" | "rainbow"…)
local ATTR_NAME_COLOR_PRESET = "NameColorPreset"   -- string
local ATTR_RAINBOW_RANK      = "RainbowRank"       -- boolean
local ATTR_RAINBOW_NAME      = "RainbowName"       -- boolean

-- RemoteEvent na farbiace príkazy
local COLOR_EVENT: RemoteEvent = (function()
	local e = ReplicatedStorage:FindFirstChild("ColourCommand")
	if not e then
		e = Instance.new("RemoteEvent")
		e.Name = "ColourCommand"
		e.Parent = ReplicatedStorage
	end
	return e :: RemoteEvent
end)()


-------------------------------------------------
-- UTIL
-------------------------------------------------
local ORDER_INDEX: { [string]: number } = (function()
	local m: { [string]: number } = {}
	for i, t in ipairs(OUTPUT_ORDER) do m[t] = i end
	return m
end)()

local function isStaff(player: Player): boolean
	local ok, rank = pcall(function() return player:GetRankInGroup(GROUP_ID) end)
	return ok and (rank :: number) >= GROUP_STAFF_MIN_RANK
end

local function addUnique(list: {Tag}, seen: {[string]: boolean}, tag: string, color: string)
	if tag ~= "" and not seen[tag] then
		local item: Tag = { tag = tag :: string, color = color :: string }
		table.insert(list, item)
		seen[tag] = true
	end
end

-- povolené presety
local COLOR_PRESETS: {[string]: string} = {
	red    = "#FF5555",
	blue   = "#55AAFF",
	green  = "#55DD88",
	gold   = "#FFD700",
	purple = "#C77DFF",
	pink   = "#FF79C6",
	cyan   = "#7DE2FF",
	white  = "#FFFFFF",
}

-- HSV→HEX rainbow (0..1 -> 0..360°)
local function hsvToHex(h: number, s: number, v: number): string
	local i = math.floor(h * 6)
	local f = h * 6 - i
	local p = v * (1 - s)
	local q = v * (1 - f * s)
	local t = v * (1 - (1 - f) * s)

	-- ✅ initialize as numbers so Luau doesn't cry
	local r: number = 0
	local g: number = 0
	local b: number = 0

	if i % 6 == 0 then r, g, b = v, t, p
	elseif i % 6 == 1 then r, g, b = q, v, p
	elseif i % 6 == 2 then r, g, b = p, v, t
	elseif i % 6 == 3 then r, g, b = p, q, v
	elseif i % 6 == 4 then r, g, b = t, p, v
	else r, g, b = v, p, q end

	local function to255(x: number)
		return math.clamp(math.floor(x * 255 + 0.5), 0, 255)
	end

	return string.format("#%02X%02X%02X", to255(r), to255(g), to255(b))
end


local function resolvePresetHex(preset: string?, t: number, allowRainbow: boolean): string?
	if not preset or preset == "" then return nil end
	preset = string.lower(preset)
	if preset == "rainbow" and allowRainbow then
		-- 6s cyklus
		local h = (t % 6) / 6
		return hsvToHex(h, 1, 1)
	end
	return COLOR_PRESETS[preset]
end

-- rank hráča (kvôli právam)
local function getGroupRank(p: Player): number
	local ok, r = pcall(function() return p:GetRankInGroup(GROUP_ID) end)
	return ok and (r :: number) or 0
end
-------------------------------------------------
-- TAG COMPUTATION

-- Returns crown-tags and (optionally single) group tag(s)
local function getGroupTags(player: Player): ({Tag}, {Tag})
	local crowns: {Tag} = {}
	local others: {Tag} = {}
	local seenC: {[string]: boolean} = {}
	local seenO: {[string]: boolean} = {}

	local okR, rankV = pcall(function() return player:GetRankInGroup(GROUP_ID) end)
	local rank = okR and (rankV :: number) or 0
	local okN, roleV = pcall(function() return player:GetRoleInGroup(GROUP_ID) end)
	local roleName = okN and (roleV :: string) or ""

	for _, rule in ipairs(GROUP_TAG_RULES) do
		if rule.userId ~= nil and player.UserId == rule.userId then
			addUnique(crowns, seenC, rule.tag, rule.color)
		else
			local match = false
			if rule.minRank ~= nil and rank >= rule.minRank then match = true end
			if rule.roleName ~= nil and roleName == rule.roleName then match = true end
			if match then
				addUnique(others, seenO, rule.tag, rule.color)
				if SINGLE_GROUP_TAG then break end
			end
		end
	end
	return crowns, others
end

local function getTeamTags(player: Player): {Tag}
	local out: {Tag} = {}
	local seen: {[string]: boolean} = {}
	local team = player.Team
	if team ~= nil then
		local def = TEAM_TAGS[team.Name]
		if def ~= nil then
			addUnique(out, seen, def.tag, def.color)
		end
	end
	return out
end

local function sortTags(tags: {Tag})
	table.sort(tags, function(a: Tag, b: Tag)
		local ia = ORDER_INDEX[a.tag] or 999
		local ib = ORDER_INDEX[b.tag] or 999
		if ia ~= ib then return ia < ib end
		return a.tag < b.tag
	end)
end


local function computeTags(player: Player): {Tag}
	local crowns, groups = getGroupTags(player)
	local teams = getTeamTags(player)
	local extras = EXTRA_TAGS_PROVIDER(player)

	local tags: {Tag} = {}
	for _, t in ipairs(crowns) do table.insert(tags, t) end
	for _, t in ipairs(groups) do table.insert(tags, t) end
	for _, t in ipairs(teams) do table.insert(tags, t) end
	for _, t in ipairs(extras) do table.insert(tags, t) end

	-- dedupe + sort
	local dedup: {Tag} = {}
	local seen: {[string]: boolean} = {}
	for _, t in ipairs(tags) do
		if not seen[t.tag] then
			table.insert(dedup, t)
			seen[t.tag] = true
		end
	end
	sortTags(dedup)
	return dedup
end

local function buildRichFrom(tags: {Tag}, name: string, maxSlots: number): string
	local parts = {}
	local used = 0
	for _, t in ipairs(tags) do
		if maxSlots == 0 or used < maxSlots then
			table.insert(parts, string.format('<font color="%s">[%s]</font>', t.color, t.tag))
			used += 1
		end
	end
	table.insert(parts, name)
	return table.concat(parts, " ")
end

local function buildOverheadFrom(tags: {Tag}, name: string, maxSlots: number): string
	local parts = {}
	local used = 0
	for _, t in ipairs(tags) do
		if maxSlots == 0 or used < maxSlots then
			table.insert(parts, string.format('<font color="%s">[%s]</font>', t.color, t.tag))
			used += 1
		end
	end
	local line1 = table.concat(parts, " ")
	local line2 = string.format('<font color="#FFFFFF">%s</font>', name)
	return (line1 == "" and line2) or (line1 .. "\n" .. line2)
end

local function buildChatTagsOnly(tags: {Tag}, maxSlots: number, rankHexOverride: string?): string
	local parts = {}
	local used = 0
	for _, t in ipairs(tags) do
		if maxSlots == 0 or used < maxSlots then
			local hex = rankHexOverride or t.color
			table.insert(parts, string.format('<font color="%s">[%s]</font>', hex, t.tag))
			used += 1
		end
	end
	return table.concat(parts, " ")
end

-- OVERHEAD = riadok tagov + riadok mena (s možným override farbou pre tag aj meno)
local function buildOverheadFromCustom(tags: {Tag}, name: string, maxSlots: number, rankHexOverride: string?, nameHexOverride: string?): string
	local parts = {}
	local used = 0
	for _, t in ipairs(tags) do
		if maxSlots == 0 or used < maxSlots then
			local hex = rankHexOverride or t.color
			table.insert(parts, string.format('<font color="%s">[%s]</font>', hex, t.tag))
			used += 1
		end
	end
	local line1 = table.concat(parts, " ")
	local nameHex = nameHexOverride or "#FFFFFF"
	local line2 = string.format('<font color="%s">%s</font>', nameHex, name)
	return (line1 == "" and line2) or (line1 .. "\n" .. line2)
end


-- Crown not consuming a slot
local function renderWithCrownRule(tags: {Tag}, name: string): (string, string)
	local hasCrown = false
	for _, t in ipairs(tags) do
		if t.tag == "👑" then hasCrown = true; break end
	end

	if OWNER_CROWN_CONSUMES_SLOT or not hasCrown then
		return buildRichFrom(tags, name, MAX_TAGS), buildOverheadFrom(tags, name, MAX_TAGS)
	end

	-- split crown/non-crown
	local crowns: {Tag} = {}
	local non: {Tag} = {}
	for _, t in ipairs(tags) do
		if t.tag == "👑" then table.insert(crowns, t) else table.insert(non, t) end
	end

	-- take first MAX_TAGS of non-crowns and prepend crowns
	local slice: {Tag} = {}
	if MAX_TAGS == 0 then
		for _, t in ipairs(non) do table.insert(slice, t) end
	else
		for i = 1, math.min(MAX_TAGS, #non) do table.insert(slice, non[i]) end
	end
	for i = #crowns, 1, -1 do table.insert(slice, 1, crowns[i]) end

	return buildRichFrom(slice, name, 0), buildOverheadFrom(slice, name, 0)
end

local function updateAllPlayerText(player: Player)
	-- HIDE: žiadne ranga-tagy v chate ani v overhead, ALE meno v overhead zostáva
	if player:GetAttribute(ATTR_TAG_HIDDEN) then
		player:SetAttribute(ATTR_CHAT_PREFIX, "") -- chat prefix (tagy) vypnuté
		local displayName = (player.DisplayName ~= "" and player.DisplayName) or player.Name
		-- Len meno (biela), bez tagov
		local nameOnly = string.format('<font color="#FFFFFF">%s</font>', displayName)
		player:SetAttribute(ATTR_OVERHEAD_RICH, nameOnly)
		return
	end

	local displayName = (player.DisplayName ~= "" and player.DisplayName) or player.Name
	local tags = computeTags(player)

	-- vyhodnoť presety a (príp. rainbow) podľa ranku
	local now = os.clock()
	local rank = getGroupRank(player)
	local allowRainbow = (rank >= 255) -- SR-ADMIN only

	local rankPreset = player:GetAttribute(ATTR_RANK_COLOR_PRESET)
	local namePreset = player:GetAttribute(ATTR_NAME_COLOR_PRESET)
	local useRainbowRank = (player:GetAttribute(ATTR_RAINBOW_RANK) == true)
	local useRainbowName = (player:GetAttribute(ATTR_RAINBOW_NAME) == true)

	local rankHex = resolvePresetHex(rankPreset, now, allowRainbow and useRainbowRank)
	local nameHex = resolvePresetHex(namePreset, now, allowRainbow and useRainbowName)

	-- CHAT: len tagy (bez mena)
	local chatTagsOnly = buildChatTagsOnly(tags, MAX_TAGS, rankHex)
	player:SetAttribute(ATTR_CHAT_PREFIX, chatTagsOnly)

	-- OVERHEAD: všetci (kým nie je /tag hide); tagy + meno
	local overhead = buildOverheadFromCustom(tags, displayName, MAX_TAGS, rankHex, nameHex)
	player:SetAttribute(ATTR_OVERHEAD_RICH, overhead)
end



-------------------------------------------------
-- /tag hide | /tag show (autorita na serveri)
-------------------------------------------------
TAG_EVENT.OnServerEvent:Connect(function(player: Player, action: string)
	if not isStaff(player) then return end
	if action == "hide" then
		player:SetAttribute(ATTR_TAG_HIDDEN, true)
		updateAllPlayerText(player)
	elseif action == "show" then
		player:SetAttribute(ATTR_TAG_HIDDEN, false)
		updateAllPlayerText(player)
	end
end)


-- Práva: Mod 150+, Admin 250+, SR-ADMIN 255
local function canColorize(p: Player): boolean
	return getGroupRank(p) >= 150
end

COLOR_EVENT.OnServerEvent:Connect(function(p: Player, kind: string?, preset: string?)
	if not canColorize(p) then return end

	-- normalize inputs
	local k: string = (kind and string.lower(kind) or "")
	local arg: string = (preset and preset or "")

	-- helpery
	local function isHex(s: string): boolean
		return s:match("^#?%x%x%x%x%x%x$") ~= nil
	end
	local function toHex(s: string): string
		return (s:sub(1,1) == "#") and string.upper(s) or ("#" .. string.upper(s))
	end

	if k == "rankcolour" then
		local a = string.lower(arg)
		if a == "rainbow" then
			if getGroupRank(p) >= 255 then
				p:SetAttribute(ATTR_RANK_COLOR_PRESET, "rainbow")
				p:SetAttribute(ATTR_RAINBOW_RANK, true)
			else
				return
			end
		elseif isHex(a) then
			p:SetAttribute(ATTR_RANK_COLOR_PRESET, toHex(a))
			p:SetAttribute(ATTR_RAINBOW_RANK, false)
		elseif COLOR_PRESETS[a] then
			p:SetAttribute(ATTR_RANK_COLOR_PRESET, a)
			p:SetAttribute(ATTR_RAINBOW_RANK, false)
		else
			return
		end
		updateAllPlayerText(p)

	elseif k == "namecolour" then
		local a = string.lower(arg)
		if a == "rainbow" then
			if getGroupRank(p) >= 255 then
				p:SetAttribute(ATTR_NAME_COLOR_PRESET, "rainbow")
				p:SetAttribute(ATTR_RAINBOW_NAME, true)
			else
				return
			end
		elseif isHex(a) then
			p:SetAttribute(ATTR_NAME_COLOR_PRESET, toHex(a))
			p:SetAttribute(ATTR_RAINBOW_NAME, false)
		elseif COLOR_PRESETS[a] then
			p:SetAttribute(ATTR_NAME_COLOR_PRESET, a)
			p:SetAttribute(ATTR_RAINBOW_NAME, false)
		else
			return
		end
		updateAllPlayerText(p)

	elseif k == "clearcolours" then
		p:SetAttribute(ATTR_RANK_COLOR_PRESET, "")
		p:SetAttribute(ATTR_NAME_COLOR_PRESET, "")
		p:SetAttribute(ATTR_RAINBOW_RANK, false)
		p:SetAttribute(ATTR_RAINBOW_NAME, false)
		updateAllPlayerText(p)

	else
		-- neznámy command → nič
		return
	end
end)



-------------------------------------------------
-- Wiring
-------------------------------------------------
local function hookPlayer(p: Player)
	-- typy atribútov (fixni hneď po joine)
	if p:GetAttribute(ATTR_RANK_COLOR_PRESET) == nil then p:SetAttribute(ATTR_RANK_COLOR_PRESET, "") end -- string
	if p:GetAttribute(ATTR_NAME_COLOR_PRESET) == nil then p:SetAttribute(ATTR_NAME_COLOR_PRESET, "") end -- string
	if p:GetAttribute(ATTR_RAINBOW_RANK) == nil then p:SetAttribute(ATTR_RAINBOW_RANK, false) end       -- boolean
	if p:GetAttribute(ATTR_RAINBOW_NAME) == nil then p:SetAttribute(ATTR_RAINBOW_NAME, false) end       -- boolean
	if p:GetAttribute(ATTR_TAG_HIDDEN) == nil then p:SetAttribute(ATTR_TAG_HIDDEN, false) end           -- boolean

	p:GetPropertyChangedSignal("Team"):Connect(function()
		updateAllPlayerText(p)
	end)
	p.CharacterAdded:Connect(function(_char)
		task.defer(updateAllPlayerText, p)
	end)
	
	-- Listen for TrainSignal rank changes
	p:GetAttributeChangedSignal("RankUpdated"):Connect(function()
		task.defer(updateAllPlayerText, p)
	end)
	
	task.defer(updateAllPlayerText, p)
end


Players.PlayerAdded:Connect(hookPlayer)
for _, p in ipairs(Players:GetPlayers()) do hookPlayer(p) end

local RunService = game:GetService("RunService")

do
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.2 then return end -- ~5x za sekundu stačí
		acc = 0
		-- update iba tým, čo majú rainbow zapnutý
		for _, plr in ipairs(Players:GetPlayers()) do
			if (plr:GetAttribute(ATTR_RAINBOW_RANK) == true) or (plr:GetAttribute(ATTR_RAINBOW_NAME) == true) then
				if not plr:GetAttribute(ATTR_TAG_HIDDEN) then
					updateAllPlayerText(plr)
				else
					-- ak je skryté, nechávame len meno (už nastavené); nič netreba
				end
			end
		end
	end)
end
-------------------------------------------------