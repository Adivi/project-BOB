-- PROJECT BOB - server del prototipo Duel
-- Autoritativo: danni, munizioni, peso, stamina e match vivono sul server.
-- Il client invia solo intenzioni (sparare verso un punto, ricaricare, ecc.).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local PathfindingService = game:GetService("PathfindingService")
local DataStoreService = game:GetService("DataStoreService")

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
local SquadJamStateRemote = makeRemote("SquadJamState")
local SquadJamSkipRemote = makeRemote("SquadJamSkip")
local SquadJamReviveRemote = makeRemote("SquadJamRevive")
local SquadJamToastRemote = makeRemote("SquadJamToast")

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

-- SQUAD JAM ------------------------------------------------------------------
-- 6 squadre da 4: umani in coda dal pad in lobby, BOT a riempire.
-- Punteggio squadra (mai negativo): colpito +10, kill +50, one shot +100,
-- rianimazione +30, team kill -30, respawn 50/100/150... a carico squadra.
local SJ = Config.SquadJam
local squad = {
	Phase = "Idle", -- Idle | Queue | Playing | Ended
	Teams = {},
	QueueEndsAt = 0,
	EndsAt = 0,
}
local squadMembersByPlayer = {}
local squadMembersByModel = {}
local squadEmitNoise -- assegnata dal motore BOT (rumori spari)
local squadBotOnDamaged -- assegnata dal motore BOT (allerta da colpo subito)

local function squadResetTeams()
	squad.Teams = {}
	for teamIndex = 1, SJ.TeamCount do
		squad.Teams[teamIndex] = { Points = 0, Spawn = nil, Members = {}, Intel = {}, FocusTarget = nil, FocusUntil = 0, LastPingAt = 0 }
	end
end
squadResetTeams()

local function squadMemberName(member)
	return member.Name
end

local function squadToast(teamIndex, key, params)
	for _, member in ipairs(squad.Teams[teamIndex].Members) do
		if member.Kind == "Player" and member.Player.Parent then
			SquadJamToastRemote:FireClient(member.Player, key, params)
		end
	end
end

local function squadAddPoints(teamIndex, delta, toastKey, toastParams)
	local team = squad.Teams[teamIndex]
	team.Points = math.max(0, team.Points + delta) -- mai negativo
	if toastKey then
		squadToast(teamIndex, toastKey, toastParams)
	end
end

local squadSnapshot -- assegnata sotto
local function squadBroadcast()
	if squadSnapshot then
		SquadJamStateRemote:FireAllClients(squadSnapshot())
	end
end

squadSnapshot = function()
	local snapshot = {
		Phase = squad.Phase,
		TimeLeft = 0,
		Teams = {},
	}
	if squad.Phase == "Queue" then
		snapshot.TimeLeft = math.max(0, math.ceil(squad.QueueEndsAt - os.clock()))
	elseif squad.Phase == "Playing" then
		snapshot.TimeLeft = math.max(0, math.ceil(squad.EndsAt - os.clock()))
	end
	local queued, skipped = 0, 0
	for teamIndex, team in ipairs(squad.Teams) do
		local members = {}
		for _, member in ipairs(team.Members) do
			if member.Kind == "Player" and squad.Phase == "Queue" then
				queued = queued + 1
				if member.Skip then
					skipped = skipped + 1
				end
			end
			table.insert(members, {
				Name = squadMemberName(member),
				PlayerUserId = member.Kind == "Player"
					and member.Player.UserId or 0,
				State = member.State,
				IsBot = member.Kind == "Bot",
				Subtitle = member.Subtitle or "",
				StatsText = member.StatsText or "",
				RespawnCost = SJ.RespawnBaseCost * (member.RespawnCount + 1),
			})
		end
		snapshot.Teams[teamIndex] = { Points = team.Points, Members = members }
	end
	snapshot.Queued = queued
	snapshot.Skipped = skipped
	return snapshot
end

local function squadMemberHumanoid(member)
	if member.Kind == "Player" then
		local _, humanoid, root = getCharacter(member.Player)
		return humanoid, root
	end
	if member.Model and member.Model.Parent then
		return member.Model:FindFirstChildOfClass("Humanoid"),
			member.Model:FindFirstChild("HumanoidRootPart")
	end
	return nil, nil
end

local function squadMemberPosition(member)
	local _, root = squadMemberHumanoid(member)
	return root and root.Position or nil
end

-- BOT: rig semplice costruito da codice, colore squadra, arma visibile.
local function squadCreateBotModel(member, position)
	local teamColor = SJ.TeamColors[member.Team]
	local model = Instance.new("Model")
	model.Name = member.Name

	local function rigPart(name, size, offset, color)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = CFrame.new(position + offset)
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.Anchored = false
		part.CanCollide = false
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = model
		return part
	end

	local root = rigPart("HumanoidRootPart", Vector3.new(2, 2, 1),
		Vector3.new(0, 3, 0), teamColor)
	root.Transparency = 1
	local torso = rigPart("Torso", Vector3.new(2, 2, 1),
		Vector3.new(0, 3, 0), teamColor)
	rigPart("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 4.7, 0),
		Color3.fromRGB(245, 205, 150))
	rigPart("Left Arm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 3, 0), teamColor)
	rigPart("Right Arm", Vector3.new(1, 2, 1), Vector3.new(1.5, 3, 0), teamColor)
	rigPart("Left Leg", Vector3.new(1, 2, 1), Vector3.new(-0.5, 1, 0),
		Color3.fromRGB(52, 56, 66))
	rigPart("Right Leg", Vector3.new(1, 2, 1), Vector3.new(0.5, 1, 0),
		Color3.fromRGB(52, 56, 66))
	for _, part in ipairs(model:GetChildren()) do
		if part ~= root then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = part
			weld.Parent = part
		end
	end

	-- Arma visibile: parti del Tool saldate al torso, in avanti.
	local weaponId = Config.Classes[member.ClassName].Loadout.Primary
	local tool = WeaponFactory.CreateWeapon(weaponId, Config.Weapons[weaponId])
	local handle = tool:FindFirstChild("Handle")
	for _, part in ipairs(tool:GetChildren()) do
		if part:IsA("BasePart") and handle then
			part.CFrame = CFrame.new(position + Vector3.new(0.7, 3.4, -1.2))
				* (handle.CFrame:Inverse() * part.CFrame)
			part.Parent = model
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = torso
			weld.Part1 = part
			weld.Parent = part
		end
	end
	tool:Destroy()

	local humanoid = Instance.new("Humanoid")
	humanoid.MaxHealth = Config.BaseHealth
	humanoid.Health = Config.BaseHealth
	humanoid.WalkSpeed = 8 -- parte da StartSpeed, accelera col peso
	humanoid.HipHeight = 2
	humanoid.DisplayName = member.Name
	humanoid.Parent = model

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(200, 44)
	billboard.StudsOffset = Vector3.new(0, 3.4, 0)
	billboard.MaxDistance = 140
	billboard.Parent = root
	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.fromScale(1, 1)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextSize = 15
	nameLabel.TextColor3 = teamColor
	nameLabel.TextStrokeTransparency = 0.4
	nameLabel.Text = member.Name .. "\n" .. (member.Subtitle or "")
	nameLabel.Parent = billboard

	model.PrimaryPart = root
	model.Parent = Workspace
	root:SetNetworkOwner(nil)
	member.Model = model
	squadMembersByModel[model] = member
	return model
end

-- Profili BOT persistenti: stesso callsign = stessa classe/personalita/
-- livello a ogni partita. Statistiche cumulative in memoria di sessione,
-- salvate su DataStore se disponibile (pcall: in Studio puo mancare).
local botProfileStats = {}
local botStatsStore = nil
pcall(function()
	botStatsStore = DataStoreService:GetDataStore("PROJECTBOB_BotProfiles_v1")
end)
if botStatsStore then
	task.spawn(function()
		local ok, saved = pcall(function()
			return botStatsStore:GetAsync("profiles")
		end)
		if ok and typeof(saved) == "table" then
			for name, stats in pairs(saved) do
				if typeof(stats) == "table" then
					botProfileStats[name] = stats
				end
			end
		end
	end)
end
local function squadBotStatsFor(name)
	if not botProfileStats[name] then
		botProfileStats[name] = { Matches = 0, Kills = 0, Deaths = 0,
			Shots = 0, Hits = 0, Revives = 0, Points = 0 }
	end
	return botProfileStats[name]
end
local function squadSaveBotStats()
	if not botStatsStore then
		return
	end
	task.spawn(function()
		pcall(function()
			botStatsStore:SetAsync("profiles", botProfileStats)
		end)
	end)
end
local function squadBotSubtitle(member)
	local botCfg = SJ.Bot
	local personality = botCfg and botCfg.Personalities[member.Personality]
	local difficulty = botCfg and botCfg.Difficulties[member.Difficulty]
	return Config.Classes[member.ClassName].DisplayName
		.. " \194\183 " .. (personality and personality.Label or member.Personality or "")
		.. " \194\183 " .. (difficulty and difficulty.Label or member.Difficulty or "")
end
local function squadBotStatsText(member)
	local stats = member.ProfileStats
	if not stats then
		return ""
	end
	return string.format("K%d/D%d \194\183 %d pts", stats.Kills, stats.Deaths, stats.Points)
end

local function squadResetMemberGear(member)
	local class = Config.Classes[member.ClassName]
	local loadoutData = cloneLoadout(class.Loadout)
	if member.Variant then
		for key, value in pairs(member.Variant) do
			loadoutData[key] = value
		end
	end
	member.Loadout = loadoutData
	member.WeaponsState = {}
	for _, weaponId in ipairs({ loadoutData.Primary, loadoutData.Secondary }) do
		if weaponId and Config.Weapons[weaponId] then
			local reserve = weaponId == loadoutData.Primary
				and loadoutData.PrimaryReserve or loadoutData.SecondaryReserve
			member.WeaponsState[weaponId] = {
				Ammo = Config.Weapons[weaponId].Magazine,
				Reserve = reserve or Config.Weapons[weaponId].DefaultReserve,
				Reloading = false, ReloadEndsAt = 0, LastShotAt = 0,
			}
		end
	end
	local armor = Config.ArmorTiers[loadoutData.ArmorTier]
	member.ArmorPoints = armor and armor.Points or 0
	member.ArmorTier = loadoutData.ArmorTier
	member.WeaponId = loadoutData.Primary
	member.Medikits = loadoutData.Medikits or 0
	member.Food = loadoutData.Food or 0
	member.Stamina = Config.BaseStamina
	member.LastShotAt = 0
	member.State = "Alive"
	member.DownedHealth = 0
	member.LastAttacker = nil
	member.ReviveProgress = 0
	member.Subtitle = squadBotSubtitle(member)
	member.StatsText = squadBotStatsText(member)
	-- Stato AI: percezione/memoria/stato macchina. Nessuna conoscenza
	-- automatica dei nemici: solo contatti visti/uditi/comunicati.
	member.AI = {
		State = "Patrol", CurrentSpeed = 8, Memory = {}, Noise = nil,
		Target = nil, TargetPos = nil, TargetSeenAt = 0, EngageReadyAt = 0,
		Destination = nil, Waypoints = nil, WaypointIndex = 1,
		PathToken = 0, PathDest = nil, PathAt = 0,
		NextPerceiveAt = os.clock() + math.random() * 0.25,
		NextDecideAt = os.clock() + math.random() * 0.6,
		BurstLeft = 0, BurstPauseUntil = 0, Channel = nil, ChannelEndsAt = 0,
		CoverPos = nil, CoverUntil = 0, PeekUntil = 0, LastCoverAt = 0,
		SearchPoints = nil, SearchIndex = 1, ObjectiveIndex = math.random(1, 6),
		Anchor = nil, LastHurtAt = 0, LastStaminaDrainAt = 0,
		LastProgressPos = nil, LastProgressAt = os.clock(), ShareCooldownUntil = 0,
		StrafeDir = 1, StrafeUntil = 0,
	}
end

local function squadFormationOffset(index)
	local offsets = {
		Vector3.new(0, 0, 0), Vector3.new(6, 0, 4),
		Vector3.new(-6, 0, 4), Vector3.new(0, 0, 9),
	}
	return offsets[((index - 1) % #offsets) + 1]
end

local squadEliminate -- dichiarazione anticipata
local function squadDownMember(member, attacker)
	member.State = "Downed"
	member.DownedHealth = SJ.DownedHealth
	member.DownedUntil = os.clock() + SJ.BleedoutSeconds
	member.LastAttacker = attacker
	local humanoid = squadMemberHumanoid(member)
	if humanoid then
		humanoid.Health = 1
		humanoid.WalkSpeed = 0
	end
	if member.Kind == "Player" then
		local data = playerData[member.Player]
		if data then
			data.Frozen = true
			updateSpeed(member.Player)
		end
	end
	squadBroadcast()
end

squadEliminate = function(member, attacker, oneShot)
	if member.State == "Eliminated" then
		return
	end
	member.State = "Eliminated"
	member.RespawnAt = os.clock() + SJ.RespawnDelaySeconds
	if member.ProfileStats then
		member.ProfileStats.Deaths = member.ProfileStats.Deaths + 1
	end
	if attacker and attacker ~= member and attacker.Team ~= member.Team
		and attacker.ProfileStats then
		attacker.ProfileStats.Kills = attacker.ProfileStats.Kills + 1
		attacker.ProfileStats.Points = attacker.ProfileStats.Points
			+ (oneShot and SJ.PointsOneShotKill or SJ.PointsKill)
	end
	-- Punteggio eliminazione.
	if attacker and attacker ~= member then
		if attacker.Team == member.Team then
			squadAddPoints(member.Team, SJ.PointsTeamKill,
				"squad.toast_teamkill", { points = SJ.PointsTeamKill })
		elseif oneShot then
			squadAddPoints(attacker.Team, SJ.PointsOneShotKill,
				"squad.toast_oneshot", { points = SJ.PointsOneShotKill })
		else
			squadAddPoints(attacker.Team, SJ.PointsKill,
				"squad.toast_kill", { points = SJ.PointsKill })
		end
		local leaderstats = attacker.Kind == "Player"
			and attacker.Player:FindFirstChild("leaderstats") or nil
		if leaderstats and leaderstats:FindFirstChild("Kills")
			and attacker.Team ~= member.Team then
			leaderstats.Kills.Value = leaderstats.Kills.Value + 1
		end
	end
	-- Niente drop in Squad Jam: equipaggiamento ripristinato al respawn.
	if member.Kind == "Bot" then
		if member.Model then
			squadMembersByModel[member.Model] = nil
			member.Model:Destroy()
			member.Model = nil
		end
	else
		local data = playerData[member.Player]
		if data then
			data.Frozen = true
			updateSpeed(member.Player)
		end
		removeWeaponTools(member.Player)
		healFull(member.Player)
		teleport(member.Player, world.LobbySpawn)
	end
	squadBroadcast()
end

-- Danno Squad Jam: fuoco amico pieno, armatura separata, stato a terra,
-- one shot da salute piena salta l'a-terra. Ritorna true se a segno.
local function squadApplyDamage(attacker, victim, damage)
	if squad.Phase ~= "Playing" or not victim
		or victim.State == "Eliminated" then
		return false
	end
	local humanoid = squadMemberHumanoid(victim)
	if not humanoid then
		return false
	end
	local sameTeam = attacker and attacker.Team == victim.Team

	if victim.State == "Downed" then
		victim.DownedHealth = victim.DownedHealth - damage
		if victim.DownedHealth <= 0 then
			squadEliminate(victim, attacker or victim.LastAttacker, false)
		end
		return true
	end

	-- Armatura: giocatore da playerData, BOT dal member.
	local armorPoints, armorTier
	if victim.Kind == "Player" then
		local data = playerData[victim.Player]
		armorPoints = data and data.ArmorPoints or 0
		armorTier = data and data.Loadout.ArmorTier or "None"
	else
		armorPoints = victim.ArmorPoints or 0
		armorTier = victim.ArmorTier or "None"
	end
	local healthDamage = damage
	if armorPoints > 0 then
		local armor = Config.ArmorTiers[armorTier]
		local absorbed = math.min(armorPoints, damage * (armor and armor.Absorb or 0))
		healthDamage = damage - absorbed
		if victim.Kind == "Player" then
			local data = playerData[victim.Player]
			if data then
				data.ArmorPoints = data.ArmorPoints - absorbed
				syncAttributes(victim.Player)
				updateSpeed(victim.Player)
			end
		else
			victim.ArmorPoints = victim.ArmorPoints - absorbed
		end
	end

	if attacker and not sameTeam and attacker ~= victim then
		if attacker.ProfileStats then
			attacker.ProfileStats.Hits = attacker.ProfileStats.Hits + 1
			attacker.ProfileStats.Points = attacker.ProfileStats.Points + SJ.PointsHit
		end
		squadAddPoints(attacker.Team, SJ.PointsHit,
			"squad.toast_hit", { points = SJ.PointsHit })
	end
	victim.LastAttacker = attacker
	if squadBotOnDamaged then
		squadBotOnDamaged(victim, attacker)
	end

	if healthDamage >= humanoid.Health then
		local wasFull = humanoid.Health >= humanoid.MaxHealth - 0.01
		if wasFull then
			squadEliminate(victim, attacker, true) -- ONE SHOT
		else
			squadDownMember(victim, attacker)
		end
	else
		humanoid:TakeDamage(healthDamage)
	end
	squadBroadcast()
	return true
end

local function squadRevive(reviver, victim)
	if victim.State ~= "Downed" then
		return
	end
	victim.State = "Alive"
	victim.DownedHealth = 0
	victim.ReviveProgress = 0
	local humanoid = squadMemberHumanoid(victim)
	if humanoid then
		humanoid.Health = SJ.ReviveHealth
	end
	if victim.Kind == "Player" then
		local data = playerData[victim.Player]
		if data then
			data.Frozen = false
			updateSpeed(victim.Player)
		end
	end
	if reviver and reviver.Team == victim.Team and reviver ~= victim then
		if reviver.ProfileStats then
			reviver.ProfileStats.Revives = reviver.ProfileStats.Revives + 1
			reviver.ProfileStats.Points = reviver.ProfileStats.Points + SJ.PointsRevive
		end
		squadAddPoints(reviver.Team, SJ.PointsRevive,
			"squad.toast_revive", { points = SJ.PointsRevive })
	end
	squadBroadcast()
end

local function squadRespawnMember(member)
	local team = squad.Teams[member.Team]
	local index = 1
	for i, other in ipairs(team.Members) do
		if other == member then
			index = i
		end
	end
	local spawnCFrame = CFrame.new(team.Spawn + squadFormationOffset(index)
		+ Vector3.new(0, 2, 0))
	if member.Kind == "Bot" then
		squadResetMemberGear(member)
		squadCreateBotModel(member, team.Spawn + squadFormationOffset(index))
	else
		local data = playerData[member.Player]
		member.State = "Alive"
		member.DownedHealth = 0
		member.LastAttacker = nil
		if data then
			data.Frozen = false
		end
		healFull(member.Player)
		refillLoadout(member.Player)
		giveWeapons(member.Player)
		teleport(member.Player, spawnCFrame)
		updateSpeed(member.Player)
		syncAttributes(member.Player)
	end
	squadBroadcast()
end

local function squadEndMatch()
	if squad.Phase ~= "Playing" then
		return
	end
	squad.Phase = "Ended"
	for _, team in ipairs(squad.Teams) do
		for _, member in ipairs(team.Members) do
			member.StatsText = squadBotStatsText(member)
		end
	end
	squadSaveBotStats()
	local bestTeam, bestPoints, tied = nil, -1, false
	for teamIndex, team in ipairs(squad.Teams) do
		if team.Points > bestPoints then
			bestTeam, bestPoints, tied = teamIndex, team.Points, false
		elseif team.Points == bestPoints then
			tied = true
		end
	end
	if tied then
		banner("banner.squad_draw", "banner.returning_lobby")
	else
		banner("banner.squad_win", "banner.returning_lobby", { team = bestTeam })
	end
	squadBroadcast()
	task.wait(10)
	for _, team in ipairs(squad.Teams) do
		for _, member in ipairs(team.Members) do
			if member.Kind == "Bot" then
				if member.Model then
					squadMembersByModel[member.Model] = nil
					member.Model:Destroy()
					member.Model = nil
				end
			elseif member.Player.Parent then
				local data = playerData[member.Player]
				if data then
					data.Frozen = false
				end
				member.Player:SetAttribute("SquadTeam", 0)
				healFull(member.Player)
				refillLoadout(member.Player)
				giveWeapons(member.Player)
				teleport(member.Player, world.LobbySpawn)
				updateSpeed(member.Player)
				syncAttributes(member.Player)
			end
		end
	end
	squadMembersByPlayer = {}
	squadMembersByModel = {}
	squadResetTeams()
	squad.Phase = "Idle"
	squadBroadcast()
	banner("banner.title", "banner.waiting")
end

local function squadStartMatch()
	if squad.Phase ~= "Queue" then
		return
	end
	squad.Phase = "Playing"
	squad.EndsAt = os.clock() + SJ.MatchSeconds
	-- Spawn casuali senza ripetizioni tra i punti della mappa.
	local spawnPool = {}
	for _, spawn in ipairs(world.SquadJamSpawns) do
		table.insert(spawnPool, spawn)
	end
	for i = #spawnPool, 2, -1 do
		local j = math.random(1, i)
		spawnPool[i], spawnPool[j] = spawnPool[j], spawnPool[i]
	end
	-- Pesca profili dal roster senza duplicati, distribuendo i livelli
	-- forti tra le squadre (niente squadra tutta Elite).
	local botCfg = SJ.Bot
	local profilePool = {}
	for _, profile in ipairs(botCfg.Profiles) do
		table.insert(profilePool, profile)
	end
	for i = #profilePool, 2, -1 do
		local j = math.random(1, i)
		profilePool[i], profilePool[j] = profilePool[j], profilePool[i]
	end
	local difficultyRank = { Rookie = 1, Soldier = 2, Veteran = 3, Elite = 4 }
	table.sort(profilePool, function(a, b)
		return (difficultyRank[a.Difficulty] or 2) > (difficultyRank[b.Difficulty] or 2)
	end)
	local teamStrength = {}
	for teamIndex = 1, SJ.TeamCount do
		teamStrength[teamIndex] = 0
	end
	for _, profile in ipairs(profilePool) do
		local bestTeam, bestStrength = nil, math.huge
		for teamIndex, team in ipairs(squad.Teams) do
			if #team.Members < SJ.TeamSize
				and teamStrength[teamIndex] < bestStrength then
				bestTeam, bestStrength = teamIndex, teamStrength[teamIndex]
			end
		end
		if not bestTeam then
			break
		end
		local difficulty = profile.Difficulty
		if botCfg.ForceDifficulty ~= "" and botCfg.Difficulties[botCfg.ForceDifficulty] then
			difficulty = botCfg.ForceDifficulty
		end
		local bot = {
			Kind = "Bot", Name = profile.Name, Team = bestTeam,
			ClassName = profile.ClassName, Personality = profile.Personality,
			Difficulty = difficulty, Variant = profile.Variant,
			State = "Alive", RespawnCount = 0, Skip = false,
			ProfileStats = squadBotStatsFor(profile.Name),
		}
		bot.ProfileStats.Matches = bot.ProfileStats.Matches + 1
		teamStrength[bestTeam] = teamStrength[bestTeam]
			+ (difficultyRank[difficulty] or 2)
		table.insert(squad.Teams[bestTeam].Members, bot)
	end
	for teamIndex, team in ipairs(squad.Teams) do
		team.Points = 0
		team.Spawn = spawnPool[teamIndex]
		-- I BOT sono assegnati sotto dal roster profili, bilanciati.
		for index, member in ipairs(team.Members) do
			member.RespawnCount = 0
			if member.Kind == "Bot" then
				squadResetMemberGear(member)
				squadCreateBotModel(member,
					team.Spawn + squadFormationOffset(index))
			else
				member.State = "Alive"
				member.DownedHealth = 0
				member.LastAttacker = nil
				local data = playerData[member.Player]
				if data then
					data.Frozen = false
				end
				healFull(member.Player)
				refillLoadout(member.Player)
				giveWeapons(member.Player)
				teleport(member.Player, CFrame.new(
					team.Spawn + squadFormationOffset(index) + Vector3.new(0, 2, 0)))
				updateSpeed(member.Player)
				syncAttributes(member.Player)
			end
		end
	end
	banner("banner.squad_start", "")
	squadBroadcast()
end

local function squadJoinQueue(player)
	if squad.Phase ~= "Idle" and squad.Phase ~= "Queue" then
		return
	end
	if squadMembersByPlayer[player] or isParticipant(player) then
		return
	end
	local data = playerData[player]
	if not data then
		return
	end
	for teamIndex, team in ipairs(squad.Teams) do
		if #team.Members < SJ.TeamSize then
			local member = {
				Kind = "Player",
				Player = player,
				Name = player.DisplayName,
				Team = teamIndex,
				ClassName = data.ClassName,
				State = "Alive",
				RespawnCount = 0,
				Skip = false,
			}
			table.insert(team.Members, member)
			squadMembersByPlayer[player] = member
			player:SetAttribute("SquadTeam", teamIndex)
			data.Frozen = true
			healFull(player)
			teleport(player, world.SquadJamSlots[teamIndex][#team.Members])
			updateSpeed(player)
			if squad.Phase == "Idle" then
				squad.Phase = "Queue"
				squad.QueueEndsAt = os.clock() + SJ.QueueSeconds
				banner("banner.squad_queue", "banner.get_ready")
			end
			squadBroadcast()
			return
		end
	end
end

local padDebounce = {}
if world.SquadJamPad then
	world.SquadJamPad.Touched:Connect(function(hit)
		local character = hit:FindFirstAncestorOfClass("Model")
		local player = character and Players:GetPlayerFromCharacter(character)
		if not player then
			return
		end
		local now = os.clock()
		if padDebounce[player] and now - padDebounce[player] < 1 then
			return
		end
		padDebounce[player] = now
		squadJoinQueue(player)
	end)
end

SquadJamSkipRemote.OnServerEvent:Connect(function(player)
	local member = squadMembersByPlayer[player]
	if not member or squad.Phase ~= "Queue" then
		return
	end
	member.Skip = true
	local queued, skipped = 0, 0
	for _, team in ipairs(squad.Teams) do
		for _, other in ipairs(team.Members) do
			if other.Kind == "Player" then
				queued = queued + 1
				if other.Skip then
					skipped = skipped + 1
				end
			end
		end
	end
	if queued > 0 and skipped >= queued then
		squadStartMatch()
	else
		squadBroadcast()
	end
end)

-- Rianimazione umana: tieni premuto E vicino a un compagno a terra.
local reviveHeld = {}
SquadJamReviveRemote.OnServerEvent:Connect(function(player, held)
	reviveHeld[player] = held == true
end)

-- Loop principale Squad Jam: timer coda/partita, bleedout, revive,
-- respawn a pagamento, fine anticipata.
task.spawn(function()
	local lastBroadcast = 0
	while true do
		task.wait(0.25)
		local now = os.clock()
		if squad.Phase == "Queue" then
			local queued = 0
			for _, team in ipairs(squad.Teams) do
				for _, member in ipairs(team.Members) do
					if member.Kind == "Player" then
						queued = queued + 1
					end
				end
			end
			if queued == 0 then
				squadResetTeams()
				squadMembersByPlayer = {}
				squad.Phase = "Idle"
				squadBroadcast()
			elseif now >= squad.QueueEndsAt then
				squadStartMatch()
			end
		elseif squad.Phase == "Playing" then
			local activeTeams = 0
			for teamIndex, team in ipairs(squad.Teams) do
				local teamActive = false
				for _, member in ipairs(team.Members) do
					if member.State == "Alive" or member.State == "Downed" then
						teamActive = true
					end
					if member.State == "Downed" and now >= (member.DownedUntil or 0) then
						squadEliminate(member, member.LastAttacker, false)
					end
					if member.State == "Eliminated"
						and now >= (member.RespawnAt or 0) then
						local cost = SJ.RespawnBaseCost * (member.RespawnCount + 1)
						if team.Points >= cost then
							team.Points = team.Points - cost
							member.RespawnCount = member.RespawnCount + 1
							squadToast(teamIndex, "squad.toast_respawn",
								{ cost = cost })
							squadRespawnMember(member)
							teamActive = true
						end
						-- Punti insufficienti: resta eliminato, ricontrolla
						-- ogni giro se la squadra guadagna punti.
					end
				end
				if teamActive then
					activeTeams = activeTeams + 1
				end
			end
			-- Revive umano in corso (E tenuto premuto).
			for player, held in pairs(reviveHeld) do
				if held then
					local member = squadMembersByPlayer[player]
					if member and member.State == "Alive" then
						local myPosition = squadMemberPosition(member)
						for _, teammate in ipairs(squad.Teams[member.Team].Members) do
							if teammate.State == "Downed" and myPosition then
								local targetPosition = squadMemberPosition(teammate)
								if targetPosition
									and (targetPosition - myPosition).Magnitude <= SJ.ReviveRange then
									teammate.ReviveProgress =
										(teammate.ReviveProgress or 0) + 0.25
									if teammate.ReviveProgress >= SJ.ReviveSeconds then
										squadRevive(member, teammate)
									end
								end
							end
						end
					end
				end
			end
			if now >= squad.EndsAt or activeTeams <= 1 then
				squadEndMatch()
			end
		end
		if squad.Phase ~= "Idle" and now - lastBroadcast >= 1 then
			lastBroadcast = now
			squadBroadcast()
		end
	end
end)

-- ============================================================================
-- MOTORE BOT (riusabile: funzioni non legate alla sola Squad Jam dove
-- ragionevole, per predisporre l'integrazione in altre modalita).
-- REGOLA FONDAMENTALE: un BOT ha le stesse limitazioni fisiche e di
-- equipaggiamento di un umano. Niente velocita maggiorata, munizioni
-- infinite, mira perfetta o conoscenza delle posizioni avversarie:
-- l'efficacia viene solo dalla qualita delle decisioni (Utility AI).
-- Cinque capacita: percezione, movimento, combattimento, sopravvivenza,
-- cooperazione. Personalita e difficolta sono pesi/parametri decisionali.
-- ============================================================================
local BOT = SJ.Bot
local botObjectives = {
	Vector3.new(0, 4, 0), Vector3.new(-180, 4, -300),
	Vector3.new(300, 4, -60), Vector3.new(-320, 4, 120),
	Vector3.new(120, 4, 330), Vector3.new(-60, 4, -430),
}

local function botPersonality(bot)
	return BOT.Personalities[bot.Personality] or BOT.Personalities.Cooperative
end
local function botDifficulty(bot)
	return BOT.Difficulties[bot.Difficulty] or BOT.Difficulties.Soldier
end
local function botThreshold(value, fallback)
	if not value then
		return fallback
	end
	return value > 1 and value / 100 or value
end
local function botWeightKg(bot)
	local definition = {
		Primary = bot.Loadout.Primary, Secondary = bot.Loadout.Secondary,
		ArmorTier = bot.Loadout.ArmorTier,
		Medikits = bot.Medikits, Food = bot.Food,
	}
	return Config.GetLoadoutWeightKg(definition, bot.WeaponsState)
end
local function botWeaponState(bot)
	return bot.WeaponsState[bot.WeaponId], Config.Weapons[bot.WeaponId]
end
local function flatDirection(fromPos, toPos)
	local delta = Vector3.new(toPos.X - fromPos.X, 0, toPos.Z - fromPos.Z)
	if delta.Magnitude < 0.01 then
		return Vector3.zero, 0
	end
	return delta.Unit, delta.Magnitude
end

-- Linea di vista: bloccata da edifici/rocce/alberi, libera se il primo
-- impatto e un personaggio (bersaglio o altro membro) o niente.
local function botLineOfSight(fromPos, toPos, excludeModel)
	local delta = toPos - fromPos
	if delta.Magnitude < 0.1 then
		return true
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { excludeModel, lootFolder }
	params.IgnoreWater = true
	local result = Workspace:Raycast(fromPos, delta, params)
	if not result then
		return true
	end
	local hitModel = result.Instance:FindFirstAncestorOfClass("Model")
	if hitModel and (squadMembersByModel[hitModel]
		or Players:GetPlayerFromCharacter(hitModel)) then
		return true
	end
	return (result.Position - toPos).Magnitude <= 3
end

local function compassDirection(fromPos, toPos)
	local delta = toPos - fromPos
	local angle = math.deg(math.atan2(delta.X, -delta.Z))
	local names = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
	local index = math.floor(((angle + 360) % 360) / 45 + 0.5) % 8 + 1
	return names[index]
end

-- Cooperazione: intel di squadra (posizione approssimata + eta, mai esatta
-- istantanea per chi non ha visto) e ping HUD agli umani della squadra.
local function botShareIntel(bot, enemy, position, kind)
	local team = squad.Teams[bot.Team]
	local difficulty = botDifficulty(bot)
	local error = kind == "Visual" and difficulty.IntelError
		or difficulty.IntelError * 2
	local approx = position + Vector3.new(
		math.random(-error, error), 0, math.random(-error, error))
	team.Intel[enemy] = {
		Pos = approx, At = os.clock(),
		AvailableAt = os.clock() + difficulty.IntelDelay, Kind = kind,
	}
	local now = os.clock()
	if kind == "Visual" and now - team.LastPingAt >= 6 then
		team.LastPingAt = now
		for _, member in ipairs(team.Members) do
			if member.Kind == "Player" and member.Player.Parent then
				local humanPos = squadMemberPosition(member)
				if humanPos then
					SquadJamToastRemote:FireClient(member.Player,
						"squad.toast_contact", {
							direction = compassDirection(humanPos, position),
							distance = math.floor((position - humanPos).Magnitude),
						})
				end
			end
		end
	end
end

-- Rumori: spari udibili entro RollOffMax dell'arma, posizione approssimata
-- con errore crescente con la distanza. Solo squadre nemiche ascoltano.
squadEmitNoise = function(position, weaponId, sourceMember)
	if squad.Phase ~= "Playing" or not sourceMember then
		return
	end
	local weapon = Config.Weapons[weaponId]
	local radius = weapon and weapon.Sound and weapon.Sound.RollOffMax or 200
	for teamIndex, team in ipairs(squad.Teams) do
		if teamIndex ~= sourceMember.Team then
			for _, bot in ipairs(team.Members) do
				if bot.Kind == "Bot" and bot.State == "Alive" and bot.AI then
					local botPos = squadMemberPosition(bot)
					if botPos then
						local distance = (position - botPos).Magnitude
						if distance <= radius then
							local error = 4 + distance * 0.09
							bot.AI.Noise = {
								Pos = position + Vector3.new(
									math.random(-error, error), 0,
									math.random(-error, error)),
								At = os.clock(), Source = sourceMember,
							}
							botShareIntel(bot, sourceMember, position, "Noise")
						end
					end
				end
			end
		end
	end
end

-- Essere colpiti rivela la direzione approssimata dell'attaccante e
-- interrompe cure/canali in corso.
squadBotOnDamaged = function(victim, attacker)
	if victim.Kind ~= "Bot" or not victim.AI then
		return
	end
	local ai = victim.AI
	ai.LastHurtAt = os.clock()
	ai.Channel = nil
	if attacker and attacker ~= victim and attacker.Team ~= victim.Team then
		local myPos = squadMemberPosition(victim)
		local attackerPos = squadMemberPosition(attacker)
		if myPos and attackerPos then
			local direction, distance = flatDirection(myPos, attackerPos)
			local investigateDistance = math.min(distance, 55)
			ai.Noise = {
				Pos = myPos + direction * investigateDistance
					+ Vector3.new(math.random(-10, 10), 0, math.random(-10, 10)),
				At = os.clock(), Source = attacker,
			}
			ai.NextDecideAt = 0 -- rivaluta subito
		end
	end
end

-- 1) PERCEZIONE: vista con raggio/cono/LOS, memoria ultima posizione.
local function botPerceive(bot, now)
	local ai = bot.AI
	local _, root = squadMemberHumanoid(bot)
	local myPos = root and root.Position
	if not myPos then
		return
	end
	local look = root.CFrame.LookVector
	local cosCone = math.cos(math.rad(BOT.ViewConeDegrees / 2))
	for teamIndex, team in ipairs(squad.Teams) do
		if teamIndex ~= bot.Team then
			for _, enemy in ipairs(team.Members) do
				if enemy.State == "Alive" then
					local enemyPos = squadMemberPosition(enemy)
					if enemyPos then
						local direction, distance = flatDirection(myPos, enemyPos)
						local inView = distance <= BOT.ViewRange
							and (distance <= BOT.CloseSenseRange
								or direction:Dot(Vector3.new(look.X, 0, look.Z).Unit) >= cosCone)
						if inView and botLineOfSight(myPos + Vector3.new(0, 2.5, 0),
							enemyPos + Vector3.new(0, 2.5, 0), bot.Model) then
							local known = ai.Memory[enemy]
							if not known or now - known.SeenAt > 2 then
								-- Tempo di reazione prima di poter sparare.
								ai.EngageReadyAt = now + botDifficulty(bot).Reaction
									* (0.85 + math.random() * 0.3)
							end
							ai.Memory[enemy] = { Pos = enemyPos, At = now, SeenAt = now }
							botShareIntel(bot, enemy, enemyPos, "Visual")
						end
					end
				end
			end
		end
	end
	for enemy, memory in pairs(ai.Memory) do
		if enemy.State == "Eliminated" or now - memory.At > BOT.MemorySeconds then
			ai.Memory[enemy] = nil
		end
	end
	if ai.Noise and now - ai.Noise.At > BOT.MemorySeconds then
		ai.Noise = nil
	end
	local team = squad.Teams[bot.Team]
	for enemy, intel in pairs(team.Intel) do
		if enemy.State == "Eliminated"
			or now - intel.At > BOT.TeamIntelSeconds then
			team.Intel[enemy] = nil
		end
	end
end

-- Nemici conosciuti: memoria propria (esatta se vista di recente) +
-- intel di squadra (approssimata, con ritardo). Nient'altro esiste.
local function botKnownEnemies(bot, now)
	local known = {}
	local team = squad.Teams[bot.Team]
	for enemy, memory in pairs(bot.AI.Memory) do
		if enemy.State == "Alive" or enemy.State == "Downed" then
			known[enemy] = { Member = enemy, Pos = memory.Pos,
				Age = now - memory.At, Exact = now - memory.SeenAt <= 1.5 }
		end
	end
	for enemy, intel in pairs(team.Intel) do
		if not known[enemy] and now >= intel.AvailableAt
			and (enemy.State == "Alive" or enemy.State == "Downed") then
			known[enemy] = { Member = enemy, Pos = intel.Pos,
				Age = now - intel.At, Exact = false }
		end
	end
	local list = {}
	for _, entry in pairs(known) do
		table.insert(list, entry)
	end
	return list
end

local function botTeammatesNear(bot, radius)
	local myPos = squadMemberPosition(bot)
	local count, nearest, nearestDistance = 0, nil, math.huge
	if not myPos then
		return 0, nil, math.huge
	end
	for _, mate in ipairs(squad.Teams[bot.Team].Members) do
		if mate ~= bot and mate.State == "Alive" then
			local pos = squadMemberPosition(mate)
			local distance = pos and (pos - myPos).Magnitude
			if distance and distance <= radius then
				count = count + 1
			end
			if distance and distance < nearestDistance then
				nearest, nearestDistance = mate, distance
			end
		end
	end
	return count, nearest, nearestDistance
end

local function botLeader(bot)
	local best, bestHealth = nil, -1
	for _, mate in ipairs(squad.Teams[bot.Team].Members) do
		if mate.State == "Alive" then
			if mate.Kind == "Player" then
				return mate
			end
			local humanoid = squadMemberHumanoid(mate)
			local health = humanoid and humanoid.Health or 0
			if mate ~= bot and health > bestHealth then
				best, bestHealth = mate, health
			end
		end
	end
	return best
end

-- Copertura: punto vicino dove la LOS dal nemico conosciuto e bloccata.
local function botFindCover(bot, threatPos)
	local myPos = squadMemberPosition(bot)
	if not myPos or not threatPos then
		return nil
	end
	local quality = botDifficulty(bot).CoverSkill
	local samples = math.floor(8 + quality * 10)
	local best, bestScore = nil, -math.huge
	for i = 1, samples do
		local angle = (i / samples) * math.pi * 2 + math.random() * 0.4
		local radius = 12 + math.random() * 22
		local candidate = myPos + Vector3.new(
			math.cos(angle) * radius, 0, math.sin(angle) * radius)
		if not botLineOfSight(threatPos + Vector3.new(0, 2.5, 0),
			candidate + Vector3.new(0, 2.5, 0), bot.Model) then
			local score = -radius + math.random() * 6 * (1.1 - quality)
			if score > bestScore then
				best, bestScore = candidate, score
			end
		end
	end
	return best
end

-- 2) MOVIMENTO: accelerazione/peso/stamina come gli umani, pathfinding
-- con cache e fallback, anti-incastro.
local function botRequestPath(bot, destination)
	local ai = bot.AI
	ai.PathToken = ai.PathToken + 1
	local token = ai.PathToken
	ai.PathDest = destination
	ai.PathAt = os.clock()
	local myPos = squadMemberPosition(bot)
	if not myPos then
		return
	end
	task.spawn(function()
		local path = PathfindingService:CreatePath({
			AgentRadius = 2, AgentHeight = 5,
			AgentCanJump = true, WaypointSpacing = 8,
		})
		local ok = pcall(function()
			path:ComputeAsync(myPos, destination)
		end)
		if ok and ai.PathToken == token and path.Status == Enum.PathStatus.Success then
			ai.Waypoints = path:GetWaypoints()
			ai.WaypointIndex = 2
		elseif ai.PathToken == token then
			ai.Waypoints = nil -- fallback: Move diretto
		end
	end)
end

local function botMoveToward(bot, destination, dt, speedCap, facePos)
	local ai = bot.AI
	local humanoid, root = squadMemberHumanoid(bot)
	if not humanoid or not root or not destination then
		return 0
	end
	local myPos = root.Position
	local direction, distance = flatDirection(myPos, destination)
	local movement = Config.GetMovement(botWeightKg(bot))
	local weightKg = botWeightKg(bot)
	-- Stamina: stesse regole degli umani.
	local drain = Config.StaminaDrainForSpeed(ai.CurrentSpeed, weightKg)
	if drain > 0 and bot.Stamina > 0 then
		bot.Stamina = math.max(0, bot.Stamina - drain * dt)
		ai.LastStaminaDrainAt = os.clock()
	elseif os.clock() - ai.LastStaminaDrainAt > 0.75 then
		bot.Stamina = math.min(Config.BaseStamina,
			bot.Stamina + movement.StaminaRegen * dt)
	end
	local desired = speedCap or movement.MaxSpeed
	if bot.Stamina <= 0 then
		desired = math.min(desired, movement.WalkSpeed)
	end
	if distance < 3 then
		desired = 0
	end
	-- Accelerazione progressiva; curva/inversione frenano (inerzia).
	local velocity = root.AssemblyLinearVelocity
	local flatVelocity = Vector3.new(velocity.X, 0, velocity.Z)
	if flatVelocity.Magnitude > 4 and direction.Magnitude > 0 then
		local alignment = flatVelocity.Unit:Dot(direction)
		if alignment < 0.5 then
			ai.CurrentSpeed = math.max(8,
				ai.CurrentSpeed - movement.TurnBrake * dt * (1 - alignment))
		end
	end
	if ai.CurrentSpeed < desired then
		ai.CurrentSpeed = math.min(desired,
			ai.CurrentSpeed + movement.Acceleration * dt)
	else
		ai.CurrentSpeed = math.max(desired,
			ai.CurrentSpeed - movement.StopDecel * dt)
	end
	humanoid.WalkSpeed = math.max(ai.CurrentSpeed, desired > 0 and 8 or 0)
	if facePos then
		humanoid.AutoRotate = false
		local flat = Vector3.new(facePos.X, myPos.Y, facePos.Z)
		if (flat - myPos).Magnitude > 1 then
			root.CFrame = CFrame.lookAt(myPos, flat)
		end
	else
		humanoid.AutoRotate = true
	end
	-- Waypoint pathfinding per tragitti lunghi, diretto per i corti.
	local moveTarget = destination
	if distance > 40 then
		if not ai.PathDest or (ai.PathDest - destination).Magnitude > 18
			or os.clock() - ai.PathAt > 2.5 then
			botRequestPath(bot, destination)
		end
		if ai.Waypoints and ai.Waypoints[ai.WaypointIndex] then
			local waypoint = ai.Waypoints[ai.WaypointIndex]
			moveTarget = waypoint.Position
			local _, waypointDistance = flatDirection(myPos, moveTarget)
			if waypointDistance < 4 then
				if waypoint.Action == Enum.PathWaypointAction.Jump then
					humanoid.Jump = true
				end
				ai.WaypointIndex = ai.WaypointIndex + 1
			end
		end
	else
		ai.Waypoints = nil
	end
	local moveDirection = flatDirection(myPos, moveTarget)
	if desired > 0 and moveDirection.Magnitude > 0 then
		humanoid:Move(moveDirection)
	else
		humanoid:Move(Vector3.zero)
	end
	-- Anti-incastro: nessun progresso -> salto + strafe + nuovo percorso.
	if os.clock() - ai.LastProgressAt >= 2 then
		if ai.LastProgressPos and desired > 0 and distance > 12
			and (myPos - ai.LastProgressPos).Magnitude < 3 then
			humanoid.Jump = true
			ai.Waypoints = nil
			ai.PathDest = nil
			ai.StrafeDir = -ai.StrafeDir
			humanoid:Move(Vector3.new(direction.Z, 0, -direction.X) * ai.StrafeDir)
		end
		ai.LastProgressPos = myPos
		ai.LastProgressAt = os.clock()
	end
	return distance
end

local function botStop(bot, dt)
	local humanoid = squadMemberHumanoid(bot)
	if humanoid then
		humanoid:Move(Vector3.zero)
	end
	bot.AI.CurrentSpeed = math.max(0,
		bot.AI.CurrentSpeed - Config.GetMovement(botWeightKg(bot)).StopDecel * dt)
	if humanoid then
		humanoid.WalkSpeed = bot.AI.CurrentSpeed
	end
end

-- 3) COMBATTIMENTO: raffiche, lead, munizioni reali, ricarica.
local function botStartReload(bot)
	local state, weapon = botWeaponState(bot)
	if not state or state.Reloading or state.Reserve <= 0
		or state.Ammo >= weapon.Magazine then
		return false
	end
	state.Reloading = true
	state.ReloadEndsAt = os.clock() + weapon.ReloadSeconds
	return true
end

local function botShoot(bot, target, targetPos, now)
	local ai = bot.AI
	local state, weapon = botWeaponState(bot)
	local myPos = squadMemberPosition(bot)
	if not state or not weapon or not myPos or state.Reloading then
		return
	end
	if state.Ammo <= 0 then
		if not botStartReload(bot) then
			-- Primaria finita: passa alla secondaria se ha colpi.
			local secondary = bot.Loadout.Secondary
			local secondaryState = secondary and bot.WeaponsState[secondary]
			if secondaryState
				and (secondaryState.Ammo > 0 or secondaryState.Reserve > 0) then
				bot.WeaponId = secondary
				botStartReload(bot)
			end
		end
		return
	end
	if now < ai.EngageReadyAt or now < ai.BurstPauseUntil then
		return
	end
	if now - state.LastShotAt < weapon.FireCooldown then
		return
	end
	local origin = myPos + Vector3.new(0, 2.5, 0)
	local _, targetRoot = squadMemberHumanoid(target)
	local targetVelocity = targetRoot and targetRoot.AssemblyLinearVelocity
		or Vector3.zero
	local distance = (targetPos - myPos).Magnitude
	-- Lead semplice sul bersaglio in movimento.
	local aimPoint = targetPos + Vector3.new(0, 2.5, 0)
		+ Vector3.new(targetVelocity.X, 0, targetVelocity.Z)
			* math.clamp(distance / 700, 0, 0.35)
	if not botLineOfSight(origin, aimPoint, bot.Model) then
		return
	end
	state.LastShotAt = now
	state.Ammo = state.Ammo - 1
	if bot.ProfileStats then
		bot.ProfileStats.Shots = bot.ProfileStats.Shots + 1
	end
	-- Dispersione: arma, difficolta, distanza, movimento proprio/bersaglio.
	-- Mai mira perfetta: il raggio perturbato decide davvero l'impatto.
	local difficulty = botDifficulty(bot)
	local spreadDegrees = weapon.SpreadAim
		+ distance / 90
		+ ai.CurrentSpeed / 14
		+ Vector3.new(targetVelocity.X, 0, targetVelocity.Z).Magnitude / 30
	spreadDegrees = spreadDegrees / math.max(difficulty.Accuracy, 0.2)
	local direction = (aimPoint - origin).Unit
	local spread = math.rad(spreadDegrees)
	direction = (CFrame.lookAt(Vector3.zero, direction)
		* CFrame.Angles(
			math.rad((math.random() * 2 - 1) * spreadDegrees),
			math.rad((math.random() * 2 - 1) * spreadDegrees), 0)).LookVector
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { bot.Model, lootFolder }
	params.IgnoreWater = true
	local result = Workspace:Raycast(origin + direction * 2,
		direction * weapon.Range, params)
	local endPosition = result and result.Position
		or (origin + direction * weapon.Range)
	TracerRemote:FireAllClients(origin, endPosition,
		Config.Classes[bot.ClassName].Color, bot.WeaponId, 0)
	squadEmitNoise(origin, bot.WeaponId, bot)
	-- Raffiche con pause (automatiche); Hecate: colpo singolo mirato.
	if weapon.Automatic then
		if ai.BurstLeft <= 0 then
			ai.BurstLeft = math.random(3, 7)
		end
		ai.BurstLeft = ai.BurstLeft - 1
		if ai.BurstLeft <= 0 then
			ai.BurstPauseUntil = now + 0.45 + math.random() * 0.5
		end
	else
		ai.BurstPauseUntil = now + 0.35 + math.random() * 0.4
	end
	if not result then
		return
	end
	local hitModel = result.Instance:FindFirstAncestorOfClass("Model")
	local victim = hitModel and (squadMembersByModel[hitModel]
		or (Players:GetPlayerFromCharacter(hitModel)
			and squadMembersByPlayer[Players:GetPlayerFromCharacter(hitModel)]))
	if not victim or victim == bot or victim.State == "Eliminated" then
		return
	end
	-- Fuoco amico reale: anche un compagno sulla linea puo essere colpito.
	local hitDistance = (result.Position - origin).Magnitude
	local falloff = 1
	if hitDistance > weapon.FalloffStart then
		local alpha = math.clamp((hitDistance - weapon.FalloffStart)
			/ (weapon.FalloffEnd - weapon.FalloffStart), 0, 1)
		falloff = 1 - alpha * (1 - weapon.MinDamageFactor)
	end
	local damage = weapon.Damage * falloff
	if result.Instance.Name == "Head" then
		damage = damage * weapon.HeadshotMultiplier
	end
	if squadApplyDamage(bot, victim, damage)
		and victim.Kind == "Player" and victim.Team ~= bot.Team then
		HitMarkerRemote:FireClient(victim.Player,
			math.floor(damage + 0.5), false, false, false)
	end
	if state.Ammo <= 0 then
		botStartReload(bot)
	end
end

local function botAmmoFraction(bot)
	local state, weapon = botWeaponState(bot)
	if not state or not weapon then
		return 0
	end
	return (state.Ammo + state.Reserve) / (weapon.Magazine + weapon.DefaultReserve)
end
local function botHasAnyAmmo(bot)
	for _, state in pairs(bot.WeaponsState) do
		if state.Ammo > 0 or state.Reserve > 0 then
			return true
		end
	end
	return false
end

-- 4/5) SOPRAVVIVENZA + COOPERAZIONE: cure, food, condivisione.
local function botUseChannel(bot, kind, seconds, now)
	local ai = bot.AI
	if ai.Channel then
		return false
	end
	ai.Channel = kind
	ai.ChannelEndsAt = now + seconds
	return true
end

local function botShareResources(bot, now)
	local ai = bot.AI
	if now < ai.ShareCooldownUntil then
		return false
	end
	local myPos = squadMemberPosition(bot)
	if not myPos then
		return false
	end
	for _, mate in ipairs(squad.Teams[bot.Team].Members) do
		if mate ~= bot and mate.State == "Alive" then
			local matePos = squadMemberPosition(mate)
			if matePos and (matePos - myPos).Magnitude <= 14 then
				local mateHumanoid = squadMemberHumanoid(mate)
				local mateHealth = mateHumanoid
					and mateHumanoid.Health / mateHumanoid.MaxHealth or 1
				local canShareMedikit = bot.Medikits > 1
					or (bot.ClassName == "Support" and bot.Medikits > 0)
				if mateHealth < 0.45 and canShareMedikit then
					bot.Medikits = bot.Medikits - 1
					if mate.Kind == "Player" then
						local data = playerData[mate.Player]
						if data then
							data.Medikits = data.Medikits + 1
							syncAttributes(mate.Player)
							SquadJamToastRemote:FireClient(mate.Player,
								"squad.toast_share_medikit", { name = bot.Name })
						end
					else
						mate.Medikits = (mate.Medikits or 0) + 1
					end
					ai.ShareCooldownUntil = now + 20
					return true
				end
				local mateStamina = mate.Kind == "Player"
					and playerData[mate.Player] and playerData[mate.Player].Stamina
					or mate.Stamina or 100
				if mateStamina <= 1 and bot.Food > 1 then
					bot.Food = bot.Food - 1
					if mate.Kind == "Player" then
						local data = playerData[mate.Player]
						if data then
							data.Food = data.Food + 1
							syncAttributes(mate.Player)
							SquadJamToastRemote:FireClient(mate.Player,
								"squad.toast_share_food", { name = bot.Name })
						end
					else
						mate.Food = (mate.Food or 0) + 1
					end
					ai.ShareCooldownUntil = now + 20
					return true
				end
			end
		end
	end
	return false
end

-- SISTEMA DECISIONALE: Utility AI con isteresi e rumore da difficolta.
local function botDecide(bot, now)
	local ai = bot.AI
	local personality = botPersonality(bot)
	local weights = personality.Weights
	local difficulty = botDifficulty(bot)
	local humanoid = squadMemberHumanoid(bot)
	local myPos = squadMemberPosition(bot)
	if not humanoid or not myPos then
		return
	end
	local healthFrac = humanoid.Health / humanoid.MaxHealth
	local known = botKnownEnemies(bot, now)
	local matesNear = botTeammatesNear(bot, 70)
	-- Bersaglio: focus fire di squadra, opportunista sui vulnerabili.
	local team = squad.Teams[bot.Team]
	local target, targetEntry = nil, nil
	local bestTargetScore = -math.huge
	for _, entry in ipairs(known) do
		if entry.Member.State == "Alive" then
			local distance = (entry.Pos - myPos).Magnitude
			local enemyHumanoid = squadMemberHumanoid(entry.Member)
			local enemyHealth = enemyHumanoid
				and enemyHumanoid.Health / enemyHumanoid.MaxHealth or 1
			local score = -distance / 12 - entry.Age * 2
			if team.FocusTarget == entry.Member and now < team.FocusUntil then
				score = score + 30 * difficulty.FocusFire
			end
			if bot.Personality == "Opportunist" then
				score = score + (1 - enemyHealth) * 45
			end
			if entry.Exact then
				score = score + 12
			end
			if score > bestTargetScore then
				bestTargetScore, target, targetEntry = score, entry.Member, entry
			end
		end
	end
	ai.Target, ai.TargetPos = target, targetEntry and targetEntry.Pos
	if target and targetEntry.Exact then
		team.FocusTarget = target
		team.FocusUntil = now + 6
	end
	local targetDistance = targetEntry
		and (targetEntry.Pos - myPos).Magnitude or math.huge
	local downedMate, downedDistance = nil, math.huge
	for _, mate in ipairs(team.Members) do
		if mate.State == "Downed" then
			local pos = squadMemberPosition(mate)
			local distance = pos and (pos - myPos).Magnitude
			if distance and distance < downedDistance then
				downedMate, downedDistance = mate, distance
			end
		end
	end
	ai.DownedMate = downedMate
	local ammoFrac = botAmmoFraction(bot)
	local hasAmmo = botHasAnyAmmo(bot)
	local underFire = now - ai.LastHurtAt < 2.5
	local outnumbered = #known > matesNear + 1
	local retreatHealth = botThreshold(personality.RetreatHealth, 0.3)
	local healHealth = botThreshold(personality.HealHealth, 0.45)
	local scores = {}
	scores.Attack = target and hasAmmo
		and (55 + healthFrac * 25 + ammoFrac * 15
			- math.max(0, targetDistance - 160) / 8
			- (outnumbered and 28 or 0)) * (weights.Attack or 1) or -100
	scores.Flank = target and hasAmmo
		and (38 + (bot.ClassName == "Scout" and 22 or 0)
			+ (outnumbered and 10 or 0)) * (weights.Flank or 1) or -100
	scores.Cover = target
		and ((underFire and 62 or 30) + (1 - healthFrac) * 30)
			* (weights.Cover or 1) or -100
	scores.Retreat = ((healthFrac < retreatHealth and 75 or 0)
		+ (not hasAmmo and 80 or 0)
		+ (outnumbered and healthFrac < 0.6 and 45 or 0)
		+ (matesNear == 0 and #known >= 3 and bot.ClassName ~= "Tank" and 40 or 0))
		* (weights.Retreat or 1)
	if scores.Retreat <= 0 then
		scores.Retreat = -100
	end
	scores.Heal = bot.Medikits > 0 and healthFrac < healHealth
		and (70 + (1 - healthFrac) * 40 - (underFire and 25 or 0))
			* (weights.Heal or 1) or -100
	local enemyNearDowned = false
	if downedMate then
		for _, entry in ipairs(known) do
			local downedPos = squadMemberPosition(downedMate)
			if downedPos and (entry.Pos - downedPos).Magnitude < 45 then
				enemyNearDowned = true
			end
		end
	end
	scores.Revive = downedMate
		and (85 - downedDistance / 4
			- (enemyNearDowned and bot.Personality ~= "Cooperative"
				and bot.ClassName ~= "Tank" and 35 or 0))
			* (weights.Revive or 1) or -100
	scores.Share = (bot.Medikits > 1 or bot.Food > 1)
		and 26 * (weights.Share or 1) or -100
	scores.Investigate = (ai.Noise or (target and not targetEntry.Exact))
		and 48 * (weights.Investigate or 1) or -100
	scores.Patrol = 30 * (weights.Patrol or 1)
		+ (bot.Stamina < 25 and 12 or 0)
	local actionState = {
		Attack = "Engage", Flank = "Engage", Cover = "Cover",
		Retreat = "Retreat", Heal = "Heal", Revive = "Revive",
		Share = "Support", Investigate = "Investigate", Patrol = "Patrol",
	}
	local bestAction, bestScore = "Patrol", -math.huge
	for action, score in pairs(scores) do
		local adjusted = score
			+ math.random() * 60 * difficulty.DecisionNoise
		if actionState[action] == ai.State then
			adjusted = adjusted + 9 -- isteresi anti-oscillazione
		end
		if adjusted > bestScore then
			bestAction, bestScore = action, adjusted
		end
	end
	ai.Action = bestAction
	ai.State = actionState[bestAction]
	if BOT.DebugState then
		local humanoidRef = squadMemberHumanoid(bot)
		if humanoidRef then
			humanoidRef.DisplayName = bot.Name .. " [" .. ai.State .. "]"
		end
	end
end

local function botFormationDestination(bot, leader)
	local leaderPos = squadMemberPosition(leader)
	local myPos = squadMemberPosition(bot)
	if not leaderPos or not myPos then
		return nil
	end
	local personality = botPersonality(bot)
	local follow = personality.FollowDistance or 18
	local _, leaderRoot = squadMemberHumanoid(leader)
	local forward = leaderRoot and leaderRoot.CFrame.LookVector or Vector3.new(0, 0, -1)
	local right = Vector3.new(-forward.Z, 0, forward.X)
	local roleOffset = Vector3.zero
	if bot.ClassName == "Tank" then
		roleOffset = forward * 14 -- avanza per primo
	elseif bot.ClassName == "Sniper" then
		roleOffset = -forward * 22 -- resta indietro
	elseif bot.ClassName == "Scout" then
		roleOffset = right * 26 -- laterale
	elseif bot.ClassName == "Support" then
		roleOffset = -forward * 6
	else
		roleOffset = right * -16
	end
	if bot.Personality == "Explorer" then
		roleOffset = roleOffset + right * 55
	end
	local destination = leaderPos + roleOffset
	local _, distance = flatDirection(myPos, destination)
	if distance < follow * 0.55 then
		return nil -- gia in formazione
	end
	return destination
end

local function botTick(bot, now, dt)
	local ai = bot.AI
	local humanoid, root = squadMemberHumanoid(bot)
	local myPos = root and root.Position
	if not humanoid or not myPos or bot.State ~= "Alive" then
		return
	end
	-- Ricarica completata / canali cura-food.
	local state, weapon = botWeaponState(bot)
	if state and state.Reloading and now >= state.ReloadEndsAt then
		local taken = math.min(weapon.Magazine - state.Ammo, state.Reserve)
		state.Ammo = state.Ammo + taken
		state.Reserve = state.Reserve - taken
		state.Reloading = false
	end
	if ai.Channel and now >= ai.ChannelEndsAt then
		if ai.Channel == "Medikit" and bot.Medikits > 0 then
			bot.Medikits = bot.Medikits - 1
			humanoid.Health = math.min(humanoid.MaxHealth,
				humanoid.Health + Config.Items.Medikit.Heal)
		elseif ai.Channel == "Food" and bot.Food > 0 then
			bot.Food = bot.Food - 1
			bot.Stamina = math.min(Config.BaseStamina,
				bot.Stamina + Config.Items.Food.Energy)
		end
		ai.Channel = nil
		ai.NextDecideAt = 0
	end
	if now >= ai.NextPerceiveAt then
		ai.NextPerceiveAt = now + 0.25
		botPerceive(bot, now)
	end
	if now >= ai.NextDecideAt then
		ai.NextDecideAt = now + 0.4 + math.random() * 0.4
		botDecide(bot, now)
	end
	local personality = botPersonality(bot)
	local movement = Config.GetMovement(botWeightKg(bot))
	local speedCap = movement.MaxSpeed
	if bot.Stamina < 25 and ai.State == "Patrol" then
		speedCap = movement.WalkSpeed -- recupera stamina
		if bot.Food > 0 and bot.Stamina < 12 and not ai.Channel then
			botUseChannel(bot, "Food", Config.Items.Food.UseSeconds, now)
		end
	end
	local target, targetPos = ai.Target, ai.TargetPos
	if target and (target.State == "Eliminated") then
		target, targetPos = nil, nil
	end
	local exactTargetPos = target and ai.Memory[target]
		and now - ai.Memory[target].SeenAt <= 1.5
		and squadMemberPosition(target) or nil

	if ai.State == "Revive" and ai.DownedMate
		and ai.DownedMate.State == "Downed" then
		local matePos = squadMemberPosition(ai.DownedMate)
		if matePos then
			local distance = (matePos - myPos).Magnitude
			if distance <= SJ.ReviveRange then
				botStop(bot, dt)
				ai.DownedMate.ReviveProgress =
					(ai.DownedMate.ReviveProgress or 0) + dt
				if ai.DownedMate.ReviveProgress >= SJ.ReviveSeconds then
					squadRevive(bot, ai.DownedMate)
					ai.NextDecideAt = 0
				end
			else
				botMoveToward(bot, matePos, dt, speedCap)
				if exactTargetPos then
					botShoot(bot, target, exactTargetPos, now)
				end
			end
		end
	elseif ai.State == "Heal" then
		local threatPos = targetPos or (ai.Noise and ai.Noise.Pos)
		if threatPos and now - ai.LastCoverAt > 2 then
			ai.LastCoverAt = now
			ai.CoverPos = botFindCover(bot, threatPos) or ai.CoverPos
		end
		if ai.CoverPos and (ai.CoverPos - myPos).Magnitude > 5 then
			botMoveToward(bot, ai.CoverPos, dt, speedCap)
		else
			botStop(bot, dt)
			if not ai.Channel and bot.Medikits > 0 then
				botUseChannel(bot, "Medikit", 3, now)
			end
		end
	elseif ai.State == "Cover" and targetPos then
		if now - ai.LastCoverAt > 2.5 then
			ai.LastCoverAt = now
			ai.CoverPos = botFindCover(bot, targetPos) or ai.CoverPos
			ai.CoverUntil = now + (personality.CoverSeconds or 1.6)
			ai.PeekUntil = ai.CoverUntil + (personality.PeekSeconds or 1.4)
		end
		if state and state.Ammo <= weapon.Magazine * 0.25 then
			botStartReload(bot)
		end
		if ai.CoverPos and now < ai.CoverUntil then
			botMoveToward(bot, ai.CoverPos, dt, speedCap, targetPos)
		elseif exactTargetPos then
			-- Peek: sporgiti verso il nemico e spara con LOS.
			local peekPos = ai.CoverPos
				and ai.CoverPos + flatDirection(ai.CoverPos, targetPos) * 7
				or myPos
			botMoveToward(bot, peekPos, dt, movement.WalkSpeed, exactTargetPos)
			botShoot(bot, target, exactTargetPos, now)
			if now >= ai.PeekUntil then
				ai.LastCoverAt = 0
			end
		else
			botMoveToward(bot, targetPos, dt, speedCap)
		end
	elseif ai.State == "Retreat" then
		local _, nearestMate = botTeammatesNear(bot, math.huge)
		local destination = nearestMate and squadMemberPosition(nearestMate)
			or squad.Teams[bot.Team].Spawn or Vector3.new(0, 4, 0)
		if targetPos and now - ai.LastCoverAt > 2 then
			ai.LastCoverAt = now
			local cover = botFindCover(bot, targetPos)
			if cover then
				destination = cover
			end
		end
		botMoveToward(bot, destination, dt, speedCap, exactTargetPos)
		if exactTargetPos and botHasAnyAmmo(bot) then
			botShoot(bot, target, exactTargetPos, now) -- fuoco di copertura
		end
		if bot.Medikits > 0
			and humanoid.Health / humanoid.MaxHealth < 0.5
			and now - ai.LastHurtAt > 2 and not ai.Channel then
			botUseChannel(bot, "Medikit", 3, now)
		end
	elseif ai.State == "Engage" and targetPos then
		local range = BOT.EngageRanges[bot.ClassName] or { 30, 80 }
		local factor = personality.EngageRangeFactor or 1
		local minRange, maxRange = range[1] * factor, range[2] * factor
		local distance = (targetPos - myPos).Magnitude
		local destination = nil
		if ai.Action == "Flank" then
			local direction = flatDirection(myPos, targetPos)
			local side = Vector3.new(direction.Z, 0, -direction.X) * ai.StrafeDir
			destination = targetPos - direction * (minRange + 18) + side * 55
		elseif distance > maxRange then
			destination = targetPos
		elseif distance < minRange then
			local away = flatDirection(targetPos, myPos)
			destination = myPos + away * (minRange - distance + 8)
		end
		if state and (state.Ammo <= 0
			or (state.Ammo <= weapon.Magazine * 0.2 and distance > maxRange)) then
			botStartReload(bot)
		end
		if destination then
			botMoveToward(bot, destination, dt, speedCap, exactTargetPos)
		else
			-- Strafe leggero in fascia di ingaggio, niente bersaglio fermo.
			if now >= ai.StrafeUntil then
				ai.StrafeUntil = now + 0.8 + math.random()
				if math.random() < 0.5 then
					ai.StrafeDir = -ai.StrafeDir
				end
			end
			local direction = flatDirection(myPos, targetPos)
			local side = Vector3.new(direction.Z, 0, -direction.X) * ai.StrafeDir
			humanoid.AutoRotate = false
			root.CFrame = CFrame.lookAt(myPos,
				Vector3.new(targetPos.X, myPos.Y, targetPos.Z))
			humanoid.WalkSpeed = math.min(ai.CurrentSpeed, movement.WalkSpeed)
			humanoid:Move(side * 0.7)
		end
		if exactTargetPos then
			botShoot(bot, target, exactTargetPos, now)
		end
	elseif ai.State == "Investigate" then
		local destination = (target and not exactTargetPos and targetPos)
			or (ai.Noise and ai.Noise.Pos)
		if destination then
			local distance = botMoveToward(bot, destination, dt, speedCap)
			if distance < 14 then
				-- Ricerca locale attorno all'ultima posizione nota.
				if not ai.SearchPoints then
					ai.SearchPoints = {}
					for i = 1, 4 do
						local angle = i * math.pi / 2 + math.random()
						table.insert(ai.SearchPoints, destination
							+ Vector3.new(math.cos(angle) * 28, 0,
								math.sin(angle) * 28))
					end
					ai.SearchIndex = 1
					ai.SearchUntil = now + BOT.SearchSeconds
				end
				local point = ai.SearchPoints[ai.SearchIndex]
				if point then
					if botMoveToward(bot, point, dt, movement.WalkSpeed) < 6 then
						ai.SearchIndex = ai.SearchIndex + 1
					end
				end
				if ai.SearchIndex > #ai.SearchPoints
					or now > (ai.SearchUntil or 0) then
					ai.SearchPoints = nil
					ai.Noise = nil
					ai.NextDecideAt = 0
				end
			end
		else
			ai.NextDecideAt = 0
		end
		if exactTargetPos then
			botShoot(bot, target, exactTargetPos, now)
		end
	elseif ai.State == "Support" then
		local leader = botLeader(bot)
		local destination = leader and botFormationDestination(bot, leader)
		if destination then
			botMoveToward(bot, destination, dt, speedCap, exactTargetPos)
		else
			botStop(bot, dt)
		end
		botShareResources(bot, now)
		if exactTargetPos then
			botShoot(bot, target, exactTargetPos, now)
		end
	else -- Patrol / Follow: formazione, ruoli, obbiettivi, difensivo fermo.
		if bot.Personality == "Defensive" then
			if not ai.Anchor then
				local leader = botLeader(bot)
				ai.Anchor = (leader and squadMemberPosition(leader))
					or squad.Teams[bot.Team].Spawn or myPos
			end
			if (ai.Anchor - myPos).Magnitude > 18 then
				botMoveToward(bot, ai.Anchor, dt, speedCap)
			else
				botStop(bot, dt)
			end
		else
			local leader = botLeader(bot)
			local destination = leader and botFormationDestination(bot, leader)
			if not destination then
				local objective = botObjectives[ai.ObjectiveIndex]
				if bot.Personality == "Explorer" then
					objective = objective + Vector3.new(120, 0, -80)
				end
				if (objective - myPos).Magnitude < 45 then
					ai.ObjectiveIndex = ai.ObjectiveIndex % #botObjectives + 1
					objective = botObjectives[ai.ObjectiveIndex]
				end
				-- Il leader umano detta il ritmo: senza umani avanza il team.
				if not leader or leader.Kind == "Bot" then
					destination = objective
				end
			end
			if destination then
				botMoveToward(bot, destination, dt, speedCap)
			else
				botStop(bot, dt)
			end
		end
		botShareResources(bot, now)
		if exactTargetPos then
			botShoot(bot, target, exactTargetPos, now)
		end
	end
	if BOT.DebugState and math.random() < 0.002 then
		print("[BOT]", bot.Name, ai.State, ai.Action,
			"hp", math.floor(humanoid.Health),
			"ammo", state and state.Ammo, "stamina", math.floor(bot.Stamina))
	end
end

task.spawn(function()
	local lastTick = os.clock()
	while true do
		task.wait(0.1)
		local now = os.clock()
		local dt = math.min(now - lastTick, 0.25)
		lastTick = now
		if squad.Phase == "Playing" then
			for _, team in ipairs(squad.Teams) do
				for _, bot in ipairs(team.Members) do
					if bot.Kind == "Bot" and bot.State == "Alive" and bot.AI then
						local ok, err = pcall(botTick, bot, now, dt)
						if not ok then
							warn("[BOT AI]", bot.Name, err)
						end
					end
				end
			end
		end
	end
end)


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
			local eligible = {}
			for _, candidate in ipairs(Players:GetPlayers()) do
				if not squadMembersByPlayer[candidate] then
					table.insert(eligible, candidate)
				end
			end
			if #eligible >= 2 then
				-- Duellano i primi due fuori da Squad Jam.
				runMatch({ eligible[1], eligible[2] })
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
		local squadMember = squadMembersByPlayer[player]
		if squadMember and squad.Phase == "Playing" then
			if squadMember.State == "Eliminated" then
				teleport(player, world.LobbySpawn)
			else
				local team = squad.Teams[squadMember.Team]
				teleport(player, CFrame.new(team.Spawn + Vector3.new(0, 2, 0)))
			end
		elseif isParticipant(player) and match.Phase ~= "Waiting" and match.Phase ~= "Ended" then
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
		local squadMember = squadMembersByPlayer[player]
		if squadMember and squad.Phase == "Playing" then
			-- Morte fuori dal sistema danni (caduta ecc.): eliminato,
			-- nessun punto kill.
			squadEliminate(squadMember, nil, false)
			return
		end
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
	local squadMember = squadMembersByPlayer[player]
	if squadMember then
		local team = squad.Teams[squadMember.Team]
		for index, other in ipairs(team.Members) do
			if other == squadMember then
				table.remove(team.Members, index)
				break
			end
		end
		squadMembersByPlayer[player] = nil
		reviveHeld[player] = nil
		squadBroadcast()
	end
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
	if squad.Phase == "Playing" and squadMembersByPlayer[player] then
		return -- niente cambio equipaggiamento in Squad Jam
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
	local squadUser = squadMembersByPlayer[player]
	if squad.Phase == "Playing" and squadUser
		and squadUser.State ~= "Alive" then
		return
	end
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
	local squadShooter = squadMembersByPlayer[player]
	if squad.Phase == "Playing" and squadShooter
		and squadShooter.State ~= "Alive" then
		return
	end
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
	if squad.Phase == "Playing" and squadShooter and squadEmitNoise then
		squadEmitNoise(origin, weaponId, squadShooter)
	end

	if not result then
		return
	end

	local hitModel = result.Instance:FindFirstAncestorOfClass("Model")
	local hitHumanoid = hitModel and hitModel:FindFirstChildOfClass("Humanoid") or nil
	if not hitHumanoid or hitHumanoid.Health <= 0 then
		return
	end

	local victim = Players:GetPlayerFromCharacter(hitModel)
	-- SQUAD JAM: fuoco amico attivo, BOT colpibili, punteggio squadra.
	local shooterMember = squadMembersByPlayer[player]
	if squad.Phase == "Playing" and shooterMember
		and shooterMember.State == "Alive" then
		local victimMember = victim and squadMembersByPlayer[victim]
			or squadMembersByModel[hitModel]
		if not victimMember or victimMember == shooterMember then
			return
		end
		local distance = (result.Position - origin).Magnitude
		local falloff = 1
		if distance > weapon.FalloffStart then
			local alpha = math.clamp(
				(distance - weapon.FalloffStart)
					/ (weapon.FalloffEnd - weapon.FalloffStart), 0, 1)
			falloff = 1 - alpha * (1 - weapon.MinDamageFactor)
		end
		local damage = weapon.Damage * falloff
		local isHeadshot = result.Instance.Name == "Head"
		if isHeadshot then
			damage = damage * weapon.HeadshotMultiplier
		end
		local wasAlive = victimMember.State == "Alive"
		if squadApplyDamage(shooterMember, victimMember, damage) then
			HitMarkerRemote:FireClient(player, math.floor(damage + 0.5),
				isHeadshot, false,
				wasAlive and victimMember.State ~= "Alive")
		end
		return
	end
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
