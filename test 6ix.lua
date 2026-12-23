--// 0. Script & Discord Config
local SCRIPT_NAME = "6ix"
local SCRIPT_LOGO_ID = "136842429497731" -- Roblox-ID ("123..."), direkter PNG-Link ("https://...") oder lokale Datei ("6ix_logo.png")
local LOGO_SIZE = 46
local LOGO_ZOOM = 1.35
local DISCORD_INVITE_CODE = "JCDGG3Zdvv"
local AUTO_OPEN_DISCORD_ON_START = true

--// Snapshot vor Luna (für sauberes Ausblenden von Lunas Blur)
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local PreLunaSnapshot = { Lighting = {}, Camera = {} }
for _, obj in ipairs(Lighting:GetChildren()) do PreLunaSnapshot.Lighting[obj] = true end
if workspace.CurrentCamera then
	for _, obj in ipairs(workspace.CurrentCamera:GetChildren()) do PreLunaSnapshot.Camera[obj] = true end
end
if type(getgenv) == "function" then pcall(function() getgenv().ConfirmLuna = true end) end

--// 1. Load Luna UI (mit Schutz gegen System32 / Access-Denied-Fehler)
local LunaSource = game:HttpGet("https://raw.githubusercontent.com/Nebula-Softworks/Luna-Interface-Suite/refs/heads/main/source.lua", true)
local LunaLoader = assert(loadstring(LunaSource))

if type(makefolder) == "function" then
	local okMake, resMake = pcall(makefolder, "6ix_Config")
	local canWriteWorkspace = okMake and (resMake ~= false)
	if canWriteWorkspace and type(isfolder) == "function" then
		local okIs, isDir = pcall(isfolder, "6ix_Config")
		if not okIs or not isDir then canWriteWorkspace = false end
	end
	if not canWriteWorkspace and type(setfenv) == "function" then
		local baseEnv = (type(getgenv) == "function" and getgenv()) or getfenv(0)
		local safeEnv = setmetatable({
			makefolder = function(...) local ok, res = pcall(makefolder, ...) return ok and res or nil end,
			writefile = function(...) if type(writefile) ~= "function" then return nil end local ok, res = pcall(writefile, ...) return ok and res or nil end,
			listfiles = function(...) if type(listfiles) ~= "function" then return {} end local ok, res = pcall(listfiles, ...) return (ok and type(res) == "table") and res or {} end,
			isfolder = function(...) if type(isfolder) ~= "function" then return false end local ok, res = pcall(isfolder, ...) return ok and res or false end,
			isfile = function(...) if type(isfile) ~= "function" then return false end local ok, res = pcall(isfile, ...) return ok and res or false end,
			readfile = function(...) if type(readfile) ~= "function" then return "" end local ok, res = pcall(readfile, ...) return ok and res or "" end
		}, { __index = baseEnv })
		setfenv(LunaLoader, safeEnv)
	end
end

local Luna = LunaLoader()

--// 2. Roblox Services & Modules
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local ContentProvider = game:GetService("ContentProvider")
local CoreGui = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

local function NormalizeDiscordCode(raw)
	if type(raw) ~= "string" then return "" end
	return raw:gsub("%s+", ""):gsub("^https?://discord%.com/invite/", ""):gsub("^https?://discord%.gg/", ""):gsub("^discord%.gg/", ""):gsub("^/", "")
end

local CleanDiscordCode = NormalizeDiscordCode(DISCORD_INVITE_CODE)

local function PromptDiscordInvite(code)
	code = NormalizeDiscordCode(code)
	if code == "" or code == "1234" then return end
	local isMobileOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local req = (type(request) == "function" and request) or (type(http_request) == "function" and http_request) or (syn and syn.request) or (http and http.request)
	if req and not isMobileOnly then
		task.spawn(function()
			pcall(req, {
				Url = "http://127.0.0.1:6463/rpc?v=1",
				Method = "POST",
				Headers = { ["Content-Type"] = "application/json", ["Origin"] = "https://discord.com" },
				Body = HttpService:JSONEncode({ cmd = "INVITE_BROWSER", nonce = HttpService:GenerateGUID(false), args = { code = code } })
			})
		end)
	end
	if type(setclipboard) == "function" then pcall(setclipboard, "https://discord.gg/" .. code) end
end

local function SafeRequire(name)
	local ok, mod = pcall(function() return require(ReplicatedStorage:WaitForChild(name, 5)) end)
	return ok and mod or nil
end

local Mods = {
	ItemInfo = SafeRequire("ItemInfo"),
	ShopConfig = SafeRequire("ShopConfig"),
	MinionConfig = SafeRequire("MinionConfig"),
	RewardScreen = SafeRequire("RewardScreen"),
	CropLookup = SafeRequire("CropLookup"),
	WorldDayNight = SafeRequire("WorldDayNight"),
	PlaytimeRewardsConfig = SafeRequire("PlaytimeRewardsConfig"),
	PlacementGrid = SafeRequire("PlacementGrid"),
	SprinklerRanges = SafeRequire("SprinklerRanges"),
	PotatoDesigns = ReplicatedStorage:FindFirstChild("PotatoDesigns")
}

--// Option Maps
local Maps = {
	EggOptions = { "Farm Egg ($1K)", "Golden Egg ($10K)", "Royal Egg ($100K)", "Mythic Egg ($1M)", "Divine Egg ($25M)", "Ascension Egg ($50M)" },
	EggKeyMap = { ["Farm Egg ($1K)"] = "Farm", ["Golden Egg ($10K)"] = "Golden", ["Royal Egg ($100K)"] = "Royal", ["Mythic Egg ($1M)"] = "Mythic", ["Divine Egg ($25M)"] = "Divine", ["Ascension Egg ($50M)"] = "Ascension" },
	SellIntervalOptions = { "3s (Fast)", "5s (Default)", "10s", "20s", "30s" },
	SellIntervalMap = { ["3s (Fast)"] = 3, ["5s (Default)"] = 5, ["10s"] = 10, ["20s"] = 20, ["30s"] = 30 },
	EggIntervalOptions = { "Fast (0.5s)", "Normal (1.0s)", "Safe (1.5s)", "Slow (2.5s)" },
	EggIntervalMap = { ["Fast (0.5s)"] = 0.5, ["Normal (1.0s)"] = 1.0, ["Safe (1.5s)"] = 1.5, ["Slow (2.5s)"] = 2.5 },
	SeedOptions = { "Auto (Best Crop)", "Galaxy Potato", "Celestial Potato", "Mythic Potato", "Storm Potato", "Phoenix Potato", "Ultraviolet Potato", "Emerald Potato", "Infrared Potato", "Frost Potato", "Golden Potato", "Sweet Potato", "Potato", "God Potato" },
	SeedIdMap = { ["Galaxy Potato"] = "GalaxyPotato", ["Celestial Potato"] = "CelestialPotato", ["Mythic Potato"] = "MythicPotato", ["God Potato"] = "GodPotato", ["Storm Potato"] = "StormPotato", ["Phoenix Potato"] = "PhoenixPotato", ["Ultraviolet Potato"] = "UltravioletPotato", ["Emerald Potato"] = "EmeraldPotato", ["Infrared Potato"] = "InfraredPotato", ["Frost Potato"] = "FrostPotato", ["Golden Potato"] = "GoldenPotato", ["Sweet Potato"] = "SweetPotato", ["Potato"] = "Potato" },
	SeedPriorityMap = { AdminPotato = 2000, GammaPotato = 1500, PrismPotato = 1300, GalaxyPotato = 1200, CelestialPotato = 1100, MythicPotato = 1000, GodPotato = 950, StormPotato = 900, PhoenixPotato = 800, UltravioletPotato = 700, EmeraldPotato = 600, InfraredPotato = 500, FrostPotato = 400, GoldenPotato = 300, SweetPotato = 200, Potato = 100 },
	FallbackSprinklerBoost = { BasicSprinkler = 1, QualitySprinkler = 1.25, SuperSprinkler = 1.5, GoldenSprinkler = 2, SunriseSprinkler = 2, DiamondSprinkler = 2.5, MegaSprinkler = 3, StormSprinkler = 3.5, EmberSprinkler = 4, RainCloudSprinkler = 5, MythicSprinkler = 6, StarfallSprinkler = 7, GalaxySprinkler = 8, GodSprinkler = 10 },
	ShopLimitOptions = { "1x (New Unlocks)", "5x", "10x", "25x" },
	ShopLimitMap = { ["1x (New Unlocks)"] = 1, ["5x"] = 5, ["10x"] = 10, ["25x"] = 25 }
}

if Mods.ShopConfig and type(Mods.ShopConfig.ITEMS) == "table" then
	for idx, item in ipairs(Mods.ShopConfig.ITEMS) do
		if type(item) == "table" and item.category == "Seeds" and type(item.id) == "string" and not Maps.SeedPriorityMap[item.id] then
			local p = tonumber(item.price) or 0
			Maps.SeedPriorityMap[item.id] = 100 + (p > 0 and (math.log10(p + 1) * 180) or idx)
		end
	end
end

--// 3. Settings, State & Core Helpers
local Settings = {
	RainNotify = true, AutoHarvest = false, AutoPlant = false, AutoUpgradeCrops = false,
	SelectedSeed = "Auto (Best Crop)", AutoPlaceSprinklers = false, AutoUpgradeSprinklers = false,
	AutoClaimPlaytime = false, AutoRebirth = false, RebirthInterval = 1.5,
	AutoSell = false, SellKeepAmount = 0, SellInterval = 5,
	AutoBuyHarvest = false, AutoBuyWater = false, AutoBuySeeds = false,
	BuyOnlyBestPotato = true, UnlimitedPotatoBuy = false, ShopBuyLimit = 1, ShopCheckInterval = 2,
	SelectedEgg = "Farm Egg ($1K)", AutoEgg = false, EggNotify = false, EggInterval = 1.0,
	AutoEquipBest = false, AutoMergeAll = false, AntiAFK = true
}

local State = {
	FarmLoopId = 0, PlaytimeLoopId = 0, RebirthLoopId = 0, SellLoopId = 0, ShopLoopId = 0,
	EggLoopId = 0, EquipBestLoopId = 0, MergeAllLoopId = 0,
	IsSellingNow = false, IsShoppingNow = false, IsUnloaded = false, IsApplyingConfig = false,
	TotalEggsOpened = 0, RainParagraph = nil, ShopStatusParagraph = nil, EggStatusParagraph = nil,
	AutoEggToggle = nil, StatusLabel = nil, UnboundBindEntries = {}, UIControls = {},
	SelectedSellIntervalLabel = "5s (Default)", SelectedShopLimitLabel = "1x (New Unlocks)",
	SelectedEggIntervalLabel = "Normal (1.0s)", CurrentMenuBindName = "H", Window = nil
}

local Style

local function Notify(title, _icon, content)
	if State.IsUnloaded then return end
	task.spawn(function()
		local parentTarget = nil
		if type(gethui) == "function" then
			local ok, hui = pcall(gethui)
			if ok and hui then parentTarget = hui end
		end
		if not parentTarget then parentTarget = CoreGui end
		if not (Style.NotifyHolder and Style.NotifyHolder.Parent) then
			local sg = Instance.new("ScreenGui")
			sg.Name = "SixNotifications"; sg.ResetOnSpawn = false; sg.DisplayOrder = 999999; sg.IgnoreGuiInset = true
			if not pcall(function() sg.Parent = parentTarget end) then
				local pgui = LocalPlayer:FindFirstChild("PlayerGui")
				if pgui then sg.Parent = pgui end
			end
			local isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
			local holder = Instance.new("Frame")
			holder.Name = "Holder"; holder.BackgroundTransparency = 1
			local layout = Instance.new("UIListLayout")
			layout.SortOrder = Enum.SortOrder.LayoutOrder
			layout.Padding = UDim.new(0, 8)
			if isMobile then
				holder.AnchorPoint = Vector2.new(1, 0); holder.Position = UDim2.new(1, -14, 0, 14)
				holder.Size = UDim2.new(0, 235, 1, -28)
				layout.VerticalAlignment = Enum.VerticalAlignment.Top
			else
				holder.AnchorPoint = Vector2.new(1, 1); holder.Position = UDim2.new(1, -18, 1, -18)
				holder.Size = UDim2.new(0, 290, 1, -36)
				layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
			end
			holder.Parent = sg; layout.Parent = holder
			Style.NotifyGui = sg; Style.NotifyHolder = holder
		end
		if not (Style.NotifyHolder and Style.NotifyHolder.Parent) then return end

		local card = Instance.new("Frame")
		card.BackgroundColor3 = Style.ThemeColors.BgMid; card.BackgroundTransparency = 0.06; card.BorderSizePixel = 0
		card.Size = UDim2.new(1, 0, 0, 0); card.AutomaticSize = Enum.AutomaticSize.Y
		local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(0, 8); corner.Parent = card
		local stroke = Instance.new("UIStroke"); stroke.Color = Style.ThemeColors.Accent; stroke.Transparency = 0.45; stroke.Thickness = 1; stroke.Parent = card
		local pad = Instance.new("UIPadding"); pad.PaddingLeft = UDim.new(0, 12); pad.PaddingRight = UDim.new(0, 12); pad.PaddingTop = UDim.new(0, 9); pad.PaddingBottom = UDim.new(0, 9); pad.Parent = card
		local list = Instance.new("UIListLayout"); list.SortOrder = Enum.SortOrder.LayoutOrder; list.Padding = UDim.new(0, 3); list.Parent = card

		local tLbl = Instance.new("TextLabel")
		tLbl.LayoutOrder = 1; tLbl.BackgroundTransparency = 1; tLbl.Size = UDim2.new(1, 0, 0, 16)
		tLbl.TextXAlignment = Enum.TextXAlignment.Left; tLbl.Text = tostring(title or SCRIPT_NAME)
		tLbl.TextColor3 = Style.ThemeColors.Accent; tLbl.TextSize = 13
		if Style.MontserratBold then tLbl.FontFace = Style.MontserratBold else tLbl.Font = Enum.Font.GothamBold end
		tLbl.Parent = card

		local cLbl = Instance.new("TextLabel")
		cLbl.LayoutOrder = 2; cLbl.BackgroundTransparency = 1; cLbl.Size = UDim2.new(1, 0, 0, 0)
		cLbl.AutomaticSize = Enum.AutomaticSize.Y; cLbl.TextWrapped = true
		cLbl.TextXAlignment = Enum.TextXAlignment.Left; cLbl.Text = tostring(content or "")
		cLbl.TextColor3 = Style.ThemeColors.TextMain; cLbl.TextSize = 12
		if Style.MontserratMedium then cLbl.FontFace = Style.MontserratMedium else cLbl.Font = Enum.Font.GothamMedium end
		cLbl.Parent = card

		card.Parent = Style.NotifyHolder
		task.delay(3.2, function() if card and card.Parent then pcall(card.Destroy, card) end end)
	end)
end

local function SpawnLoop(loopKey, isEnabled, getDelay, stepFn)
	if State.IsUnloaded then return end
	State[loopKey] += 1
	local myId = State[loopKey]
	task.spawn(function()
		while not State.IsUnloaded and isEnabled() and State[loopKey] == myId do
			local customDelay = stepFn()
			local waitSec = tonumber(customDelay) or (type(getDelay) == "function" and getDelay() or getDelay)
			if waitSec <= 0.25 then
				task.wait(waitSec)
			else
				local waited = 0
				while not State.IsUnloaded and isEnabled() and State[loopKey] == myId and waited < waitSec do
					local dt = math.min(0.25, waitSec - waited)
					task.wait(dt)
					waited += dt
				end
			end
		end
	end)
end

--// 4. SHARED HELPERS
local function IsCrop(itemId, tool)
	if tool then
		if tool:GetAttribute("ToolKind") or tool:GetAttribute("Place") then return false end
		if tool:GetAttribute("PotatoType") or tool:FindFirstChild("PotatoInput") then return true end
	end
	if type(itemId) == "string" then
		if itemId == "Potato" then return true end
		if Mods.PotatoDesigns and Mods.PotatoDesigns:FindFirstChild(itemId) then return true end
	end
	return false
end

local function GetSeedPriority(itemId, tool)
	if type(itemId) == "string" and Maps.SeedPriorityMap[itemId] then return Maps.SeedPriorityMap[itemId] end
	if tool then
		local t = tonumber(tool:GetAttribute("Tier"))
		if t then return 1000 + t end
	end
	return 50
end

local function GetSprinklerPower(itemId)
	if type(itemId) ~= "string" then return 0 end
	if Mods.SprinklerRanges then
		if type(Mods.SprinklerRanges.Legacy) == "table" and Mods.SprinklerRanges.Legacy[itemId] then itemId = Mods.SprinklerRanges.Legacy[itemId] end
		if type(Mods.SprinklerRanges.GrowBoost) == "table" and type(Mods.SprinklerRanges.GrowBoost[itemId]) == "number" then return Mods.SprinklerRanges.GrowBoost[itemId] end
		if type(Mods.SprinklerRanges[itemId]) == "number" then return Maps.FallbackSprinklerBoost[itemId] or 1 end
	end
	return Maps.FallbackSprinklerBoost[itemId] or 0
end

local function IsSprinklerItem(itemId)
	if type(itemId) ~= "string" then return false end
	if Mods.SprinklerRanges then
		if type(Mods.SprinklerRanges.Legacy) == "table" and Mods.SprinklerRanges.Legacy[itemId] then return true end
		if type(Mods.SprinklerRanges[itemId]) == "number" then return true end
	end
	return Maps.FallbackSprinklerBoost[itemId] ~= nil
end

local function GetMyCash()
	local gold = LocalPlayer:GetAttribute("GoldCount")
	if type(gold) == "number" then return gold end
	local ls = LocalPlayer:FindFirstChild("leaderstats")
	local cash = ls and ls:FindFirstChild("Cash")
	return cash and cash.Value or 0
end

local function FindNearestShopModel(modelName)
	local shops = workspace:FindFirstChild("Shops")
	if not shops then return nil end
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local myPos = hrp and hrp.Position
	local bestObj, bestDist = nil, math.huge
	for _, obj in ipairs(shops:GetChildren()) do
		if obj.Name == modelName then
			if obj:GetAttribute("Owner") == LocalPlayer.UserId then return obj end
			if myPos then
				local ok, pivot = pcall(obj.GetPivot, obj)
				if ok and pivot then
					local d = (pivot.Position - myPos).Magnitude
					if d < bestDist then bestDist = d; bestObj = obj end
				end
			elseif not bestObj then
				bestObj = obj
			end
		end
	end
	return bestObj
end

local function FindBestHoe()
	local char, bp = LocalPlayer.Character, LocalPlayer:FindFirstChild("Backpack")
	if char then
		for _, obj in ipairs(char:GetChildren()) do
			if obj:IsA("Tool") and obj:GetAttribute("ToolKind") == "Hoe" then return obj end
		end
	end
	if bp then
		local best, bestTier = nil, -1
		for _, obj in ipairs(bp:GetChildren()) do
			if obj:IsA("Tool") and obj:GetAttribute("ToolKind") == "Hoe" then
				local tier = obj:GetAttribute("Tier") or 0
				if tier > bestTier then bestTier = tier; best = obj end
			end
		end
		return best
	end
	return nil
end

local function FindSeedTool()
	local targetId = Maps.SeedIdMap[Settings.SelectedSeed]
	local char, bp = LocalPlayer.Character, LocalPlayer:FindFirstChild("Backpack")
	local bestTool, bestPrio, bestEq, bestQty = nil, -1, false, -1
	for _, container in ipairs({ char, bp }) do
		if container then
			local isEq = (container == char)
			for _, obj in ipairs(container:GetChildren()) do
				if obj:IsA("Tool") then
					local itemId = obj:GetAttribute("ItemId")
					local qty = obj:GetAttribute("Quantity") or 0
					if itemId and qty > 0 and IsCrop(itemId, obj) then
						if targetId then
							if itemId == targetId then return obj end
						else
							local prio = GetSeedPriority(itemId, obj)
							if prio > bestPrio or (prio == bestPrio and ((isEq and not bestEq) or (isEq == bestEq and qty > bestQty))) then
								bestTool = obj; bestPrio = prio; bestEq = isEq; bestQty = qty
							end
						end
					end
				end
			end
		end
	end
	return bestTool
end

local function FindBestSprinklerTool()
	local char, bp = LocalPlayer.Character, LocalPlayer:FindFirstChild("Backpack")
	local bestTool, bestId, bestPower = nil, nil, 0
	for _, container in ipairs({ char, bp }) do
		if container then
			for _, obj in ipairs(container:GetChildren()) do
				if obj:IsA("Tool") then
					local itemId = obj:GetAttribute("ItemId")
					local qty = obj:GetAttribute("Quantity") or 0
					if itemId and qty > 0 and IsSprinklerItem(itemId) then
						local pwr = GetSprinklerPower(itemId)
						if pwr > bestPower or (pwr == bestPower and container == char) then
							bestPower = pwr; bestId = itemId; bestTool = obj
						end
					end
				end
			end
		end
	end
	return bestTool, bestId, bestPower
end

local function EquipToolSafe(tool)
	if not tool then return false end
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (char and hum) then return false end
	if tool.Parent ~= char then
		pcall(hum.EquipTool, hum, tool)
		task.wait(0.08)
	end
	return tool.Parent == char
end

--// 5. AUTO HARVEST, PLANT, CROP UPGRADE & SPRINKLERS
local FarmCache = {
	HarvestCooldown = setmetatable({}, { __mode = "k" }),
	PlantCooldown = setmetatable({}, { __mode = "k" }),
	CropReplaceCooldown = setmetatable({}, { __mode = "k" }),
	CropReplaceTries = setmetatable({}, { __mode = "k" }),
	SprinklerPlotCooldown = {},
	CachedMyTiles = {}, LastTileScan = 0,
	CachedSprinklerPlots = {}, LastPlotScan = 0, LastPlotTileCount = -1,
	NextUpgradeScan = 0
}

local function GetMyFarmTiles()
	local now = os.clock()
	if now - FarmCache.LastTileScan < 8 and #FarmCache.CachedMyTiles > 0 then return FarmCache.CachedMyTiles end
	FarmCache.LastTileScan = now
	table.clear(FarmCache.CachedMyTiles)
	local ft = workspace:FindFirstChild("FarmTiles")
	if not ft then return FarmCache.CachedMyTiles end
	local uid = LocalPlayer.UserId
	for _, strip in ipairs(ft:GetChildren()) do
		for _, tile in ipairs(strip:GetChildren()) do
			if tile:IsA("BasePart") and tile:GetAttribute("OwnerUserId") == uid and tile:GetAttribute("LandOwned") == true then
				table.insert(FarmCache.CachedMyTiles, tile)
			end
		end
	end
	return FarmCache.CachedMyTiles
end

local function GetMySprinklerPlots()
	if not (Mods.PlacementGrid and type(Mods.PlacementGrid.snap) == "function") then return FarmCache.CachedSprinklerPlots end
	local myTiles = GetMyFarmTiles()
	if #myTiles == 0 then return FarmCache.CachedSprinklerPlots end
	local now = os.clock()
	if #FarmCache.CachedSprinklerPlots > 0 and #myTiles == FarmCache.LastPlotTileCount and (now - FarmCache.LastPlotScan < 15) then
		return FarmCache.CachedSprinklerPlots
	end
	FarmCache.LastPlotScan = now
	FarmCache.LastPlotTileCount = #myTiles
	table.clear(FarmCache.CachedSprinklerPlots)
	local uid, seenKeys = LocalPlayer.UserId, {}
	for _, tile in ipairs(myTiles) do
		if tile.Parent and tile:GetAttribute("Tillable") ~= false then
			local gx, gz = tile:GetAttribute("GridX"), tile:GetAttribute("GridZ")
			if gx == nil or gz == nil or (gx % 5 == 0 and gz % 5 == 0) then
				local okS, snappedCF, gridKey, centerTile = pcall(Mods.PlacementGrid.snap, "farm", tile.Position, 0, "BasicSprinkler")
				if okS and snappedCF and gridKey and not seenKeys[gridKey] then
					if not centerTile or (centerTile:GetAttribute("OwnerUserId") == uid and centerTile:GetAttribute("LandOwned") == true) then
						seenKeys[gridKey] = true
						table.insert(FarmCache.CachedSprinklerPlots, { gridKey = gridKey, pos = snappedCF.Position, centerTile = centerTile })
					end
				end
			end
		end
	end
	return FarmCache.CachedSprinklerPlots
end

local function GetCropPosition(crop)
	local bcf = crop:GetAttribute("BaseCFrame")
	if typeof(bcf) == "CFrame" then return bcf.Position end
	local ok, pivot = pcall(crop.GetPivot, crop)
	return (ok and pivot) and pivot.Position or nil
end

local function DoHarvestStep()
	local cropsFolder = workspace:FindFirstChild("Crops")
	local harvestRemote = ReplicatedStorage:FindFirstChild("HarvestCrop")
	if not (cropsFolder and harvestRemote and harvestRemote:IsA("RemoteEvent")) then return false end
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp then return false end
	local canTP, now, uid, myPos = not (hum and hum.Sit), os.clock(), LocalPlayer.UserId, hrp.Position
	local nearestCrop, nearestPos, nearestDist = nil, nil, math.huge
	for _, crop in ipairs(cropsFolder:GetChildren()) do
		if crop:GetAttribute("Owner") == uid and crop:GetAttribute("Ready") == true then
			local cd = FarmCache.HarvestCooldown[crop]
			if not cd or now > cd then
				local cpos = GetCropPosition(crop)
				if cpos then
					local d = (cpos - myPos).Magnitude
					if (canTP or d <= 18) and d < nearestDist then
						nearestDist = d; nearestCrop = crop; nearestPos = cpos
					end
				end
			end
		end
	end
	if not nearestCrop then return false end
	local hoe = FindBestHoe()
	if hoe then EquipToolSafe(hoe) end
	if nearestDist > 14 then
		if canTP then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.CFrame = CFrame.new(nearestPos + Vector3.new(0, 3, 0))
			task.wait(0.12)
		else
			return false
		end
	end
	if State.IsUnloaded or State.IsSellingNow or State.IsShoppingNow or not Settings.AutoHarvest then return false end
	FarmCache.HarvestCooldown[nearestCrop] = os.clock() + 1.5
	if Mods.CropLookup and type(Mods.CropLookup.HarvestTargets) == "function" then
		local okT, targets = pcall(Mods.CropLookup.HarvestTargets, LocalPlayer, nearestCrop)
		if okT and type(targets) == "table" then
			for _, t in ipairs(targets) do FarmCache.HarvestCooldown[t] = os.clock() + 1.5 end
		end
	end
	pcall(harvestRemote.FireServer, harvestRemote, nearestCrop)
	return true
end

local function DoPlantStep()
	local plantRemote = ReplicatedStorage:FindFirstChild("PlantPotato")
	if not (plantRemote and plantRemote:IsA("RemoteEvent")) then return false end
	local seedTool = FindSeedTool()
	if not seedTool then return false end
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp then return false end
	local myTiles = GetMyFarmTiles()
	if #myTiles == 0 then return false end
	local canTP, now, myPos = not (hum and hum.Sit), os.clock(), hrp.Position
	local nearestTile, nearestDist, freeTiles = nil, math.huge, {}
	for _, tile in ipairs(myTiles) do
		if tile.Parent and tile:GetAttribute("Tilled") == true and not tile:GetAttribute("Planted") then
			local cd = FarmCache.PlantCooldown[tile]
			if not cd or now > cd then
				local d = (tile.Position - myPos).Magnitude
				if canTP or d <= 14 then
					table.insert(freeTiles, tile)
					if d < nearestDist then nearestDist = d; nearestTile = tile end
				end
			end
		end
	end
	if not nearestTile or not EquipToolSafe(seedTool) then return false end
	if nearestDist > 13 then
		if canTP then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.CFrame = CFrame.new(nearestTile.Position + Vector3.new(0, 3.5, 0))
			task.wait(0.1)
		else
			return false
		end
	end
	if State.IsUnloaded or State.IsSellingNow or State.IsShoppingNow or not Settings.AutoPlant then return false end
	local curPos, plantedAny, burstCount = hrp.Position, false, 0
	for _, tile in ipairs(freeTiles) do
		if State.IsUnloaded or State.IsSellingNow or State.IsShoppingNow or not Settings.AutoPlant or burstCount >= 28 or (seedTool:GetAttribute("Quantity") or 0) <= 0 then break end
		if tile.Parent and not tile:GetAttribute("Planted") and (tile.Position - curPos).Magnitude <= 13.5 then
			FarmCache.PlantCooldown[tile] = os.clock() + 1.5
			pcall(plantRemote.FireServer, plantRemote, tile)
			plantedAny = true; burstCount += 1
			task.wait(0.02)
		end
	end
	return plantedAny
end

local function DoCropUpgradeStep()
	if not Settings.AutoUpgradeCrops then return false end
	local now = os.clock()
	if now < FarmCache.NextUpgradeScan then return false end
	local cropsFolder = workspace:FindFirstChild("Crops")
	local replaceRemote = ReplicatedStorage:FindFirstChild("ReplaceCrop")
	if not (cropsFolder and replaceRemote and replaceRemote:IsA("RemoteEvent")) then return false end
	local seedTool = FindSeedTool()
	if not seedTool then FarmCache.NextUpgradeScan = now + 1.2; return false end
	local bestId = seedTool:GetAttribute("ItemId")
	if not bestId then return false end
	local bestPrio = GetSeedPriority(bestId, seedTool)
	local isManualSeed = Maps.SeedIdMap[Settings.SelectedSeed] ~= nil
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp then return false end
	local canTP, uid, myPos = not (hum and hum.Sit), LocalPlayer.UserId, hrp.Position
	local nearestCrop, nearestPos, nearestDist, lowestPlantedPrio, eligible = nil, nil, math.huge, math.huge, nil
	for _, crop in ipairs(cropsFolder:GetChildren()) do
		if crop:GetAttribute("Owner") == uid and crop:GetAttribute("PlantedAt") ~= nil and not (Settings.AutoHarvest and crop:GetAttribute("Ready") == true) then
			local cd = FarmCache.CropReplaceCooldown[crop]
			if not cd or now > cd then
				local plantedId = crop:GetAttribute("CropId") or "Potato"
				if plantedId ~= bestId then
					local plantedPrio = GetSeedPriority(plantedId, nil)
					if isManualSeed or plantedPrio < bestPrio then
						local cpos = GetCropPosition(crop)
						if cpos then
							local d = (cpos - myPos).Magnitude
							if canTP or d <= 19 then
								eligible = eligible or {}
								table.insert(eligible, { crop = crop, pos = cpos })
								if plantedPrio < lowestPlantedPrio or (plantedPrio == lowestPlantedPrio and d < nearestDist) then
									lowestPlantedPrio = plantedPrio; nearestDist = d; nearestCrop = crop; nearestPos = cpos
								end
							end
						end
					end
				end
			end
		end
	end
	if not nearestCrop then FarmCache.NextUpgradeScan = now + 1.5; return false end
	if not EquipToolSafe(seedTool) then return false end
	if nearestDist > 16 then
		if canTP then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.CFrame = CFrame.new(nearestPos + Vector3.new(0, 3.5, 0))
			task.wait(0.12)
		else
			return false
		end
	end
	if State.IsUnloaded or State.IsSellingNow or State.IsShoppingNow or not Settings.AutoUpgradeCrops then return false end
	local curPos, replacedAny, burstCount = hrp.Position, false, 0
	for _, entry in ipairs(eligible) do
		if State.IsUnloaded or State.IsSellingNow or State.IsShoppingNow or not Settings.AutoUpgradeCrops or burstCount >= 22 or (seedTool:GetAttribute("Quantity") or 0) <= 0 or seedTool.Parent ~= char then break end
		local crop = entry.crop
		if crop.Parent and (entry.pos - curPos).Magnitude <= 18 then
			local tries = (FarmCache.CropReplaceTries[crop] or 0) + 1
			FarmCache.CropReplaceTries[crop] = tries
			FarmCache.CropReplaceCooldown[crop] = os.clock() + (tries >= 2 and 30 or 2.2)
			pcall(replaceRemote.FireServer, replaceRemote, crop)
			replacedAny = true; burstCount += 1
			task.wait(0.03)
		end
	end
	return replacedAny
end

local function DoSprinklerStep()
	if not (Settings.AutoPlaceSprinklers or Settings.AutoUpgradeSprinklers) then return false end
	local placeRemote = ReplicatedStorage:FindFirstChild("PlaceItem")
	if not (placeRemote and placeRemote:IsA("RemoteEvent")) then return false end
	if LocalPlayer:GetAttribute("DataLoaded") == false or LocalPlayer:GetAttribute("FarmReady") == false then return false end
	local tool, itemId, bestPower = FindBestSprinklerTool()
	if not tool or bestPower <= 0 then return false end
	local plots = GetMySprinklerPlots()
	if #plots == 0 then return false end
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp then return false end
	local canTP, uid, placedMap = not (hum and hum.Sit), LocalPlayer.UserId, {}
	local placedFolder = workspace:FindFirstChild("Placed")
	if placedFolder then
		for _, obj in ipairs(placedFolder:GetChildren()) do
			if obj:GetAttribute("Owner") == uid then
				local gk = obj:GetAttribute("GridKey")
				if gk and IsSprinklerItem(obj:GetAttribute("ItemId")) then placedMap[gk] = obj end
			end
		end
	end
	local now, myPos, bestCandidate, bestExistingPower, bestDist = os.clock(), hrp.Position, nil, math.huge, math.huge
	for _, plot in ipairs(plots) do
		local cd = FarmCache.SprinklerPlotCooldown[plot.gridKey]
		if not cd or now > cd then
			local existing = placedMap[plot.gridKey]
			local existingPower = existing and GetSprinklerPower(existing:GetAttribute("ItemId")) or 0
			local wantsPlace = (existing == nil and Settings.AutoPlaceSprinklers) or (existing ~= nil and existingPower < bestPower and Settings.AutoUpgradeSprinklers)
			if wantsPlace then
				local d = (plot.pos - myPos).Magnitude
				if (canTP or d <= 24) and (existingPower < bestExistingPower or (existingPower == bestExistingPower and d < bestDist)) then
					bestExistingPower = existingPower; bestDist = d; bestCandidate = { plot = plot, existing = existing }
				end
			end
		end
	end
	if not bestCandidate or not EquipToolSafe(tool) then return false end
	local targetPos = bestCandidate.plot.pos
	if (targetPos - hrp.Position).Magnitude > 22 then
		if canTP then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.CFrame = CFrame.new(targetPos + Vector3.new(0, 4, 0))
			task.wait(0.14)
		else
			return false
		end
	end
	if State.IsUnloaded or State.IsSellingNow or State.IsShoppingNow or not (Settings.AutoPlaceSprinklers or Settings.AutoUpgradeSprinklers) then return false end
	FarmCache.SprinklerPlotCooldown[bestCandidate.plot.gridKey] = os.clock() + 2.5
	pcall(placeRemote.FireServer, placeRemote, itemId, targetPos, 0, bestCandidate.existing)
	return true
end

local function EnsureFarmLoop()
	if not (Settings.AutoHarvest or Settings.AutoPlant or Settings.AutoUpgradeCrops or Settings.AutoPlaceSprinklers or Settings.AutoUpgradeSprinklers) then
		State.FarmLoopId += 1; return
	end
	FarmCache.NextUpgradeScan = 0
	SpawnLoop("FarmLoopId", function()
		return Settings.AutoHarvest or Settings.AutoPlant or Settings.AutoUpgradeCrops or Settings.AutoPlaceSprinklers or Settings.AutoUpgradeSprinklers
	end, 0.45, function()
		if State.IsSellingNow or State.IsShoppingNow then return 0.25 end
		local didWork = false
		if Settings.AutoHarvest then didWork = DoHarvestStep() end
		if not State.IsUnloaded and not State.IsSellingNow and not State.IsShoppingNow and (Settings.AutoPlaceSprinklers or Settings.AutoUpgradeSprinklers) then
			didWork = DoSprinklerStep() or didWork
		end
		if not State.IsUnloaded and not State.IsSellingNow and not State.IsShoppingNow and Settings.AutoPlant then
			didWork = DoPlantStep() or didWork
		end
		if not State.IsUnloaded and not State.IsSellingNow and not State.IsShoppingNow and Settings.AutoUpgradeCrops then
			didWork = DoCropUpgradeStep() or didWork
		end
		return didWork and 0.1 or 0.45
	end)
end

--// 6. AUTO CLAIM PLAYTIME REWARDS
local PlaytimeFailCooldown = {}

local function IsPlaytimeRewardClaimed(claimedRaw, idx)
	return claimedRaw ~= "" and string.find(claimedRaw, "%f[%d]" .. tostring(idx) .. "%f[%D]") ~= nil
end

local function RunPlaytimeClaimPass()
	if State.IsUnloaded or not Mods.PlaytimeRewardsConfig then return end
	local ptRemote = ReplicatedStorage:FindFirstChild("PlaytimeReward")
	if not ptRemote or not ptRemote:IsA("RemoteFunction") then return end
	local playTime = tonumber(LocalPlayer:GetAttribute("PlayTime")) or 0
	local claimedRaw = tostring(LocalPlayer:GetAttribute("PlaytimeClaimed") or "")
	local now = os.clock()
	if type(Mods.PlaytimeRewardsConfig.Rewards) == "table" then
		for idx, rew in pairs(Mods.PlaytimeRewardsConfig.Rewards) do
			if State.IsUnloaded or not Settings.AutoClaimPlaytime then return end
			if type(rew) == "table" and not rew.retired and not IsPlaytimeRewardClaimed(claimedRaw, idx) and playTime >= ((tonumber(rew.at) or 0) * 60) then
				local cd = PlaytimeFailCooldown[idx]
				if not cd or now > cd then
					local ok, success, msg = pcall(ptRemote.InvokeServer, ptRemote, "Claim", idx)
					if ok and success then
						PlaytimeFailCooldown[idx] = os.clock() + 30
						Notify("Playtime Reward", "card_giftcard", msg or ("Claimed gift #" .. tostring(idx) .. "!"))
						task.wait(0.35)
					else
						PlaytimeFailCooldown[idx] = os.clock() + 15
					end
				end
			end
		end
	end
	local petIdx = Mods.PlaytimeRewardsConfig.PET_INDEX
	if petIdx ~= nil and type(Mods.PlaytimeRewardsConfig.specialState) == "function" then
		local okS, state = pcall(Mods.PlaytimeRewardsConfig.specialState, LocalPlayer)
		if okS and state == "ready" then
			local cd = PlaytimeFailCooldown[petIdx]
			if not cd or os.clock() > cd then
				local ok, success, msg = pcall(ptRemote.InvokeServer, ptRemote, "Claim", petIdx)
				if ok and success then
					PlaytimeFailCooldown[petIdx] = os.clock() + 30
					Notify("Playtime Reward", "card_giftcard", msg or "Claimed Exclusive Egg Reward!")
				else
					PlaytimeFailCooldown[petIdx] = os.clock() + 15
				end
			end
		end
	end
end

local function StartPlaytimeLoop()
	SpawnLoop("PlaytimeLoopId", function() return Settings.AutoClaimPlaytime end, 5, RunPlaytimeClaimPass)
end

--// 7. REBIRTH LOGIC + SKIP REWARD POPUP
local OriginalRewardShow = nil
if type(Mods.RewardScreen) == "table" and type(Mods.RewardScreen.show) == "function" then
	if not (type(table.isfrozen) == "function" and table.isfrozen(Mods.RewardScreen)) then
		OriginalRewardShow = Mods.RewardScreen.show
		Mods.RewardScreen.show = function(items, opts, ...)
			if not State.IsUnloaded and Settings.AutoRebirth and type(opts) == "table" and type(opts.title) == "string" and string.find(string.upper(opts.title), "REBIRTH") then
				return
			end
			return OriginalRewardShow(items, opts, ...)
		end
	end
end

local function AutoClickNextPopup()
	task.spawn(function()
		local pgui = LocalPlayer:FindFirstChild("PlayerGui")
		if not pgui then return end
		for _ = 1, 18 do
			if State.IsUnloaded then return end
			local clicked = false
			for _, gui in ipairs(pgui:GetChildren()) do
				if gui:IsA("ScreenGui") and gui.Enabled and string.find(string.lower(gui.Name), "reward") then
					for _, obj in ipairs(gui:GetDescendants()) do
						if obj:IsA("GuiButton") and obj.Visible then
							local txt = obj:IsA("TextButton") and obj.Text or (obj:FindFirstChildWhichIsA("TextLabel") and obj:FindFirstChildWhichIsA("TextLabel").Text or "")
							local lowerTxt = string.lower(txt)
							if string.find(lowerTxt, "next") or string.find(lowerTxt, "awesome") then
								clicked = true
								if type(getconnections) == "function" then
									for _, conn in ipairs(getconnections(obj.Activated)) do pcall(conn.Fire, conn) end
									for _, conn in ipairs(getconnections(obj.MouseButton1Click)) do pcall(conn.Fire, conn) end
								elseif type(firesignal) == "function" then
									pcall(firesignal, obj.Activated); pcall(firesignal, obj.MouseButton1Click)
								end
							end
						end
					end
				end
			end
			if clicked then task.wait(0.25) else task.wait(0.2) end
		end
	end)
end

local function TryRebirth()
	if State.IsUnloaded then return false, false, "Unloaded" end
	local rebirthRemote = ReplicatedStorage:FindFirstChild("RebirthRequest")
	if not rebirthRemote or not rebirthRemote:IsA("RemoteFunction") then return false, false, "RebirthRequest not found" end
	return pcall(rebirthRemote.InvokeServer, rebirthRemote, "Gold", 1)
end

local function StartAutoRebirthLoop()
	SpawnLoop("RebirthLoopId", function() return Settings.AutoRebirth end, function() return Settings.RebirthInterval end, function()
		local ok, success = TryRebirth()
		if not State.IsUnloaded and ok and success then
			Notify("Rebirth", "autorenew", "Rebirth successful!")
			AutoClickNextPopup()
		end
	end)
end

--// 8. AUTO SELL LOGIC
local function NeedsRetry(reason)
	if type(reason) ~= "string" then return false end
	local r = string.lower(reason)
	return string.find(r, "slow") or string.find(r, "close") or string.find(r, "near") or string.find(r, "stand") or string.find(r, "shop") or string.find(r, "far") or string.find(r, "reach")
end

local function SellAllCrops()
	if State.IsUnloaded then return 0, nil end
	if State.IsSellingNow or State.IsShoppingNow then return 0, "Busy..." end
	local shopRequest = ReplicatedStorage:FindFirstChild("ShopRequest")
	if not shopRequest or not shopRequest:IsA("RemoteFunction") then return 0, "ShopRequest not found" end
	State.IsSellingNow = true
	local cropsToSell, handledIds = {}, {}
	for _, container in ipairs({ LocalPlayer:FindFirstChild("Backpack"), LocalPlayer.Character }) do
		if container then
			for _, obj in ipairs(container:GetChildren()) do
				if obj:IsA("Tool") then
					local itemId = obj:GetAttribute("ItemId")
					if itemId and not handledIds[itemId] and IsCrop(itemId, obj) then
						handledIds[itemId] = true
						local total = (type(Mods.ItemInfo) == "table" and Mods.ItemInfo[itemId] and Mods.ItemInfo[itemId].count) and (LocalPlayer:GetAttribute(Mods.ItemInfo[itemId].count) or 0) or (obj:GetAttribute("Quantity") or 0)
						local toSell = math.floor(total - Settings.SellKeepAmount)
						if toSell > 0 then table.insert(cropsToSell, { id = itemId, amount = toSell }) end
					end
				end
			end
		end
	end
	if type(Mods.ItemInfo) == "table" then
		for itemId, info in pairs(Mods.ItemInfo) do
			if not handledIds[itemId] and type(info) == "table" and info.count and IsCrop(itemId, nil) then
				handledIds[itemId] = true
				local toSell = math.floor((LocalPlayer:GetAttribute(info.count) or 0) - Settings.SellKeepAmount)
				if toSell > 0 then table.insert(cropsToSell, { id = itemId, amount = toSell }) end
			end
		end
	end
	if #cropsToSell == 0 then State.IsSellingNow = false; return 0, nil end
	table.sort(cropsToSell, function(a, b) return a.amount > b.amount end)
	local savedCFrame, didTeleport = nil, false
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hrp and (not hum or not hum.Sit) then
		local stand = FindNearestShopModel("SellStand")
		if stand then
			local okPivot, standPivot = pcall(stand.GetPivot, stand)
			if okPivot and standPivot and (hrp.Position - standPivot.Position).Magnitude > 15 then
				savedCFrame = hrp.CFrame
				hrp.AssemblyLinearVelocity = Vector3.zero
				hrp.CFrame = standPivot + Vector3.new(0, 4, 0)
				didTeleport = true; task.wait(0.45)
			end
		end
	end
	local soldCount, lastError = 0, nil
	for idx, entry in ipairs(cropsToSell) do
		if State.IsUnloaded then break end
		local ok, success, reason = pcall(shopRequest.InvokeServer, shopRequest, "Sell", entry.id, entry.amount)
		if ok and not success and NeedsRetry(reason) and not State.IsUnloaded then
			task.wait(0.75)
			ok, success, reason = pcall(shopRequest.InvokeServer, shopRequest, "Sell", entry.id, entry.amount)
		end
		if ok and success then soldCount += entry.amount else lastError = ok and (reason or "Sell failed") or tostring(success) end
		if idx < #cropsToSell and not State.IsUnloaded then task.wait(0.8) end
	end
	if didTeleport and savedCFrame and hrp and hrp.Parent then
		hrp.AssemblyLinearVelocity = Vector3.zero; hrp.CFrame = savedCFrame
	end
	State.IsSellingNow = false
	return soldCount, lastError
end

local function StartAutoSellLoop()
	SpawnLoop("SellLoopId", function() return Settings.AutoSell end, function() return Settings.SellInterval end, function()
		local sold, err = SellAllCrops()
		if not State.IsUnloaded then
			if sold > 0 then Notify("Auto Sell", "attach_money", "Sold " .. sold .. " crops!")
			elseif err and err ~= "Busy..." then Notify("Auto Sell", "info", err) end
		end
	end)
end

--// 9. AUTO BUY SHOP LOGIC
local ShopOwnedPermanent, ShopBlockedIds = {}, {}

local function GetOwnedItemCount(itemId)
	if type(Mods.ItemInfo) == "table" and type(Mods.ItemInfo[itemId]) == "table" and Mods.ItemInfo[itemId].count then
		local cnt = LocalPlayer:GetAttribute(Mods.ItemInfo[itemId].count)
		if type(cnt) == "number" then return cnt end
	end
	local total = 0
	for _, container in ipairs({ LocalPlayer:FindFirstChild("Backpack"), LocalPlayer.Character }) do
		if container then
			for _, obj in ipairs(container:GetChildren()) do
				if obj:IsA("Tool") and obj:GetAttribute("ItemId") == itemId then total += (obj:GetAttribute("Quantity") or 1) end
			end
		end
	end
	return total
end

local function IsShopItemEnabled(cat)
	return (cat == "Harvest" and Settings.AutoBuyHarvest) or (cat == "Water" and Settings.AutoBuyWater) or (cat == "Seeds" and Settings.AutoBuySeeds)
end

local function GetShopItemsToBuy()
	local toBuy = {}
	if not (Mods.ShopConfig and type(Mods.ShopConfig.ITEMS) == "table") then return toBuy end
	local myCash, seedCandidates = GetMyCash(), {}
	local farmBusy = Settings.AutoHarvest or Settings.AutoPlant or Settings.AutoUpgradeCrops or Settings.AutoPlaceSprinklers or Settings.AutoUpgradeSprinklers
	local maxBatch = (Settings.UnlimitedPotatoBuy and farmBusy) and 25 or 10
	for _, item in ipairs(Mods.ShopConfig.ITEMS) do
		if type(item) == "table" and item.id and IsShopItemEnabled(item.category) and not ShopBlockedIds[item.id] then
			if (Mods.ShopConfig.ARCHIVED and Mods.ShopConfig.ARCHIVED[item.id]) or item.robux or item.devProduct or item.gamepass or (item.currency and item.currency ~= "Gold" and item.currency ~= "Cash") then
				ShopBlockedIds[item.id] = true
			else
				local okVis, vis = pcall(Mods.ShopConfig.visible, LocalPlayer, item)
				local okLock, locked = pcall(Mods.ShopConfig.isLocked, LocalPlayer, item)
				if (not okVis or vis == true) and (not okLock or locked == false) then
					local owned = GetOwnedItemCount(item.id)
					local okP, price = pcall(Mods.ShopConfig.priceFor, LocalPlayer, item.price, item)
					price = (okP and type(price) == "number") and price or (tonumber(item.price) or 0)
					if item.category == "Seeds" then
						if price >= 0 and myCash >= price then
							local isUnlimited = Settings.UnlimitedPotatoBuy == true
							if isUnlimited or owned < Settings.ShopBuyLimit then
								local batch = isUnlimited and maxBatch or math.max(1, math.min(maxBatch, Settings.ShopBuyLimit - owned))
								if price > 0 then batch = math.min(batch, math.floor(myCash / price)) end
								if batch >= 1 then table.insert(seedCandidates, { id = item.id, cat = item.category, price = price, prio = GetSeedPriority(item.id, nil), batch = batch }) end
							end
						end
					else
						local limit = (item.category == "Harvest") and 1 or Settings.ShopBuyLimit
						if item.category == "Harvest" and (ShopOwnedPermanent[item.id] or owned >= 1) then
							ShopOwnedPermanent[item.id] = true
						elseif owned < limit and price >= 0 and myCash >= price then
							table.insert(toBuy, { id = item.id, cat = item.category, price = price, batch = 1 })
						end
					end
				end
			end
		end
	end
	if #seedCandidates > 0 then
		table.sort(seedCandidates, function(a, b) return a.prio ~= b.prio and a.prio > b.prio or a.price > b.price end)
		if Settings.BuyOnlyBestPotato then table.insert(toBuy, seedCandidates[1])
		else for _, sc in ipairs(seedCandidates) do table.insert(toBuy, sc) end end
	end
	return toBuy
end

local function RunShopAutoBuyPass()
	if State.IsUnloaded or State.IsSellingNow or State.IsShoppingNow or not (Settings.AutoBuyHarvest or Settings.AutoBuyWater or Settings.AutoBuySeeds) then return end
	local shopRequest = ReplicatedStorage:FindFirstChild("ShopRequest")
	if not shopRequest or not shopRequest:IsA("RemoteFunction") then return end
	local items = GetShopItemsToBuy()
	if #items == 0 then return end
	State.IsShoppingNow = true
	local savedCFrame, didTeleport = nil, false
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hrp and (not hum or not hum.Sit) then
		local buyShop = FindNearestShopModel("BuyShop")
		if buyShop then
			local okPivot, shopPivot = pcall(buyShop.GetPivot, buyShop)
			if okPivot and shopPivot and (hrp.Position - shopPivot.Position).Magnitude > 16 then
				savedCFrame = hrp.CFrame; hrp.AssemblyLinearVelocity = Vector3.zero
				hrp.CFrame = shopPivot + Vector3.new(0, 4, 0); didTeleport = true; task.wait(0.45)
			end
		end
	end
	for idx, entry in ipairs(items) do
		if State.IsUnloaded then break end
		local batchCount, boughtCount = math.max(1, tonumber(entry.batch) or 1), 0
		for step = 1, batchCount do
			if State.IsUnloaded or not IsShopItemEnabled(entry.cat) or (entry.price > 0 and GetMyCash() < entry.price) then break end
			local ok, success, reason = pcall(shopRequest.InvokeServer, shopRequest, "BuyItem", entry.id)
			if ok and not success and NeedsRetry(reason) and not State.IsUnloaded then
				task.wait(0.75); ok, success, reason = pcall(shopRequest.InvokeServer, shopRequest, "BuyItem", entry.id)
			end
			if ok and success then
				boughtCount += 1
				if entry.cat == "Harvest" then ShopOwnedPermanent[entry.id] = true; break end
				if step < batchCount then task.wait(0.12) end
			else
				if ok and type(reason) == "string" then
					local rl = string.lower(reason)
					if string.find(rl, "already own") then ShopOwnedPermanent[entry.id] = true
					elseif string.find(rl, "archived") or string.find(rl, "unavailable") or string.find(rl, "not for sale") or string.find(rl, "robux") then ShopBlockedIds[entry.id] = true end
				end
				break
			end
		end
		if boughtCount > 0 then
			local amountTag = boughtCount > 1 and (tostring(boughtCount) .. "x ") or ""
			if State.ShopStatusParagraph then
				pcall(State.ShopStatusParagraph.Set, State.ShopStatusParagraph, { Title = "Last Auto-Bought", Text = amountTag .. entry.id .. " (" .. entry.cat .. ")" })
			end
			Notify("Auto Buy", "shopping_cart", "Bought " .. amountTag .. entry.id .. "!")
		end
		if idx < #items and not State.IsUnloaded then task.wait(0.5) end
	end
	if didTeleport and savedCFrame and hrp and hrp.Parent then hrp.AssemblyLinearVelocity = Vector3.zero; hrp.CFrame = savedCFrame end
	State.IsShoppingNow = false
end

local function EnsureShopLoop()
	if not (Settings.AutoBuyHarvest or Settings.AutoBuyWater or Settings.AutoBuySeeds) then State.ShopLoopId += 1; return end
	SpawnLoop("ShopLoopId", function() return Settings.AutoBuyHarvest or Settings.AutoBuyWater or Settings.AutoBuySeeds end, function()
		local farmBusy = Settings.AutoHarvest or Settings.AutoPlant or Settings.AutoUpgradeCrops or Settings.AutoPlaceSprinklers or Settings.AutoUpgradeSprinklers
		return (Settings.AutoBuySeeds and Settings.UnlimitedPotatoBuy) and (farmBusy and 5.0 or 0.6) or Settings.ShopCheckInterval
	end, RunShopAutoBuyPass)
end

--// 10. AUTO HATCH + PETS
local function FindPetInfo(petId)
	if not (Mods.MinionConfig and Mods.MinionConfig.Pets) or petId == nil then return nil end
	if type(Mods.MinionConfig.Pets[petId]) == "table" then return Mods.MinionConfig.Pets[petId] end
	for _, entry in ipairs(Mods.MinionConfig.Pets) do
		if type(entry) == "table" and (entry.id == petId or entry.Id == petId or entry.name == petId) then return entry end
	end
	return nil
end

local function GetPetText(reveal, rawRes)
	local autoSoldTag = (type(rawRes) == "table" and (rawRes.autoSold or rawRes.sold)) and " [Auto-Sold]" or ""
	if reveal == nil then return "Pet Hatched" .. autoSoldTag end
	local petId, extraTag = reveal, ""
	if type(reveal) == "table" then
		petId = reveal.id or reveal.pet or reveal.petId or reveal[1]
		if reveal.shiny or reveal.isShiny then extraTag = " [SHINY]"
		elseif reveal.variant then extraTag = " [" .. tostring(reveal.variant) .. "]" end
	end
	local info = FindPetInfo(petId)
	if info then
		local pname = info.name or info.Name or info.title or tostring(petId)
		local prarity = info.rarity or info.Rarity
		return tostring(pname) .. (prarity and (" (" .. tostring(prarity) .. ")") or "") .. extraTag .. autoSoldTag
	end
	return "Pet #" .. tostring(petId) .. extraTag .. autoSoldTag
end

local function UpdateEggStatus(petText)
	State.TotalEggsOpened += 1
	if State.EggStatusParagraph then
		pcall(State.EggStatusParagraph.Set, State.EggStatusParagraph, { Title = "Last Hatched", Text = petText .. "\nEgg: " .. Settings.SelectedEgg .. "  |  Opened: " .. State.TotalEggsOpened })
	end
end

local function HatchOneEgg(eggKey)
	if State.IsUnloaded then return false, "Unloaded" end
	local minionRemote = ReplicatedStorage:FindFirstChild("MinionRequest")
	if not minionRemote or not minionRemote:IsA("RemoteFunction") then return false, "MinionRequest not found" end
	local ok, res = pcall(minionRemote.InvokeServer, minionRemote, "Hatch", eggKey)
	if not ok then return false, tostring(res) end
	if type(res) == "table" then
		if res.reveal ~= nil then return true, GetPetText(res.reveal, res) end
		local msg = res.message or res.msg or res.error or res.err
		return false, msg and tostring(msg) or "Could not hatch egg"
	end
	return false, tostring(res)
end

local function EquipBestPets()
	if State.IsUnloaded then return false end
	local minionRemote = ReplicatedStorage:FindFirstChild("MinionRequest")
	return (minionRemote and minionRemote:IsA("RemoteFunction")) and pcall(minionRemote.InvokeServer, minionRemote, "EquipBest") or false
end

local function MergeAllPets()
	if State.IsUnloaded then return false end
	local minionRemote = ReplicatedStorage:FindFirstChild("MinionRequest")
	return (minionRemote and minionRemote:IsA("RemoteFunction")) and pcall(minionRemote.InvokeServer, minionRemote, "MergeAll") or false
end

local function StartEquipBestLoop() SpawnLoop("EquipBestLoopId", function() return Settings.AutoEquipBest end, 5, EquipBestPets) end
local function StartMergeAllLoop() SpawnLoop("MergeAllLoopId", function() return Settings.AutoMergeAll end, 5, MergeAllPets) end

local function StartAutoEggLoop()
	SpawnLoop("EggLoopId", function() return Settings.AutoEgg end, function() return Settings.EggInterval end, function()
		local ok, msg = HatchOneEgg(Maps.EggKeyMap[Settings.SelectedEgg] or "Farm")
		if State.IsUnloaded then return end
		if ok then
			UpdateEggStatus(msg)
			if Settings.EggNotify then Notify("Hatched!", "pets", msg) end
		elseif type(msg) == "string" then
			local lower = string.lower(msg)
			if string.find(lower, "slow") then return 1.0
			elseif string.find(lower, "full") then Notify("Auto Hatch Paused", "warning", msg); return 2.0 end
		end
	end)
end

local function ToggleAutoEggPerKeybind()
	if State.IsUnloaded then return end
	local newState = not Settings.AutoEgg
	if State.AutoEggToggle and type(State.AutoEggToggle.Set) == "function" then
		if not pcall(State.AutoEggToggle.Set, State.AutoEggToggle, { CurrentValue = newState }) then pcall(State.AutoEggToggle.Set, State.AutoEggToggle, newState) end
	end
	if Settings.AutoEgg ~= newState then
		Settings.AutoEgg = newState
		if newState then StartAutoEggLoop() else State.EggLoopId += 1 end
	end
	Notify("Auto Hatch", "pets", Settings.AutoEgg and "Auto Hatch: ON" or "Auto Hatch: OFF")
end

--// 11. RAIN TRACKER & ANTI-AFK
local VirtualUser = nil
pcall(function() VirtualUser = game:GetService("VirtualUser") end)
local AntiAfkConn, AntiAfkLoopId = nil, 0

local function TriggerAntiAfk()
	if State.IsUnloaded or not Settings.AntiAFK then return end
	local ok = VirtualUser and pcall(function() VirtualUser:CaptureController(); VirtualUser:ClickButton2(Vector2.new()) end)
	if not ok then
		pcall(function()
			local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
			if hum and not hum.Sit then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
		end)
	end
end

local function StopAntiAfk()
	AntiAfkLoopId += 1
	if AntiAfkConn then pcall(AntiAfkConn.Disconnect, AntiAfkConn); AntiAfkConn = nil end
end

local function StartAntiAfk()
	StopAntiAfk()
	if State.IsUnloaded or not Settings.AntiAFK then return end
	pcall(function() AntiAfkConn = LocalPlayer.Idled:Connect(TriggerAntiAfk) end)
	local myId = AntiAfkLoopId
	task.spawn(function()
		while not State.IsUnloaded and Settings.AntiAFK and AntiAfkLoopId == myId do
			local waited = 0
			while not State.IsUnloaded and Settings.AntiAFK and AntiAfkLoopId == myId and waited < 720 do task.wait(2); waited += 2 end
			if not State.IsUnloaded and Settings.AntiAFK and AntiAfkLoopId == myId then TriggerAntiAfk() end
		end
	end)
end

local function GetRainStatus()
	local worldTime = ReplicatedStorage:FindFirstChild("WorldTime")
	if not (Mods.WorldDayNight and worldTime) then return "Weather data unavailable", false, nil, nil end
	local ok, phase, daySec, nightSec = pcall(Mods.WorldDayNight.GetPhase, worldTime, workspace:GetServerTimeNow())
	if not ok or type(phase) ~= "number" then return "Syncing server clock...", false, nil, nil end
	daySec = daySec or 334; nightSec = nightSec or 30
	local timeScale = tonumber(worldTime:GetAttribute("TimeScale")) or 1
	if timeScale <= 0 then timeScale = 1 end
	local cycleLen = daySec + nightSec
	local posInCycle = phase % cycleLen
	if posInCycle >= daySec then
		local leftSec = math.max(0, math.ceil((cycleLen - posInCycle) / timeScale))
		local isStorm = worldTime:GetAttribute("Thunderstorm") == true
		local okW, wType = pcall(Mods.WorldDayNight.WeatherAt, phase, daySec, nightSec)
		local eventName = isStorm and "STORM! (10x Growth)" or ((okW and wType == "snow") and "SNOWSTORM! (5x Growth)" or "RAIN! (5x Growth)")
		return string.format("ACTIVE: %s  |  Ends in %d:%02d", eventName, leftSec // 60, leftSec % 60), true, eventName, 0
	else
		local untilSec = math.max(0, math.ceil((daySec - posInCycle) / timeScale))
		return string.format("Next Rain in %d:%02d  |  Duration: %ds", untilSec // 60, untilSec % 60, math.ceil(nightSec / timeScale)), false, nil, untilSec
	end
end

local function StartRainTrackerLoop()
	task.spawn(function()
		local wasRaining, alerted30s, lastTitle, lastText = false, false, nil, nil
		while not State.IsUnloaded do
			local text, isActive, eventName, untilSec = GetRainStatus()
			local title = isActive and "Weather Event (ACTIVE)" or "Weather Event"
			if State.RainParagraph and (title ~= lastTitle or text ~= lastText) then
				lastTitle = title; lastText = text
				pcall(State.RainParagraph.Set, State.RainParagraph, { Title = title, Text = text })
			end
			if isActive then
				alerted30s = false
				if not wasRaining and Settings.RainNotify then Notify("Weather Event Started!", "water_drop", eventName or "RAIN! (5x Growth)") end
			elseif type(untilSec) == "number" then
				if untilSec > 35 then alerted30s = false
				elseif untilSec <= 30 and untilSec > 0 and not alerted30s then
					alerted30s = true
					if Settings.RainNotify then Notify("Rain Alert", "water_drop", "Rain Event starting in " .. untilSec .. "s!") end
				end
			end
			wasRaining = isActive
			task.wait(1)
		end
	end)
end

--// 12. THEME, UNBIND, BADGES, LOGO, BLUR-FIX, MOBILE & HOME LAYOUT
Style = {
	HookedHomeObjs = setmetatable({}, { __mode = "k" }),
	HookedBindLabels = setmetatable({}, { __mode = "k" }),
	HookedDiscordBtns = setmetatable({}, { __mode = "k" }),
	HookedCloseBtns = setmetatable({}, { __mode = "k" }),
	BindBoxOriginals = setmetatable({}, { __mode = "k" }),
	StyledColorObjs = setmetatable({}, { __mode = "k" }),
	StyledGradients = setmetatable({}, { __mode = "k" }),
	IsRepositioningFriends = false, SavedFriendsTargetY = nil,
	LogoCheckStarted = false, LogoAppliedToButton = false, LogoErrorShown = false,
	HomeHooksDone = false, CloseBtnDone = false, MobileScaleHooked = false,
	LunaRootGui = nil, LunaMainFrame = nil, OrigMainSize = nil, IsMenuHidden = false,
	NotifyGui = nil, NotifyHolder = nil, MobileToggleGui = nil,
	HiddenMenuObjects = {}, LastMenuBindChange = 0, MenuToggleConn = nil, ViewportConn = nil,
	AcrylicEffects = {}, AcrylicParts = {},
	AcrylicOrigEnabled = setmetatable({}, { __mode = "k" }),
	AcrylicOrigTrans = setmetatable({}, { __mode = "k" }),
	AcrylicEnforceConn = nil,
	SectionTitles = { ["Weather"] = true, ["Auto Farm"] = true, ["Auto Sprinklers"] = true, ["Auto Sell"] = true, ["Rebirth"] = true, ["Auto Buy Shop"] = true, ["Pets"] = true, ["Playtime Rewards"] = true, ["Egg Opener"] = true, ["Keybinds"] = true, ["Configurations"] = true, ["Script"] = true },
	ButtonBadgeConfig = { ["Unload Script"] = { text = "Exit", isDanger = true }, ["Sell All Now"] = { text = "Run", isDanger = false }, ["Equip Best Now"] = { text = "Run", isDanger = false }, ["Merge All Now"] = { text = "Run", isDanger = false }, ["Save / Overwrite Config"] = { text = "Save", isDanger = false }, ["Load Config"] = { text = "Load", isDanger = false }, ["Set as Autoload"] = { text = "Auto", isDanger = false }, ["Clear Autoload"] = { text = "Off", isDanger = false }, ["Delete Config"] = { text = "Del", isDanger = true } },
	ThemeColors = { BgDeep = Color3.fromRGB(13, 16, 22), BgMid = Color3.fromRGB(19, 24, 33), BgCard = Color3.fromRGB(26, 32, 43), Stroke = Color3.fromRGB(50, 62, 78), Accent = Color3.fromRGB(88, 222, 158), TextMain = Color3.fromRGB(238, 244, 248) }
}

do
	local okM, fM = pcall(Font.new, "rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Medium)
	local okS, fS = pcall(Font.new, "rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)
	local okB, fB = pcall(Font.new, "rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold)
	Style.MontserratMedium = okM and fM or nil
	Style.MontserratSemi = okS and fS or nil
	Style.MontserratBold = okB and fB or nil
end

function Style.SafeGetChildren(inst)
	local ok, res = pcall(inst.GetChildren, inst)
	return (ok and type(res) == "table") and res or {}
end

function Style.SafeGetDescendants(inst)
	local ok, res = pcall(inst.GetDescendants, inst)
	if ok and type(res) == "table" then return res end
	local out = {}
	local function walk(node, depth)
		if depth > 12 then return end
		for _, child in ipairs(Style.SafeGetChildren(node)) do table.insert(out, child); walk(child, depth + 1) end
	end
	walk(inst, 0)
	return out
end

function Style.CollectLunaAcrylic()
	for _, obj in ipairs(Style.SafeGetChildren(Lighting)) do
		if not PreLunaSnapshot.Lighting[obj] and (obj:IsA("DepthOfFieldEffect") or obj:IsA("BlurEffect")) then Style.AcrylicEffects[obj] = true end
	end
	local cam = workspace.CurrentCamera
	if cam then
		for _, obj in ipairs(Style.SafeGetChildren(cam)) do
			if not PreLunaSnapshot.Camera[obj] then
				if obj:IsA("BasePart") then
					if obj.Material == Enum.Material.Glass or obj.Transparency >= 0.8 then Style.AcrylicParts[obj] = true end
				elseif obj:IsA("Folder") or obj:IsA("Model") then
					for _, desc in ipairs(Style.SafeGetDescendants(obj)) do
						if desc:IsA("BasePart") and (desc.Material == Enum.Material.Glass or desc.Transparency >= 0.8) then Style.AcrylicParts[desc] = true end
					end
				end
			end
		end
	end
end

function Style.SetAcrylicVisible(show)
	Style.CollectLunaAcrylic()
	if not show then
		for eff in pairs(Style.AcrylicEffects) do
			if eff and eff.Parent then
				if Style.AcrylicOrigEnabled[eff] == nil then Style.AcrylicOrigEnabled[eff] = eff.Enabled end
				pcall(function() eff.Enabled = false end)
			end
		end
		for part in pairs(Style.AcrylicParts) do
			if part and part.Parent then
				if Style.AcrylicOrigTrans[part] == nil then Style.AcrylicOrigTrans[part] = part.Transparency end
				pcall(function() part.LocalTransparencyModifier = 1; part.Transparency = 1 end)
			end
		end
		if not Style.AcrylicEnforceConn then
			Style.AcrylicEnforceConn = RunService.RenderStepped:Connect(function()
				if State.IsUnloaded or not Style.IsMenuHidden then
					if Style.AcrylicEnforceConn then Style.AcrylicEnforceConn:Disconnect(); Style.AcrylicEnforceConn = nil end
					return
				end
				for eff in pairs(Style.AcrylicEffects) do if eff and eff.Parent and eff.Enabled then eff.Enabled = false end end
				for part in pairs(Style.AcrylicParts) do
					if part and part.Parent then
						if part.LocalTransparencyModifier ~= 1 then part.LocalTransparencyModifier = 1 end
						if part.Transparency ~= 1 then part.Transparency = 1 end
					end
				end
			end)
		end
	else
		if Style.AcrylicEnforceConn then pcall(Style.AcrylicEnforceConn.Disconnect, Style.AcrylicEnforceConn); Style.AcrylicEnforceConn = nil end
		for eff in pairs(Style.AcrylicEffects) do
			if eff and eff.Parent then local orig = Style.AcrylicOrigEnabled[eff]; pcall(function() eff.Enabled = (orig ~= nil) and orig or true end) end
		end
		for part in pairs(Style.AcrylicParts) do
			if part and part.Parent then
				local origT = Style.AcrylicOrigTrans[part]
				pcall(function() part.LocalTransparencyModifier = 0; if origT ~= nil then part.Transparency = origT end end)
			end
		end
	end
end

function Style.ResolveRootFromLeaf(leaf)
	local cur, lastValid = leaf, leaf
	while cur do
		local parent = nil
		pcall(function() parent = cur.Parent end)
		if not parent then break end
		local okType, isSG = pcall(cur.IsA, cur, "ScreenGui")
		local okName, nm = pcall(function() return cur.Name end)
		if okType and isSG and okName and nm ~= "RobloxGui" then return cur end
		local okPName, pnm = pcall(function() return parent.Name end)
		if parent == CoreGui or parent == game or (okPName and pnm == "RobloxGui") or (okPName and pnm == "PlayerGui") then return cur end
		local okGuiObj, isGuiObj = pcall(cur.IsA, cur, "GuiObject")
		if okGuiObj and isGuiObj then lastValid = cur end
		cur = parent
	end
	return lastValid
end

function Style.FindRootGuiInTables(tablesToCheck)
	local visited = {}
	local function scanTbl(tbl, depth)
		if type(tbl) ~= "table" or visited[tbl] or depth > 4 then return nil end
		visited[tbl] = true
		for _, v in pairs(tbl) do
			if typeof(v) == "Instance" then
				local okRoot, root = pcall(Style.ResolveRootFromLeaf, v)
				if okRoot and root then return root end
			elseif type(v) == "table" then
				local found = scanTbl(v, depth + 1)
				if found then return found end
			end
		end
		return nil
	end
	for _, t in ipairs(tablesToCheck) do
		local found = scanTbl(t, 0)
		if found then return found end
	end
	return nil
end

function Style.ScanContainerRecursive(inst, seen, depth)
	if not inst or seen[inst] or depth > 6 then return nil end
	seen[inst] = true
	local okLbl, isLbl = pcall(function() return inst:IsA("TextLabel") or inst:IsA("TextButton") end)
	if okLbl and isLbl then
		local okTxt, txt = pcall(function() return inst.Text end)
		if okTxt and type(txt) == "string" and (txt == SCRIPT_NAME or txt == "Status: Ready" or string.find(txt, SCRIPT_NAME, 1, true) or string.find(string.lower(txt), "seem to support", 1, true)) then
			return Style.ResolveRootFromLeaf(inst)
		end
	end
	for _, child in ipairs(Style.SafeGetChildren(inst)) do
		local found = Style.ScanContainerRecursive(child, seen, depth + 1)
		if found then return found end
	end
	return nil
end

function Style.FindLunaGui(refTables)
	if refTables then
		local fromTbl = Style.FindRootGuiInTables(refTables)
		if fromTbl then return fromTbl end
	end
	local seen = {}
	for _, getter in ipairs({ gethui, gethiddenui }) do
		if type(getter) == "function" then
			local ok, hui = pcall(getter)
			if ok and hui then local found = Style.ScanContainerRecursive(hui, seen, 0); if found then return found end end
		end
	end
	local foundCore = Style.ScanContainerRecursive(CoreGui, seen, 0)
	if foundCore then return foundCore end
	local pgui = LocalPlayer:FindFirstChild("PlayerGui")
	return pgui and Style.ScanContainerRecursive(pgui, seen, 0) or nil
end

function Style.NotifyLogoIssue(msg)
	if Style.LogoErrorShown or State.IsUnloaded then return end
	Style.LogoErrorShown = true
	warn("[6ix Logo]", msg)
	Notify("Logo Hinweis", "warning", msg)
end

function Style.ResolveLogoCandidates()
	if SCRIPT_LOGO_ID == nil then return {}, false, nil end
	local raw = tostring(SCRIPT_LOGO_ID):gsub("^%s+", ""):gsub("%s+$", "")
	if raw == "" then return {}, false, nil end
	if string.match(raw, "^https?://") and not string.find(string.lower(raw), "roblox%.com") then
		if type(getcustomasset) ~= "function" then return {}, false, "Executor unterstützt getcustomasset nicht" end
		if type(writefile) ~= "function" then return {}, false, "Executor unterstützt writefile nicht" end
		local okData, data = pcall(game.HttpGet, game, raw)
		if not okData or type(data) ~= "string" or #data < 50 then return {}, false, "Download fehlgeschlagen" end
		local fileName = "6ix_logo.png"
		local okWrite, writeErr = pcall(writefile, fileName, data)
		if not okWrite then return {}, false, "Schreibzugriff blockiert: " .. tostring(writeErr) end
		local okAsset, asset = pcall(getcustomasset, fileName)
		if not okAsset or type(asset) ~= "string" or asset == "" then return {}, false, "getcustomasset fehlgeschlagen" end
		return { asset }, false, nil
	end
	if string.match(string.lower(raw), "%.png$") or string.match(string.lower(raw), "%.jpg$") or string.match(string.lower(raw), "%.jpeg$") or string.match(string.lower(raw), "%.webp$") then
		if type(getcustomasset) ~= "function" then return {}, false, "Executor unterstützt getcustomasset nicht" end
		local exists = (type(isfile) ~= "function") or (pcall(isfile, raw) and isfile(raw))
		if not exists then return {}, false, "Datei '" .. raw .. "' nicht gefunden" end
		local okAsset, asset = pcall(getcustomasset, raw)
		if not okAsset or type(asset) ~= "string" or asset == "" then return {}, false, "getcustomasset fehlgeschlagen" end
		return { asset }, false, nil
	end
	local digits = raw:gsub("rbxassetid://", ""):match("%d+")
	if digits then
		return { "rbxassetid://" .. digits, "http://www.roblox.com/asset/?id=" .. digits, "rbxthumb://type=Asset&id=" .. digits .. "&w=150&h=150" }, true, nil
	end
	return {}, false, "Ungültiges Logo-Format"
end

function Style.FindTopBarTitleLabel(targetGui)
	local subs, titles = {}, {}
	for _, d in ipairs(Style.SafeGetDescendants(targetGui)) do
		if d:IsA("TextLabel") and d.Visible and d.TextTransparency < 0.8 and d.AbsoluteSize.Y > 0 then
			if d.Text == "v3.5" then table.insert(subs, d)
			elseif d.Text == SCRIPT_NAME then table.insert(titles, d) end
		end
	end
	for _, sub in ipairs(subs) do
		local subY = sub.AbsolutePosition.Y + sub.AbsoluteSize.Y * 0.5
		for _, ttl in ipairs(titles) do
			if math.abs((ttl.AbsolutePosition.Y + ttl.AbsoluteSize.Y * 0.5) - subY) <= 14 then return ttl end
		end
	end
	table.sort(titles, function(a, b) return a.AbsolutePosition.Y < b.AbsolutePosition.Y end)
	return titles[1]
end

function Style.ResolveLunaMainFrame(targetGui)
	if not targetGui then return nil end
	if Style.LunaMainFrame and Style.LunaMainFrame.Parent then
		if not Style.OrigMainSize and Style.LunaMainFrame.AbsoluteSize.X >= 200 and Style.LunaMainFrame.AbsoluteSize.Y >= 120 then
			Style.OrigMainSize = Style.LunaMainFrame.Size
		end
		return Style.LunaMainFrame
	end
	local titleLabel = Style.FindTopBarTitleLabel(targetGui)
	if titleLabel then
		local cur, found = titleLabel, nil
		while cur.Parent and cur.Parent:IsA("GuiObject") do
			cur = cur.Parent
			if cur.AbsoluteSize.X >= 300 and cur.AbsoluteSize.X <= 1050 and cur.AbsoluteSize.Y >= 180 and cur.AbsoluteSize.Y <= 900 then found = cur end
		end
		if found then
			Style.LunaMainFrame = found
			if not Style.OrigMainSize then Style.OrigMainSize = found.Size end
			return found
		end
	end
	return nil
end

function Style.HookCloseButton(targetGui)
	if State.IsUnloaded or not targetGui or Style.CloseBtnDone then return end
	local mainFrame = Style.ResolveLunaMainFrame(targetGui)
	local titleLabel = Style.FindTopBarTitleLabel(targetGui)
	if not (mainFrame and titleLabel) then return end
	local winRight = mainFrame.AbsolutePosition.X + mainFrame.AbsoluteSize.X
	local tCenterY = titleLabel.AbsolutePosition.Y + titleLabel.AbsoluteSize.Y * 0.5
	local rightButtons = {}
	for _, d in ipairs(Style.SafeGetDescendants(mainFrame)) do
		if d:IsA("GuiButton") and d.Visible and d.Name ~= "SixLogoZoom" then
			local sz, pos = d.AbsoluteSize, d.AbsolutePosition
			local cx, cy = pos.X + sz.X * 0.5, pos.Y + sz.Y * 0.5
			if cx >= (winRight - 85) and cx <= (winRight + 4) and math.abs(cy - tCenterY) <= 24 and sz.X >= 10 and sz.X <= 48 and sz.Y >= 10 and sz.Y <= 48 then
				table.insert(rightButtons, { btn = d, cx = cx })
			end
		end
	end
	if #rightButtons == 0 then return end
	table.sort(rightButtons, function(a, b) return a.cx > b.cx end)
	local closeBtn = rightButtons[1].btn
	Style.CloseBtnDone = true
	if not closeBtn or Style.HookedCloseBtns[closeBtn] then return end
	Style.HookedCloseBtns[closeBtn] = true
	if type(getconnections) == "function" then
		pcall(function()
			for _, conn in ipairs(getconnections(closeBtn.MouseButton1Click)) do pcall(conn.Disable, conn) end
			for _, conn in ipairs(getconnections(closeBtn.Activated)) do pcall(conn.Disable, conn) end
		end)
		closeBtn.MouseButton1Click:Connect(function() if not State.IsUnloaded then Style.ToggleMenuVisibility() end end)
	end
end

function Style.ToggleMenuVisibility()
	if State.IsUnloaded then return end
	local gui = Style.LunaRootGui or Style.FindLunaGui({ State.Window, State.StatusLabel, State.RainParagraph, State.AutoEggToggle })
	if not gui then return end
	Style.LunaRootGui = gui
	local mainFrame = Style.ResolveLunaMainFrame(gui)
	local isGuiEnabled = (not gui:IsA("ScreenGui")) or gui.Enabled
	local isMainVisible = (not mainFrame) or (mainFrame.Visible and mainFrame.AbsoluteSize.X >= 100)
	local isOpen = isGuiEnabled and isMainVisible and (not Style.IsMenuHidden)

	if isOpen then
		Style.IsMenuHidden = true
		Style.SetAcrylicVisible(false)
		table.clear(Style.HiddenMenuObjects)
		if gui:IsA("ScreenGui") then
			for _, child in ipairs(Style.SafeGetChildren(gui)) do
				if child:IsA("GuiObject") and child.Visible and not string.find(string.lower(child.Name), "notif") then
					child.Visible = false; table.insert(Style.HiddenMenuObjects, child)
				end
			end
			if mainFrame and mainFrame.Visible then mainFrame.Visible = false; table.insert(Style.HiddenMenuObjects, mainFrame) end
			if #Style.HiddenMenuObjects == 0 then gui.Enabled = false end
		elseif gui:IsA("GuiObject") then
			gui.Visible = false
		end
	else
		Style.IsMenuHidden = false
		if gui:IsA("ScreenGui") then gui.Enabled = true elseif gui:IsA("GuiObject") then gui.Visible = true end
		for _, obj in ipairs(Style.HiddenMenuObjects) do if obj and obj.Parent then pcall(function() obj.Visible = true end) end end
		table.clear(Style.HiddenMenuObjects)
		if mainFrame then
			if Style.OrigMainSize and mainFrame.AbsoluteSize.X < 150 then mainFrame.Size = Style.OrigMainSize end
			mainFrame.Visible = true
			local cur = mainFrame.Parent
			while cur and cur ~= gui do if cur:IsA("GuiObject") then cur.Visible = true end; cur = cur.Parent end
		end
		Style.SetAcrylicVisible(true)
	end
end

function Style.UpdateMobileScale(mainFrame)
	if State.IsUnloaded or not mainFrame or not mainFrame.Parent then return end
	local cam = workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	if vp.X <= 0 or vp.Y <= 0 then return end

	local uiScale = mainFrame:FindFirstChild("SixMobileScale")
	local curScale = (uiScale and uiScale.Scale > 0) and uiScale.Scale or 1
	local rawW = mainFrame.AbsoluteSize.X / curScale
	local rawH = mainFrame.AbsoluteSize.Y / curScale
	if rawW < 200 or rawH < 150 then return end

	local neededScale = math.min((vp.X * 0.88) / rawW, (vp.Y * 0.84) / rawH, 1)
	neededScale = math.clamp(neededScale, 0.55, 1)

	if neededScale < 0.98 then
		if not uiScale then
			uiScale = Instance.new("UIScale")
			uiScale.Name = "SixMobileScale"
			uiScale.Parent = mainFrame
		end
		uiScale.Scale = neededScale
	elseif uiScale then
		uiScale.Scale = 1
	end
end

function Style.CreateMobileToggleButton()
	if State.IsUnloaded or (Style.MobileToggleGui and Style.MobileToggleGui.Parent) then return end
	local cam = workspace.CurrentCamera
	local isSmallScreen = cam and (cam.ViewportSize.X < 1000 or cam.ViewportSize.Y < 650)
	if not (UserInputService.TouchEnabled or isSmallScreen) then return end

	local parentTarget = nil
	if type(gethui) == "function" then
		local ok, hui = pcall(gethui)
		if ok and hui then parentTarget = hui end
	end
	if not parentTarget then parentTarget = CoreGui end

	local sg = Instance.new("ScreenGui")
	sg.Name = "SixMobileToggle"
	sg.ResetOnSpawn = false
	sg.DisplayOrder = 999998
	sg.IgnoreGuiInset = true
	if not pcall(function() sg.Parent = parentTarget end) then
		local pgui = LocalPlayer:FindFirstChild("PlayerGui")
		if pgui then sg.Parent = pgui end
	end
	if not sg.Parent then return end
	Style.MobileToggleGui = sg

	local btn = Instance.new("TextButton")
	btn.Name = "ToggleBtn"
	btn.AnchorPoint = Vector2.new(0, 0.5)
	btn.Position = UDim2.new(0, 14, 0.35, 0)
	btn.Size = UDim2.new(0, 48, 0, 48)
	btn.BackgroundColor3 = Style.ThemeColors.BgMid
	btn.BackgroundTransparency = 0.08
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.Parent = sg

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = btn

	local stroke = Instance.new("UIStroke")
	stroke.Color = Style.ThemeColors.Accent
	stroke.Thickness = 1.5
	stroke.Transparency = 0.2
	stroke.Parent = btn

	local fallbackTxt = Instance.new("TextLabel")
	fallbackTxt.BackgroundTransparency = 1
	fallbackTxt.Size = UDim2.fromScale(1, 1)
	fallbackTxt.Text = SCRIPT_NAME
	fallbackTxt.TextColor3 = Style.ThemeColors.Accent
	fallbackTxt.TextSize = 14
	if Style.MontserratBold then fallbackTxt.FontFace = Style.MontserratBold else fallbackTxt.Font = Enum.Font.GothamBold end
	fallbackTxt.Parent = btn

	task.spawn(function()
		local candidates, isRobloxId = Style.ResolveLogoCandidates()
		if State.IsUnloaded or not btn.Parent or #candidates == 0 then return end
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.AnchorPoint = Vector2.new(0.5, 0.5)
		img.Position = UDim2.fromScale(0.5, 0.5)
		img.Size = UDim2.fromScale(0.8, 0.8)
		img.ScaleType = Enum.ScaleType.Fit
		img.Parent = btn
		for _, asset in ipairs(candidates) do
			if State.IsUnloaded or not btn.Parent then return end
			img.Image = asset
			pcall(ContentProvider.PreloadAsync, ContentProvider, { img })
			if not isRobloxId then fallbackTxt.Visible = false; return end
			for _ = 1, 15 do if img.IsLoaded or State.IsUnloaded then break end task.wait(0.1) end
			if img.IsLoaded then fallbackTxt.Visible = false; return end
		end
		pcall(img.Destroy, img)
	end)

	local dragging, dragInput, dragStart, startPos, movedDist = false, nil, nil, nil, 0

	btn.InputBegan:Connect(function(input)
		if State.IsUnloaded then return end
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			dragInput = input
			dragStart = input.Position
			startPos = btn.Position
			movedDist = 0
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if State.IsUnloaded or not dragging then return end
		if input == dragInput or input.UserInputType == Enum.UserInputType.MouseMovement then
			local delta = input.Position - dragStart
			movedDist = math.max(movedDist, delta.Magnitude)
			if movedDist > 6 then
				btn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
			end
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if State.IsUnloaded or not dragging then return end
		if input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
			dragInput = nil
			if movedDist < 10 then
				Style.ToggleMenuVisibility()
			end
		end
	end)
end

function Style.EnsureMobileSupport(targetGui)
	if State.IsUnloaded or not targetGui then return end
	local mf = Style.ResolveLunaMainFrame(targetGui)
	if mf then
		pcall(Style.UpdateMobileScale, mf)
		if not Style.MobileScaleHooked and workspace.CurrentCamera then
			Style.MobileScaleHooked = true
			Style.ViewportConn = workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
				if not State.IsUnloaded and mf.Parent then pcall(Style.UpdateMobileScale, mf) end
			end)
		end
	end
	pcall(Style.CreateMobileToggleButton)
end

function Style.ApplyLogoToMenuButton(targetGui)
	if State.IsUnloaded or not targetGui or Style.LogoAppliedToButton or Style.LogoCheckStarted then return end
	if SCRIPT_LOGO_ID == nil or tostring(SCRIPT_LOGO_ID):gsub("%s+", "") == "" then return end
	local directLogo = targetGui:FindFirstChild("Logo", true)
	local titleLabel = Style.FindTopBarTitleLabel(targetGui)
	if not (directLogo and directLogo:IsA("ImageButton")) and not titleLabel then return end
	Style.LogoCheckStarted = true

	task.spawn(function()
		local candidates, isRobloxId, errReason = Style.ResolveLogoCandidates()
		if State.IsUnloaded or not targetGui.Parent then Style.LogoCheckStarted = false; return end
		if errReason then Style.NotifyLogoIssue(errReason); return end
		if #candidates == 0 then Style.LogoCheckStarted = false; return end

		local mainFrame = Style.ResolveLunaMainFrame(targetGui)
		local targetBtn = nil
		if directLogo and (directLogo:IsA("ImageButton") or directLogo:IsA("ImageLabel")) and directLogo.AbsoluteSize.X >= 12 and directLogo.AbsoluteSize.X <= 64 then
			targetBtn = directLogo
		elseif titleLabel then
			local searchRoot = mainFrame or titleLabel
			if not mainFrame then
				local cur = titleLabel
				while cur.Parent and cur.Parent:IsA("GuiObject") do
					cur = cur.Parent
					if cur.AbsoluteSize.X >= 300 and cur.AbsoluteSize.X <= 1050 and cur.AbsoluteSize.Y >= 180 and cur.AbsoluteSize.Y <= 900 then searchRoot = cur end
				end
			end
			local winLeft = (searchRoot ~= titleLabel) and searchRoot.AbsolutePosition.X or (titleLabel.AbsolutePosition.X - 80)
			local tCenterY = titleLabel.AbsolutePosition.Y + titleLabel.AbsoluteSize.Y * 0.5
			local bestBtn, bestBtnArea = nil, math.huge
			for _, d in ipairs(Style.SafeGetDescendants(searchRoot)) do
				if d:IsA("GuiObject") and d.Visible and d ~= titleLabel and d.Name ~= "SixLogoIcon" and d.Name ~= "SixLogoZoom" then
					local skipTitle = (d:IsA("TextLabel") or d:IsA("TextButton")) and (d.Text == SCRIPT_NAME or d.Text == "v3.5")
					if not skipTitle then
						local sz, pos = d.AbsoluteSize, d.AbsolutePosition
						local cx, cy = pos.X + sz.X * 0.5, pos.Y + sz.Y * 0.5
						if cx >= winLeft and cx <= (winLeft + 80) and math.abs(cy - tCenterY) <= 24 and sz.X >= 10 and sz.X <= 64 and sz.Y >= 10 and sz.Y <= 64 then
							local area = sz.X * sz.Y
							if (d:IsA("GuiButton") or d:IsA("ImageLabel")) and area < bestBtnArea then bestBtnArea = area; bestBtn = d end
						end
					end
				end
			end
			targetBtn = bestBtn
		end
		if not targetBtn then Style.NotifyLogoIssue("Menü-Icon oben links wurde nicht gefunden"); return end

		Style.LogoAppliedToButton = true
		local targetPx = math.clamp(tonumber(LOGO_SIZE) or 46, 24, 60)
		local zoomScale = math.clamp(tonumber(LOGO_ZOOM) or 1.35, 1.0, 2.2)
		local orig = {
			image = (targetBtn:IsA("ImageButton") or targetBtn:IsA("ImageLabel")) and targetBtn.Image or "",
			color = (targetBtn:IsA("ImageButton") or targetBtn:IsA("ImageLabel")) and targetBtn.ImageColor3 or Color3.new(1, 1, 1),
			trans = (targetBtn:IsA("ImageButton") or targetBtn:IsA("ImageLabel")) and targetBtn.ImageTransparency or 0,
			size = targetBtn.Size, pos = targetBtn.Position, clips = targetBtn.ClipsDescendants,
			text = targetBtn:IsA("TextButton") and targetBtn.Text or nil
		}
		local dw, dh, ap = targetPx - targetBtn.AbsoluteSize.X, targetPx - targetBtn.AbsoluteSize.Y, targetBtn.AnchorPoint
		local newSize = UDim2.new(0, targetPx, 0, targetPx)
		local newPos = UDim2.new(orig.pos.X.Scale, orig.pos.X.Offset - math.round(dw * (0.5 - ap.X)), orig.pos.Y.Scale, orig.pos.Y.Offset - math.round(dh * (0.5 - ap.Y)))

		local zoomImg = targetBtn:FindFirstChild("SixLogoZoom")
		if not zoomImg then
			zoomImg = Instance.new("ImageLabel")
			zoomImg.Name = "SixLogoZoom"; zoomImg.BackgroundTransparency = 1
			zoomImg.AnchorPoint = Vector2.new(0.5, 0.5); zoomImg.Position = UDim2.fromScale(0.5, 0.5)
			zoomImg.Size = UDim2.fromScale(zoomScale, zoomScale); zoomImg.Active = false; zoomImg.Selectable = false
			zoomImg.ZIndex = targetBtn.ZIndex + 2; zoomImg.Parent = targetBtn
		end

		local activeAsset, reverted, updating = candidates[1], false, false
		local function isWindowActuallyVisible()
			if Style.IsMenuHidden or not targetBtn.Visible then return false end
			if mainFrame and mainFrame.Parent and (not mainFrame.Visible or mainFrame.AbsoluteSize.X < 150 or mainFrame.AbsoluteSize.Y < 30) then return false end
			return true
		end

		local function apply()
			if updating or reverted or State.IsUnloaded or not targetBtn.Parent or not zoomImg.Parent then return end
			updating = true
			pcall(function()
				if not isWindowActuallyVisible() then zoomImg.Visible = false; return end
				zoomImg.Visible = true
				targetBtn.Size = newSize; targetBtn.Position = newPos; targetBtn.ClipsDescendants = true
				if targetBtn:IsA("ImageButton") or targetBtn:IsA("ImageLabel") then targetBtn.Image = ""; targetBtn.ImageTransparency = 1
				elseif targetBtn:IsA("TextButton") then targetBtn.Text = "" end
				zoomImg.Image = activeAsset; zoomImg.ImageColor3 = Color3.new(1, 1, 1); zoomImg.ImageTransparency = 0
				zoomImg.ImageRectOffset = Vector2.zero; zoomImg.ImageRectSize = Vector2.zero
				zoomImg.ScaleType = Enum.ScaleType.Fit; zoomImg.Size = UDim2.fromScale(zoomScale, zoomScale)
			end)
			updating = false
		end

		apply()
		if not Style.HookedHomeObjs[targetBtn] then
			Style.HookedHomeObjs[targetBtn] = true
			if targetBtn:IsA("ImageButton") or targetBtn:IsA("ImageLabel") then targetBtn:GetPropertyChangedSignal("Image"):Connect(apply) end
			targetBtn:GetPropertyChangedSignal("Size"):Connect(apply)
			targetBtn:GetPropertyChangedSignal("Visible"):Connect(apply)
		end
		if mainFrame and not Style.HookedHomeObjs[mainFrame] then
			Style.HookedHomeObjs[mainFrame] = true
			mainFrame:GetPropertyChangedSignal("Visible"):Connect(apply)
			mainFrame:GetPropertyChangedSignal("AbsoluteSize"):Connect(apply)
		end
		if not Style.HookedHomeObjs[zoomImg] then
			Style.HookedHomeObjs[zoomImg] = true
			zoomImg:GetPropertyChangedSignal("Image"):Connect(apply)
			zoomImg:GetPropertyChangedSignal("ImageColor3"):Connect(apply)
			zoomImg:GetPropertyChangedSignal("ImageRectOffset"):Connect(apply)
			zoomImg:GetPropertyChangedSignal("ImageRectSize"):Connect(apply)
		end
		if not isRobloxId then pcall(ContentProvider.PreloadAsync, ContentProvider, { zoomImg }); return end
		for _, asset in ipairs(candidates) do
			if State.IsUnloaded or not targetBtn.Parent or not zoomImg.Parent then return end
			activeAsset = asset; apply()
			pcall(ContentProvider.PreloadAsync, ContentProvider, { zoomImg })
			for _ = 1, 15 do if zoomImg.IsLoaded or State.IsUnloaded then break end task.wait(0.1) end
			if zoomImg.IsLoaded then return end
		end
		if State.IsUnloaded or not targetBtn.Parent then return end
		reverted = true; pcall(zoomImg.Destroy, zoomImg)
		pcall(function()
			targetBtn.Size = orig.size; targetBtn.Position = orig.pos; targetBtn.ClipsDescendants = orig.clips
			if targetBtn:IsA("ImageButton") or targetBtn:IsA("ImageLabel") then targetBtn.Image = orig.image; targetBtn.ImageColor3 = orig.color; targetBtn.ImageTransparency = orig.trans
			elseif orig.text ~= nil then targetBtn.Text = orig.text end
		end)
		Style.NotifyLogoIssue("Roblox-ID konnte im Spiel nicht geladen werden (siehe F9)")
	end)
end

function Style.ContainerHasAnyKeyword(container, excludeObj, keywords)
	for _, desc in ipairs(Style.SafeGetDescendants(container)) do
		if desc:IsA("TextLabel") and (not excludeObj or (desc ~= excludeObj and not desc:IsDescendantOf(excludeObj))) then
			local txt = string.lower(desc.Text or "")
			for _, kw in ipairs(keywords) do if string.find(txt, kw, 1, true) then return true end end
		end
	end
	return false
end

function Style.ResolveDashboardCard(leafLabel, stopKeywords)
	local cur = leafLabel.Parent
	while cur and cur.Parent and cur.Parent:IsA("GuiObject") do
		local parent = cur.Parent
		if string.lower(parent.Name) == "dashboard" or Style.ContainerHasAnyKeyword(parent, cur, stopKeywords) then return cur end
		cur = parent
	end
	return nil
end

function Style.PositionFriendsCentered(friendsFrame, targetYScale)
	if not (friendsFrame and friendsFrame:IsA("GuiObject")) or friendsFrame:IsA("TextLabel") or friendsFrame:IsA("TextButton") then return end
	local parent = friendsFrame.Parent
	local listLayout = parent and parent:FindFirstChildWhichIsA("UIListLayout")
	if listLayout and not Style.ContainerHasAnyKeyword(parent, friendsFrame, { "hello,", "information on the session", "tap to join the discord" }) then
		listLayout.VerticalAlignment = Enum.VerticalAlignment.Center; return
	end
	local yScale = targetYScale or Style.SavedFriendsTargetY or 0.58
	Style.IsRepositioningFriends = true
	local xScale = friendsFrame.Position.X.Scale >= 0.4 and friendsFrame.Position.X.Scale or 0.53
	local xOffset = friendsFrame.Position.X.Scale >= 0.4 and friendsFrame.Position.X.Offset or 0
	friendsFrame.AnchorPoint = Vector2.new(friendsFrame.AnchorPoint.X, 0.5)
	friendsFrame.Position = UDim2.new(xScale, xOffset, yScale, 0)
	Style.IsRepositioningFriends = false
end

function Style.StyleDashboardCardGradient(card, topColor, bottomColor)
	if not card then return end
	for _, desc in ipairs(Style.SafeGetDescendants(card)) do
		if desc:IsA("UIGradient") and not Style.StyledGradients[desc] then
			Style.StyledGradients[desc] = true
			pcall(function() desc.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, topColor), ColorSequenceKeypoint.new(1, bottomColor) }); desc.Rotation = 135 end)
		end
	end
	local stroke = card:FindFirstChildWhichIsA("UIStroke")
	if stroke then pcall(function() stroke.Color = Style.ThemeColors.Stroke; stroke.Transparency = 0.4 end) end
end

function Style.HookDiscordCardClick(discordCard)
	if not discordCard then return end
	local targets = {}
	if discordCard:IsA("GuiButton") then table.insert(targets, discordCard) end
	for _, desc in ipairs(Style.SafeGetDescendants(discordCard)) do if desc:IsA("GuiButton") then table.insert(targets, desc) end end
	for _, btn in ipairs(targets) do
		if not Style.HookedDiscordBtns[btn] then
			Style.HookedDiscordBtns[btn] = true
			btn.MouseButton1Click:Connect(function()
				if not State.IsUnloaded and CleanDiscordCode ~= "" and CleanDiscordCode ~= "1234" then
					PromptDiscordInvite(CleanDiscordCode)
					Notify("Discord", "open_in_new", "Discord-Einladung geöffnet & Link kopiert!")
				end
			end)
		end
	end
end

function Style.CleanHomeLayout(targetGui)
	if State.IsUnloaded or not targetGui or Style.HomeHooksDone then return end
	local executorCard, friendsCard, serverCard, discordCard, dashboardFrame = nil, nil, nil, nil, nil
	for _, d in ipairs(Style.SafeGetDescendants(targetGui)) do
		if d:IsA("GuiObject") and string.lower(d.Name) == "dashboard" then dashboardFrame = d; break end
	end
	local searchScope = dashboardFrame or targetGui
	if dashboardFrame then
		for _, d in ipairs(Style.SafeGetDescendants(dashboardFrame)) do
			if d:IsA("GuiObject") and not (d:IsA("TextLabel") or d:IsA("TextButton")) then
				if d.Name == "Client" then executorCard = d
				elseif d.Name == "Friends" then friendsCard = d
				elseif d.Name == "Server" then serverCard = d
				elseif d.Name == "Discord" then discordCard = d end
			end
		end
	end
	for _, d in ipairs(Style.SafeGetDescendants(searchScope)) do
		if d:IsA("TextLabel") then
			local txt = string.lower(d.Text or "")
			if not executorCard and string.find(txt, "seem to support", 1, true) then
				executorCard = Style.ResolveDashboardCard(d, { "find out what your friends", "tap to join the discord", "information on the session", "hello," })
			elseif not friendsCard and string.find(txt, "what your friends are currently", 1, true) then
				friendsCard = Style.ResolveDashboardCard(d, { "seem to support", "tap to join the discord", "information on the session", "hello," })
			elseif not serverCard and string.find(txt, "information on the session", 1, true) then
				serverCard = Style.ResolveDashboardCard(d, { "seem to support", "tap to join the discord", "what your friends", "hello," })
			elseif not discordCard and string.find(txt, "tap to join the discord", 1, true) then
				discordCard = Style.ResolveDashboardCard(d, { "seem to support", "information on the session", "what your friends", "hello," })
			elseif string.find(txt, "hello,", 1, true) then
				local helloRow = d.Parent
				while helloRow and helloRow.Parent and helloRow.Parent:IsA("GuiObject") and string.lower(helloRow.Parent.Name) ~= "dashboard" do helloRow = helloRow.Parent end
				if helloRow and helloRow.Parent then
					for _, sib in ipairs(Style.SafeGetChildren(helloRow.Parent)) do
						if sib:IsA("ImageLabel") and not sib:FindFirstChildWhichIsA("UIStroke") then
							local c = sib:FindFirstChildWhichIsA("UICorner") or Instance.new("UICorner", sib); c.CornerRadius = UDim.new(0, 10)
							local st = Instance.new("UIStroke"); st.Color = Style.ThemeColors.Accent; st.Thickness = 1.5; st.Transparency = 0.25; st.Parent = sib
						end
					end
				end
			end
		end
	end
	Style.StyleDashboardCardGradient(serverCard, Color3.fromRGB(16, 46, 36), Color3.fromRGB(15, 19, 26))
	Style.StyleDashboardCardGradient(friendsCard, Color3.fromRGB(18, 38, 46), Color3.fromRGB(15, 19, 26))
	Style.StyleDashboardCardGradient(discordCard, Color3.fromRGB(28, 36, 66), Color3.fromRGB(15, 19, 26))
	Style.HookDiscordCardClick(discordCard)
	if not Style.SavedFriendsTargetY and executorCard and friendsCard and friendsCard.Parent then
		local pAbsSize, pAbsPos = friendsCard.Parent.AbsoluteSize, friendsCard.Parent.AbsolutePosition
		if executorCard.Visible and pAbsSize.Y > 50 and executorCard.AbsoluteSize.Y > 10 and friendsCard.AbsoluteSize.Y > 10 then
			Style.SavedFriendsTargetY = math.clamp((((executorCard.AbsolutePosition.Y + friendsCard.AbsolutePosition.Y + friendsCard.AbsoluteSize.Y) * 0.5) - pAbsPos.Y) / pAbsSize.Y, 0.35, 0.72)
		end
	end
	if executorCard and executorCard:IsA("GuiObject") and not executorCard:IsA("TextLabel") then
		executorCard.Visible = false
		if not Style.HookedHomeObjs[executorCard] then
			Style.HookedHomeObjs[executorCard] = true
			executorCard:GetPropertyChangedSignal("Visible"):Connect(function() if not State.IsUnloaded and executorCard.Visible then executorCard.Visible = false end end)
		end
	end
	if friendsCard and friendsCard:IsA("GuiObject") and not friendsCard:IsA("TextLabel") then
		Style.PositionFriendsCentered(friendsCard, Style.SavedFriendsTargetY)
		if not Style.HookedHomeObjs[friendsCard] then
			Style.HookedHomeObjs[friendsCard] = true
			friendsCard:GetPropertyChangedSignal("Position"):Connect(function()
				if not State.IsUnloaded and not Style.IsRepositioningFriends then
					local targetY = Style.SavedFriendsTargetY or 0.58
					if math.abs(friendsCard.Position.Y.Scale - targetY) > 0.02 then task.defer(Style.PositionFriendsCentered, friendsCard, targetY) end
				end
			end)
		end
	end
	if executorCard and friendsCard and discordCard then Style.HomeHooksDone = true end
end

function Style.ReplaceButtonFingerprintBadge(titleLabel)
	local cfg = Style.ButtonBadgeConfig[titleLabel.Text]
	if not cfg then return end
	local row, foundListParent = titleLabel.Parent, false
	while row and row.Parent and row.Parent:IsA("GuiObject") do
		if row.Parent:FindFirstChildWhichIsA("UIListLayout") then foundListParent = true; break end
		row = row.Parent
	end
	if not foundListParent or not (row and row:IsA("GuiObject")) or row:IsA("ScrollingFrame") or row.AbsoluteSize.Y <= 0 or row.AbsoluteSize.Y > 85 then return end
	for _, desc in ipairs(Style.SafeGetDescendants(row)) do
		if desc:IsA("ImageLabel") then
			local w = desc.AbsoluteSize.X > 0 and desc.AbsoluteSize.X or desc.Size.X.Offset
			local h = desc.AbsoluteSize.Y > 0 and desc.AbsoluteSize.Y or desc.Size.Y.Offset
			if w <= 40 and h <= 40 then
				desc.Visible = false; desc.ImageTransparency = 1
				if not Style.HookedHomeObjs[desc] then
					Style.HookedHomeObjs[desc] = true
					desc:GetPropertyChangedSignal("Visible"):Connect(function() if not State.IsUnloaded and desc.Visible then desc.Visible = false end end)
				end
			end
		end
	end
	if row:FindFirstChild("ActionBadge") then return end
	local badge = Instance.new("TextLabel")
	badge.Name = "ActionBadge"; badge.Active = false; badge.Selectable = false
	badge.AnchorPoint = Vector2.new(1, 0.5); badge.Position = UDim2.new(1, -10, 0.5, 0); badge.Size = UDim2.new(0, 44, 0, 22)
	badge.Text = cfg.text; badge.TextSize = 11; badge.BorderSizePixel = 0; badge.ZIndex = titleLabel.ZIndex + 2
	if Style.MontserratSemi then badge.FontFace = Style.MontserratSemi else badge.Font = Enum.Font.GothamBold end
	local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(0, 6); corner.Parent = badge
	local stroke = Instance.new("UIStroke"); stroke.Thickness = 1; stroke.Parent = badge
	if cfg.isDanger then
		badge.BackgroundColor3 = Color3.fromRGB(48, 24, 28); badge.BackgroundTransparency = 0.1
		badge.TextColor3 = Color3.fromRGB(244, 162, 168); stroke.Color = Color3.fromRGB(165, 68, 76); stroke.Transparency = 0.35
	else
		badge.BackgroundColor3 = Color3.fromRGB(32, 42, 54); badge.BackgroundTransparency = 0.1
		badge.TextColor3 = Style.ThemeColors.TextMain; stroke.Color = Style.ThemeColors.Accent; stroke.Transparency = 0.45
	end
	badge.Parent = row
end

function Style.FindBindBoxForLabel(obj)
	if obj.BackgroundTransparency < 0.9 or obj:FindFirstChildWhichIsA("UIStroke") then return obj end
	local p = obj.Parent
	if p and p:IsA("GuiObject") and ((p.Size.X.Scale == 0 and p.Size.X.Offset > 0 and p.Size.X.Offset < 120) or (p.AbsoluteSize.X > 0 and p.AbsoluteSize.X < 120)) then return p end
	return nil
end

function Style.UpdateBindNoneAppearance(obj)
	if State.IsUnloaded then return end
	if obj:IsA("TextBox") and string.match(obj.PlaceholderText or "", "^%s*Unknown%s*$") then obj.PlaceholderText = "None" end
	local txt = obj.Text or ""
	if string.match(txt, "^%s*Unknown%s*$") then obj.Text = "None"; txt = "None" end
	local isNone, saved = (txt == "None"), Style.BindBoxOriginals[obj]
	if isNone then
		if not saved then
			local box = Style.FindBindBoxForLabel(obj)
			saved = { textSize = obj.TextSize, textScaled = obj.TextScaled, box = box, boxSize = box and box.Size or nil, boxPos = box and box.Position or nil }
			Style.BindBoxOriginals[obj] = saved
			if box then
				box:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
					if not State.IsUnloaded and obj.Text == "None" then task.defer(Style.UpdateBindNoneAppearance, obj) end
				end)
			end
		end
		obj.TextScaled = false; obj.TextSize = math.max(10, math.min(saved.textSize, 11))
		local box = saved.box
		if box and saved.boxSize and saved.boxPos then
			local curW = (saved.boxSize.X.Scale == 0 and saved.boxSize.X.Offset > 0) and saved.boxSize.X.Offset or box.AbsoluteSize.X
			if curW > 0 and curW < 46 then
				local targetW = 46
				local shiftX = math.round((targetW - curW) * (1 - box.AnchorPoint.X))
				box.Size = UDim2.new(0, targetW, saved.boxSize.Y.Scale, saved.boxSize.Y.Offset)
				box.Position = UDim2.new(saved.boxPos.X.Scale, saved.boxPos.X.Offset - shiftX, saved.boxPos.Y.Scale, saved.boxPos.Y.Offset)
			end
		end
	elseif saved then
		obj.TextScaled = saved.textScaled; obj.TextSize = saved.textSize
		if saved.box and saved.boxSize and saved.boxPos then saved.box.Size = saved.boxSize; saved.box.Position = saved.boxPos end
	end
end

function Style.AttachUnbindButtonForLabel(titleLabel)
	local entry = State.UnboundBindEntries[titleLabel.Text]
	if not entry then return end
	local row, foundListParent = titleLabel.Parent, false
	while row and row.Parent and row.Parent:IsA("GuiObject") do
		if row.Parent:FindFirstChildWhichIsA("UIListLayout") then foundListParent = true; break end
		row = row.Parent
	end
	if not foundListParent or not (row and row:IsA("GuiObject")) or row:IsA("ScrollingFrame") or row.AbsoluteSize.Y <= 0 or row.AbsoluteSize.Y > 85 or row:FindFirstChild("UnbindBtn") then return end
	local keyLabel = nil
	for _, desc in ipairs(Style.SafeGetDescendants(row)) do
		if (desc:IsA("TextLabel") or desc:IsA("TextButton") or desc:IsA("TextBox")) and desc ~= titleLabel then
			local t = desc.Text or ""
			if t ~= "" and string.len(t) <= 16 then keyLabel = desc; break end
		end
	end
	if not keyLabel then return end
	local keyBox = Style.FindBindBoxForLabel(keyLabel) or keyLabel
	entry.keyLabel = keyLabel
	local btn = Instance.new("TextButton")
	btn.Name = "UnbindBtn"; btn.AutoButtonColor = true; btn.AnchorPoint = Vector2.new(1, 0.5)
	btn.Size = UDim2.new(0, 50, 0, 22); btn.Text = "Unbind"; btn.TextSize = 11; btn.BorderSizePixel = 0
	if Style.MontserratSemi then btn.FontFace = Style.MontserratSemi else btn.Font = Enum.Font.GothamMedium end
	local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(0, 6); corner.Parent = btn
	local stroke = Instance.new("UIStroke"); stroke.Color = Style.ThemeColors.Stroke; stroke.Transparency = 0.45; stroke.Thickness = 1; stroke.Parent = btn
	btn.Parent = row; entry.unbindBtn = btn
	local function refreshVisual()
		if not btn.Parent then return end
		if entry.isBound then
			btn.BackgroundColor3 = Color3.fromRGB(38, 48, 62); btn.BackgroundTransparency = 0.05; btn.TextColor3 = Style.ThemeColors.TextMain; btn.TextTransparency = 0
			stroke.Color = Style.ThemeColors.Accent; stroke.Transparency = 0.45
		else
			btn.BackgroundColor3 = Color3.fromRGB(22, 27, 36); btn.BackgroundTransparency = 0.4; btn.TextColor3 = Color3.fromRGB(130, 145, 165); btn.TextTransparency = 0.35
			stroke.Color = Style.ThemeColors.Stroke; stroke.Transparency = 0.65
		end
	end
	local function positionBtn()
		if not (row.Parent and keyBox.Parent and btn.Parent) then return end
		if row.AbsoluteSize.X > 0 and keyBox.AbsoluteSize.X > 0 then
			btn.Position = UDim2.new(1, -math.max(58, ((row.AbsolutePosition.X + row.AbsoluteSize.X) - keyBox.AbsolutePosition.X) + 8), 0.5, 0)
		else
			btn.Position = UDim2.new(1, -66, 0.5, 0)
		end
	end
	entry.refreshVisual = refreshVisual; refreshVisual(); positionBtn()
	keyBox:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() if not State.IsUnloaded then task.defer(positionBtn) end end)
	keyBox:GetPropertyChangedSignal("AbsolutePosition"):Connect(function() if not State.IsUnloaded then task.defer(positionBtn) end end)
	row:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() if not State.IsUnloaded then task.defer(positionBtn) end end)
	btn.MouseButton1Click:Connect(function() if not State.IsUnloaded then entry.doUnbind() end end)
end

function Style.ApplyNeutralSurfaceTheme(obj)
	if Style.StyledColorObjs[obj] or obj.Name == "UnbindBtn" or obj.Name == "ActionBadge" or obj.Name == "SixLogoIcon" or obj.Name == "SixLogoZoom" then return end
	if obj:IsA("UIStroke") then
		Style.StyledColorObjs[obj] = true
		pcall(function()
			local c = obj.Color; local r, g, b = c.R * 255, c.G * 255, c.B * 255
			if math.max(r, g, b) - math.min(r, g, b) <= 30 then obj.Color = Style.ThemeColors.Stroke end
		end)
	elseif obj:IsA("Frame") or obj:IsA("TextButton") or obj:IsA("ScrollingFrame") or obj:IsA("ImageLabel") then
		Style.StyledColorObjs[obj] = true
		pcall(function()
			if obj.BackgroundTransparency >= 0.92 or (obj.AbsoluteSize.X > 0 and obj.AbsoluteSize.X <= 26 and obj.AbsoluteSize.Y <= 26) then return end
			local c = obj.BackgroundColor3; local r, g, b = c.R * 255, c.G * 255, c.B * 255
			local sat, lum = math.max(r, g, b) - math.min(r, g, b), (r + g + b) / 3
			if sat <= 28 and lum <= 95 then
				obj.BackgroundColor3 = (lum <= 32 and Style.ThemeColors.BgDeep) or (lum <= 52 and Style.ThemeColors.BgMid) or Style.ThemeColors.BgCard
			end
		end)
	end
end

function Style.ApplyCleanStyle(refTables)
	task.spawn(function()
		local targetGui = nil
		for _ = 1, 35 do
			if State.IsUnloaded then return end
			targetGui = Style.FindLunaGui(refTables)
			if targetGui then break end
			task.wait(0.2)
		end
		if not targetGui then return end
		Style.LunaRootGui = targetGui
		pcall(Style.EnsureMobileSupport, targetGui)
		pcall(Style.CollectLunaAcrylic)

		local function styleObj(obj)
			Style.ApplyNeutralSurfaceTheme(obj)
			if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
				if obj.Name ~= "UnbindBtn" and obj.Name ~= "ActionBadge" then
					pcall(function()
						local isBold = obj.Font == Enum.Font.GothamBold or obj.Font == Enum.Font.GothamBlack or obj.Font == Enum.Font.SourceSansBold or obj.Font == Enum.Font.FredokaOne or obj.Font == Enum.Font.BuilderSansBold or obj.Font == Enum.Font.BuilderSansExtraBold or Style.SectionTitles[obj.Text] == true
						if Style.MontserratBold and Style.MontserratMedium then obj.FontFace = isBold and Style.MontserratBold or Style.MontserratMedium
						else obj.Font = isBold and Enum.Font.GothamBold or Enum.Font.GothamMedium end
					end)
					pcall(function()
						local txt = obj.Text or ""
						if txt == SCRIPT_NAME then obj.TextColor3 = Style.ThemeColors.TextMain
						elseif txt == "v3.5" then obj.TextColor3 = Style.ThemeColors.Accent; if Style.MontserratSemi then obj.FontFace = Style.MontserratSemi end
						elseif Style.SectionTitles[txt] then obj.TextColor3 = Style.ThemeColors.Accent end
					end)
					if obj:IsA("TextLabel") then
						if State.UnboundBindEntries[obj.Text] then
							pcall(Style.AttachUnbindButtonForLabel, obj)
							task.delay(0.15, function() if not State.IsUnloaded and obj.Parent then pcall(Style.AttachUnbindButtonForLabel, obj) end end)
						end
						if Style.ButtonBadgeConfig[obj.Text] then
							pcall(Style.ReplaceButtonFingerprintBadge, obj)
							task.delay(0.15, function() if not State.IsUnloaded and obj.Parent then pcall(Style.ReplaceButtonFingerprintBadge, obj) end end)
						end
					end
					local txt = obj.Text or ""
					local maybeBind = obj:IsA("TextBox") or txt == "Unknown" or txt == "None" or (obj.AbsoluteSize.X > 0 and obj.AbsoluteSize.X <= 120 and #txt <= 16)
					if maybeBind then
						pcall(Style.UpdateBindNoneAppearance, obj)
						if not Style.HookedBindLabels[obj] then
							Style.HookedBindLabels[obj] = true
							obj:GetPropertyChangedSignal("Text"):Connect(function() if not State.IsUnloaded then pcall(Style.UpdateBindNoneAppearance, obj) end end)
						end
					end
				end
			elseif obj:IsA("UICorner") then
				pcall(function() if obj.CornerRadius.Offset > 10 then obj.CornerRadius = UDim.new(0, 9) end end)
			end
		end

		for _, d in ipairs(Style.SafeGetDescendants(targetGui)) do styleObj(d) end
		pcall(Style.CleanHomeLayout, targetGui)
		pcall(Style.ApplyLogoToMenuButton, targetGui)
		pcall(Style.HookCloseButton, targetGui)
		for _, delaySec in ipairs({ 0.3, 0.8, 1.5, 2.5, 4.0 }) do
			task.delay(delaySec, function()
				if not State.IsUnloaded then
					pcall(Style.EnsureMobileSupport, targetGui)
					if not (Style.HomeHooksDone and Style.CloseBtnDone and Style.LogoAppliedToButton) then
						pcall(Style.CollectLunaAcrylic)
						pcall(Style.CleanHomeLayout, targetGui); pcall(Style.ApplyLogoToMenuButton, targetGui); pcall(Style.HookCloseButton, targetGui)
					end
				end
			end)
		end
		local cleanQueued = false
		targetGui.DescendantAdded:Connect(function(d)
			if State.IsUnloaded then return end
			task.defer(styleObj, d)
			if not cleanQueued and (not Style.HomeHooksDone or not Style.CloseBtnDone or not Style.LogoAppliedToButton or not Style.MobileScaleHooked) and (d:IsA("GuiObject") or d:IsA("TextLabel")) then
				cleanQueued = true
				task.delay(0.15, function()
					cleanQueued = false
					if not State.IsUnloaded then
						pcall(Style.EnsureMobileSupport, targetGui)
						pcall(Style.CleanHomeLayout, targetGui); pcall(Style.ApplyLogoToMenuButton, targetGui); pcall(Style.HookCloseButton, targetGui)
					end
				end)
			end
		end)
	end)
end

--// 13. CUSTOM CONFIG SYSTEM
local Cfg = {
	INDEX_FILE = "6ix_cfg_index.json", AUTOLOAD_FILE = "6ix_cfg_autoload.txt",
	TypedConfigName = "", SelectedConfigName = "", StatusParagraph = nil, Dropdown = nil
}

function Cfg.SanitizeName(raw)
	if type(raw) ~= "string" then return "" end
	return raw:gsub("^%s+", ""):gsub("%s+$", ""):gsub("[^%w_%-%s]", ""):gsub("%s+", "_")
end

function Cfg.FilePath(name) return "6ix_cfg_" .. Cfg.SanitizeName(name) .. ".json" end

function Cfg.SafeReadText(path)
	if type(readfile) ~= "function" then return nil end
	if type(isfile) == "function" then local okE, exists = pcall(isfile, path); if not okE or not exists then return nil end end
	local okR, data = pcall(readfile, path)
	return (okR and type(data) == "string") and data or nil
end

function Cfg.SafeWriteText(path, content)
	if type(writefile) ~= "function" then return false, "Executor unterstützt writefile nicht" end
	local ok, err = pcall(writefile, path, content)
	return ok, ok and nil or tostring(err)
end

function Cfg.LoadIndex()
	local raw = Cfg.SafeReadText(Cfg.INDEX_FILE)
	if not raw or raw == "" then return {} end
	local ok, tbl = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or type(tbl) ~= "table" then return {} end
	local out, seen = {}, {}
	for _, name in ipairs(tbl) do
		local clean = Cfg.SanitizeName(name)
		if clean ~= "" and not seen[clean] then seen[clean] = true; table.insert(out, clean) end
	end
	return out
end

function Cfg.SaveIndex(list)
	local okJson, json = pcall(HttpService.JSONEncode, HttpService, list)
	return okJson and Cfg.SafeWriteText(Cfg.INDEX_FILE, json) or false
end

function Cfg.GetAutoloadName() return Cfg.SanitizeName(Cfg.SafeReadText(Cfg.AUTOLOAD_FILE) or "") end

function Cfg.UpdateUI(pickedName)
	local list, autoload = Cfg.LoadIndex(), Cfg.GetAutoloadName()
	if Cfg.StatusParagraph then
		local savedText = (#list > 0) and table.concat(list, ", ") or "None"
		pcall(Cfg.StatusParagraph.Set, Cfg.StatusParagraph, { Title = "Config Status", Text = "Saved: " .. savedText .. "\nAutoload: " .. ((autoload ~= "") and autoload or "Off") })
	end
	if Cfg.Dropdown then
		local opts = (#list > 0) and list or { "None" }
		local pick = (pickedName and pickedName ~= "") and pickedName or (list[1] or "None")
		if type(Cfg.Dropdown.Refresh) == "function" then pcall(Cfg.Dropdown.Refresh, Cfg.Dropdown, opts, pick)
		elseif type(Cfg.Dropdown.Set) == "function" then
			if not pcall(Cfg.Dropdown.Set, Cfg.Dropdown, { Options = opts, CurrentOption = { pick } }) then pcall(Cfg.Dropdown.Set, Cfg.Dropdown, pick) end
		end
		if pick ~= "None" then Cfg.SelectedConfigName = pick end
	end
end

function Cfg.SetToggleVisual(ctrl, val)
	if ctrl and type(ctrl.Set) == "function" and not pcall(ctrl.Set, ctrl, { CurrentValue = val }) then pcall(ctrl.Set, ctrl, val) end
end
function Cfg.SetDropdownVisual(ctrl, val)
	if ctrl and type(ctrl.Set) == "function" and val ~= nil and not pcall(ctrl.Set, ctrl, { CurrentOption = { val } }) then pcall(ctrl.Set, ctrl, { val }) end
end
function Cfg.SetInputVisual(ctrl, val)
	if not ctrl or type(ctrl.Set) ~= "function" then return end
	local str = tostring(val or "")
	if not pcall(ctrl.Set, ctrl, { CurrentValue = str }) then pcall(ctrl.Set, ctrl, str) end
end

function Cfg.CaptureCurrent()
	local binds = {}
	for name, entry in pairs(State.UnboundBindEntries) do binds[name] = entry.isBound and (entry.currentKey or "Unknown") or "Unknown" end
	return {
		RainNotify = Settings.RainNotify, AutoHarvest = Settings.AutoHarvest, AutoPlant = Settings.AutoPlant,
		AutoUpgradeCrops = Settings.AutoUpgradeCrops, SelectedSeed = Settings.SelectedSeed,
		AutoPlaceSprinklers = Settings.AutoPlaceSprinklers, AutoUpgradeSprinklers = Settings.AutoUpgradeSprinklers,
		AutoClaimPlaytime = Settings.AutoClaimPlaytime, AutoRebirth = Settings.AutoRebirth,
		AutoSell = Settings.AutoSell, SellKeepAmount = Settings.SellKeepAmount,
		SellIntervalLabel = State.SelectedSellIntervalLabel, AutoBuyHarvest = Settings.AutoBuyHarvest,
		AutoBuyWater = Settings.AutoBuyWater, AutoBuySeeds = Settings.AutoBuySeeds,
		BuyOnlyBestPotato = Settings.BuyOnlyBestPotato, UnlimitedPotatoBuy = Settings.UnlimitedPotatoBuy,
		ShopLimitLabel = State.SelectedShopLimitLabel, SelectedEgg = Settings.SelectedEgg,
		AutoEgg = Settings.AutoEgg, EggNotify = Settings.EggNotify, EggIntervalLabel = State.SelectedEggIntervalLabel,
		AutoEquipBest = Settings.AutoEquipBest, AutoMergeAll = Settings.AutoMergeAll,
		AntiAFK = Settings.AntiAFK, MenuBind = State.CurrentMenuBindName, Binds = binds
	}
end

function Cfg.ApplyLoaded(data)
	if type(data) ~= "table" then return end
	State.IsApplyingConfig = true
	local function boolVal(v, def) return type(v) == "boolean" and v or def end
	Settings.RainNotify = boolVal(data.RainNotify, Settings.RainNotify)
	Settings.AutoHarvest = boolVal(data.AutoHarvest, false)
	Settings.AutoPlant = boolVal(data.AutoPlant, false)
	Settings.AutoUpgradeCrops = boolVal(data.AutoUpgradeCrops, false)
	if type(data.SelectedSeed) == "string" and data.SelectedSeed ~= "" then
		Settings.SelectedSeed = (data.SelectedSeed == "Auto (Any Crop)") and "Auto (Best Crop)" or data.SelectedSeed
	end
	Settings.AutoPlaceSprinklers = boolVal(data.AutoPlaceSprinklers, false)
	Settings.AutoUpgradeSprinklers = boolVal(data.AutoUpgradeSprinklers, false)
	Settings.AutoClaimPlaytime = boolVal(data.AutoClaimPlaytime, false)
	Settings.AutoRebirth = boolVal(data.AutoRebirth, false)
	Settings.AutoSell = boolVal(data.AutoSell, false)
	if type(data.SellKeepAmount) == "number" then Settings.SellKeepAmount = math.max(0, math.floor(data.SellKeepAmount)) end
	if type(data.SellIntervalLabel) == "string" and Maps.SellIntervalMap[data.SellIntervalLabel] then
		State.SelectedSellIntervalLabel = data.SellIntervalLabel; Settings.SellInterval = Maps.SellIntervalMap[data.SellIntervalLabel]
	end
	Settings.AutoBuyHarvest = boolVal(data.AutoBuyHarvest, false)
	Settings.AutoBuyWater = boolVal(data.AutoBuyWater, false)
	Settings.AutoBuySeeds = boolVal(data.AutoBuySeeds, false)
	Settings.BuyOnlyBestPotato = boolVal(data.BuyOnlyBestPotato, true)
	Settings.UnlimitedPotatoBuy = boolVal(data.UnlimitedPotatoBuy, false)
	if type(data.ShopLimitLabel) == "string" and Maps.ShopLimitMap[data.ShopLimitLabel] then
		State.SelectedShopLimitLabel = data.ShopLimitLabel; Settings.ShopBuyLimit = Maps.ShopLimitMap[data.ShopLimitLabel]
	end
	if type(data.SelectedEgg) == "string" and Maps.EggKeyMap[data.SelectedEgg] then Settings.SelectedEgg = data.SelectedEgg end
	Settings.AutoEgg = boolVal(data.AutoEgg, false)
	Settings.EggNotify = boolVal(data.EggNotify, false)
	if type(data.EggIntervalLabel) == "string" and Maps.EggIntervalMap[data.EggIntervalLabel] then
		State.SelectedEggIntervalLabel = data.EggIntervalLabel; Settings.EggInterval = Maps.EggIntervalMap[data.EggIntervalLabel]
	end
	Settings.AutoEquipBest = boolVal(data.AutoEquipBest, false)
	Settings.AutoMergeAll = boolVal(data.AutoMergeAll, false)
	Settings.AntiAFK = boolVal(data.AntiAFK, true)

	local ctrl = State.UIControls
	Cfg.SetToggleVisual(ctrl.RainNotify, Settings.RainNotify); Cfg.SetToggleVisual(ctrl.AutoHarvest, Settings.AutoHarvest)
	Cfg.SetToggleVisual(ctrl.AutoPlant, Settings.AutoPlant); Cfg.SetToggleVisual(ctrl.AutoUpgradeCrops, Settings.AutoUpgradeCrops)
	Cfg.SetDropdownVisual(ctrl.SeedSelect, Settings.SelectedSeed); Cfg.SetToggleVisual(ctrl.AutoPlaceSprinklers, Settings.AutoPlaceSprinklers)
	Cfg.SetToggleVisual(ctrl.AutoUpgradeSprinklers, Settings.AutoUpgradeSprinklers); Cfg.SetToggleVisual(ctrl.AutoSell, Settings.AutoSell)
	Cfg.SetInputVisual(ctrl.SellKeep, Settings.SellKeepAmount); Cfg.SetDropdownVisual(ctrl.SellInterval, State.SelectedSellIntervalLabel)
	Cfg.SetToggleVisual(ctrl.AutoRebirth, Settings.AutoRebirth); Cfg.SetToggleVisual(ctrl.BuyHarvest, Settings.AutoBuyHarvest)
	Cfg.SetToggleVisual(ctrl.BuyWater, Settings.AutoBuyWater); Cfg.SetToggleVisual(ctrl.BuySeeds, Settings.AutoBuySeeds)
	Cfg.SetToggleVisual(ctrl.BuyOnlyBestPotato, Settings.BuyOnlyBestPotato); Cfg.SetToggleVisual(ctrl.UnlimitedPotatoBuy, Settings.UnlimitedPotatoBuy)
	Cfg.SetDropdownVisual(ctrl.ShopLimit, State.SelectedShopLimitLabel); Cfg.SetToggleVisual(ctrl.AutoEquipBest, Settings.AutoEquipBest)
	Cfg.SetToggleVisual(ctrl.AutoMergeAll, Settings.AutoMergeAll); Cfg.SetToggleVisual(ctrl.AutoPlaytime, Settings.AutoClaimPlaytime)
	Cfg.SetDropdownVisual(ctrl.EggSelect, Settings.SelectedEgg); Cfg.SetToggleVisual(State.AutoEggToggle, Settings.AutoEgg)
	Cfg.SetToggleVisual(ctrl.EggNotify, Settings.EggNotify); Cfg.SetDropdownVisual(ctrl.EggInterval, State.SelectedEggIntervalLabel)
	Cfg.SetToggleVisual(ctrl.AntiAFK, Settings.AntiAFK)

	if type(data.MenuBind) == "string" and Enum.KeyCode[data.MenuBind] then
		State.CurrentMenuBindName = data.MenuBind; Style.LastMenuBindChange = os.clock()
		if State.Window then State.Window.Bind = Enum.KeyCode.Unknown end
		if ctrl.MenuBind and type(ctrl.MenuBind.Set) == "function" then
			if not pcall(ctrl.MenuBind.Set, ctrl.MenuBind, data.MenuBind) then pcall(ctrl.MenuBind.Set, ctrl.MenuBind, { CurrentBind = data.MenuBind }) end
		end
	end
	for _, entry in pairs(State.UnboundBindEntries) do
		local savedKey = type(data.Binds) == "table" and data.Binds[entry.name] or "Unknown"
		if type(savedKey) ~= "string" or savedKey == "" or savedKey == "None" then savedKey = "Unknown" end
		if savedKey == "Unknown" then
			entry.doUnbind(); entry.currentKey = "Unknown"
		else
			entry.isBound = true; entry.currentKey = savedKey
			if entry.bindObj and type(entry.bindObj.Set) == "function" then
				if not pcall(entry.bindObj.Set, entry.bindObj, savedKey) then pcall(entry.bindObj.Set, entry.bindObj, { CurrentBind = savedKey }) end
			end
			if entry.keyLabel and entry.keyLabel.Parent then pcall(function() entry.keyLabel.Text = savedKey end) end
			if entry.refreshVisual then entry.refreshVisual() end
		end
	end
	EnsureFarmLoop(); EnsureShopLoop()
	if Settings.AutoSell then StartAutoSellLoop() else State.SellLoopId += 1 end
	if Settings.AutoRebirth then StartAutoRebirthLoop() else State.RebirthLoopId += 1 end
	if Settings.AutoEquipBest then StartEquipBestLoop() else State.EquipBestLoopId += 1 end
	if Settings.AutoMergeAll then StartMergeAllLoop() else State.MergeAllLoopId += 1 end
	if Settings.AutoClaimPlaytime then StartPlaytimeLoop() else State.PlaytimeLoopId += 1 end
	if Settings.AutoEgg then StartAutoEggLoop() else State.EggLoopId += 1 end
	if Settings.AntiAFK then StartAntiAfk() else StopAntiAfk() end
	State.IsApplyingConfig = false
end

function Cfg.SaveNamed(rawName)
	local name = Cfg.SanitizeName(rawName)
	if name == "" or name == "None" then return false, "Bitte zuerst einen Config-Namen eingeben!" end
	local okJson, json = pcall(HttpService.JSONEncode, HttpService, Cfg.CaptureCurrent())
	if not okJson then return false, "JSON-Fehler beim Speichern" end
	local okW, errW = Cfg.SafeWriteText(Cfg.FilePath(name), json)
	if not okW then return false, "Speichern blockiert: " .. tostring(errW) end
	local list, found = Cfg.LoadIndex(), false
	for _, n in ipairs(list) do if n == name then found = true; break end end
	if not found then table.insert(list, name); Cfg.SaveIndex(list) end
	Cfg.SelectedConfigName = name; Cfg.UpdateUI(name)
	return true, "Config '" .. name .. "' gespeichert!"
end

function Cfg.LoadNamed(rawName)
	local name = Cfg.SanitizeName(rawName)
	if name == "" or name == "None" then return false, "Keine Config ausgewählt!" end
	local raw = Cfg.SafeReadText(Cfg.FilePath(name))
	if not raw or raw == "" then return false, "Config '" .. name .. "' nicht gefunden!" end
	local okDec, data = pcall(HttpService.JSONDecode, HttpService, raw)
	if not okDec or type(data) ~= "table" then return false, "Config '" .. name .. "' ist beschädigt!" end
	Cfg.ApplyLoaded(data)
	return true, "Config '" .. name .. "' geladen!"
end

function Cfg.DeleteNamed(rawName)
	local name = Cfg.SanitizeName(rawName)
	if name == "" or name == "None" then return false, "Keine Config ausgewählt!" end
	if type(delfile) == "function" then pcall(delfile, Cfg.FilePath(name)) end
	local newList = {}
	for _, n in ipairs(Cfg.LoadIndex()) do if n ~= name then table.insert(newList, n) end end
	Cfg.SaveIndex(newList)
	if Cfg.GetAutoloadName() == name then Cfg.SafeWriteText(Cfg.AUTOLOAD_FILE, "") end
	if Cfg.SelectedConfigName == name then Cfg.SelectedConfigName = newList[1] or "" end
	Cfg.UpdateUI(newList[1])
	return true, "Config '" .. name .. "' gelöscht!"
end

function Cfg.GetTargetName()
	local typed = Cfg.SanitizeName(Cfg.TypedConfigName)
	if typed ~= "" and typed ~= "None" then return typed end
	local picked = Cfg.SanitizeName(Cfg.SelectedConfigName)
	return (picked ~= "" and picked ~= "None") and picked or ""
end

--// 14. LUNA UI SETUP
State.Window = Luna:CreateWindow({
	Name = SCRIPT_NAME, Subtitle = "v3.5", LogoID = nil,
	LoadingEnabled = false, LoadingTitle = nil, LoadingSubtitle = nil,
	ConfigSettings = { RootFolder = nil, ConfigFolder = "6ix_Config" }, KeySystem = false
})
State.Window.Bind = Enum.KeyCode.Unknown
Style.CollectLunaAcrylic()

State.Window:CreateHomeTab({ SupportedExecutors = { "All" }, DiscordInvite = (CleanDiscordCode ~= "" and CleanDiscordCode or "1234"), Icon = 1 })

local Tabs = {
	Farming = State.Window:CreateTab({ Name = "Farming Automation", Icon = "autorenew", ImageSource = "Material", ShowTitle = false }),
	Upgrades = State.Window:CreateTab({ Name = "Upgrades & Progression", Icon = "trending_up", ImageSource = "Material", ShowTitle = false }),
	Pets = State.Window:CreateTab({ Name = "Pets & Rewards", Icon = "pets", ImageSource = "Material", ShowTitle = false }),
	Settings = State.Window:CreateTab({ Name = "Settings", Icon = "settings", ImageSource = "Material", ShowTitle = false })
}

--// TAB 1: FARMING AUTOMATION
do
	local t = Tabs.Farming
	t:CreateSection("Weather")
	State.RainParagraph = t:CreateParagraph({ Title = "Weather Event", Text = "Checking..." })
	State.UIControls.RainNotify = t:CreateToggle({ Name = "Rain Alert (30s Warning)", CurrentValue = Settings.RainNotify, Callback = function(v) Settings.RainNotify = v end }, "Toggle_RainNotify")

	t:CreateSection("Auto Farm")
	State.UIControls.AutoHarvest = t:CreateToggle({ Name = "Auto Harvest", CurrentValue = Settings.AutoHarvest, Callback = function(v) Settings.AutoHarvest = v; EnsureFarmLoop() end }, "Toggle_AutoHarvest")
	State.UIControls.AutoPlant = t:CreateToggle({ Name = "Auto Plant", CurrentValue = Settings.AutoPlant, Callback = function(v) Settings.AutoPlant = v; EnsureFarmLoop() end }, "Toggle_AutoPlant")
	State.UIControls.AutoUpgradeCrops = t:CreateToggle({ Name = "Auto Upgrade Crops", CurrentValue = Settings.AutoUpgradeCrops, Callback = function(v) Settings.AutoUpgradeCrops = v; EnsureFarmLoop() end }, "Toggle_AutoUpgradeCrops")
	State.UIControls.SeedSelect = t:CreateDropdown({ Name = "Seed To Plant", Options = Maps.SeedOptions, CurrentOption = { Settings.SelectedSeed }, MultipleOptions = false, Callback = function(o) Settings.SelectedSeed = type(o) == "table" and o[1] or o; FarmCache.NextUpgradeScan = 0 end }, "Dropdown_SeedSelect")

	t:CreateSection("Auto Sprinklers")
	State.UIControls.AutoPlaceSprinklers = t:CreateToggle({ Name = "Auto Place Sprinklers", CurrentValue = Settings.AutoPlaceSprinklers, Callback = function(v) Settings.AutoPlaceSprinklers = v; EnsureFarmLoop() end }, "Toggle_AutoPlaceSprinklers")
	State.UIControls.AutoUpgradeSprinklers = t:CreateToggle({ Name = "Auto Upgrade Sprinklers", CurrentValue = Settings.AutoUpgradeSprinklers, Callback = function(v) Settings.AutoUpgradeSprinklers = v; EnsureFarmLoop() end }, "Toggle_AutoUpgradeSprinklers")

	t:CreateSection("Auto Sell")
	State.UIControls.AutoSell = t:CreateToggle({ Name = "Auto Sell", CurrentValue = Settings.AutoSell, Callback = function(v) Settings.AutoSell = v; if v then StartAutoSellLoop() else State.SellLoopId += 1 end end }, "Toggle_AutoSell")
	State.UIControls.SellKeep = t:CreateInput({ Name = "Keep Amount Per Crop", PlaceholderText = "0 (e.g. 100 or 100000)", CurrentValue = "0", Numeric = true, MaxCharacters = 9, Enter = false, Callback = function(txt) Settings.SellKeepAmount = math.max(0, math.floor(tonumber(txt) or 0)) end }, "Input_SellKeep")
	State.UIControls.SellInterval = t:CreateDropdown({ Name = "Sell Interval", Options = Maps.SellIntervalOptions, CurrentOption = { "5s (Default)" }, MultipleOptions = false, Callback = function(o) local p = type(o) == "table" and o[1] or o; State.SelectedSellIntervalLabel = p; Settings.SellInterval = Maps.SellIntervalMap[p] or 5 end }, "Dropdown_SellInterval")
	t:CreateButton({ Name = "Sell All Now", Callback = function()
		task.spawn(function()
			local soldCount, err = SellAllCrops()
			if State.IsUnloaded then return end
			if soldCount > 0 then Notify("Sold!", "attach_money", "Sold " .. soldCount .. " crops.")
			else Notify("Nothing Sold", "info", err or "No crops to sell.") end
		end)
	end })
end

--// TAB 2: UPGRADES & PROGRESSION
do
	local t = Tabs.Upgrades
	t:CreateSection("Rebirth")
	State.UIControls.AutoRebirth = t:CreateToggle({ Name = "Auto Rebirth", CurrentValue = Settings.AutoRebirth, Callback = function(v) Settings.AutoRebirth = v; if v then StartAutoRebirthLoop() else State.RebirthLoopId += 1 end end }, "Toggle_AutoRebirth")

	t:CreateSection("Auto Buy Shop")
	State.ShopStatusParagraph = t:CreateParagraph({ Title = "Last Auto-Bought", Text = "None yet" })
	State.UIControls.BuyHarvest = t:CreateToggle({ Name = "Auto Buy Harvest (Hoes)", CurrentValue = Settings.AutoBuyHarvest, Callback = function(v) Settings.AutoBuyHarvest = v; EnsureShopLoop() end }, "Toggle_BuyHarvest")
	State.UIControls.BuyWater = t:CreateToggle({ Name = "Auto Buy Water (Sprinklers)", CurrentValue = Settings.AutoBuyWater, Callback = function(v) Settings.AutoBuyWater = v; EnsureShopLoop() end }, "Toggle_BuyWater")
	State.UIControls.BuySeeds = t:CreateToggle({ Name = "Auto Buy Potatoes (Seeds)", CurrentValue = Settings.AutoBuySeeds, Callback = function(v) Settings.AutoBuySeeds = v; EnsureShopLoop() end }, "Toggle_BuySeeds")
	State.UIControls.BuyOnlyBestPotato = t:CreateToggle({ Name = "Buy Only Best Potato", CurrentValue = Settings.BuyOnlyBestPotato, Callback = function(v) Settings.BuyOnlyBestPotato = v end }, "Toggle_BuyOnlyBestPotato")
	State.UIControls.UnlimitedPotatoBuy = t:CreateToggle({ Name = "Unlimited Potato Buy", CurrentValue = Settings.UnlimitedPotatoBuy, Callback = function(v) Settings.UnlimitedPotatoBuy = v end }, "Toggle_UnlimitedPotatoBuy")
	State.UIControls.ShopLimit = t:CreateDropdown({ Name = "Buy Limit (Water & Seeds)", Options = Maps.ShopLimitOptions, CurrentOption = { "1x (New Unlocks)" }, MultipleOptions = false, Callback = function(o) local p = type(o) == "table" and o[1] or o; State.SelectedShopLimitLabel = p; Settings.ShopBuyLimit = Maps.ShopLimitMap[p] or 1 end }, "Dropdown_ShopLimit")
end

--// TAB 3: PETS & REWARDS
do
	local t = Tabs.Pets
	t:CreateSection("Pets")
	State.UIControls.AutoEquipBest = t:CreateToggle({ Name = "Auto Equip Best", CurrentValue = Settings.AutoEquipBest, Callback = function(v) Settings.AutoEquipBest = v; if v then StartEquipBestLoop() else State.EquipBestLoopId += 1 end end }, "Toggle_AutoEquipBest")
	t:CreateButton({ Name = "Equip Best Now", Callback = function() task.spawn(function() local ok = EquipBestPets(); if not State.IsUnloaded then Notify("Pets", "pets", ok and "Equipped best pets!" or "Could not equip pets.") end end) end })
	State.UIControls.AutoMergeAll = t:CreateToggle({ Name = "Auto Merge All", CurrentValue = Settings.AutoMergeAll, Callback = function(v) Settings.AutoMergeAll = v; if v then StartMergeAllLoop() else State.MergeAllLoopId += 1 end end }, "Toggle_AutoMergeAll")
	t:CreateButton({ Name = "Merge All Now", Callback = function() task.spawn(function() local ok = MergeAllPets(); if not State.IsUnloaded then Notify("Pets", "pets", ok and "Merged all pets!" or "Could not merge pets.") end end) end })

	t:CreateSection("Playtime Rewards")
	State.UIControls.AutoPlaytime = t:CreateToggle({ Name = "Auto Claim Playtime", CurrentValue = Settings.AutoClaimPlaytime, Callback = function(v) Settings.AutoClaimPlaytime = v; if v then StartPlaytimeLoop() else State.PlaytimeLoopId += 1 end end }, "Toggle_AutoPlaytime")

	t:CreateSection("Egg Opener")
	State.EggStatusParagraph = t:CreateParagraph({ Title = "Last Hatched", Text = "None yet  |  Opened: 0" })
	State.UIControls.EggSelect = t:CreateDropdown({ Name = "Select Egg", Options = Maps.EggOptions, CurrentOption = { Settings.SelectedEgg }, MultipleOptions = false, Callback = function(o) Settings.SelectedEgg = type(o) == "table" and o[1] or o end }, "Dropdown_EggSelect")
	State.AutoEggToggle = t:CreateToggle({ Name = "Auto Hatch", CurrentValue = Settings.AutoEgg, Callback = function(v) Settings.AutoEgg = v; if v then StartAutoEggLoop() else State.EggLoopId += 1 end end }, "Toggle_AutoEgg")
	State.UIControls.EggNotify = t:CreateToggle({ Name = "Hatch Notifications", CurrentValue = Settings.EggNotify, Callback = function(v) Settings.EggNotify = v end }, "Toggle_EggNotify")
	State.UIControls.EggInterval = t:CreateDropdown({ Name = "Hatch Speed", Options = Maps.EggIntervalOptions, CurrentOption = { "Normal (1.0s)" }, MultipleOptions = false, Callback = function(o) local p = type(o) == "table" and o[1] or o; State.SelectedEggIntervalLabel = p; Settings.EggInterval = Maps.EggIntervalMap[p] or 1.0 end }, "Dropdown_EggInterval")
end

--// TAB 4: SETTINGS
local function CreateUnboundBind(tab, name, flag, onTrigger)
	local entry = { name = name, isBound = false, currentKey = "Unknown", bindObj = nil, unbindBtn = nil, keyLabel = nil, refreshVisual = nil }
	entry.doUnbind = function()
		entry.isBound = false; entry.currentKey = "Unknown"
		if entry.bindObj and type(entry.bindObj.Set) == "function" then
			local beforeTxt = entry.keyLabel and entry.keyLabel.Text or nil
			local ok = pcall(entry.bindObj.Set, entry.bindObj, "Unknown")
			if not ok or (entry.keyLabel and beforeTxt and entry.keyLabel.Text == beforeTxt) then pcall(entry.bindObj.Set, entry.bindObj, { CurrentBind = "Unknown" }) end
		end
		if entry.keyLabel and entry.keyLabel.Parent then pcall(function() entry.keyLabel.Text = "None" end) end
		if entry.refreshVisual then entry.refreshVisual() end
	end
	State.UnboundBindEntries[name] = entry
	entry.bindObj = tab:CreateBind({
		Name = name, CurrentBind = "Unknown", HoldToInteract = false,
		Callback = function(val)
			if State.IsUnloaded then return end
			if type(val) == "string" then
				entry.isBound = (val ~= "Unknown" and val ~= "None" and val ~= "")
				entry.currentKey = entry.isBound and val or "Unknown"
				if entry.refreshVisual then entry.refreshVisual() end; return
			end
			if entry.isBound then onTrigger(val) end
		end,
		OnChangedCallback = function(bindEnum)
			if State.IsUnloaded then return end
			if typeof(bindEnum) == "EnumItem" then entry.isBound = (bindEnum ~= Enum.KeyCode.Unknown); entry.currentKey = entry.isBound and bindEnum.Name or "Unknown"
			elseif type(bindEnum) == "string" then entry.isBound = (bindEnum ~= "Unknown" and bindEnum ~= "None" and bindEnum ~= ""); entry.currentKey = entry.isBound and bindEnum or "Unknown" end
			if entry.refreshVisual then entry.refreshVisual() end
		end
	}, flag)
	return entry.bindObj
end

do
	local t = Tabs.Settings
	t:CreateSection("Keybinds")
	State.UIControls.MenuBind = t:CreateBind({
		Name = "Menu Keybind", CurrentBind = State.CurrentMenuBindName, HoldToInteract = false,
		Callback = function(val)
			if State.IsUnloaded then return end
			if type(val) == "string" and Enum.KeyCode[val] then
				State.CurrentMenuBindName = val; Style.LastMenuBindChange = os.clock()
				if State.Window then State.Window.Bind = Enum.KeyCode.Unknown end
				if not State.IsApplyingConfig then Notify("Menu Keybind", "keyboard", "Updated to [" .. val .. "]") end
			end
		end,
		OnChangedCallback = function(bindEnum)
			if State.IsUnloaded then return end
			Style.LastMenuBindChange = os.clock()
			if typeof(bindEnum) == "EnumItem" and bindEnum ~= Enum.KeyCode.Unknown then State.CurrentMenuBindName = bindEnum.Name
			elseif type(bindEnum) == "string" and Enum.KeyCode[bindEnum] then State.CurrentMenuBindName = bindEnum end
			if State.Window then State.Window.Bind = Enum.KeyCode.Unknown end
		end
	}, "WindowMenuBind")

	CreateUnboundBind(t, "Auto Hatch Keybind", "Bind_ToggleAutoEgg", function(val) if val == true then ToggleAutoEggPerKeybind() end end)
	CreateUnboundBind(t, "Manual Rebirth", "Bind_ManualRebirth", function() local ok, success = TryRebirth(); if ok and success then AutoClickNextPopup() end end)
	CreateUnboundBind(t, "Manual Sell", "Bind_ManualSell", function() task.spawn(SellAllCrops) end)

	t:CreateSection("Configurations")
	Cfg.StatusParagraph = t:CreateParagraph({ Title = "Config Status", Text = "Saved: None\nAutoload: Off" })
	t:CreateInput({ Name = "Config Name", PlaceholderText = "z.B. main", CurrentValue = "", Numeric = false, MaxCharacters = 24, Enter = false, Callback = function(txt) Cfg.TypedConfigName = tostring(txt or "") end })

	local initialConfigList = Cfg.LoadIndex()
	local initialConfigOpts = (#initialConfigList > 0) and initialConfigList or { "None" }
	Cfg.SelectedConfigName = initialConfigList[1] or ""
	Cfg.Dropdown = t:CreateDropdown({
		Name = "Select Config", Options = initialConfigOpts, CurrentOption = { initialConfigOpts[1] }, MultipleOptions = false,
		Callback = function(o) local p = type(o) == "table" and o[1] or o; if type(p) == "string" and p ~= "None" then Cfg.SelectedConfigName = p end end
	})

	t:CreateButton({ Name = "Save / Overwrite Config", Callback = function() local ok, msg = Cfg.SaveNamed(Cfg.GetTargetName()); Notify(ok and "Config Saved" or "Config Error", ok and "save" or "warning", msg) end })
	t:CreateButton({ Name = "Load Config", Callback = function()
		local target = Cfg.SanitizeName(Cfg.SelectedConfigName)
		if target == "" or target == "None" then target = Cfg.SanitizeName(Cfg.TypedConfigName) end
		local ok, msg = Cfg.LoadNamed(target)
		Notify(ok and "Config Loaded" or "Config Error", ok and "download" or "warning", msg)
	end })
	t:CreateButton({ Name = "Set as Autoload", Callback = function()
		local target = Cfg.SanitizeName(Cfg.SelectedConfigName)
		if target == "" or target == "None" then target = Cfg.SanitizeName(Cfg.TypedConfigName) end
		if target == "" or target == "None" then Notify("Config Error", "warning", "Bitte zuerst eine Config auswählen!"); return end
		local okW, errW = Cfg.SafeWriteText(Cfg.AUTOLOAD_FILE, target)
		Cfg.UpdateUI(target)
		Notify(okW and "Autoload Set" or "Config Error", okW and "autorenew" or "warning", okW and ("'" .. target .. "' lädt ab jetzt automatisch!") or errW)
	end })
	t:CreateButton({ Name = "Clear Autoload", Callback = function() Cfg.SafeWriteText(Cfg.AUTOLOAD_FILE, ""); Cfg.UpdateUI(); Notify("Autoload Cleared", "info", "Autoload deaktiviert.") end })
	t:CreateButton({ Name = "Delete Config", Callback = function()
		local target = Cfg.SanitizeName(Cfg.SelectedConfigName)
		if target == "" or target == "None" then target = Cfg.SanitizeName(Cfg.TypedConfigName) end
		local ok, msg = Cfg.DeleteNamed(target)
		Notify(ok and "Config Deleted" or "Config Error", ok and "delete" or "warning", msg)
	end })

	t:CreateSection("Script")
	State.UIControls.AntiAFK = t:CreateToggle({ Name = "Anti-AFK (No Idle Kick)", CurrentValue = Settings.AntiAFK, Callback = function(v) Settings.AntiAFK = v; if v then StartAntiAfk() else StopAntiAfk() end end }, "Toggle_AntiAFK")
	t:CreateButton({ Name = "Unload Script", Callback = function()
		State.IsUnloaded = true
		Settings.AutoHarvest = false; Settings.AutoPlant = false; Settings.AutoUpgradeCrops = false
		Settings.AutoPlaceSprinklers = false; Settings.AutoUpgradeSprinklers = false; Settings.AutoClaimPlaytime = false
		Settings.AutoRebirth = false; Settings.AutoSell = false; Settings.AutoBuyHarvest = false
		Settings.AutoBuyWater = false; Settings.AutoBuySeeds = false; Settings.UnlimitedPotatoBuy = false
		Settings.AutoEgg = false; Settings.AutoEquipBest = false; Settings.AutoMergeAll = false; Settings.AntiAFK = false
		StopAntiAfk()
		if Style.MenuToggleConn then pcall(Style.MenuToggleConn.Disconnect, Style.MenuToggleConn); Style.MenuToggleConn = nil end
		if Style.ViewportConn then pcall(Style.ViewportConn.Disconnect, Style.ViewportConn); Style.ViewportConn = nil end
		if Style.AcrylicEnforceConn then pcall(Style.AcrylicEnforceConn.Disconnect, Style.AcrylicEnforceConn); Style.AcrylicEnforceConn = nil end
		Style.IsMenuHidden = false
		State.FarmLoopId += 1; State.PlaytimeLoopId += 1; State.RebirthLoopId += 1; State.SellLoopId += 1
		State.ShopLoopId += 1; State.EggLoopId += 1; State.EquipBestLoopId += 1; State.MergeAllLoopId += 1
		if OriginalRewardShow and type(Mods.RewardScreen) == "table" then pcall(function() Mods.RewardScreen.show = OriginalRewardShow end) end
		Style.CollectLunaAcrylic()
		for eff in pairs(Style.AcrylicEffects) do if eff and eff.Parent then pcall(function() eff.Enabled = false end) end end
		for part in pairs(Style.AcrylicParts) do if part and part.Parent then pcall(function() part.LocalTransparencyModifier = 1; part.Transparency = 1; part.Parent = nil end) end end
		if Style.NotifyGui and Style.NotifyGui.Parent then pcall(Style.NotifyGui.Destroy, Style.NotifyGui) end
		if Style.MobileToggleGui and Style.MobileToggleGui.Parent then pcall(Style.MobileToggleGui.Destroy, Style.MobileToggleGui) end
		local gui = Style.LunaRootGui or Style.FindLunaGui({ State.Window, State.StatusLabel, State.RainParagraph, State.AutoEggToggle })
		if gui then
			local mf = Style.ResolveLunaMainFrame(gui)
			if mf then pcall(function() mf.Visible = false end) end
			if gui:IsA("ScreenGui") then pcall(function() gui.Enabled = false end)
			elseif gui:IsA("GuiObject") then pcall(function() gui.Visible = false end) end
			task.delay(0.3, function() if gui and gui.Parent then pcall(function() gui.Parent = nil end) end end)
		end
	end })
	State.StatusLabel = t:CreateLabel({ Text = "Status: Ready", Style = 2 })
end

if Style.MenuToggleConn then pcall(Style.MenuToggleConn.Disconnect, Style.MenuToggleConn) end
Style.MenuToggleConn = UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if State.IsUnloaded or gameProcessed or UserInputService:GetFocusedTextBox() then return end
	if os.clock() - Style.LastMenuBindChange < 0.3 then return end
	local bindCode = State.CurrentMenuBindName and Enum.KeyCode[State.CurrentMenuBindName]
	if bindCode and bindCode ~= Enum.KeyCode.Unknown and input.KeyCode == bindCode then
		Style.ToggleMenuVisibility()
	end
end)

Cfg.UpdateUI()
Style.ApplyCleanStyle({ State.Window, Tabs.Settings, Tabs.Farming, Tabs.Upgrades, Tabs.Pets, State.StatusLabel, State.RainParagraph, State.AutoEggToggle })
StartRainTrackerLoop()
StartAntiAfk()

task.delay(0.25, function()
	if State.IsUnloaded then return end
	local autoName = Cfg.GetAutoloadName()
	if autoName ~= "" then
		local ok, msg = Cfg.LoadNamed(autoName)
		if ok then Cfg.UpdateUI(autoName); Notify("Autoload", "autorenew", msg) end
	end
end)

if AUTO_OPEN_DISCORD_ON_START then
	task.delay(0.5, function() if not State.IsUnloaded then PromptDiscordInvite(CleanDiscordCode) end end)
end
