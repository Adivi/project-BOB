-- ISOLA BOB: grande isola battle royale costruita da codice (~1400 stud).
-- Ambienti naturali enormi, niente neon: DESERT a nord, GRASSLAND a
-- ovest, FIELDS a est, FOREST a sud-est, MOUNTAINS innevate a sud,
-- fiume con IRON BRIDGE rosso e RUINED CITY al centro con torre alta.
-- Lobby + poligono di tiro separati, lontano dall'isola (z = 1500).

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Arena = {}

-- Palette naturale -----------------------------------------------------------
local OCEAN = Color3.fromRGB(28, 92, 128)
local SAND = Color3.fromRGB(214, 188, 138)
local SAND_DARK = Color3.fromRGB(192, 164, 112)
local GRASS = Color3.fromRGB(112, 150, 74)
local GRASS_DARK = Color3.fromRGB(88, 128, 58)
local FIELD = Color3.fromRGB(168, 158, 74)
local CROP = Color3.fromRGB(196, 176, 72)
local FOREST_FLOOR = Color3.fromRGB(66, 102, 52)
local PINE = Color3.fromRGB(42, 92, 48)
local PINE_DARK = Color3.fromRGB(32, 74, 40)
local TRUNK = Color3.fromRGB(96, 68, 44)
local ROCK = Color3.fromRGB(122, 116, 108)
local ROCK_DARK = Color3.fromRGB(94, 90, 86)
local SNOW = Color3.fromRGB(240, 244, 248)
local CONCRETE = Color3.fromRGB(138, 136, 130)
local ASPHALT = Color3.fromRGB(62, 62, 66)
local BUILDING = Color3.fromRGB(150, 142, 132)
local BUILDING2 = Color3.fromRGB(126, 120, 112)
local WINDOW = Color3.fromRGB(38, 44, 52)
local RUST = Color3.fromRGB(150, 64, 48)
local BRIDGE_RED = Color3.fromRGB(168, 44, 36)
local RIVER = Color3.fromRGB(42, 112, 152)
local CACTUS = Color3.fromRGB(64, 128, 70)
local WOOD = Color3.fromRGB(140, 104, 70)
local ROOF = Color3.fromRGB(128, 70, 52)
local WHITE = Color3.fromRGB(245, 245, 240)
local SIGN_BG = Color3.fromRGB(52, 48, 42)

local rng = Random.new(20261226)

local function rand(min, max)
	return min + rng:NextNumber() * (max - min)
end

-- Helper di costruzione ------------------------------------------------------
local function part(parent, name, size, cframe, color, material, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Shape = shape or Enum.PartType.Block
	p.Anchored = true
	p.CanCollide = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function box(parent, name, x, y, z, sx, sy, sz, color, material, yaw)
	return part(parent, name, Vector3.new(sx, sy, sz),
		CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw or 0), 0),
		color, material)
end

-- Disco piatto (cilindro ruotato): suolo di zona.
local function disc(parent, name, x, topY, z, diameter, thickness, color, material)
	return part(parent, name, Vector3.new(thickness, diameter, diameter),
		CFrame.new(x, topY - thickness / 2, z)
			* CFrame.Angles(0, 0, math.rad(90)),
		color, material, Enum.PartType.Cylinder)
end

-- Cilindro verticale (tronchi, cactus, torre): asse Roblox = X, ruota 90.
local function vcyl(parent, name, x, y, z, diameter, height, color, material)
	return part(parent, name, Vector3.new(height, diameter, diameter),
		CFrame.new(x, y, z) * CFrame.Angles(0, 0, math.rad(90)),
		color, material, Enum.PartType.Cylinder)
end

-- Collina/duna/montagna: sfera schiacciata interrata.
local function hill(parent, name, x, z, radius, height, color, material)
	return part(parent, name,
		Vector3.new(radius * 2, height * 2, radius * 2),
		CFrame.new(x, 0, z), color, material, Enum.PartType.Ball)
end

local function wedge(parent, name, size, cframe, color, material)
	local p = Instance.new("WedgePart")
	p.Name = name
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function sign(parent, text, x, y, z, width, yaw)
	local board = box(parent, "Sign_" .. text, x, y, z, width, width * 0.22, 1,
		SIGN_BG, Enum.Material.Wood, yaw or 0)
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.Parent = board
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBlack
		label.TextScaled = true
		label.TextColor3 = WHITE
		label.Text = text
		label.Parent = gui
	end
	box(parent, "SignPost", x, y / 2, z, 1.2, y, 1.2, TRUNK, Enum.Material.Wood)
	return board
end

local function rock(parent, x, z, scale)
	local r = part(parent, "Rock",
		Vector3.new(scale * rand(1.4, 2.2), scale * rand(0.9, 1.6),
			scale * rand(1.4, 2.2)),
		CFrame.new(x, scale * 0.3, z)
			* CFrame.Angles(rand(-0.3, 0.3), rand(0, 6.28), rand(-0.3, 0.3)),
		rng:NextNumber() < 0.5 and ROCK or ROCK_DARK, Enum.Material.Rock,
		Enum.PartType.Ball)
	return r
end

local houseSpots = {}
local function nearHouse(x, z)
	for _, spot in ipairs(houseSpots) do
		local dx, dz = x - spot[1], z - spot[2]
		if dx * dx + dz * dz < 34 * 34 then
			return true
		end
	end
	return false
end

local function pineTree(parent, x, z, scale)
	if nearHouse(x, z) then return end
	scale = scale or 1
	vcyl(parent, "Trunk", x, 6 * scale, z, 2 * scale, 12 * scale,
		TRUNK, Enum.Material.Wood)
	for i = 0, 3 do
		local diameter = (17 - i * 3.6) * scale
		disc(parent, "PineTier", x, (15 + i * 4.6) * scale, z,
			diameter, 5.2 * scale,
			i % 2 == 0 and PINE or PINE_DARK, Enum.Material.Grass)
	end
	vcyl(parent, "PineTip", x, 31 * scale, z, 1.6 * scale, 5 * scale,
		PINE_DARK, Enum.Material.Grass)
end

local function leafTree(parent, x, z, scale)
	if nearHouse(x, z) then return end
	scale = scale or 1
	vcyl(parent, "Trunk", x, 6.5 * scale, z, 2.4 * scale, 13 * scale,
		TRUNK, Enum.Material.Wood)
	for i = 1, 3 do
		local angle = i * 2.1
		local branch = box(parent, "Branch",
			x + math.cos(angle) * 3 * scale, 12.5 * scale,
			z + math.sin(angle) * 3 * scale,
			7 * scale, 1.1 * scale, 1.1 * scale,
			TRUNK, Enum.Material.Wood, -math.deg(angle))
		branch.CFrame = branch.CFrame * CFrame.Angles(0, 0, math.rad(28))
	end
	for i = 1, 4 do
		local r = rand(4.5, 6.5) * scale
		part(parent, "Canopy", Vector3.new(r * 2, r * 1.5, r * 2),
			CFrame.new(x + rand(-4, 4) * scale, (16 + i * 1.6) * scale,
				z + rand(-4, 4) * scale),
			rng:NextNumber() < 0.5 and GRASS_DARK or PINE,
			Enum.Material.Grass, Enum.PartType.Ball)
	end
end

local function cactus(parent, x, z)
	local h = rand(9, 15)
	vcyl(parent, "Cactus", x, h / 2, z, 2.4, h,
		CACTUS, Enum.Material.SmoothPlastic)
	for _, side in ipairs({ -1, 1 }) do
		vcyl(parent, "CactusArm", x + side * 2.6, h * 0.62, z,
			1.6, h * 0.4, CACTUS, Enum.Material.SmoothPlastic)
		box(parent, "CactusElbow", x + side * 1.4, h * 0.45, z,
			2.8, 1.6, 1.6, CACTUS)
	end
end

local function ruinedBuilding(parent, x, z, w, d, h, yaw)
	local color = rng:NextNumber() < 0.5 and BUILDING or BUILDING2
	local body = box(parent, "RuinedBuilding", x, h / 2, z, w, h, d,
		color, Enum.Material.Concrete, yaw)
	-- Tetto crollato inclinato
	box(parent, "BrokenRoof", x, h + 1, z, w * 0.9, 1.5, d * 0.7,
		ROCK_DARK, Enum.Material.Concrete, yaw + rand(-6, 6))
	-- Finestre scure su due facciate
	local rows = math.max(2, math.floor(h / 12))
	local cols = math.max(2, math.floor(w / 10))
	for r = 1, rows do
		for c = 1, cols do
			if rng:NextNumber() < 0.75 then
				local lx = -w / 2 + (c - 0.5) * (w / cols)
				local ly = 6 + (r - 1) * 12
				local cf = CFrame.new(x, 0, z)
					* CFrame.Angles(0, math.rad(yaw), 0)
					* CFrame.new(lx, ly, -d / 2 - 0.15)
				local win = part(parent, "Window",
					Vector3.new(4, 6, 0.3), cf, WINDOW,
					Enum.Material.Glass)
				win.CanCollide = false
			end
		end
	end
	-- Macerie alla base
	for _ = 1, 4 do
		rock(parent, x + rand(-w / 2 - 6, w / 2 + 6),
			z + rand(-d / 2 - 6, d / 2 + 6), rand(1.5, 3.5))
	end
	return body
end

local function house(parent, x, z, yaw)
	table.insert(houseSpots, { x, z })
	box(parent, "House", x, 7, z, 26, 14, 20, Color3.fromRGB(196, 178, 150),
		Enum.Material.Wood, yaw)
	local roofCf = CFrame.new(x, 19, z) * CFrame.Angles(0, math.rad(yaw), 0)
	wedge(parent, "RoofA", Vector3.new(28, 10, 11),
		roofCf * CFrame.new(0, 0, -5.5), ROOF, Enum.Material.Wood)
	wedge(parent, "RoofB", Vector3.new(28, 10, 11),
		roofCf * CFrame.new(0, 0, 5.5) * CFrame.Angles(0, math.rad(180), 0),
		ROOF, Enum.Material.Wood)
	box(parent, "RoofRidge", x, 24.2, z, 28.5, 0.8, 1.6,
		ROCK_DARK, Enum.Material.Wood, yaw)
	local doorCf = CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
		* CFrame.new(0, 5, -10.2)
	part(parent, "Door", Vector3.new(5, 10, 0.4), doorCf, TRUNK,
		Enum.Material.Wood)
end

local function wreckedCar(parent, x, z, yaw)
	local colors = { RUST, Color3.fromRGB(90, 110, 130),
		Color3.fromRGB(120, 120, 116), Color3.fromRGB(96, 84, 70) }
	local color = colors[rng:NextInteger(1, #colors)]
	box(parent, "CarBody", x, 2.2, z, 6, 2.6, 13, color, Enum.Material.Metal, yaw)
	box(parent, "CarCabin", x, 4.6, z, 5.4, 2.4, 6.5, WINDOW,
		Enum.Material.Glass, yaw)
	for _, dx in ipairs({ -2.8, 2.8 }) do
		for _, dz in ipairs({ -4.2, 4.2 }) do
			local cf = CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
				* CFrame.new(dx, 1.4, dz) * CFrame.Angles(0, 0, math.rad(90))
			part(parent, "Wheel", Vector3.new(1.2, 2.8, 2.8), cf,
				Color3.fromRGB(30, 30, 32), Enum.Material.Rubber,
				Enum.PartType.Cylinder)
		end
	end
end

local function setupLighting()
	Lighting.ClockTime = 16.8
	Lighting.Brightness = 2.2
	Lighting.FogColor = Color3.fromRGB(196, 214, 226)
	Lighting.FogStart = 500
	Lighting.FogEnd = 2200
	Lighting.Ambient = Color3.fromRGB(120, 126, 130)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 156, 158)
	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("BloomEffect") or child:IsA("Atmosphere") then
			child:Destroy()
		end
	end
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "BOBAtmosphere"
	atmosphere.Density = 0.25
	atmosphere.Offset = 0.4
	atmosphere.Color = Color3.fromRGB(210, 224, 234)
	atmosphere.Decay = Color3.fromRGB(120, 140, 160)
	atmosphere.Parent = Lighting
end

function Arena.Build()
	setupLighting()

	local old = Workspace:FindFirstChild("BOBWorld")
	if old then
		old:Destroy()
	end
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end
	for _, child in ipairs(Workspace:GetChildren()) do
		if child:IsA("SpawnLocation") then
			child:Destroy()
		end
	end

	local world = Instance.new("Folder")
	world.Name = "BOBWorld"
	world.Parent = Workspace

	-- Oceano e base dell'isola (~1400 stud di diametro) --------------------
	local ocean = box(world, "Ocean", 0, -5, 0, 4200, 2, 4200,
		OCEAN, Enum.Material.Glass)
	ocean.Transparency = 0.15
	ocean.CanCollide = false
	disc(world, "IslandBase", 0, 0, 0, 1400, 10, SAND, Enum.Material.Sand)
	disc(world, "IslandShelf", 0, -1.5, 0, 1520, 6, SAND_DARK,
		Enum.Material.Sand)

	-- Suoli di zona (dischi sovrapposti a quote sfalsate di 0.18: niente
	-- superfici complanari, altrimenti ai confini si vede flicker) ---------
	disc(world, "DesertGround", 0, 0.60, -430, 820, 2, SAND, Enum.Material.Sand)
	disc(world, "GrasslandGround", -430, 0.78, 60, 760, 2, GRASS,
		Enum.Material.Grass)
	disc(world, "FieldsGround", 440, 0.96, -40, 720, 2, FIELD,
		Enum.Material.Grass)
	disc(world, "ForestGround", 330, 1.14, 400, 680, 2, FOREST_FLOOR,
		Enum.Material.Grass)
	disc(world, "MountainsGround", -160, 1.32, 480, 760, 2,
		Color3.fromRGB(116, 108, 96), Enum.Material.Rock)

	-- DESERT (nord) ----------------------------------------------------------
	for _ = 1, 26 do
		local x, z = rand(-480, 480), rand(-640, -240)
		if x * x + z * z < 650 * 650 then
			hill(world, "Dune", x, z, rand(50, 110), rand(8, 20),
				rng:NextNumber() < 0.5 and SAND or SAND_DARK,
				Enum.Material.Sand)
		end
	end
	-- Formazioni rocciose con grotte (archi di roccia)
	for _, spot in ipairs({ { -260, -470 }, { 40, -540 }, { 300, -430 } }) do
		local x, z = spot[1], spot[2]
		hill(world, "RockFormation", x, z, 70, 46, ROCK, Enum.Material.Rock)
		hill(world, "RockFormation", x + 55, z + 20, 48, 32, ROCK_DARK,
			Enum.Material.Rock)
		box(world, "CaveMouth", x, 9, z + 62, 26, 18, 6,
			Color3.fromRGB(28, 24, 20), Enum.Material.Rock)
	end
	for _ = 1, 40 do
		local x, z = rand(-560, 560), rand(-660, -230)
		if x * x + z * z < 660 * 660 then
			cactus(world, x, z)
		end
	end
	for _ = 1, 30 do
		rock(world, rand(-580, 580), rand(-660, -230), rand(2, 6))
	end
	sign(world, "DESERT", 0, 16, -300, 70, 0)

	-- GRASSLAND (ovest) ------------------------------------------------------
	for _ = 1, 18 do
		hill(world, "GrassHill", rand(-640, -260), rand(-220, 340),
			rand(60, 120), rand(10, 24),
			rng:NextNumber() < 0.5 and GRASS or GRASS_DARK,
			Enum.Material.Grass)
	end
	for _ = 1, 34 do
		local x, z = rand(-650, -250), rand(-260, 380)
		if x * x + z * z < 670 * 670 then
			leafTree(world, x, z, rand(0.9, 1.5))
		end
	end
	for _ = 1, 22 do
		rock(world, rand(-650, -260), rand(-260, 380), rand(2, 5))
	end
	sign(world, "GRASSLAND", -360, 16, 40, 84, 90)

	-- FIELDS (est) -----------------------------------------------------------
	for row = 0, 9 do
		local z = -210 + row * 34
		for x = 300, 600, 26 do
			if rng:NextNumber() < 0.85 then
				box(world, "CropRow", x + rand(-3, 3), 0.9, z, 20, 1.8, 7,
					row % 2 == 0 and CROP or GRASS_DARK, Enum.Material.Grass,
					rand(-4, 4))
			end
		end
	end
	house(world, 420, -260, 12)
	house(world, 520, -190, -18)
	house(world, 470, 150, 30)
	house(world, 590, 60, -8)
	for _ = 1, 16 do
		local x, z = rand(300, 620), rand(-240, 220)
		part(world, "HayBale", Vector3.new(7, 9, 9),
			CFrame.new(x, 4.5, z) * CFrame.Angles(0, rand(0, 6.28), math.rad(90)),
			CROP, Enum.Material.Grass, Enum.PartType.Cylinder)
	end
	for _ = 1, 18 do
		leafTree(world, rand(280, 640), rand(-280, 260), rand(0.9, 1.4))
	end
	sign(world, "FIELDS", 380, 16, -60, 64, -90)

	-- FOREST (sud-est): 120 pini ---------------------------------------------
	for _ = 1, 120 do
		local x, z = rand(120, 640), rand(230, 640)
		if x * x + z * z < 670 * 670 then
			pineTree(world, x, z, rand(0.9, 1.7))
		end
	end
	for _ = 1, 20 do
		rock(world, rand(140, 620), rand(250, 620), rand(2, 5))
	end
	sign(world, "FOREST", 300, 16, 330, 64, 35)

	-- MOUNTAINS (sud): grandi cime innevate ----------------------------------
	local peaks = {
		{ -520, 430, 150, 95 }, { -350, 540, 180, 130 }, { -140, 590, 200, 150 },
		{ 60, 600, 170, 120 }, { -460, 300, 120, 75 }, { -240, 420, 140, 95 },
		{ -40, 480, 130, 85 },
	}
	for _, peak in ipairs(peaks) do
		local x, z, r, h = peak[1], peak[2], peak[3], peak[4]
		hill(world, "Mountain", x, z, r, h, ROCK_DARK, Enum.Material.Rock)
		hill(world, "MountainMid", x + r * 0.25, z - r * 0.2, r * 0.62,
			h * 0.78, ROCK, Enum.Material.Rock)
		-- Calotta innevata
		part(world, "SnowCap", Vector3.new(r * 0.85, h * 0.55, r * 0.85),
			CFrame.new(x, h * 0.72, z), SNOW, Enum.Material.Snow,
			Enum.PartType.Ball)
	end
	for _ = 1, 46 do
		local x, z = rand(-640, 160), rand(280, 640)
		if x * x + z * z < 670 * 670 then
			pineTree(world, x, z, rand(0.8, 1.3))
		end
	end
	sign(world, "MOUNTAINS", -220, 16, 330, 84, -25)

	-- Fiume dal centro verso sud + IRON BRIDGE rosso -------------------------
	local riverPoints = {
		{ 0, 190 }, { 18, 280 }, { 42, 370 }, { 38, 460 },
		{ 58, 550 }, { 70, 660 },
	}
	for i = 1, #riverPoints - 1 do
		local a, b = riverPoints[i], riverPoints[i + 1]
		local mx, mz = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local length = math.sqrt(dx * dx + dz * dz) + 30
		local yaw = math.deg(math.atan2(dx, dz))
		local seg = box(world, "River", mx, 0.9, mz, 38, 1.2, length,
			RIVER, Enum.Material.Glass, yaw)
		seg.Transparency = 0.25
		seg.CanCollide = false
		box(world, "RiverBank", mx, 0.55, mz, 48, 1, length,
			SAND_DARK, Enum.Material.Sand, yaw)
	end
	-- Ponte di ferro rosso a z = 430, attraversa il fiume in direzione EW
	local bridgeZ, bridgeX, deckY = 430, 40, 11
	box(world, "BridgeDeck", bridgeX, deckY, bridgeZ, 150, 2.5, 18,
		BRIDGE_RED, Enum.Material.Metal)
	for _, side in ipairs({ -8.2, 8.2 }) do
		box(world, "BridgeRail", bridgeX, deckY + 4.5, bridgeZ + side,
			150, 1, 1, BRIDGE_RED, Enum.Material.Metal)
		for x = -70, 70, 14 do
			box(world, "BridgePost", bridgeX + x, deckY + 2.4,
				bridgeZ + side, 1, 4.8, 1, BRIDGE_RED, Enum.Material.Metal)
		end
		-- Arco a segmenti sopra l'impalcato
		for i = 0, 11 do
			local t1 = i / 12
			local t2 = (i + 1) / 12
			local x1 = -66 + t1 * 132
			local x2 = -66 + t2 * 132
			local y1 = deckY + 2 + math.sin(t1 * math.pi) * 26
			local y2 = deckY + 2 + math.sin(t2 * math.pi) * 26
			local mx, my = bridgeX + (x1 + x2) / 2, (y1 + y2) / 2
			local segLen = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2) + 1
			local pitch = math.deg(math.atan2(y2 - y1, x2 - x1))
			part(world, "BridgeArch", Vector3.new(segLen, 2.2, 2.2),
				CFrame.new(mx, my, bridgeZ + side)
					* CFrame.Angles(0, 0, math.rad(pitch)),
				BRIDGE_RED, Enum.Material.Metal)
		end
	end
	for _, px in ipairs({ -52, 52 }) do
		box(world, "BridgePier", bridgeX + px, deckY / 2, bridgeZ,
			8, deckY, 14, CONCRETE, Enum.Material.Concrete)
	end
	wedge(world, "BridgeRampW", Vector3.new(16, deckY, 44),
		CFrame.new(bridgeX - 97, deckY / 2, bridgeZ)
			* CFrame.Angles(0, math.rad(-90), 0),
		BRIDGE_RED, Enum.Material.Metal)
	wedge(world, "BridgeRampE", Vector3.new(16, deckY, 44),
		CFrame.new(bridgeX + 97, deckY / 2, bridgeZ)
			* CFrame.Angles(0, math.rad(90), 0),
		BRIDGE_RED, Enum.Material.Metal)
	sign(world, "IRON BRIDGE", bridgeX - 120, 16, bridgeZ - 26, 76, 0)

	-- RUINED CITY (centro, disco ~470) ---------------------------------------
	disc(world, "CityGround", 0, 1.50, 0, 470, 2.2, CONCRETE,
		Enum.Material.Concrete)
	box(world, "RoadEW", 0, 1.68, 0, 470, 0.3, 34, ASPHALT,
		Enum.Material.Asphalt)
	box(world, "RoadNS", 0, 1.80, 0, 34, 0.3, 470, ASPHALT,
		Enum.Material.Asphalt)
	for x = -220, 220, 28 do
		if math.abs(x) > 24 then
			box(world, "RoadLine", x, 1.90, 0, 12, 0.1, 1.4, WHITE)
		end
	end
	for z = -220, 220, 28 do
		if math.abs(z) > 24 then
			box(world, "RoadLine", 0, 2.02, z, 1.4, 0.1, 12, WHITE)
		end
	end
	-- Piazza circolare centrale
	disc(world, "Plaza", 0, 2.05, 0, 150, 1.2, Color3.fromRGB(158, 152, 142),
		Enum.Material.Concrete)
	disc(world, "PlazaRing", 0, 2.30, 0, 96, 1.2, Color3.fromRGB(120, 114, 104),
		Enum.Material.Concrete)

	-- Torre centrale alta ~220 stud
	vcyl(world, "CentralTower", 0, 97, 0, 44, 190,
		BUILDING2, Enum.Material.Concrete)
	vcyl(world, "TowerCrown", 0, 196, 0, 54, 14,
		ROCK_DARK, Enum.Material.Concrete)
	vcyl(world, "TowerSpire", 0, 222, 0, 7, 46,
		ROCK_DARK, Enum.Material.Metal)
	for level = 1, 12 do
		local y = 14 + level * 14
		for i = 0, 7 do
			local angle = i / 8 * math.pi * 2
			local wx, wz = math.cos(angle) * 22.4, math.sin(angle) * 22.4
			local win = part(world, "TowerWindow", Vector3.new(5, 8, 0.4),
				CFrame.new(wx, y, wz)
					* CFrame.Angles(0, -angle + math.pi / 2, 0),
				WINDOW, Enum.Material.Glass)
			win.CanCollide = false
		end
	end
	-- Edifici satellite della torre
	ruinedBuilding(world, -62, -58, 34, 34, 92, 18)
	ruinedBuilding(world, 66, -50, 30, 30, 74, -12)
	ruinedBuilding(world, -58, 64, 32, 32, 64, -20)
	ruinedBuilding(world, 62, 60, 28, 28, 52, 14)

	-- Anelli di edifici in rovina
	for ring = 1, 2 do
		local radius = ring == 1 and 128 or 188
		local count = ring == 1 and 10 or 14
		for i = 0, count - 1 do
			local angle = i / count * math.pi * 2 + ring * 0.22
			local x = math.cos(angle) * radius
			local z = math.sin(angle) * radius
			-- Lascia libere le strade EW/NS (spawn e rotte)
			if math.abs(x) > 34 and math.abs(z) > 34 then
				ruinedBuilding(world, x, z, rand(30, 46), rand(30, 46),
					rand(36, ring == 1 and 96 or 68),
					math.deg(-angle) + rand(-10, 10))
			end
		end
	end
	-- Relitti auto sulle strade
	wreckedCar(world, -150, 8, 84)
	wreckedCar(world, -84, -9, 96)
	wreckedCar(world, 96, 9, -88)
	wreckedCar(world, 168, -8, 78)
	wreckedCar(world, 9, -142, 6)
	wreckedCar(world, -9, 128, -10)
	wreckedCar(world, 8, 196, 14)
	sign(world, "RUINED CITY", 0, 18, -252, 88, 0)

	-- Scogli in mare sul perimetro -------------------------------------------
	for i = 0, 23 do
		local angle = i / 24 * math.pi * 2 + rand(-0.08, 0.08)
		local r = rand(740, 860)
		rock(world, math.cos(angle) * r, math.sin(angle) * r, rand(8, 20))
	end

	-- Lobby + poligono (z = 1500) ---------------------------------------------
	local lobby = Vector3.new(0, 0, 1500)
	box(world, "LobbyFloor", lobby.X, -1, lobby.Z, 150, 2, 170,
		CONCRETE, Enum.Material.Concrete)
	box(world, "LobbyWall", lobby.X, 9, lobby.Z - 84, 150, 18, 3,
		BUILDING2, Enum.Material.Concrete)
	for _, side in ipairs({ -74, 74 }) do
		box(world, "LobbySideWall", lobby.X + side, 9, lobby.Z,
			3, 18, 170, BUILDING2, Enum.Material.Concrete)
	end
	for x = -45, 45, 30 do
		box(world, "LobbyCover", lobby.X + x, 3, lobby.Z - 20,
			14, 6, 3, WOOD, Enum.Material.Wood)
	end
	sign(world, "PROJECT BOB", lobby.X, 24, lobby.Z - 80, 80, 0)

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.CFrame = CFrame.new(lobby + Vector3.new(0, 0.5, 55))
	spawn.Color = Color3.fromRGB(96, 140, 84)
	spawn.Material = Enum.Material.Grass
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = world

	-- Ingresso SQUAD JAM in lobby: arco + pad arancione (toccalo per
	-- entrare in coda) e 6 postazioni squadra da 4 slot ciascuna.
	local squadTeamColors = {
		Color3.fromRGB(255, 140, 40), Color3.fromRGB(60, 170, 255),
		Color3.fromRGB(90, 210, 110), Color3.fromRGB(255, 80, 110),
		Color3.fromRGB(255, 215, 70), Color3.fromRGB(180, 120, 255),
	}
	local padX, padZ = lobby.X + 48, lobby.Z + 38
	for _, side in ipairs({ -9, 9 }) do
		box(world, "SquadJamArchPost", padX + side, 8, padZ,
			2.4, 16, 2.4, Color3.fromRGB(90, 62, 40), Enum.Material.Wood)
	end
	box(world, "SquadJamArchTop", padX, 17, padZ, 21, 2.4, 2.4,
		Color3.fromRGB(90, 62, 40), Enum.Material.Wood)
	sign(world, "SQUAD JAM", padX, 21.5, padZ, 30, 0)
	local squadPad = disc(world, "SquadJamPad", padX, 0.55, padZ, 15, 1.1,
		Color3.fromRGB(255, 140, 40), Enum.Material.SmoothPlastic)
	squadPad.CanCollide = false
	local squadSlots = {}
	for team = 1, 6 do
		local px = lobby.X - 62.5 + (team - 1) * 25
		local pz = lobby.Z + 68
		disc(world, "SquadPlatform" .. team, px, 0.45, pz, 20, 0.9,
			squadTeamColors[team], Enum.Material.SmoothPlastic)
		sign(world, "TEAM " .. team, px, 13, pz + 9, 17, 0)
		squadSlots[team] = {}
		for slot = 1, 4 do
			local sx = px + (slot % 2 == 1 and -4.5 or 4.5)
			local sz = pz + (slot <= 2 and -4.5 or 4.5)
			disc(world, "SquadSlot", sx, 0.75, sz, 5, 0.6,
				WHITE, Enum.Material.SmoothPlastic)
			squadSlots[team][slot] = CFrame.lookAt(
				Vector3.new(sx, 4, sz), Vector3.new(sx, 4, lobby.Z))
		end
	end

	local targets = {}
	for i = -2, 2 do
		local tx = lobby.X + i * 24
		local tz = lobby.Z - 58 - math.abs(i) * 6
		box(world, "TargetStand", tx, 2.5, tz, 1.4, 5, 1.4,
			TRUNK, Enum.Material.Wood)
		box(world, "TargetBoard", tx, 7, tz, 7, 7, 0.6,
			Color3.fromRGB(214, 84, 64), Enum.Material.Wood)
		table.insert(targets, Vector3.new(tx, 7, tz))
	end

	return {
		World = world,
		LobbySpawn = CFrame.new(lobby + Vector3.new(0, 4, 55)),
		DuelSpawns = {
			CFrame.lookAt(Vector3.new(-240, 4, 0), Vector3.new(0, 4, 0)),
			CFrame.lookAt(Vector3.new(240, 4, 0), Vector3.new(0, 4, 0)),
		},
		TargetPositions = targets,
		SquadJamPad = squadPad,
		SquadJamSlots = squadSlots,
		-- Spawn squadra casuali sulla mappa (zone diverse, distanziati).
		SquadJamSpawns = {
			Vector3.new(-180, 5, -420), -- deserto ovest
			Vector3.new(240, 5, -380), -- deserto est
			Vector3.new(-300, 5, 0), -- margine citta / prateria
			Vector3.new(330, 5, -40), -- campi
			Vector3.new(470, 5, 170), -- campi sud / foresta nord
			Vector3.new(330, 5, 430), -- foresta
			Vector3.new(-40, 5, 430), -- ponte di ferro (riva ovest)
			Vector3.new(-430, 5, 180), -- prateria sud
			Vector3.new(-200, 5, 300), -- piedi montagne
			Vector3.new(0, 5, -300), -- strada nord citta
		},
	}
end

return Arena
