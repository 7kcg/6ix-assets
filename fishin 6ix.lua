--// 0. Script & Discord Config
local SCRIPT_NAME = "6ix"
local SCRIPT_SUBTITLE = "v2.0"
local SCRIPT_LOGO_ID = "136842429497731"
local LOGO_SIZE = 46
local LOGO_ZOOM = 1.35
local DISCORD_INVITE_CODE = "JCDGG3Zdvv"
local AUTO_OPEN_DISCORD_ON_START = true

--// Snapshot vor Luna (Blur-Fix)
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local PreLunaSnapshot = { Lighting = {}, Camera = {} }
for _, obj in ipairs(Lighting:GetChildren()) do PreLunaSnapshot.Lighting[obj] = true end
if workspace.CurrentCamera then
	for _, obj in ipairs(workspace.CurrentCamera:GetChildren()) do PreLunaSnapshot.Camera[obj] = true end
end
if type(getgenv) == "function" then pcall(function() getgenv().ConfirmLuna = true end) end

--// 1. Load Luna UI (System32-Schutz)
local LunaSource = game:HttpGet("https://raw.githubusercontent.com/Nebula-Softworks/Luna-Interface-Suite/refs/heads/main/source.lua", true)
local LunaLoader = assert(loadstring(LunaSource))

if type(makefolder) == "function" then
	local okMake, resMake = pcall(makefolder, "6ix_Config")
	local canWrite = okMake and (resMake ~= false)
	if canWrite and type(isfolder) == "function" then
		local okIs, isDir = pcall(isfolder, "6ix_Config")
		if not okIs or not isDir then canWrite = false end
	end
	if not canWrite and type(setfenv) == "function" then
		local baseEnv = (type(getgenv) == "function" and getgenv()) or getfenv(0)
		setfenv(LunaLoader, setmetatable({
			makefolder = function(...) local ok, res = pcall(makefolder, ...) return ok and res or nil end,
			writefile = function(...) if type(writefile) ~= "function" then return nil end local ok, res = pcall(writefile, ...) return ok and res or nil end,
			listfiles = function(...) if type(listfiles) ~= "function" then return {} end local ok, res = pcall(listfiles, ...) return (ok and type(res) == "table") and res or {} end,
			isfolder = function(...) if type(isfolder) ~= "function" then return false end local ok, res = pcall(isfolder, ...) return ok and res or false end,
			isfile = function(...) if type(isfile) ~= "function" then return false end local ok, res = pcall(isfile, ...) return ok and res or false end,
			readfile = function(...) if type(readfile) ~= "function" then return "" end local ok, res = pcall(readfile, ...) return ok and res or "" end
		}, { __index = baseEnv }))
	end
end

local Luna = LunaLoader()

--// 2. Services & Remotes
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local ContentProvider = game:GetService("ContentProvider")
local CoreGui = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)

local function NormalizeDiscordCode(raw)
	if type(raw) ~= "string" then return "" end
	return raw:gsub("%s+", ""):gsub("^https?://discord%.com/invite/", ""):gsub("^https?://discord%.gg/", ""):gsub("^discord%.gg/", ""):gsub("^/", "")
end
local CleanDiscordCode = NormalizeDiscordCode(DISCORD_INVITE_CODE)

local function PromptDiscordInvite(code)
	code = NormalizeDiscordCode(code)
	if code == "" or code == "1234" then return end
	local req = (type(request) == "function" and request) or (type(http_request) == "function" and http_request) or (syn and syn.request) or (http and http.request)
	if req then
		task.spawn(function()
			pcall(req, {
				Url = "http://127.0.0.1:6463/rpc?v=1", Method = "POST",
				Headers = { ["Content-Type"] = "application/json", ["Origin"] = "https://discord.com" },
				Body = HttpService:JSONEncode({ cmd = "INVITE_BROWSER", nonce = HttpService:GenerateGUID(false), args = { code = code } })
			})
		end)
	end
	if type(setclipboard) == "function" then pcall(setclipboard, "https://discord.gg/" .. code) end
end

--// 3. Settings & State
local Settings = {
	InstantFish = false, CastDelay = 0.5, CatchNotify = false,
	AutoFarm = false, CatchesBeforeTraining = 25, TrainForSeconds = 30, Auto2xBubbles = true,
	AutoPlaceBest = false,
	SellFilterEnabled = false, SellBelowText = "500M",
	SelectedBait = "AnglerLight", BaitTargetText = "50", AutoRefillBait = false, AutoEquipBait = false,
	AutoClaimIndex = false,
	AntiAFK = true
}

local State = {
	FishLoopId = 0, FarmLoopId = 0, BubbleLoopId = 0, PenLoopId = 0, SellLoopId = 0, BaitLoopId = 0, IndexLoopId = 0,
	TotalCatches = 0, TotalSold = 0, TotalIndexClaimed = 0, IsUnloaded = false, IsApplyingConfig = false,
	NetModule = nil, SharedConfig = nil, LiveState = {}, LiveBeasts = {}, LastBeastCount = 0,
	BaitList = {}, BaitMap = {}, BaitLabelToId = {}, BaitIdToLabel = {}, BaitOptions = {},
	LastBaitStepAt = 0, BaitBuyCooldownUntil = 0,
	FishStatusParagraph = nil, FarmStatusParagraph = nil, PenStatusParagraph = nil, SellStatusParagraph = nil, BaitStatusParagraph = nil, IndexStatusParagraph = nil, IndexNearParagraph = nil, StatusLabel = nil,
	UnboundBindEntries = {}, UIControls = {}, CurrentMenuBindName = "H", Window = nil
}

local Style
local UpdateBaitStatus, RunBaitManagerStep, UpdateIndexStatus, RunAutoIndexClaimOnce

local function Notify(title, _icon, content)
	if State.IsUnloaded then return end
	task.spawn(function()
		local pt = nil
		if type(gethui) == "function" then local ok, hui = pcall(gethui); if ok and hui then pt = hui end end
		if not pt then pt = CoreGui end
		if not (Style.NotifyHolder and Style.NotifyHolder.Parent) then
			local sg = Instance.new("ScreenGui"); sg.Name = "SixNotifications"; sg.ResetOnSpawn = false; sg.DisplayOrder = 999999; sg.IgnoreGuiInset = true
			if not pcall(function() sg.Parent = pt end) then local pg = LocalPlayer:FindFirstChild("PlayerGui"); if pg then sg.Parent = pg end end
			local holder = Instance.new("Frame", sg); holder.Name = "Holder"; holder.BackgroundTransparency = 1; holder.AnchorPoint = Vector2.new(1, 1)
			holder.Position = UDim2.new(1, -18, 1, -18); holder.Size = UDim2.new(0, 290, 1, -36)
			local layout = Instance.new("UIListLayout", holder); layout.SortOrder = Enum.SortOrder.LayoutOrder; layout.VerticalAlignment = Enum.VerticalAlignment.Bottom; layout.Padding = UDim.new(0, 8)
			Style.NotifyGui = sg; Style.NotifyHolder = holder
		end
		if not (Style.NotifyHolder and Style.NotifyHolder.Parent) then return end
		local card = Instance.new("Frame"); card.BackgroundColor3 = Style.ThemeColors.BgMid; card.BackgroundTransparency = 0.06; card.BorderSizePixel = 0
		card.Size = UDim2.new(1, 0, 0, 0); card.AutomaticSize = Enum.AutomaticSize.Y; Instance.new("UICorner", card).CornerRadius = UDim.new(0, 8)
		local st = Instance.new("UIStroke", card); st.Color = Style.ThemeColors.Accent; st.Transparency = 0.45; st.Thickness = 1
		local pad = Instance.new("UIPadding", card); pad.PaddingLeft = UDim.new(0, 12); pad.PaddingRight = UDim.new(0, 12); pad.PaddingTop = UDim.new(0, 9); pad.PaddingBottom = UDim.new(0, 9)
		local list = Instance.new("UIListLayout", card); list.SortOrder = Enum.SortOrder.LayoutOrder; list.Padding = UDim.new(0, 3)
		local tLbl = Instance.new("TextLabel", card); tLbl.LayoutOrder = 1; tLbl.BackgroundTransparency = 1; tLbl.Size = UDim2.new(1, 0, 0, 16); tLbl.TextXAlignment = Enum.TextXAlignment.Left
		tLbl.Text = tostring(title or SCRIPT_NAME); tLbl.TextColor3 = Style.ThemeColors.Accent; tLbl.TextSize = 13
		if Style.MontserratBold then tLbl.FontFace = Style.MontserratBold else tLbl.Font = Enum.Font.GothamBold end
		local cLbl = Instance.new("TextLabel", card); cLbl.LayoutOrder = 2; cLbl.BackgroundTransparency = 1; cLbl.Size = UDim2.new(1, 0, 0, 0); cLbl.AutomaticSize = Enum.AutomaticSize.Y; cLbl.TextWrapped = true
		cLbl.TextXAlignment = Enum.TextXAlignment.Left; cLbl.Text = tostring(content or ""); cLbl.TextColor3 = Style.ThemeColors.TextMain; cLbl.TextSize = 12
		if Style.MontserratMedium then cLbl.FontFace = Style.MontserratMedium else cLbl.Font = Enum.Font.GothamMedium end
		card.Parent = Style.NotifyHolder
		task.delay(3.2, function() if card and card.Parent then pcall(card.Destroy, card) end end)
	end)
end

local function SpawnLoop(loopKey, isEnabled, getDelay, stepFn)
	if State.IsUnloaded then return end
	State[loopKey] += 1; local myId = State[loopKey]
	task.spawn(function()
		while not State.IsUnloaded and isEnabled() and State[loopKey] == myId do
			local customDelay = stepFn()
			local waitSec = tonumber(customDelay) or (type(getDelay) == "function" and getDelay() or getDelay)
			if waitSec <= 0.25 then task.wait(waitSec)
			else local w = 0; while not State.IsUnloaded and isEnabled() and State[loopKey] == myId and w < waitSec do local dt = math.min(0.25, waitSec - w); task.wait(dt); w += dt end end
		end
	end)
end

--// 4. NUMBER PARSER & LIVE STATE (BEASTS, BAITS, INDEX)
local SuffixMultipliers = {
	k = 1e3, tsd = 1e3, tausend = 1e3,
	m = 1e6, mio = 1e6, million = 1e6, millionen = 1e6,
	b = 1e9, mrd = 1e9, milliarde = 1e9, milliarden = 1e9, billion = 1e9,
	t = 1e12, trillion = 1e12, trillionen = 1e12,
	qa = 1e15, quadrillion = 1e15,
	qi = 1e18, quintillion = 1e18,
	sx = 1e21, sextillion = 1e21,
	sp = 1e24, septillion = 1e24,
	oc = 1e27, octillion = 1e27,
	no = 1e30, nonillion = 1e30,
	dc = 1e33, decillion = 1e33,
	ud = 1e36, dd = 1e39, td = 1e42, qad = 1e45, qid = 1e48,
	sxd = 1e51, spd = 1e54, ocd = 1e57, nod = 1e60, vg = 1e63
}

local function ParseShortNumber(raw)
	if type(raw) == "number" then return raw >= 0 and raw or nil end
	if type(raw) ~= "string" then return nil end
	local clean = raw:lower():gsub("%$", ""):gsub(",", "."):gsub("%s+", "")
	if clean == "" then return nil end
	local numPart, sufPart = clean:match("^([%d%.]+)([%a]*)$")
	local n = tonumber(numPart)
	if not n then return nil end
	if sufPart == "" then return n end
	local mult = SuffixMultipliers[sufPart]
	if not mult then
		for k, v in pairs(SuffixMultipliers) do
			if #k >= 3 and string.sub(sufPart, 1, #k) == k then mult = v; break end
		end
	end
	return mult and (n * mult) or n
end

local function FormatShortNumber(n)
	n = tonumber(n) or 0
	local units = {
		{ 1e63, "Vg" }, { 1e60, "Nod" }, { 1e57, "Ocd" }, { 1e54, "Spd" }, { 1e51, "Sxd" },
		{ 1e48, "Qid" }, { 1e45, "Qad" }, { 1e42, "Td" }, { 1e39, "Dd" }, { 1e36, "Ud" },
		{ 1e33, "Dc" }, { 1e30, "No" }, { 1e27, "Oc" }, { 1e24, "Sp" }, { 1e21, "Sx" },
		{ 1e18, "Qi" }, { 1e15, "Qa" }, { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" }
	}
	for _, u in ipairs(units) do
		if n >= u[1] then return string.format("$%.2f%s", n / u[1], u[2]) end
	end
	return string.format("$%.0f", n)
end

local function GetSharedConfig()
	if type(State.SharedConfig) == "table" then return State.SharedConfig end
	pcall(function()
		local sh = ReplicatedStorage:FindFirstChild("Shared")
		local cfgMod = sh and sh:FindFirstChild("Config")
		if cfgMod and cfgMod:IsA("ModuleScript") then
			local ok, res = pcall(require, cfgMod)
			if ok and type(res) == "table" then State.SharedConfig = res end
		end
	end)
	return State.SharedConfig
end

-- Live State Hook via Client.Net.State + onState
pcall(function()
	local net = require(LocalPlayer.PlayerScripts.Client.Net)
	State.NetModule = net
	if type(net.State) == "table" then
		State.LiveState = net.State
		if type(net.State.Beasts) == "table" then
			State.LiveBeasts = net.State.Beasts
		end
	end
	if type(net.onState) == "function" then
		net.onState(function(st)
			if not State.IsUnloaded and type(st) == "table" then
				State.LiveState = st
				if type(st.Beasts) == "table" then
					State.LiveBeasts = st.Beasts
				end
				if UpdateBaitStatus then task.defer(UpdateBaitStatus) end
				if UpdateIndexStatus then task.defer(UpdateIndexStatus) end
			end
		end)
	end
end)

local function GetLiveState()
	if State.NetModule and type(State.NetModule.State) == "table" then
		return State.NetModule.State
	end
	return State.LiveState
end

local function GetLiveBeasts()
	local st = GetLiveState()
	if type(st) == "table" and type(st.Beasts) == "table" then
		return st.Beasts
	end
	return State.LiveBeasts
end

local function GetPenAndStoreBeasts()
	local penList, invList = {}, {}
	for _, b in pairs(GetLiveBeasts()) do
		if type(b) == "table" and b.Id ~= nil then
			local item = { Id = tostring(b.Id), K = tostring(b.K or "Beast"), M = tostring(b.M or ""), S = tostring(b.S or ""), V = tonumber(b.V) or 0 }
			if item.S == "pen" then
				table.insert(penList, item)
			elseif item.S == "store" or item.S == "carry" then
				table.insert(invList, item)
			end
		end
	end
	table.sort(penList, function(a, b) return a.V < b.V end) -- Schwächstes zuerst
	table.sort(invList, function(a, b) return a.V > b.V end) -- Bestes zuerst
	return penList, invList
end

local function IsCardMarkedInPen(beastId)
	local pgui = LocalPlayer:FindFirstChild("PlayerGui")
	local inv = pgui and pgui:FindFirstChild("InventoryGui")
	if not inv then return false end
	local card = inv:FindFirstChild("Beast_" .. tostring(beastId), true)
	if card then
		local penLbl = card:FindFirstChild("Pen")
		if penLbl and penLbl:IsA("GuiObject") and penLbl.Visible then return true end
	end
	return false
end

--// 4B. BAIT-MANAGER HELPERS
local function LoadBaitsFromGameConfig()
	local rawBaits = nil
	local cfg = GetSharedConfig()
	if cfg and type(cfg.Baits) == "table" then
		rawBaits = cfg.Baits
	else
		pcall(function()
			local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
			local cfgFolder = sharedFolder and sharedFolder:FindFirstChild("Config")
			local baitsMod = cfgFolder and cfgFolder:FindFirstChild("Baits")
			if baitsMod and baitsMod:IsA("ModuleScript") then
				local ok, res = pcall(require, baitsMod)
				if ok and type(res) == "table" then rawBaits = res end
			end
		end)
	end

	local list, map, l2i, i2l, opts = {}, {}, {}, {}, {}
	if type(rawBaits) == "table" then
		for k, v in pairs(rawBaits) do
			if type(v) == "table" then
				local id = tostring(v.Id or v.id or v.Key or (type(k) == "string" and k) or v.Name or "")
				if id ~= "" then
					local name = tostring(v.Name or v.DisplayName or id)
					local price = tonumber(v.Price or v.Cost or v.Cash or v.Value) or 0
					local order = tonumber(v.Order or v.Sort or v.Index or k) or price
					local entry = { Id = id, Name = name, Price = price, Order = order }
					table.insert(list, entry)
					map[id] = entry
				end
			end
		end
	end

	if #list == 0 then
		local fallback = { { Id = "Cricket", Name = "Cricket", Price = 430, Order = 1 }, { Id = "AnglerLight", Name = "AnglerLight", Price = 0, Order = 2 } }
		for _, entry in ipairs(fallback) do table.insert(list, entry); map[entry.Id] = entry end
	end

	table.sort(list, function(a, b)
		if a.Price ~= b.Price then return a.Price < b.Price end
		if a.Order ~= b.Order then return a.Order < b.Order end
		return a.Id < b.Id
	end)

	for _, entry in ipairs(list) do
		local label = (entry.Price > 0) and string.format("%s (%s)", entry.Name, FormatShortNumber(entry.Price)) or entry.Name
		if l2i[label] then label = entry.Name .. " [" .. entry.Id .. "]" end
		l2i[label] = entry.Id
		i2l[entry.Id] = label
		table.insert(opts, label)
	end

	State.BaitList = list
	State.BaitMap = map
	State.BaitLabelToId = l2i
	State.BaitIdToLabel = i2l
	State.BaitOptions = opts

	if not map[Settings.SelectedBait] and list[1] then
		Settings.SelectedBait = list[1].Id
	end
	return opts
end

local function FindBaitInventoryTable()
	local st = GetLiveState()
	if type(st) ~= "table" then return nil end

	for _, key in ipairs({ "Baits", "BaitInventory", "OwnedBaits" }) do
		if type(st[key]) == "table" then return st[key] end
	end
	if type(st.Inventory) == "table" and type(st.Inventory.Baits) == "table" then
		return st.Inventory.Baits
	end

	for _, sub in pairs(st) do
		if type(sub) == "table" then
			for baitId in pairs(State.BaitMap) do
				if sub[baitId] ~= nil then return sub end
			end
		end
	end
	return nil
end

local function GetBaitCount(baitId)
	local invTbl = FindBaitInventoryTable()
	if type(invTbl) == "table" then
		local val = invTbl[baitId]
		if type(val) == "number" then return math.max(0, math.floor(val)), true end
		if type(val) == "table" then
			local n = tonumber(val.Amount or val.Count or val.Qty or val.Quantity or val[1])
			if n then return math.max(0, math.floor(n)), true end
		end
		return 0, true
	end

	local attr = LocalPlayer:GetAttribute("Bait_" .. tostring(baitId))
	if type(attr) == "number" then return math.max(0, math.floor(attr)), true end
	return 0, false
end

local function GetEquippedBaitId()
	local st = GetLiveState()
	if type(st) == "table" then
		if type(st.Bait) == "string" and st.Bait ~= "" then return st.Bait end
		for _, key in ipairs({ "EquippedBait", "SelectedBait", "CurrentBait", "BaitEquipped" }) do
			if type(st[key]) == "string" and st[key] ~= "" then return st[key] end
		end
		if type(st.Equipped) == "table" and type(st.Equipped.Bait) == "string" and st.Equipped.Bait ~= "" then
			return st.Equipped.Bait
		end
	end
	for _, attrName in ipairs({ "EquippedBait", "Bait", "SelectedBait" }) do
		local a = LocalPlayer:GetAttribute(attrName)
		if type(a) == "string" and a ~= "" then return a end
	end
	return nil
end

local function GetPlayerCash()
	local st = GetLiveState()
	if type(st) == "table" then
		for _, key in ipairs({ "Cash", "Money", "Coins", "Balance", "Dollars" }) do
			if type(st[key]) == "number" then return st[key] end
		end
	end
	for _, attrName in ipairs({ "Cash", "Money", "Coins" }) do
		local a = LocalPlayer:GetAttribute(attrName)
		if type(a) == "number" then return a end
	end
	local ls = LocalPlayer:FindFirstChild("leaderstats")
	if ls then
		for _, child in ipairs(ls:GetChildren()) do
			if child:IsA("IntValue") or child:IsA("NumberValue") then
				local ln = string.lower(child.Name)
				if ln == "cash" or ln == "money" or ln == "coins" or ln == "bucks" then return child.Value end
			end
		end
	end
	return nil
end

local function GetBaitTargetAmount()
	local n = math.floor(tonumber(Settings.BaitTargetText) or 0)
	return math.clamp(n, 1, 1000000)
end

UpdateBaitStatus = function(extra)
	if not State.BaitStatusParagraph then return end
	local sel = tostring(Settings.SelectedBait or "None")
	local info = State.BaitMap[sel]
	local priceTxt = (info and info.Price > 0) and (" (" .. FormatShortNumber(info.Price) .. ")") or ""
	local owned, known = GetBaitCount(sel)
	local eq = GetEquippedBaitId()
	local target = GetBaitTargetAmount()
	local eqTxt = eq and tostring(eq) or "Unbekannt"
	local invTxt = known and tostring(owned) or "Nicht im State erkannt"
	local txt = string.format(
		"Ausgewählt: %s%s\nInventar: %s  |  Ziel: %d\nAusgerüstet: %s",
		sel, priceTxt, invTxt, target, eqTxt
	)
	if extra and extra ~= "" then txt = txt .. "\n" .. extra end
	pcall(State.BaitStatusParagraph.Set, State.BaitStatusParagraph, { Title = "Bait-Manager Status", Text = txt })
end

local function EquipBaitNow(baitId)
	if State.IsUnloaded or not Remotes then return false, "Remotes not found" end
	local eqRem = Remotes:FindFirstChild("Equip")
	if not eqRem then return false, "Equip remote missing" end
	baitId = tostring(baitId or Settings.SelectedBait or "")
	if baitId == "" then return false, "Kein Bait gewählt" end

	local curEq = GetEquippedBaitId()
	if curEq == baitId then return true, baitId .. " ist bereits ausgerüstet" end

	local ok, r1, r2 = pcall(eqRem.InvokeServer, eqRem, "Bait", baitId)
	if ok and r1 ~= false then
		UpdateBaitStatus("Ausgerüstet: " .. baitId)
		return true, "Ausgerüstet: " .. baitId
	end
	return false, tostring(r2 or r1 or "Equip fehlgeschlagen")
end

local function BuyBaitToTarget(baitId, targetAmt, isAuto)
	if State.IsUnloaded or not Remotes then return false, "Remotes not found" end
	local buyRem = Remotes:FindFirstChild("Buy")
	if not buyRem then return false, "Buy remote missing" end
	baitId = tostring(baitId or Settings.SelectedBait or "")
	if baitId == "" then return false, "Kein Bait gewählt" end

	targetAmt = math.max(1, math.floor(tonumber(targetAmt) or GetBaitTargetAmount()))
	local owned, invKnown = GetBaitCount(baitId)
	if isAuto and not invKnown then
		UpdateBaitStatus("Auto-Refill pausiert (Inventar-State fehlt)")
		return false, "Inventar-State unbekannt"
	end

	local needed = invKnown and math.max(0, targetAmt - owned) or targetAmt
	if needed <= 0 then
		UpdateBaitStatus("Ziel-Menge erreicht (" .. owned .. "/" .. targetAmt .. ")")
		return true, "Ziel-Menge bereits erreicht (" .. owned .. "/" .. targetAmt .. ")"
	end

	local cash = GetPlayerCash()
	local info = State.BaitMap[baitId]
	if cash and info and info.Price > 0 then
		local affordable = math.floor(cash / info.Price)
		if affordable <= 0 then
			State.BaitBuyCooldownUntil = os.clock() + 5
			UpdateBaitStatus("Zu wenig Geld für " .. baitId)
			return false, "Zu wenig Geld (" .. FormatShortNumber(cash) .. ")"
		end
		if affordable < needed then needed = affordable end
	end

	local ok, r1, r2 = pcall(buyRem.InvokeServer, buyRem, "Bait", baitId, needed)
	if ok and r1 ~= false then
		task.wait(0.15)
		local newOwned = GetBaitCount(baitId)
		local msg = string.format("%dx %s gekauft (Bestand: %d)", needed, baitId, newOwned)
		UpdateBaitStatus(msg)
		return true, msg
	else
		State.BaitBuyCooldownUntil = os.clock() + 4
		local err = tostring(r2 or r1 or "Kauf fehlgeschlagen")
		UpdateBaitStatus("Kauf-Fehler: " .. err)
		return false, err
	end
end

RunBaitManagerStep = function()
	if State.IsUnloaded or not (Settings.AutoRefillBait or Settings.AutoEquipBait) then return end
	if os.clock() - State.LastBaitStepAt < 0.8 then return end
	State.LastBaitStepAt = os.clock()

	local baitId = Settings.SelectedBait
	if not baitId or baitId == "" then return end

	if Settings.AutoRefillBait and os.clock() >= State.BaitBuyCooldownUntil then
		local owned, invKnown = GetBaitCount(baitId)
		local target = GetBaitTargetAmount()
		if invKnown and owned < target then
			BuyBaitToTarget(baitId, target, true)
		end
	end

	if Settings.AutoEquipBait then
		local eq = GetEquippedBaitId()
		local owned, invKnown = GetBaitCount(baitId)
		if (not invKnown or owned > 0) and eq ~= baitId then
			EquipBaitNow(baitId)
		end
	end
end

local function StartBaitLoop()
	SpawnLoop("BaitLoopId", function() return Settings.AutoRefillBait or Settings.AutoEquipBait end, 1.2, function()
		RunBaitManagerStep()
		return 1.2
	end)
end

--// 4C. AUTO-INDEX HELPERS
local function AnalyzeIndexProgress()
	local cfg = GetSharedConfig()
	local st = GetLiveState()
	local idxTbl = (type(st) == "table" and type(st.Index) == "table") and st.Index or {}
	local claimedTbl = (type(st) == "table" and type(st.IndexClaimed) == "table") and st.IndexClaimed or {}

	local totalUnlocked, totalBeasts = 0, 0
	local claimedBiomes, totalBiomes = 0, 0
	local readyList, almostList = {}, {}

	if cfg and type(cfg.Biomes) == "table" then
		for _, b in ipairs(cfg.Biomes) do
			if type(b) == "table" and b.Id then
				totalBiomes += 1
				local bTotal, bUnlocked = 0, 0
				local missing = {}
				for _, beast in pairs(b.Beasts or {}) do
					local id = type(beast) == "table" and (beast.Id or beast.Name) or tostring(beast)
					if id ~= "" then
						bTotal += 1
						totalBeasts += 1
						if idxTbl[id] then
							bUnlocked += 1
							totalUnlocked += 1
						else
							local lbl = type(beast) == "table" and tostring(beast.Name or id) or id
							local rar = type(beast) == "table" and beast.Rarity and (" (" .. tostring(beast.Rarity) .. ")") or ""
							table.insert(missing, lbl .. rar)
						end
					end
				end
				local isClaimed = (claimedTbl[b.Id] == true)
				if isClaimed then claimedBiomes += 1 end
				if bTotal > 0 and bUnlocked >= bTotal and not isClaimed then
					table.insert(readyList, { Id = tostring(b.Id), Name = tostring(b.Name or b.Id), Unlocked = bUnlocked, Total = bTotal })
				elseif bTotal > 0 and not isClaimed and #missing > 0 and #missing <= 2 then
					table.insert(almostList, { Id = tostring(b.Id), Name = tostring(b.Name or b.Id), Unlocked = bUnlocked, Total = bTotal, Missing = missing })
				end
			end
		end
	end

	return {
		TotalUnlocked = totalUnlocked, TotalBeasts = totalBeasts,
		ClaimedBiomes = claimedBiomes, TotalBiomes = totalBiomes,
		Ready = readyList, Almost = almostList
	}
end

UpdateIndexStatus = function(extra)
	if not (State.IndexStatusParagraph or State.IndexNearParagraph) then return end
	local info = AnalyzeIndexProgress()

	local readyNames = {}
	for _, r in ipairs(info.Ready) do
		table.insert(readyNames, string.format("%s (%d/%d)", r.Id, r.Unlocked, r.Total))
	end
	local readyStr = (#readyNames > 0) and table.concat(readyNames, ", ") or "Keine"

	if State.IndexStatusParagraph then
		local txt = string.format(
			"Freigeschaltet: %d / %d  |  Biomes Claimed: %d / %d\nAbholbereit: %s\nSession Claimed: %d",
			info.TotalUnlocked, info.TotalBeasts, info.ClaimedBiomes, info.TotalBiomes, readyStr, State.TotalIndexClaimed
		)
		if extra and extra ~= "" then txt = txt .. "\n" .. extra end
		pcall(State.IndexStatusParagraph.Set, State.IndexStatusParagraph, { Title = "Index Status", Text = txt })
	end

	if State.IndexNearParagraph then
		local nearLines = {}
		for i, a in ipairs(info.Almost) do
			if i > 4 then break end
			table.insert(nearLines, string.format("%s (%d/%d) → Fehlt: %s", a.Id, a.Unlocked, a.Total, table.concat(a.Missing, ", ")))
		end
		local nearTxt = (#nearLines > 0) and table.concat(nearLines, "\n") or "Keine Biomes kurz vor Abschluss."
		pcall(State.IndexNearParagraph.Set, State.IndexNearParagraph, { Title = "Fast fertig (1-2 fehlen)", Text = nearTxt })
	end
end

RunAutoIndexClaimOnce = function()
	if State.IsUnloaded or not Remotes then return 0, "Remotes not found" end
	local claimRem = Remotes:FindFirstChild("Claim")
	if not claimRem or not claimRem:IsA("RemoteFunction") then return 0, "Claim remote missing" end

	local info = AnalyzeIndexProgress()
	if #info.Ready == 0 then
		UpdateIndexStatus("Keine fertigen Index-Rewards offen")
		return 0, "Keine fertigen Index-Rewards offen"
	end

	local claimedNow = 0
	for _, item in ipairs(info.Ready) do
		if State.IsUnloaded then break end
		local ok, r1 = pcall(claimRem.InvokeServer, claimRem, "Index", item.Id)
		if ok and r1 ~= false then
			claimedNow += 1
			State.TotalIndexClaimed += 1
			Notify("Index Claimed!", "book", item.Name .. " (" .. item.Unlocked .. "/" .. item.Total .. ") eingesammelt!")
		end
		task.wait(0.15)
	end

	if info.TotalBeasts > 0 and info.TotalUnlocked >= info.TotalBeasts then
		pcall(claimRem.InvokeServer, claimRem, "Index", "Master")
	end

	UpdateIndexStatus(claimedNow > 0 and ("Eingesammelt: " .. tostring(claimedNow)) or "Claim fehlgeschlagen")
	return claimedNow, nil
end

local function StartIndexLoop()
	SpawnLoop("IndexLoopId", function() return Settings.AutoClaimIndex end, 3.0, function()
		RunAutoIndexClaimOnce()
		return 3.0
	end)
end

--// 5. GAME HELPERS (INSTANT FISH, AUTO PLACE, SELL FILTER, AUTO FARM, 2X BUBBLES, ANTI-AFK)
local VirtualUser = nil; pcall(function() VirtualUser = game:GetService("VirtualUser") end)
local AntiAfkConn, AntiAfkLoopId = nil, 0
local function TriggerAntiAfk()
	if State.IsUnloaded or not Settings.AntiAFK then return end
	local ok = VirtualUser and pcall(function() VirtualUser:CaptureController(); VirtualUser:ClickButton2(Vector2.new()) end)
	if not ok then pcall(function() local h = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid"); if h and not h.Sit then h:ChangeState(Enum.HumanoidStateType.Jumping) end end) end
end
local function StopAntiAfk() AntiAfkLoopId += 1; if AntiAfkConn then pcall(AntiAfkConn.Disconnect, AntiAfkConn); AntiAfkConn = nil end end
local function StartAntiAfk()
	StopAntiAfk(); if State.IsUnloaded or not Settings.AntiAFK then return end
	pcall(function() AntiAfkConn = LocalPlayer.Idled:Connect(TriggerAntiAfk) end)
	local myId = AntiAfkLoopId
	task.spawn(function()
		while not State.IsUnloaded and Settings.AntiAFK and AntiAfkLoopId == myId do
			local w = 0; while not State.IsUnloaded and Settings.AntiAFK and AntiAfkLoopId == myId and w < 720 do task.wait(2); w += 2 end
			if not State.IsUnloaded and Settings.AntiAFK and AntiAfkLoopId == myId then TriggerAntiAfk() end
		end
	end)
end

local CastPlatform = nil
local function DestroyCastPlatform() if CastPlatform then pcall(CastPlatform.Destroy, CastPlatform); CastPlatform = nil end end
local function EnsureCastPlatform(pos)
	if not (CastPlatform and CastPlatform.Parent) then
		CastPlatform = Instance.new("Part"); CastPlatform.Name = "SixCastPad"; CastPlatform.Anchored = true
		CastPlatform.CanCollide = true; CastPlatform.Transparency = 1; CastPlatform.Size = Vector3.new(16, 1, 16); CastPlatform.Parent = workspace
	end
	CastPlatform.CFrame = CFrame.new(pos.X, pos.Y - 3.5, pos.Z)
end

local function SetCastGuiBlocked(blocked)
	pcall(function() local pgui = LocalPlayer:FindFirstChild("PlayerGui"); local cg = pgui and pgui:FindFirstChild("CastGui"); if cg and cg:IsA("ScreenGui") then cg.Enabled = not blocked end end)
	pcall(function() if workspace.CurrentCamera and workspace.CurrentCamera.CameraType ~= Enum.CameraType.Custom then workspace.CurrentCamera.CameraType = Enum.CameraType.Custom end end)
end

local function UnstuckCastCamera()
	if Remotes and Remotes:FindFirstChild("CastEnd") then pcall(function() Remotes.CastEnd:FireServer() end) end
	SetCastGuiBlocked(Settings.InstantFish or Settings.AutoFarm)
	if not (Settings.InstantFish or Settings.AutoFarm) then DestroyCastPlatform() end
end

local function FindNearestCastLine(maxDist)
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local refPos = hrp and hrp.Position or nil
	local map = workspace:FindFirstChild("Map")
	if not map then return nil end

	local candidates = {}
	local sp = map:FindFirstChild("Spawn")
	local spLedge = sp and sp:FindFirstChild("LaunchLedge")
	local spCl = spLedge and spLedge:FindFirstChild("CastLine")
	if spCl and spCl:IsA("BasePart") then table.insert(candidates, spCl) end

	local leg = map:FindFirstChild("Legends")
	local hub = leg and leg:FindFirstChild("Hub")
	local bld = hub and hub:FindFirstChild("Build")
	local lgLedge = bld and bld:FindFirstChild("LaunchLedge")
	local lgCl = lgLedge and lgLedge:FindFirstChild("CastLine")
	if lgCl and lgCl:IsA("BasePart") then table.insert(candidates, lgCl) end

	if #candidates == 0 then
		for _, d in ipairs(map:GetDescendants()) do
			if d.Name == "CastLine" and d:IsA("BasePart") then
				table.insert(candidates, d)
			end
		end
	end

	if #candidates == 0 then return nil end
	if not refPos then return candidates[1] end

	local best, bestD = nil, maxDist or math.huge
	for _, cl in ipairs(candidates) do
		local d = (cl.Position - refPos).Magnitude
		if d < bestD then bestD = d; best = cl end
	end
	return best
end

local function GetCastSpotCFrame(allowFallback, maxDist)
	local cl = FindNearestCastLine(maxDist)
	if cl and cl:IsA("BasePart") then
		local p = cl.Position
		-- Fester Boden direkt hinter CastLine, Blickrichtung +X zum Wasser
		return CFrame.new(Vector3.new(p.X - 4.5, p.Y + 2.75, p.Z), Vector3.new(p.X + 60, p.Y + 2.75, p.Z)), true
	end
	if allowFallback then
		return CFrame.new(Vector3.new(-134.0, 86.8, 39.35), Vector3.new(-60, 86.8, 39.35)), true
	end
	return nil, false
end

local function GetPenCenterPosition()
	local pIdx = LocalPlayer:GetAttribute("PlotIndex") or 1
	local map = workspace:FindFirstChild("Map")
	local pp = map and map:FindFirstChild("PlotProps")
	local plot = pp and pp:FindFirstChild("Plot_" .. tostring(pIdx))
	local penSpawn = plot and plot:FindFirstChild("PenSpawn")
	if penSpawn and penSpawn:IsA("BasePart") then return penSpawn.Position end
	local anchor = plot and plot:FindFirstChild("OwnerAnchor")
	if anchor and anchor:IsA("BasePart") then return anchor.Position end
	return Vector3.new(-169.60, 87.18, -70.0)
end

local function GetMyBarPosition()
	local pIdx = LocalPlayer:GetAttribute("PlotIndex") or 1
	local map = workspace:FindFirstChild("Map"); local pp = map and map:FindFirstChild("PlotProps")
	local plot = pp and pp:FindFirstChild("Plot_" .. tostring(pIdx)); local anchor = plot and plot:FindFirstChild("BarSignAnchor")
	local gym = map and map:FindFirstChild("Gym")
	if gym and anchor and anchor:IsA("BasePart") then
		local bestBar, bestDist = nil, math.huge
		for _, bar in ipairs(gym:GetChildren()) do
			local okP, piv = pcall(bar.GetPivot, bar); if okP and piv then local d = (piv.Position - anchor.Position).Magnitude; if d < bestDist then bestDist = d; bestBar = bar end end
		end
		if bestBar then local okP, piv = pcall(bestBar.GetPivot, bestBar); if okP and piv then return piv.Position, bestBar end end
	end
	if pIdx == 1 then return Vector3.new(-169.60, 87.18, -37.22), nil end
	local btn = plot and plot:FindFirstChild("BarButton")
	if btn then local okP, piv = pcall(btn.GetPivot, btn); if okP and piv then return piv.Position, btn end end
	return Vector3.new(-169.60, 87.18, -37.22), nil
end

local function TeleportToCastSpot(isManual)
	if LocalPlayer.GameplayPaused then return false end
	local char = LocalPlayer.Character; local hrp = char and char:FindFirstChild("HumanoidRootPart"); local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp then return false end
	if hum and hum.Sit then hum.Sit = false; task.wait(0.05) end

	local maxDist = isManual and nil or 350
	local targetCF, hasSpot = GetCastSpotCFrame(isManual == true, maxDist)
	if not hasSpot or not targetCF then
		-- Z. B. auf Event-Insel oder weit weg: nicht blind durch Streaming-Zonen teleportieren
		EnsureCastPlatform(hrp.Position)
		return true
	end

	local dist = (hrp.Position - targetCF.Position).Magnitude
	if dist > 80 then
		pcall(function() workspace:RequestStreamAroundAsync(targetCF.Position, 3) end)
		if State.IsUnloaded or LocalPlayer.GameplayPaused then return false end
	end

	EnsureCastPlatform(targetCF.Position)
	if dist > 8 or hrp.Position.Y < (targetCF.Position.Y - 3) then
		hrp.AssemblyLinearVelocity = Vector3.zero; hrp.CFrame = targetCF; task.wait(0.1)
	end
	return true
end

local function TeleportToMyBar()
	if LocalPlayer.GameplayPaused then return false end
	local char = LocalPlayer.Character; local hrp = char and char:FindFirstChild("HumanoidRootPart"); local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp then return false end
	if hum and hum.Sit then hum.Sit = false; task.wait(0.05) end
	local barPos, barObj = GetMyBarPosition()
	if (hrp.Position - barPos).Magnitude > 80 then
		pcall(function() workspace:RequestStreamAroundAsync(barPos, 3) end)
		if State.IsUnloaded or LocalPlayer.GameplayPaused then return false end
	end
	hrp.AssemblyLinearVelocity = Vector3.zero; hrp.CFrame = CFrame.new(barPos + Vector3.new(0, 1.5, 0))
	return true, barObj
end

--// Auto Place Best (Gehege)
local function UpdatePenStatus(msg)
	if State.PenStatusParagraph then
		local penList, invList = GetPenAndStoreBeasts()
		local weak = penList[1]
		local best = invList[1]
		local weakTxt = weak and (weak.K .. " (" .. FormatShortNumber(weak.V) .. "/s)") or "None"
		local bestTxt = best and (best.K .. " (" .. FormatShortNumber(best.V) .. "/s)") or "None"
		local count, slots = LocalPlayer:GetAttribute("PenCount") or #penList, LocalPlayer:GetAttribute("PenSlots") or #penList
		pcall(State.PenStatusParagraph.Set, State.PenStatusParagraph, {
			Title = string.format("Pen Status (%d/%d)", count, slots),
			Text = "Weakest in Pen: " .. weakTxt .. "\nBest in Inv: " .. bestTxt .. (msg and ("\n" .. msg) or "")
		})
	end
end

local function RunAutoPlaceBestOnce()
	if State.IsUnloaded or not Remotes then return false, "Remotes not found" end
	local placeRem = Remotes:FindFirstChild("Place")
	local pickRem = Remotes:FindFirstChild("PickUp")
	local carryRem = Remotes:FindFirstChild("CarryStored")
	local putAwayRem = Remotes:FindFirstChild("PutAway")
	local fillRem = Remotes:FindFirstChild("FillPen")
	if not (placeRem and carryRem) then return false, "Pen remotes missing" end

	local penList, invList = GetPenAndStoreBeasts()
	local best = invList[1]
	if not best then UpdatePenStatus("Kein freies Tier im Inventar"); return false, "No inventory beasts" end

	local penCount = tonumber(LocalPlayer:GetAttribute("PenCount")) or #penList
	local penSlots = tonumber(LocalPlayer:GetAttribute("PenSlots")) or 16
	local weakest = penList[1]

	local needsSwap = (penCount >= penSlots)
	if needsSwap then
		if not weakest or best.V <= weakest.V then
			UpdatePenStatus("Gehege hat bereits die besten Tiere!")
			return false, "Pen already optimal"
		end
		if not pickRem then return false, "PickUp remote missing" end
		-- Schwächstes Tier aus dem Gehege nehmen (NICHT verkaufen, geht ins Inventar)
		pcall(pickRem.FireServer, pickRem, weakest.Id)
		task.wait(0.25)
		if putAwayRem then pcall(putAwayRem.FireServer, putAwayRem) end
		task.wait(0.1)
	end

	-- Bestes Tier in die Hand nehmen & ins Gehege setzen
	if best.S == "store" then
		pcall(carryRem.FireServer, carryRem, best.Id)
		task.wait(0.15)
	end
	local penPos = GetPenCenterPosition() + Vector3.new(math.random(-6, 6), 1, math.random(-6, 6))
	pcall(placeRem.FireServer, placeRem, penPos)
	task.wait(0.15)
	if fillRem then pcall(fillRem.FireServer, fillRem) end
	task.wait(0.15)
	UpdatePenStatus("Placed " .. best.K .. " (" .. FormatShortNumber(best.V) .. "/s)")
	return true, "Placed " .. best.K
end

local function StartAutoPlaceLoop()
	SpawnLoop("PenLoopId", function() return Settings.AutoPlaceBest end, 2.5, function()
		RunAutoPlaceBestOnce()
		return 2.5
	end)
end

--// Sell Filter (verkauft NUR aus Inventar S="store", NIEMALS S="pen")
local function UpdateSellStatus(extra)
	if not State.SellStatusParagraph then return end
	local thresh = ParseShortNumber(Settings.SellBelowText)
	local threshStr = "Ungültig (z.B. 500M)"
	if thresh then
		threshStr = (thresh < 1e12) and (FormatShortNumber(thresh) .. " (" .. string.format("%.0f", thresh) .. ")") or FormatShortNumber(thresh)
	end
	pcall(State.SellStatusParagraph.Set, State.SellStatusParagraph, {
		Title = "Sell Filter Status",
		Text = "Limit: < " .. threshStr .. "\nSession Sold: " .. tostring(State.TotalSold) .. (extra and ("\n" .. extra) or "")
	})
end

local function RunSellFilterOnce()
	if State.IsUnloaded or not Remotes then return 0, "Remotes not found" end
	local thresh = ParseShortNumber(Settings.SellBelowText)
	if not thresh or thresh <= 0 then UpdateSellStatus("Bitte gültigen Wert eingeben (z.B. 500M)"); return 0, "Invalid limit" end

	local sellBeast = Remotes:FindFirstChild("SellBeast")
	local sellAlt = Remotes:FindFirstChild("Sell")
	if not (sellBeast or sellAlt) then return 0, "Sell remote missing" end

	local toSell = {}
	for _, b in pairs(GetLiveBeasts()) do
		if type(b) == "table" and b.Id ~= nil then
			-- ABSOLUTE SICHERHEIT: Nur "store" (Inventar), NIEMALS "pen", gelockt oder PEN-markiert!
			if b.S == "store" and not b.L and not b.Locked and not IsCardMarkedInPen(b.Id) then
				local val = tonumber(b.V)
				if val and val < thresh then
					table.insert(toSell, { Id = tostring(b.Id), RawId = b.Id, K = tostring(b.K or "Beast"), V = val })
				end
			end
		end
	end

	if #toSell == 0 then UpdateSellStatus("Keine Inventar-Tiere unter Limit"); return 0, "None below limit" end
	local sold = 0
	for _, item in ipairs(toSell) do
		if State.IsUnloaded then break end
		local ok, res = false, false
		if sellBeast and sellBeast:IsA("RemoteFunction") then
			ok, res = pcall(sellBeast.InvokeServer, sellBeast, item.Id)
			if (not ok or res == false) and type(item.RawId) == "number" then
				ok, res = pcall(sellBeast.InvokeServer, sellBeast, item.RawId)
			end
		end
		if (not ok or res == false) and sellAlt and sellAlt:IsA("RemoteFunction") then
			ok, res = pcall(sellAlt.InvokeServer, sellAlt, item.Id)
		end
		if ok and res ~= false then
			sold += 1
			State.TotalSold += 1
		end
		task.wait(0.06)
	end
	UpdateSellStatus("Sold " .. tostring(sold) .. " beasts (< " .. FormatShortNumber(thresh) .. ")")
	return sold, nil
end

local function StartSellFilterLoop()
	SpawnLoop("SellLoopId", function() return Settings.SellFilterEnabled end, 2.0, function()
		local sold = RunSellFilterOnce()
		if sold > 0 and not State.IsUnloaded then Notify("Sell Filter", "trending_up", "Sold " .. sold .. " beasts below limit!") end
		return 2.0
	end)
end

--// Nur 2x-Bubbles beim Training (niemals 100x / Robux)
local function CollectOnly2xBubble()
	if State.IsUnloaded or not Settings.Auto2xBubbles then return false end
	local pgui = LocalPlayer:FindFirstChild("PlayerGui"); if not pgui then return false end
	local tGui = pgui:FindFirstChild("TrainingGui"); if not (tGui and tGui:IsA("ScreenGui") and tGui.Enabled) then return false end
	local dbl = tGui:FindFirstChild("Double"); if not (dbl and dbl:IsA("GuiObject") and dbl.Visible) then return false end
	local lbl = dbl:FindFirstChild("Label")
	local txt = (lbl and (lbl:IsA("TextLabel") or lbl:IsA("TextButton"))) and tostring(lbl.Text or "") or ""
	if string.find(txt, "2x", 1, true) and not string.find(txt, "100x", 1, true) then
		local dr = Remotes and Remotes:FindFirstChild("DoubleRep")
		if dr and dr:IsA("RemoteEvent") then pcall(dr.FireServer, dr) end
		return true
	end
	return false
end

local function Start2xBubbleLoop()
	SpawnLoop("BubbleLoopId", function() return Settings.Auto2xBubbles end, 0.45, function()
		return CollectOnly2xBubble() and 0.35 or 0.45
	end)
end

--// Instant Fish
local function DoInstantCatchOnce()
	if State.IsUnloaded or not Remotes then return false, "Remotes not found" end
	if LocalPlayer.GameplayPaused then return false, "Cooldown" end
	local castBegin, castRemote, claimRemote, castEnd = Remotes:FindFirstChild("CastBegin"), Remotes:FindFirstChild("Cast"), Remotes:FindFirstChild("ClaimCatch"), Remotes:FindFirstChild("CastEnd")
	if not (castBegin and castRemote and claimRemote) then return false, "Fishing remotes missing" end

	SetCastGuiBlocked(true)
	if not TeleportToCastSpot(false) then return false, "Cooldown" end
	if State.IsUnloaded or LocalPlayer.GameplayPaused then return false, "Cooldown" end
	local okB, began = pcall(castBegin.InvokeServer, castBegin); if not okB or not began then return false, "Cooldown" end
	local okC, res = pcall(castRemote.InvokeServer, castRemote, 25)
	if not okC or type(res) ~= "table" then if castEnd then pcall(castEnd.FireServer, castEnd) end; return false, "Cast failed" end

	local catchId, claimed = res.Id or res.id, false
	if catchId ~= nil then local okCl, clRes = pcall(claimRemote.InvokeServer, claimRemote, catchId); claimed = okCl and (clRes == true) end
	if not claimed then local okCl0, clRes0 = pcall(claimRemote.InvokeServer, claimRemote); claimed = okCl0 and (clRes0 == true) end
	if not claimed and castEnd then pcall(castEnd.FireServer, castEnd) end
	SetCastGuiBlocked(true)

	if claimed then
		State.TotalCatches += 1
		local summary = ((type(res.Size) == "string" and res.Size ~= "") and (res.Size .. " ") or "") .. tostring(res.Name or "Fish") .. ((type(res.Mutation) == "string" and res.Mutation ~= "") and (" [" .. res.Mutation .. "]") or "") .. (tostring(res.Rarity or "") ~= "" and (" (" .. tostring(res.Rarity) .. ")") or "")
		if State.FishStatusParagraph then
			pcall(State.FishStatusParagraph.Set, State.FishStatusParagraph, { Title = "Last Catch", Text = summary .. "\nSession: " .. tostring(State.TotalCatches) .. "  |  Total Caught: " .. tostring(LocalPlayer:GetAttribute("Caught") or State.TotalCatches) })
		end
		if Settings.CatchNotify then Notify("Caught!", "autorenew", summary) end
		if Settings.AutoPlaceBest then task.spawn(RunAutoPlaceBestOnce) end
		if Settings.SellFilterEnabled then task.delay(0.25, RunSellFilterOnce) end
		if Settings.AutoRefillBait or Settings.AutoEquipBait then task.spawn(RunBaitManagerStep) end
		if Settings.AutoClaimIndex then task.delay(0.2, RunAutoIndexClaimOnce) end
		return true, summary
	end
	return false, "Claim failed"
end

local function SetFarmStatus(txt) if State.FarmStatusParagraph then pcall(State.FarmStatusParagraph.Set, State.FarmStatusParagraph, { Title = "Auto Farm", Text = txt }) end end
local function StopTrainingNow() if Remotes and Remotes:FindFirstChild("StopTraining") then pcall(function() Remotes.StopTraining:FireServer() end) end end

local function StartInstantFishLoop()
	SetCastGuiBlocked(true)
	SpawnLoop("FishLoopId", function() return Settings.InstantFish and not Settings.AutoFarm end, function() return Settings.CastDelay end, function()
		local ok, reason = DoInstantCatchOnce()
		if not ok and reason == "Cooldown" then return 0.35 end
		return Settings.CastDelay
	end)
end

local function StartAutoFarmLoop()
	State.FarmLoopId += 1; local myId = State.FarmLoopId; SetCastGuiBlocked(true)
	task.spawn(function()
		while not State.IsUnloaded and Settings.AutoFarm and State.FarmLoopId == myId do
			local catchesGoal, catchesDone = math.max(1, math.floor(Settings.CatchesBeforeTraining)), 0
			SetFarmStatus(string.format("Fishing (0 / %d)", catchesGoal))
			while not State.IsUnloaded and Settings.AutoFarm and State.FarmLoopId == myId and catchesDone < catchesGoal do
				local ok, reason = DoInstantCatchOnce()
				if ok then catchesDone += 1; SetFarmStatus(string.format("Fishing (%d / %d)", catchesDone, catchesGoal)); task.wait(math.max(0.05, Settings.CastDelay))
				elseif reason == "Cooldown" then task.wait(0.35)
				else task.wait(0.4) end
			end
			if State.IsUnloaded or not Settings.AutoFarm or State.FarmLoopId ~= myId then break end
			local trainSec = math.max(1, math.floor(Settings.TrainForSeconds))
			local _, barObj = TeleportToMyBar(); task.wait(0.2)
			if Remotes and Remotes:FindFirstChild("StartTraining") then pcall(function() Remotes.StartTraining:FireServer(barObj) end) end
			local endAt = os.clock() + trainSec
			while not State.IsUnloaded and Settings.AutoFarm and State.FarmLoopId == myId and os.clock() < endAt do
				SetFarmStatus(string.format("Training at Bar (%ds left)", math.max(0, math.ceil(endAt - os.clock()))))
				CollectOnly2xBubble()
				task.wait(0.45)
			end
			StopTrainingNow(); task.wait(0.2)
		end
		StopTrainingNow()
		if not State.IsUnloaded then SetFarmStatus("Off"); SetCastGuiBlocked(Settings.InstantFish); if not Settings.InstantFish then DestroyCastPlatform() end end
	end)
end

local function SellAllUnlockedNow()
	if State.IsUnloaded or not Remotes then return false, "Remotes not found" end
	local sellAll = Remotes:FindFirstChild("SellAll"); if not sellAll or not sellAll:IsA("RemoteFunction") then return false, "SellAll not found" end
	local ok, r1, r2 = pcall(sellAll.InvokeServer, sellAll); if not ok then return false, tostring(r1) end
	local msg = (r1 == true) and "Sold all unlocked inventory fish!" or (type(r2) == "string" and r2 or (type(r1) == "string" and r1 or "Sell executed"))
	UpdateSellStatus(msg)
	return r1 ~= false, msg
end

--// 6. THEME & STYLE
Style = {
	HookedHomeObjs = setmetatable({}, { __mode = "k" }), HookedBindLabels = setmetatable({}, { __mode = "k" }),
	HookedDiscordBtns = setmetatable({}, { __mode = "k" }), HookedCloseBtns = setmetatable({}, { __mode = "k" }),
	BindBoxOriginals = setmetatable({}, { __mode = "k" }), StyledColorObjs = setmetatable({}, { __mode = "k" }),
	StyledGradients = setmetatable({}, { __mode = "k" }), IsRepositioningFriends = false, SavedFriendsTargetY = nil,
	LogoCheckStarted = false, LogoAppliedToButton = false, HomeHooksDone = false, CloseBtnDone = false,
	LunaRootGui = nil, LunaMainFrame = nil, OrigMainSize = nil, IsMenuHidden = false, NotifyGui = nil, NotifyHolder = nil,
	HiddenMenuObjects = {}, LastMenuBindChange = 0, MenuToggleConn = nil, AcrylicEffects = {}, AcrylicParts = {},
	AcrylicOrigEnabled = setmetatable({}, { __mode = "k" }), AcrylicOrigTrans = setmetatable({}, { __mode = "k" }), AcrylicEnforceConn = nil,
	SectionTitles = { ["Auto Fish"] = true, ["Auto Farm"] = true, ["Auto Pen"] = true, ["Sell Filter"] = true, ["Manual"] = true, ["Bait Manager"] = true, ["Auto Index"] = true, ["Keybinds"] = true, ["Configurations"] = true, ["Script"] = true },
	ButtonBadgeConfig = {
		["Unload Script"] = { text = "Exit", isDanger = true }, ["Place Best Now"] = { text = "Run", isDanger = false },
		["Sell Below Limit Now"] = { text = "Sell", isDanger = false }, ["Sell All Unlocked Now"] = { text = "All", isDanger = true },
		["Buy to Target Now"] = { text = "Buy", isDanger = false }, ["Equip Selected Bait"] = { text = "Equip", isDanger = false }, ["Refresh Bait List"] = { text = "Sync", isDanger = false },
		["Claim Ready Index Now"] = { text = "Claim", isDanger = false },
		["Teleport to Cast Spot"] = { text = "TP", isDanger = false }, ["Teleport to Your Bar"] = { text = "TP", isDanger = false },
		["Unstuck Camera"] = { text = "Fix", isDanger = false }, ["Save / Overwrite Config"] = { text = "Save", isDanger = false },
		["Load Config"] = { text = "Load", isDanger = false }, ["Set as Autoload"] = { text = "Auto", isDanger = false },
		["Clear Autoload"] = { text = "Off", isDanger = false }, ["Delete Config"] = { text = "Del", isDanger = true }
	},
	ThemeColors = { BgDeep = Color3.fromRGB(13, 16, 22), BgMid = Color3.fromRGB(19, 24, 33), BgCard = Color3.fromRGB(26, 32, 43), Stroke = Color3.fromRGB(50, 62, 78), Accent = Color3.fromRGB(88, 222, 158), TextMain = Color3.fromRGB(238, 244, 248) }
}
do
	local okM, fM = pcall(Font.new, "rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Medium)
	local okS, fS = pcall(Font.new, "rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)
	local okB, fB = pcall(Font.new, "rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold)
	Style.MontserratMedium = okM and fM or nil; Style.MontserratSemi = okS and fS or nil; Style.MontserratBold = okB and fB or nil
end

function Style.SafeGetChildren(inst) local ok, res = pcall(inst.GetChildren, inst); return (ok and type(res) == "table") and res or {} end
function Style.SafeGetDescendants(inst)
	local ok, res = pcall(inst.GetDescendants, inst); if ok and type(res) == "table" then return res end
	local out = {}; local function walk(n, d) if d > 12 then return end; for _, c in ipairs(Style.SafeGetChildren(n)) do table.insert(out, c); walk(c, d + 1) end end
	walk(inst, 0); return out
end
function Style.CollectLunaAcrylic()
	for _, obj in ipairs(Style.SafeGetChildren(Lighting)) do if not PreLunaSnapshot.Lighting[obj] and (obj:IsA("DepthOfFieldEffect") or obj:IsA("BlurEffect")) then Style.AcrylicEffects[obj] = true end end
	local cam = workspace.CurrentCamera
	if cam then
		for _, obj in ipairs(Style.SafeGetChildren(cam)) do
			if not PreLunaSnapshot.Camera[obj] then
				if obj:IsA("BasePart") and (obj.Material == Enum.Material.Glass or obj.Transparency >= 0.8) then Style.AcrylicParts[obj] = true
				elseif obj:IsA("Folder") or obj:IsA("Model") then
					for _, desc in ipairs(Style.SafeGetDescendants(obj)) do if desc:IsA("BasePart") and (desc.Material == Enum.Material.Glass or desc.Transparency >= 0.8) then Style.AcrylicParts[desc] = true end end
				end
			end
		end
	end
end
function Style.SetAcrylicVisible(show)
	Style.CollectLunaAcrylic()
	if not show then
		for eff in pairs(Style.AcrylicEffects) do if eff and eff.Parent then if Style.AcrylicOrigEnabled[eff] == nil then Style.AcrylicOrigEnabled[eff] = eff.Enabled end; pcall(function() eff.Enabled = false end) end end
		for part in pairs(Style.AcrylicParts) do if part and part.Parent then if Style.AcrylicOrigTrans[part] == nil then Style.AcrylicOrigTrans[part] = part.Transparency end; pcall(function() part.LocalTransparencyModifier = 1; part.Transparency = 1 end) end end
		if not Style.AcrylicEnforceConn then
			Style.AcrylicEnforceConn = RunService.RenderStepped:Connect(function()
				if State.IsUnloaded or not Style.IsMenuHidden then if Style.AcrylicEnforceConn then Style.AcrylicEnforceConn:Disconnect(); Style.AcrylicEnforceConn = nil end; return end
				for eff in pairs(Style.AcrylicEffects) do if eff and eff.Parent and eff.Enabled then eff.Enabled = false end end
				for part in pairs(Style.AcrylicParts) do if part and part.Parent then if part.LocalTransparencyModifier ~= 1 then part.LocalTransparencyModifier = 1 end; if part.Transparency ~= 1 then part.Transparency = 1 end end end
			end)
		end
	else
		if Style.AcrylicEnforceConn then pcall(Style.AcrylicEnforceConn.Disconnect, Style.AcrylicEnforceConn); Style.AcrylicEnforceConn = nil end
		for eff in pairs(Style.AcrylicEffects) do if eff and eff.Parent then local orig = Style.AcrylicOrigEnabled[eff]; pcall(function() eff.Enabled = (orig ~= nil) and orig or true end) end end
		for part in pairs(Style.AcrylicParts) do if part and part.Parent then local origT = Style.AcrylicOrigTrans[part]; pcall(function() part.LocalTransparencyModifier = 0; if origT ~= nil then part.Transparency = origT end end) end end
	end
end
function Style.ResolveRootFromLeaf(leaf)
	local cur, lastValid = leaf, leaf
	while cur do
		local parent = nil; pcall(function() parent = cur.Parent end); if not parent then break end
		local okType, isSG = pcall(cur.IsA, cur, "ScreenGui"); local okName, nm = pcall(function() return cur.Name end)
		if okType and isSG and okName and nm ~= "RobloxGui" then return cur end
		local okPName, pnm = pcall(function() return parent.Name end)
		if parent == CoreGui or parent == game or (okPName and pnm == "RobloxGui") or (okPName and pnm == "PlayerGui") then return cur end
		local okGuiObj, isGuiObj = pcall(cur.IsA, cur, "GuiObject"); if okGuiObj and isGuiObj then lastValid = cur end; cur = parent
	end
	return lastValid
end
function Style.FindRootGuiInTables(tablesToCheck)
	local visited = {}
	local function scanTbl(tbl, depth)
		if type(tbl) ~= "table" or visited[tbl] or depth > 4 then return nil end; visited[tbl] = true
		for _, v in pairs(tbl) do
			if typeof(v) == "Instance" then local okR, r = pcall(Style.ResolveRootFromLeaf, v); if okR and r then return r end
			elseif type(v) == "table" then local f = scanTbl(v, depth + 1); if f then return f end end
		end
	end
	for _, t in ipairs(tablesToCheck) do local f = scanTbl(t, 0); if f then return f end end
end
function Style.ScanContainerRecursive(inst, seen, depth)
	if not inst or seen[inst] or depth > 6 then return nil end; seen[inst] = true
	local okL, isL = pcall(function() return inst:IsA("TextLabel") or inst:IsA("TextButton") end)
	if okL and isL then
		local okT, txt = pcall(function() return inst.Text end)
		if okT and type(txt) == "string" and (txt == SCRIPT_NAME or txt == "Status: Ready" or string.find(txt, SCRIPT_NAME, 1, true) or string.find(string.lower(txt), "seem to support", 1, true)) then return Style.ResolveRootFromLeaf(inst) end
	end
	for _, child in ipairs(Style.SafeGetChildren(inst)) do local f = Style.ScanContainerRecursive(child, seen, depth + 1); if f then return f end end
end
function Style.FindLunaGui(refTables)
	if refTables then local ft = Style.FindRootGuiInTables(refTables); if ft then return ft end end
	local seen = {}
	for _, getter in ipairs({ gethui, gethiddenui }) do
		if type(getter) == "function" then local ok, hui = pcall(getter); if ok and hui then local f = Style.ScanContainerRecursive(hui, seen, 0); if f then return f end end end
	end
	local fc = Style.ScanContainerRecursive(CoreGui, seen, 0); if fc then return fc end
	local pgui = LocalPlayer:FindFirstChild("PlayerGui"); return pgui and Style.ScanContainerRecursive(pgui, seen, 0) or nil
end
function Style.ResolveLogoCandidates()
	local raw = tostring(SCRIPT_LOGO_ID or ""):gsub("^%s+", ""):gsub("%s+$", ""); if raw == "" then return {}, false end
	local digits = raw:gsub("rbxassetid://", ""):match("%d+")
	if digits then return { "rbxassetid://" .. digits, "http://www.roblox.com/asset/?id=" .. digits, "rbxthumb://type=Asset&id=" .. digits .. "&w=150&h=150" }, true end
	return {}, false
end
function Style.FindTopBarTitleLabel(targetGui)
	local subs, titles = {}, {}
	for _, d in ipairs(Style.SafeGetDescendants(targetGui)) do
		if d:IsA("TextLabel") and d.Visible and d.TextTransparency < 0.8 and d.AbsoluteSize.Y > 0 then
			if d.Text == SCRIPT_SUBTITLE then table.insert(subs, d) elseif d.Text == SCRIPT_NAME then table.insert(titles, d) end
		end
	end
	for _, sub in ipairs(subs) do local sy = sub.AbsolutePosition.Y + sub.AbsoluteSize.Y * 0.5; for _, ttl in ipairs(titles) do if math.abs((ttl.AbsolutePosition.Y + ttl.AbsoluteSize.Y * 0.5) - sy) <= 14 then return ttl end end end
	table.sort(titles, function(a, b) return a.AbsolutePosition.Y < b.AbsolutePosition.Y end); return titles[1]
end
function Style.ResolveLunaMainFrame(targetGui)
	if not targetGui then return nil end
	if Style.LunaMainFrame and Style.LunaMainFrame.Parent then
		if not Style.OrigMainSize and Style.LunaMainFrame.AbsoluteSize.X >= 350 and Style.LunaMainFrame.AbsoluteSize.Y >= 200 then Style.OrigMainSize = Style.LunaMainFrame.Size end
		return Style.LunaMainFrame
	end
	local tl = Style.FindTopBarTitleLabel(targetGui)
	if tl then
		local cur, found = tl, nil
		while cur.Parent and cur.Parent:IsA("GuiObject") do cur = cur.Parent; if cur.AbsoluteSize.X >= 350 and cur.AbsoluteSize.X <= 1050 and cur.AbsoluteSize.Y >= 200 and cur.AbsoluteSize.Y <= 900 then found = cur end end
		if found then Style.LunaMainFrame = found; if not Style.OrigMainSize then Style.OrigMainSize = found.Size end; return found end
	end
end
function Style.HookCloseButton(targetGui)
	if State.IsUnloaded or not targetGui or Style.CloseBtnDone then return end
	local mf, tl = Style.ResolveLunaMainFrame(targetGui), Style.FindTopBarTitleLabel(targetGui); if not (mf and tl) then return end
	local winRight, cy0, rightBtns = mf.AbsolutePosition.X + mf.AbsoluteSize.X, tl.AbsolutePosition.Y + tl.AbsoluteSize.Y * 0.5, {}
	for _, d in ipairs(Style.SafeGetDescendants(mf)) do
		if d:IsA("GuiButton") and d.Visible and d.Name ~= "SixLogoZoom" then
			local sz, pos = d.AbsoluteSize, d.AbsolutePosition; local cx, cy = pos.X + sz.X * 0.5, pos.Y + sz.Y * 0.5
			if cx >= (winRight - 85) and cx <= (winRight + 4) and math.abs(cy - cy0) <= 24 and sz.X >= 10 and sz.X <= 48 and sz.Y >= 10 and sz.Y <= 48 then table.insert(rightBtns, { btn = d, cx = cx }) end
		end
	end
	if #rightBtns == 0 then return end; table.sort(rightBtns, function(a, b) return a.cx > b.cx end)
	local closeBtn = rightBtns[1].btn; Style.CloseBtnDone = true; if not closeBtn or Style.HookedCloseBtns[closeBtn] then return end; Style.HookedCloseBtns[closeBtn] = true
	if type(getconnections) == "function" then
		pcall(function() for _, c in ipairs(getconnections(closeBtn.MouseButton1Click)) do pcall(c.Disable, c) end; for _, c in ipairs(getconnections(closeBtn.Activated)) do pcall(c.Disable, c) end end)
		closeBtn.MouseButton1Click:Connect(function() if not State.IsUnloaded then Style.ToggleMenuVisibility() end end)
	end
end
function Style.ToggleMenuVisibility()
	if State.IsUnloaded then return end
	local gui = Style.LunaRootGui or Style.FindLunaGui({ State.Window, State.StatusLabel }); if not gui then return end; Style.LunaRootGui = gui
	local mf = Style.ResolveLunaMainFrame(gui)
	local isOpen = ((not gui:IsA("ScreenGui")) or gui.Enabled) and ((not mf) or (mf.Visible and mf.AbsoluteSize.X >= 150)) and (not Style.IsMenuHidden)
	if isOpen then
		Style.IsMenuHidden = true; Style.SetAcrylicVisible(false); table.clear(Style.HiddenMenuObjects)
		if gui:IsA("ScreenGui") then
			for _, c in ipairs(Style.SafeGetChildren(gui)) do if c:IsA("GuiObject") and c.Visible and not string.find(string.lower(c.Name), "notif") then c.Visible = false; table.insert(Style.HiddenMenuObjects, c) end end
			if mf and mf.Visible then mf.Visible = false; table.insert(Style.HiddenMenuObjects, mf) end
			if #Style.HiddenMenuObjects == 0 then gui.Enabled = false end
		elseif gui:IsA("GuiObject") then gui.Visible = false end
	else
		Style.IsMenuHidden = false
		if gui:IsA("ScreenGui") then gui.Enabled = true elseif gui:IsA("GuiObject") then gui.Visible = true end
		for _, obj in ipairs(Style.HiddenMenuObjects) do if obj and obj.Parent then pcall(function() obj.Visible = true end) end end; table.clear(Style.HiddenMenuObjects)
		if mf then
			if Style.OrigMainSize and mf.AbsoluteSize.X < 250 then mf.Size = Style.OrigMainSize end; mf.Visible = true
			local cur = mf.Parent; while cur and cur ~= gui do if cur:IsA("GuiObject") then cur.Visible = true end; cur = cur.Parent end
		end
		Style.SetAcrylicVisible(true)
	end
end
function Style.ApplyLogoToMenuButton(targetGui)
	if State.IsUnloaded or not targetGui or Style.LogoAppliedToButton or Style.LogoCheckStarted then return end
	local directLogo, tl = targetGui:FindFirstChild("Logo", true), Style.FindTopBarTitleLabel(targetGui)
	if not (directLogo and directLogo:IsA("ImageButton")) and not tl then return end; Style.LogoCheckStarted = true
	task.spawn(function()
		local candidates, isRobloxId = Style.ResolveLogoCandidates()
		if State.IsUnloaded or not targetGui.Parent or #candidates == 0 then Style.LogoCheckStarted = false; return end
		local mf, targetBtn = Style.ResolveLunaMainFrame(targetGui), nil
		if directLogo and (directLogo:IsA("ImageButton") or directLogo:IsA("ImageLabel")) and directLogo.AbsoluteSize.X >= 12 and directLogo.AbsoluteSize.X <= 64 then targetBtn = directLogo
		elseif tl then
			local sr = mf or tl
			local winLeft, cy0, bestArea = (sr ~= tl) and sr.AbsolutePosition.X or (tl.AbsolutePosition.X - 80), tl.AbsolutePosition.Y + tl.AbsoluteSize.Y * 0.5, math.huge
			for _, d in ipairs(Style.SafeGetDescendants(sr)) do
				if d:IsA("GuiObject") and d.Visible and d ~= tl and d.Name ~= "SixLogoZoom" and not ((d:IsA("TextLabel") or d:IsA("TextButton")) and (d.Text == SCRIPT_NAME or d.Text == SCRIPT_SUBTITLE)) then
					local sz, pos = d.AbsoluteSize, d.AbsolutePosition; local cx, cy = pos.X + sz.X * 0.5, pos.Y + sz.Y * 0.5
					if cx >= winLeft and cx <= (winLeft + 80) and math.abs(cy - cy0) <= 24 and sz.X >= 10 and sz.X <= 64 and sz.Y >= 10 and sz.Y <= 64 and (d:IsA("GuiButton") or d:IsA("ImageLabel")) and (sz.X * sz.Y) < bestArea then
						bestArea = sz.X * sz.Y; targetBtn = d
					end
				end
			end
		end
		if not targetBtn then return end; Style.LogoAppliedToButton = true
		local px, zs = math.clamp(LOGO_SIZE, 24, 60), math.clamp(LOGO_ZOOM, 1.0, 2.2)
		local origPos, dw, dh, ap = targetBtn.Position, px - targetBtn.AbsoluteSize.X, px - targetBtn.AbsoluteSize.Y, targetBtn.AnchorPoint
		local newSize = UDim2.new(0, px, 0, px)
		local newPos = UDim2.new(origPos.X.Scale, origPos.X.Offset - math.round(dw * (0.5 - ap.X)), origPos.Y.Scale, origPos.Y.Offset - math.round(dh * (0.5 - ap.Y)))
		local zoomImg = targetBtn:FindFirstChild("SixLogoZoom") or Instance.new("ImageLabel", targetBtn)
		zoomImg.Name = "SixLogoZoom"; zoomImg.BackgroundTransparency = 1; zoomImg.AnchorPoint = Vector2.new(0.5, 0.5); zoomImg.Position = UDim2.fromScale(0.5, 0.5)
		zoomImg.Size = UDim2.fromScale(zs, zs); zoomImg.Active = false; zoomImg.Selectable = false; zoomImg.ZIndex = targetBtn.ZIndex + 2
		local activeAsset, updating = candidates[1], false
		local function apply()
			if updating or State.IsUnloaded or not targetBtn.Parent or not zoomImg.Parent then return end; updating = true
			pcall(function()
				local vis = (not Style.IsMenuHidden) and targetBtn.Visible and ((not mf) or (mf.Visible and mf.AbsoluteSize.X >= 250 and mf.AbsoluteSize.Y >= 30))
				zoomImg.Visible = vis; if not vis then return end
				targetBtn.Size = newSize; targetBtn.Position = newPos; targetBtn.ClipsDescendants = true
				if targetBtn:IsA("ImageButton") or targetBtn:IsA("ImageLabel") then targetBtn.Image = ""; targetBtn.ImageTransparency = 1 elseif targetBtn:IsA("TextButton") then targetBtn.Text = "" end
				zoomImg.Image = activeAsset; zoomImg.ImageColor3 = Color3.new(1, 1, 1); zoomImg.ImageTransparency = 0; zoomImg.ScaleType = Enum.ScaleType.Fit; zoomImg.Size = UDim2.fromScale(zs, zs)
			end)
			updating = false
		end
		apply()
		if not Style.HookedHomeObjs[targetBtn] then
			Style.HookedHomeObjs[targetBtn] = true; targetBtn:GetPropertyChangedSignal("Size"):Connect(apply); targetBtn:GetPropertyChangedSignal("Visible"):Connect(apply)
			if mf then mf:GetPropertyChangedSignal("Visible"):Connect(apply); mf:GetPropertyChangedSignal("AbsoluteSize"):Connect(apply) end
		end
		if isRobloxId then
			for _, a in ipairs(candidates) do
				if State.IsUnloaded then return end; activeAsset = a; apply(); pcall(ContentProvider.PreloadAsync, ContentProvider, { zoomImg })
				for _ = 1, 15 do if zoomImg.IsLoaded or State.IsUnloaded then break end; task.wait(0.1) end; if zoomImg.IsLoaded then return end
			end
		end
	end)
end
function Style.ContainerHasAnyKeyword(c, ex, kws)
	for _, d in ipairs(Style.SafeGetDescendants(c)) do if d:IsA("TextLabel") and (not ex or (d ~= ex and not d:IsDescendantOf(ex))) then local t = string.lower(d.Text or ""); for _, k in ipairs(kws) do if string.find(t, k, 1, true) then return true end end end end; return false
end
function Style.ResolveDashboardCard(lbl, kws)
	local cur = lbl.Parent; while cur and cur.Parent and cur.Parent:IsA("GuiObject") do local p = cur.Parent; if string.lower(p.Name) == "dashboard" or Style.ContainerHasAnyKeyword(p, cur, kws) then return cur end; cur = p end
end
function Style.PositionFriendsCentered(f, yS)
	if not (f and f:IsA("GuiObject")) or f:IsA("TextLabel") or f:IsA("TextButton") then return end
	local p = f.Parent; local ll = p and p:FindFirstChildWhichIsA("UIListLayout")
	if ll and not Style.ContainerHasAnyKeyword(p, f, { "hello,", "information on the session", "tap to join the discord" }) then ll.VerticalAlignment = Enum.VerticalAlignment.Center; return end
	Style.IsRepositioningFriends = true
	f.AnchorPoint = Vector2.new(f.AnchorPoint.X, 0.5); f.Position = UDim2.new(f.Position.X.Scale >= 0.4 and f.Position.X.Scale or 0.53, f.Position.X.Scale >= 0.4 and f.Position.X.Offset or 0, yS or Style.SavedFriendsTargetY or 0.58, 0)
	Style.IsRepositioningFriends = false
end
function Style.StyleDashboardCardGradient(card, c1, c2)
	if not card then return end
	for _, d in ipairs(Style.SafeGetDescendants(card)) do if d:IsA("UIGradient") and not Style.StyledGradients[d] then Style.StyledGradients[d] = true; pcall(function() d.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, c1), ColorSequenceKeypoint.new(1, c2) }); d.Rotation = 135 end) end end
	local s = card:FindFirstChildWhichIsA("UIStroke"); if s then pcall(function() s.Color = Style.ThemeColors.Stroke; s.Transparency = 0.4 end) end
end
function Style.HookDiscordCardClick(dc)
	if not dc then return end; local ts = {}; if dc:IsA("GuiButton") then table.insert(ts, dc) end
	for _, d in ipairs(Style.SafeGetDescendants(dc)) do if d:IsA("GuiButton") then table.insert(ts, d) end end
	for _, b in ipairs(ts) do if not Style.HookedDiscordBtns[b] then Style.HookedDiscordBtns[b] = true; b.MouseButton1Click:Connect(function() if not State.IsUnloaded and CleanDiscordCode ~= "" and CleanDiscordCode ~= "1234" then PromptDiscordInvite(CleanDiscordCode); Notify("Discord", "open_in_new", "Discord-Einladung geöffnet & Link kopiert!") end end) end end
end
function Style.CleanHomeLayout(targetGui)
	if State.IsUnloaded or not targetGui or Style.HomeHooksDone then return end
	local exC, frC, svC, dcC, dash = nil, nil, nil, nil, nil
	for _, d in ipairs(Style.SafeGetDescendants(targetGui)) do if d:IsA("GuiObject") and string.lower(d.Name) == "dashboard" then dash = d; break end end
	local sc = dash or targetGui
	if dash then for _, d in ipairs(Style.SafeGetDescendants(dash)) do if d:IsA("GuiObject") and not (d:IsA("TextLabel") or d:IsA("TextButton")) then if d.Name == "Client" then exC = d elseif d.Name == "Friends" then frC = d elseif d.Name == "Server" then svC = d elseif d.Name == "Discord" then dcC = d end end end end
	for _, d in ipairs(Style.SafeGetDescendants(sc)) do
		if d:IsA("TextLabel") then
			local txt = string.lower(d.Text or "")
			if not exC and string.find(txt, "seem to support", 1, true) then exC = Style.ResolveDashboardCard(d, { "find out what your friends", "tap to join the discord", "information on the session", "hello," })
			elseif not frC and string.find(txt, "what your friends are currently", 1, true) then frC = Style.ResolveDashboardCard(d, { "seem to support", "tap to join the discord", "information on the session", "hello," })
			elseif not svC and string.find(txt, "information on the session", 1, true) then svC = Style.ResolveDashboardCard(d, { "seem to support", "tap to join the discord", "what your friends", "hello," })
			elseif not dcC and string.find(txt, "tap to join the discord", 1, true) then dcC = Style.ResolveDashboardCard(d, { "seem to support", "information on the session", "what your friends", "hello," }) end
		end
	end
	Style.StyleDashboardCardGradient(svC, Color3.fromRGB(16, 46, 36), Color3.fromRGB(15, 19, 26)); Style.StyleDashboardCardGradient(frC, Color3.fromRGB(18, 38, 46), Color3.fromRGB(15, 19, 26)); Style.StyleDashboardCardGradient(dcC, Color3.fromRGB(28, 36, 66), Color3.fromRGB(15, 19, 26))
	Style.HookDiscordCardClick(dcC)
	if not Style.SavedFriendsTargetY and exC and frC and frC.Parent and exC.Visible and frC.Parent.AbsoluteSize.Y > 50 then
		Style.SavedFriendsTargetY = math.clamp((((exC.AbsolutePosition.Y + frC.AbsolutePosition.Y + frC.AbsoluteSize.Y) * 0.5) - frC.Parent.AbsolutePosition.Y) / frC.Parent.AbsoluteSize.Y, 0.35, 0.72)
	end
	if exC and exC:IsA("GuiObject") and not exC:IsA("TextLabel") then exC.Visible = false; if not Style.HookedHomeObjs[exC] then Style.HookedHomeObjs[exC] = true; exC:GetPropertyChangedSignal("Visible"):Connect(function() if not State.IsUnloaded and exC.Visible then exC.Visible = false end end) end end
	if frC and frC:IsA("GuiObject") and not frC:IsA("TextLabel") then Style.PositionFriendsCentered(frC, Style.SavedFriendsTargetY) end
	if exC and frC and dcC then Style.HomeHooksDone = true end
end
function Style.ReplaceButtonFingerprintBadge(tl)
	local cfg = Style.ButtonBadgeConfig[tl.Text]; if not cfg then return end
	local row, okP = tl.Parent, false
	while row and row.Parent and row.Parent:IsA("GuiObject") do if row.Parent:FindFirstChildWhichIsA("UIListLayout") then okP = true; break end; row = row.Parent end
	if not okP or not (row and row:IsA("GuiObject")) or row:IsA("ScrollingFrame") or row.AbsoluteSize.Y <= 0 or row.AbsoluteSize.Y > 85 then return end
	for _, d in ipairs(Style.SafeGetDescendants(row)) do if d:IsA("ImageLabel") and (d.AbsoluteSize.X <= 40 and d.AbsoluteSize.Y <= 40) then d.Visible = false; d.ImageTransparency = 1 end end
	if row:FindFirstChild("ActionBadge") then return end
	local b = Instance.new("TextLabel", row); b.Name = "ActionBadge"; b.Active = false; b.Selectable = false; b.AnchorPoint = Vector2.new(1, 0.5)
	b.Position = UDim2.new(1, -10, 0.5, 0); b.Size = UDim2.new(0, 44, 0, 22); b.Text = cfg.text; b.TextSize = 11; b.BorderSizePixel = 0; b.ZIndex = tl.ZIndex + 2
	if Style.MontserratSemi then b.FontFace = Style.MontserratSemi else b.Font = Enum.Font.GothamBold end
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6); local s = Instance.new("UIStroke", b); s.Thickness = 1
	if cfg.isDanger then b.BackgroundColor3 = Color3.fromRGB(48, 24, 28); b.TextColor3 = Color3.fromRGB(244, 162, 168); s.Color = Color3.fromRGB(165, 68, 76); s.Transparency = 0.35
	else b.BackgroundColor3 = Color3.fromRGB(32, 42, 54); b.TextColor3 = Style.ThemeColors.TextMain; s.Color = Style.ThemeColors.Accent; s.Transparency = 0.45 end
end
function Style.FindBindBoxForLabel(obj)
	if obj.BackgroundTransparency < 0.9 or obj:FindFirstChildWhichIsA("UIStroke") then return obj end
	local p = obj.Parent; if p and p:IsA("GuiObject") and ((p.Size.X.Scale == 0 and p.Size.X.Offset > 0 and p.Size.X.Offset < 120) or (p.AbsoluteSize.X > 0 and p.AbsoluteSize.X < 120)) then return p end
end
function Style.UpdateBindNoneAppearance(obj)
	if State.IsUnloaded then return end
	if obj:IsA("TextBox") and string.match(obj.PlaceholderText or "", "^%s*Unknown%s*$") then obj.PlaceholderText = "None" end
	local txt = obj.Text or ""; if string.match(txt, "^%s*Unknown%s*$") then obj.Text = "None"; txt = "None" end
	local isNone, saved = (txt == "None"), Style.BindBoxOriginals[obj]
	if isNone then
		if not saved then local box = Style.FindBindBoxForLabel(obj); saved = { textSize = obj.TextSize, textScaled = obj.TextScaled, box = box, boxSize = box and box.Size or nil, boxPos = box and box.Position or nil }; Style.BindBoxOriginals[obj] = saved end
		obj.TextScaled = false; obj.TextSize = math.max(10, math.min(saved.textSize, 11))
		local box = saved.box; if box and saved.boxSize and saved.boxPos then local curW = box.AbsoluteSize.X; if curW > 0 and curW < 46 then box.Size = UDim2.new(0, 46, saved.boxSize.Y.Scale, saved.boxSize.Y.Offset); box.Position = UDim2.new(saved.boxPos.X.Scale, saved.boxPos.X.Offset - math.round((46 - curW) * (1 - box.AnchorPoint.X)), saved.boxPos.Y.Scale, saved.boxPos.Y.Offset) end end
	elseif saved then obj.TextScaled = saved.textScaled; obj.TextSize = saved.textSize; if saved.box and saved.boxSize and saved.boxPos then saved.box.Size = saved.boxSize; saved.box.Position = saved.boxPos end end
end
function Style.AttachUnbindButtonForLabel(tl)
	local entry = State.UnboundBindEntries[tl.Text]; if not entry then return end
	local row, okP = tl.Parent, false
	while row and row.Parent and row.Parent:IsA("GuiObject") do if row.Parent:FindFirstChildWhichIsA("UIListLayout") then okP = true; break end; row = row.Parent end
	if not okP or not (row and row:IsA("GuiObject")) or row:IsA("ScrollingFrame") or row.AbsoluteSize.Y <= 0 or row.AbsoluteSize.Y > 85 or row:FindFirstChild("UnbindBtn") then return end
	local keyLbl = nil; for _, d in ipairs(Style.SafeGetDescendants(row)) do if (d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox")) and d ~= tl and (d.Text or "") ~= "" and #d.Text <= 16 then keyLbl = d; break end end
	if not keyLbl then return end; local keyBox = Style.FindBindBoxForLabel(keyLbl) or keyLbl; entry.keyLabel = keyLbl
	local btn = Instance.new("TextButton", row); btn.Name = "UnbindBtn"; btn.AnchorPoint = Vector2.new(1, 0.5); btn.Size = UDim2.new(0, 50, 0, 22); btn.Text = "Unbind"; btn.TextSize = 11; btn.BorderSizePixel = 0
	if Style.MontserratSemi then btn.FontFace = Style.MontserratSemi else btn.Font = Enum.Font.GothamMedium end
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6); local st = Instance.new("UIStroke", btn); st.Thickness = 1; entry.unbindBtn = btn
	entry.refreshVisual = function()
		if not btn.Parent then return end
		if entry.isBound then btn.BackgroundColor3 = Color3.fromRGB(38, 48, 62); btn.TextColor3 = Style.ThemeColors.TextMain; btn.TextTransparency = 0; st.Color = Style.ThemeColors.Accent; st.Transparency = 0.45
		else btn.BackgroundColor3 = Color3.fromRGB(22, 27, 36); btn.TextColor3 = Color3.fromRGB(130, 145, 165); btn.TextTransparency = 0.35; st.Color = Style.ThemeColors.Stroke; st.Transparency = 0.65 end
	end
	local function posBtn() if row.Parent and keyBox.Parent and btn.Parent then btn.Position = (row.AbsoluteSize.X > 0 and keyBox.AbsoluteSize.X > 0) and UDim2.new(1, -math.max(58, ((row.AbsolutePosition.X + row.AbsoluteSize.X) - keyBox.AbsolutePosition.X) + 8), 0.5, 0) or UDim2.new(1, -66, 0.5, 0) end end
	entry.refreshVisual(); posBtn()
	keyBox:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() if not State.IsUnloaded then task.defer(posBtn) end end)
	row:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() if not State.IsUnloaded then task.defer(posBtn) end end)
	btn.MouseButton1Click:Connect(function() if not State.IsUnloaded then entry.doUnbind() end end)
end
function Style.ApplyNeutralSurfaceTheme(obj)
	if Style.StyledColorObjs[obj] or obj.Name == "UnbindBtn" or obj.Name == "ActionBadge" or obj.Name == "SixLogoZoom" then return end
	if obj:IsA("UIStroke") then Style.StyledColorObjs[obj] = true; pcall(function() local c = obj.Color; local r, g, b = c.R * 255, c.G * 255, c.B * 255; if math.max(r, g, b) - math.min(r, g, b) <= 30 then obj.Color = Style.ThemeColors.Stroke end end)
	elseif obj:IsA("Frame") or obj:IsA("TextButton") or obj:IsA("ScrollingFrame") or obj:IsA("ImageLabel") then
		Style.StyledColorObjs[obj] = true
		pcall(function()
			if obj.BackgroundTransparency >= 0.92 or (obj.AbsoluteSize.X > 0 and obj.AbsoluteSize.X <= 26 and obj.AbsoluteSize.Y <= 26) then return end
			local c = obj.BackgroundColor3; local r, g, b = c.R * 255, c.G * 255, c.B * 255; local sat, lum = math.max(r, g, b) - math.min(r, g, b), (r + g + b) / 3
			if sat <= 28 and lum <= 95 then obj.BackgroundColor3 = (lum <= 32 and Style.ThemeColors.BgDeep) or (lum <= 52 and Style.ThemeColors.BgMid) or Style.ThemeColors.BgCard end
		end)
	end
end
function Style.ApplyCleanStyle(refTables)
	task.spawn(function()
		local targetGui = nil; for _ = 1, 35 do if State.IsUnloaded then return end; targetGui = Style.FindLunaGui(refTables); if targetGui then break end; task.wait(0.2) end
		if not targetGui then return end; Style.LunaRootGui = targetGui; pcall(Style.ResolveLunaMainFrame, targetGui); pcall(Style.CollectLunaAcrylic)
		local function styleObj(obj)
			Style.ApplyNeutralSurfaceTheme(obj)
			if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
				if obj.Name ~= "UnbindBtn" and obj.Name ~= "ActionBadge" then
					pcall(function()
						local isB = obj.Font == Enum.Font.GothamBold or obj.Font == Enum.Font.GothamBlack or obj.Font == Enum.Font.SourceSansBold or obj.Font == Enum.Font.FredokaOne or obj.Font == Enum.Font.BuilderSansBold or Style.SectionTitles[obj.Text] == true
						if Style.MontserratBold and Style.MontserratMedium then obj.FontFace = isB and Style.MontserratBold or Style.MontserratMedium else obj.Font = isB and Enum.Font.GothamBold or Enum.Font.GothamMedium end
						local txt = obj.Text or ""
						if txt == SCRIPT_NAME then obj.TextColor3 = Style.ThemeColors.TextMain elseif txt == SCRIPT_SUBTITLE then obj.TextColor3 = Style.ThemeColors.Accent elseif Style.SectionTitles[txt] then obj.TextColor3 = Style.ThemeColors.Accent end
					end)
					if obj:IsA("TextLabel") then
						if State.UnboundBindEntries[obj.Text] then pcall(Style.AttachUnbindButtonForLabel, obj) end
						if Style.ButtonBadgeConfig[obj.Text] then pcall(Style.ReplaceButtonFingerprintBadge, obj) end
					end
					local txt = obj.Text or ""
					if obj:IsA("TextBox") or txt == "Unknown" or txt == "None" or (obj.AbsoluteSize.X > 0 and obj.AbsoluteSize.X <= 120 and #txt <= 16) then
						pcall(Style.UpdateBindNoneAppearance, obj)
						if not Style.HookedBindLabels[obj] then Style.HookedBindLabels[obj] = true; obj:GetPropertyChangedSignal("Text"):Connect(function() if not State.IsUnloaded then pcall(Style.UpdateBindNoneAppearance, obj) end end) end
					end
				end
			elseif obj:IsA("UICorner") then pcall(function() if obj.CornerRadius.Offset > 10 then obj.CornerRadius = UDim.new(0, 9) end end) end
		end
		for _, d in ipairs(Style.SafeGetDescendants(targetGui)) do styleObj(d) end
		pcall(Style.CleanHomeLayout, targetGui); pcall(Style.ApplyLogoToMenuButton, targetGui); pcall(Style.HookCloseButton, targetGui)
		for _, sec in ipairs({ 0.3, 0.8, 1.5, 2.5 }) do task.delay(sec, function() if not State.IsUnloaded and not (Style.HomeHooksDone and Style.CloseBtnDone and Style.LogoAppliedToButton) then pcall(Style.ResolveLunaMainFrame, targetGui); pcall(Style.CleanHomeLayout, targetGui); pcall(Style.ApplyLogoToMenuButton, targetGui); pcall(Style.HookCloseButton, targetGui) end end) end
		targetGui.DescendantAdded:Connect(function(d) if not State.IsUnloaded then task.defer(styleObj, d) end end)
	end)
end

--// 7. CUSTOM CONFIG SYSTEM
local Cfg = { INDEX_FILE = "6ix_fish_cfg_index.json", AUTOLOAD_FILE = "6ix_fish_cfg_autoload.txt", TypedConfigName = "", SelectedConfigName = "", StatusParagraph = nil, Dropdown = nil }
function Cfg.SanitizeName(raw) return type(raw) == "string" and raw:gsub("^%s+", ""):gsub("%s+$", ""):gsub("[^%w_%-%s]", ""):gsub("%s+", "_") or "" end
function Cfg.FilePath(name) return "6ix_fish_cfg_" .. Cfg.SanitizeName(name) .. ".json" end
function Cfg.SafeReadText(path)
	if type(readfile) ~= "function" then return nil end
	if type(isfile) == "function" then local okE, ex = pcall(isfile, path); if not okE or not ex then return nil end end
	local okR, data = pcall(readfile, path); return (okR and type(data) == "string") and data or nil
end
function Cfg.SafeWriteText(path, content)
	if type(writefile) ~= "function" then return false, "Executor unterstützt writefile nicht" end
	local ok, err = pcall(writefile, path, content); return ok, ok and nil or tostring(err)
end
function Cfg.LoadIndex()
	local raw = Cfg.SafeReadText(Cfg.INDEX_FILE); if not raw or raw == "" then return {} end
	local ok, tbl = pcall(HttpService.JSONDecode, HttpService, raw); if not ok or type(tbl) ~= "table" then return {} end
	local out, seen = {}, {}; for _, n in ipairs(tbl) do local c = Cfg.SanitizeName(n); if c ~= "" and not seen[c] then seen[c] = true; table.insert(out, c) end end; return out
end
function Cfg.SaveIndex(list) local okJ, json = pcall(HttpService.JSONEncode, HttpService, list); return okJ and Cfg.SafeWriteText(Cfg.INDEX_FILE, json) or false end
function Cfg.GetAutoloadName() return Cfg.SanitizeName(Cfg.SafeReadText(Cfg.AUTOLOAD_FILE) or "") end
function Cfg.UpdateUI(pickedName)
	local list, autoload = Cfg.LoadIndex(), Cfg.GetAutoloadName()
	if Cfg.StatusParagraph then pcall(Cfg.StatusParagraph.Set, Cfg.StatusParagraph, { Title = "Config Status", Text = "Saved: " .. ((#list > 0) and table.concat(list, ", ") or "None") .. "\nAutoload: " .. ((autoload ~= "") and autoload or "Off") }) end
	if Cfg.Dropdown then
		local opts = (#list > 0) and list or { "None" }; local pick = (pickedName and pickedName ~= "") and pickedName or (list[1] or "None")
		if type(Cfg.Dropdown.Refresh) == "function" then pcall(Cfg.Dropdown.Refresh, Cfg.Dropdown, opts, pick)
		elseif type(Cfg.Dropdown.Set) == "function" then if not pcall(Cfg.Dropdown.Set, Cfg.Dropdown, { Options = opts, CurrentOption = { pick } }) then pcall(Cfg.Dropdown.Set, Cfg.Dropdown, pick) end end
		if pick ~= "None" then Cfg.SelectedConfigName = pick end
	end
end
function Cfg.SetToggleVisual(ctrl, val) if ctrl and type(ctrl.Set) == "function" and not pcall(ctrl.Set, ctrl, { CurrentValue = val }) then pcall(ctrl.Set, ctrl, val) end end
function Cfg.SetSliderVisual(ctrl, val) if ctrl and type(ctrl.Set) == "function" and type(val) == "number" and not pcall(ctrl.Set, ctrl, val) then pcall(ctrl.Set, ctrl, { CurrentValue = val }) end end
function Cfg.SetInputVisual(ctrl, val) if ctrl and type(ctrl.Set) == "function" then local s = tostring(val or ""); if not pcall(ctrl.Set, ctrl, { CurrentValue = s }) then pcall(ctrl.Set, ctrl, s) end end end
function Cfg.SetDropdownVisual(ctrl, opts, pick)
	if not ctrl then return end
	if type(ctrl.Refresh) == "function" then pcall(ctrl.Refresh, ctrl, opts, pick)
	elseif type(ctrl.Set) == "function" then if not pcall(ctrl.Set, ctrl, { Options = opts, CurrentOption = { pick } }) then pcall(ctrl.Set, ctrl, pick) end end
end
function Cfg.CaptureCurrent()
	local binds = {}; for name, e in pairs(State.UnboundBindEntries) do binds[name] = e.isBound and (e.currentKey or "Unknown") or "Unknown" end
	return {
		InstantFish = Settings.InstantFish, CastDelay = Settings.CastDelay, CatchNotify = Settings.CatchNotify,
		AutoFarm = Settings.AutoFarm, CatchesBeforeTraining = Settings.CatchesBeforeTraining, TrainForSeconds = Settings.TrainForSeconds, Auto2xBubbles = Settings.Auto2xBubbles,
		AutoPlaceBest = Settings.AutoPlaceBest,
		SellFilterEnabled = Settings.SellFilterEnabled, SellBelowText = Settings.SellBelowText,
		SelectedBait = Settings.SelectedBait, BaitTargetText = Settings.BaitTargetText, AutoRefillBait = Settings.AutoRefillBait, AutoEquipBait = Settings.AutoEquipBait,
		AutoClaimIndex = Settings.AutoClaimIndex,
		AntiAFK = Settings.AntiAFK, MenuBind = State.CurrentMenuBindName, Binds = binds
	}
end
function Cfg.ApplyLoaded(data)
	if type(data) ~= "table" then return end; State.IsApplyingConfig = true
	local function b(v, d) return type(v) == "boolean" and v or d end
	Settings.InstantFish = b(data.InstantFish, false); if type(data.CastDelay) == "number" then Settings.CastDelay = math.clamp(data.CastDelay, 0.1, 3.0) end
	Settings.CatchNotify = b(data.CatchNotify, false); Settings.AutoFarm = b(data.AutoFarm, false)
	if type(data.CatchesBeforeTraining) == "number" then Settings.CatchesBeforeTraining = math.clamp(math.floor(data.CatchesBeforeTraining), 5, 200) end
	if type(data.TrainForSeconds) == "number" then Settings.TrainForSeconds = math.clamp(math.floor(data.TrainForSeconds), 5, 120) end
	Settings.Auto2xBubbles = b(data.Auto2xBubbles, true); Settings.AutoPlaceBest = b(data.AutoPlaceBest, false)
	Settings.SellFilterEnabled = b(data.SellFilterEnabled, false)
	if type(data.SellBelowText) == "string" and data.SellBelowText ~= "" then Settings.SellBelowText = data.SellBelowText end
	if type(data.SelectedBait) == "string" and State.BaitMap[data.SelectedBait] then Settings.SelectedBait = data.SelectedBait end
	if type(data.BaitTargetText) == "string" and data.BaitTargetText ~= "" then Settings.BaitTargetText = data.BaitTargetText end
	Settings.AutoRefillBait = b(data.AutoRefillBait, false)
	Settings.AutoEquipBait = b(data.AutoEquipBait, false)
	Settings.AutoClaimIndex = b(data.AutoClaimIndex, false)
	Settings.AntiAFK = b(data.AntiAFK, true)

	local ctrl = State.UIControls
	Cfg.SetToggleVisual(ctrl.InstantFish, Settings.InstantFish); Cfg.SetSliderVisual(ctrl.CastDelay, Settings.CastDelay); Cfg.SetToggleVisual(ctrl.CatchNotify, Settings.CatchNotify)
	Cfg.SetToggleVisual(ctrl.AutoFarm, Settings.AutoFarm); Cfg.SetSliderVisual(ctrl.CatchesBeforeTraining, Settings.CatchesBeforeTraining); Cfg.SetSliderVisual(ctrl.TrainForSeconds, Settings.TrainForSeconds); Cfg.SetToggleVisual(ctrl.Auto2xBubbles, Settings.Auto2xBubbles)
	Cfg.SetToggleVisual(ctrl.AutoPlaceBest, Settings.AutoPlaceBest); Cfg.SetToggleVisual(ctrl.SellFilterEnabled, Settings.SellFilterEnabled); Cfg.SetInputVisual(ctrl.SellBelowInput, Settings.SellBelowText)
	Cfg.SetDropdownVisual(ctrl.BaitDropdown, State.BaitOptions, State.BaitIdToLabel[Settings.SelectedBait] or State.BaitOptions[1])
	Cfg.SetInputVisual(ctrl.BaitTargetInput, Settings.BaitTargetText); Cfg.SetToggleVisual(ctrl.AutoRefillBait, Settings.AutoRefillBait); Cfg.SetToggleVisual(ctrl.AutoEquipBait, Settings.AutoEquipBait)
	Cfg.SetToggleVisual(ctrl.AutoClaimIndex, Settings.AutoClaimIndex)
	Cfg.SetToggleVisual(ctrl.AntiAFK, Settings.AntiAFK)

	if type(data.MenuBind) == "string" and Enum.KeyCode[data.MenuBind] then
		State.CurrentMenuBindName = data.MenuBind; Style.LastMenuBindChange = os.clock(); if State.Window then State.Window.Bind = Enum.KeyCode.Unknown end
		if ctrl.MenuBind and type(ctrl.MenuBind.Set) == "function" and not pcall(ctrl.MenuBind.Set, ctrl.MenuBind, data.MenuBind) then pcall(ctrl.MenuBind.Set, ctrl.MenuBind, { CurrentBind = data.MenuBind }) end
	end
	for _, e in pairs(State.UnboundBindEntries) do
		local sk = type(data.Binds) == "table" and data.Binds[e.name] or "Unknown"; if type(sk) ~= "string" or sk == "" or sk == "None" then sk = "Unknown" end
		if sk == "Unknown" then e.doUnbind(); e.currentKey = "Unknown"
		else
			e.isBound = true; e.currentKey = sk
			if e.bindObj and type(e.bindObj.Set) == "function" and not pcall(e.bindObj.Set, e.bindObj, sk) then pcall(e.bindObj.Set, e.bindObj, { CurrentBind = sk }) end
			if e.keyLabel and e.keyLabel.Parent then pcall(function() e.keyLabel.Text = sk end) end; if e.refreshVisual then e.refreshVisual() end
		end
	end
	State.FishLoopId += 1; State.FarmLoopId += 1; StopTrainingNow()
	if Settings.AutoFarm then StartAutoFarmLoop() elseif Settings.InstantFish then StartInstantFishLoop() else SetCastGuiBlocked(false); DestroyCastPlatform() end
	if Settings.Auto2xBubbles then Start2xBubbleLoop() else State.BubbleLoopId += 1 end
	if Settings.AutoPlaceBest then StartAutoPlaceLoop() else State.PenLoopId += 1 end
	if Settings.SellFilterEnabled then StartSellFilterLoop() else State.SellLoopId += 1 end
	if Settings.AutoRefillBait or Settings.AutoEquipBait then StartBaitLoop() else State.BaitLoopId += 1 end
	if Settings.AutoClaimIndex then StartIndexLoop() else State.IndexLoopId += 1 end
	if Settings.AntiAFK then StartAntiAfk() else StopAntiAfk() end
	UpdatePenStatus(); UpdateSellStatus(); UpdateBaitStatus(); UpdateIndexStatus(); State.IsApplyingConfig = false
end
function Cfg.SaveNamed(rawName)
	local name = Cfg.SanitizeName(rawName); if name == "" or name == "None" then return false, "Bitte zuerst einen Config-Namen eingeben!" end
	local okJ, json = pcall(HttpService.JSONEncode, HttpService, Cfg.CaptureCurrent()); if not okJ then return false, "JSON-Fehler" end
	local okW, errW = Cfg.SafeWriteText(Cfg.FilePath(name), json); if not okW then return false, "Speichern blockiert: " .. tostring(errW) end
	local list, found = Cfg.LoadIndex(), false; for _, n in ipairs(list) do if n == name then found = true; break end end
	if not found then table.insert(list, name); Cfg.SaveIndex(list) end; Cfg.SelectedConfigName = name; Cfg.UpdateUI(name); return true, "Config '" .. name .. "' gespeichert!"
end
function Cfg.LoadNamed(rawName)
	local name = Cfg.SanitizeName(rawName); if name == "" or name == "None" then return false, "Keine Config ausgewählt!" end
	local raw = Cfg.SafeReadText(Cfg.FilePath(name)); if not raw or raw == "" then return false, "Config nicht gefunden!" end
	local okD, data = pcall(HttpService.JSONDecode, HttpService, raw); if not okD or type(data) ~= "table" then return false, "Config beschädigt!" end
	Cfg.ApplyLoaded(data); return true, "Config '" .. name .. "' geladen!"
end
function Cfg.DeleteNamed(rawName)
	local name = Cfg.SanitizeName(rawName); if name == "" or name == "None" then return false, "Keine Config ausgewählt!" end
	if type(delfile) == "function" then pcall(delfile, Cfg.FilePath(name)) end
	local nl = {}; for _, n in ipairs(Cfg.LoadIndex()) do if n ~= name then table.insert(nl, n) end end; Cfg.SaveIndex(nl)
	if Cfg.GetAutoloadName() == name then Cfg.SafeWriteText(Cfg.AUTOLOAD_FILE, "") end
	if Cfg.SelectedConfigName == name then Cfg.SelectedConfigName = nl[1] or "" end; Cfg.UpdateUI(nl[1]); return true, "Config '" .. name .. "' gelöscht!"
end
function Cfg.GetTargetName() local t = Cfg.SanitizeName(Cfg.TypedConfigName); if t ~= "" and t ~= "None" then return t end; local p = Cfg.SanitizeName(Cfg.SelectedConfigName); return (p ~= "" and p ~= "None") and p or "" end

--// 8. LUNA UI SETUP
LoadBaitsFromGameConfig()

State.Window = Luna:CreateWindow({
	Name = SCRIPT_NAME, Subtitle = SCRIPT_SUBTITLE, LogoID = nil,
	LoadingEnabled = false, LoadingTitle = nil, LoadingSubtitle = nil,
	ConfigSettings = { RootFolder = nil, ConfigFolder = "6ix_Config" }, KeySystem = false
})
State.Window.Bind = Enum.KeyCode.Unknown
Style.CollectLunaAcrylic()
State.Window:CreateHomeTab({ SupportedExecutors = { "All" }, DiscordInvite = (CleanDiscordCode ~= "" and CleanDiscordCode or "1234"), Icon = 1 })

local Tabs = {
	Fishing = State.Window:CreateTab({ Name = "Fishing", Icon = "autorenew", ImageSource = "Material", ShowTitle = false }),
	Baits = State.Window:CreateTab({ Name = "Baits", Icon = "shopping_cart", ImageSource = "Material", ShowTitle = false }),
	Pen = State.Window:CreateTab({ Name = "Gehege (Pen)", Icon = "pets", ImageSource = "Material", ShowTitle = false }),
	Selling = State.Window:CreateTab({ Name = "Selling", Icon = "trending_up", ImageSource = "Material", ShowTitle = false }),
	Index = State.Window:CreateTab({ Name = "Index", Icon = "book", ImageSource = "Material", ShowTitle = false }),
	Settings = State.Window:CreateTab({ Name = "Settings", Icon = "settings", ImageSource = "Material", ShowTitle = false })
}

do
	local t = Tabs.Fishing
	t:CreateSection("Auto Fish")
	State.FishStatusParagraph = t:CreateParagraph({ Title = "Last Catch", Text = "None yet\nSession: 0  |  Total Caught: " .. tostring(LocalPlayer:GetAttribute("Caught") or 0) })
	State.UIControls.InstantFish = t:CreateToggle({
		Name = "Instant Fish", CurrentValue = Settings.InstantFish,
		Callback = function(v) Settings.InstantFish = v; State.FishLoopId += 1; if v then if not Settings.AutoFarm then StartInstantFishLoop() end else UnstuckCastCamera() end end
	}, "Toggle_InstantFish")
	State.UIControls.CastDelay = t:CreateSlider({ Name = "Cast Delay (s)", Range = { 0.1, 3.0 }, Increment = 0.1, CurrentValue = Settings.CastDelay, Callback = function(v) Settings.CastDelay = tonumber(v) or 0.5 end }, "Slider_CastDelay")
	State.UIControls.CatchNotify = t:CreateToggle({ Name = "Catch Notifications", CurrentValue = Settings.CatchNotify, Callback = function(v) Settings.CatchNotify = v end }, "Toggle_CatchNotify")
	t:CreateButton({ Name = "Teleport to Cast Spot", Callback = function() task.spawn(function() TeleportToCastSpot(true) end) end })
	t:CreateButton({ Name = "Unstuck Camera", Callback = function() SetCastGuiBlocked(false); UnstuckCastCamera(); Notify("Camera", "info", "Kamera zurückgesetzt!") end })

	t:CreateSection("Auto Farm")
	State.FarmStatusParagraph = t:CreateParagraph({ Title = "Auto Farm", Text = "Off" })
	State.UIControls.AutoFarm = t:CreateToggle({
		Name = "Auto Farm", CurrentValue = Settings.AutoFarm,
		Callback = function(v)
			Settings.AutoFarm = v; State.FishLoopId += 1; State.FarmLoopId += 1; StopTrainingNow()
			if v then StartAutoFarmLoop() else SetFarmStatus("Off"); UnstuckCastCamera(); if Settings.InstantFish then StartInstantFishLoop() end end
		end
	}, "Toggle_AutoFarm")
	State.UIControls.Auto2xBubbles = t:CreateToggle({ Name = "Auto 2x Bubbles (Safe)", CurrentValue = Settings.Auto2xBubbles, Callback = function(v) Settings.Auto2xBubbles = v; if v then Start2xBubbleLoop() else State.BubbleLoopId += 1 end end }, "Toggle_Auto2xBubbles")
	State.UIControls.CatchesBeforeTraining = t:CreateSlider({ Name = "Catches Before Training", Range = { 5, 200 }, Increment = 5, CurrentValue = Settings.CatchesBeforeTraining, Callback = function(v) Settings.CatchesBeforeTraining = math.floor(tonumber(v) or 25) end }, "Slider_CatchesBeforeTraining")
	State.UIControls.TrainForSeconds = t:CreateSlider({ Name = "Train For (s)", Range = { 5, 120 }, Increment = 5, CurrentValue = Settings.TrainForSeconds, Callback = function(v) Settings.TrainForSeconds = math.floor(tonumber(v) or 30) end }, "Slider_TrainForSeconds")
	t:CreateButton({ Name = "Teleport to Your Bar", Callback = function() task.spawn(TeleportToMyBar) end })
end

do
	local t = Tabs.Baits
	t:CreateSection("Bait Manager")
	State.BaitStatusParagraph = t:CreateParagraph({ Title = "Bait-Manager Status", Text = "Lade Baits..." })

	local initOpts = (#State.BaitOptions > 0) and State.BaitOptions or { "AnglerLight" }
	local initPick = State.BaitIdToLabel[Settings.SelectedBait] or initOpts[1]
	State.UIControls.BaitDropdown = t:CreateDropdown({
		Name = "Select Bait", Options = initOpts, CurrentOption = { initPick }, MultipleOptions = false,
		Callback = function(o)
			local pick = type(o) == "table" and o[1] or o
			local id = State.BaitLabelToId[pick] or pick
			if type(id) == "string" and id ~= "" then
				Settings.SelectedBait = id
				State.BaitBuyCooldownUntil = 0
				UpdateBaitStatus()
			end
		end
	}, "Dropdown_SelectedBait")

	State.UIControls.BaitTargetInput = t:CreateInput({
		Name = "Ziel-Menge (Target Amount)", PlaceholderText = "50", CurrentValue = Settings.BaitTargetText, Numeric = true, MaxCharacters = 8, Enter = false,
		Callback = function(txt)
			Settings.BaitTargetText = tostring(txt or "50")
			UpdateBaitStatus()
		end
	}, "Input_BaitTarget")

	State.UIControls.AutoRefillBait = t:CreateToggle({
		Name = "Auto-Refill (bis Ziel-Menge)", CurrentValue = Settings.AutoRefillBait,
		Callback = function(v)
			Settings.AutoRefillBait = v
			State.BaitBuyCooldownUntil = 0
			if v or Settings.AutoEquipBait then StartBaitLoop() else State.BaitLoopId += 1 end
		end
	}, "Toggle_AutoRefillBait")

	State.UIControls.AutoEquipBait = t:CreateToggle({
		Name = "Auto-Equip Selected Bait", CurrentValue = Settings.AutoEquipBait,
		Callback = function(v)
			Settings.AutoEquipBait = v
			if v or Settings.AutoRefillBait then StartBaitLoop() else State.BaitLoopId += 1 end
		end
	}, "Toggle_AutoEquipBait")

	t:CreateButton({
		Name = "Buy to Target Now",
		Callback = function()
			task.spawn(function()
				local ok, msg = BuyBaitToTarget(Settings.SelectedBait, GetBaitTargetAmount(), false)
				if not State.IsUnloaded then Notify(ok and "Bait Gekauft" or "Bait Info", "shopping_cart", msg) end
			end)
		end
	})

	t:CreateButton({
		Name = "Equip Selected Bait",
		Callback = function()
			task.spawn(function()
				local ok, msg = EquipBaitNow(Settings.SelectedBait)
				if not State.IsUnloaded then Notify(ok and "Bait Ausgerüstet" or "Bait Info", "shopping_cart", msg) end
			end)
		end
	})

	t:CreateButton({
		Name = "Refresh Bait List",
		Callback = function()
			local opts = LoadBaitsFromGameConfig()
			local pick = State.BaitIdToLabel[Settings.SelectedBait] or opts[1]
			Cfg.SetDropdownVisual(State.UIControls.BaitDropdown, opts, pick)
			UpdateBaitStatus("Liste aktualisiert (" .. tostring(#State.BaitList) .. " Baits)")
			if not State.IsUnloaded then Notify("Bait List", "autorenew", tostring(#State.BaitList) .. " Baits geladen!") end
		end
	})
end

do
	local t = Tabs.Pen
	t:CreateSection("Auto Pen")
	State.PenStatusParagraph = t:CreateParagraph({ Title = "Pen Status", Text = "Loading..." })
	State.UIControls.AutoPlaceBest = t:CreateToggle({
		Name = "Auto Place Best in Pen", CurrentValue = Settings.AutoPlaceBest,
		Callback = function(v) Settings.AutoPlaceBest = v; if v then StartAutoPlaceLoop() else State.PenLoopId += 1 end end
	}, "Toggle_AutoPlaceBest")
	t:CreateButton({ Name = "Place Best Now", Callback = function() task.spawn(function() local ok, msg = RunAutoPlaceBestOnce(); if not State.IsUnloaded then Notify(ok and "Pen Updated" or "Pen Info", "pets", msg) end end) end })
end

do
	local t = Tabs.Selling
	t:CreateSection("Sell Filter")
	State.SellStatusParagraph = t:CreateParagraph({ Title = "Sell Filter Status", Text = "Limit: < $500.00M\nSession Sold: 0" })
	State.UIControls.SellBelowInput = t:CreateInput({
		Name = "Sell Below Value (z.B. 500M, 10T, 5Sx)", PlaceholderText = "500M", CurrentValue = Settings.SellBelowText, Numeric = false, MaxCharacters = 24, Enter = false,
		Callback = function(txt) Settings.SellBelowText = tostring(txt or ""); UpdateSellStatus() end
	}, "Input_SellBelow")
	State.UIControls.SellFilterEnabled = t:CreateToggle({
		Name = "Auto Sell Below Limit (Only Inventory)", CurrentValue = Settings.SellFilterEnabled,
		Callback = function(v) Settings.SellFilterEnabled = v; if v then StartSellFilterLoop() else State.SellLoopId += 1 end end
	}, "Toggle_SellFilter")
	t:CreateButton({ Name = "Sell Below Limit Now", Callback = function() task.spawn(function() local sold, err = RunSellFilterOnce(); if not State.IsUnloaded then Notify("Sell Filter", "trending_up", sold > 0 and ("Sold " .. sold .. " beasts!") or (err or "Keine unter dem Limit.")) end end) end })

	t:CreateSection("Manual")
	t:CreateButton({ Name = "Sell All Unlocked Now", Callback = function() task.spawn(function() local ok, msg = SellAllUnlockedNow(); if not State.IsUnloaded then Notify(ok and "Sold!" or "Sell Info", "trending_up", msg) end end) end })
end

do
	local t = Tabs.Index
	t:CreateSection("Auto Index")
	State.IndexStatusParagraph = t:CreateParagraph({ Title = "Index Status", Text = "Lade Index..." })
	State.IndexNearParagraph = t:CreateParagraph({ Title = "Fast fertig (1-2 fehlen)", Text = "Prüfe Biomes..." })
	State.UIControls.AutoClaimIndex = t:CreateToggle({
		Name = "Auto Claim Index Rewards", CurrentValue = Settings.AutoClaimIndex,
		Callback = function(v)
			Settings.AutoClaimIndex = v
			if v then StartIndexLoop() else State.IndexLoopId += 1 end
		end
	}, "Toggle_AutoClaimIndex")
	t:CreateButton({
		Name = "Claim Ready Index Now",
		Callback = function()
			task.spawn(function()
				local claimed, err = RunAutoIndexClaimOnce()
				if not State.IsUnloaded then
					Notify("Auto Index", "book", claimed > 0 and (claimed .. " Index-Reward(s) eingesammelt!") or (err or "Keine fertigen Index-Rewards offen."))
				end
			end)
		end
	})
end

local function CreateUnboundBind(tab, name, flag, onTrigger)
	local e = { name = name, isBound = false, currentKey = "Unknown", bindObj = nil, keyLabel = nil, refreshVisual = nil }
	e.doUnbind = function()
		e.isBound = false; e.currentKey = "Unknown"
		if e.bindObj and type(e.bindObj.Set) == "function" and not pcall(e.bindObj.Set, e.bindObj, "Unknown") then pcall(e.bindObj.Set, e.bindObj, { CurrentBind = "Unknown" }) end
		if e.keyLabel and e.keyLabel.Parent then pcall(function() e.keyLabel.Text = "None" end) end; if e.refreshVisual then e.refreshVisual() end
	end
	State.UnboundBindEntries[name] = e
	e.bindObj = tab:CreateBind({
		Name = name, CurrentBind = "Unknown", HoldToInteract = false,
		Callback = function(v) if State.IsUnloaded then return end; if type(v) == "string" then e.isBound = (v ~= "Unknown" and v ~= "None" and v ~= ""); e.currentKey = e.isBound and v or "Unknown"; if e.refreshVisual then e.refreshVisual() end; return end; if e.isBound then onTrigger(v) end end,
		OnChangedCallback = function(b) if State.IsUnloaded then return end; if typeof(b) == "EnumItem" then e.isBound = (b ~= Enum.KeyCode.Unknown); e.currentKey = e.isBound and b.Name or "Unknown" elseif type(b) == "string" then e.isBound = (b ~= "Unknown" and b ~= "None" and b ~= ""); e.currentKey = e.isBound and b or "Unknown" end; if e.refreshVisual then e.refreshVisual() end end
	}, flag)
end

do
	local t = Tabs.Settings
	t:CreateSection("Keybinds")
	State.UIControls.MenuBind = t:CreateBind({
		Name = "Menu Keybind", CurrentBind = State.CurrentMenuBindName, HoldToInteract = false,
		Callback = function(v) if not State.IsUnloaded and type(v) == "string" and Enum.KeyCode[v] then State.CurrentMenuBindName = v; Style.LastMenuBindChange = os.clock(); if State.Window then State.Window.Bind = Enum.KeyCode.Unknown end; if not State.IsApplyingConfig then Notify("Menu Keybind", "keyboard", "Updated to [" .. v .. "]") end end end,
		OnChangedCallback = function(b) if State.IsUnloaded then return end; Style.LastMenuBindChange = os.clock(); if typeof(b) == "EnumItem" and b ~= Enum.KeyCode.Unknown then State.CurrentMenuBindName = b.Name elseif type(b) == "string" and Enum.KeyCode[b] then State.CurrentMenuBindName = b end; if State.Window then State.Window.Bind = Enum.KeyCode.Unknown end end
	}, "WindowMenuBind")
	CreateUnboundBind(t, "Toggle Instant Fish", "Bind_InstantFish", function(v) if v == true then local nv = not Settings.InstantFish; Cfg.SetToggleVisual(State.UIControls.InstantFish, nv); if Settings.InstantFish ~= nv then Settings.InstantFish = nv; State.FishLoopId += 1; if nv and not Settings.AutoFarm then StartInstantFishLoop() else UnstuckCastCamera() end end; Notify("Instant Fish", "autorenew", nv and "ON" or "OFF") end end)
	CreateUnboundBind(t, "Toggle Auto Farm", "Bind_AutoFarm", function(v) if v == true then local nv = not Settings.AutoFarm; Cfg.SetToggleVisual(State.UIControls.AutoFarm, nv); if Settings.AutoFarm ~= nv then Settings.AutoFarm = nv; State.FishLoopId += 1; State.FarmLoopId += 1; StopTrainingNow(); if nv then StartAutoFarmLoop() else SetFarmStatus("Off"); UnstuckCastCamera() end end; Notify("Auto Farm", "autorenew", nv and "ON" or "OFF") end end)
	CreateUnboundBind(t, "Sell Below Limit Keybind", "Bind_SellFilter", function(v) if v == true then task.spawn(RunSellFilterOnce) end end)

	t:CreateSection("Configurations")
	Cfg.StatusParagraph = t:CreateParagraph({ Title = "Config Status", Text = "Saved: None\nAutoload: Off" })
	t:CreateInput({ Name = "Config Name", PlaceholderText = "z.B. main", CurrentValue = "", Numeric = false, MaxCharacters = 24, Enter = false, Callback = function(txt) Cfg.TypedConfigName = tostring(txt or "") end })
	local initList = Cfg.LoadIndex(); local initOpts = (#initList > 0) and initList or { "None" }; Cfg.SelectedConfigName = initList[1] or ""
	Cfg.Dropdown = t:CreateDropdown({ Name = "Select Config", Options = initOpts, CurrentOption = { initOpts[1] }, MultipleOptions = false, Callback = function(o) local p = type(o) == "table" and o[1] or o; if type(p) == "string" and p ~= "None" then Cfg.SelectedConfigName = p end end })
	t:CreateButton({ Name = "Save / Overwrite Config", Callback = function() local ok, msg = Cfg.SaveNamed(Cfg.GetTargetName()); Notify(ok and "Config Saved" or "Config Error", ok and "save" or "warning", msg) end })
	t:CreateButton({ Name = "Load Config", Callback = function() local tg = Cfg.SanitizeName(Cfg.SelectedConfigName); if tg == "" or tg == "None" then tg = Cfg.SanitizeName(Cfg.TypedConfigName) end; local ok, msg = Cfg.LoadNamed(tg); Notify(ok and "Config Loaded" or "Config Error", ok and "download" or "warning", msg) end })
	t:CreateButton({ Name = "Set as Autoload", Callback = function() local tg = Cfg.SanitizeName(Cfg.SelectedConfigName); if tg == "" or tg == "None" then tg = Cfg.SanitizeName(Cfg.TypedConfigName) end; if tg == "" or tg == "None" then Notify("Config Error", "warning", "Bitte zuerst eine Config auswählen!"); return end; local okW, errW = Cfg.SafeWriteText(Cfg.AUTOLOAD_FILE, tg); Cfg.UpdateUI(tg); Notify(okW and "Autoload Set" or "Config Error", okW and "autorenew" or "warning", okW and ("'" .. tg .. "' lädt automatisch!") or errW) end })
	t:CreateButton({ Name = "Clear Autoload", Callback = function() Cfg.SafeWriteText(Cfg.AUTOLOAD_FILE, ""); Cfg.UpdateUI(); Notify("Autoload Cleared", "info", "Autoload deaktiviert.") end })
	t:CreateButton({ Name = "Delete Config", Callback = function() local tg = Cfg.SanitizeName(Cfg.SelectedConfigName); if tg == "" or tg == "None" then tg = Cfg.SanitizeName(Cfg.TypedConfigName) end; local ok, msg = Cfg.DeleteNamed(tg); Notify(ok and "Config Deleted" or "Config Error", ok and "delete" or "warning", msg) end })

	t:CreateSection("Script")
	State.UIControls.AntiAFK = t:CreateToggle({ Name = "Anti-AFK (No Idle Kick)", CurrentValue = Settings.AntiAFK, Callback = function(v) Settings.AntiAFK = v; if v then StartAntiAfk() else StopAntiAfk() end end }, "Toggle_AntiAFK")
	t:CreateButton({ Name = "Unload Script", Callback = function()
		State.IsUnloaded = true; Settings.InstantFish = false; Settings.AutoFarm = false; Settings.Auto2xBubbles = false; Settings.AutoPlaceBest = false; Settings.SellFilterEnabled = false; Settings.AutoRefillBait = false; Settings.AutoEquipBait = false; Settings.AutoClaimIndex = false; Settings.AntiAFK = false
		State.FishLoopId += 1; State.FarmLoopId += 1; State.BubbleLoopId += 1; State.PenLoopId += 1; State.SellLoopId += 1; State.BaitLoopId += 1; State.IndexLoopId += 1
		StopTrainingNow(); SetCastGuiBlocked(false); UnstuckCastCamera(); DestroyCastPlatform(); StopAntiAfk()
		if Style.MenuToggleConn then pcall(Style.MenuToggleConn.Disconnect, Style.MenuToggleConn); Style.MenuToggleConn = nil end
		if Style.AcrylicEnforceConn then pcall(Style.AcrylicEnforceConn.Disconnect, Style.AcrylicEnforceConn); Style.AcrylicEnforceConn = nil end
		Style.IsMenuHidden = false; Style.CollectLunaAcrylic()
		for eff in pairs(Style.AcrylicEffects) do if eff and eff.Parent then pcall(function() eff.Enabled = false end) end end
		for part in pairs(Style.AcrylicParts) do if part and part.Parent then pcall(function() part.LocalTransparencyModifier = 1; part.Transparency = 1; part.Parent = nil end) end end
		if Style.NotifyGui and Style.NotifyGui.Parent then pcall(Style.NotifyGui.Destroy, Style.NotifyGui) end
		local gui = Style.LunaRootGui or Style.FindLunaGui({ State.Window, State.StatusLabel })
		if gui then
			local mf = Style.ResolveLunaMainFrame(gui); if mf then pcall(function() mf.Visible = false end) end
			if gui:IsA("ScreenGui") then pcall(function() gui.Enabled = false end) elseif gui:IsA("GuiObject") then pcall(function() gui.Visible = false end) end
			task.delay(0.3, function() if gui and gui.Parent then pcall(function() gui.Parent = nil end) end end)
		end
	end })
	State.StatusLabel = t:CreateLabel({ Text = "Status: Ready", Style = 2 })
end

if Style.MenuToggleConn then pcall(Style.MenuToggleConn.Disconnect, Style.MenuToggleConn) end
Style.MenuToggleConn = UserInputService.InputBegan:Connect(function(input, gp)
	if State.IsUnloaded or gp or UserInputService:GetFocusedTextBox() or os.clock() - Style.LastMenuBindChange < 0.3 then return end
	local bc = State.CurrentMenuBindName and Enum.KeyCode[State.CurrentMenuBindName]
	if bc and bc ~= Enum.KeyCode.Unknown and input.KeyCode == bc then Style.ToggleMenuVisibility() end
end)

-- Live-Sync für Bait, Pen & Index Status jede Sekunde direkt aus Net.State
task.spawn(function()
	while not State.IsUnloaded do
		UpdateBaitStatus()
		UpdatePenStatus()
		UpdateIndexStatus()
		task.wait(1.0)
	end
end)

Cfg.UpdateUI()
UpdatePenStatus()
UpdateSellStatus()
UpdateBaitStatus()
UpdateIndexStatus()
Style.ApplyCleanStyle({ State.Window, Tabs.Fishing, Tabs.Baits, Tabs.Pen, Tabs.Selling, Tabs.Index, Tabs.Settings, State.StatusLabel })
StartAntiAfk()
if Settings.Auto2xBubbles then Start2xBubbleLoop() end
task.delay(0.4, function() if not State.IsUnloaded then UpdatePenStatus(); UpdateBaitStatus(); UpdateIndexStatus() end end)
task.delay(0.25, function() if not State.IsUnloaded then local an = Cfg.GetAutoloadName(); if an ~= "" then local ok, msg = Cfg.LoadNamed(an); if ok then Cfg.UpdateUI(an); Notify("Autoload", "autorenew", msg) end end end end)
if AUTO_OPEN_DISCORD_ON_START then task.delay(0.5, function() if not State.IsUnloaded then PromptDiscordInvite(CleanDiscordCode) end end) end
