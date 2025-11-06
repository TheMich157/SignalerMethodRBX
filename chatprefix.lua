--!strict
-- StarterPlayerScripts/ChatPrefix.client.lua

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

pcall(function()
	TextChatService.ChatVersion = Enum.ChatVersion.TextChatService
end)

local LOCAL = Players.LocalPlayer
local TAG_EVENT = ReplicatedStorage:WaitForChild("TagCommand") :: RemoteEvent
local COLOR_EVENT = ReplicatedStorage:WaitForChild("ColourCommand") :: RemoteEvent

-- forward declaration, lebo ju voláme vyššie v handleLocalTagCommand
local toggleTagsGui: (forceOn: boolean?) -> ()

local PRESET_SET: {[string]: boolean} = {
	red=true, blue=true, green=true, gold=true, purple=true, pink=true, cyan=true, white=true,
	rainbow=true, -- ignoruje sa pre non SR-ADMIN na serveri
}

local function parse2(s: string): (string, string?)
	local a, b = string.match(s, "^(%S+)%s*(.*)$")
	if not a then return "", nil end
	b = (b ~= "" and b) or nil
	return a, b
end

local function isHex(s: string): boolean
	return s:match("^#?%x%x%x%x%x%x$") ~= nil
end

local function handleLocalTagCommand(text: string): boolean
	local lower = string.lower(text)
	if
		not lower:match("^/tag") and
		not lower:match("^/rankcolour") and
		not lower:match("^/namecolour") and
		not lower:match("^/clear$") and
		not lower:match("^/tags$")
	then
		return false
	end

	if lower:match("^/tag%s+hide$") then
		TAG_EVENT:FireServer("hide")
		return true
	elseif lower:match("^/tag%s+show$") or lower == "/tag" then
		TAG_EVENT:FireServer("show")
		return true
	end

	if lower:match("^/rankcolour") then
		local _, arg = parse2(string.sub(lower, 2))
		if arg and (PRESET_SET[arg] or isHex(arg)) then
			COLOR_EVENT:FireServer("rankcolour", arg)
		end
		return true
	elseif lower:match("^/namecolour") then
		local _, arg = parse2(string.sub(lower, 2))
		if arg and (PRESET_SET[arg] or isHex(arg)) then
			COLOR_EVENT:FireServer("namecolour", arg)
		end
		return true
elseif lower == "/clearcolours" or lower == "/clearcolors" then
	COLOR_EVENT:FireServer("clearcolours")
	return true

	elseif lower == "/tags" then
		toggleTagsGui(true)
		return true
	end

	return true
end

TextChatService.OnIncomingMessage = function(message: TextChatMessage): TextChatMessageProperties?
	if message.Status ~= Enum.TextChatMessageStatus.Success then return nil end

	local ts = message.TextSource
	local localPlayer = Players.LocalPlayer
	if ts == nil or localPlayer == nil then
		return nil
	end

	local senderUserId: number = ts.UserId
	local localUserId: number = localPlayer.UserId

	-- potlač echo príkazov a pošli ich na server
	if senderUserId == localUserId and handleLocalTagCommand(message.Text) then
		local props = Instance.new("TextChatMessageProperties")
		props.Text = "" -- suppress echo
		return props
	end

	-- prefix (len tagy) z atribútu od servera
	local author = Players:GetPlayerByUserId(ts.UserId)
	if not author then return nil end
	if author:GetAttribute("TagHidden") then return nil end

local chatPrefix = author:GetAttribute("ChatPrefixRich")
if type(chatPrefix) ~= "string" or chatPrefix == "" then
	-- bez tagov: necháme default render (autor + text)
	return nil
end

local displayName = (author.DisplayName ~= "" and author.DisplayName) or author.Name

local props = Instance.new("TextChatMessageProperties")
-- pridáme meno za tagy (RichText povolený)
props.PrefixText = string.format("%s <font color=\"#FFFFFF\">%s</font>", chatPrefix, displayName)
return props

end

-- === /tags HELP UI ===
local tagsGui: ScreenGui? = nil
local function buildTagsGui(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "TagsHelp"
	gui.ResetOnSpawn = false

	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.new(0, 520, 0, 360)
	f.BackgroundColor3 = Color3.fromRGB(20, 24, 30)
	f.BackgroundTransparency = 0.1
	f.BorderSizePixel = 0
	f.Parent = gui

	local uic = Instance.new("UICorner")
	uic.CornerRadius = UDim.new(0, 14)
	uic.Parent = f

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 16)
	pad.PaddingBottom = UDim.new(0, 16)
	pad.PaddingLeft = UDim.new(0, 20)
	pad.PaddingRight = UDim.new(0, 20)
	pad.Parent = f

	local title = Instance.new("TextLabel")
	title.Text = "Tag System – Commands & Colours"
	title.Font = Enum.Font.GothamBold
	title.TextSize = 20
	title.TextColor3 = Color3.fromRGB(255,255,255)
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0, 28)
	title.Parent = f

	local close = Instance.new("TextButton")
	close.Text = "✕"
	close.Font = Enum.Font.GothamBold
	close.TextSize = 18
	close.TextColor3 = Color3.fromRGB(220,220,220)
	close.AutoButtonColor = true
	close.BackgroundTransparency = 0.2
	close.BackgroundColor3 = Color3.fromRGB(40,45,55)
	close.Size = UDim2.new(0, 36, 0, 28)
	close.Position = UDim2.new(1, -36, 0, 0)
	local closeCorner = Instance.new("UICorner")
	closeCorner.CornerRadius = UDim.new(0, 8)
	closeCorner.Parent = close
	close.Parent = f
	close.MouseButton1Click:Connect(function() gui.Enabled = false end)

	local body = Instance.new("TextLabel")
	body.BackgroundTransparency = 1
	body.TextWrapped = true
	body.RichText = true
	body.Font = Enum.Font.Gotham
	body.TextSize = 16
	body.TextColor3 = Color3.fromRGB(230, 235, 240)
	body.Size = UDim2.new(1, -4, 1, -48)
	body.Position = UDim2.new(0, 2, 0, 44)
	body.Text = table.concat({
		"<b>Commands</b>\n",
		"• <code>/tag show</code> – show rank tags\n",
		"• <code>/tag hide</code> – hide rank tags (name stays above head)\n",
		"• <code>/rankcolour &lt;preset|#HEX&gt;</code> – rank tag colour\n",
		"• <code>/namecolour &lt;preset|#HEX&gt;</code> – overhead name colour\n",
		"• <code>/clear</code> – reset colours\n",
		"• <code>/tags</code> – show this help\n\n",
		"<b>Presets</b>: red, blue, green, gold, purple, pink, cyan, white.\n",
		"<b>SR-ADMIN only</b>: rainbow\n\n",
		"Tip: HEX formát napr. <code>#FF69B4</code>\n",
	}, "")
	body.Parent = f

	return gui
end

-- === /tags toggle ===
toggleTagsGui = function(forceOn: boolean?)
	local plr = Players.LocalPlayer
	if not plr then return end
	local playerGui = plr:FindFirstChildOfClass("PlayerGui")
	if not playerGui then return end

	if tagsGui == nil then
		local created = buildTagsGui()
		tagsGui = created
		created.Parent = playerGui
	end

	local gui = tagsGui
	if not gui then return end

	if forceOn == true then
		gui.Enabled = true
	else
		gui.Enabled = not gui.Enabled
	end
end


local function setCmdDesc(cmd: Instance, desc: string)
	local anyCmd = cmd :: any
	if anyCmd.DescriptionText ~= nil then
		anyCmd.DescriptionText = desc
	else
		anyCmd.Description = desc
	end
end

local function ensureCmd(alias: string, desc: string)
	local existing = TextChatService:FindFirstChild(alias)
	if existing and existing:IsA("TextChatCommand") then
		setCmdDesc(existing, desc)
		return
	end
	local c = Instance.new("TextChatCommand")
	c.Name = alias
	c.PrimaryAlias = "/" .. alias
	c.SecondaryAlias = ""
	setCmdDesc(c, desc)
	c.Parent = TextChatService
end


ensureCmd("tag",        "Show/hide rank tags: /tag show, /tag hide")
ensureCmd("rankcolour", "Set rank tag colour. Preset or #HEX. Rainbow for SR-ADMIN.")
ensureCmd("namecolour", "Set overhead name colour. Preset or #HEX. Rainbow for SR-ADMIN.")
ensureCmd("clearcolours", "Clear all tag & name colours")
ensureCmd("clearcolors",  "Clear all tag & name colors") -- optional US alias
ensureCmd("tags",       "Open tag help panel")

