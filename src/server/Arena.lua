-- ASHFALL DISTRICT: citta distopica costruita da codice (240 x 180 stud).
-- Layout dalla mappa tattica in assets/maps/: Crater Plaza centrale, Neon
-- Market a nord-est, Subway a sud-ovest, Canal con ponti a sud-est,
-- Elevated Rail diagonale interrotta, Sniper Tower ovest / Rooftop est,
-- spawn simmetrici e tre rotte (nord, centro, sud).
-- Lobby + poligono di tiro restano separati (x = 340).

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Arena = {}

local DARK = Color3.fromRGB(24, 28, 42)
local ROAD = Color3.fromRGB(30, 36, 54)
local PLAZA = Color3.fromRGB(42, 50, 72)
local BUILDING = Color3.fromRGB(38, 46, 68)
local BUILDING2 = Color3.fromRGB(52, 62, 88)
local COVER = Color3.fromRGB(58, 70, 100)
local CYAN = Color3.fromRGB(0, 229, 255)
local MAGENTA = Color3.fromRGB(255, 45, 120)
local AMBER = Color3.fromRGB(255, 205, 80)
local WHITE = Color3.fromRGB(235, 242, 255)
local WATER = Color3.fromRGB(12, 70, 100)

local function part(parent, name, size, cframe, color, material, transparency)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function box(parent, name, x, y, z, sx, sy, sz, color, material)
	return part(parent, name, Vector3.new(sx, sy, sz),
		CFrame.new(x, y, z), color, material)
end

local function neon(parent, name, size, cframe, color)
	local p = part(parent, name, size, cframe, color, Enum.Material.Neon, 0)
	p.CanCollide = false
	return p
end

local function wedge(parent, name, size, cframe, color)
	local p = Instance.new("WedgePart")
	p.Name = name
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = Enum.Material.Metal
	p.Anchored = true
	p.CanCollide = true
	p.Parent = parent
	return p
end

-- Rampa che sale verso -Z locale, ruotabile con yaw (gradi).
local function ramp(parent, x, y, z, width, height, length, yaw, color)
	return wedge(parent, "Ramp", Vector3.new(width, height, length),
		CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw or 0), 0),
		color or COVER)
end

local function sign(parent, text, x, y, z, width, yaw, color)
	local board = part(parent, "Sign", Vector3.new(width, 4.5, 0.6),
		CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw or 0), 0),
		DARK, Enum.Material.Metal)
	board.CanCollide = false
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = color or CYAN
	label.Parent = gui
	return board
end

local function streetLight(parent, x, z, color)
	box(parent, "LampPost", x, 6, z, 0.5, 12, 0.5, DARK, Enum.Material.Metal)
	local lamp = neon(parent, "Lamp", Vector3.new(1.6, 0.5, 1.6),
		CFrame.new(x, 12.2, z), color)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = 1.4
	light.Range = 42
	light.Parent = lamp
end

local function crate(parent, x, z, sx, sy, sz, accent, yaw)
	local cf = CFrame.new(x, sy / 2, z) * CFrame.Angles(0, math.rad(yaw or 0), 0)
	part(parent, "Cover", Vector3.new(sx, sy, sz), cf, COVER, Enum.Material.Metal)
	neon(parent, "CoverAccent", Vector3.new(sx + 0.12, 0.2, sz + 0.12),
		cf * CFrame.new(0, sy / 2 + 0.06, 0), accent)
end

-- Edificio distrutto: blocco con tetto, finestre neon e bordo luminoso.
local function building(parent, x, z, w, d, h, accent, seed)
	local body = (seed % 2 == 0) and BUILDING or BUILDING2
	box(parent, "Building", x, h / 2, z, w, h, d, body, Enum.Material.Concrete)
	box(parent, "Roof", x, h + 0.4, z, w + 1.2, 0.8, d + 1.2, DARK, Enum.Material.Metal)
	neon(parent, "RoofEdge", Vector3.new(w + 1.3, 0.25, 0.35),
		CFrame.new(x, h + 0.9, z - d / 2 - 0.5), accent)
	for i = 1, 7 do
		local wx = x - w / 2 + 4 + ((i * 37 + seed * 53) % math.max(8, w - 8))
		local wy = 5 + ((i * 29 + seed * 17) % math.max(6, h - 9))
		local color = ((i + seed) % 3 == 0) and MAGENTA or CYAN
		neon(parent, "Window", Vector3.new(2.6, 1.6, 0.2),
			CFrame.new(wx, wy, z - d / 2 - 0.12), color)
		neon(parent, "Window", Vector3.new(2.6, 1.6, 0.2),
			CFrame.new(wx, wy, z + d / 2 + 0.12), color)
	end
	crate(parent, x - w / 2 - 3, z + d / 4, 5, 3, 5, accent, seed * 20)
end

-- Relitto d'auto come copertura bassa.
local function wreck(parent, x, z, yaw, accent)
	local cf = CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	part(parent, "Wreck", Vector3.new(11, 2.2, 5), cf * CFrame.new(0, 1.6, 0),
		Color3.fromRGB(70, 58, 66), Enum.Material.Metal)
	part(parent, "WreckCabin", Vector3.new(5.5, 2, 4.4), cf * CFrame.new(-0.5, 3.6, 0),
		DARK, Enum.Material.Metal)
	neon(parent, "WreckLight", Vector3.new(0.4, 0.7, 3.6),
		cf * CFrame.new(5.6, 1.8, 0), accent)
	for _, offset in ipairs({ { -3.8, -2.6 }, { 3.8, -2.6 }, { -3.8, 2.6 }, { 3.8, 2.6 } }) do
		local wheel = part(parent, "Wheel", Vector3.new(0.8, 2.2, 2.2),
			cf * CFrame.new(offset[1], 1.1, offset[2])
				* CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(14, 15, 20), Enum.Material.SmoothPlastic)
		wheel.Shape = Enum.PartType.Cylinder
	end
end

local function setupLighting()
	Lighting.ClockTime = 19.7 -- notte urbana
	Lighting.Brightness = 1.7
	Lighting.Ambient = Color3.fromRGB(58, 66, 104)
	Lighting.OutdoorAmbient = Color3.fromRGB(72, 82, 130)
	Lighting.FogColor = Color3.fromRGB(14, 18, 36)
	Lighting.FogStart = 160
	Lighting.FogEnd = 620

	if not Lighting:FindFirstChild("BOBAtmosphere") then
		local atmosphere = Instance.new("Atmosphere")
		atmosphere.Name = "BOBAtmosphere"
		atmosphere.Density = 0.34
		atmosphere.Color = Color3.fromRGB(110, 140, 215)
		atmosphere.Decay = Color3.fromRGB(26, 30, 64)
		atmosphere.Parent = Lighting
	end
	if not Lighting:FindFirstChild("BOBBloom") then
		local bloom = Instance.new("BloomEffect")
		bloom.Name = "BOBBloom"
		bloom.Intensity = 0.6
		bloom.Size = 30
		bloom.Threshold = 0.8
		bloom.Parent = Lighting
	end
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

	-- Suolo urbano 240 x 180 (x: -120..120, z: -90..90) -------------------
	box(world, "CityFloor", 0, -1, 0, 240, 2, 180, ROAD, Enum.Material.Concrete)
	box(world, "AvenueEW", 0, 0.06, 0, 240, 0.12, 26, Color3.fromRGB(38, 46, 70),
		Enum.Material.Concrete)
	box(world, "AvenueNS", 0, 0.06, 0, 26, 0.12, 180, Color3.fromRGB(38, 46, 70),
		Enum.Material.Concrete)
	for x = -110, 110, 16 do
		neon(world, "RoadLine", Vector3.new(7, 0.1, 0.5), CFrame.new(x, 0.16, 0), WHITE)
	end
	for z = -80, 80, 16 do
		neon(world, "RoadLine", Vector3.new(0.5, 0.1, 7), CFrame.new(0, 0.16, z), WHITE)
	end

	-- Crater Plaza centrale --------------------------------------------------
	local plaza = part(world, "CraterPlaza", Vector3.new(1.2, 78, 78),
		CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
		PLAZA, Enum.Material.Concrete)
	plaza.Shape = Enum.PartType.Cylinder
	local crater = part(world, "Crater", Vector3.new(1.5, 44, 44),
		CFrame.new(0, 0.75, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(24, 28, 44), Enum.Material.Slate)
	crater.Shape = Enum.PartType.Cylinder
	local ring = part(world, "PlazaRing", Vector3.new(0.35, 79, 79),
		CFrame.new(0, 1.25, 0) * CFrame.Angles(0, 0, math.rad(90)),
		MAGENTA, Enum.Material.Neon)
	ring.Shape = Enum.PartType.Cylinder
	ring.CanCollide = false
	for i, data in ipairs({
		{ x = 0, z = 0, h = 30, tilt = 7, yaw = 0 },
		{ x = -6, z = 4, h = 20, tilt = -12, yaw = 50 },
		{ x = 6, z = 5, h = 15, tilt = 14, yaw = -40 },
		{ x = 2, z = -7, h = 11, tilt = -9, yaw = 110 },
	}) do
		part(world, "MonumentShard", Vector3.new(5.5, data.h, 3),
			CFrame.new(data.x, data.h / 2 + 1, data.z)
				* CFrame.Angles(math.rad(data.tilt), math.rad(data.yaw), 0),
			Color3.fromRGB(66, 78, 108), Enum.Material.Slate)
		neon(world, "ShardGlow", Vector3.new(0.7, data.h * 0.8, 0.7),
			CFrame.new(data.x, data.h / 2 + 1, data.z)
				* CFrame.Angles(math.rad(data.tilt), math.rad(data.yaw), 0),
			i % 2 == 0 and MAGENTA or CYAN)
	end
	for _, data in ipairs({
		{ -30, -24 }, { 30, -24 }, { -30, 24 }, { 30, 24 },
		{ 0, -36 }, { 0, 36 }, { -38, 0 }, { 38, 0 },
	}) do
		crate(world, data[1], data[2], 9, 3.4, 4, MAGENTA,
			math.deg(math.atan2(data[2], data[1])))
	end
	sign(world, "CRATER PLAZA", 0, 13, -42, 30, 0, MAGENTA)

	-- Isolati / edifici (rotte libere: nord z=-52, centro z=0, sud z=52) -----
	building(world, -82, -66, 52, 36, 34, CYAN, 1)
	building(world, -34, -70, 36, 30, 26, MAGENTA, 2)
	building(world, 34, -70, 36, 30, 30, CYAN, 3)
	building(world, -82, 68, 46, 34, 24, MAGENTA, 4)
	building(world, -34, 70, 34, 28, 20, CYAN, 5)
	building(world, -58, -30, 30, 24, 22, CYAN, 6)
	building(world, 58, -30, 30, 24, 22, MAGENTA, 7)
	building(world, -58, 32, 30, 24, 18, MAGENTA, 8)
	sign(world, "RUINED TOWERS", -82, 16, -47, 30, 0, CYAN)
	sign(world, "HOTEL RUINS", 34, 15, -54, 26, 0, CYAN)
	sign(world, "DEPOT", -34, 11, 55, 18, 180, AMBER)

	-- Neon Market (nord-est) ---------------------------------------------------
	for i, data in ipairs({
		{ 66, -66 }, { 84, -66 }, { 102, -66 },
		{ 66, -48 }, { 84, -48 }, { 102, -48 },
	}) do
		local accent = i % 2 == 0 and CYAN or MAGENTA
		box(world, "Stall", data[1], 2.2, data[2], 13, 4.4, 8, COVER, Enum.Material.Wood)
		wedge(world, "StallCanopy", Vector3.new(15, 3, 10),
			CFrame.new(data[1], 6.2, data[2]) * CFrame.Angles(0, math.rad(90), 0),
			i % 2 == 0 and Color3.fromRGB(90, 40, 80) or Color3.fromRGB(24, 80, 96))
		neon(world, "StallLight", Vector3.new(13.4, 0.35, 0.35),
			CFrame.new(data[1], 4.9, data[2] + 4.4), accent)
		crate(world, data[1] - 9, data[2] + 7, 4.5, 3, 4.5, accent, i * 15)
	end
	sign(world, "NEON MARKET", 84, 13, -76, 30, 0, MAGENTA)
	streetLight(world, 60, -38, MAGENTA)
	streetLight(world, 108, -38, CYAN)

	-- Subway (sud-ovest) --------------------------------------------------------
	box(world, "SubwayPit", -84, 0.4, 40, 30, 0.8, 20, Color3.fromRGB(12, 34, 50),
		Enum.Material.Concrete)
	for i = 0, 4 do
		box(world, "SubwayStep", -84, 0.5 + i * 0.55, 48 - i * 3.4,
			22, 1, 3.4, COVER, Enum.Material.Concrete)
	end
	box(world, "SubwayArchL", -97, 6, 32, 2.4, 12, 2.4, DARK, Enum.Material.Metal)
	box(world, "SubwayArchR", -71, 6, 32, 2.4, 12, 2.4, DARK, Enum.Material.Metal)
	box(world, "SubwayArchTop", -84, 12.6, 32, 30, 2.2, 3, DARK, Enum.Material.Metal)
	sign(world, "SUBWAY", -84, 16.5, 32, 22, 0, CYAN)
	neon(world, "SubwayGlow", Vector3.new(24, 0.3, 0.3), CFrame.new(-84, 11.2, 32), CYAN)
	crate(world, -62, 52, 7, 4, 5, CYAN, 20)
	crate(world, -104, 24, 6, 3.4, 6, MAGENTA, -15)

	-- Canal (sud-est) ------------------------------------------------------------
	local canalWater = box(world, "CanalWater", 76, -1.6, 68, 88, 1.2, 40,
		WATER, Enum.Material.Glass)
	canalWater.Transparency = 0.25
	box(world, "CanalWallN", 76, 1, 47.5, 88, 4, 3, BUILDING, Enum.Material.Concrete)
	box(world, "CanalWallS", 76, 1, 88.5, 88, 4, 3, BUILDING, Enum.Material.Concrete)
	neon(world, "CanalEdge", Vector3.new(88, 0.3, 0.4), CFrame.new(76, 3.1, 47.5), CYAN)
	for _, bx in ipairs({ 52, 100 }) do
		box(world, "Bridge", bx, 2.6, 68, 13, 1.4, 46, COVER, Enum.Material.Metal)
		box(world, "BridgeRail", bx - 6.2, 4.4, 68, 0.6, 2.2, 46, DARK, Enum.Material.Metal)
		box(world, "BridgeRail", bx + 6.2, 4.4, 68, 0.6, 2.2, 46, DARK, Enum.Material.Metal)
		neon(world, "BridgeLight", Vector3.new(0.4, 0.3, 46),
			CFrame.new(bx - 6.2, 5.7, 68), CYAN)
		ramp(world, bx, 1.6, 42, 13, 3.2, 10, 0)
		ramp(world, bx, 1.6, 94, 13, 3.2, 10, 180)
	end
	sign(world, "CANAL", 76, 9, 46, 18, 0, CYAN)
	wreck(world, 70, 68, 24, CYAN)

	-- Elevated Rail diagonale, interrotta sopra la plaza ----------------------
	local function railSegment(x1, z1, x2, z2)
		local length = math.sqrt((x2 - x1) ^ 2 + (z2 - z1) ^ 2)
		local yaw = math.deg(math.atan2(x2 - x1, z2 - z1))
		local cf = CFrame.new((x1 + x2) / 2, 17, (z1 + z2) / 2)
			* CFrame.Angles(0, math.rad(yaw), 0)
		part(world, "RailDeck", Vector3.new(9, 1.6, length), cf,
			Color3.fromRGB(44, 52, 76), Enum.Material.Metal)
		for _, side in ipairs({ -2.6, 2.6 }) do
			neon(world, "RailLine", Vector3.new(0.45, 0.3, length),
				cf * CFrame.new(side, 1, 0), CYAN)
			part(world, "RailGuard", Vector3.new(0.5, 2.4, length),
				cf * CFrame.new(side * 1.65, 1.6, 0), DARK, Enum.Material.Metal)
		end
		for t = 0.08, 0.95, 0.16 do
			local px = x1 + (x2 - x1) * t
			local pz = z1 + (z2 - z1) * t
			box(world, "RailPillar", px, 8, pz, 4.5, 16, 4.5, BUILDING,
				Enum.Material.Concrete)
		end
		part(world, "RailBroken", Vector3.new(9, 1.4, 12),
			CFrame.new(x2, 14.5, z2) * CFrame.Angles(math.rad(24), math.rad(yaw), 0),
			Color3.fromRGB(44, 52, 76), Enum.Material.Metal)
	end
	railSegment(-112, -78, -36, -27)
	railSegment(36, 27, 112, 78)
	ramp(world, -112, 8.5, -58, 9, 17, 34, 180)
	ramp(world, 112, 8.5, 58, 9, 17, 34, 0)
	sign(world, "ELEVATED RAIL", -74, 24, -52, 30, 35, CYAN)

	-- Sniper Tower ovest / Rooftop est ----------------------------------------
	local function perch(x, z, accent, name)
		for _, offset in ipairs({ { -7, -7 }, { 7, -7 }, { -7, 7 }, { 7, 7 } }) do
			box(world, "PerchLeg", x + offset[1], 9, z + offset[2], 2, 18, 2,
				DARK, Enum.Material.Metal)
		end
		box(world, "PerchDeck", x, 18.6, z, 19, 1.4, 19, COVER, Enum.Material.Metal)
		box(world, "PerchCabin", x, 22.4, z - 4, 13, 6.2, 9, BUILDING, Enum.Material.Metal)
		neon(world, "PerchWindow", Vector3.new(11, 2.2, 0.3),
			CFrame.new(x, 23.4, z + 0.7), accent)
		box(world, "PerchRoof", x, 26, z - 4, 15, 0.8, 11, DARK, Enum.Material.Metal)
		neon(world, "PerchEdge", Vector3.new(19.3, 0.3, 0.4),
			CFrame.new(x, 19.5, z + 9.6), accent)
		sign(world, name, x, 29.5, z - 4, 24, 0, accent)
	end
	perch(-92, -18, CYAN, "SNIPER TOWER")
	ramp(world, -92, 9, 8, 8, 18, 36, 180)
	perch(92, -18, MAGENTA, "ROOFTOP")
	ramp(world, 92, 9, 8, 8, 18, 36, 180)

	-- Coperture e relitti sulle rotte ------------------------------------------
	wreck(world, -46, -52, 8, MAGENTA)
	wreck(world, 46, 52, 172, CYAN)
	wreck(world, -70, 14, 90, CYAN)
	wreck(world, 70, -14, 90, MAGENTA)
	for _, data in ipairs({
		{ -88, -52, CYAN }, { 88, 52, MAGENTA }, { -20, -52, MAGENTA },
		{ 20, 52, CYAN }, { -88, 52, MAGENTA }, { 24, -30, CYAN },
		{ -24, 30, MAGENTA },
	}) do
		crate(world, data[1], data[2], 8, 4.2, 5, data[3], 0)
	end
	streetLight(world, -52, -14, CYAN)
	streetLight(world, 52, 14, MAGENTA)
	streetLight(world, -14, 52, MAGENTA)
	streetLight(world, 14, -52, CYAN)
	streetLight(world, -108, 30, CYAN)
	streetLight(world, 108, -30, MAGENTA)

	-- Perimetro ------------------------------------------------------------------
	local wallColor = Color3.fromRGB(45, 90, 140)
	part(world, "WallNorth", Vector3.new(244, 30, 2), CFrame.new(0, 15, -91),
		wallColor, Enum.Material.ForceField, 0.6)
	part(world, "WallSouth", Vector3.new(244, 30, 2), CFrame.new(0, 15, 91),
		wallColor, Enum.Material.ForceField, 0.6)
	part(world, "WallEast", Vector3.new(2, 30, 184), CFrame.new(121, 15, 0),
		wallColor, Enum.Material.ForceField, 0.6)
	part(world, "WallWest", Vector3.new(2, 30, 184), CFrame.new(-121, 15, 0),
		wallColor, Enum.Material.ForceField, 0.6)
	sign(world, "ASHFALL DISTRICT", 0, 20, -89.5, 52, 0, WHITE)

	-- Spawn A/B simmetrici -------------------------------------------------------
	for _, data in ipairs({
		{ x = -108, color = CYAN, name = "SPAWN A" },
		{ x = 108, color = MAGENTA, name = "SPAWN B" },
	}) do
		box(world, "SpawnPad", data.x, 0.35, 0, 16, 0.7, 16, DARK, Enum.Material.Metal)
		neon(world, "SpawnRing", Vector3.new(16.4, 0.3, 16.4),
			CFrame.new(data.x, 0.8, 0), data.color)
		sign(world, data.name, data.x, 9, -11, 18, 0, data.color)
		crate(world, data.x, -16, 10, 4.5, 4, data.color, 0)
		crate(world, data.x, 16, 10, 4.5, 4, data.color, 0)
	end

	-- Lobby + poligono di tiro, separati dalla mappa (x = 340) ------------------
	local lobbyCenter = Vector3.new(340, 0, 0)
	box(world, "LobbyFloor", lobbyCenter.X, -1, 0, 90, 2, 90, ROAD, Enum.Material.Metal)
	neon(world, "LobbyRing", Vector3.new(42, 0.15, 42),
		CFrame.new(lobbyCenter + Vector3.new(0, 0.08, 0)), CYAN)
	part(world, "LobbyWallBack", Vector3.new(90, 20, 2),
		CFrame.new(lobbyCenter + Vector3.new(0, 10, 45)), wallColor,
		Enum.Material.ForceField, 0.6)
	part(world, "LobbyWallLeft", Vector3.new(2, 20, 90),
		CFrame.new(lobbyCenter + Vector3.new(-45, 10, 0)), wallColor,
		Enum.Material.ForceField, 0.6)
	part(world, "LobbyWallRight", Vector3.new(2, 20, 90),
		CFrame.new(lobbyCenter + Vector3.new(45, 10, 0)), wallColor,
		Enum.Material.ForceField, 0.6)
	box(world, "RangeFloor", lobbyCenter.X, -1, -72, 90, 2, 55, ROAD, Enum.Material.Metal)
	box(world, "RangeBarrier", lobbyCenter.X, 1.5, -32, 70, 3, 2, COVER, Enum.Material.Metal)
	neon(world, "RangeSign", Vector3.new(30, 0.4, 0.4),
		CFrame.new(lobbyCenter + Vector3.new(0, 5, -32)), MAGENTA)

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = CFrame.new(lobbyCenter + Vector3.new(0, 0.5, 18))
	spawn.Color = CYAN
	spawn.Material = Enum.Material.Neon
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = world

	sign(world, "PROJECT BOB", lobbyCenter.X, 14, 43, 44, 180, WHITE)

	return {
		World = world,
		LobbySpawn = CFrame.new(lobbyCenter + Vector3.new(0, 4, 18)),
		DuelSpawns = {
			CFrame.lookAt(Vector3.new(-108, 4, 0), Vector3.new(0, 4, 0)),
			CFrame.lookAt(Vector3.new(108, 4, 0), Vector3.new(0, 4, 0)),
		},
		TargetPositions = {
			lobbyCenter + Vector3.new(-22, 3, -58),
			lobbyCenter + Vector3.new(0, 3, -72),
			lobbyCenter + Vector3.new(22, 3, -58),
		},
	}
end

return Arena
