-- Arena Duel + lobby/practice range, costruite da codice.
-- Cosi il prototipo funziona anche in una place vuota di Roblox Studio.

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Arena = {}

local DARK = Color3.fromRGB(24, 28, 42)
local FLOOR = Color3.fromRGB(35, 42, 64)
local COVER = Color3.fromRGB(52, 63, 92)
local CYAN = Color3.fromRGB(0, 229, 255)
local MAGENTA = Color3.fromRGB(255, 45, 120)
local WHITE = Color3.fromRGB(235, 242, 255)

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

local function neon(parent, name, size, cframe, color)
	local p = part(parent, name, size, cframe, color, Enum.Material.Neon, 0)
	p.CanCollide = false
	return p
end

local function crate(parent, position, size, accent)
	part(parent, "Cover", size, CFrame.new(position), COVER, Enum.Material.Metal)
	neon(
		parent,
		"CoverAccent",
		Vector3.new(size.X + 0.1, 0.18, size.Z + 0.1),
		CFrame.new(position + Vector3.new(0, size.Y / 2 + 0.05, 0)),
		accent
	)
end

local function setupLighting()
	Lighting.ClockTime = 18.4
	Lighting.Brightness = 2.2
	Lighting.Ambient = Color3.fromRGB(70, 80, 120)
	Lighting.OutdoorAmbient = Color3.fromRGB(90, 100, 150)
	Lighting.FogColor = Color3.fromRGB(18, 22, 40)
	Lighting.FogStart = 180
	Lighting.FogEnd = 650

	if not Lighting:FindFirstChild("BOBAtmosphere") then
		local atmosphere = Instance.new("Atmosphere")
		atmosphere.Name = "BOBAtmosphere"
		atmosphere.Density = 0.32
		atmosphere.Color = Color3.fromRGB(120, 150, 220)
		atmosphere.Decay = Color3.fromRGB(30, 35, 70)
		atmosphere.Parent = Lighting
	end
	if not Lighting:FindFirstChild("BOBBloom") then
		local bloom = Instance.new("BloomEffect")
		bloom.Name = "BOBBloom"
		bloom.Intensity = 0.55
		bloom.Size = 28
		bloom.Threshold = 0.85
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

	-- Arena principale 170 x 170
	part(world, "ArenaFloor", Vector3.new(170, 2, 170), CFrame.new(0, -1, 0), FLOOR, Enum.Material.Metal)
	-- Griglia luminosa sul pavimento
	for i = -4, 4 do
		neon(world, "GridX", Vector3.new(170, 0.08, 0.22), CFrame.new(0, 0.06, i * 20), CYAN)
		neon(world, "GridZ", Vector3.new(0.22, 0.08, 170), CFrame.new(i * 20, 0.06, 0), MAGENTA)
	end
	-- Muri perimetrali semitrasparenti
	local wallColor = Color3.fromRGB(45, 90, 140)
	part(world, "WallNorth", Vector3.new(170, 24, 2), CFrame.new(0, 12, -85), wallColor, Enum.Material.ForceField, 0.55)
	part(world, "WallSouth", Vector3.new(170, 24, 2), CFrame.new(0, 12, 85), wallColor, Enum.Material.ForceField, 0.55)
	part(world, "WallEast", Vector3.new(2, 24, 170), CFrame.new(85, 12, 0), wallColor, Enum.Material.ForceField, 0.55)
	part(world, "WallWest", Vector3.new(2, 24, 170), CFrame.new(-85, 12, 0), wallColor, Enum.Material.ForceField, 0.55)

	-- Piattaforma centrale rialzata (posizione forte, ma esposta)
	part(world, "CenterPlatform", Vector3.new(34, 3, 34), CFrame.new(0, 1.5, 0), DARK, Enum.Material.Metal)
	neon(world, "CenterRing", Vector3.new(35, 0.25, 35), CFrame.new(0, 3.1, 0), MAGENTA)
	part(world, "CenterBlock", Vector3.new(10, 7, 10), CFrame.new(0, 6.5, 0), COVER, Enum.Material.Metal)
	neon(world, "CenterBeacon", Vector3.new(1.2, 18, 1.2), CFrame.new(0, 18, 0), CYAN)

	-- Rampe verso il centro
	for _, data in ipairs({
		{ pos = Vector3.new(0, 1.5, -27), rot = 0 },
		{ pos = Vector3.new(0, 1.5, 27), rot = 180 },
		{ pos = Vector3.new(-27, 1.5, 0), rot = 90 },
		{ pos = Vector3.new(27, 1.5, 0), rot = -90 },
	}) do
		local ramp = Instance.new("WedgePart")
		ramp.Name = "Ramp"
		ramp.Size = Vector3.new(14, 3, 20)
		ramp.CFrame = CFrame.new(data.pos) * CFrame.Angles(0, math.rad(data.rot), 0)
		ramp.Color = COVER
		ramp.Material = Enum.Material.Metal
		ramp.Anchored = true
		ramp.Parent = world
	end

	-- Coperture simmetriche: nessun lato deve avere un vantaggio gratuito.
	local covers = {
		{ Vector3.new(-38, 3, -38), Vector3.new(18, 6, 5) },
		{ Vector3.new(38, 3, 38), Vector3.new(18, 6, 5) },
		{ Vector3.new(38, 3, -38), Vector3.new(5, 6, 18) },
		{ Vector3.new(-38, 3, 38), Vector3.new(5, 6, 18) },
		{ Vector3.new(-58, 2.5, 0), Vector3.new(6, 5, 24) },
		{ Vector3.new(58, 2.5, 0), Vector3.new(6, 5, 24) },
		{ Vector3.new(0, 2.5, -58), Vector3.new(24, 5, 6) },
		{ Vector3.new(0, 2.5, 58), Vector3.new(24, 5, 6) },
		{ Vector3.new(-20, 2, -62), Vector3.new(10, 4, 10) },
		{ Vector3.new(20, 2, 62), Vector3.new(10, 4, 10) },
		{ Vector3.new(20, 2, -62), Vector3.new(10, 4, 10) },
		{ Vector3.new(-20, 2, 62), Vector3.new(10, 4, 10) },
	}
	for index, data in ipairs(covers) do
		crate(world, data[1], data[2], index % 2 == 0 and CYAN or MAGENTA)
	end

	-- Pilastri decorativi agli angoli
	for _, x in ipairs({ -78, 78 }) do
		for _, z in ipairs({ -78, 78 }) do
			part(world, "Pillar", Vector3.new(5, 34, 5), CFrame.new(x, 17, z), DARK, Enum.Material.Metal)
			neon(world, "PillarLight", Vector3.new(5.4, 1, 5.4), CFrame.new(x, 30, z), CYAN)
		end
	end

	-- Lobby + poligono di tiro, separati dall'arena (x = 260)
	local lobbyCenter = Vector3.new(260, 0, 0)
	part(world, "LobbyFloor", Vector3.new(90, 2, 90), CFrame.new(lobbyCenter + Vector3.new(0, -1, 0)), FLOOR, Enum.Material.Metal)
	neon(world, "LobbyRing", Vector3.new(42, 0.15, 42), CFrame.new(lobbyCenter + Vector3.new(0, 0.08, 0)), CYAN)
	part(world, "LobbyWallBack", Vector3.new(90, 20, 2), CFrame.new(lobbyCenter + Vector3.new(0, 10, 45)), wallColor, Enum.Material.ForceField, 0.6)
	part(world, "LobbyWallLeft", Vector3.new(2, 20, 90), CFrame.new(lobbyCenter + Vector3.new(-45, 10, 0)), wallColor, Enum.Material.ForceField, 0.6)
	part(world, "LobbyWallRight", Vector3.new(2, 20, 90), CFrame.new(lobbyCenter + Vector3.new(45, 10, 0)), wallColor, Enum.Material.ForceField, 0.6)
	-- Muretto del poligono: i bersagli stanno oltre, a nord della lobby.
	part(world, "RangeFloor", Vector3.new(90, 2, 55), CFrame.new(lobbyCenter + Vector3.new(0, -1, -72)), FLOOR, Enum.Material.Metal)
	part(world, "RangeBarrier", Vector3.new(70, 3, 2), CFrame.new(lobbyCenter + Vector3.new(0, 1.5, -32)), COVER, Enum.Material.Metal)
	neon(world, "RangeSign", Vector3.new(30, 0.4, 0.4), CFrame.new(lobbyCenter + Vector3.new(0, 5, -32)), MAGENTA)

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

	local sign = part(world, "BOBSign", Vector3.new(44, 8, 1), CFrame.new(lobbyCenter + Vector3.new(0, 14, 43)), DARK, Enum.Material.Metal)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.Parent = sign
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "PROJECT BOB"
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = WHITE
	label.Parent = gui

	return {
		World = world,
		LobbySpawn = CFrame.new(lobbyCenter + Vector3.new(0, 4, 18)),
		DuelSpawns = {
			CFrame.lookAt(Vector3.new(-68, 4, -68), Vector3.new(0, 4, 0)),
			CFrame.lookAt(Vector3.new(68, 4, 68), Vector3.new(0, 4, 0)),
		},
		TargetPositions = {
			lobbyCenter + Vector3.new(-22, 3, -58),
			lobbyCenter + Vector3.new(0, 3, -72),
			lobbyCenter + Vector3.new(22, 3, -58),
		},
	}
end

return Arena
