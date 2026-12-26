-- PROJECT BOB - server del prototipo Duel
-- Autoritativo: danni, munizioni, peso, stamina e match vivono sul server.
-- Il client invia solo intenzioni (sparare verso un punto, ricaricare, ecc.).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

Players.RespawnTime = 2

local shared = ReplicatedStorage:WaitForChild("BOBShared")
local Config = require(shared:WaitForChild("Config"))
local Strings = require(shared:WaitForChild("Strings"))
local Arena = require(ServerScriptService:WaitForChild("BOB"):WaitForChild("Arena"))
local WeaponFactory = require(ServerScriptService:WaitForChild("BOB"):WaitForChild("WeaponFactory"))

local world = Arena.Build()

-- RemoteEvents ------------------------------------------------------------
local remotes = Instance.new("Folder")
remotes.Name = "BOBRemotes"
remotes.Parent = ReplicatedStorage

local function makeRemote(name)
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = remotes
	return remote
end

local ShootRemote = makeRemote("Shoot")
local ReloadRemote = makeRemote("Reload")
local UseItemRemote = makeRemote("UseItem")
local SelectClassRemote = makeRemote("SelectClass")
local AimRemote = makeRemote("Aim")
local DodgeRemote = makeRemote("Dodge")
local HitMarkerRemote = makeRemote("HitMarker")
local TracerRemote = makeRemote("Tracer")
local BannerRemote = makeRemote("Banner")

-- Stato -------------------------------------------------------------------
local playerData = {}
local match = {
	Phase = "Waiting", -- Waiting | Countdown | Round | Ended
	Participants = {},
	Scores = {},
	RoundWinner = nil,
	ForfeitWinner = nil,
}

-- I banner viaggiano come chiavi di localizzazione (+ parametri):
-- ogni client li traduce nella propria lingua usando Strings.lua.
local function banner(titleKey, subKey, params)
	BannerRemote:FireAllClients(titleKey, subKey or "", params)
end

local function getCharacter(player)
	local character = player.Character
	if not character then
		return nil, nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	return character, humanoid, root
end

local function isParticipant(player)
	for _, participant in ipairs(match.Participants) do
		if participant == player then
			return true
		end
	end
	return false
end

local function opponentOf(player)
	for _, participant in ipairs(match.Participants) do
		if participant ~= player then
			return participant
		end
	end
	return nil
end

-- Equipaggiamento -----------------------------------------------------------
-- Nessun bonus innato: tutto deriva da armi, armatura, risorse e peso.
local function currentWeightKg(data)
	local definition = {
		Primary = data.Loadout.Primary,
		Secondary = data.Loadout.Secondary,
		ArmorTier = data.Loadout.ArmorTier,
		Medikits = data.Medikits,
		Food = data.Food,
	}
	return Config.GetLoadoutWeightKg(definition, data.WeaponsState)
end

local function cloneLoadout(source)
	return {
		Primary = source.Primary,
		Secondary = source.Secondary,
		ArmorTier = source.ArmorTier,
		Medikits = source.Medikits,
		Food = source.Food,
		PrimaryReserve = source.PrimaryReserve,
		SecondaryReserve = source.SecondaryReserve,
	}
end

local function resetEquipment(player)
	local data = playerData[player]
	if not data then
		return
	end
	local base = data.BaseLoadout
	data.Loadout = cloneLoadout(base)
	data.WeaponsState = {}
	local function resetWeapon(weaponId, reserve)
		if weaponId and Config.Weapons[weaponId] then
			data.WeaponsState[weaponId] = {
				Ammo = Config.Weapons[weaponId].Magazine,
				Reserve = reserve or Config.Weapons[weaponId].DefaultReserve,
				Reloading = false,
				LastShotAt = 0,
			}
		end
	end
	resetWeapon(base.Primary, base.PrimaryReserve)
	resetWeapon(base.Secondary, base.SecondaryReserve)
	local armor = Config.ArmorTiers[base.ArmorTier]
	data.ArmorPoints = armor and armor.Points or 0
	data.Medikits = base.Medikits or 0
	data.Food = base.Food or 0
	data.Stamina = Config.BaseStamina
end

-- Statistiche / attributi per HUD ----------------------------------------
local function syncAttributes(player)
	local data = playerData[player]
	if not data then
		return
	end
	local class = Config.Classes[data.ClassName]
	local weightKg = currentWeightKg(data)
	local armor = Config.ArmorTiers[data.Loadout.ArmorTier]
	player:SetAttribute("ClassName", data.ClassName)
	player:SetAttribute("ClassDisplayName", class.DisplayName)
	player:SetAttribute("IsCustom", data.IsCustom == true)
	player:SetAttribute("WeightKg", math.floor(weightKg * 10 + 0.5) / 10)
	player:SetAttribute("CapacityKg", Config.InventoryCapacityKg)
	player:SetAttribute("WeightTier", Config.WeightTier(weightKg))
	player:SetAttribute("ArmorTier", data.Loadout.ArmorTier)
	player:SetAttribute("ArmorPoints", math.floor(data.ArmorPoints + 0.5))
	player:SetAttribute("MaxArmorPoints", armor and armor.Points or 0)
	player:SetAttribute("Stamina", math.floor(data.Stamina))
	player:SetAttribute("MaxStamina", Config.BaseStamina)
	player:SetAttribute("Medikits", data.Medikits)
	player:SetAttribute("Food", data.Food)
	local function syncWeapon(prefix, weaponId)
		local weapon = weaponId and Config.Weapons[weaponId]
		local state = weaponId and data.WeaponsState[weaponId]
		player:SetAttribute(prefix .. "WeaponId", weaponId or "")
		player:SetAttribute(prefix .. "Ammo", state and state.Ammo or 0)
		player:SetAttribute(prefix .. "Reserve", state and state.Reserve or 0)
		player:SetAttribute(prefix .. "Magazine", weapon and weapon.Magazine or 0)
		player:SetAttribute(prefix .. "Reloading", state and state.Reloading or false)
	end
	syncWeapon("Primary", data.Loadout.Primary)
	syncWeapon("Secondary", data.Loadout.Secondary)
	player:SetAttribute("Score", match.Scores[player] or 0)
	local opponent = opponentOf(player)
	player:SetAttribute("OpponentScore", opponent and (match.Scores[opponent] or 0) or 0)
	player:SetAttribute("OpponentName", opponent and opponent.DisplayName or "-")
end

-- Il movimento a inerzia e guidato dal client (proprietario fisico del
-- personaggio) con le curve di Config; il server pubblica i limiti come
-- attributi, gestisce stamina dalla velocita reale e valida le schivate.
local function updateSpeed(player)
	local data = playerData[player]
	local _, humanoid = getCharacter(player)
	if not data or not humanoid or humanoid.Health <= 0 then
		return
	end
	local weightKg = currentWeightKg(data)
	local movement = Config.GetMovement(weightKg)
	humanoid.WalkSpeed = 0 -- velocita orizzontale: controller a inerzia
	humanoid.JumpPower = math.clamp(54 - weightKg * 0.45, 36, 52)
	player:SetAttribute("Frozen", data.Frozen == true)
	player:SetAttribute("MaxSpeed", math.floor(movement.MaxSpeed * 10 + 0.5) / 10)
	player:SetAttribute("AccelTime", math.floor(movement.AccelTime * 10 + 0.5) / 10)
end

local function removeWeaponTools(player, onlyWeaponId)
	local containers = {}
	if player.Character then
		table.insert(containers, player.Character)
	end
	local backpack = player:FindFirstChild("Backpack")
	if backpack then
		table.insert(containers, backpack)
	end
	for _, container in ipairs(containers) do
		for _, child in ipairs(container:GetChildren()) do
			if child:IsA("Tool") and child:GetAttribute("WeaponId") then
				if not onlyWeaponId or child:GetAttribute("WeaponId") == onlyWeaponId then
					child:Destroy()
				end
			end
		end
	end
end

local function giveWeapons(player)
	local data = playerData[player]
	if not data or not player.Character then
		return
	end
	removeWeaponTools(player)
	local backpack = player:WaitForChild("Backpack")
	local primaryTool = nil
	for _, weaponId in ipairs({ data.Loadout.Primary, data.Loadout.Secondary }) do
		if weaponId and Config.Weapons[weaponId] then
			local tool = WeaponFactory.CreateWeapon(weaponId, Config.Weapons[weaponId])
			tool.Parent = backpack
			if weaponId == data.Loadout.Primary then
				primaryTool = tool
			end
		end
	end
	-- Equipaggia subito la primaria lato server: il modello compare in
	-- mano senza dipendere dai tempi di replica/equip del client.
	local _, humanoid = getCharacter(player)
	if humanoid and primaryTool then
		humanoid:EquipTool(primaryTool)
	end
end

local function refillLoadout(player)
	resetEquipment(player)
	syncAttributes(player)
	updateSpeed(player)
end

local function applyClass(player, className, customLoadout)
	local data = playerData[player]
	if not data or not Config.Classes[className] then
		return
	end
	data.ClassName = className
	data.IsCustom = customLoadout ~= nil
	data.BaseLoadout = cloneLoadout(customLoadout or Config.Classes[className].Loadout)
	local _, humanoid = getCharacter(player)
	if humanoid then
		humanoid.MaxHealth = Config.BaseHealth
	end
	resetEquipment(player)
	updateSpeed(player)
	syncAttributes(player)
end

local function teleport(player, cframe)
	local _, _, root = getCharacter(player)
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		root.CFrame = cframe
	end
end

local function healFull(player)
	local _, humanoid = getCharacter(player)
	if humanoid then
		humanoid.Health = humanoid.MaxHealth
	end
end


-- Drop e raccolta equipaggiamento -------------------------------------------
-- Alla morte il giocatore lascia tutto: armi (con munizioni), armatura
-- (con i punti rimasti), medikit e cibo. Chiunque puo raccoglierli con E.
local lootFolder = Instance.new("Folder")
lootFolder.Name = "BOBLoot"
lootFolder.Parent = Workspace
local lootItems = {}

local function clearLoot()
	for part in pairs(lootItems) do
		part:Destroy()
	end
	lootItems = {}
end

local function lootLabel(item)
	if item.Kind == "Weapon" then
		return Strings.T(Config.Weapons[item.WeaponId].NameKey)
			.. " (" .. item.Ammo .. "+" .. item.Reserve .. ")"
	elseif item.Kind == "Armor" then
		return Strings.T(Config.ArmorTiers[item.ArmorTier].NameKey)
			.. " (" .. math.floor(item.ArmorPoints + 0.5) .. ")"
	elseif item.Kind == "Medikit" then
		return Strings.T("loot.medikit", { count = item.Count })
	else
		return Strings.T("loot.food", { count = item.Count })
	end
end

local createLootItem -- dichiarazione anticipata (pickup puo droppare lo scambio)
local function pickupLoot(player, part)
	local item = lootItems[part]
	local data = playerData[player]
	local _, humanoid, root = getCharacter(player)
	if not item or not data or not humanoid or not root or humanoid.Health <= 0 then
		return
	end
	if (root.Position - part.Position).Magnitude > 12 then
		return
	end

	local function fits(weightDelta)
		return currentWeightKg(data) + weightDelta <= Config.InventoryCapacityKg + 0.001
	end
	local function consume()
		lootItems[part] = nil
		part:Destroy()
	end
	local function refreshLabel()
		local prompt = part:FindFirstChildOfClass("ProximityPrompt")
		if prompt then
			prompt.ObjectText = lootLabel(item)
		end
		local billboard = part:FindFirstChildOfClass("BillboardGui")
		local label = billboard and billboard:FindFirstChildOfClass("TextLabel")
		if label then
			label.Text = lootLabel(item)
		end
	end

	if item.Kind == "Weapon" then
		local weapon = Config.Weapons[item.WeaponId]
		local slot = weapon.Slot
		local currentId = data.Loadout[slot]
		if currentId == item.WeaponId then
			-- Stessa arma: prendi solo le munizioni che ci stanno.
			local state = data.WeaponsState[item.WeaponId]
			local space = weapon.MaxReserve - state.Reserve
			local taken = math.min(space, item.Ammo + item.Reserve)
			if taken <= 0 then
				return
			end
			state.Reserve = state.Reserve + taken
			local left = item.Ammo + item.Reserve - taken
			if left <= 0 then
				consume()
			else
				item.Ammo = math.min(weapon.Magazine, left)
				item.Reserve = left - item.Ammo
				refreshLabel()
			end
		else
			local oldWeapon = currentId and Config.Weapons[currentId]
			local oldState = currentId and data.WeaponsState[currentId]
			local oldWeight = oldWeapon and (oldWeapon.WeightKg
				+ (oldState.Ammo + oldState.Reserve) * oldWeapon.AmmoWeightKg) or 0
			local newWeight = weapon.WeightKg + (item.Ammo + item.Reserve) * weapon.AmmoWeightKg
			if not fits(newWeight - oldWeight) then
				return
			end
			-- Scambio: l'arma attuale cade a terra.
			if currentId then
				createLootItem({
					Kind = "Weapon", WeaponId = currentId,
					Ammo = oldState.Ammo, Reserve = oldState.Reserve,
				}, root.Position + Vector3.new(2, 0, 2))
				removeWeaponTools(player, currentId)
				data.WeaponsState[currentId] = nil
			end
			data.Loadout[slot] = item.WeaponId
			data.WeaponsState[item.WeaponId] = {
				Ammo = item.Ammo, Reserve = item.Reserve,
				Reloading = false, LastShotAt = 0,
			}
			consume()
			local tool = WeaponFactory.CreateWeapon(item.WeaponId, weapon)
			tool.Parent = player.Backpack
			humanoid:EquipTool(tool)
		end
	elseif item.Kind == "Armor" then
		local newArmor = Config.ArmorTiers[item.ArmorTier]
		local oldArmor = Config.ArmorTiers[data.Loadout.ArmorTier]
		if item.ArmorTier == data.Loadout.ArmorTier and item.ArmorPoints <= data.ArmorPoints then
			return
		end
		if not fits(newArmor.WeightKg - oldArmor.WeightKg) then
			return
		end
		if data.Loadout.ArmorTier ~= "None" and data.ArmorPoints > 0 then
			createLootItem({
				Kind = "Armor", ArmorTier = data.Loadout.ArmorTier,
				ArmorPoints = data.ArmorPoints,
			}, root.Position + Vector3.new(-2, 0, 2))
		end
		data.Loadout.ArmorTier = item.ArmorTier
		data.ArmorPoints = item.ArmorPoints
		consume()
	elseif item.Kind == "Medikit" or item.Kind == "Food" then
		local itemConfig = Config.Items[item.Kind]
		local field = item.Kind == "Medikit" and "Medikits" or "Food"
		local space = itemConfig.MaxCount - data[field]
		local byWeight = math.floor((Config.InventoryCapacityKg - currentWeightKg(data))
			/ itemConfig.WeightKg)
		local taken = math.min(space, byWeight, item.Count)
		if taken <= 0 then
			return
		end
		data[field] = data[field] + taken
		item.Count = item.Count - taken
		if item.Count <= 0 then
			consume()
		else
			refreshLabel()
		end
	end

	syncAttributes(player)
	updateSpeed(player)
end

-- Modelli 3D dei drop: stessa identita visiva delle icone HUD.
local function addLootPart(parent, size, offset, color, material)
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = parent.CFrame * offset
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function decorateLoot(part, item)
	local white = Color3.fromRGB(238, 244, 252)
	local dark = Color3.fromRGB(30, 35, 50)
	if item.Kind == "Medikit" then
		-- Valigetta bianca, coperchio ciano, croce verde, maniglia.
		addLootPart(part, Vector3.new(1.6, 1.05, 1.15), CFrame.new(0, -0.1, 0), white)
		addLootPart(part, Vector3.new(1.62, 0.28, 1.17), CFrame.new(0, 0.42, 0),
			Color3.fromRGB(0, 229, 255))
		for _, side in ipairs({ -0.6, 0.6 }) do
			addLootPart(part, Vector3.new(0.22, 0.62, 0.06),
				CFrame.new(0, -0.18, side), Color3.fromRGB(70, 230, 140),
				Enum.Material.Neon)
			addLootPart(part, Vector3.new(0.62, 0.22, 0.06),
				CFrame.new(0, -0.18, side), Color3.fromRGB(70, 230, 140),
				Enum.Material.Neon)
		end
		addLootPart(part, Vector3.new(0.12, 0.34, 0.12), CFrame.new(-0.4, 0.72, 0), dark)
		addLootPart(part, Vector3.new(0.12, 0.34, 0.12), CFrame.new(0.4, 0.72, 0), dark)
		addLootPart(part, Vector3.new(0.92, 0.12, 0.12), CFrame.new(0, 0.9, 0), dark)
	elseif item.Kind == "Food" then
		-- Razione: pacco scuro con fascia ambra e simbolo energia.
		addLootPart(part, Vector3.new(1.25, 1.35, 0.8), CFrame.new(0, -0.05, 0),
			Color3.fromRGB(52, 60, 80))
		addLootPart(part, Vector3.new(1.27, 0.3, 0.82), CFrame.new(0, 0.52, 0),
			Color3.fromRGB(255, 205, 80))
		addLootPart(part, Vector3.new(0.3, 0.62, 0.06), CFrame.new(0, -0.12, 0.42),
			Color3.fromRGB(255, 205, 80), Enum.Material.Neon)
	elseif item.Kind == "Armor" then
		-- Piastra toracica blu con spallacci.
		addLootPart(part, Vector3.new(1.35, 1.5, 0.55), CFrame.new(0, 0, 0),
			Color3.fromRGB(38, 48, 72), Enum.Material.Metal)
		addLootPart(part, Vector3.new(0.95, 0.95, 0.16), CFrame.new(0, 0.08, 0.34),
			Color3.fromRGB(80, 160, 255), Enum.Material.Metal)
		addLootPart(part, Vector3.new(0.55, 0.3, 0.7), CFrame.new(-0.85, 0.72, 0), dark,
			Enum.Material.Metal)
		addLootPart(part, Vector3.new(0.55, 0.3, 0.7), CFrame.new(0.85, 0.72, 0), dark,
			Enum.Material.Metal)
		addLootPart(part, Vector3.new(1.1, 0.16, 0.06), CFrame.new(0, -0.55, 0.34),
			Color3.fromRGB(0, 229, 255), Enum.Material.Neon)
	elseif item.Kind == "Weapon" then
		-- Sagoma generica dell'arma con l'accento del suo modello.
		local weapon = Config.Weapons[item.WeaponId]
		local accent = weapon and weapon.Model.Accent or Color3.fromRGB(255, 45, 120)
		addLootPart(part, Vector3.new(2.7, 0.42, 0.34), CFrame.new(0, 0.12, 0), dark,
			Enum.Material.Metal)
		addLootPart(part, Vector3.new(0.9, 0.2, 0.2), CFrame.new(1.7, 0.18, 0),
			Color3.fromRGB(140, 152, 178), Enum.Material.Metal)
		addLootPart(part, Vector3.new(0.34, 0.72, 0.3),
			CFrame.new(-0.55, -0.42, 0) * CFrame.Angles(0, 0, math.rad(14)), dark)
		addLootPart(part, Vector3.new(0.36, 0.66, 0.3),
			CFrame.new(0.28, -0.4, 0) * CFrame.Angles(0, 0, math.rad(-12)), dark)
		addLootPart(part, Vector3.new(1.15, 0.14, 0.37), CFrame.new(-0.35, 0.14, 0),
			accent, Enum.Material.Neon)
	end
end

createLootItem = function(item, position)
	local part = Instance.new("Part")
	part.Name = "Loot_" .. item.Kind
	part.Size = item.Kind == "Weapon" and Vector3.new(2.6, 0.7, 1.1) or Vector3.new(1.4, 1.4, 1.4)
	part.CFrame = CFrame.new(position.X, math.max(1, position.Y), position.Z)
		* CFrame.Angles(0, math.rad(math.random(0, 359)), 0)
	part.Transparency = 1 -- ancora invisibile: il modello e decorateLoot
	part.Anchored = true
	part.CanCollide = false
	part.Parent = lootFolder
	decorateLoot(part, item)

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(220, 34)
	billboard.StudsOffset = Vector3.new(0, 2.2, 0)
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = 60
	billboard.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 0.35
	label.BackgroundColor3 = Color3.fromRGB(16, 20, 34)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 15
	label.TextColor3 = Color3.fromRGB(240, 246, 255)
	label.Text = lootLabel(item)
	label.Parent = billboard

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = Strings.T("loot.pickup")
	prompt.ObjectText = lootLabel(item)
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = part

	lootItems[part] = item
	prompt.Triggered:Connect(function(player)
		pickupLoot(player, part)
	end)
	task.delay(90, function()
		if lootItems[part] then
			lootItems[part] = nil
			part:Destroy()
		end
	end)
	return part
end

local function dropEquipment(player, position)
	local data = playerData[player]
	if not data then
		return
	end
	local offsets = {
		Vector3.new(3, 0, 0), Vector3.new(-3, 0, 0),
		Vector3.new(0, 0, 3), Vector3.new(0, 0, -3),
		Vector3.new(2.2, 0, 2.2),
	}
	local index = 0
	local function drop(item)
		index = index + 1
		createLootItem(item, position + offsets[((index - 1) % #offsets) + 1])
	end
	for _, weaponId in ipairs({ data.Loadout.Primary, data.Loadout.Secondary }) do
		local state = weaponId and data.WeaponsState[weaponId]
		if weaponId and state then
			drop({ Kind = "Weapon", WeaponId = weaponId, Ammo = state.Ammo, Reserve = state.Reserve })
		end
	end
	if data.Loadout.ArmorTier ~= "None" and data.ArmorPoints > 0 then
		drop({ Kind = "Armor", ArmorTier = data.Loadout.ArmorTier, ArmorPoints = data.ArmorPoints })
	end
	if data.Medikits > 0 then
		drop({ Kind = "Medikit", Count = data.Medikits })
	end
	if data.Food > 0 then
		drop({ Kind = "Food", Count = data.Food })
	end
end

-- Bersagli del poligono ----------------------------------------------------
local function spawnTarget(position)
	local model = Instance.new("Model")
	model.Name = "PracticeTarget"

	local torso = Instance.new("Part")
	torso.Name = "Torso"
	torso.Size = Vector3.new(2.4, 3.2, 1)
	torso.CFrame = CFrame.new(position)
	torso.Color = Color3.fromRGB(52, 63, 92)
	torso.Material = Enum.Material.Metal
	torso.Anchored = true
	torso.Parent = model

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(1.4, 1.4, 1.4)
	head.CFrame = CFrame.new(position + Vector3.new(0, 2.5, 0))
	head.Color = Color3.fromRGB(255, 70, 85)
	head.Material = Enum.Material.Neon
	head.Anchored = true
	head.Parent = model

	local humanoid = Instance.new("Humanoid")
	humanoid.MaxHealth = Config.BaseHealth
	humanoid.Health = Config.BaseHealth
	humanoid.DisplayName = Strings.T("target.name")
	humanoid.Parent = model
	model.PrimaryPart = torso
	model.Parent = world.World

	humanoid.Died:Connect(function()
		task.wait(2.5)
		model:Destroy()
		spawnTarget(position)
	end)
end

for _, position in ipairs(world.TargetPositions) do
	spawnTarget(position)
end

-- Match Duel ---------------------------------------------------------------
local function endRound(winner)
	if match.Phase ~= "Round" or match.RoundWinner then
		return
	end
	match.RoundWinner = winner
	if winner then
		match.Scores[winner] = (match.Scores[winner] or 0) + 1
		local leaderstats = winner:FindFirstChild("leaderstats")
		if leaderstats and leaderstats:FindFirstChild("Rounds") then
			leaderstats.Rounds.Value = leaderstats.Rounds.Value + 1
		end
	end
	for _, participant in ipairs(match.Participants) do
		syncAttributes(participant)
	end
end

local function runMatch(participants)
	match.Phase = "Countdown"
	match.Participants = participants
	match.Scores = {}
	match.ForfeitWinner = nil
	for _, participant in ipairs(participants) do
		match.Scores[participant] = 0
		syncAttributes(participant)
	end

	banner("banner.duel", "banner.versus", { a = participants[1].DisplayName, b = participants[2].DisplayName })
	task.wait(2)

	local matchWinner = nil
	while not matchWinner do
		if match.ForfeitWinner then
			matchWinner = match.ForfeitWinner
			break
		end

		-- Preparazione round: aspetta eventuali respawn del round precedente.
		match.Phase = "Countdown"
		match.RoundWinner = nil
		for _, participant in ipairs(participants) do
			local waited = 0
			while waited < 8 and not match.ForfeitWinner do
				local _, participantHumanoid = getCharacter(participant)
				if participantHumanoid and participantHumanoid.Health > 0 then
					break
				end
				task.wait(0.25)
				waited = waited + 0.25
			end
		end
		if match.ForfeitWinner then
			matchWinner = match.ForfeitWinner
			break
		end
		clearLoot() -- nuovo round: arena pulita, equipaggiamento ripristinato
		for index, participant in ipairs(participants) do
			local data = playerData[participant]
			if data then
				data.Frozen = true
			end
			healFull(participant)
			refillLoadout(participant)
			giveWeapons(participant)
			teleport(participant, world.DuelSpawns[index])
			updateSpeed(participant)
			syncAttributes(participant)
		end

		for count = Config.CountdownSeconds, 1, -1 do
			banner(tostring(count), "banner.get_ready")
			task.wait(1)
			if match.ForfeitWinner then
				break
			end
		end
		if match.ForfeitWinner then
			matchWinner = match.ForfeitWinner
			break
		end

		for _, participant in ipairs(participants) do
			local data = playerData[participant]
			if data then
				data.Frozen = false
			end
			updateSpeed(participant)
		end
		match.Phase = "Round"
		banner("banner.go", "banner.first_to", { rounds = Config.RoundsToWin })

		local startedAt = os.clock()
		while not match.RoundWinner and not match.ForfeitWinner do
			if os.clock() - startedAt >= Config.RoundSeconds then
				-- Timeout: vince chi ha piu salute, pareggio se uguale.
				local _, humanoidA = getCharacter(participants[1])
				local _, humanoidB = getCharacter(participants[2])
				local healthA = humanoidA and humanoidA.Health or 0
				local healthB = humanoidB and humanoidB.Health or 0
				if healthA > healthB then
					endRound(participants[1])
				elseif healthB > healthA then
					endRound(participants[2])
				else
					match.RoundWinner = false -- pareggio, nessun punto
				end
				break
			end
			task.wait(0.2)
		end

		if match.ForfeitWinner then
			matchWinner = match.ForfeitWinner
			break
		end

		if match.RoundWinner then
			banner("banner.round_to", "banner.score", {
				name = string.upper(match.RoundWinner.DisplayName),
				a = match.Scores[participants[1]] or 0,
				b = match.Scores[participants[2]] or 0,
			})
		else
			banner("banner.draw", "banner.no_points")
		end

		for _, participant in ipairs(participants) do
			if (match.Scores[participant] or 0) >= Config.RoundsToWin then
				matchWinner = participant
			end
		end
		task.wait(3)
	end

	match.Phase = "Ended"
	if matchWinner then
		local leaderstats = matchWinner:FindFirstChild("leaderstats")
		if leaderstats and leaderstats:FindFirstChild("Wins") then
			leaderstats.Wins.Value = leaderstats.Wins.Value + 1
		end
		banner("banner.victory", "banner.returning_lobby", { name = string.upper(matchWinner.DisplayName) })
	end
	task.wait(3)

	for _, participant in ipairs(participants) do
		local data = playerData[participant]
		if data then
			data.Frozen = false
			data.Aiming = false
		end
		if participant.Parent then
			healFull(participant)
			refillLoadout(participant)
			teleport(participant, world.LobbySpawn)
			updateSpeed(participant)
			syncAttributes(participant)
		end
	end

	match.Participants = {}
	match.Scores = {}
	match.RoundWinner = nil
	match.ForfeitWinner = nil
	match.Phase = "Waiting"
	banner("banner.title", "banner.waiting")
end

task.spawn(function()
	banner("banner.title", "banner.waiting")
	while true do
		task.wait(1)
		if match.Phase == "Waiting" then
			local players = Players:GetPlayers()
			if #players >= 2 then
				-- Prototipo: duellano i primi due, gli altri guardano dalla lobby.
				-- La coda / rotazione arrivera con le modalita a squadre.
				runMatch({ players[1], players[2] })
			end
		end
	end
end)

-- Giocatori ----------------------------------------------------------------
local function onCharacterAdded(player, character)
	local humanoid = character:WaitForChild("Humanoid")
	humanoid.MaxHealth = 100
	humanoid.Health = 100
	humanoid.AutoRotate = true

	local data = playerData[player]
	if data then
		data.Aiming = false
	end
	if data and data.BaseLoadout then
		resetEquipment(player)
		syncAttributes(player)
	else
		applyClass(player, Config.DefaultClass)
	end
	giveWeapons(player)
	task.defer(function()
		if isParticipant(player) and match.Phase ~= "Waiting" and match.Phase ~= "Ended" then
			-- Respawn tra un round e l'altro: torna al proprio spawn Duel,
			-- congelato se il countdown e ancora in corso.
			for index, participant in ipairs(match.Participants) do
				if participant == player then
					if data then
						data.Frozen = match.Phase == "Countdown"
					end
					teleport(player, world.DuelSpawns[index])
					updateSpeed(player)
				end
			end
		else
			teleport(player, world.LobbySpawn)
		end
	end)

	humanoid.Died:Connect(function()
		local root = character:FindFirstChild("HumanoidRootPart")
		if root then
			dropEquipment(player, root.Position)
		end
		local attackerId = character:GetAttribute("LastAttackerUserId")
		local attacker = attackerId and Players:GetPlayerByUserId(attackerId) or nil
		if attacker and attacker ~= player then
			local leaderstats = attacker:FindFirstChild("leaderstats")
			if leaderstats and leaderstats:FindFirstChild("Kills") then
				leaderstats.Kills.Value = leaderstats.Kills.Value + 1
			end
		end
		if match.Phase == "Round" and isParticipant(player) then
			endRound(opponentOf(player))
		end
	end)
end

Players.PlayerAdded:Connect(function(player)
	playerData[player] = {
		ClassName = Config.DefaultClass,
		IsCustom = false,
		BaseLoadout = cloneLoadout(Config.Classes[Config.DefaultClass].Loadout),
		Loadout = cloneLoadout(Config.Classes[Config.DefaultClass].Loadout),
		WeaponsState = {},
		ArmorPoints = 0,
		Medikits = 0,
		Food = 0,
		Stamina = Config.BaseStamina,
		Aiming = false,
		Frozen = false,
		LastDodgeAt = 0,
		UsingItem = false,
	}
	resetEquipment(player)

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player
	for _, statName in ipairs({ "Wins", "Rounds", "Kills" }) do
		local stat = Instance.new("IntValue")
		stat.Name = statName
		stat.Value = 0
		stat.Parent = leaderstats
	end

	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		onCharacterAdded(player, player.Character)
	end
	syncAttributes(player)
	task.delay(2, function()
		if player.Parent and match.Phase == "Waiting" then
			BannerRemote:FireClient(player, "banner.title", "banner.welcome")
		end
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	if isParticipant(player) and match.Phase ~= "Waiting" then
		match.ForfeitWinner = opponentOf(player)
	end
	playerData[player] = nil
end)

-- Stamina dalla velocita effettiva (niente tasto Sprint) -------------------
-- <= 12 stud/s: nessun consumo e rigenerazione; oltre: consumo crescente.
task.spawn(function()
	while true do
		task.wait(0.1)
		for player, data in pairs(playerData) do
			local _, humanoid, root = getCharacter(player)
			if humanoid and root and humanoid.Health > 0 then
				local weightKg = currentWeightKg(data)
				local movement = Config.GetMovement(weightKg)
				local velocity = root.AssemblyLinearVelocity
				local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
				local drain = Config.StaminaDrainForSpeed(speed, weightKg)
				if drain > 0 and data.Stamina > 0 then
					data.Stamina = math.max(0, data.Stamina - drain * 0.1)
					data.LastStaminaDrainAt = os.clock()
				elseif os.clock() - (data.LastStaminaDrainAt or 0) > 0.75 then
					data.Stamina = math.min(Config.BaseStamina,
						data.Stamina + movement.StaminaRegen * 0.1)
				end
				updateSpeed(player)
				syncAttributes(player)
			end
		end
	end
end)

-- Azioni del client ---------------------------------------------------------
local function validateCustomLoadout(custom)
	if typeof(custom) ~= "table" then
		return nil
	end
	local function inList(list, value)
		for _, entry in ipairs(list) do
			if entry == value then
				return true
			end
		end
		return false
	end
	if not inList(Config.PrimaryOrder, custom.Primary) then
		return nil
	end
	local secondary = custom.Secondary
	if secondary == "" then
		secondary = nil
	end
	if secondary ~= nil and not inList(Config.SecondaryOrder, secondary) then
		return nil
	end
	if not Config.ArmorTiers[custom.ArmorTier] then
		return nil
	end
	local function clampInt(value, minValue, maxValue)
		if typeof(value) ~= "number" then
			return nil
		end
		return math.clamp(math.floor(value), minValue, maxValue)
	end
	local medikits = clampInt(custom.Medikits, 0, Config.Items.Medikit.MaxCount)
	local food = clampInt(custom.Food, 0, Config.Items.Food.MaxCount)
	local primaryReserve = clampInt(custom.PrimaryReserve, 0,
		Config.Weapons[custom.Primary].MaxReserve)
	local secondaryReserve = secondary and clampInt(custom.SecondaryReserve, 0,
		Config.Weapons[secondary].MaxReserve) or 0
	if not medikits or not food or not primaryReserve or not secondaryReserve then
		return nil
	end
	local loadoutData = {
		Primary = custom.Primary,
		Secondary = secondary,
		ArmorTier = custom.ArmorTier,
		Medikits = medikits,
		Food = food,
		PrimaryReserve = primaryReserve,
		SecondaryReserve = secondaryReserve,
	}
	if Config.GetLoadoutWeightKg(loadoutData) > Config.InventoryCapacityKg + 0.001 then
		return nil -- oltre la capacita di inventario
	end
	return loadoutData
end

SelectClassRemote.OnServerEvent:Connect(function(player, className, custom)
	if typeof(className) ~= "string" or not Config.Classes[className] then
		return
	end
	if match.Phase == "Round" and isParticipant(player) then
		return -- niente cambio equipaggiamento a round in corso
	end
	if custom ~= nil then
		local validated = validateCustomLoadout(custom)
		if not validated then
			return
		end
		applyClass(player, className, validated)
	else
		applyClass(player, className)
	end
	giveWeapons(player)
end)

AimRemote.OnServerEvent:Connect(function(player, aiming)
	local data = playerData[player]
	if data then
		data.Aiming = aiming == true
		updateSpeed(player)
	end
end)

DodgeRemote.OnServerEvent:Connect(function(player, direction)
	local data = playerData[player]
	local _, humanoid, root = getCharacter(player)
	if not data or not humanoid or not root or humanoid.Health <= 0 or data.Frozen then
		return
	end
	if typeof(direction) ~= "Vector3" then
		return
	end
	local movement = Config.GetMovement(currentWeightKg(data))
	local now = os.clock()
	if now - data.LastDodgeAt < movement.DodgeCooldown then
		return
	end
	local cost = 25
	if data.Stamina < cost then
		return
	end
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 0.1 then
		flat = root.CFrame.LookVector
		flat = Vector3.new(flat.X, 0, flat.Z)
	end
	data.LastDodgeAt = now
	data.Stamina = data.Stamina - cost
	local power = movement.DodgePower
	root.AssemblyLinearVelocity = flat.Unit * power + Vector3.new(0, 6, 0)
	syncAttributes(player)
end)

local function getEquippedWeapon(player)
	local data = playerData[player]
	local character = player.Character
	if not data or not character then
		return nil, nil, nil, nil
	end
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("Tool") then
			local weaponId = child:GetAttribute("WeaponId")
			if weaponId and Config.Weapons[weaponId] and data.WeaponsState[weaponId] then
				return child, weaponId, Config.Weapons[weaponId], data.WeaponsState[weaponId]
			end
		end
	end
	return nil, nil, nil, nil
end

ReloadRemote.OnServerEvent:Connect(function(player)
	local data = playerData[player]
	local _, _, weapon, state = getEquippedWeapon(player)
	if not data or not weapon or not state or state.Reloading then
		return
	end
	if state.Ammo >= weapon.Magazine or state.Reserve <= 0 then
		return
	end
	state.Reloading = true
	syncAttributes(player)
	task.spawn(function()
		task.wait(weapon.ReloadSeconds)
		if playerData[player] == data and data.WeaponsState and state.Reloading then
			local needed = weapon.Magazine - state.Ammo
			local taken = math.min(needed, state.Reserve)
			state.Ammo = state.Ammo + taken
			state.Reserve = state.Reserve - taken
			state.Reloading = false
			syncAttributes(player)
			updateSpeed(player) -- le munizioni spostate non cambiano il peso, ma lo stato si
		end
	end)
end)

UseItemRemote.OnServerEvent:Connect(function(player, itemName)
	local data = playerData[player]
	local character, humanoid = getCharacter(player)
	if not data or not character or not humanoid or humanoid.Health <= 0 or data.UsingItem then
		return
	end
	if itemName == "Medikit" and data.Medikits > 0 and humanoid.Health < humanoid.MaxHealth then
		-- Medikit = salute. Non ripara l'armatura, uguale per tutte le classi.
		data.UsingItem = true
		data.Medikits = data.Medikits - 1
		syncAttributes(player)
		updateSpeed(player)
		task.spawn(function()
			task.wait(Config.Items.Medikit.UseSeconds)
			data.UsingItem = false
			if humanoid.Parent and humanoid.Health > 0 then
				humanoid.Health = math.min(humanoid.MaxHealth,
					humanoid.Health + Config.Items.Medikit.Heal)
			end
			syncAttributes(player)
		end)
	elseif itemName == "Food" and data.Food > 0 then
		-- Food = energia per velocita e schivate, non salute.
		data.UsingItem = true
		data.Food = data.Food - 1
		syncAttributes(player)
		updateSpeed(player)
		task.spawn(function()
			task.wait(Config.Items.Food.UseSeconds)
			data.UsingItem = false
			data.Stamina = math.min(Config.BaseStamina,
				data.Stamina + Config.Items.Food.Energy)
			syncAttributes(player)
		end)
	end
end)

ShootRemote.OnServerEvent:Connect(function(player, targetPosition)
	local data = playerData[player]
	local character, humanoid = getCharacter(player)
	if not data or not character or not humanoid or humanoid.Health <= 0 or data.Frozen then
		return
	end
	if typeof(targetPosition) ~= "Vector3" then
		return
	end
	local tool, weaponId, weapon, state = getEquippedWeapon(player)
	local head = character:FindFirstChild("Head")
	if not tool or not weapon or not state or not head then
		return
	end
	local now = os.clock()
	if now - state.LastShotAt < weapon.FireCooldown or state.Reloading then
		return
	end
	if state.Ammo <= 0 then
		HitMarkerRemote:FireClient(player, 0, false, true)
		return
	end

	state.LastShotAt = now
	state.Ammo = state.Ammo - 1
	syncAttributes(player)
	updateSpeed(player) -- sparare alleggerisce: le munizioni pesano

	local origin = head.Position
	local toTarget = targetPosition - origin
	if toTarget.Magnitude < 1 then
		return
	end
	local direction = toTarget.Unit
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { character, lootFolder }
	rayParams.IgnoreWater = true

	local result = Workspace:Raycast(origin + direction * 2, direction * weapon.Range, rayParams)
	local endPosition = result and result.Position or (origin + direction * weapon.Range)

	local handle = tool:FindFirstChild("Handle")
	local muzzle = handle and (handle.Position + Vector3.new(0, 0.5, 0)) or origin
	local class = Config.Classes[data.ClassName]
	TracerRemote:FireAllClients(muzzle, endPosition, class.Color, weaponId, player.UserId)

	if not result then
		return
	end

	local hitModel = result.Instance:FindFirstAncestorOfClass("Model")
	local hitHumanoid = hitModel and hitModel:FindFirstChildOfClass("Humanoid") or nil
	if not hitHumanoid or hitHumanoid.Health <= 0 then
		return
	end

	local victim = Players:GetPlayerFromCharacter(hitModel)
	-- In Duel si puo colpire solo l'avversario; in lobby solo i bersagli.
	if victim then
		if match.Phase ~= "Round" or not isParticipant(player) or victim ~= opponentOf(player) then
			return
		end
	elseif hitModel.Name ~= "PracticeTarget" then
		return
	end

	local distance = (result.Position - origin).Magnitude
	local falloff = 1
	if distance > weapon.FalloffStart then
		local alpha = math.clamp(
			(distance - weapon.FalloffStart) / (weapon.FalloffEnd - weapon.FalloffStart),
			0, 1)
		falloff = 1 - alpha * (1 - weapon.MinDamageFactor)
	end

	-- Danno dall'arma soltanto: nessun moltiplicatore di classe.
	local damage = weapon.Damage * falloff
	local isHeadshot = result.Instance.Name == "Head"
	if isHeadshot then
		damage = damage * weapon.HeadshotMultiplier
	end

	local healthDamage = damage
	if victim then
		local victimData = playerData[victim]
		if victimData and victimData.ArmorPoints > 0 then
			-- Armatura separata: assorbe una quota del danno e si deteriora.
			local armor = Config.ArmorTiers[victimData.Loadout.ArmorTier]
			local absorbed = math.min(victimData.ArmorPoints, damage * armor.Absorb)
			victimData.ArmorPoints = victimData.ArmorPoints - absorbed
			healthDamage = damage - absorbed
			syncAttributes(victim)
			updateSpeed(victim)
		end
		hitModel:SetAttribute("LastAttackerUserId", player.UserId)
	end

	local shownDamage = math.floor(damage + 0.5)
	local willKill = healthDamage >= hitHumanoid.Health
	hitHumanoid:TakeDamage(healthDamage)
	HitMarkerRemote:FireClient(player, shownDamage, isHeadshot, false, willKill)
end)

print("[PROJECT BOB] Server pronto: Duel, 5 classi da equipaggiamento, peso in kg, drop e raccolta attivi.")
