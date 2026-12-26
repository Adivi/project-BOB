-- Modello originale dell'Hecate II costruito con Parts.
-- E un'interpretazione stilizzata per Roblox, non un asset copiato.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Strings = require(ReplicatedStorage:WaitForChild("BOBShared"):WaitForChild("Strings"))

local WeaponFactory = {}

local BODY = Color3.fromRGB(28, 31, 40)
local METAL = Color3.fromRGB(62, 70, 88)
local ACCENT = Color3.fromRGB(0, 229, 255)
local GRIP = Color3.fromRGB(18, 20, 28)

local function addPart(tool, handle, name, size, offset, color, material, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = handle.CFrame * offset
	p.Color = color
	p.Material = material or Enum.Material.Metal
	p.Shape = shape or Enum.PartType.Block
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = tool

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = p
	weld.Parent = p
	return p
end

local function finishTool(tool, weaponId, weaponConfig)
	tool:SetAttribute("WeaponId", weaponId)
	tool:SetAttribute("Slot", weaponConfig.Slot)
	return tool
end

function WeaponFactory.CreateHecateII(weaponConfig)
	local tool = Instance.new("Tool")
	tool.Name = Strings.T(weaponConfig.NameKey)
	tool.ToolTip = Strings.T("weapon.tooltip")
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool.Grip = CFrame.new(0, -0.15, 0.25)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.28, 0.9, 0.45)
	handle.CFrame = CFrame.new(0, 0, 0) * CFrame.Angles(math.rad(18), 0, 0)
	handle.Color = GRIP
	handle.Material = Enum.Material.SmoothPlastic
	handle.Anchored = false
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	handle.Massless = true
	handle.Parent = tool

	-- Ricevitore e corpo principale (la canna punta verso -Z)
	addPart(tool, handle, "Receiver", Vector3.new(0.42, 0.55, 2.4),
		CFrame.new(0, 0.42, -0.45), BODY)
	addPart(tool, handle, "Handguard", Vector3.new(0.38, 0.42, 1.7),
		CFrame.new(0, 0.42, -2.2), METAL)
	-- Canna lunga
	addPart(tool, handle, "Barrel", Vector3.new(3.4, 0.2, 0.2),
		CFrame.new(0, 0.5, -4.2) * CFrame.Angles(0, math.rad(90), 0),
		METAL, Enum.Material.Metal, Enum.PartType.Cylinder)
	-- Freno di bocca
	addPart(tool, handle, "MuzzleBrake", Vector3.new(0.42, 0.42, 0.85),
		CFrame.new(0, 0.5, -5.95), BODY)
	addPart(tool, handle, "MuzzleAccent", Vector3.new(0.46, 0.16, 0.2),
		CFrame.new(0, 0.5, -6.25), ACCENT, Enum.Material.Neon)
	-- Ottica
	addPart(tool, handle, "Scope", Vector3.new(1.35, 0.36, 0.36),
		CFrame.new(0, 1.02, -0.55) * CFrame.Angles(0, math.rad(90), 0),
		BODY, Enum.Material.Metal, Enum.PartType.Cylinder)
	addPart(tool, handle, "ScopeLens", Vector3.new(0.08, 0.3, 0.3),
		CFrame.new(0, 1.02, -1.24) * CFrame.Angles(0, math.rad(90), 0),
		ACCENT, Enum.Material.Neon, Enum.PartType.Cylinder)
	addPart(tool, handle, "ScopeMountFront", Vector3.new(0.16, 0.42, 0.16),
		CFrame.new(0, 0.78, -0.95), METAL)
	addPart(tool, handle, "ScopeMountBack", Vector3.new(0.16, 0.42, 0.16),
		CFrame.new(0, 0.78, -0.15), METAL)
	-- Calcio
	addPart(tool, handle, "Stock", Vector3.new(0.36, 0.62, 1.65),
		CFrame.new(0, 0.34, 1.35) * CFrame.Angles(math.rad(-7), 0, 0), BODY)
	addPart(tool, handle, "ButtPad", Vector3.new(0.4, 0.95, 0.28),
		CFrame.new(0, 0.28, 2.18), GRIP)
	addPart(tool, handle, "CheekRest", Vector3.new(0.42, 0.22, 0.9),
		CFrame.new(0, 0.72, 1.35), METAL)
	-- Caricatore
	addPart(tool, handle, "Magazine", Vector3.new(0.32, 0.95, 0.55),
		CFrame.new(0, -0.22, -0.75) * CFrame.Angles(math.rad(10), 0, 0), METAL)
	-- Bipiede
	addPart(tool, handle, "BipodLeft", Vector3.new(0.12, 1.25, 0.12),
		CFrame.new(-0.38, -0.25, -3.15) * CFrame.Angles(0, 0, math.rad(24)), METAL)
	addPart(tool, handle, "BipodRight", Vector3.new(0.12, 1.25, 0.12),
		CFrame.new(0.38, -0.25, -3.15) * CFrame.Angles(0, 0, math.rad(-24)), METAL)
	-- Dettagli luminosi in stile BOB
	addPart(tool, handle, "EnergyStripe", Vector3.new(0.46, 0.1, 1.9),
		CFrame.new(0, 0.42, -0.5), ACCENT, Enum.Material.Neon)
	addPart(tool, handle, "BoltHandle", Vector3.new(0.55, 0.14, 0.14),
		CFrame.new(0.42, 0.42, 0.25), METAL)

	return finishTool(tool, "HecateII", weaponConfig)
end

-- Modello procedurale per le altre armi: proporzioni e dettagli
-- cambiano in base a tipo e lunghezza, sempre in stile BOB ciano/magenta.
function WeaponFactory.CreateWeapon(weaponId, weaponConfig)
	if weaponId == "HecateII" then
		return WeaponFactory.CreateHecateII(weaponConfig)
	end

	local tool = Instance.new("Tool")
	tool.Name = Strings.T(weaponConfig.NameKey)
	tool.ToolTip = Strings.T("weapon.tooltip")
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool.Grip = CFrame.new(0, -0.12, 0.2)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.26, 0.8, 0.42)
	handle.CFrame = CFrame.new(0, 0, 0) * CFrame.Angles(math.rad(16), 0, 0)
	handle.Color = GRIP
	handle.Material = Enum.Material.SmoothPlastic
	handle.Anchored = false
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	handle.Massless = true
	handle.Parent = tool

	local length = weaponConfig.Model.Length
	local accent = weaponConfig.Model.Accent
	local isPistol = weaponConfig.Slot == "Secondary"

	-- Corpo / carrello
	addPart(tool, handle, "Receiver", Vector3.new(0.36, isPistol and 0.34 or 0.48, length * 0.62),
		CFrame.new(0, 0.38, -length * 0.22), BODY)
	-- Canna
	addPart(tool, handle, "Barrel", Vector3.new(length * 0.42, 0.16, 0.16),
		CFrame.new(0, 0.44, -length * 0.72) * CFrame.Angles(0, math.rad(90), 0),
		METAL, Enum.Material.Metal, Enum.PartType.Cylinder)
	-- Volata / silenziatore SMG
	addPart(tool, handle, "Muzzle", Vector3.new(0.3, 0.3, weaponId == "SMG" and 0.85 or 0.4),
		CFrame.new(0, 0.44, -length * 0.95), BODY)
	addPart(tool, handle, "MuzzleAccent", Vector3.new(0.34, 0.12, 0.16),
		CFrame.new(0, 0.44, -length * 1.02), accent, Enum.Material.Neon)
	-- Mirino
	addPart(tool, handle, "Sight", Vector3.new(0.14, 0.34, 0.5),
		CFrame.new(0, 0.78, -length * 0.28), METAL)
	addPart(tool, handle, "SightLens", Vector3.new(0.16, 0.2, 0.08),
		CFrame.new(0, 0.8, -length * 0.52), accent, Enum.Material.Neon)
	-- Caricatore (a scatola per LMG, curvo per fucili/SMG, nel calcio per pistole)
	if weaponId == "LMG" then
		addPart(tool, handle, "BoxMagazine", Vector3.new(0.55, 0.85, 0.8),
			CFrame.new(0, -0.28, -length * 0.3), METAL)
		addPart(tool, handle, "BipodLeft", Vector3.new(0.1, 1.1, 0.1),
			CFrame.new(-0.34, -0.2, -length * 0.68) * CFrame.Angles(0, 0, math.rad(22)), METAL)
		addPart(tool, handle, "BipodRight", Vector3.new(0.1, 1.1, 0.1),
			CFrame.new(0.34, -0.2, -length * 0.68) * CFrame.Angles(0, 0, math.rad(-22)), METAL)
	elseif not isPistol then
		addPart(tool, handle, "Magazine", Vector3.new(0.3, 0.9, 0.45),
			CFrame.new(0, -0.25, -length * 0.3) * CFrame.Angles(math.rad(12), 0, 0), METAL)
	end
	if not isPistol then
		-- Calcio e impugnatura anteriore
		addPart(tool, handle, "Stock", Vector3.new(0.34, 0.55, length * 0.34),
			CFrame.new(0, 0.3, length * 0.32) * CFrame.Angles(math.rad(-6), 0, 0), BODY)
		addPart(tool, handle, "Foregrip", Vector3.new(0.24, 0.62, 0.3),
			CFrame.new(0, -0.05, -length * 0.58) * CFrame.Angles(math.rad(10), 0, 0), GRIP)
	end
	-- Striscia luminosa identità BOB
	addPart(tool, handle, "EnergyStripe", Vector3.new(0.4, 0.09, length * 0.5),
		CFrame.new(0, 0.38, -length * 0.22), accent, Enum.Material.Neon)

	return finishTool(tool, weaponId, weaponConfig)
end

return WeaponFactory
