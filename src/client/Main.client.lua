-- PROJECT BOB - client: HUD, mira, input, movimento a inerzia.
-- Danni/munizioni/stamina restano autoritativi sul server; il client guida
-- la fisica del proprio personaggio con le curve condivise di Config.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local shared = ReplicatedStorage:WaitForChild("BOBShared")
local Config = require(shared:WaitForChild("Config"))
local Strings = require(shared:WaitForChild("Strings"))

-- Lingua UI dal file di risorse: inglese predefinito, "auto" segue il giocatore.
if Config.Language == "auto" then
	local locale = string.lower(player.LocaleId or "en")
	Strings.Language = Strings.Languages[string.sub(locale, 1, 2)] and string.sub(locale, 1, 2) or "en"
else
	Strings.Language = Config.Language
end
local T = Strings.T
local equipSlot -- assegnata nella sezione input
local remotes = ReplicatedStorage:WaitForChild("BOBRemotes")

local ShootRemote = remotes:WaitForChild("Shoot")
local ReloadRemote = remotes:WaitForChild("Reload")
local UseItemRemote = remotes:WaitForChild("UseItem")
local SelectClassRemote = remotes:WaitForChild("SelectClass")
local AimRemote = remotes:WaitForChild("Aim")
local DodgeRemote = remotes:WaitForChild("Dodge")
local HitMarkerRemote = remotes:WaitForChild("HitMarker")
local TracerRemote = remotes:WaitForChild("Tracer")
local BannerRemote = remotes:WaitForChild("Banner")
local SquadJamStateRemote = remotes:WaitForChild("SquadJamState")
local SquadJamSkipRemote = remotes:WaitForChild("SquadJamSkip")
local SquadJamReviveRemote = remotes:WaitForChild("SquadJamRevive")
local SquadJamToastRemote = remotes:WaitForChild("SquadJamToast")

local CYAN = Color3.fromRGB(0, 229, 255)
local MAGENTA = Color3.fromRGB(255, 45, 120)
local DARK = Color3.fromRGB(16, 20, 34)
local WHITE = Color3.fromRGB(240, 246, 255)
local GREY = Color3.fromRGB(165, 178, 205)

-- Niente hotbar di default Roblox: l'ordine delle caselle non e
-- controllabile e la primaria finiva nella casella 2.
task.spawn(function()
	local starterGui = game:GetService("StarterGui")
	for _ = 1, 10 do
		local ok = pcall(function()
			starterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
		end)
		if ok then
			break
		end
		task.wait(0.5)
	end
end)

local gui = Instance.new("ScreenGui")
gui.Name = "BOBGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(instance, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 8)
	c.Parent = instance
	return c
end

local function label(parent, name, text, size, position, textSize, color, align)
	local l = Instance.new("TextLabel")
	l.Name = name
	l.Text = text
	l.Size = size
	l.Position = position
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBold
	l.TextSize = textSize
	l.TextColor3 = color or WHITE
	l.TextXAlignment = align or Enum.TextXAlignment.Left
	l.TextStrokeTransparency = 0.55
	l.Parent = parent
	return l
end

local function panel(parent, name, size, position, transparency)
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.Position = position
	f.BackgroundColor3 = DARK
	f.BackgroundTransparency = transparency or 0.25
	f.BorderSizePixel = 0
	f.Parent = parent
	corner(f, 10)
	local stroke = Instance.new("UIStroke")
	stroke.Color = CYAN
	stroke.Transparency = 0.55
	stroke.Thickness = 1
	stroke.Parent = f
	return f
end

-- Pannello classe / equipaggiamento (alto a sinistra)
local classPanel = panel(gui, "ClassPanel", UDim2.fromOffset(308, 148), UDim2.fromOffset(16, 16))
local classTitle = label(classPanel, "ClassTitle", "SNIPER", UDim2.new(1, -20, 0, 30),
	UDim2.fromOffset(12, 6), 22, WHITE)
local classStats = label(classPanel, "ClassStats", "", UDim2.new(1, -20, 0, 104),
	UDim2.fromOffset(12, 38), 13.5, GREY)
classStats.TextYAlignment = Enum.TextYAlignment.Top

-- Selettore classi (sinistra, sotto il pannello)
local classButtons = {}
for index, className in ipairs(Config.ClassOrder) do
	local class = Config.Classes[className]
	local button = Instance.new("TextButton")
	button.Name = className .. "Button"
	button.Size = UDim2.fromOffset(308, 34)
	button.Position = UDim2.fromOffset(16, 172 + (index - 1) * 40)
	button.BackgroundColor3 = DARK
	button.BackgroundTransparency = 0.3
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBold
	button.TextSize = 15
	button.TextColor3 = WHITE
	button.Text = class.Icon .. "  " .. class.DisplayName .. "   |   " .. string.format("%.1f kg", Config.GetLoadoutWeightKg(class.Loadout))
	button.AutoButtonColor = true
	button.Parent = gui
	corner(button, 8)
	local stroke = Instance.new("UIStroke")
	stroke.Name = "Stroke"
	stroke.Color = class.Color
	stroke.Transparency = 0.25
	stroke.Thickness = 2
	stroke.Parent = button
	button.MouseButton1Click:Connect(function()
		SelectClassRemote:FireServer(className)
		equipSlot("Primary")
	end)
	classButtons[className] = button
end

-- Punteggio (alto al centro)
local scoreLabel = label(gui, "Score", "", UDim2.fromOffset(520, 40),
	UDim2.new(0.5, -260, 0, 14), 24, WHITE, Enum.TextXAlignment.Center)

-- Banner centrale
local bannerTitle = label(gui, "BannerTitle", "", UDim2.fromOffset(900, 70),
	UDim2.new(0.5, -450, 0.22, 0), 52, WHITE, Enum.TextXAlignment.Center)
bannerTitle.Font = Enum.Font.GothamBlack
local bannerSub = label(gui, "BannerSub", "", UDim2.fromOffset(900, 34),
	UDim2.new(0.5, -450, 0.22, 72), 20, CYAN, Enum.TextXAlignment.Center)

-- Salute e stamina (basso a sinistra)
local vitals = panel(gui, "Vitals", UDim2.fromOffset(320, 140), UDim2.new(0, 16, 1, -156))
label(vitals, "HealthText", T("hud.health"), UDim2.fromOffset(90, 20), UDim2.fromOffset(12, 8), 13, GREY)
local healthBack = Instance.new("Frame")
healthBack.Size = UDim2.new(1, -24, 0, 16)
healthBack.Position = UDim2.fromOffset(12, 28)
healthBack.BackgroundColor3 = Color3.fromRGB(45, 52, 75)
healthBack.BorderSizePixel = 0
healthBack.Parent = vitals
corner(healthBack, 5)
local healthFill = Instance.new("Frame")
healthFill.Size = UDim2.fromScale(1, 1)
healthFill.BackgroundColor3 = Color3.fromRGB(70, 230, 140)
healthFill.BorderSizePixel = 0
healthFill.Parent = healthBack
corner(healthFill, 5)
local healthValue = label(vitals, "HealthValue", "100", UDim2.fromOffset(70, 20),
	UDim2.new(1, -82, 0, 6), 16, WHITE, Enum.TextXAlignment.Right)

label(vitals, "ArmorText", T("hud.armor_points"), UDim2.fromOffset(90, 18), UDim2.fromOffset(12, 50), 12, GREY)
local armorBack = Instance.new("Frame")
armorBack.Size = UDim2.new(1, -24, 0, 12)
armorBack.Position = UDim2.fromOffset(12, 68)
armorBack.BackgroundColor3 = Color3.fromRGB(45, 52, 75)
armorBack.BorderSizePixel = 0
armorBack.Parent = vitals
corner(armorBack, 5)
local armorFill = Instance.new("Frame")
armorFill.Size = UDim2.fromScale(1, 1)
armorFill.BackgroundColor3 = Color3.fromRGB(80, 160, 255)
armorFill.BorderSizePixel = 0
armorFill.Parent = armorBack
corner(armorFill, 5)
local armorValue = label(vitals, "ArmorValue", "0", UDim2.fromOffset(90, 18),
	UDim2.new(1, -102, 0, 50), 13, WHITE, Enum.TextXAlignment.Right)
label(vitals, "StaminaText", T("hud.stamina"), UDim2.fromOffset(90, 18), UDim2.fromOffset(12, 86), 12, GREY)
local staminaBack = Instance.new("Frame")
staminaBack.Size = UDim2.new(1, -24, 0, 10)
staminaBack.Position = UDim2.fromOffset(12, 104)
staminaBack.BackgroundColor3 = Color3.fromRGB(45, 52, 75)
staminaBack.BorderSizePixel = 0
staminaBack.Parent = vitals
corner(staminaBack, 5)
local staminaFill = Instance.new("Frame")
staminaFill.Size = UDim2.fromScale(1, 1)
staminaFill.BackgroundColor3 = CYAN
staminaFill.BorderSizePixel = 0
staminaFill.Parent = staminaBack
corner(staminaFill, 5)
local speedLabel = label(vitals, "SpeedValue", "", UDim2.fromOffset(296, 16),
	UDim2.fromOffset(12, 120), 12, CYAN)

-- Munizioni e oggetti (basso a destra)
local ammoPanel = panel(gui, "AmmoPanel", UDim2.fromOffset(300, 128), UDim2.new(1, -316, 1, -144))
local weaponNameLabel = label(ammoPanel, "WeaponName", "", UDim2.new(1, -20, 0, 24),
	UDim2.fromOffset(12, 6), 16, MAGENTA, Enum.TextXAlignment.Right)
local ammoLabel = label(ammoPanel, "Ammo", "5 / 25", UDim2.new(1, -20, 0, 44),
	UDim2.fromOffset(12, 28), 38, WHITE, Enum.TextXAlignment.Right)
local weaponIcon = Instance.new("ImageLabel")
weaponIcon.Name = "WeaponIcon"
weaponIcon.Size = UDim2.fromOffset(118, 54)
weaponIcon.Position = UDim2.fromOffset(8, 2)
weaponIcon.BackgroundTransparency = 1
weaponIcon.ScaleType = Enum.ScaleType.Fit
weaponIcon.Visible = false
weaponIcon.Parent = ammoPanel
local medikitIcon = Instance.new("ImageLabel")
medikitIcon.Name = "MedikitIcon"
medikitIcon.Size = UDim2.fromOffset(26, 26)
medikitIcon.Position = UDim2.fromOffset(8, 96)
medikitIcon.BackgroundTransparency = 1
medikitIcon.ScaleType = Enum.ScaleType.Fit
medikitIcon.Visible = false
medikitIcon.Parent = ammoPanel
local slotsLabel = label(ammoPanel, "Slots", "", UDim2.new(1, -20, 0, 22),
	UDim2.fromOffset(12, 74), 13, GREY, Enum.TextXAlignment.Right)
local itemsLabel = label(ammoPanel, "Items", "", UDim2.new(1, -20, 0, 22),
	UDim2.fromOffset(12, 98), 14, GREY, Enum.TextXAlignment.Right)

label(gui, "Controls", T("hud.controls"),
	UDim2.fromOffset(980, 24), UDim2.new(0.5, -490, 1, -30), 14, GREY, Enum.TextXAlignment.Center)

-- Mirino collegato al puntatore del mouse (in ottica Scope torna al centro)
local crosshair = Instance.new("Frame")
crosshair.Name = "Crosshair"
crosshair.Size = UDim2.fromOffset(53, 53)
crosshair.Position = UDim2.new(0.5, -26, 0.5, -26)
crosshair.BackgroundTransparency = 1
crosshair.BorderSizePixel = 0
crosshair.Parent = gui
local crosshairDot = Instance.new("Frame")
crosshairDot.Size = UDim2.fromOffset(4, 4)
crosshairDot.Position = UDim2.fromOffset(24, 24)
crosshairDot.BackgroundColor3 = CYAN
crosshairDot.BorderSizePixel = 0
crosshairDot.Parent = crosshair
corner(crosshairDot, 2)
local crosshairLines = {}
for _, data in ipairs({
	{ UDim2.fromOffset(16, 2), UDim2.fromOffset(0, 25) },
	{ UDim2.fromOffset(16, 2), UDim2.fromOffset(37, 25) },
	{ UDim2.fromOffset(2, 16), UDim2.fromOffset(25, 0) },
	{ UDim2.fromOffset(2, 16), UDim2.fromOffset(25, 37) },
}) do
	local line = Instance.new("Frame")
	line.Size = data[1]
	line.Position = data[2]
	line.BackgroundColor3 = WHITE
	line.BackgroundTransparency = 0.15
	line.BorderSizePixel = 0
	line.Parent = crosshair
	table.insert(crosshairLines, line)
end

local hitLabel = label(gui, "HitMarker", "", UDim2.fromOffset(220, 36),
	UDim2.new(0.5, -110, 0.5, 34), 24, MAGENTA, Enum.TextXAlignment.Center)
hitLabel.Font = Enum.Font.GothamBlack

-- Ottica da cecchino
local scope = Instance.new("Frame")
scope.Name = "Scope"
scope.Size = UDim2.fromScale(1, 1)
scope.BackgroundColor3 = Color3.fromRGB(3, 5, 10)
scope.BackgroundTransparency = 0.45
scope.Visible = false
scope.Parent = gui
local scopeCircle = Instance.new("Frame")
scopeCircle.Size = UDim2.fromOffset(520, 520)
scopeCircle.Position = UDim2.new(0.5, -260, 0.5, -260)
scopeCircle.BackgroundTransparency = 1
scopeCircle.BorderSizePixel = 0
scopeCircle.Parent = scope
corner(scopeCircle, 260)
local scopeStroke = Instance.new("UIStroke")
scopeStroke.Color = Color3.fromRGB(5, 8, 16)
scopeStroke.Thickness = 90
scopeStroke.Parent = scopeCircle
for _, data in ipairs({
	{ UDim2.fromOffset(520, 2), UDim2.new(0.5, -260, 0.5, -1) },
	{ UDim2.fromOffset(2, 520), UDim2.new(0.5, -1, 0.5, -260) },
}) do
	local line = Instance.new("Frame")
	line.Size = data[1]
	line.Position = data[2]
	line.BackgroundColor3 = Color3.fromRGB(5, 8, 16)
	line.BorderSizePixel = 0
	line.Parent = scope
end

-- Pulsanti touch (utili anche da mouse per provare)
local aiming = false
local currentSpeed = 0 -- velocita orizzontale effettiva (controller a inerzia)
local function touchButton(text, offsetX, offsetY, callback)
	local button = Instance.new("TextButton")
	button.Size = UDim2.fromOffset(76, 52)
	button.Position = UDim2.new(1, offsetX, 1, offsetY)
	button.BackgroundColor3 = DARK
	button.BackgroundTransparency = 0.35
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBlack
	button.TextSize = 15
	button.TextColor3 = WHITE
	button.Text = text
	button.Parent = gui
	corner(button, 12)
	button.MouseButton1Click:Connect(callback)
	return button
end

-- Logica di input -----------------------------------------------------------
local function getHumanoid()
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid") or nil
end

local refreshHud -- assegnata piu sotto, usata da equip/cambio arma
local toggleCustomPanel = function() end

local function equippedWeapon()
	local character = player.Character
	if not character then
		return nil, nil
	end
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("Tool") and child:GetAttribute("WeaponId") then
			local weaponId = child:GetAttribute("WeaponId")
			return weaponId, Config.Weapons[weaponId]
		end
	end
	return nil, nil
end

equipSlot = function(slot)
	task.spawn(function()
		for _ = 1, 30 do
			local character = player.Character
			local humanoid = getHumanoid()
			if character and humanoid and humanoid.Health > 0 then
				for _, child in ipairs(character:GetChildren()) do
					if child:IsA("Tool") and child:GetAttribute("Slot") == slot then
						if refreshHud then
							refreshHud()
						end
						return
					end
				end
				for _, child in ipairs(player.Backpack:GetChildren()) do
					if child:IsA("Tool") and child:GetAttribute("Slot") == slot then
						humanoid:EquipTool(child)
						task.wait(0.15)
						if refreshHud then
							refreshHud()
						end
						return
					end
				end
			end
			task.wait(0.2)
		end
	end)
end

local playShotSound = nil -- assegnata sotto, vicino al tracer
local lastLocalShotAt = 0
local function shoot()
	local character = player.Character
	local humanoid = getHumanoid()
	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end
	local _, weapon = equippedWeapon()
	if not weapon then
		equipSlot("Primary")
		return
	end
	-- Caricatore vuoto o ricarica in corso: niente sparo, niente suono.
	local slot = weapon.Slot or "Primary"
	local ammo = player:GetAttribute(slot .. "Ammo")
	if (ammo ~= nil and ammo <= 0)
		or player:GetAttribute(slot .. "Reloading") then
		return
	end
	-- Rispetta la cadenza dell'arma anche per suono/click locali.
	local now = os.clock()
	if now - lastLocalShotAt < weapon.FireCooldown then
		return
	end
	lastLocalShotAt = now
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local viewport = camera.ViewportSize
	-- Il colpo va dove punta il mirino/mouse; con ottica Scope al centro.
	local aimX, aimY = viewport.X / 2, viewport.Y / 2
	if not (aiming and weapon.Scope) and UserInputService.MouseEnabled then
		local mouse = UserInputService:GetMouseLocation()
		aimX, aimY = mouse.X, mouse.Y
	end
	local ray = camera:ViewportPointToRay(aimX, aimY)
	-- Dispersione dell'arma: mirare la riduce, muoversi la aumenta.
	-- La precisione viene dall'arma e dalla situazione, non dalla classe.
	local spread = aiming and weapon.SpreadAim or weapon.SpreadHip
	-- Stabilita: da fermi/mirando si stringe, a piena velocita si allarga.
	if aiming then
		spread = spread * (0.65 + currentSpeed / 26 * 0.45)
	else
		spread = spread * (0.8 + currentSpeed / 26 * 0.75)
	end
	local direction = ray.Direction
	-- Niente spari all'indietro: la direzione viene limitata a 80 gradi
	-- rispetto a dove guarda il personaggio.
	local root = character:FindFirstChild("HumanoidRootPart")
	if root then
		local facing = Vector3.new(root.CFrame.LookVector.X, 0,
			root.CFrame.LookVector.Z)
		local flat = Vector3.new(direction.X, 0, direction.Z)
		if facing.Magnitude > 0.01 and flat.Magnitude > 0.01 then
			facing = facing.Unit
			local flatUnit = flat.Unit
			local maxDot = math.cos(math.rad(80))
			if facing:Dot(flatUnit) < maxDot then
				local side = facing:Cross(flatUnit).Y >= 0 and 1 or -1
				local clamped = facing * maxDot
					+ Vector3.new(-facing.Z, 0, facing.X)
						* (side * math.sin(math.rad(80)))
				direction = (clamped * flat.Magnitude
					+ Vector3.new(0, direction.Y, 0)).Unit
			end
		end
	end
	if spread > 0 then
		local pitch = math.rad((math.random() * 2 - 1) * spread)
		local yaw = math.rad((math.random() * 2 - 1) * spread)
		direction = (CFrame.lookAt(Vector3.zero, direction)
			* CFrame.Angles(pitch, yaw, 0)).LookVector
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.IgnoreWater = true
	local result = Workspace:Raycast(ray.Origin, direction * weapon.Range, params)
	local target = result and result.Position or (ray.Origin + direction * weapon.Range)
	ShootRemote:FireServer(target)
	-- Suono immediato per chi spara: niente ritardo da server/caricamento.
	if playShotSound then
		local weaponId = equippedWeapon()
		local root = character:FindFirstChild("HumanoidRootPart")
		local origin = root and root.Position or ray.Origin
		playShotSound(origin, weaponId, true)
	end
end

local mouseHeld = false
local function startFiring()
	mouseHeld = true
	shoot()
	task.spawn(function()
		while mouseHeld do
			local _, weapon = equippedWeapon()
			if not weapon or not weapon.Automatic then
				break
			end
			task.wait(weapon.FireCooldown)
			if mouseHeld then
				shoot()
			end
		end
	end)
end

-- In mira l'avatar scompare (solo per chi gioca): resta l'arma in prima
-- persona, o solo l'ottica per le armi con Scope.
local function setAvatarHidden(hidden, hideWeapon)
	local character = player.Character
	if not character then
		return
	end
	for _, descendant in ipairs(character:GetDescendants()) do
		if descendant:IsA("BasePart") then
			local inTool = descendant:FindFirstAncestorOfClass("Tool") ~= nil
			-- Al ripristino (hidden=false) vanno toccate tutte le parti,
			-- arma inclusa, altrimenti resta invisibile dopo lo Scope.
			if not hidden or not inTool or hideWeapon then
				descendant.LocalTransparencyModifier = hidden and 1 or 0
			end
		end
	end
end

-- Zoom salvato prima della mira e ripristinato all'uscita.
local savedZoomDistance = nil
local savedFieldOfView = nil
local zoomRestoreToken = 0
local defaultMinZoom = player.CameraMinZoomDistance
local defaultMaxZoom = player.CameraMaxZoomDistance

local function aimWeapon()
	local _, weapon = equippedWeapon()
	if weapon then
		return weapon
	end
	local primaryId = player:GetAttribute("PrimaryWeaponId")
	return primaryId and Config.Weapons[primaryId] or nil
end

local function setAim(value)
	local wasAiming = aiming
	local weapon = aimWeapon()
	-- Per ora il tasto destro attiva la mira solo per il fucile da
	-- cecchino (Scope): per le altre armi nessun effetto.
	if value and not (weapon and weapon.Scope) then
		if wasAiming then
			setAim(false)
		end
		return
	end
	aiming = value
	if value and not equippedWeapon() then
		-- Arma non ancora in mano: equipaggiala e rinfresca la mira
		-- appena arriva, cosi il mirino custom appare subito.
		equipSlot("Primary")
		task.delay(0.3, function()
			if aiming then
				setAim(true)
			end
		end)
	end
	scope.Visible = value and weapon ~= nil and weapon.Scope == true
	AimRemote:FireServer(value)
	local camera = Workspace.CurrentCamera
	if value and not wasAiming and camera then
		-- Salva livello di zoom (distanza telecamera-personaggio) e FOV.
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			savedZoomDistance = (camera.CFrame.Position - root.Position).Magnitude
		end
		savedFieldOfView = camera.FieldOfView
	end
	if camera then
		camera.FieldOfView = value and (weapon and weapon.AimFov or 52)
			or (savedFieldOfView or 70)
	end
	if not value and wasAiming and savedZoomDistance then
		-- Ripristina lo zoom: forza min=max alla distanza salvata per un
		-- istante, poi rimette i limiti normali della rotella.
		zoomRestoreToken = zoomRestoreToken + 1
		local token = zoomRestoreToken
		local distance = math.clamp(savedZoomDistance,
			defaultMinZoom, defaultMaxZoom)
		player.CameraMinZoomDistance = distance
		player.CameraMaxZoomDistance = distance
		task.delay(0.1, function()
			if zoomRestoreToken == token and not aiming then
				player.CameraMinZoomDistance = defaultMinZoom
				player.CameraMaxZoomDistance = defaultMaxZoom
			end
		end)
		savedZoomDistance = nil
		savedFieldOfView = nil
	end
	UserInputService.MouseDeltaSensitivity = value and (weapon and weapon.Scope and 0.35 or 0.6) or 1
	-- Il mirino segue il puntatore del mouse, che resta libero.
	-- Solo con ottica Scope: mouse bloccato al centro e prima persona.
	local scoped = value and weapon ~= nil and weapon.Scope == true
	if UserInputService.MouseEnabled then
		UserInputService.MouseBehavior = scoped
			and Enum.MouseBehavior.LockCenter or Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = not scoped
	end
	-- In mira l'avatar scompare per chi gioca (con Scope anche l'arma).
	-- Telecamera sulla spalla destra: il personaggio non sta sotto il mirino.
	player.CameraMode = scoped and Enum.CameraMode.LockFirstPerson
		or Enum.CameraMode.Classic
	setAvatarHidden(value, scoped)
	local humanoid = getHumanoid()
	if humanoid then
		humanoid.CameraOffset = scoped and Vector3.zero
			or Vector3.new(2.2, 1.4, 0)
	end
end

-- Il mirino segue il mouse; diventa rosso quando il puntatore e oltre
-- il limite di 80 gradi (lo sparo verrebbe deviato, mai all'indietro).
RunService.RenderStepped:Connect(function()
	local weapon = aimWeapon()
	local scoped = aiming and weapon ~= nil and weapon.Scope == true
	local camera = Workspace.CurrentCamera
	if scoped or not UserInputService.MouseEnabled or not camera then
		crosshair.Visible = true
		local viewport = camera and camera.ViewportSize or Vector2.new(800, 600)
		crosshair.Position = UDim2.fromOffset(viewport.X / 2 - 26,
			viewport.Y / 2 - 26)
		crosshairDot.BackgroundColor3 = CYAN
		return
	end
	local mouse = UserInputService:GetMouseLocation()
	local viewport = camera.ViewportSize
	-- Cursore fuori dalla finestra di gioco: mirino nascosto.
	crosshair.Visible = mouse.X >= 0 and mouse.Y >= 0
		and mouse.X <= viewport.X and mouse.Y <= viewport.Y
	crosshair.Position = UDim2.fromOffset(
		math.clamp(mouse.X, 0, viewport.X) - 26,
		math.clamp(mouse.Y, 0, viewport.Y) - 26)
	local blocked = false
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
		local facing = Vector3.new(root.CFrame.LookVector.X, 0,
			root.CFrame.LookVector.Z)
		local flat = Vector3.new(ray.Direction.X, 0, ray.Direction.Z)
		if facing.Magnitude > 0.01 and flat.Magnitude > 0.01 then
			blocked = facing.Unit:Dot(flat.Unit) < math.cos(math.rad(80))
		end
	end
	crosshairDot.BackgroundColor3 = blocked
		and Color3.fromRGB(255, 70, 85) or CYAN
	for _, line in ipairs(crosshairLines) do
		line.BackgroundColor3 = blocked
			and Color3.fromRGB(255, 70, 85) or WHITE
	end
end)

-- Movimento a inerzia (niente tasto Sprint) --------------------------------
-- Parte a StartSpeed, accelera da solo fino a MaxSpeed (da peso), conserva
-- la velocita nelle correzioni leggere, frena in curva stretta/inversione e
-- decelera rilasciando il comando. Mirando tetto e accelerazione calano.
-- A stamina esaurita il tetto torna alla camminata (WalkSpeed).
local momentum = Vector3.zero -- velocita orizzontale desiderata
local lastRootPosition = nil
local lastDodgeAt = 0
local speedLabelTimer = 0

local function movementForWeight()
	return Config.GetMovement(player:GetAttribute("WeightKg") or 15)
end

RunService.Heartbeat:Connect(function(dt)
	local character = player.Character
	local humanoid = getHumanoid()
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or humanoid.Health <= 0 then
		momentum = Vector3.zero
		currentSpeed = 0
		return
	end
	-- Teletrasporti (spawn/lobby): niente inerzia ereditata.
	if lastRootPosition and (root.Position - lastRootPosition).Magnitude > 30 then
		momentum = Vector3.zero
	end
	lastRootPosition = root.Position

	local movement = movementForWeight()
	local frozen = player:GetAttribute("Frozen") == true
	local desired = humanoid.MoveDirection
	desired = Vector3.new(desired.X, 0, desired.Z)
	local inputMagnitude = math.min(desired.Magnitude, 1)
	local airborne = humanoid:GetState() == Enum.HumanoidStateType.Freefall

	if frozen then
		momentum = Vector3.zero
	elseif inputMagnitude < 0.1 then
		-- Arresto progressivo: chi e pesante conserva piu inerzia.
		local speed = momentum.Magnitude
		if speed > 0 then
			local decel = airborne and movement.StopDecel * 0.15 or movement.StopDecel
			local newSpeed = math.max(0, speed - decel * dt)
			momentum = momentum.Unit * newSpeed
		end
	else
		local direction = desired.Unit
		local cap = movement.MaxSpeed
		local accel = movement.Acceleration
		if aiming then
			cap = math.min(cap, movement.AimMaxSpeed)
			accel = accel * movement.AimAccelFactor
		end
		if (player:GetAttribute("Stamina") or 0) <= 0 then
			cap = math.min(cap, movement.WalkSpeed)
		end
		cap = cap * inputMagnitude
		if momentum.Magnitude < movement.StartSpeed and not airborne then
			momentum = direction * math.min(movement.StartSpeed, cap)
		else
			-- Modello polare: direzione e modulo evolvono separatamente.
			-- La correzione leggera (W -> W+A) conserva ~90% della velocita,
			-- la curva a 90 gradi ~75%, l'inversione a 180 frena forte
			-- (fino a circa meta velocita) prima di riaccelerare: chi e
			-- pesante ruota piu piano e recupera piu lentamente (inerzia).
			local speed = momentum.Magnitude
			local currentDirection = speed > 0.1 and momentum.Unit or direction
			local dot = math.clamp(currentDirection:Dot(direction), -1, 1)
			local angle = math.acos(dot)
			local omega = math.rad(math.clamp(
				movement.TurnRate - speed * 2.4, 70, 220))
			if airborne then
				omega = omega * 0.35
				accel = accel * 0.35
			end
			local newDirection = direction
			if angle > 0.001 then
				local alpha = math.min(1, omega * dt / angle)
				newDirection = currentDirection:Lerp(direction, alpha).Unit
			end
			local retention = 1 - 0.78 * (angle / math.pi) ^ 1.25
			local targetSpeed = cap * retention
			if speed > targetSpeed then
				speed = math.max(targetSpeed, speed - movement.TurnBrake * dt)
			else
				speed = math.min(targetSpeed, speed + accel * dt)
			end
			momentum = newDirection * speed
		end
	end

	currentSpeed = momentum.Magnitude
	-- Applica il momentum con il movimento nativo dell'Humanoid:
	-- WalkSpeed = velocita istantanea, direzione = vettore momentum.
	-- (Piu affidabile di un constraint LinearVelocity creato dal client.)
	humanoid.WalkSpeed = currentSpeed
	if currentSpeed > 0.1 then
		humanoid:Move(momentum.Unit, false)
	else
		humanoid:Move(Vector3.zero, false)
	end
	speedLabelTimer = speedLabelTimer + dt
	if speedLabelTimer >= 0.1 then
		speedLabelTimer = 0
		speedLabel.Text = T("hud.speed", {
			speed = string.format("%.0f", currentSpeed),
			max = string.format("%.0f", movement.MaxSpeed),
		})
	end
end)

local function dodge()
	local humanoid = getHumanoid()
	if not humanoid or player:GetAttribute("Frozen") then
		return
	end
	local movement = movementForWeight()
	if os.clock() - lastDodgeAt < movement.DodgeCooldown then
		return
	end
	if (player:GetAttribute("Stamina") or 0) < 25 then
		return
	end
	local direction = humanoid.MoveDirection
	if direction.Magnitude < 0.1 and Workspace.CurrentCamera then
		direction = Workspace.CurrentCamera.CFrame.LookVector
	end
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 0.1 then
		return
	end
	lastDodgeAt = os.clock()
	DodgeRemote:FireServer(direction)
	-- La schivata entra nel momentum: poi l'inerzia la smorza con le
	-- stesse regole dei cambi di direzione.
	momentum = flat.Unit * math.max(currentSpeed, movement.DodgePower * 0.75)
end

touchButton(T("hud.fire"), -92, -220, shoot)
touchButton(T("hud.aim"), -176, -220, function()
	setAim(not aiming)
end)
touchButton(T("hud.dodge"), -92, -284, dodge)
touchButton(T("hud.reload"), -176, -284, function()
	ReloadRemote:FireServer()
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		startFiring()
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		setAim(true)
	elseif input.KeyCode == Enum.KeyCode.One then
		equipSlot("Primary")
	elseif input.KeyCode == Enum.KeyCode.Two then
		equipSlot("Secondary")
	elseif input.KeyCode == Enum.KeyCode.C then
		toggleCustomPanel()
	elseif input.KeyCode == Enum.KeyCode.R then
		ReloadRemote:FireServer()
	elseif input.KeyCode == Enum.KeyCode.H then
		UseItemRemote:FireServer("Medikit")
	elseif input.KeyCode == Enum.KeyCode.G then
		UseItemRemote:FireServer("Food")
	elseif input.KeyCode == Enum.KeyCode.Q then
		dodge()
	elseif input.KeyCode == Enum.KeyCode.E then
		SquadJamReviveRemote:FireServer(true)
	elseif input.KeyCode == Enum.KeyCode.Return then
		SquadJamSkipRemote:FireServer()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		mouseHeld = false
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		setAim(false)
	elseif input.KeyCode == Enum.KeyCode.E then
		SquadJamReviveRemote:FireServer(false)
	end
end)

-- Se il cursore esce dalla finestra o la finestra perde il focus, il
-- rilascio del tasto potrebbe non arrivare: chiudi fuoco e mira (con
-- ripristino dello zoom) invece di restare bloccati in modalita mirino.
UserInputService.WindowFocusReleased:Connect(function()
	mouseHeld = false
	if aiming then
		setAim(false)
	end
end)

-- Caselle inventario BOB: [1] primaria sempre, [2] secondaria sempre.
local function makeSlotBox(index, xOffset)
	local box = Instance.new("TextLabel")
	box.Name = "WeaponSlot" .. index
	box.Size = UDim2.fromOffset(190, 44)
	box.Position = UDim2.new(0.5, xOffset, 1, -118)
	box.BackgroundColor3 = DARK
	box.BackgroundTransparency = 0.35
	box.BorderSizePixel = 0
	box.Font = Enum.Font.GothamBold
	box.TextSize = 15
	box.TextColor3 = WHITE
	box.Text = "[" .. index .. "]"
	box.Parent = gui
	corner(box, 8)
	return box
end
local slot1Box = makeSlotBox(1, -196)
local slot2Box = makeSlotBox(2, 6)
local ACTIVE_RED = Color3.fromRGB(255, 70, 85)

-- Aggiornamento HUD ----------------------------------------------------------
refreshHud = function()
	local className = player:GetAttribute("ClassName") or Config.DefaultClass
	local class = Config.Classes[className]
	local function weaponName(weaponId)
		local weapon = weaponId and Config.Weapons[weaponId]
		return weapon and T(weapon.NameKey) or T("hud.none")
	end
	if class then
		classTitle.Text = string.upper(class.DisplayName)
			.. (player:GetAttribute("IsCustom") and " *" or "")
		classTitle.TextColor3 = class.Color
		local armorTier = player:GetAttribute("ArmorTier") or "None"
		classStats.Text = T("hud.stats", {
				attack = class.Stats.Attack, defense = class.Stats.Defense,
				mobility = class.Stats.Mobility, accuracy = class.Stats.Accuracy,
				support = class.Stats.Support,
			}) .. "\n"
			.. T("hud.weight") .. " " .. string.format("%.1f kg", player:GetAttribute("WeightKg") or 0)
			.. " / " .. tostring(player:GetAttribute("CapacityKg") or Config.InventoryCapacityKg) .. " kg"
			.. " (" .. T(player:GetAttribute("WeightTier") or "weight.medium") .. ")\n"
			.. "[1] " .. weaponName(player:GetAttribute("PrimaryWeaponId"))
			.. "  |  [2] " .. weaponName(player:GetAttribute("SecondaryWeaponId")) .. "\n"
			.. T(Config.ArmorTiers[armorTier].NameKey) .. "\n"
			.. T(class.DescriptionKey)
	end
	for name, button in pairs(classButtons) do
		button.BackgroundTransparency = name == className and 0.05 or 0.3
	end

	local stamina = player:GetAttribute("Stamina") or 0
	local maxStamina = math.max(1, player:GetAttribute("MaxStamina") or 1)
	staminaFill.Size = UDim2.fromScale(math.clamp(stamina / maxStamina, 0, 1), 1)

	local armorPoints = player:GetAttribute("ArmorPoints") or 0
	local maxArmor = math.max(1, player:GetAttribute("MaxArmorPoints") or 0)
	armorFill.Size = UDim2.fromScale(math.clamp(armorPoints / maxArmor, 0, 1), 1)
	armorValue.Text = tostring(armorPoints) .. " / " .. tostring(player:GetAttribute("MaxArmorPoints") or 0)

	local equippedId = equippedWeapon()
	local slotPrefix = "Primary"
	if equippedId and equippedId == player:GetAttribute("SecondaryWeaponId") then
		slotPrefix = "Secondary"
	end
	local currentId = player:GetAttribute(slotPrefix .. "WeaponId")
	weaponNameLabel.Text = string.upper(weaponName(currentId))
	local ammo = player:GetAttribute(slotPrefix .. "Ammo") or 0
	local reserve = player:GetAttribute(slotPrefix .. "Reserve") or 0
	if player:GetAttribute(slotPrefix .. "Reloading") then
		ammoLabel.Text = T("hud.reloading")
		ammoLabel.TextColor3 = CYAN
	else
		ammoLabel.Text = tostring(ammo) .. " / " .. tostring(reserve)
		ammoLabel.TextColor3 = ammo == 0 and MAGENTA or WHITE
	end
	slot1Box.Text = "[1] " .. string.upper(weaponName(player:GetAttribute("PrimaryWeaponId")))
	slot2Box.Text = "[2] " .. string.upper(weaponName(player:GetAttribute("SecondaryWeaponId")))
	local equippedWeaponId = equippedWeapon()
	local equippedSlot = nil
	if equippedWeaponId
		and equippedWeaponId == player:GetAttribute("PrimaryWeaponId") then
		equippedSlot = "Primary"
	elseif equippedWeaponId
		and equippedWeaponId == player:GetAttribute("SecondaryWeaponId") then
		equippedSlot = "Secondary"
	end
	-- Arma attiva in rosso, le altre in bianco. Niente outline.
	slot1Box.TextColor3 = equippedSlot == "Primary" and ACTIVE_RED or WHITE
	slot2Box.TextColor3 = equippedSlot == "Secondary" and ACTIVE_RED or WHITE
	slotsLabel.Text = "[1] " .. tostring(player:GetAttribute("PrimaryAmmo") or 0)
		.. "+" .. tostring(player:GetAttribute("PrimaryReserve") or 0)
		.. "   [2] " .. tostring(player:GetAttribute("SecondaryAmmo") or 0)
		.. "+" .. tostring(player:GetAttribute("SecondaryReserve") or 0)
	local iconId = equippedId and Config.Icons[equippedId] or ""
	weaponIcon.Image = iconId
	weaponIcon.Visible = iconId ~= ""
	medikitIcon.Image = Config.Icons.Medikit
	medikitIcon.Visible = Config.Icons.Medikit ~= ""
	itemsLabel.Text = T("hud.medikit") .. " [H]: " .. tostring(player:GetAttribute("Medikits") or 0)
		.. "   " .. T("hud.food") .. " [G]: " .. tostring(player:GetAttribute("Food") or 0)

	local opponentName = player:GetAttribute("OpponentName") or "-"
	if opponentName ~= "-" then
		scoreLabel.Text = T("hud.you") .. " " .. tostring(player:GetAttribute("Score") or 0)
			.. "  -  " .. tostring(player:GetAttribute("OpponentScore") or 0)
			.. " " .. string.upper(opponentName)
	else
		scoreLabel.Text = ""
	end
end

for _, attribute in ipairs({
	"ClassName", "IsCustom", "WeightKg", "CapacityKg", "WeightTier",
	"ArmorTier", "ArmorPoints", "MaxArmorPoints", "Stamina", "MaxStamina",
	"PrimaryWeaponId", "PrimaryAmmo", "PrimaryReserve", "PrimaryReloading",
	"SecondaryWeaponId", "SecondaryAmmo", "SecondaryReserve", "SecondaryReloading",
	"Medikits", "Food", "Score", "OpponentScore", "OpponentName",
}) do
	player:GetAttributeChangedSignal(attribute):Connect(refreshHud)
end
player:GetAttributeChangedSignal("ClassName"):Connect(function() equipSlot("Primary") end)

-- Se un'arma arriva nello zaino mentre le mani sono vuote (spawn o
-- cambio classe), equipaggia la primaria: il modello deve comparire.
local backpack = player:WaitForChild("Backpack")
backpack.ChildAdded:Connect(function(child)
	if child:IsA("Tool") and not equippedWeapon() then
		task.defer(function()
			if not equippedWeapon() then
				equipSlot("Primary")
			end
		end)
	end
end)

local function bindCharacter(character)
	local humanoid = character:WaitForChild("Humanoid")
	humanoid.CameraOffset = Vector3.new(2.2, 1.4, 0)
	momentum = Vector3.zero
	currentSpeed = 0
	lastRootPosition = nil
	local function refreshHealth()
		local ratio = math.clamp(humanoid.Health / math.max(1, humanoid.MaxHealth), 0, 1)
		healthFill.Size = UDim2.fromScale(ratio, 1)
		healthFill.BackgroundColor3 = ratio > 0.35
			and Color3.fromRGB(70, 230, 140) or Color3.fromRGB(255, 70, 85)
		healthValue.Text = tostring(math.ceil(humanoid.Health))
	end
	humanoid.HealthChanged:Connect(refreshHealth)
	character.ChildAdded:Connect(function(child)
		if child:IsA("Tool") then
			if refreshHud then
				task.defer(refreshHud)
			end
			if aiming then
				task.defer(function()
					if aiming then
						setAim(true)
					end
				end)
			end
		end
	end)
	refreshHealth()
	equipSlot("Primary")
end

if player.Character then
	bindCharacter(player.Character)
end
player.CharacterAdded:Connect(bindCharacter)
refreshHud()

-- Editor loadout personalizzato ----------------------------------------------
-- La classe e il punto di partenza: qui cambi armi, armatura e risorse
-- rispettando la capacita di inventario. Il server valida tutto.
local customPanel = panel(gui, "CustomPanel", UDim2.fromOffset(368, 500),
	UDim2.new(0.5, -184, 0.5, -250), 0.08)
customPanel.Visible = false
customPanel.ZIndex = 5
label(customPanel, "CustomTitle", T("hud.loadout"), UDim2.new(1, -24, 0, 34),
	UDim2.fromOffset(14, 10), 24, WHITE)
local customNote = label(customPanel, "CustomNote", T("hud.preset_note"),
	UDim2.new(1, -24, 0, 36), UDim2.fromOffset(14, 44), 12.5, GREY)
customNote.TextWrapped = true
customNote.TextYAlignment = Enum.TextYAlignment.Top

local custom = {}
local customRows = {}
local function customRow(key, labelText, y)
	label(customPanel, key .. "Label", labelText, UDim2.fromOffset(150, 30),
		UDim2.fromOffset(14, y), 14, GREY)
	local button = Instance.new("TextButton")
	button.Name = key .. "Button"
	button.Size = UDim2.fromOffset(188, 34)
	button.Position = UDim2.fromOffset(166, y - 2)
	button.BackgroundColor3 = Color3.fromRGB(30, 38, 60)
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBold
	button.TextSize = 14
	button.TextColor3 = WHITE
	button.AutoButtonColor = true
	button.ZIndex = 6
	button.Parent = customPanel
	corner(button, 8)
	customRows[key] = button
	return button
end

local primaryRow = customRow("Primary", T("hud.primary"), 92)
local secondaryRow = customRow("Secondary", T("hud.secondary"), 138)
local armorRow = customRow("Armor", T("hud.armor"), 184)
local medikitRow = customRow("Medikits", T("hud.medikit"), 230)
local foodRow = customRow("Food", T("hud.food"), 276)
local reserveRow = customRow("Reserve", T("hud.reserve_ammo"), 322)
local customWeightLabel = label(customPanel, "CustomWeight", "",
	UDim2.new(1, -24, 0, 30), UDim2.fromOffset(14, 368), 17, CYAN,
	Enum.TextXAlignment.Center)

local function nextInList(list, current)
	for index, entry in ipairs(list) do
		if entry == current then
			return list[(index % #list) + 1]
		end
	end
	return list[1]
end

local function refreshCustom()
	local function weaponName(weaponId)
		local weapon = weaponId and weaponId ~= "" and Config.Weapons[weaponId]
		return weapon and T(weapon.NameKey) or T("hud.none")
	end
	primaryRow.Text = weaponName(custom.Primary)
	secondaryRow.Text = weaponName(custom.Secondary)
	armorRow.Text = T(Config.ArmorTiers[custom.ArmorTier].NameKey)
	medikitRow.Text = tostring(custom.Medikits)
	foodRow.Text = tostring(custom.Food)
	reserveRow.Text = tostring(custom.PrimaryReserve)
	local weight = Config.GetLoadoutWeightKg({
		Primary = custom.Primary,
		Secondary = custom.Secondary ~= "" and custom.Secondary or nil,
		ArmorTier = custom.ArmorTier,
		Medikits = custom.Medikits,
		Food = custom.Food,
		PrimaryReserve = custom.PrimaryReserve,
		SecondaryReserve = custom.SecondaryReserve,
	})
	local over = weight > Config.InventoryCapacityKg
	customWeightLabel.Text = T("hud.weight") .. " " .. string.format("%.1f kg", weight)
		.. " / " .. T("hud.capacity") .. " " .. Config.InventoryCapacityKg .. " kg"
		.. (over and ("  -  " .. T("hud.over_capacity")) or "")
	customWeightLabel.TextColor3 = over and MAGENTA or CYAN
	return weight
end

primaryRow.MouseButton1Click:Connect(function()
	custom.Primary = nextInList(Config.PrimaryOrder, custom.Primary)
	custom.PrimaryReserve = Config.Weapons[custom.Primary].DefaultReserve
	refreshCustom()
end)
secondaryRow.MouseButton1Click:Connect(function()
	local options = { "" }
	for _, weaponId in ipairs(Config.SecondaryOrder) do
		table.insert(options, weaponId)
	end
	custom.Secondary = nextInList(options, custom.Secondary)
	custom.SecondaryReserve = custom.Secondary ~= ""
		and Config.Weapons[custom.Secondary].DefaultReserve or 0
	refreshCustom()
end)
armorRow.MouseButton1Click:Connect(function()
	custom.ArmorTier = nextInList(Config.ArmorOrder, custom.ArmorTier)
	refreshCustom()
end)
medikitRow.MouseButton1Click:Connect(function()
	custom.Medikits = (custom.Medikits + 1) % (Config.Items.Medikit.MaxCount + 1)
	refreshCustom()
end)
foodRow.MouseButton1Click:Connect(function()
	custom.Food = (custom.Food + 1) % (Config.Items.Food.MaxCount + 1)
	refreshCustom()
end)
reserveRow.MouseButton1Click:Connect(function()
	local maxReserve = Config.Weapons[custom.Primary].MaxReserve
	local steps = { 0, 25, 50, 90, 120, 180, 240, 360, 450 }
	local nextValue = 0
	for _, step in ipairs(steps) do
		if step > custom.PrimaryReserve and step <= maxReserve then
			nextValue = step
			break
		end
	end
	custom.PrimaryReserve = nextValue
	refreshCustom()
end)

local applyButton = Instance.new("TextButton")
applyButton.Size = UDim2.fromOffset(164, 42)
applyButton.Position = UDim2.fromOffset(14, 412)
applyButton.BackgroundColor3 = Color3.fromRGB(0, 140, 170)
applyButton.BorderSizePixel = 0
applyButton.Font = Enum.Font.GothamBlack
applyButton.TextSize = 17
applyButton.TextColor3 = WHITE
applyButton.Text = T("hud.apply")
applyButton.ZIndex = 6
applyButton.Parent = customPanel
corner(applyButton, 10)
applyButton.MouseButton1Click:Connect(function()
	if refreshCustom() > Config.InventoryCapacityKg then
		return
	end
	local className = player:GetAttribute("ClassName") or Config.DefaultClass
	SelectClassRemote:FireServer(className, custom)
	customPanel.Visible = false
	equipSlot("Primary")
end)

local closeButton = Instance.new("TextButton")
closeButton.Size = UDim2.fromOffset(164, 42)
closeButton.Position = UDim2.fromOffset(190, 412)
closeButton.BackgroundColor3 = Color3.fromRGB(52, 63, 92)
closeButton.BorderSizePixel = 0
closeButton.Font = Enum.Font.GothamBold
closeButton.TextSize = 16
closeButton.TextColor3 = WHITE
closeButton.Text = T("hud.close")
closeButton.ZIndex = 6
closeButton.Parent = customPanel
corner(closeButton, 10)
closeButton.MouseButton1Click:Connect(function()
	customPanel.Visible = false
end)

toggleCustomPanel = function()
	if customPanel.Visible then
		customPanel.Visible = false
		return
	end
	custom = {
		Primary = player:GetAttribute("PrimaryWeaponId"),
		Secondary = player:GetAttribute("SecondaryWeaponId") or "",
		ArmorTier = player:GetAttribute("ArmorTier") or "Light",
		Medikits = player:GetAttribute("Medikits") or 0,
		Food = player:GetAttribute("Food") or 0,
		PrimaryReserve = player:GetAttribute("PrimaryReserve") or 0,
		SecondaryReserve = player:GetAttribute("SecondaryReserve") or 0,
	}
	if not custom.Primary or custom.Primary == "" then
		local class = Config.Classes[player:GetAttribute("ClassName") or Config.DefaultClass]
		custom.Primary = class.Loadout.Primary
		custom.PrimaryReserve = class.Loadout.PrimaryReserve
	end
	refreshCustom()
	customPanel.Visible = true
end

local customizeButton = Instance.new("TextButton")
customizeButton.Name = "CustomizeButton"
customizeButton.Size = UDim2.fromOffset(308, 38)
customizeButton.Position = UDim2.fromOffset(16, 376)
customizeButton.BackgroundColor3 = Color3.fromRGB(90, 20, 70)
customizeButton.BackgroundTransparency = 0.15
customizeButton.BorderSizePixel = 0
customizeButton.Font = Enum.Font.GothamBlack
customizeButton.TextSize = 15
customizeButton.TextColor3 = WHITE
customizeButton.Text = T("hud.customize")
customizeButton.AutoButtonColor = true
customizeButton.Parent = gui
corner(customizeButton, 8)
customizeButton.MouseButton1Click:Connect(toggleCustomPanel)

-- Feedback dal server ---------------------------------------------------------
local bannerToken = 0
BannerRemote.OnClientEvent:Connect(function(titleKey, subtitleKey, params)
	local title = T(titleKey, params)
	local subtitle = T(subtitleKey, params)
	bannerToken = bannerToken + 1
	local token = bannerToken
	bannerTitle.Text = title or ""
	bannerSub.Text = subtitle or ""
	task.spawn(function()
		task.wait(3.2)
		if bannerToken == token then
			bannerTitle.Text = ""
			bannerSub.Text = ""
		end
	end)
end)

HitMarkerRemote.OnClientEvent:Connect(function(damage, isHeadshot, empty, killed)
	if empty then
		hitLabel.Text = T("hud.empty_mag")
		hitLabel.TextColor3 = CYAN
	elseif killed then
		hitLabel.Text = T("hud.eliminated", { damage = damage })
		hitLabel.TextColor3 = MAGENTA
	elseif isHeadshot then
		hitLabel.Text = T("hud.headshot", { damage = damage })
		hitLabel.TextColor3 = MAGENTA
	else
		hitLabel.Text = tostring(damage)
		hitLabel.TextColor3 = WHITE
	end
	task.spawn(function()
		task.wait(0.7)
		hitLabel.Text = ""
	end)
end)

-- Cache suoni sparo: istanze create subito, precaricate e "riscaldate"
-- con una riproduzione muta, cosi il primo sparo non aspetta il download
-- dell'asset (ritardo di circa 1 secondo al primo utilizzo).
local shotSoundTemplates = {}
do
	local soundService = game:GetService("SoundService")
	local toPreload = {}
	for weaponId, weapon in pairs(Config.Weapons) do
		if weapon.Sound and weapon.Sound.Id ~= "" then
			local template = Instance.new("Sound")
			template.Name = "BOBShot_" .. weaponId
			template.SoundId = weapon.Sound.Id
			template.Volume = 0
			template.Parent = soundService
			shotSoundTemplates[weaponId] = template
			table.insert(toPreload, template)
		end
	end
	task.spawn(function()
		game:GetService("ContentProvider"):PreloadAsync(toPreload)
		for _, template in pairs(shotSoundTemplates) do
			template:Play()
		end
		task.wait(0.15)
		for _, template in pairs(shotSoundTemplates) do
			template:Stop()
		end
	end)
end

-- Suono di sparo posizionale, coerente col tipo di arma (Config.Sound):
-- volume, pitch e distanza di udibilita diversi per ogni arma.
playShotSound = function(origin, weaponId, localShooter)
	local weapon = weaponId and Config.Weapons[weaponId]
	local soundConfig = weapon and weapon.Sound
	if not soundConfig or soundConfig.Id == "" then
		return
	end
	if localShooter then
		-- Chi spara: clone del suono in cache (gia caricato) in
		-- SoundService, immediato anche al primo colpo.
		local template = shotSoundTemplates[weaponId]
		local sound = template and template:Clone() or Instance.new("Sound")
		sound.SoundId = soundConfig.Id
		sound.Volume = soundConfig.Volume or 0.9
		sound.PlaybackSpeed = soundConfig.Pitch or 1
		sound.Parent = game:GetService("SoundService")
		sound:Play()
		Debris:AddItem(sound, 3)
		return
	end
	local emitter = Instance.new("Part")
	emitter.Name = "ShotSound"
	emitter.Size = Vector3.new(0.2, 0.2, 0.2)
	emitter.CFrame = CFrame.new(origin)
	emitter.Transparency = 1
	emitter.Anchored = true
	emitter.CanCollide = false
	emitter.CanQuery = false
	emitter.CanTouch = false
	emitter.Parent = Workspace
	local template = shotSoundTemplates[weaponId]
	local sound = template and template:Clone() or Instance.new("Sound")
	sound.SoundId = soundConfig.Id
	sound.Volume = soundConfig.Volume or 0.9
	sound.PlaybackSpeed = soundConfig.Pitch or 1
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = 12
	sound.RollOffMaxDistance = soundConfig.RollOffMax or 300
	sound.Parent = emitter
	sound:Play()
	Debris:AddItem(emitter, 3)
end

TracerRemote.OnClientEvent:Connect(function(origin, target, color, weaponId, shooterUserId)
	if shooterUserId ~= player.UserId then
		playShotSound(origin, weaponId)
	end
	if typeof(origin) ~= "Vector3" or typeof(target) ~= "Vector3" then
		return
	end
	local distance = (target - origin).Magnitude
	if distance < 1 then
		return
	end
	local tracer = Instance.new("Part")
	tracer.Name = "Tracer"
	tracer.Size = Vector3.new(0.09, 0.09, distance)
	tracer.CFrame = CFrame.lookAt((origin + target) / 2, target)
	tracer.Color = color or CYAN
	tracer.Material = Enum.Material.Neon
	tracer.Anchored = true
	tracer.CanCollide = false
	tracer.CanQuery = false
	tracer.CanTouch = false
	tracer.Parent = Workspace
	Debris:AddItem(tracer, 0.09)
end)

-- SQUAD JAM HUD --------------------------------------------------------------
local squadPanel = panel(gui, "SquadPanel", UDim2.fromOffset(320, 330),
	UDim2.new(1, -336, 0, 16), 0.18)
squadPanel.Visible = false
local squadTitle = label(squadPanel, "SquadTitle", T("squad.title"),
	UDim2.new(1, -20, 0, 28), UDim2.fromOffset(12, 6), 20,
	Color3.fromRGB(255, 140, 40))
local squadTimer = label(squadPanel, "SquadTimer", "",
	UDim2.new(1, -20, 0, 24), UDim2.fromOffset(12, 34), 16, WHITE)
local squadStandings = label(squadPanel, "SquadStandings", "",
	UDim2.new(1, -20, 0, 132), UDim2.fromOffset(12, 62), 15, WHITE)
squadStandings.TextYAlignment = Enum.TextYAlignment.Top
local squadMembersLabel = label(squadPanel, "SquadMembers", "",
	UDim2.new(1, -20, 0, 84), UDim2.fromOffset(12, 198), 13, GREY)
squadMembersLabel.TextYAlignment = Enum.TextYAlignment.Top
squadMembersLabel.TextWrapped = true
local squadStatus = label(squadPanel, "SquadStatus", "",
	UDim2.new(1, -20, 0, 40), UDim2.fromOffset(12, 284), 14, CYAN)
squadStatus.TextWrapped = true
squadStatus.TextYAlignment = Enum.TextYAlignment.Top
local skipButton = Instance.new("TextButton")
skipButton.Name = "SquadSkip"
skipButton.Size = UDim2.fromOffset(150, 40)
skipButton.Position = UDim2.new(0.5, -75, 0, 284)
skipButton.BackgroundColor3 = Color3.fromRGB(255, 140, 40)
skipButton.BorderSizePixel = 0
skipButton.Font = Enum.Font.GothamBlack
skipButton.TextSize = 17
skipButton.TextColor3 = WHITE
skipButton.Text = T("squad.skip")
skipButton.Visible = false
skipButton.Parent = squadPanel
corner(skipButton, 10)
skipButton.MouseButton1Click:Connect(function()
	SquadJamSkipRemote:FireServer()
end)
-- Il pannello cresce solo quanto serve alle righe membro (nome + dettaglio
-- BOT): stato e pulsante SKIP scorrono sotto l'elenco.
local function layoutSquadPanel(memberLineCount)
	local membersHeight = memberLineCount * 17 + 4
	squadMembersLabel.Size = UDim2.new(1, -20, 0, membersHeight)
	local statusY = 198 + membersHeight + 6
	squadStatus.Position = UDim2.fromOffset(12, statusY)
	skipButton.Position = UDim2.new(0.5, -75, 0, statusY)
	squadPanel.Size = UDim2.fromOffset(320, statusY + 46)
end
local squadToastLabel = label(gui, "SquadToast", "",
	UDim2.fromOffset(420, 34), UDim2.new(0.5, -210, 0.62, 0), 22,
	Color3.fromRGB(255, 205, 80), Enum.TextXAlignment.Center)
squadToastLabel.Font = Enum.Font.GothamBlack
local squadToastToken = 0
SquadJamToastRemote.OnClientEvent:Connect(function(key, params)
	squadToastToken = squadToastToken + 1
	local token = squadToastToken
	squadToastLabel.Text = T(key, params)
	task.spawn(function()
		task.wait(1.6)
		if squadToastToken == token then
			squadToastLabel.Text = ""
		end
	end)
end)

local function formatClock(seconds)
	return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

SquadJamStateRemote.OnClientEvent:Connect(function(snapshot)
	if typeof(snapshot) ~= "table" or snapshot.Phase == "Idle" then
		squadPanel.Visible = false
		return
	end
	local myTeam = player:GetAttribute("SquadTeam") or 0
	squadPanel.Visible = true
	if snapshot.Phase == "Queue" then
		squadTimer.Text = T("squad.queue", {
			seconds = snapshot.TimeLeft, players = snapshot.Queued or 0 })
		skipButton.Visible = myTeam > 0
		skipButton.Text = T("squad.skip_wait", {
			done = snapshot.Skipped or 0, total = snapshot.Queued or 0 })
	else
		squadTimer.Text = formatClock(snapshot.TimeLeft or 0)
		skipButton.Visible = false
	end
	local lines = {}
	for teamIndex, team in ipairs(snapshot.Teams) do
		local marker = teamIndex == myTeam and "> " or "  "
		table.insert(lines, marker .. T("squad.team", { team = teamIndex })
			.. "  -  " .. T("squad.points", { points = team.Points }))
	end
	squadStandings.Text = table.concat(lines, "\n")
	squadStatus.Text = ""
	if myTeam > 0 and snapshot.Teams[myTeam] then
		local memberLines = {}
		local memberVisualLines = 0
		for _, member in ipairs(snapshot.Teams[myTeam].Members) do
			local stateText = member.State == "Alive" and T("squad.alive")
				or member.State == "Downed" and T("squad.downed")
				or T("squad.eliminated")
			table.insert(memberLines, member.Name .. "  [" .. stateText .. "]")
			memberVisualLines = memberVisualLines + 1
			-- Dettaglio compatto (BOT): classe/personalita/difficolta e
			-- statistiche, se il server li fornisce.
			local detail = {}
			if type(member.Subtitle) == "string" and member.Subtitle ~= "" then
				table.insert(detail, member.Subtitle)
			end
			if type(member.StatsText) == "string" and member.StatsText ~= "" then
				table.insert(detail, member.StatsText)
			end
			if #detail > 0 then
				local detailText = "  " .. table.concat(detail, " | ")
				table.insert(memberLines, detailText)
				-- Stima righe a capo (~48 caratteri per riga a questa larghezza).
				memberVisualLines = memberVisualLines
					+ math.max(1, math.ceil(#detailText / 48))
			end
			if member.PlayerUserId == player.UserId then
				if member.State == "Downed" then
					squadStatus.Text = T("squad.downed_you")
				elseif member.State == "Eliminated"
					and snapshot.Phase == "Playing" then
					local points = snapshot.Teams[myTeam].Points
					if points >= member.RespawnCost then
						squadStatus.Text = T("squad.respawn_wait", {
							seconds = Config.SquadJam.RespawnDelaySeconds,
							cost = member.RespawnCost })
					else
						squadStatus.Text = T("squad.respawn_no_points",
							{ cost = member.RespawnCost })
					end
				elseif snapshot.Phase == "Playing" then
					squadStatus.Text = T("squad.respawn_cost",
						{ cost = member.RespawnCost })
						.. "\n" .. T("squad.revive_hint")
				end
			end
		end
		squadMembersLabel.Text = table.concat(memberLines, "\n")
		layoutSquadPanel(memberVisualLines)
	else
		squadMembersLabel.Text = ""
		layoutSquadPanel(0)
	end
end)
