--// 0. Script & Discord Config
local SCRIPT_NAME = "6ix"
local SCRIPT_LOGO_ID = "136842429497731" -- Roblox-ID ("123..."), direkter PNG-Link ("https://...") oder lokale Datei ("6ix_logo.png")
local LOGO_SIZE = 46 -- Größe des Logos oben links in Pixeln (Standard war 32)
local LOGO_ZOOM = 1.35 -- Zoom gegen den transparenten Rand im Bild (1.0 = normal, 1.35 = größer)
local DISCORD_INVITE_CODE = "JCDGG3Zdvv" -- Nur deinen Code nach discord.gg/ eintragen (z.B. "meinserver")
local AUTO_OPEN_DISCORD_ON_START = true -- Auf true setzen, damit Discord beim Start direkt aufgeht

--// 1. Load Luna UI (mit Schutz gegen System32 / Access-Denied-Fehler)
local LunaSource = game:HttpGet("https://raw.githubusercontent.com/Nebula-Softworks/Luna-Interface-Suite/refs/heads/main/source.lua", true)
local LunaLoader = assert(loadstring(LunaSource))

if type(makefolder) == "function" then
	local okMake, resMake = pcall(makefolder, "6ix_Config")
	local canWriteWorkspace = okMake and (resMake ~= false)
	if canWriteWorkspace and type(isfolder) == "function" then
		local okIs, isDir = pcall(isfolder, "6ix_Config")
		if not okIs or not isDir then
			canWriteWorkspace = false
		end
	end
	if not canWriteWorkspace and type(setfenv) == "function" then
		local baseEnv = (type(getgenv) == "function" and getgenv()) or getfenv(0)
		local safeEnv = setmetatable({
			makefolder = function(...)
				local ok, res = pcall(makefolder, ...)
				return ok and res or nil
			end,
			writefile = function(...)
				if type(writefile) ~= "function" then return nil end
				local ok, res = pcall(writefile, ...)
				return ok and res or nil
			end,
			listfiles = function(...)
				if type(listfiles) ~= "function" then return {} end
				local ok, res = pcall(listfiles, ...)
				return (ok and type(res) == "table") and res or {}
			end,
			isfolder = function(...)
				if type(isfolder) ~= "function" then return false end
				local ok, res = pcall(isfolder, ...)
				return ok and res or false
			end,
			isfile = function(...)
				if type(isfile) ~= "function" then return false end
				local ok, res = pcall(isfile, ...)
				return ok and res or false
			end,
			readfile = function(...)
				if type(readfile) ~= "function" then return "" end
				local ok, res = pcall(readfile, ...)
				return ok and res or ""
			end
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
local LocalPlayer = Players.LocalPlayer

local function NormalizeDiscordCode(raw)
	if type(raw) ~= "string" then return "" end
	local code = raw:gsub("%s+", "")
	code = code:gsub("^https?://discord%.com/invite/", "")
	code = code:gsub("^https?://discord%.gg/", "")
	code = code:gsub("^discord%.gg/", "")
	code = code:gsub("^/", "")
	return code
end

local CleanDiscordCode = NormalizeDiscordCode(DISCORD_INVITE_CODE)

local function PromptDiscordInvite(code)
	code = NormalizeDiscordCode(code)
	if code == "" or code == "1234" then return end

	local req = (type(request) == "function" and request)
		or (type(http_request) == "function" and http_request)
		or (syn and syn.request)
		or (http and http.request)

	if req then
		task.spawn(function()
			pcall(req, {
				Url = "http://127.0.0.1:6463/rpc?v=1",
				Method = "POST",
				Headers = {
					["Content-Type"] = "application/json",
					["Origin"] = "https://discord.com"
				},
				Body = HttpService:JSONEncode({
					cmd = "INVITE_BROWSER",
					nonce = HttpService:GenerateGUID(false),
					args = { code = code }
				})
			})
		end)
	end

	if type(setclipboard) == "function" then
		pcall(setclipboard, "https://discord.gg/" .. code)
	end
end

local okItemInfo, ItemInfo = pcall(function()
	return require(ReplicatedStorage:WaitForChild("ItemInfo", 5))
end)

local okShopCfg, ShopConfig = pcall(function()
	return require(ReplicatedStorage:WaitForChild("ShopConfig", 5))
end)

local okMinionCfg, MinionConfig = pcall(function()
	return require(ReplicatedStorage:WaitForChild("MinionConfig", 5))
end)

local okRewardScreen, RewardScreen = pcall(function()
	return require(ReplicatedStorage:WaitForChild("RewardScreen", 5))
end)

local okCropLookup, CropLookup = pcall(function()
	return require(ReplicatedStorage:WaitForChild("CropLookup", 5))
end)

local okWorldDayNight, WorldDayNight = pcall(function()
	return require(ReplicatedStorage:WaitForChild("WorldDayNight", 5))
end)

local okPlaytimeCfg, PlaytimeRewardsConfig = pcall(function()
	return require(ReplicatedStorage:WaitForChild("PlaytimeRewardsConfig", 5))
end)

local okPlacementGrid, PlacementGrid = pcall(function()
	return require(ReplicatedStorage:WaitForChild("PlacementGrid", 5))
end)

local okSprinklerRanges, SprinklerRanges = pcall(function()
	return require(ReplicatedStorage:WaitForChild("SprinklerRanges", 5))
end)

local PotatoDesigns = ReplicatedStorage:FindFirstChild("PotatoDesigns")

--// Option Maps
local EggOptions = {
	"Farm Egg ($1K)",
	"Golden Egg ($10K)",
	"Royal Egg ($100K)",
	"Mythic Egg ($1M)",
	"Divine Egg ($25M)",
	"Ascension Egg ($50M)"
}

local EggKeyMap = {
	["Farm Egg ($1K)"] = "Farm",
	["Golden Egg ($10K)"] = "Golden",
	["Royal Egg ($100K)"] = "Royal",
	["Mythic Egg ($1M)"] = "Mythic",
	["Divine Egg ($25M)"] = "Divine",
	["Ascension Egg ($50M)"] = "Ascension"
}

local SellIntervalOptions = {
	"3s (Fast)",
	"5s (Default)",
	"10s",
	"20s",
	"30s"
}

local SellIntervalMap = {
	["3s (Fast)"] = 3,
	["5s (Default)"] = 5,
	["10s"] = 10,
	["20s"] = 20,
	["30s"] = 30
}

local EggIntervalOptions = {
	"Fast (0.5s)",
	"Normal (1.0s)",
	"Safe (1.5s)",
	"Slow (2.5s)"
}

local EggIntervalMap = {
	["Fast (0.5s)"] = 0.5,
	["Normal (1.0s)"] = 1.0,
	["Safe (1.5s)"] = 1.5,
	["Slow (2.5s)"] = 2.5
}

local SeedOptions = {
	"Auto (Best Crop)",
	"Galaxy Potato",
	"Celestial Potato",
	"Mythic Potato",
	"Storm Potato",
	"Phoenix Potato",
	"Ultraviolet Potato",
	"Emerald Potato",
	"Infrared Potato",
	"Frost Potato",
	"Golden Potato",
	"Sweet Potato",
	"Potato",
	"God Potato"
}

local SeedIdMap = {
	["Galaxy Potato"] = "GalaxyPotato",
	["Celestial Potato"] = "CelestialPotato",
	["Mythic Potato"] = "MythicPotato",
	["God Potato"] = "GodPotato",
	["Storm Potato"] = "StormPotato",
	["Phoenix Potato"] = "PhoenixPotato",
	["Ultraviolet Potato"] = "UltravioletPotato",
	["Emerald Potato"] = "EmeraldPotato",
	["Infrared Potato"] = "InfraredPotato",
	["Frost Potato"] = "FrostPotato",
	["Golden Potato"] = "GoldenPotato",
	["Sweet Potato"] = "SweetPotato",
	["Potato"] = "Potato"
}

local SeedPriorityMap = {
	["AdminPotato"] = 2000,
	["GammaPotato"] = 1500,
	["PrismPotato"] = 1300,
	["GalaxyPotato"] = 1200,
	["CelestialPotato"] = 1100,
	["MythicPotato"] = 1000,
	["GodPotato"] = 950,
	["StormPotato"] = 900,
	["PhoenixPotato"] = 800,
	["UltravioletPotato"] = 700,
	["EmeraldPotato"] = 600,
	["InfraredPotato"] = 500,
	["FrostPotato"] = 400,
	["GoldenPotato"] = 300,
	["SweetPotato"] = 200,
	["Potato"] = 100
}

if okShopCfg and ShopConfig and type(ShopConfig.ITEMS) == "table" then
	for idx, item in ipairs(ShopConfig.ITEMS) do
		if type(item) == "table" and item.category == "Seeds" and type(item.id) == "string" then
			if not SeedPriorityMap[item.id] then
				local p = tonumber(item.price) or 0
				SeedPriorityMap[item.id] = 100 + (p > 0 and (math.log10(p + 1) * 180) or idx)
			end
		end
	end
end

local FallbackSprinklerBoost = {
	BasicSprinkler = 1,
	QualitySprinkler = 1.25,
	SuperSprinkler = 1.5,
	GoldenSprinkler = 2,
	SunriseSprinkler = 2,
	DiamondSprinkler = 2.5,
	MegaSprinkler = 3,
	StormSprinkler = 3.5,
	EmberSprinkler = 4,
	RainCloudSprinkler = 5,
	MythicSprinkler = 6,
	StarfallSprinkler = 7,
	GalaxySprinkler = 8,
	GodSprinkler = 10
}

local ShopLimitOptions = {
	"1x (New Unlocks)",
	"5x",
	"10x",
	"25x"
}

local ShopLimitMap = {
	["1x (New Unlocks)"] = 1,
	["5x"] = 5,
	["10x"] = 10,
	["25x"] = 25
}

--// 3. Settings
local Settings = {
	-- Weather
	RainNotify = true,

	-- Farm
	AutoHarvest = false,
	AutoPlant = false,
	AutoUpgradeCrops = false,
	SelectedSeed = "Auto (Best Crop)",
	AutoPlaceSprinklers = false,
	AutoUpgradeSprinklers = false,

	-- Rewards
	AutoClaimPlaytime = false,

	-- Rebirth
	AutoRebirth = false,
	RebirthInterval = 1.5,

	-- Sell
	AutoSell = false,
	SellKeepAmount = 0,
	SellInterval = 5,

	-- Shop Auto Buy
	AutoBuyHarvest = false,
	AutoBuyWater = false,
	AutoBuySeeds = false,
	BuyOnlyBestPotato = true,
	UnlimitedPotatoBuy = false,
	ShopBuyLimit = 1,
	ShopCheckInterval = 2,

	-- Eggs & Pets
	SelectedEgg = "Farm Egg ($1K)",
	AutoEgg = false,
	EggNotify = false,
	EggInterval = 1.0,
	AutoEquipBest = false,
	AutoMergeAll = false
}

local FarmLoopId = 0
local PlaytimeLoopId = 0
local RebirthLoopId = 0
local SellLoopId = 0
local ShopLoopId = 0
local EggLoopId = 0
local EquipBestLoopId = 0
local MergeAllLoopId = 0
local IsSellingNow = false
local IsShoppingNow = false
local IsUnloaded = false
local IsApplyingConfig = false
local TotalEggsOpened = 0
local RainParagraph = nil
local ShopStatusParagraph = nil
local EggStatusParagraph = nil
local AutoEggToggle = nil
local StatusLabel = nil
local UnboundBindEntries = {}
local UIControls = {}
local SelectedSellIntervalLabel = "5s (Default)"
local SelectedShopLimitLabel = "1x (New Unlocks)"
local SelectedEggIntervalLabel = "Normal (1.0s)"
local CurrentMenuBindName = "K"
local Window = nil

--// ==========================================
--// 4. SHARED HELPERS
--// ==========================================
local function IsCrop(itemId, tool)
	if tool then
		if tool:GetAttribute("ToolKind") or tool:GetAttribute("Place") then
			return false
		end
		if tool:GetAttribute("PotatoType") or tool:FindFirstChild("PotatoInput") then
			return true
		end
	end

	if type(itemId) == "string" then
		if itemId == "Potato" then
			return true
		end
		if PotatoDesigns and PotatoDesigns:FindFirstChild(itemId) then
			return true
		end
	end

	return false
end

local function GetSeedPriority(itemId, tool)
	if type(itemId) == "string" and SeedPriorityMap[itemId] then
		return SeedPriorityMap[itemId]
	end
	if tool then
		local t = tonumber(tool:GetAttribute("Tier"))
		if t then return 1000 + t end
	end
	return 50
end

local function GetSprinklerPower(itemId)
	if type(itemId) ~= "string" then return 0 end

	if okSprinklerRanges and SprinklerRanges then
		if type(SprinklerRanges.Legacy) == "table" and SprinklerRanges.Legacy[itemId] then
			itemId = SprinklerRanges.Legacy[itemId]
		end
		if type(SprinklerRanges.GrowBoost) == "table" and type(SprinklerRanges.GrowBoost[itemId]) == "number" then
			return SprinklerRanges.GrowBoost[itemId]
		end
		if type(SprinklerRanges[itemId]) == "number" then
			return FallbackSprinklerBoost[itemId] or 1
		end
	end

	return FallbackSprinklerBoost[itemId] or 0
end

local function IsSprinklerItem(itemId)
	if type(itemId) ~= "string" then return false end
	if okSprinklerRanges and SprinklerRanges then
		if type(SprinklerRanges.Legacy) == "table" and SprinklerRanges.Legacy[itemId] then
			return true
		end
		if type(SprinklerRanges[itemId]) == "number" then
			return true
		end
	end
	return FallbackSprinklerBoost[itemId] ~= nil
end

local function GetMyCash()
	local gold = LocalPlayer:GetAttribute("GoldCount")
	if type(gold) == "number" then
		return gold
	end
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

	local bestObj = nil
	local bestDist = math.huge

	for _, obj in ipairs(shops:GetChildren()) do
		if obj.Name == modelName then
			if obj:GetAttribute("Owner") == LocalPlayer.UserId then
				return obj
			end
			if myPos then
				local ok, pivot = pcall(function() return obj:GetPivot() end)
				if ok and pivot then
					local d = (pivot.Position - myPos).Magnitude
					if d < bestDist then
						bestDist = d
						bestObj = obj
					end
				end
			elseif not bestObj then
				bestObj = obj
			end
		end
	end

	return bestObj
end

local function FindBestHoe()
	local char = LocalPlayer.Character
	local bp = LocalPlayer:FindFirstChild("Backpack")

	if char then
		for _, obj in ipairs(char:GetChildren()) do
			if obj:IsA("Tool") and obj:GetAttribute("ToolKind") == "Hoe" then
				return obj
			end
		end
	end

	if bp then
		local best, bestTier = nil, -1
		for _, obj in ipairs(bp:GetChildren()) do
			if obj:IsA("Tool") and obj:GetAttribute("ToolKind") == "Hoe" then
				local tier = obj:GetAttribute("Tier") or 0
				if tier > bestTier then
					bestTier = tier
					best = obj
				end
			end
		end
		return best
	end

	return nil
end

local function FindSeedTool()
	local targetId = SeedIdMap[Settings.SelectedSeed]
	local char = LocalPlayer.Character
	local bp = LocalPlayer:FindFirstChild("Backpack")

	local candidates = {}
	for _, container in ipairs({ char, bp }) do
		if container then
			for _, obj in ipairs(container:GetChildren()) do
				if obj:IsA("Tool") then
					local itemId = obj:GetAttribute("ItemId")
					local qty = obj:GetAttribute("Quantity") or 0
					if itemId and qty > 0 and IsCrop(itemId, obj) then
						if targetId then
							if itemId == targetId then
								return obj
							end
						else
							table.insert(candidates, {
								tool = obj,
								priority = GetSeedPriority(itemId, obj),
								qty = qty,
								equipped = (container == char)
							})
						end
					end
				end
			end
		end
	end

	if #candidates > 0 then
		table.sort(candidates, function(a, b)
			if a.priority ~= b.priority then
				return a.priority > b.priority
			end
			if a.equipped ~= b.equipped then
				return a.equipped
			end
			return a.qty > b.qty
		end)
		return candidates[1].tool
	end

	return nil
end

local function FindBestSprinklerTool()
	local char = LocalPlayer.Character
	local bp = LocalPlayer:FindFirstChild("Backpack")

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
							bestPower = pwr
							bestId = itemId
							bestTool = obj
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
		pcall(function()
			hum:EquipTool(tool)
		end)
		task.wait(0.08)
	end
	return tool.Parent == char
end

--// ==========================================
--// 5. AUTO HARVEST, AUTO PLANT, CROP UPGRADE & SPRINKLERS
--// ==========================================
local HarvestCooldown = {}
local PlantCooldown = {}
local CropReplaceCooldown = {}
local CropReplaceTries = {}
local SprinklerPlotCooldown = {}
local CachedMyTiles = {}
local LastTileScan = 0
local CachedSprinklerPlots = {}
local LastPlotScan = 0

local function GetMyFarmTiles()
	local now = os.clock()
	if now - LastTileScan < 8 and #CachedMyTiles > 0 then
		return CachedMyTiles
	end

	LastTileScan = now
	table.clear(CachedMyTiles)

	local ft = workspace:FindFirstChild("FarmTiles")
	if not ft then return CachedMyTiles end

	local uid = LocalPlayer.UserId
	for _, strip in ipairs(ft:GetChildren()) do
		for _, tile in ipairs(strip:GetChildren()) do
			if tile:IsA("BasePart") and tile:GetAttribute("OwnerUserId") == uid and tile:GetAttribute("LandOwned") == true then
				table.insert(CachedMyTiles, tile)
			end
		end
	end

	return CachedMyTiles
end

local function GetMySprinklerPlots()
	local now = os.clock()
	if now - LastPlotScan < 15 and #CachedSprinklerPlots > 0 then
		return CachedSprinklerPlots
	end

	if not (okPlacementGrid and PlacementGrid and type(PlacementGrid.snap) == "function") then
		return CachedSprinklerPlots
	end

	LastPlotScan = now
	table.clear(CachedSprinklerPlots)

	local myTiles = GetMyFarmTiles()
	if #myTiles == 0 then return CachedSprinklerPlots end

	local uid = LocalPlayer.UserId
	local seenKeys = {}

	for _, tile in ipairs(myTiles) do
		if tile.Parent and tile:GetAttribute("Tillable") ~= false then
			local gx = tile:GetAttribute("GridX")
			local gz = tile:GetAttribute("GridZ")
			if gx == nil or gz == nil or (gx % 5 == 0 and gz % 5 == 0) then
				local okS, snappedCF, gridKey, centerTile = pcall(PlacementGrid.snap, "farm", tile.Position, 0, "BasicSprinkler")
				if okS and snappedCF and gridKey and not seenKeys[gridKey] then
					if not centerTile or (centerTile:GetAttribute("OwnerUserId") == uid and centerTile:GetAttribute("LandOwned") == true) then
						seenKeys[gridKey] = true
						table.insert(CachedSprinklerPlots, {
							gridKey = gridKey,
							pos = snappedCF.Position,
							centerTile = centerTile
						})
					end
				end
			end
		end
	end

	return CachedSprinklerPlots
end

local function GetCropPosition(crop)
	local bcf = crop:GetAttribute("BaseCFrame")
	if typeof(bcf) == "CFrame" then
		return bcf.Position
	end
	local ok, pivot = pcall(function() return crop:GetPivot() end)
	if ok and pivot then
		return pivot.Position
	end
	return nil
end

local function DoHarvestStep()
	local cropsFolder = workspace:FindFirstChild("Crops")
	local harvestRemote = ReplicatedStorage:FindFirstChild("HarvestCrop")
	if not (cropsFolder and harvestRemote and harvestRemote:IsA("RemoteEvent")) then
		return false
	end

	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp then return false end

	local canTP = not (hum and hum.Sit)
	local now = os.clock()
	local uid = LocalPlayer.UserId
	local myPos = hrp.Position
	local nearestCrop, nearestPos, nearestDist = nil, nil, math.huge

	for _, crop in ipairs(cropsFolder:GetChildren()) do
		if crop:GetAttribute("Owner") == uid and crop:GetAttribute("Ready") == true then
			local cd = HarvestCooldown[crop]
			if not cd or now > cd then
				local cpos = GetCropPosition(crop)
				if cpos then
					local d = (cpos - myPos).Magnitude
					if canTP or d <= 18 then
						if d < nearestDist then
							nearestDist = d
							nearestCrop = crop
							nearestPos = cpos
						end
					end
				end
			end
		end
	end

	if not nearestCrop then
		return false
	end

	local hoe = FindBestHoe()
	if hoe then
		EquipToolSafe(hoe)
	end

	if nearestDist > 14 then
		if canTP then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.CFrame = CFrame.new(nearestPos + Vector3.new(0, 3, 0))
			task.wait(0.12)
		else
			return false
		end
	end

	if IsUnloaded or IsSellingNow or IsShoppingNow or not Settings.AutoHarvest then
		return false
	end

	HarvestCooldown[nearestCrop] = os.clock() + 1.5
	if okCropLookup and CropLookup and type(CropLookup.HarvestTargets) == "function" then
		local okT, targets = pcall(CropLookup.HarvestTargets, LocalPlayer, nearestCrop)
		if okT and type(targets) == "table" then
			for _, t in ipairs(targets) do
				HarvestCooldown[t] = os.clock() + 1.5
			end
		end
	end

	pcall(function()
		harvestRemote:FireServer(nearestCrop)
	end)

	return true
end

local function DoPlantStep()
	local plantRemote = ReplicatedStorage:FindFirstChild("PlantPotato")
	if not (plantRemote and plantRemote:IsA("RemoteEvent")) then
		return false
	end

	local seedTool = FindSeedTool()
	if not seedTool then
		return false
	end

	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp then return false end

	local myTiles = GetMyFarmTiles()
	if #myTiles == 0 then return false end

	local canTP = not (hum and hum.Sit)
	local now = os.clock()
	local myPos = hrp.Position
	local nearestTile, nearestDist = nil, math.huge

	for _, tile in ipairs(myTiles) do
		if tile.Parent and tile:GetAttribute("Tilled") == true and not tile:GetAttribute("Planted") then
			local cd = PlantCooldown[tile]
			if not cd or now > cd then
				local d = (tile.Position - myPos).Magnitude
				if canTP or d <= 14 then
					if d < nearestDist then
						nearestDist = d
						nearestTile = tile
					end
				end
			end
		end
	end

	if not nearestTile then
		return false
	end

	if not EquipToolSafe(seedTool) then
		return false
	end

	if nearestDist > 13 then
		if canTP then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.CFrame = CFrame.new(nearestTile.Position + Vector3.new(0, 3.5, 0))
			task.wait(0.1)
		else
			return false
		end
	end

	if IsUnloaded or IsSellingNow or IsShoppingNow or not Settings.AutoPlant then
		return false
	end

	local curPos = hrp.Position
	local plantedAny = false
	local burstCount = 0

	for _, tile in ipairs(myTiles) do
		if IsUnloaded or IsSellingNow or IsShoppingNow or not Settings.AutoPlant then break end
		if burstCount >= 28 then break end
		if (seedTool:GetAttribute("Quantity") or 0) <= 0 then break end

		if tile.Parent and tile:GetAttribute("Tilled") == true and not tile:GetAttribute("Planted") then
			local cd = PlantCooldown[tile]
			if not cd or os.clock() > cd then
				local d = (tile.Position - curPos).Magnitude
				if d <= 13.5 then
					PlantCooldown[tile] = os.clock() + 1.5
					pcall(function()
						plantRemote:FireServer(tile)
					end)
					plantedAny = true
					burstCount += 1
					task.wait(0.02)
				end
			end
		end
	end

	return plantedAny
end

local function DoCropUpgradeStep()
	if not Settings.AutoUpgradeCrops then
		return false
	end

	local cropsFolder = workspace:FindFirstChild("Crops")
	local replaceRemote = ReplicatedStorage:FindFirstChild("ReplaceCrop")
	if not (cropsFolder and replaceRemote and replaceRemote:IsA("RemoteEvent")) then
		return false
	end

	local seedTool = FindSeedTool()
	if not seedTool then
		return false
	end

	local bestId = seedTool:GetAttribute("ItemId")
	if not bestId then
		return false
	end

	local bestPrio = GetSeedPriority(bestId, seedTool)
	local isManualSeed = SeedIdMap[Settings.SelectedSeed] ~= nil

	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp then return false end

	local canTP = not (hum and hum.Sit)
	local now = os.clock()
	local uid = LocalPlayer.UserId
	local myPos = hrp.Position

	local nearestCrop, nearestPos, nearestDist = nil, nil, math.huge
	local lowestPlantedPrio = math.huge

	for _, crop in ipairs(cropsFolder:GetChildren()) do
		if crop:GetAttribute("Owner") == uid and crop:GetAttribute("PlantedAt") ~= nil then
			if not (Settings.AutoHarvest and crop:GetAttribute("Ready") == true) then
				local cd = CropReplaceCooldown[crop]
				if not cd or now > cd then
					local plantedId = crop:GetAttribute("CropId") or "Potato"
					if plantedId ~= bestId then
						local plantedPrio = GetSeedPriority(plantedId, nil)
						if isManualSeed or plantedPrio < bestPrio then
							local cpos = GetCropPosition(crop)
							if cpos then
								local d = (cpos - myPos).Magnitude
								if canTP or d <= 19 then
									if plantedPrio < lowestPlantedPrio or (plantedPrio == lowestPlantedPrio and d < nearestDist) then
										lowestPlantedPrio = plantedPrio
										nearestDist = d
										nearestCrop = crop
										nearestPos = cpos
									end
								end
							end
						end
					end
				end
			end
		end
	end

	if not nearestCrop then
		return false
	end

	if not EquipToolSafe(seedTool) then
		return false
	end

	if nearestDist > 16 then
		if canTP then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.CFrame = CFrame.new(nearestPos + Vector3.new(0, 3.5, 0))
			task.wait(0.12)
		else
			return false
		end
	end

	if IsUnloaded or IsSellingNow or IsShoppingNow or not Settings.AutoUpgradeCrops then
		return false
	end

	local curPos = hrp.Position
	local replacedAny = false
	local burstCount = 0

	for _, crop in ipairs(cropsFolder:GetChildren()) do
		if IsUnloaded or IsSellingNow or IsShoppingNow or not Settings.AutoUpgradeCrops then break end
		if burstCount >= 22 then break end
		if (seedTool:GetAttribute("Quantity") or 0) <= 0 then break end
		if seedTool.Parent ~= char then break end

		if crop.Parent and crop:GetAttribute("Owner") == uid and crop:GetAttribute("PlantedAt") ~= nil then
			if not (Settings.AutoHarvest and crop:GetAttribute("Ready") == true) then
				local cd = CropReplaceCooldown[crop]
				if not cd or os.clock() > cd then
					local plantedId = crop:GetAttribute("CropId") or "Potato"
					if plantedId ~= bestId then
						local plantedPrio = GetSeedPriority(plantedId, nil)
						if isManualSeed or plantedPrio < bestPrio then
							local cpos = GetCropPosition(crop)
							if cpos then
								local d = (cpos - curPos).Magnitude
								if d <= 18 then
									local tries = (CropReplaceTries[crop] or 0) + 1
									CropReplaceTries[crop] = tries
									CropReplaceCooldown[crop] = os.clock() + (tries >= 2 and 30 or 2.2)
									pcall(function()
										replaceRemote:FireServer(crop)
									end)
									replacedAny = true
									burstCount += 1
									task.wait(0.03)
								end
							end
						end
					end
				end
			end
		end
	end

	return replacedAny
end

local function DoSprinklerStep()
	if not (Settings.AutoPlaceSprinklers or Settings.AutoUpgradeSprinklers) then
		return false
	end

	local placeRemote = ReplicatedStorage:FindFirstChild("PlaceItem")
	if not (placeRemote and placeRemote:IsA("RemoteEvent")) then
		return false
	end

	if LocalPlayer:GetAttribute("DataLoaded") == false or LocalPlayer:GetAttribute("FarmReady") == false then
		return false
	end

	local tool, itemId, bestPower = FindBestSprinklerTool()
	if not tool or bestPower <= 0 then
		return false
	end

	local plots = GetMySprinklerPlots()
	if #plots == 0 then
		return false
	end

	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp then return false end

	local canTP = not (hum and hum.Sit)
	local uid = LocalPlayer.UserId
	local placedMap = {}
	local placedFolder = workspace:FindFirstChild("Placed")
	if placedFolder then
		for _, obj in ipairs(placedFolder:GetChildren()) do
			if obj:GetAttribute("Owner") == uid then
				local gk = obj:GetAttribute("GridKey")
				if gk and IsSprinklerItem(obj:GetAttribute("ItemId")) then
					placedMap[gk] = obj
				end
			end
		end
	end

	local now = os.clock()
	local myPos = hrp.Position
	local bestCandidate = nil
	local bestExistingPower = math.huge
	local bestDist = math.huge

	for _, plot in ipairs(plots) do
		local cd = SprinklerPlotCooldown[plot.gridKey]
		if not cd or now > cd then
			local existing = placedMap[plot.gridKey]
			local existingPower = existing and GetSprinklerPower(existing:GetAttribute("ItemId")) or 0

			local wantsPlace = (existing == nil and Settings.AutoPlaceSprinklers)
				or (existing ~= nil and existingPower < bestPower and Settings.AutoUpgradeSprinklers)

			if wantsPlace then
				local d = (plot.pos - myPos).Magnitude
				if canTP or d <= 24 then
					if existingPower < bestExistingPower or (existingPower == bestExistingPower and d < bestDist) then
						bestExistingPower = existingPower
						bestDist = d
						bestCandidate = {
							plot = plot,
							existing = existing
						}
					end
				end
			end
		end
	end

	if not bestCandidate then
		return false
	end

	if not EquipToolSafe(tool) then
		return false
	end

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

	if IsUnloaded or IsSellingNow or IsShoppingNow or not (Settings.AutoPlaceSprinklers or Settings.AutoUpgradeSprinklers) then
		return false
	end

	SprinklerPlotCooldown[bestCandidate.plot.gridKey] = os.clock() + 2.5
	pcall(function()
		placeRemote:FireServer(itemId, targetPos, 0, bestCandidate.existing)
	end)

	return true
end

local function EnsureFarmLoop()
	if IsUnloaded then return end
	if not (Settings.AutoHarvest or Settings.AutoPlant or Settings.AutoUpgradeCrops or Settings.AutoPlaceSprinklers or Settings.AutoUpgradeSprinklers) then
		FarmLoopId += 1
		return
	end

	FarmLoopId += 1
	local myId = FarmLoopId

	task.spawn(function()
		while not IsUnloaded and (Settings.AutoHarvest or Settings.AutoPlant or Settings.AutoUpgradeCrops or Settings.AutoPlaceSprinklers or Settings.AutoUpgradeSprinklers) and FarmLoopId == myId do
			if IsSellingNow or IsShoppingNow then
				task.wait(0.25)
			else
				local didWork = false

				if Settings.AutoHarvest then
					didWork = DoHarvestStep()
				end

				if not IsUnloaded and not IsSellingNow and not IsShoppingNow and (Settings.AutoPlaceSprinklers or Settings.AutoUpgradeSprinklers) then
					local placedSprinkler = DoSprinklerStep()
					didWork = didWork or placedSprinkler
				end

				if not IsUnloaded and not IsSellingNow and not IsShoppingNow and Settings.AutoPlant then
					local planted = DoPlantStep()
					didWork = didWork or planted
				end

				if not IsUnloaded and not IsSellingNow and not IsShoppingNow and Settings.AutoUpgradeCrops then
					local upgraded = DoCropUpgradeStep()
					didWork = didWork or upgraded
				end

				task.wait(didWork and 0.1 or 0.45)
			end
		end
	end)
end

--// ==========================================
--// 6. AUTO CLAIM PLAYTIME REWARDS
--// ==========================================
local PlaytimeFailCooldown = {}

local function IsPlaytimeRewardClaimed(claimedRaw, idx)
	if claimedRaw == "" then return false end
	return string.find(claimedRaw, "%f[%d]" .. tostring(idx) .. "%f[%D]") ~= nil
end

local function RunPlaytimeClaimPass()
	if IsUnloaded or not (okPlaytimeCfg and PlaytimeRewardsConfig) then return end

	local ptRemote = ReplicatedStorage:FindFirstChild("PlaytimeReward")
	if not ptRemote or not ptRemote:IsA("RemoteFunction") then return end

	local playTime = tonumber(LocalPlayer:GetAttribute("PlayTime")) or 0
	local claimedRaw = tostring(LocalPlayer:GetAttribute("PlaytimeClaimed") or "")
	local now = os.clock()

	if type(PlaytimeRewardsConfig.Rewards) == "table" then
		for idx, rew in pairs(PlaytimeRewardsConfig.Rewards) do
			if IsUnloaded or not Settings.AutoClaimPlaytime then return end
			if type(rew) == "table" and not rew.retired and not IsPlaytimeRewardClaimed(claimedRaw, idx) then
				local reqSec = (tonumber(rew.at) or 0) * 60
				if playTime >= reqSec then
					local cd = PlaytimeFailCooldown[idx]
					if not cd or now > cd then
						local ok, success, msg = pcall(ptRemote.InvokeServer, ptRemote, "Claim", idx)
						if ok and success then
							PlaytimeFailCooldown[idx] = os.clock() + 30
							Luna:Notification({
								Title = "Playtime Reward",
								Icon = "card_giftcard",
								ImageSource = "Material",
								Content = tostring(msg or ("Claimed gift #" .. tostring(idx) .. "!"))
							})
							task.wait(0.35)
						else
							PlaytimeFailCooldown[idx] = os.clock() + 15
						end
					end
				end
			end
		end
	end

	local petIdx = PlaytimeRewardsConfig.PET_INDEX
	if petIdx ~= nil and type(PlaytimeRewardsConfig.specialState) == "function" then
		local okS, state = pcall(PlaytimeRewardsConfig.specialState, LocalPlayer)
		if okS and state == "ready" then
			local cd = PlaytimeFailCooldown[petIdx]
			if not cd or os.clock() > cd then
				local ok, success, msg = pcall(ptRemote.InvokeServer, ptRemote, "Claim", petIdx)
				if ok and success then
					PlaytimeFailCooldown[petIdx] = os.clock() + 30
					Luna:Notification({
						Title = "Playtime Reward",
						Icon = "card_giftcard",
						ImageSource = "Material",
						Content = tostring(msg or "Claimed Exclusive Egg Reward!")
					})
				else
					PlaytimeFailCooldown[petIdx] = os.clock() + 15
				end
			end
		end
	end
end

local function StartPlaytimeLoop()
	if IsUnloaded then return end
	PlaytimeLoopId += 1
	local myId = PlaytimeLoopId

	task.spawn(function()
		while not IsUnloaded and Settings.AutoClaimPlaytime and PlaytimeLoopId == myId do
			RunPlaytimeClaimPass()
			local waited = 0
			while not IsUnloaded and Settings.AutoClaimPlaytime and PlaytimeLoopId == myId and waited < 5 do
				task.wait(0.25)
				waited += 0.25
			end
		end
	end)
end

--// ==========================================
--// 7. REBIRTH LOGIC + SKIP REWARD POPUP
--// ==========================================
local OriginalRewardShow = nil

if okRewardScreen and type(RewardScreen) == "table" and type(RewardScreen.show) == "function" then
	local isFrozen = type(table.isfrozen) == "function" and table.isfrozen(RewardScreen)
	if not isFrozen then
		OriginalRewardShow = RewardScreen.show
		RewardScreen.show = function(items, opts, ...)
			if not IsUnloaded and Settings.AutoRebirth and type(opts) == "table" and type(opts.title) == "string" then
				if string.find(string.upper(opts.title), "REBIRTH") then
					return
				end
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
			if IsUnloaded then return end
			for _, gui in ipairs(pgui:GetChildren()) do
				if gui:IsA("ScreenGui") and gui.Enabled and string.find(string.lower(gui.Name), "reward") then
					for _, obj in ipairs(gui:GetDescendants()) do
						if obj:IsA("GuiButton") and obj.Visible then
							local txt = ""
							if obj:IsA("TextButton") then
								txt = obj.Text
							else
								local lbl = obj:FindFirstChildWhichIsA("TextLabel")
								if lbl then txt = lbl.Text end
							end
							local lowerTxt = string.lower(txt)
							if string.find(lowerTxt, "next") or string.find(lowerTxt, "awesome") then
								if type(getconnections) == "function" then
									for _, conn in ipairs(getconnections(obj.Activated)) do
										pcall(function() conn:Fire() end)
									end
									for _, conn in ipairs(getconnections(obj.MouseButton1Click)) do
										pcall(function() conn:Fire() end)
									end
								elseif type(firesignal) == "function" then
									pcall(firesignal, obj.Activated)
									pcall(firesignal, obj.MouseButton1Click)
								end
							end
						end
					end
				end
			end
			task.wait(0.2)
		end
	end)
end

local function TryRebirth()
	if IsUnloaded then return false, false, "Unloaded" end

	local rebirthRemote = ReplicatedStorage:FindFirstChild("RebirthRequest")
	if not rebirthRemote or not rebirthRemote:IsA("RemoteFunction") then
		return false, false, "RebirthRequest not found"
	end

	local ok, success, reason = pcall(rebirthRemote.InvokeServer, rebirthRemote, "Gold", 1)
	return ok, success, reason
end

local function StartAutoRebirthLoop()
	if IsUnloaded then return end
	RebirthLoopId += 1
	local myId = RebirthLoopId

	task.spawn(function()
		while not IsUnloaded and Settings.AutoRebirth and RebirthLoopId == myId do
			local ok, success = TryRebirth()

			if not IsUnloaded and ok and success then
				Luna:Notification({
					Title = "Rebirth",
					Icon = "autorenew",
					ImageSource = "Material",
					Content = "Rebirth successful!"
				})
				AutoClickNextPopup()
			end

			local waited = 0
			while not IsUnloaded and Settings.AutoRebirth and RebirthLoopId == myId and waited < Settings.RebirthInterval do
				task.wait(0.25)
				waited += 0.25
			end
		end
	end)
end

--// ==========================================
--// 8. AUTO SELL LOGIC
--// ==========================================
local function NeedsRetry(reason)
	if type(reason) ~= "string" then return false end
	local r = string.lower(reason)
	return string.find(r, "slow")
		or string.find(r, "close")
		or string.find(r, "near")
		or string.find(r, "stand")
		or string.find(r, "shop")
		or string.find(r, "far")
		or string.find(r, "reach")
end

local function SellAllCrops()
	if IsUnloaded then return 0, nil end
	if IsSellingNow or IsShoppingNow then
		return 0, "Busy..."
	end

	local shopRequest = ReplicatedStorage:FindFirstChild("ShopRequest")
	if not shopRequest or not shopRequest:IsA("RemoteFunction") then
		return 0, "ShopRequest not found"
	end

	IsSellingNow = true

	local cropsToSell = {}
	local handledIds = {}

	for _, container in ipairs({ LocalPlayer:FindFirstChild("Backpack"), LocalPlayer.Character }) do
		if container then
			for _, obj in ipairs(container:GetChildren()) do
				if obj:IsA("Tool") then
					local itemId = obj:GetAttribute("ItemId")
					if itemId and not handledIds[itemId] and IsCrop(itemId, obj) then
						handledIds[itemId] = true

						local total = 0
						if okItemInfo and type(ItemInfo) == "table" and ItemInfo[itemId] and ItemInfo[itemId].count then
							total = LocalPlayer:GetAttribute(ItemInfo[itemId].count) or 0
						else
							total = obj:GetAttribute("Quantity") or 0
						end

						local toSell = math.floor(total - Settings.SellKeepAmount)
						if toSell > 0 then
							table.insert(cropsToSell, { id = itemId, amount = toSell })
						end
					end
				end
			end
		end
	end

	if okItemInfo and type(ItemInfo) == "table" then
		for itemId, info in pairs(ItemInfo) do
			if not handledIds[itemId] and type(info) == "table" and info.count and IsCrop(itemId, nil) then
				handledIds[itemId] = true
				local total = LocalPlayer:GetAttribute(info.count) or 0
				local toSell = math.floor(total - Settings.SellKeepAmount)
				if toSell > 0 then
					table.insert(cropsToSell, { id = itemId, amount = toSell })
				end
			end
		end
	end

	if #cropsToSell == 0 then
		IsSellingNow = false
		return 0, nil
	end

	table.sort(cropsToSell, function(a, b)
		return a.amount > b.amount
	end)

	local savedCFrame = nil
	local didTeleport = false
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")

	if hrp and (not hum or not hum.Sit) then
		local stand = FindNearestShopModel("SellStand")
		if stand then
			local okPivot, standPivot = pcall(function() return stand:GetPivot() end)
			if okPivot and standPivot then
				local dist = (hrp.Position - standPivot.Position).Magnitude
				if dist > 15 then
					savedCFrame = hrp.CFrame
					hrp.AssemblyLinearVelocity = Vector3.zero
					hrp.CFrame = standPivot + Vector3.new(0, 4, 0)
					didTeleport = true
					task.wait(0.45)
				end
			end
		end
	end

	local soldCount = 0
	local lastError = nil

	for idx, entry in ipairs(cropsToSell) do
		if IsUnloaded then break end

		local ok, success, reason = pcall(shopRequest.InvokeServer, shopRequest, "Sell", entry.id, entry.amount)

		if ok and not success and NeedsRetry(reason) and not IsUnloaded then
			task.wait(0.75)
			ok, success, reason = pcall(shopRequest.InvokeServer, shopRequest, "Sell", entry.id, entry.amount)
		end

		if ok and success then
			soldCount += entry.amount
		else
			lastError = ok and (reason or "Sell failed") or tostring(success)
		end

		if idx < #cropsToSell and not IsUnloaded then
			task.wait(0.8)
		end
	end

	if didTeleport and savedCFrame and hrp and hrp.Parent then
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.CFrame = savedCFrame
	end

	IsSellingNow = false
	return soldCount, lastError
end

local function StartAutoSellLoop()
	if IsUnloaded then return end
	SellLoopId += 1
	local myId = SellLoopId

	task.spawn(function()
		while not IsUnloaded and Settings.AutoSell and SellLoopId == myId do
			local sold, err = SellAllCrops()
			if not IsUnloaded then
				if sold > 0 then
					Luna:Notification({
						Title = "Auto Sell",
						Icon = "attach_money",
						ImageSource = "Material",
						Content = "Sold " .. sold .. " crops!"
					})
				elseif err and err ~= "Busy..." then
					Luna:Notification({
						Title = "Auto Sell",
						Icon = "info",
						ImageSource = "Material",
						Content = tostring(err)
					})
				end
			end

			local waited = 0
			while not IsUnloaded and Settings.AutoSell and SellLoopId == myId and waited < Settings.SellInterval do
				task.wait(0.25)
				waited += 0.25
			end
		end
	end)
end
--// ==========================================
--// 9. AUTO BUY SHOP LOGIC (HARVEST / WATER / SEEDS)
--// ==========================================
Settings.AntiAFK = true

local ShopOwnedPermanent = {}
local ShopBlockedIds = {}

local function GetOwnedItemCount(itemId)
	if okItemInfo and type(ItemInfo) == "table" and type(ItemInfo[itemId]) == "table" and ItemInfo[itemId].count then
		local cnt = LocalPlayer:GetAttribute(ItemInfo[itemId].count)
		if type(cnt) == "number" then
			return cnt
		end
	end

	local total = 0
	for _, container in ipairs({ LocalPlayer:FindFirstChild("Backpack"), LocalPlayer.Character }) do
		if container then
			for _, obj in ipairs(container:GetChildren()) do
				if obj:IsA("Tool") and obj:GetAttribute("ItemId") == itemId then
					total += (obj:GetAttribute("Quantity") or 1)
				end
			end
		end
	end
	return total
end

local function IsShopItemEnabled(cat)
	if cat == "Harvest" then
		return Settings.AutoBuyHarvest
	elseif cat == "Water" then
		return Settings.AutoBuyWater
	elseif cat == "Seeds" then
		return Settings.AutoBuySeeds
	end
	return false
end

local function GetShopItemsToBuy()
	local toBuy = {}
	if not (okShopCfg and ShopConfig and type(ShopConfig.ITEMS) == "table") then
		return toBuy
	end

	local myCash = GetMyCash()
	local seedCandidates = {}
	local farmBusy = Settings.AutoHarvest or Settings.AutoPlant or Settings.AutoUpgradeCrops or Settings.AutoPlaceSprinklers or Settings.AutoUpgradeSprinklers
	local maxBatch = (Settings.UnlimitedPotatoBuy and farmBusy) and 25 or 10

	for _, item in ipairs(ShopConfig.ITEMS) do
		if type(item) == "table" and item.id and IsShopItemEnabled(item.category) and not ShopBlockedIds[item.id] then
			if ShopConfig.ARCHIVED and ShopConfig.ARCHIVED[item.id] then
				ShopBlockedIds[item.id] = true
			elseif item.robux or item.devProduct or item.gamepass or (item.currency and item.currency ~= "Gold" and item.currency ~= "Cash") then
				ShopBlockedIds[item.id] = true
			else
				local okVis, vis = pcall(ShopConfig.visible, LocalPlayer, item)
				local okLock, locked = pcall(ShopConfig.isLocked, LocalPlayer, item)

				if (not okVis or vis == true) and (not okLock or locked == false) then
					local owned = GetOwnedItemCount(item.id)
					local okP, price = pcall(ShopConfig.priceFor, LocalPlayer, item.price, item)
					price = (okP and type(price) == "number") and price or (tonumber(item.price) or 0)

					if item.category == "Seeds" then
						if price >= 0 and myCash >= price then
							local isUnlimited = Settings.UnlimitedPotatoBuy == true
							if isUnlimited or owned < Settings.ShopBuyLimit then
								local batch = isUnlimited and maxBatch or math.max(1, math.min(maxBatch, Settings.ShopBuyLimit - owned))
								if price > 0 then
									batch = math.min(batch, math.floor(myCash / price))
								end
								if batch >= 1 then
									table.insert(seedCandidates, {
										id = item.id,
										cat = item.category,
										price = price,
										prio = GetSeedPriority(item.id, nil),
										batch = batch
									})
								end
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
		table.sort(seedCandidates, function(a, b)
			if a.prio ~= b.prio then
				return a.prio > b.prio
			end
			return a.price > b.price
		end)

		if Settings.BuyOnlyBestPotato then
			table.insert(toBuy, seedCandidates[1])
		else
			for _, sc in ipairs(seedCandidates) do
				table.insert(toBuy, sc)
			end
		end
	end

	return toBuy
end

local function RunShopAutoBuyPass()
	if IsUnloaded or IsSellingNow or IsShoppingNow then return end
	if not (Settings.AutoBuyHarvest or Settings.AutoBuyWater or Settings.AutoBuySeeds) then return end

	local shopRequest = ReplicatedStorage:FindFirstChild("ShopRequest")
	if not shopRequest or not shopRequest:IsA("RemoteFunction") then return end

	local items = GetShopItemsToBuy()
	if #items == 0 then return end

	IsShoppingNow = true

	local savedCFrame = nil
	local didTeleport = false
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")

	if hrp and (not hum or not hum.Sit) then
		local buyShop = FindNearestShopModel("BuyShop")
		if buyShop then
			local okPivot, shopPivot = pcall(function() return buyShop:GetPivot() end)
			if okPivot and shopPivot then
				local dist = (hrp.Position - shopPivot.Position).Magnitude
				if dist > 16 then
					savedCFrame = hrp.CFrame
					hrp.AssemblyLinearVelocity = Vector3.zero
					hrp.CFrame = shopPivot + Vector3.new(0, 4, 0)
					didTeleport = true
					task.wait(0.45)
				end
			end
		end
	end

	for idx, entry in ipairs(items) do
		if IsUnloaded then break end

		local batchCount = math.max(1, tonumber(entry.batch) or 1)
		local boughtCount = 0

		for step = 1, batchCount do
			if IsUnloaded or not IsShopItemEnabled(entry.cat) then break end
			if entry.price > 0 and GetMyCash() < entry.price then break end

			local ok, success, reason = pcall(shopRequest.InvokeServer, shopRequest, "BuyItem", entry.id)

			if ok and not success and NeedsRetry(reason) and not IsUnloaded then
				task.wait(0.75)
				ok, success, reason = pcall(shopRequest.InvokeServer, shopRequest, "BuyItem", entry.id)
			end

			if ok and success then
				boughtCount += 1
				if entry.cat == "Harvest" then
					ShopOwnedPermanent[entry.id] = true
					break
				end
				if step < batchCount then
					task.wait(0.12)
				end
			else
				if ok and type(reason) == "string" then
					local rl = string.lower(reason)
					if string.find(rl, "already own") then
						ShopOwnedPermanent[entry.id] = true
					elseif string.find(rl, "archived") or string.find(rl, "unavailable") or string.find(rl, "not for sale") or string.find(rl, "robux") then
						ShopBlockedIds[entry.id] = true
					end
				end
				break
			end
		end

		if boughtCount > 0 then
			local amountTag = boughtCount > 1 and (tostring(boughtCount) .. "x ") or ""
			if ShopStatusParagraph then
				pcall(function()
					ShopStatusParagraph:Set({
						Title = "Last Auto-Bought",
						Text = amountTag .. entry.id .. " (" .. entry.cat .. ")"
					})
				end)
			end

			Luna:Notification({
				Title = "Auto Buy",
				Icon = "shopping_cart",
				ImageSource = "Material",
				Content = "Bought " .. amountTag .. entry.id .. "!"
			})
		end

		if idx < #items and not IsUnloaded then
			task.wait(0.5)
		end
	end

	if didTeleport and savedCFrame and hrp and hrp.Parent then
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.CFrame = savedCFrame
	end

	IsShoppingNow = false
end

local function EnsureShopLoop()
	if IsUnloaded then return end
	if not (Settings.AutoBuyHarvest or Settings.AutoBuyWater or Settings.AutoBuySeeds) then
		ShopLoopId += 1
		return
	end

	ShopLoopId += 1
	local myId = ShopLoopId

	task.spawn(function()
		while not IsUnloaded and (Settings.AutoBuyHarvest or Settings.AutoBuyWater or Settings.AutoBuySeeds) and ShopLoopId == myId do
			RunShopAutoBuyPass()

			local farmBusy = Settings.AutoHarvest or Settings.AutoPlant or Settings.AutoUpgradeCrops or Settings.AutoPlaceSprinklers or Settings.AutoUpgradeSprinklers
			local waitSec = Settings.ShopCheckInterval
			if Settings.AutoBuySeeds and Settings.UnlimitedPotatoBuy then
				waitSec = farmBusy and 5.0 or 0.6
			end

			local waited = 0
			while not IsUnloaded and (Settings.AutoBuyHarvest or Settings.AutoBuyWater or Settings.AutoBuySeeds) and ShopLoopId == myId and waited < waitSec do
				task.wait(0.25)
				waited += 0.25
			end
		end
	end)
end

--// ==========================================
--// 10. AUTO HATCH + AUTO EQUIP BEST + AUTO MERGE ALL
--// ==========================================
local function FindPetInfo(petId)
	if not (okMinionCfg and MinionConfig and MinionConfig.Pets) or petId == nil then
		return nil
	end
	if type(MinionConfig.Pets[petId]) == "table" then
		return MinionConfig.Pets[petId]
	end
	for _, entry in ipairs(MinionConfig.Pets) do
		if type(entry) == "table" and (entry.id == petId or entry.Id == petId or entry.name == petId) then
			return entry
		end
	end
	return nil
end

local function GetPetText(reveal, rawRes)
	local autoSoldTag = ""
	if type(rawRes) == "table" and (rawRes.autoSold or rawRes.sold) then
		autoSoldTag = " [Auto-Sold]"
	end

	if reveal == nil then
		return "Pet Hatched" .. autoSoldTag
	end

	local petId = reveal
	local extraTag = ""
	if type(reveal) == "table" then
		petId = reveal.id or reveal.pet or reveal.petId or reveal[1]
		if reveal.shiny or reveal.isShiny then
			extraTag = " [SHINY]"
		elseif reveal.variant then
			extraTag = " [" .. tostring(reveal.variant) .. "]"
		end
	end

	local info = FindPetInfo(petId)
	if info then
		local pname = info.name or info.Name or info.title or tostring(petId)
		local prarity = info.rarity or info.Rarity
		local rarityStr = prarity and (" (" .. tostring(prarity) .. ")") or ""
		return tostring(pname) .. rarityStr .. extraTag .. autoSoldTag
	end

	return "Pet #" .. tostring(petId) .. extraTag .. autoSoldTag
end

local function UpdateEggStatus(petText)
	TotalEggsOpened += 1
	if EggStatusParagraph then
		pcall(function()
			EggStatusParagraph:Set({
				Title = "Last Hatched",
				Text = petText .. "\nEgg: " .. Settings.SelectedEgg .. "  |  Opened: " .. TotalEggsOpened
			})
		end)
	end
end

local function HatchOneEgg(eggKey)
	if IsUnloaded then return false, "Unloaded" end

	local minionRemote = ReplicatedStorage:FindFirstChild("MinionRequest")
	if not minionRemote or not minionRemote:IsA("RemoteFunction") then
		return false, "MinionRequest not found"
	end

	local ok, res = pcall(minionRemote.InvokeServer, minionRemote, "Hatch", eggKey)
	if not ok then
		return false, tostring(res)
	end

	if type(res) == "table" then
		if res.reveal ~= nil then
			return true, GetPetText(res.reveal, res)
		end

		local msg = res.message or res.msg or res.error or res.err
		if msg then
			return false, tostring(msg)
		end
		return false, "Could not hatch egg"
	end

	return false, tostring(res)
end

local function EquipBestPets()
	if IsUnloaded then return false end
	local minionRemote = ReplicatedStorage:FindFirstChild("MinionRequest")
	if not minionRemote or not minionRemote:IsA("RemoteFunction") then
		return false
	end
	local ok = pcall(minionRemote.InvokeServer, minionRemote, "EquipBest")
	return ok
end

local function MergeAllPets()
	if IsUnloaded then return false end
	local minionRemote = ReplicatedStorage:FindFirstChild("MinionRequest")
	if not minionRemote or not minionRemote:IsA("RemoteFunction") then
		return false
	end
	local ok = pcall(minionRemote.InvokeServer, minionRemote, "MergeAll")
	return ok
end

local function StartEquipBestLoop()
	if IsUnloaded then return end
	EquipBestLoopId += 1
	local myId = EquipBestLoopId

	task.spawn(function()
		while not IsUnloaded and Settings.AutoEquipBest and EquipBestLoopId == myId do
			EquipBestPets()
			local waited = 0
			while not IsUnloaded and Settings.AutoEquipBest and EquipBestLoopId == myId and waited < 5 do
				task.wait(0.25)
				waited += 0.25
			end
		end
	end)
end

local function StartMergeAllLoop()
	if IsUnloaded then return end
	MergeAllLoopId += 1
	local myId = MergeAllLoopId

	task.spawn(function()
		while not IsUnloaded and Settings.AutoMergeAll and MergeAllLoopId == myId do
			MergeAllPets()
			local waited = 0
			while not IsUnloaded and Settings.AutoMergeAll and MergeAllLoopId == myId and waited < 5 do
				task.wait(0.25)
				waited += 0.25
			end
		end
	end)
end

local function StartAutoEggLoop()
	if IsUnloaded then return end
	EggLoopId += 1
	local myId = EggLoopId

	task.spawn(function()
		while not IsUnloaded and Settings.AutoEgg and EggLoopId == myId do
			local eggKey = EggKeyMap[Settings.SelectedEgg] or "Farm"
			local ok, msg = HatchOneEgg(eggKey)

			if not IsUnloaded then
				if ok then
					UpdateEggStatus(msg)
					if Settings.EggNotify then
						Luna:Notification({
							Title = "Hatched!",
							Icon = "pets",
							ImageSource = "Material",
							Content = msg
						})
					end
				elseif type(msg) == "string" then
					local lower = string.lower(msg)
					if string.find(lower, "slow") then
						task.wait(1.0)
					elseif string.find(lower, "full") then
						Luna:Notification({
							Title = "Auto Hatch Paused",
							Icon = "warning",
							ImageSource = "Material",
							Content = msg
						})
						task.wait(2.0)
					end
				end
			end

			local waited = 0
			while not IsUnloaded and Settings.AutoEgg and EggLoopId == myId and waited < Settings.EggInterval do
				task.wait(0.1)
				waited += 0.1
			end
		end
	end)
end

local function ToggleAutoEggPerKeybind()
	if IsUnloaded then return end
	local newState = not Settings.AutoEgg

	if AutoEggToggle and type(AutoEggToggle.Set) == "function" then
		local ok = pcall(function()
			AutoEggToggle:Set({ CurrentValue = newState })
		end)
		if not ok then
			pcall(function()
				AutoEggToggle:Set(newState)
			end)
		end
	end

	if Settings.AutoEgg ~= newState then
		Settings.AutoEgg = newState
		if newState then
			StartAutoEggLoop()
		else
			EggLoopId += 1
		end
	end

	Luna:Notification({
		Title = "Auto Hatch",
		Icon = "pets",
		ImageSource = "Material",
		Content = Settings.AutoEgg and "Auto Hatch: ON" or "Auto Hatch: OFF"
	})
end

--// ==========================================
--// 11. RAIN TRACKER & ANTI-AFK
--// ==========================================
local VirtualUser = nil
pcall(function()
	VirtualUser = game:GetService("VirtualUser")
end)

local AntiAfkConn = nil
local AntiAfkLoopId = 0

local function TriggerAntiAfk()
	if IsUnloaded or not Settings.AntiAFK then return end
	local ok = false
	if VirtualUser then
		ok = pcall(function()
			VirtualUser:CaptureController()
			VirtualUser:ClickButton2(Vector2.new())
		end)
	end
	if not ok then
		pcall(function()
			local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
			if hum and not hum.Sit then
				hum:ChangeState(Enum.HumanoidStateType.Jumping)
			end
		end)
	end
end

local function StopAntiAfk()
	AntiAfkLoopId += 1
	if AntiAfkConn then
		pcall(function()
			AntiAfkConn:Disconnect()
		end)
		AntiAfkConn = nil
	end
end

local function StartAntiAfk()
	StopAntiAfk()
	if IsUnloaded or not Settings.AntiAFK then return end

	pcall(function()
		AntiAfkConn = LocalPlayer.Idled:Connect(function()
			TriggerAntiAfk()
		end)
	end)

	local myId = AntiAfkLoopId
	task.spawn(function()
		while not IsUnloaded and Settings.AntiAFK and AntiAfkLoopId == myId do
			local waited = 0
			while not IsUnloaded and Settings.AntiAFK and AntiAfkLoopId == myId and waited < 720 do
				task.wait(2)
				waited += 2
			end
			if not IsUnloaded and Settings.AntiAFK and AntiAfkLoopId == myId then
				TriggerAntiAfk()
			end
		end
	end)
end

local function GetRainStatus()
	local worldTime = ReplicatedStorage:FindFirstChild("WorldTime")
	if not (okWorldDayNight and WorldDayNight and worldTime) then
		return "Weather data unavailable", false, nil, nil
	end

	local ok, phase, daySec, nightSec = pcall(WorldDayNight.GetPhase, worldTime, workspace:GetServerTimeNow())
	if not ok or type(phase) ~= "number" then
		return "Syncing server clock...", false, nil, nil
	end

	daySec = daySec or 334
	nightSec = nightSec or 30
	local timeScale = tonumber(worldTime:GetAttribute("TimeScale")) or 1
	if timeScale <= 0 then timeScale = 1 end

	local cycleLen = daySec + nightSec
	local posInCycle = phase % cycleLen

	if posInCycle >= daySec then
		local leftSec = math.max(0, math.ceil((cycleLen - posInCycle) / timeScale))
		local isStorm = worldTime:GetAttribute("Thunderstorm") == true
		local okW, wType = pcall(WorldDayNight.WeatherAt, phase, daySec, nightSec)
		local isSnow = okW and wType == "snow"
		local eventName = isStorm and "STORM! (10x Growth)" or (isSnow and "SNOWSTORM! (5x Growth)" or "RAIN! (5x Growth)")
		return string.format("ACTIVE: %s  |  Ends in %d:%02d", eventName, leftSec // 60, leftSec % 60), true, eventName, 0
	else
		local untilSec = math.max(0, math.ceil((daySec - posInCycle) / timeScale))
		return string.format("Next Rain in %d:%02d  |  Duration: %ds", untilSec // 60, untilSec % 60, math.ceil(nightSec / timeScale)), false, nil, untilSec
	end
end

local function StartRainTrackerLoop()
	task.spawn(function()
		local wasRaining = false
		local alerted30s = false

		while not IsUnloaded do
			local text, isActive, eventName, untilSec = GetRainStatus()

			if RainParagraph then
				pcall(function()
					RainParagraph:Set({
						Title = isActive and "Weather Event (ACTIVE)" or "Weather Event",
						Text = text
					})
				end)
			end

			if isActive then
				alerted30s = false
				if not wasRaining and Settings.RainNotify then
					Luna:Notification({
						Title = "Weather Event Started!",
						Icon = "water_drop",
						ImageSource = "Material",
						Content = eventName or "RAIN! (5x Growth)"
					})
				end
			else
				if type(untilSec) == "number" then
					if untilSec > 35 then
						alerted30s = false
					elseif untilSec <= 30 and untilSec > 0 and not alerted30s then
						alerted30s = true
						if Settings.RainNotify then
							Luna:Notification({
								Title = "Rain Alert",
								Icon = "water_drop",
								ImageSource = "Material",
								Content = "Rain Event starting in " .. untilSec .. "s!"
							})
						end
					end
				end
			end

			wasRaining = isActive
			task.wait(1)
		end
	end)
end

--// ==========================================
--// 12. CLEAN THEME, TYPOGRAPHY, UNBIND, BADGES, LOGO & HOME LAYOUT
--// ==========================================
local HookedHomeObjs = setmetatable({}, { __mode = "k" })
local HookedBindLabels = setmetatable({}, { __mode = "k" })
local HookedDiscordBtns = setmetatable({}, { __mode = "k" })
local BindBoxOriginals = setmetatable({}, { __mode = "k" })
local StyledColorObjs = setmetatable({}, { __mode = "k" })
local StyledGradients = setmetatable({}, { __mode = "k" })
local IsRepositioningFriends = false
local SavedFriendsTargetY = nil
local LogoCheckStarted = false
local LogoAppliedToButton = false
local LogoErrorShown = false

local okFontMed, MontserratMedium = pcall(function()
	return Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Medium)
end)
local okFontSemi, MontserratSemi = pcall(function()
	return Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)
end)
local okFontBold, MontserratBold = pcall(function()
	return Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold)
end)

local SectionTitles = {
	["Weather"] = true,
	["Auto Farm"] = true,
	["Auto Sprinklers"] = true,
	["Auto Sell"] = true,
	["Rebirth"] = true,
	["Auto Buy Shop"] = true,
	["Pets"] = true,
	["Playtime Rewards"] = true,
	["Egg Opener"] = true,
	["Keybinds"] = true,
	["Configurations"] = true,
	["Script"] = true
}

local ButtonBadgeConfig = {
	["Unload Script"] = { text = "Exit", isDanger = true },
	["Sell All Now"] = { text = "Run", isDanger = false },
	["Equip Best Now"] = { text = "Run", isDanger = false },
	["Merge All Now"] = { text = "Run", isDanger = false },
	["Save / Overwrite Config"] = { text = "Save", isDanger = false },
	["Load Config"] = { text = "Load", isDanger = false },
	["Set as Autoload"] = { text = "Auto", isDanger = false },
	["Clear Autoload"] = { text = "Off", isDanger = false },
	["Delete Config"] = { text = "Del", isDanger = true }
}

local ThemeColors = {
	BgDeep = Color3.fromRGB(13, 16, 22),
	BgMid = Color3.fromRGB(19, 24, 33),
	BgCard = Color3.fromRGB(26, 32, 43),
	Stroke = Color3.fromRGB(50, 62, 78),
	Accent = Color3.fromRGB(88, 222, 158),
	TextMain = Color3.fromRGB(238, 244, 248)
}

local function SafeGetChildren(inst)
	local ok, res = pcall(inst.GetChildren, inst)
	return (ok and type(res) == "table") and res or {}
end

local function SafeGetDescendants(inst)
	local ok, res = pcall(inst.GetDescendants, inst)
	if ok and type(res) == "table" then
		return res
	end
	local out = {}
	local function walk(node, depth)
		if depth > 12 then return end
		for _, child in ipairs(SafeGetChildren(node)) do
			table.insert(out, child)
			walk(child, depth + 1)
		end
	end
	walk(inst, 0)
	return out
end

local function ResolveRootFromLeaf(leaf)
	local cur = leaf
	local lastValid = leaf
	while cur do
		local parent = nil
		pcall(function() parent = cur.Parent end)
		if not parent then break end

		local okType, isSG = pcall(function() return cur:IsA("ScreenGui") end)
		local okName, nm = pcall(function() return cur.Name end)
		if okType and isSG and okName and nm ~= "RobloxGui" then
			return cur
		end

		local okPName, pnm = pcall(function() return parent.Name end)
		if parent == CoreGui or parent == game or (okPName and pnm == "RobloxGui") or (okPName and pnm == "PlayerGui") then
			return cur
		end

		local okGuiObj, isGuiObj = pcall(function() return cur:IsA("GuiObject") end)
		if okGuiObj and isGuiObj then
			lastValid = cur
		end
		cur = parent
	end
	return lastValid
end

local function FindRootGuiInTables(tablesToCheck)
	local visited = {}
	local function scanTbl(tbl, depth)
		if type(tbl) ~= "table" or visited[tbl] or depth > 4 then return nil end
		visited[tbl] = true
		for _, v in pairs(tbl) do
			if typeof(v) == "Instance" then
				local okRoot, root = pcall(ResolveRootFromLeaf, v)
				if okRoot and root then
					return root
				end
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

local function ScanContainerRecursive(inst, seen, depth)
	if not inst or seen[inst] or depth > 6 then return nil end
	seen[inst] = true

	local okLbl, isLbl = pcall(function()
		return inst:IsA("TextLabel") or inst:IsA("TextButton")
	end)
	if okLbl and isLbl then
		local okTxt, txt = pcall(function() return inst.Text end)
		if okTxt and type(txt) == "string" then
			if txt == SCRIPT_NAME
				or txt == "Status: Ready"
				or string.find(txt, SCRIPT_NAME, 1, true)
				or string.find(string.lower(txt), "seem to support", 1, true) then
				return ResolveRootFromLeaf(inst)
			end
		end
	end

	for _, child in ipairs(SafeGetChildren(inst)) do
		local found = ScanContainerRecursive(child, seen, depth + 1)
		if found then return found end
	end
	return nil
end

local function FindLunaGui(refTables)
	if refTables then
		local fromTbl = FindRootGuiInTables(refTables)
		if fromTbl then return fromTbl end
	end

	local seen = {}
	if type(gethui) == "function" then
		local ok, hui = pcall(gethui)
		if ok and hui then
			local found = ScanContainerRecursive(hui, seen, 0)
			if found then return found end
		end
	end

	if type(gethiddenui) == "function" then
		local ok, hui = pcall(gethiddenui)
		if ok and hui then
			local found = ScanContainerRecursive(hui, seen, 0)
			if found then return found end
		end
	end

	local foundCore = ScanContainerRecursive(CoreGui, seen, 0)
	if foundCore then return foundCore end

	local pgui = LocalPlayer:FindFirstChild("PlayerGui")
	if pgui then
		local foundPG = ScanContainerRecursive(pgui, seen, 0)
		if foundPG then return foundPG end
	end

	return nil
end

local function NotifyLogoIssue(msg)
	if LogoErrorShown or IsUnloaded then return end
	LogoErrorShown = true
	warn("[6ix Logo]", msg)
	Luna:Notification({
		Title = "Logo Hinweis",
		Icon = "warning",
		ImageSource = "Material",
		Content = msg
	})
end

local function ResolveLogoCandidates()
	if SCRIPT_LOGO_ID == nil then return {}, false, nil end
	local raw = tostring(SCRIPT_LOGO_ID):gsub("^%s+", ""):gsub("%s+$", "")
	if raw == "" then return {}, false, nil end

	-- 1. Direkte Bild-URL (nicht roblox.com)
	if string.match(raw, "^https?://") and not string.find(string.lower(raw), "roblox%.com") then
		if type(getcustomasset) ~= "function" then
			return {}, false, "Executor unterstützt getcustomasset nicht"
		end
		if type(writefile) ~= "function" then
			return {}, false, "Executor unterstützt writefile nicht"
		end

		local okData, data = pcall(game.HttpGet, game, raw)
		if not okData or type(data) ~= "string" or #data < 50 then
			return {}, false, "GitHub-Download fehlgeschlagen (" .. tostring(data) .. ")"
		end

		local fileName = "6ix_logo.png"
		local okWrite, writeErr = pcall(writefile, fileName, data)
		if not okWrite then
			return {}, false, "Schreibzugriff blockiert (System32?): " .. tostring(writeErr)
		end

		local okAsset, asset = pcall(getcustomasset, fileName)
		if not okAsset or type(asset) ~= "string" or asset == "" then
			return {}, false, "getcustomasset fehlgeschlagen (" .. tostring(asset) .. ")"
		end

		return { asset }, false, nil
	end

	-- 2. Lokale Datei im Executor-workspace (z.B. "6ix_logo.png")
	if string.match(string.lower(raw), "%.png$")
		or string.match(string.lower(raw), "%.jpg$")
		or string.match(string.lower(raw), "%.jpeg$")
		or string.match(string.lower(raw), "%.webp$") then
		if type(getcustomasset) ~= "function" then
			return {}, false, "Executor unterstützt getcustomasset nicht"
		end
		local exists = (type(isfile) ~= "function") or (pcall(isfile, raw) and isfile(raw))
		if not exists then
			return {}, false, "Datei '" .. raw .. "' nicht im workspace-Ordner gefunden"
		end
		local okAsset, asset = pcall(getcustomasset, raw)
		if not okAsset or type(asset) ~= "string" or asset == "" then
			return {}, false, "getcustomasset fehlgeschlagen (" .. tostring(asset) .. ")"
		end
		return { asset }, false, nil
	end

	-- 3. Roblox Asset-ID
	local digits = raw:gsub("rbxassetid://", ""):match("%d+")
	if digits then
		return {
			"rbxassetid://" .. digits,
			"http://www.roblox.com/asset/?id=" .. digits,
			"rbxthumb://type=Asset&id=" .. digits .. "&w=150&h=150"
		}, true, nil
	end

	return {}, false, "Ungültiges Logo-Format"
end

local function FindTopBarTitleLabel(targetGui)
	local subs = {}
	local titles = {}

	for _, d in ipairs(SafeGetDescendants(targetGui)) do
		if d:IsA("TextLabel") and d.Visible and d.TextTransparency < 0.8 and d.AbsoluteSize.Y > 0 then
			if d.Text == "v3.5" then
				table.insert(subs, d)
			elseif d.Text == SCRIPT_NAME then
				table.insert(titles, d)
			end
		end
	end

	for _, sub in ipairs(subs) do
		local subY = sub.AbsolutePosition.Y + sub.AbsoluteSize.Y * 0.5
		for _, ttl in ipairs(titles) do
			local ttlY = ttl.AbsolutePosition.Y + ttl.AbsoluteSize.Y * 0.5
			if math.abs(ttlY - subY) <= 14 then
				return ttl
			end
		end
	end

	table.sort(titles, function(a, b)
		return a.AbsolutePosition.Y < b.AbsolutePosition.Y
	end)
	return titles[1]
end

local function ApplyLogoToMenuButton(targetGui)
	if IsUnloaded or not targetGui or LogoAppliedToButton or LogoCheckStarted then return end
	if SCRIPT_LOGO_ID == nil or tostring(SCRIPT_LOGO_ID):gsub("%s+", "") == "" then return end

	local directLogo = targetGui:FindFirstChild("Logo", true)
	local titleLabel = FindTopBarTitleLabel(targetGui)
	if not (directLogo and directLogo:IsA("ImageButton")) and not titleLabel then return end

	LogoCheckStarted = true

	task.spawn(function()
		local candidates, isRobloxId, errReason = ResolveLogoCandidates()
		if IsUnloaded or not targetGui.Parent then
			LogoCheckStarted = false
			return
		end

		if errReason then
			NotifyLogoIssue(errReason)
			return
		end
		if #candidates == 0 then
			LogoCheckStarted = false
			return
		end

		local targetBtn = nil

		if directLogo and (directLogo:IsA("ImageButton") or directLogo:IsA("ImageLabel")) and directLogo.AbsoluteSize.X >= 12 and directLogo.AbsoluteSize.X <= 64 then
			targetBtn = directLogo
		elseif titleLabel then
			local mainFrame = titleLabel
			local cur = titleLabel
			while cur.Parent and cur.Parent:IsA("GuiObject") do
				cur = cur.Parent
				if cur.AbsoluteSize.X >= 350 and cur.AbsoluteSize.X <= 1050 and cur.AbsoluteSize.Y >= 200 and cur.AbsoluteSize.Y <= 900 then
					mainFrame = cur
				end
			end

			local winLeft = (mainFrame ~= titleLabel) and mainFrame.AbsolutePosition.X or (titleLabel.AbsolutePosition.X - 80)
			local tCenterY = titleLabel.AbsolutePosition.Y + titleLabel.AbsoluteSize.Y * 0.5
			local bestBtn, bestBtnArea = nil, math.huge

			for _, d in ipairs(SafeGetDescendants(mainFrame)) do
				if d:IsA("GuiObject") and d.Visible and d ~= titleLabel and d.Name ~= "SixLogoIcon" and d.Name ~= "SixLogoZoom" then
					local skipTitle = (d:IsA("TextLabel") or d:IsA("TextButton")) and (d.Text == SCRIPT_NAME or d.Text == "v3.5")
					if not skipTitle then
						local sz = d.AbsoluteSize
						local pos = d.AbsolutePosition
						local cx = pos.X + sz.X * 0.5
						local cy = pos.Y + sz.Y * 0.5
						if cx >= winLeft and cx <= (winLeft + 80) and math.abs(cy - tCenterY) <= 24 then
							if sz.X >= 10 and sz.X <= 64 and sz.Y >= 10 and sz.Y <= 64 then
								local area = sz.X * sz.Y
								if (d:IsA("GuiButton") or d:IsA("ImageLabel")) and area < bestBtnArea then
									bestBtnArea = area
									bestBtn = d
								end
							end
						end
					end
				end
			end
			targetBtn = bestBtn
		end

		if not targetBtn then
			NotifyLogoIssue("Menü-Icon oben links wurde nicht gefunden")
			return
		end

		LogoAppliedToButton = true

		local targetPx = math.clamp(tonumber(LOGO_SIZE) or 46, 24, 60)
		local zoomScale = math.clamp(tonumber(LOGO_ZOOM) or 1.35, 1.0, 2.2)

		local orig = {
			image = (targetBtn:IsA("ImageButton") or targetBtn:IsA("ImageLabel")) and targetBtn.Image or "",
			color = (targetBtn:IsA("ImageButton") or targetBtn:IsA("ImageLabel")) and targetBtn.ImageColor3 or Color3.new(1, 1, 1),
			trans = (targetBtn:IsA("ImageButton") or targetBtn:IsA("ImageLabel")) and targetBtn.ImageTransparency or 0,
			size = targetBtn.Size,
			pos = targetBtn.Position,
			clips = targetBtn.ClipsDescendants,
			text = targetBtn:IsA("TextButton") and targetBtn.Text or nil
		}

		local dw = targetPx - targetBtn.AbsoluteSize.X
		local dh = targetPx - targetBtn.AbsoluteSize.Y
		local ap = targetBtn.AnchorPoint
		local newSize = UDim2.new(0, targetPx, 0, targetPx)
		local newPos = UDim2.new(
			orig.pos.X.Scale, orig.pos.X.Offset - math.round(dw * (0.5 - ap.X)),
			orig.pos.Y.Scale, orig.pos.Y.Offset - math.round(dh * (0.5 - ap.Y))
		)

		local zoomImg = targetBtn:FindFirstChild("SixLogoZoom")
		if not zoomImg then
			zoomImg = Instance.new("ImageLabel")
			zoomImg.Name = "SixLogoZoom"
			zoomImg.BackgroundTransparency = 1
			zoomImg.AnchorPoint = Vector2.new(0.5, 0.5)
			zoomImg.Position = UDim2.fromScale(0.5, 0.5)
			zoomImg.Size = UDim2.fromScale(zoomScale, zoomScale)
			zoomImg.Active = false
			zoomImg.Selectable = false
			zoomImg.ZIndex = targetBtn.ZIndex + 2
			zoomImg.Parent = targetBtn
		end

		local activeAsset = candidates[1]
		local reverted = false
		local updating = false

		local function apply()
			if updating or reverted or IsUnloaded or not targetBtn.Parent or not zoomImg.Parent then return end
			updating = true
			pcall(function()
				targetBtn.Size = newSize
				targetBtn.Position = newPos
				targetBtn.ClipsDescendants = true
				if targetBtn:IsA("ImageButton") or targetBtn:IsA("ImageLabel") then
					targetBtn.Image = ""
					targetBtn.ImageTransparency = 1
				elseif targetBtn:IsA("TextButton") then
					targetBtn.Text = ""
				end

				zoomImg.Image = activeAsset
				zoomImg.ImageColor3 = Color3.new(1, 1, 1)
				zoomImg.ImageTransparency = 0
				zoomImg.ImageRectOffset = Vector2.zero
				zoomImg.ImageRectSize = Vector2.zero
				zoomImg.ScaleType = Enum.ScaleType.Fit
				zoomImg.Size = UDim2.fromScale(zoomScale, zoomScale)
			end)
			updating = false
		end

		apply()

		if not HookedHomeObjs[targetBtn] then
			HookedHomeObjs[targetBtn] = true
			if targetBtn:IsA("ImageButton") or targetBtn:IsA("ImageLabel") then
				targetBtn:GetPropertyChangedSignal("Image"):Connect(apply)
			end
			targetBtn:GetPropertyChangedSignal("Size"):Connect(apply)
		end

		if not HookedHomeObjs[zoomImg] then
			HookedHomeObjs[zoomImg] = true
			zoomImg:GetPropertyChangedSignal("Image"):Connect(apply)
			zoomImg:GetPropertyChangedSignal("ImageColor3"):Connect(apply)
			zoomImg:GetPropertyChangedSignal("ImageRectOffset"):Connect(apply)
			zoomImg:GetPropertyChangedSignal("ImageRectSize"):Connect(apply)
		end

		if not isRobloxId then
			pcall(function()
				ContentProvider:PreloadAsync({ zoomImg })
			end)
			return
		end

		for _, asset in ipairs(candidates) do
			if IsUnloaded or not targetBtn.Parent or not zoomImg.Parent then return end
			activeAsset = asset
			apply()
			pcall(function()
				ContentProvider:PreloadAsync({ zoomImg })
			end)
			for _ = 1, 15 do
				if zoomImg.IsLoaded or IsUnloaded then break end
				task.wait(0.1)
			end
			if zoomImg.IsLoaded then
				return
			end
		end

		if IsUnloaded or not targetBtn.Parent then return end
		reverted = true
		pcall(zoomImg.Destroy, zoomImg)
		pcall(function()
			targetBtn.Size = orig.size
			targetBtn.Position = orig.pos
			targetBtn.ClipsDescendants = orig.clips
			if targetBtn:IsA("ImageButton") or targetBtn:IsA("ImageLabel") then
				targetBtn.Image = orig.image
				targetBtn.ImageColor3 = orig.color
				targetBtn.ImageTransparency = orig.trans
			elseif orig.text ~= nil then
				targetBtn.Text = orig.text
			end
		end)

		NotifyLogoIssue("Roblox-ID konnte im Spiel nicht geladen werden (siehe F9)")
	end)
end

local function ContainerHasAnyKeyword(container, excludeObj, keywords)
	for _, desc in ipairs(SafeGetDescendants(container)) do
		if desc:IsA("TextLabel") and (not excludeObj or (desc ~= excludeObj and not desc:IsDescendantOf(excludeObj))) then
			local txt = string.lower(desc.Text or "")
			for _, kw in ipairs(keywords) do
				if string.find(txt, kw, 1, true) then
					return true
				end
			end
		end
	end
	return false
end

local function ResolveDashboardCard(leafLabel, stopKeywords)
	local cur = leafLabel.Parent
	while cur and cur.Parent and cur.Parent:IsA("GuiObject") do
		local parent = cur.Parent
		local pname = string.lower(parent.Name)
		if pname == "dashboard" or ContainerHasAnyKeyword(parent, cur, stopKeywords) then
			return cur
		end
		cur = parent
	end
	return nil
end

local function PositionFriendsCentered(friendsFrame, targetYScale)
	if not (friendsFrame and friendsFrame:IsA("GuiObject")) then return end
	if friendsFrame:IsA("TextLabel") or friendsFrame:IsA("TextButton") then return end

	local parent = friendsFrame.Parent
	local listLayout = parent and parent:FindFirstChildWhichIsA("UIListLayout")
	if listLayout and not ContainerHasAnyKeyword(parent, friendsFrame, { "hello,", "information on the session", "tap to join the discord" }) then
		listLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		return
	end

	local yScale = targetYScale or SavedFriendsTargetY or 0.58
	IsRepositioningFriends = true
	local xScale = friendsFrame.Position.X.Scale >= 0.4 and friendsFrame.Position.X.Scale or 0.53
	local xOffset = friendsFrame.Position.X.Scale >= 0.4 and friendsFrame.Position.X.Offset or 0
	friendsFrame.AnchorPoint = Vector2.new(friendsFrame.AnchorPoint.X, 0.5)
	friendsFrame.Position = UDim2.new(xScale, xOffset, yScale, 0)
	IsRepositioningFriends = false
end

local function StyleDashboardCardGradient(card, topColor, bottomColor)
	if not card then return end
	for _, desc in ipairs(SafeGetDescendants(card)) do
		if desc:IsA("UIGradient") and not StyledGradients[desc] then
			StyledGradients[desc] = true
			pcall(function()
				desc.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, topColor),
					ColorSequenceKeypoint.new(1, bottomColor)
				})
				desc.Rotation = 135
			end)
		end
	end
	local stroke = card:FindFirstChildWhichIsA("UIStroke")
	if stroke then
		pcall(function()
			stroke.Color = ThemeColors.Stroke
			stroke.Transparency = 0.4
		end)
	end
end

local function HookDiscordCardClick(discordCard)
	if not discordCard then return end
	local targets = {}
	if discordCard:IsA("GuiButton") then
		table.insert(targets, discordCard)
	end
	for _, desc in ipairs(SafeGetDescendants(discordCard)) do
		if desc:IsA("GuiButton") then
			table.insert(targets, desc)
		end
	end

	for _, btn in ipairs(targets) do
		if not HookedDiscordBtns[btn] then
			HookedDiscordBtns[btn] = true
			btn.MouseButton1Click:Connect(function()
				if IsUnloaded then return end
				if CleanDiscordCode ~= "" and CleanDiscordCode ~= "1234" then
					PromptDiscordInvite(CleanDiscordCode)
					Luna:Notification({
						Title = "Discord",
						Icon = "open_in_new",
						ImageSource = "Material",
						Content = "Discord-Einladung geöffnet & Link kopiert!"
					})
				end
			end)
		end
	end
end

local function CleanHomeLayout(targetGui)
	if IsUnloaded or not targetGui then return end

	local executorCard = nil
	local friendsCard = nil
	local serverCard = nil
	local discordCard = nil
	local dashboardFrame = nil

	for _, d in ipairs(SafeGetDescendants(targetGui)) do
		if d:IsA("GuiObject") and string.lower(d.Name) == "dashboard" then
			dashboardFrame = d
			break
		end
	end

	local searchScope = dashboardFrame or targetGui

	if dashboardFrame then
		for _, d in ipairs(SafeGetDescendants(dashboardFrame)) do
			if d:IsA("GuiObject") and not (d:IsA("TextLabel") or d:IsA("TextButton")) then
				if d.Name == "Client" then
					executorCard = d
				elseif d.Name == "Friends" then
					friendsCard = d
				elseif d.Name == "Server" then
					serverCard = d
				elseif d.Name == "Discord" then
					discordCard = d
				end
			end
		end
	end

	for _, d in ipairs(SafeGetDescendants(searchScope)) do
		if d:IsA("TextLabel") then
			local txt = string.lower(d.Text or "")
			if not executorCard and string.find(txt, "seem to support", 1, true) then
				executorCard = ResolveDashboardCard(d, { "find out what your friends", "tap to join the discord", "information on the session", "hello," })
			elseif not friendsCard and string.find(txt, "what your friends are currently", 1, true) then
				friendsCard = ResolveDashboardCard(d, { "seem to support", "tap to join the discord", "information on the session", "hello," })
			elseif not serverCard and string.find(txt, "information on the session", 1, true) then
				serverCard = ResolveDashboardCard(d, { "seem to support", "tap to join the discord", "what your friends", "hello," })
			elseif not discordCard and string.find(txt, "tap to join the discord", 1, true) then
				discordCard = ResolveDashboardCard(d, { "seem to support", "information on the session", "what your friends", "hello," })
			elseif string.find(txt, "hello,", 1, true) then
				local helloRow = d.Parent
				while helloRow and helloRow.Parent and helloRow.Parent:IsA("GuiObject") and string.lower(helloRow.Parent.Name) ~= "dashboard" do
					helloRow = helloRow.Parent
				end
				if helloRow and helloRow.Parent then
					for _, sib in ipairs(SafeGetChildren(helloRow.Parent)) do
						if sib:IsA("ImageLabel") and not sib:FindFirstChildWhichIsA("UIStroke") then
							local c = sib:FindFirstChildWhichIsA("UICorner") or Instance.new("UICorner", sib)
							c.CornerRadius = UDim.new(0, 10)
							local st = Instance.new("UIStroke")
							st.Color = ThemeColors.Accent
							st.Thickness = 1.5
							st.Transparency = 0.25
							st.Parent = sib
						end
					end
				end
			end
		end
	end

	StyleDashboardCardGradient(serverCard, Color3.fromRGB(16, 46, 36), Color3.fromRGB(15, 19, 26))
	StyleDashboardCardGradient(friendsCard, Color3.fromRGB(18, 38, 46), Color3.fromRGB(15, 19, 26))
	StyleDashboardCardGradient(discordCard, Color3.fromRGB(28, 36, 66), Color3.fromRGB(15, 19, 26))
	HookDiscordCardClick(discordCard)

	if not SavedFriendsTargetY and executorCard and friendsCard and friendsCard.Parent then
		local pAbsSize = friendsCard.Parent.AbsoluteSize
		local pAbsPos = friendsCard.Parent.AbsolutePosition
		if executorCard.Visible and pAbsSize.Y > 50 and executorCard.AbsoluteSize.Y > 10 and friendsCard.AbsoluteSize.Y > 10 then
			local topEdge = executorCard.AbsolutePosition.Y
			local bottomEdge = friendsCard.AbsolutePosition.Y + friendsCard.AbsoluteSize.Y
			local midPixelY = (topEdge + bottomEdge) * 0.5
			SavedFriendsTargetY = math.clamp((midPixelY - pAbsPos.Y) / pAbsSize.Y, 0.35, 0.72)
		end
	end

	if executorCard and executorCard:IsA("GuiObject") and not executorCard:IsA("TextLabel") then
		executorCard.Visible = false
		if not HookedHomeObjs[executorCard] then
			HookedHomeObjs[executorCard] = true
			executorCard:GetPropertyChangedSignal("Visible"):Connect(function()
				if not IsUnloaded and executorCard.Visible then
					executorCard.Visible = false
				end
			end)
		end
	end

	if friendsCard and friendsCard:IsA("GuiObject") and not friendsCard:IsA("TextLabel") then
		PositionFriendsCentered(friendsCard, SavedFriendsTargetY)
		if not HookedHomeObjs[friendsCard] then
			HookedHomeObjs[friendsCard] = true
			friendsCard:GetPropertyChangedSignal("Position"):Connect(function()
				if not IsUnloaded and not IsRepositioningFriends then
					local targetY = SavedFriendsTargetY or 0.58
					if math.abs(friendsCard.Position.Y.Scale - targetY) > 0.02 then
						task.defer(PositionFriendsCentered, friendsCard, targetY)
					end
				end
			end)
		end
	end
end

local function ReplaceButtonFingerprintBadge(titleLabel)
	local cfg = ButtonBadgeConfig[titleLabel.Text]
	if not cfg then return end

	local row = titleLabel.Parent
	local foundListParent = false
	while row and row.Parent and row.Parent:IsA("GuiObject") do
		if row.Parent:FindFirstChildWhichIsA("UIListLayout") then
			foundListParent = true
			break
		end
		row = row.Parent
	end
	if not foundListParent or not (row and row:IsA("GuiObject")) then return end
	if row:IsA("ScrollingFrame") or row.AbsoluteSize.Y <= 0 or row.AbsoluteSize.Y > 85 then return end

	for _, desc in ipairs(SafeGetDescendants(row)) do
		if desc:IsA("ImageLabel") then
			local w = desc.AbsoluteSize.X > 0 and desc.AbsoluteSize.X or desc.Size.X.Offset
			local h = desc.AbsoluteSize.Y > 0 and desc.AbsoluteSize.Y or desc.Size.Y.Offset
			if w <= 40 and h <= 40 then
				desc.Visible = false
				desc.ImageTransparency = 1
				if not HookedHomeObjs[desc] then
					HookedHomeObjs[desc] = true
					desc:GetPropertyChangedSignal("Visible"):Connect(function()
						if not IsUnloaded and desc.Visible then
							desc.Visible = false
						end
					end)
				end
			end
		end
	end

	if row:FindFirstChild("ActionBadge") then return end

	local badge = Instance.new("TextLabel")
	badge.Name = "ActionBadge"
	badge.Active = false
	badge.Selectable = false
	badge.AnchorPoint = Vector2.new(1, 0.5)
	badge.Position = UDim2.new(1, -10, 0.5, 0)
	badge.Size = UDim2.new(0, 44, 0, 22)
	badge.Text = cfg.text
	badge.TextSize = 11
	badge.BorderSizePixel = 0
	badge.ZIndex = titleLabel.ZIndex + 2

	if okFontSemi and MontserratSemi then
		badge.FontFace = MontserratSemi
	else
		badge.Font = Enum.Font.GothamBold
	end

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = badge

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1
	stroke.Parent = badge

	if cfg.isDanger then
		badge.BackgroundColor3 = Color3.fromRGB(48, 24, 28)
		badge.BackgroundTransparency = 0.1
		badge.TextColor3 = Color3.fromRGB(244, 162, 168)
		stroke.Color = Color3.fromRGB(165, 68, 76)
		stroke.Transparency = 0.35
	else
		badge.BackgroundColor3 = Color3.fromRGB(32, 42, 54)
		badge.BackgroundTransparency = 0.1
		badge.TextColor3 = ThemeColors.TextMain
		stroke.Color = ThemeColors.Accent
		stroke.Transparency = 0.45
	end

	badge.Parent = row
end

local function FindBindBoxForLabel(obj)
	if obj.BackgroundTransparency < 0.9 or obj:FindFirstChildWhichIsA("UIStroke") then
		return obj
	end
	local p = obj.Parent
	if p and p:IsA("GuiObject") then
		if (p.Size.X.Scale == 0 and p.Size.X.Offset > 0 and p.Size.X.Offset < 120)
			or (p.AbsoluteSize.X > 0 and p.AbsoluteSize.X < 120) then
			return p
		end
	end
	return nil
end

local function UpdateBindNoneAppearance(obj)
	if IsUnloaded then return end

	if obj:IsA("TextBox") and string.match(obj.PlaceholderText or "", "^%s*Unknown%s*$") then
		obj.PlaceholderText = "None"
	end

	local txt = obj.Text or ""
	if string.match(txt, "^%s*Unknown%s*$") then
		obj.Text = "None"
		txt = "None"
	end

	local isNone = (txt == "None")
	local saved = BindBoxOriginals[obj]

	if isNone then
		if not saved then
			local box = FindBindBoxForLabel(obj)
			saved = {
				textSize = obj.TextSize,
				textScaled = obj.TextScaled,
				box = box,
				boxSize = box and box.Size or nil,
				boxPos = box and box.Position or nil
			}
			BindBoxOriginals[obj] = saved

			if box then
				box:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
					if not IsUnloaded and obj.Text == "None" then
						task.defer(UpdateBindNoneAppearance, obj)
					end
				end)
			end
		end

		obj.TextScaled = false
		obj.TextSize = math.max(10, math.min(saved.textSize, 11))

		local box = saved.box
		if box and saved.boxSize and saved.boxPos then
			local curW = (saved.boxSize.X.Scale == 0 and saved.boxSize.X.Offset > 0)
				and saved.boxSize.X.Offset
				or box.AbsoluteSize.X
			if curW > 0 and curW < 46 then
				local targetW = 46
				local diff = targetW - curW
				local shiftX = math.round(diff * (1 - box.AnchorPoint.X))
				box.Size = UDim2.new(0, targetW, saved.boxSize.Y.Scale, saved.boxSize.Y.Offset)
				box.Position = UDim2.new(saved.boxPos.X.Scale, saved.boxPos.X.Offset - shiftX, saved.boxPos.Y.Scale, saved.boxPos.Y.Offset)
			end
		end
	elseif saved then
		obj.TextScaled = saved.textScaled
		obj.TextSize = saved.textSize
		if saved.box and saved.boxSize and saved.boxPos then
			saved.box.Size = saved.boxSize
			saved.box.Position = saved.boxPos
		end
	end
end

local function AttachUnbindButtonForLabel(titleLabel)
	local entry = UnboundBindEntries[titleLabel.Text]
	if not entry then return end

	local row = titleLabel.Parent
	local foundListParent = false
	while row and row.Parent and row.Parent:IsA("GuiObject") do
		if row.Parent:FindFirstChildWhichIsA("UIListLayout") then
			foundListParent = true
			break
		end
		row = row.Parent
	end
	if not foundListParent or not (row and row:IsA("GuiObject")) then return end
	if row:IsA("ScrollingFrame") or row.AbsoluteSize.Y <= 0 or row.AbsoluteSize.Y > 85 then return end
	if row:FindFirstChild("UnbindBtn") then return end

	local keyLabel = nil
	for _, desc in ipairs(SafeGetDescendants(row)) do
		if (desc:IsA("TextLabel") or desc:IsA("TextButton") or desc:IsA("TextBox")) and desc ~= titleLabel then
			local t = desc.Text or ""
			if t ~= "" and string.len(t) <= 16 then
				keyLabel = desc
				break
			end
		end
	end
	if not keyLabel then return end

	local keyBox = FindBindBoxForLabel(keyLabel) or keyLabel
	entry.keyLabel = keyLabel

	local btn = Instance.new("TextButton")
	btn.Name = "UnbindBtn"
	btn.AutoButtonColor = true
	btn.AnchorPoint = Vector2.new(1, 0.5)
	btn.Size = UDim2.new(0, 50, 0, 22)
	btn.Text = "Unbind"
	btn.TextSize = 11
	btn.BorderSizePixel = 0
	if okFontSemi and MontserratSemi then
		btn.FontFace = MontserratSemi
	else
		btn.Font = Enum.Font.GothamMedium
	end

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = btn

	local stroke = Instance.new("UIStroke")
	stroke.Color = ThemeColors.Stroke
	stroke.Transparency = 0.45
	stroke.Thickness = 1
	stroke.Parent = btn

	btn.Parent = row
	entry.unbindBtn = btn

	local function refreshVisual()
		if not btn.Parent then return end
		if entry.isBound then
			btn.BackgroundColor3 = Color3.fromRGB(38, 48, 62)
			btn.BackgroundTransparency = 0.05
			btn.TextColor3 = ThemeColors.TextMain
			btn.TextTransparency = 0
			stroke.Color = ThemeColors.Accent
			stroke.Transparency = 0.45
		else
			btn.BackgroundColor3 = Color3.fromRGB(22, 27, 36)
			btn.BackgroundTransparency = 0.4
			btn.TextColor3 = Color3.fromRGB(130, 145, 165)
			btn.TextTransparency = 0.35
			stroke.Color = ThemeColors.Stroke
			stroke.Transparency = 0.65
		end
	end

	local function positionBtn()
		if not (row.Parent and keyBox.Parent and btn.Parent) then return end
		if row.AbsoluteSize.X > 0 and keyBox.AbsoluteSize.X > 0 then
			local rowRight = row.AbsolutePosition.X + row.AbsoluteSize.X
			local boxLeft = keyBox.AbsolutePosition.X
			local rightDist = math.max(58, (rowRight - boxLeft) + 8)
			btn.Position = UDim2.new(1, -rightDist, 0.5, 0)
		else
			btn.Position = UDim2.new(1, -66, 0.5, 0)
		end
	end

	entry.refreshVisual = refreshVisual
	refreshVisual()
	positionBtn()

	keyBox:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if not IsUnloaded then task.defer(positionBtn) end
	end)
	keyBox:GetPropertyChangedSignal("AbsolutePosition"):Connect(function()
		if not IsUnloaded then task.defer(positionBtn) end
	end)
	row:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if not IsUnloaded then task.defer(positionBtn) end
	end)

	btn.MouseButton1Click:Connect(function()
		if IsUnloaded then return end
		entry.doUnbind()
	end)
end

local function ApplyNeutralSurfaceTheme(obj)
	if StyledColorObjs[obj] then return end
	if obj.Name == "UnbindBtn" or obj.Name == "ActionBadge" or obj.Name == "SixLogoIcon" or obj.Name == "SixLogoZoom" then return end

	if obj:IsA("UIStroke") then
		StyledColorObjs[obj] = true
		pcall(function()
			local c = obj.Color
			local r, g, b = c.R * 255, c.G * 255, c.B * 255
			if math.max(r, g, b) - math.min(r, g, b) <= 30 then
				obj.Color = ThemeColors.Stroke
			end
		end)
		return
	end

	if obj:IsA("Frame") or obj:IsA("TextButton") or obj:IsA("ScrollingFrame") or obj:IsA("ImageLabel") then
		StyledColorObjs[obj] = true
		pcall(function()
			if obj.BackgroundTransparency >= 0.92 then return end
			if obj.AbsoluteSize.X > 0 and obj.AbsoluteSize.X <= 26 and obj.AbsoluteSize.Y <= 26 then return end

			local c = obj.BackgroundColor3
			local r, g, b = c.R * 255, c.G * 255, c.B * 255
			local sat = math.max(r, g, b) - math.min(r, g, b)
			local lum = (r + g + b) / 3

			if sat <= 28 and lum <= 95 then
				if lum <= 32 then
					obj.BackgroundColor3 = ThemeColors.BgDeep
				elseif lum <= 52 then
					obj.BackgroundColor3 = ThemeColors.BgMid
				else
					obj.BackgroundColor3 = ThemeColors.BgCard
				end
			end
		end)
	end
end

local function ApplyCleanStyle(refTables)
	task.spawn(function()
		local targetGui = nil
		for _ = 1, 35 do
			if IsUnloaded then return end
			targetGui = FindLunaGui(refTables)
			if targetGui then break end
			task.wait(0.2)
		end

		if not targetGui then return end

		local function styleObj(obj)
			ApplyNeutralSurfaceTheme(obj)

			if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
				if obj.Name ~= "UnbindBtn" and obj.Name ~= "ActionBadge" then
					pcall(function()
						local isBold = obj.Font == Enum.Font.GothamBold
							or obj.Font == Enum.Font.GothamBlack
							or obj.Font == Enum.Font.SourceSansBold
							or obj.Font == Enum.Font.FredokaOne
							or obj.Font == Enum.Font.BuilderSansBold
							or obj.Font == Enum.Font.BuilderSansExtraBold
							or SectionTitles[obj.Text] == true

						if okFontBold and okFontMedium and MontserratBold and MontserratMedium then
							obj.FontFace = isBold and MontserratBold or MontserratMedium
						else
							obj.Font = isBold and Enum.Font.GothamBold or Enum.Font.GothamMedium
						end
					end)

					pcall(function()
						local txt = obj.Text or ""
						if txt == SCRIPT_NAME then
							obj.TextColor3 = ThemeColors.TextMain
						elseif txt == "v3.5" then
							obj.TextColor3 = ThemeColors.Accent
							if okFontSemi and MontserratSemi then
								obj.FontFace = MontserratSemi
							end
						elseif SectionTitles[txt] then
							obj.TextColor3 = ThemeColors.Accent
						end
					end)

					if obj:IsA("TextLabel") then
						if UnboundBindEntries[obj.Text] then
							pcall(AttachUnbindButtonForLabel, obj)
							task.delay(0.15, function()
								if not IsUnloaded and obj.Parent then
									pcall(AttachUnbindButtonForLabel, obj)
								end
							end)
						end
						if ButtonBadgeConfig[obj.Text] then
							pcall(ReplaceButtonFingerprintBadge, obj)
							task.delay(0.15, function()
								if not IsUnloaded and obj.Parent then
									pcall(ReplaceButtonFingerprintBadge, obj)
								end
							end)
						end
					end

					pcall(UpdateBindNoneAppearance, obj)
					if not HookedBindLabels[obj] then
						HookedBindLabels[obj] = true
						obj:GetPropertyChangedSignal("Text"):Connect(function()
							if not IsUnloaded then
								pcall(UpdateBindNoneAppearance, obj)
							end
						end)
					end
				end
			elseif obj:IsA("UICorner") then
				pcall(function()
					if obj.CornerRadius.Offset > 10 then
						obj.CornerRadius = UDim.new(0, 9)
					end
				end)
			end
		end

		for _, d in ipairs(SafeGetDescendants(targetGui)) do
			styleObj(d)
		end

		pcall(CleanHomeLayout, targetGui)
		pcall(ApplyLogoToMenuButton, targetGui)
		for _, delaySec in ipairs({ 0.3, 0.8, 1.5, 2.5, 4.0 }) do
			task.delay(delaySec, function()
				if not IsUnloaded then
					pcall(CleanHomeLayout, targetGui)
					pcall(ApplyLogoToMenuButton, targetGui)
				end
			end)
		end

		local cleanQueued = false
		targetGui.DescendantAdded:Connect(function(d)
			if IsUnloaded then return end
			task.defer(styleObj, d)
			if not cleanQueued and (d:IsA("GuiObject") or d:IsA("TextLabel")) then
				cleanQueued = true
				task.delay(0.15, function()
					cleanQueued = false
					if not IsUnloaded then
						pcall(CleanHomeLayout, targetGui)
						pcall(ApplyLogoToMenuButton, targetGui)
					end
				end)
			end
		end)
	end)
end

--// ==========================================
--// 13. CUSTOM CONFIG SYSTEM (SYSTEM32-SAFE)
--// ==========================================
local CFG_INDEX_FILE = "6ix_cfg_index.json"
local CFG_AUTOLOAD_FILE = "6ix_cfg_autoload.txt"
local TypedConfigName = ""
local SelectedConfigName = ""
local ConfigStatusParagraph = nil
local ConfigDropdown = nil

local function SanitizeConfigName(raw)
	if type(raw) ~= "string" then return "" end
	local clean = raw:gsub("^%s+", ""):gsub("%s+$", "")
	clean = clean:gsub("[^%w_%-%s]", ""):gsub("%s+", "_")
	return clean
end

local function ConfigFilePath(name)
	return "6ix_cfg_" .. SanitizeConfigName(name) .. ".json"
end

local function SafeReadText(path)
	if type(readfile) ~= "function" then return nil end
	if type(isfile) == "function" then
		local okE, exists = pcall(isfile, path)
		if not okE or not exists then return nil end
	end
	local okR, data = pcall(readfile, path)
	return (okR and type(data) == "string") and data or nil
end

local function SafeWriteText(path, content)
	if type(writefile) ~= "function" then
		return false, "Executor unterstützt writefile nicht"
	end
	local ok, err = pcall(writefile, path, content)
	if not ok then
		return false, tostring(err)
	end
	return true, nil
end

local function LoadConfigIndex()
	local raw = SafeReadText(CFG_INDEX_FILE)
	if not raw or raw == "" then return {} end
	local ok, tbl = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or type(tbl) ~= "table" then return {} end
	local out = {}
	local seen = {}
	for _, name in ipairs(tbl) do
		local clean = SanitizeConfigName(name)
		if clean ~= "" and not seen[clean] then
			seen[clean] = true
			table.insert(out, clean)
		end
	end
	return out
end

local function SaveConfigIndex(list)
	local okJson, json = pcall(HttpService.JSONEncode, HttpService, list)
	if not okJson then return false end
	return SafeWriteText(CFG_INDEX_FILE, json)
end

local function GetAutoloadConfigName()
	local raw = SafeReadText(CFG_AUTOLOAD_FILE)
	return SanitizeConfigName(raw or "")
end

local function UpdateConfigUI(pickedName)
	local list = LoadConfigIndex()
	local autoload = GetAutoloadConfigName()

	if ConfigStatusParagraph then
		local savedText = (#list > 0) and table.concat(list, ", ") or "None"
		local autoText = (autoload ~= "") and autoload or "Off"
		pcall(function()
			ConfigStatusParagraph:Set({
				Title = "Config Status",
				Text = "Saved: " .. savedText .. "\nAutoload: " .. autoText
			})
		end)
	end

	if ConfigDropdown then
		local opts = (#list > 0) and list or { "None" }
		local pick = (pickedName and pickedName ~= "") and pickedName or (list[1] or "None")
		if type(ConfigDropdown.Refresh) == "function" then
			pcall(ConfigDropdown.Refresh, ConfigDropdown, opts, pick)
		elseif type(ConfigDropdown.Set) == "function" then
			local ok = pcall(ConfigDropdown.Set, ConfigDropdown, { Options = opts, CurrentOption = { pick } })
			if not ok then
				pcall(ConfigDropdown.Set, ConfigDropdown, pick)
			end
		end
		if pick ~= "None" then
			SelectedConfigName = pick
		end
	end
end

local function SetToggleVisual(ctrl, val)
	if not ctrl or type(ctrl.Set) ~= "function" then return end
	local ok = pcall(function()
		ctrl:Set({ CurrentValue = val })
	end)
	if not ok then
		pcall(function()
			ctrl:Set(val)
		end)
	end
end

local function SetDropdownVisual(ctrl, val)
	if not ctrl or type(ctrl.Set) ~= "function" or val == nil then return end
	local ok = pcall(function()
		ctrl:Set({ CurrentOption = { val } })
	end)
	if not ok then
		pcall(function()
			ctrl:Set({ val })
		end)
	end
end

local function SetInputVisual(ctrl, val)
	if not ctrl or type(ctrl.Set) ~= "function" then return end
	local str = tostring(val or "")
	local ok = pcall(function()
		ctrl:Set({ CurrentValue = str })
	end)
	if not ok then
		pcall(function()
			ctrl:Set(str)
		end)
	end
end

local function CaptureCurrentConfig()
	local binds = {}
	for name, entry in pairs(UnboundBindEntries) do
		binds[name] = entry.isBound and (entry.currentKey or "Unknown") or "Unknown"
	end

	return {
		RainNotify = Settings.RainNotify,
		AutoHarvest = Settings.AutoHarvest,
		AutoPlant = Settings.AutoPlant,
		AutoUpgradeCrops = Settings.AutoUpgradeCrops,
		SelectedSeed = Settings.SelectedSeed,
		AutoPlaceSprinklers = Settings.AutoPlaceSprinklers,
		AutoUpgradeSprinklers = Settings.AutoUpgradeSprinklers,
		AutoClaimPlaytime = Settings.AutoClaimPlaytime,
		AutoRebirth = Settings.AutoRebirth,
		AutoSell = Settings.AutoSell,
		SellKeepAmount = Settings.SellKeepAmount,
		SellIntervalLabel = SelectedSellIntervalLabel,
		AutoBuyHarvest = Settings.AutoBuyHarvest,
		AutoBuyWater = Settings.AutoBuyWater,
		AutoBuySeeds = Settings.AutoBuySeeds,
		BuyOnlyBestPotato = Settings.BuyOnlyBestPotato,
		UnlimitedPotatoBuy = Settings.UnlimitedPotatoBuy,
		ShopLimitLabel = SelectedShopLimitLabel,
		SelectedEgg = Settings.SelectedEgg,
		AutoEgg = Settings.AutoEgg,
		EggNotify = Settings.EggNotify,
		EggIntervalLabel = SelectedEggIntervalLabel,
		AutoEquipBest = Settings.AutoEquipBest,
		AutoMergeAll = Settings.AutoMergeAll,
		AntiAFK = Settings.AntiAFK,
		MenuBind = CurrentMenuBindName,
		Binds = binds
	}
end

local function ApplyLoadedConfig(data)
	if type(data) ~= "table" then return end
	IsApplyingConfig = true

	local function boolVal(v, def)
		if type(v) == "boolean" then return v end
		return def
	end

	Settings.RainNotify = boolVal(data.RainNotify, Settings.RainNotify)
	Settings.AutoHarvest = boolVal(data.AutoHarvest, false)
	Settings.AutoPlant = boolVal(data.AutoPlant, false)
	Settings.AutoUpgradeCrops = boolVal(data.AutoUpgradeCrops, false)
	if type(data.SelectedSeed) == "string" and data.SelectedSeed ~= "" then
		if data.SelectedSeed == "Auto (Any Crop)" then
			Settings.SelectedSeed = "Auto (Best Crop)"
		else
			Settings.SelectedSeed = data.SelectedSeed
		end
	end
	Settings.AutoPlaceSprinklers = boolVal(data.AutoPlaceSprinklers, false)
	Settings.AutoUpgradeSprinklers = boolVal(data.AutoUpgradeSprinklers, false)
	Settings.AutoClaimPlaytime = boolVal(data.AutoClaimPlaytime, false)
	Settings.AutoRebirth = boolVal(data.AutoRebirth, false)
	Settings.AutoSell = boolVal(data.AutoSell, false)
	if type(data.SellKeepAmount) == "number" then
		Settings.SellKeepAmount = math.max(0, math.floor(data.SellKeepAmount))
	end
	if type(data.SellIntervalLabel) == "string" and SellIntervalMap[data.SellIntervalLabel] then
		SelectedSellIntervalLabel = data.SellIntervalLabel
		Settings.SellInterval = SellIntervalMap[data.SellIntervalLabel]
	end
	Settings.AutoBuyHarvest = boolVal(data.AutoBuyHarvest, false)
	Settings.AutoBuyWater = boolVal(data.AutoBuyWater, false)
	Settings.AutoBuySeeds = boolVal(data.AutoBuySeeds, false)
	Settings.BuyOnlyBestPotato = boolVal(data.BuyOnlyBestPotato, true)
	Settings.UnlimitedPotatoBuy = boolVal(data.UnlimitedPotatoBuy, false)
	if type(data.ShopLimitLabel) == "string" and ShopLimitMap[data.ShopLimitLabel] then
		SelectedShopLimitLabel = data.ShopLimitLabel
		Settings.ShopBuyLimit = ShopLimitMap[data.ShopLimitLabel]
	end
	if type(data.SelectedEgg) == "string" and EggKeyMap[data.SelectedEgg] then
		Settings.SelectedEgg = data.SelectedEgg
	end
	Settings.AutoEgg = boolVal(data.AutoEgg, false)
	Settings.EggNotify = boolVal(data.EggNotify, false)
	if type(data.EggIntervalLabel) == "string" and EggIntervalMap[data.EggIntervalLabel] then
		SelectedEggIntervalLabel = data.EggIntervalLabel
		Settings.EggInterval = EggIntervalMap[data.EggIntervalLabel]
	end
	Settings.AutoEquipBest = boolVal(data.AutoEquipBest, false)
	Settings.AutoMergeAll = boolVal(data.AutoMergeAll, false)
	Settings.AntiAFK = boolVal(data.AntiAFK, true)

	SetToggleVisual(UIControls.RainNotify, Settings.RainNotify)
	SetToggleVisual(UIControls.AutoHarvest, Settings.AutoHarvest)
	SetToggleVisual(UIControls.AutoPlant, Settings.AutoPlant)
	SetToggleVisual(UIControls.AutoUpgradeCrops, Settings.AutoUpgradeCrops)
	SetDropdownVisual(UIControls.SeedSelect, Settings.SelectedSeed)
	SetToggleVisual(UIControls.AutoPlaceSprinklers, Settings.AutoPlaceSprinklers)
	SetToggleVisual(UIControls.AutoUpgradeSprinklers, Settings.AutoUpgradeSprinklers)
	SetToggleVisual(UIControls.AutoSell, Settings.AutoSell)
	SetInputVisual(UIControls.SellKeep, Settings.SellKeepAmount)
	SetDropdownVisual(UIControls.SellInterval, SelectedSellIntervalLabel)

	SetToggleVisual(UIControls.AutoRebirth, Settings.AutoRebirth)
	SetToggleVisual(UIControls.BuyHarvest, Settings.AutoBuyHarvest)
	SetToggleVisual(UIControls.BuyWater, Settings.AutoBuyWater)
	SetToggleVisual(UIControls.BuySeeds, Settings.AutoBuySeeds)
	SetToggleVisual(UIControls.BuyOnlyBestPotato, Settings.BuyOnlyBestPotato)
	SetToggleVisual(UIControls.UnlimitedPotatoBuy, Settings.UnlimitedPotatoBuy)
	SetDropdownVisual(UIControls.ShopLimit, SelectedShopLimitLabel)

	SetToggleVisual(UIControls.AutoEquipBest, Settings.AutoEquipBest)
	SetToggleVisual(UIControls.AutoMergeAll, Settings.AutoMergeAll)
	SetToggleVisual(UIControls.AutoPlaytime, Settings.AutoClaimPlaytime)
	SetDropdownVisual(UIControls.EggSelect, Settings.SelectedEgg)
	SetToggleVisual(AutoEggToggle, Settings.AutoEgg)
	SetToggleVisual(UIControls.EggNotify, Settings.EggNotify)
	SetDropdownVisual(UIControls.EggInterval, SelectedEggIntervalLabel)
	SetToggleVisual(UIControls.AntiAFK, Settings.AntiAFK)

	if type(data.MenuBind) == "string" and Enum.KeyCode[data.MenuBind] then
		CurrentMenuBindName = data.MenuBind
		if Window then
			Window.Bind = Enum.KeyCode[data.MenuBind]
		end
		if UIControls.MenuBind and type(UIControls.MenuBind.Set) == "function" then
			local ok = pcall(UIControls.MenuBind.Set, UIControls.MenuBind, data.MenuBind)
			if not ok then
				pcall(UIControls.MenuBind.Set, UIControls.MenuBind, { CurrentBind = data.MenuBind })
			end
		end
	end

	for name, entry in pairs(UnboundBindEntries) do
		local savedKey = type(data.Binds) == "table" and data.Binds[name] or "Unknown"
		if type(savedKey) ~= "string" or savedKey == "" or savedKey == "None" then
			savedKey = "Unknown"
		end
		if savedKey == "Unknown" then
			entry.doUnbind()
			entry.currentKey = "Unknown"
		else
			entry.isBound = true
			entry.currentKey = savedKey
			if entry.bindObj and type(entry.bindObj.Set) == "function" then
				local ok = pcall(entry.bindObj.Set, entry.bindObj, savedKey)
				if not ok then
					pcall(entry.bindObj.Set, entry.bindObj, { CurrentBind = savedKey })
				end
			end
			if entry.keyLabel and entry.keyLabel.Parent then
				pcall(function() entry.keyLabel.Text = savedKey end)
			end
			if entry.refreshVisual then
				entry.refreshVisual()
			end
		end
	end

	EnsureFarmLoop()
	EnsureShopLoop()
	if Settings.AutoSell then StartAutoSellLoop() else SellLoopId += 1 end
	if Settings.AutoRebirth then StartAutoRebirthLoop() else RebirthLoopId += 1 end
	if Settings.AutoEquipBest then StartEquipBestLoop() else EquipBestLoopId += 1 end
	if Settings.AutoMergeAll then StartMergeAllLoop() else MergeAllLoopId += 1 end
	if Settings.AutoClaimPlaytime then StartPlaytimeLoop() else PlaytimeLoopId += 1 end
	if Settings.AutoEgg then StartAutoEggLoop() else EggLoopId += 1 end
	if Settings.AntiAFK then StartAntiAfk() else StopAntiAfk() end

	IsApplyingConfig = false
end

local function SaveNamedConfig(rawName)
	local name = SanitizeConfigName(rawName)
	if name == "" or name == "None" then
		return false, "Bitte zuerst einen Config-Namen eingeben!"
	end

	local payload = CaptureCurrentConfig()
	local okJson, json = pcall(HttpService.JSONEncode, HttpService, payload)
	if not okJson then
		return false, "JSON-Fehler beim Speichern"
	end

	local okW, errW = SafeWriteText(ConfigFilePath(name), json)
	if not okW then
		return false, "Speichern blockiert: " .. tostring(errW)
	end

	local list = LoadConfigIndex()
	local found = false
	for _, n in ipairs(list) do
		if n == name then
			found = true
			break
		end
	end
	if not found then
		table.insert(list, name)
		SaveConfigIndex(list)
	end

	SelectedConfigName = name
	UpdateConfigUI(name)
	return true, "Config '" .. name .. "' gespeichert!"
end

local function LoadNamedConfig(rawName)
	local name = SanitizeConfigName(rawName)
	if name == "" or name == "None" then
		return false, "Keine Config ausgewählt!"
	end

	local raw = SafeReadText(ConfigFilePath(name))
	if not raw or raw == "" then
		return false, "Config '" .. name .. "' nicht gefunden!"
	end

	local okDec, data = pcall(HttpService.JSONDecode, HttpService, raw)
	if not okDec or type(data) ~= "table" then
		return false, "Config '" .. name .. "' ist beschädigt!"
	end

	ApplyLoadedConfig(data)
	return true, "Config '" .. name .. "' geladen!"
end

local function DeleteNamedConfig(rawName)
	local name = SanitizeConfigName(rawName)
	if name == "" or name == "None" then
		return false, "Keine Config ausgewählt!"
	end

	if type(delfile) == "function" then
		pcall(delfile, ConfigFilePath(name))
	end

	local list = LoadConfigIndex()
	local newList = {}
	for _, n in ipairs(list) do
		if n ~= name then
			table.insert(newList, n)
		end
	end
	SaveConfigIndex(newList)

	if GetAutoloadConfigName() == name then
		SafeWriteText(CFG_AUTOLOAD_FILE, "")
	end

	if SelectedConfigName == name then
		SelectedConfigName = newList[1] or ""
	end
	UpdateConfigUI(newList[1])
	return true, "Config '" .. name .. "' gelöscht!"
end

local function GetTargetConfigName()
	local typed = SanitizeConfigName(TypedConfigName)
	if typed ~= "" and typed ~= "None" then
		return typed
	end
	local picked = SanitizeConfigName(SelectedConfigName)
	if picked ~= "" and picked ~= "None" then
		return picked
	end
	return ""
end

--// ==========================================
--// 14. LUNA UI SETUP
--// ==========================================
Window = Luna:CreateWindow({
	Name = SCRIPT_NAME,
	Subtitle = "v3.5",
	LogoID = nil,
	LoadingEnabled = false,
	LoadingTitle = nil,
	LoadingSubtitle = nil,

	ConfigSettings = {
		RootFolder = nil,
		ConfigFolder = "6ix_Config"
	},

	KeySystem = false
})

Window.Bind = Enum.KeyCode.K

Window:CreateHomeTab({
	SupportedExecutors = {},
	DiscordInvite = (CleanDiscordCode ~= "" and CleanDiscordCode or "1234"),
	Icon = 1
})

local FarmingTab = Window:CreateTab({
	Name = "Farming Automation",
	Icon = "autorenew",
	ImageSource = "Material",
	ShowTitle = false
})

local UpgradesTab = Window:CreateTab({
	Name = "Upgrades & Progression",
	Icon = "trending_up",
	ImageSource = "Material",
	ShowTitle = false
})

local PetsTab = Window:CreateTab({
	Name = "Pets & Rewards",
	Icon = "pets",
	ImageSource = "Material",
	ShowTitle = false
})

local SettingsTab = Window:CreateTab({
	Name = "Settings",
	Icon = "settings",
	ImageSource = "Material",
	ShowTitle = false
})

--// ========================
--// TAB 1: FARMING AUTOMATION
--// ========================
FarmingTab:CreateSection("Weather")

RainParagraph = FarmingTab:CreateParagraph({
	Title = "Weather Event",
	Text = "Checking..."
})

UIControls.RainNotify = FarmingTab:CreateToggle({
	Name = "Rain Alert (30s Warning)",
	Description = nil,
	CurrentValue = Settings.RainNotify,
	Callback = function(Value)
		Settings.RainNotify = Value
	end
}, "Toggle_RainNotify")

FarmingTab:CreateSection("Auto Farm")

UIControls.AutoHarvest = FarmingTab:CreateToggle({
	Name = "Auto Harvest",
	Description = nil,
	CurrentValue = Settings.AutoHarvest,
	Callback = function(Value)
		Settings.AutoHarvest = Value
		EnsureFarmLoop()
	end
}, "Toggle_AutoHarvest")

UIControls.AutoPlant = FarmingTab:CreateToggle({
	Name = "Auto Plant",
	Description = nil,
	CurrentValue = Settings.AutoPlant,
	Callback = function(Value)
		Settings.AutoPlant = Value
		EnsureFarmLoop()
	end
}, "Toggle_AutoPlant")

UIControls.AutoUpgradeCrops = FarmingTab:CreateToggle({
	Name = "Auto Upgrade Crops",
	Description = nil,
	CurrentValue = Settings.AutoUpgradeCrops,
	Callback = function(Value)
		Settings.AutoUpgradeCrops = Value
		EnsureFarmLoop()
	end
}, "Toggle_AutoUpgradeCrops")

UIControls.SeedSelect = FarmingTab:CreateDropdown({
	Name = "Seed To Plant",
	Description = nil,
	Options = SeedOptions,
	CurrentOption = { Settings.SelectedSeed },
	MultipleOptions = false,
	SpecialType = nil,
	Callback = function(Option)
		Settings.SelectedSeed = type(Option) == "table" and Option[1] or Option
	end
}, "Dropdown_SeedSelect")

FarmingTab:CreateSection("Auto Sprinklers")

UIControls.AutoPlaceSprinklers = FarmingTab:CreateToggle({
	Name = "Auto Place Sprinklers",
	Description = nil,
	CurrentValue = Settings.AutoPlaceSprinklers,
	Callback = function(Value)
		Settings.AutoPlaceSprinklers = Value
		EnsureFarmLoop()
	end
}, "Toggle_AutoPlaceSprinklers")

UIControls.AutoUpgradeSprinklers = FarmingTab:CreateToggle({
	Name = "Auto Upgrade Sprinklers",
	Description = nil,
	CurrentValue = Settings.AutoUpgradeSprinklers,
	Callback = function(Value)
		Settings.AutoUpgradeSprinklers = Value
		EnsureFarmLoop()
	end
}, "Toggle_AutoUpgradeSprinklers")

FarmingTab:CreateSection("Auto Sell")

UIControls.AutoSell = FarmingTab:CreateToggle({
	Name = "Auto Sell",
	Description = nil,
	CurrentValue = Settings.AutoSell,
	Callback = function(Value)
		Settings.AutoSell = Value
		if Value then
			StartAutoSellLoop()
		else
			SellLoopId += 1
		end
	end
}, "Toggle_AutoSell")

UIControls.SellKeep = FarmingTab:CreateInput({
	Name = "Keep Amount Per Crop",
	Description = nil,
	PlaceholderText = "0 (e.g. 100 or 100000)",
	CurrentValue = "0",
	Numeric = true,
	MaxCharacters = 9,
	Enter = false,
	Callback = function(Text)
		local n = tonumber(Text)
		Settings.SellKeepAmount = math.max(0, math.floor(n or 0))
	end
}, "Input_SellKeep")

UIControls.SellInterval = FarmingTab:CreateDropdown({
	Name = "Sell Interval",
	Description = nil,
	Options = SellIntervalOptions,
	CurrentOption = { "5s (Default)" },
	MultipleOptions = false,
	SpecialType = nil,
	Callback = function(Option)
		local picked = type(Option) == "table" and Option[1] or Option
		SelectedSellIntervalLabel = picked
		Settings.SellInterval = SellIntervalMap[picked] or 5
	end
}, "Dropdown_SellInterval")

FarmingTab:CreateButton({
	Name = "Sell All Now",
	Description = nil,
	Callback = function()
		task.spawn(function()
			local soldCount, err = SellAllCrops()
			if IsUnloaded then return end
			if soldCount > 0 then
				Luna:Notification({
					Title = "Sold!",
					Icon = "attach_money",
					ImageSource = "Material",
					Content = "Sold " .. soldCount .. " crops."
				})
			else
				Luna:Notification({
					Title = "Nothing Sold",
					Icon = "info",
					ImageSource = "Material",
					Content = err and tostring(err) or "No crops to sell."
				})
			end
		end)
	end
})

--// ========================
--// TAB 2: UPGRADES & PROGRESSION
--// ========================
UpgradesTab:CreateSection("Rebirth")

UIControls.AutoRebirth = UpgradesTab:CreateToggle({
	Name = "Auto Rebirth",
	Description = nil,
	CurrentValue = Settings.AutoRebirth,
	Callback = function(Value)
		Settings.AutoRebirth = Value
		if Value then
			StartAutoRebirthLoop()
		else
			RebirthLoopId += 1
		end
	end
}, "Toggle_AutoRebirth")

UpgradesTab:CreateSection("Auto Buy Shop")

ShopStatusParagraph = UpgradesTab:CreateParagraph({
	Title = "Last Auto-Bought",
	Text = "None yet"
})

UIControls.BuyHarvest = UpgradesTab:CreateToggle({
	Name = "Auto Buy Harvest (Hoes)",
	Description = nil,
	CurrentValue = Settings.AutoBuyHarvest,
	Callback = function(Value)
		Settings.AutoBuyHarvest = Value
		EnsureShopLoop()
	end
}, "Toggle_BuyHarvest")

UIControls.BuyWater = UpgradesTab:CreateToggle({
	Name = "Auto Buy Water (Sprinklers)",
	Description = nil,
	CurrentValue = Settings.AutoBuyWater,
	Callback = function(Value)
		Settings.AutoBuyWater = Value
		EnsureShopLoop()
	end
}, "Toggle_BuyWater")

UIControls.BuySeeds = UpgradesTab:CreateToggle({
	Name = "Auto Buy Potatoes (Seeds)",
	Description = nil,
	CurrentValue = Settings.AutoBuySeeds,
	Callback = function(Value)
		Settings.AutoBuySeeds = Value
		EnsureShopLoop()
	end
}, "Toggle_BuySeeds")

UIControls.BuyOnlyBestPotato = UpgradesTab:CreateToggle({
	Name = "Buy Only Best Potato",
	Description = nil,
	CurrentValue = Settings.BuyOnlyBestPotato,
	Callback = function(Value)
		Settings.BuyOnlyBestPotato = Value
	end
}, "Toggle_BuyOnlyBestPotato")

UIControls.UnlimitedPotatoBuy = UpgradesTab:CreateToggle({
	Name = "Unlimited Potato Buy",
	Description = nil,
	CurrentValue = Settings.UnlimitedPotatoBuy,
	Callback = function(Value)
		Settings.UnlimitedPotatoBuy = Value
	end
}, "Toggle_UnlimitedPotatoBuy")

UIControls.ShopLimit = UpgradesTab:CreateDropdown({
	Name = "Buy Limit (Water & Seeds)",
	Description = nil,
	Options = ShopLimitOptions,
	CurrentOption = { "1x (New Unlocks)" },
	MultipleOptions = false,
	SpecialType = nil,
	Callback = function(Option)
		local picked = type(Option) == "table" and Option[1] or Option
		SelectedShopLimitLabel = picked
		Settings.ShopBuyLimit = ShopLimitMap[picked] or 1
	end
}, "Dropdown_ShopLimit")

--// ========================
--// TAB 3: PETS & REWARDS
--// ========================
PetsTab:CreateSection("Pets")

UIControls.AutoEquipBest = PetsTab:CreateToggle({
	Name = "Auto Equip Best",
	Description = nil,
	CurrentValue = Settings.AutoEquipBest,
	Callback = function(Value)
		Settings.AutoEquipBest = Value
		if Value then
			StartEquipBestLoop()
		else
			EquipBestLoopId += 1
		end
	end
}, "Toggle_AutoEquipBest")

PetsTab:CreateButton({
	Name = "Equip Best Now",
	Description = nil,
	Callback = function()
		task.spawn(function()
			local ok = EquipBestPets()
			if IsUnloaded then return end
			Luna:Notification({
				Title = "Pets",
				Icon = "pets",
				ImageSource = "Material",
				Content = ok and "Equipped best pets!" or "Could not equip pets."
			})
		end)
	end
})

UIControls.AutoMergeAll = PetsTab:CreateToggle({
	Name = "Auto Merge All",
	Description = nil,
	CurrentValue = Settings.AutoMergeAll,
	Callback = function(Value)
		Settings.AutoMergeAll = Value
		if Value then
			StartMergeAllLoop()
		else
			MergeAllLoopId += 1
		end
	end
}, "Toggle_AutoMergeAll")

PetsTab:CreateButton({
	Name = "Merge All Now",
	Description = nil,
	Callback = function()
		task.spawn(function()
			local ok = MergeAllPets()
			if IsUnloaded then return end
			Luna:Notification({
				Title = "Pets",
				Icon = "pets",
				ImageSource = "Material",
				Content = ok and "Merged all pets!" or "Could not merge pets."
			})
		end)
	end
})

PetsTab:CreateSection("Playtime Rewards")

UIControls.AutoPlaytime = PetsTab:CreateToggle({
	Name = "Auto Claim Playtime",
	Description = nil,
	CurrentValue = Settings.AutoClaimPlaytime,
	Callback = function(Value)
		Settings.AutoClaimPlaytime = Value
		if Value then
			StartPlaytimeLoop()
		else
			PlaytimeLoopId += 1
		end
	end
}, "Toggle_AutoPlaytime")

PetsTab:CreateSection("Egg Opener")

EggStatusParagraph = PetsTab:CreateParagraph({
	Title = "Last Hatched",
	Text = "None yet  |  Opened: 0"
})

UIControls.EggSelect = PetsTab:CreateDropdown({
	Name = "Select Egg",
	Description = nil,
	Options = EggOptions,
	CurrentOption = { Settings.SelectedEgg },
	MultipleOptions = false,
	SpecialType = nil,
	Callback = function(Option)
		Settings.SelectedEgg = type(Option) == "table" and Option[1] or Option
	end
}, "Dropdown_EggSelect")

AutoEggToggle = PetsTab:CreateToggle({
	Name = "Auto Hatch",
	Description = nil,
	CurrentValue = Settings.AutoEgg,
	Callback = function(Value)
		Settings.AutoEgg = Value
		if Value then
			StartAutoEggLoop()
		else
			EggLoopId += 1
		end
	end
}, "Toggle_AutoEgg")

UIControls.EggNotify = PetsTab:CreateToggle({
	Name = "Hatch Notifications",
	Description = nil,
	CurrentValue = Settings.EggNotify,
	Callback = function(Value)
		Settings.EggNotify = Value
	end
}, "Toggle_EggNotify")

UIControls.EggInterval = PetsTab:CreateDropdown({
	Name = "Hatch Speed",
	Description = nil,
	Options = EggIntervalOptions,
	CurrentOption = { "Normal (1.0s)" },
	MultipleOptions = false,
	SpecialType = nil,
	Callback = function(Option)
		local picked = type(Option) == "table" and Option[1] or Option
		SelectedEggIntervalLabel = picked
		Settings.EggInterval = EggIntervalMap[picked] or 1.0
	end
}, "Dropdown_EggInterval")

--// ========================
--// TAB 4: SETTINGS
--// ========================
local function CreateUnboundBind(tab, name, flag, onTrigger)
	local entry = {
		name = name,
		isBound = false,
		currentKey = "Unknown",
		bindObj = nil,
		unbindBtn = nil,
		keyLabel = nil,
		refreshVisual = nil
	}

	entry.doUnbind = function()
		entry.isBound = false
		entry.currentKey = "Unknown"
		if entry.bindObj and type(entry.bindObj.Set) == "function" then
			local beforeTxt = entry.keyLabel and entry.keyLabel.Text or nil
			local ok = pcall(entry.bindObj.Set, entry.bindObj, "Unknown")
			if not ok or (entry.keyLabel and beforeTxt and entry.keyLabel.Text == beforeTxt) then
				pcall(entry.bindObj.Set, entry.bindObj, { CurrentBind = "Unknown" })
			end
		end
		if entry.keyLabel and entry.keyLabel.Parent then
			pcall(function()
				entry.keyLabel.Text = "None"
			end)
		end
		if entry.refreshVisual then
			entry.refreshVisual()
		end
	end

	UnboundBindEntries[name] = entry

	entry.bindObj = tab:CreateBind({
		Name = name,
		Description = nil,
		CurrentBind = "Unknown",
		HoldToInteract = false,
		Callback = function(val)
			if IsUnloaded then return end
			if type(val) == "string" then
				entry.isBound = (val ~= "Unknown" and val ~= "None" and val ~= "")
				entry.currentKey = entry.isBound and val or "Unknown"
				if entry.refreshVisual then entry.refreshVisual() end
				return
			end
			if not entry.isBound then return end
			onTrigger(val)
		end,
		OnChangedCallback = function(bindEnum)
			if IsUnloaded then return end
			if typeof(bindEnum) == "EnumItem" then
				entry.isBound = (bindEnum ~= Enum.KeyCode.Unknown)
				entry.currentKey = entry.isBound and bindEnum.Name or "Unknown"
			elseif type(bindEnum) == "string" then
				entry.isBound = (bindEnum ~= "Unknown" and bindEnum ~= "None" and bindEnum ~= "")
				entry.currentKey = entry.isBound and bindEnum or "Unknown"
			end
			if entry.refreshVisual then entry.refreshVisual() end
		end
	}, flag)

	return entry.bindObj
end

SettingsTab:CreateSection("Keybinds")

UIControls.MenuBind = SettingsTab:CreateBind({
	Name = "Menu Keybind",
	Description = nil,
	CurrentBind = "K",
	HoldToInteract = false,
	Callback = function(val)
		if IsUnloaded then return end
		if type(val) == "string" and Enum.KeyCode[val] then
			CurrentMenuBindName = val
			Window.Bind = Enum.KeyCode[val]
			if not IsApplyingConfig then
				Luna:Notification({
					Title = "Menu Keybind",
					Icon = "keyboard",
					ImageSource = "Material",
					Content = "Updated to [" .. val .. "]"
				})
			end
		end
	end
}, "WindowMenuBind")

CreateUnboundBind(SettingsTab, "Auto Hatch Keybind", "Bind_ToggleAutoEgg", function(val)
	if val == true then
		ToggleAutoEggPerKeybind()
	end
end)

CreateUnboundBind(SettingsTab, "Manual Rebirth", "Bind_ManualRebirth", function()
	local ok, success = TryRebirth()
	if ok and success then
		AutoClickNextPopup()
	end
end)

CreateUnboundBind(SettingsTab, "Manual Sell", "Bind_ManualSell", function()
	task.spawn(function()
		SellAllCrops()
	end)
end)

SettingsTab:CreateSection("Configurations")

ConfigStatusParagraph = SettingsTab:CreateParagraph({
	Title = "Config Status",
	Text = "Saved: None\nAutoload: Off"
})

SettingsTab:CreateInput({
	Name = "Config Name",
	Description = nil,
	PlaceholderText = "z.B. main",
	CurrentValue = "",
	Numeric = false,
	MaxCharacters = 24,
	Enter = false,
	Callback = function(Text)
		TypedConfigName = tostring(Text or "")
	end
})

local InitialConfigList = LoadConfigIndex()
local InitialConfigOpts = (#InitialConfigList > 0) and InitialConfigList or { "None" }
SelectedConfigName = InitialConfigList[1] or ""

ConfigDropdown = SettingsTab:CreateDropdown({
	Name = "Select Config",
	Description = nil,
	Options = InitialConfigOpts,
	CurrentOption = { InitialConfigOpts[1] },
	MultipleOptions = false,
	SpecialType = nil,
	Callback = function(Option)
		local picked = type(Option) == "table" and Option[1] or Option
		if type(picked) == "string" and picked ~= "None" then
			SelectedConfigName = picked
		end
	end
})

SettingsTab:CreateButton({
	Name = "Save / Overwrite Config",
	Description = nil,
	Callback = function()
		local target = GetTargetConfigName()
		local ok, msg = SaveNamedConfig(target)
		Luna:Notification({
			Title = ok and "Config Saved" or "Config Error",
			Icon = ok and "save" or "warning",
			ImageSource = "Material",
			Content = msg
		})
	end
})

SettingsTab:CreateButton({
	Name = "Load Config",
	Description = nil,
	Callback = function()
		local target = SanitizeConfigName(SelectedConfigName)
		if target == "" or target == "None" then
			target = SanitizeConfigName(TypedConfigName)
		end
		local ok, msg = LoadNamedConfig(target)
		Luna:Notification({
			Title = ok and "Config Loaded" or "Config Error",
			Icon = ok and "download" or "warning",
			ImageSource = "Material",
			Content = msg
		})
	end
})

SettingsTab:CreateButton({
	Name = "Set as Autoload",
	Description = nil,
	Callback = function()
		local target = SanitizeConfigName(SelectedConfigName)
		if target == "" or target == "None" then
			target = SanitizeConfigName(TypedConfigName)
		end
		if target == "" or target == "None" then
			Luna:Notification({
				Title = "Config Error",
				Icon = "warning",
				ImageSource = "Material",
				Content = "Bitte zuerst eine Config auswählen!"
			})
			return
		end
		local okW, errW = SafeWriteText(CFG_AUTOLOAD_FILE, target)
		UpdateConfigUI(target)
		Luna:Notification({
			Title = okW and "Autoload Set" or "Config Error",
			Icon = okW and "autorenew" or "warning",
			ImageSource = "Material",
			Content = okW and ("'" .. target .. "' lädt ab jetzt automatisch!") or tostring(errW)
		})
	end
})

SettingsTab:CreateButton({
	Name = "Clear Autoload",
	Description = nil,
	Callback = function()
		SafeWriteText(CFG_AUTOLOAD_FILE, "")
		UpdateConfigUI()
		Luna:Notification({
			Title = "Autoload Cleared",
			Icon = "info",
			ImageSource = "Material",
			Content = "Autoload deaktiviert."
		})
	end
})

SettingsTab:CreateButton({
	Name = "Delete Config",
	Description = nil,
	Callback = function()
		local target = SanitizeConfigName(SelectedConfigName)
		if target == "" or target == "None" then
			target = SanitizeConfigName(TypedConfigName)
		end
		local ok, msg = DeleteNamedConfig(target)
		Luna:Notification({
			Title = ok and "Config Deleted" or "Config Error",
			Icon = ok and "delete" or "warning",
			ImageSource = "Material",
			Content = msg
		})
	end
})

SettingsTab:CreateSection("Script")

UIControls.AntiAFK = SettingsTab:CreateToggle({
	Name = "Anti-AFK (No Idle Kick)",
	Description = nil,
	CurrentValue = Settings.AntiAFK,
	Callback = function(Value)
		Settings.AntiAFK = Value
		if Value then
			StartAntiAfk()
		else
			StopAntiAfk()
		end
	end
}, "Toggle_AntiAFK")

SettingsTab:CreateButton({
	Name = "Unload Script",
	Description = nil,
	Callback = function()
		IsUnloaded = true
		Settings.AutoHarvest = false
		Settings.AutoPlant = false
		Settings.AutoUpgradeCrops = false
		Settings.AutoPlaceSprinklers = false
		Settings.AutoUpgradeSprinklers = false
		Settings.AutoClaimPlaytime = false
		Settings.AutoRebirth = false
		Settings.AutoSell = false
		Settings.AutoBuyHarvest = false
		Settings.AutoBuyWater = false
		Settings.AutoBuySeeds = false
		Settings.UnlimitedPotatoBuy = false
		Settings.AutoEgg = false
		Settings.AutoEquipBest = false
		Settings.AutoMergeAll = false
		Settings.AntiAFK = false
		StopAntiAfk()
		FarmLoopId += 1
		PlaytimeLoopId += 1
		RebirthLoopId += 1
		SellLoopId += 1
		ShopLoopId += 1
		EggLoopId += 1
		EquipBestLoopId += 1
		MergeAllLoopId += 1
		if OriginalRewardShow and type(RewardScreen) == "table" then
			pcall(function()
				RewardScreen.show = OriginalRewardShow
			end)
		end
		pcall(function()
			Luna:Destroy()
		end)
	end
})

StatusLabel = SettingsTab:CreateLabel({
	Text = "Status: Ready",
	Style = 2
})

UpdateConfigUI()
ApplyCleanStyle({ Window, SettingsTab, FarmingTab, UpgradesTab, PetsTab, StatusLabel, RainParagraph, AutoEggToggle })
StartRainTrackerLoop()
StartAntiAfk()

task.delay(0.25, function()
	if IsUnloaded then return end
	local autoName = GetAutoloadConfigName()
	if autoName ~= "" then
		local ok, msg = LoadNamedConfig(autoName)
		if ok then
			UpdateConfigUI(autoName)
			Luna:Notification({
				Title = "Autoload",
				Icon = "autorenew",
				ImageSource = "Material",
				Content = msg
			})
		end
	end
end)

if AUTO_OPEN_DISCORD_ON_START then
	task.delay(0.5, function()
		if not IsUnloaded then
			PromptDiscordInvite(CleanDiscordCode)
		end
	end)
end
