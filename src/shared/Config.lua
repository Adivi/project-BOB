-- PROJECT BOB - configurazione condivisa
-- Tutti i valori di bilanciamento del prototipo vivono qui.
--
-- Principio di design: nessuna abilita soprannaturale, nessun bonus innato.
-- Senza equipaggiamento tutti i personaggi sono identici: le classi sono
-- solo configurazioni iniziali di armi, armatura e risorse, e il peso
-- totale in kg determina la mobilita in modo continuo.

local Config = {}

Config.GameName = "PROJECT BOB"
-- Lingua UI: "en" (predefinita), "it", oppure "auto" (lingua del giocatore).
-- I testi sono in Strings.lua, separati dal codice.
Config.Language = "en"
Config.RoundsToWin = 3
Config.CountdownSeconds = 3
Config.RoundSeconds = 180

-- Personaggio base, identico per tutti --------------------------------------
Config.BaseHealth = 100
Config.BaseStamina = 100 -- energia: velocita oltre la camminata e schivate
Config.InventoryCapacityKg = 45

-- Movimento a inerzia, senza tasto Sprint -----------------------------------
-- Il personaggio parte a StartSpeed e accelera da solo fino a MaxSpeed.
-- MaxSpeed e tempo di accelerazione dipendono SOLO dal peso totale (kg):
-- le ancore qui sotto sono tarate sui loadout iniziali proposti da Roberto
-- (Scout 11 kg -> 26 stud/s in 1.5 s, PK 14.1 -> 23 in 2 s,
-- Sniper 15 -> 20 in 2.5 s, Support 20 -> 19 in 3 s, Tank 32.1 -> 14 in 4 s)
-- e interpolate in modo continuo: cambiando equipaggiamento/peso cambiano
-- le prestazioni, mai per bonus di classe.
-- Accelerazione e velocita massima NON sono proporzionali: chi e pesante
-- accelera piano ma conserva piu inerzia in curva e in arresto
-- (TurnBrake/StopDecel piu bassi).
local SPEED_ANCHORS = { -- { peso kg, velocita massima stud/s }
	{ 0, 28 }, { 11, 26 }, { 14.1, 23 }, { 15, 20 },
	{ 20, 19 }, { 32.1, 14 }, { 45, 11 },
}
local ACCEL_ANCHORS = { -- { peso kg, secondi da StartSpeed a MaxSpeed }
	{ 0, 1.2 }, { 11, 1.5 }, { 14.1, 2 }, { 15, 2.5 },
	{ 20, 3 }, { 32.1, 4 }, { 45, 5 },
}
local function interpolate(anchors, weightKg)
	if weightKg <= anchors[1][1] then
		return anchors[1][2]
	end
	for i = 2, #anchors do
		if weightKg <= anchors[i][1] then
			local x0, y0 = anchors[i - 1][1], anchors[i - 1][2]
			local x1, y1 = anchors[i][1], anchors[i][2]
			return y0 + (y1 - y0) * (weightKg - x0) / (x1 - x0)
		end
	end
	return anchors[#anchors][2]
end

function Config.GetMovement(weightKg)
	local maxSpeed = interpolate(SPEED_ANCHORS, weightKg)
	local accelTime = interpolate(ACCEL_ANCHORS, weightKg)
	return {
		StartSpeed = 8, -- velocita immediata appena si preme il movimento
		WalkSpeed = 12, -- tetto senza stamina / soglia consumo nullo
		MaxSpeed = maxSpeed,
		AccelTime = accelTime,
		Acceleration = (maxSpeed - 8) / accelTime, -- stud/s^2 in linea retta
		-- Frenata per correggere la traiettoria: piu peso = piu inerzia.
		TurnBrake = math.clamp(38 - weightKg * 0.5, 16, 34), -- frenata in curva/inversione
		TurnRate = math.clamp(240 - weightKg * 3.4, 120, 220), -- gradi/s base
		-- Decelerazione rilasciando il comando: niente scivolata eccessiva.
		StopDecel = math.clamp(26 - weightKg * 0.35, 12, 24),
		AimMaxSpeed = 10, -- mirando: tetto piu basso, accelerazione ridotta
		AimAccelFactor = 0.45,
		StaminaRegen = math.clamp(27 - weightKg * 0.45, 9, 25),
		DodgeCooldown = math.clamp(0.9 + weightKg * 0.045, 1.2, 3),
		DodgePower = math.clamp(44 - weightKg * 0.45, 24, 40),
	}
end

-- Stamina legata alla velocita effettiva, non a un tasto:
-- fino a 12 stud/s nessun consumo, 12-18 leggero, oltre 18 crescente.
-- Il peso amplifica il consumo: a parita di velocita chi e carico fatica
-- di piu. A stamina esaurita il tetto torna WalkSpeed (12), senza fermarsi.
function Config.StaminaDrainForSpeed(speed, weightKg)
	if speed <= 12 then
		return 0
	end
	local base
	if speed <= 18 then
		base = (speed - 12) * 0.55
	else
		base = 3.3 + (speed - 18) * 1.1
	end
	return base * (0.6 + weightKg * 0.025)
end

-- Chiave di localizzazione della fascia di peso (solo per la UI).
function Config.WeightTier(weightKg)
	if weightKg <= 10 then
		return "weight.maximum"
	elseif weightKg <= 20 then
		return "weight.high"
	elseif weightKg <= 30 then
		return "weight.medium"
	elseif weightKg <= 40 then
		return "weight.reduced"
	else
		return "weight.very_reduced"
	end
end

-- Icone grafiche (assets/icons/*.png, generate da tools/generate_icons.py).
-- Per usarle nell'HUD: caricale in Roblox Studio (Asset Manager > Images),
-- poi incolla qui gli ID come "rbxassetid://123456789". Vuoto = nascosta.
Config.Icons = {
	AssaultRifle = "", LightAssaultRifle = "", SMG = "", LMG = "",
	HecateII = "", Pistol = "", CompactPistol = "", LightPistol = "",
	Medikit = "", Food = "", Armor = "",
}

-- Armature: punti separati dalla salute. Assorbono una quota del danno
-- e si deteriorano; i medikit NON le riparano.
Config.ArmorTiers = {
	None = { NameKey = "armor.none", WeightKg = 0, Points = 0, Absorb = 0 },
	Ultralight = { NameKey = "armor.ultralight", WeightKg = 2, Points = 20, Absorb = 0.5 },
	Light = { NameKey = "armor.light", WeightKg = 3, Points = 35, Absorb = 0.6 },
	Medium = { NameKey = "armor.medium", WeightKg = 7, Points = 65, Absorb = 0.7 },
	Heavy = { NameKey = "armor.heavy", WeightKg = 12, Points = 115, Absorb = 0.75 },
}
Config.ArmorOrder = { "None", "Ultralight", "Light", "Medium", "Heavy" }

-- Armi ----------------------------------------------------------------------
-- Sound.Id: campioni da fuoco reali, tipo Audio verificato via API Roblox. I WAV
-- originali in assets/audio/ (tools/generate_sounds.py) vanno caricati
-- in Asset Manager e i loro ID sostituiti qui per suoni definitivi.
-- La precisione dipende dall'arma (Spread in gradi), non dalla classe.
Config.Weapons = {
	AssaultRifle = {
		NameKey = "weapon.assault_rifle.name", Slot = "Primary", WeightKg = 4,
		Damage = 13, HeadshotMultiplier = 1.6, Range = 500,
		FireCooldown = 0.11, Automatic = true, Magazine = 30,
		DefaultReserve = 120, MaxReserve = 240, ReloadSeconds = 2.0,
		FalloffStart = 140, FalloffEnd = 320, MinDamageFactor = 0.55,
		SpreadHip = 2.6, SpreadAim = 0.7, AimFov = 52, Scope = false,
		AmmoWeightKg = 0.02, Model = { Length = 3.4, Accent = Color3.fromRGB(255, 70, 85) },
		Sound = { Id = "rbxassetid://92011177452282", Volume = 0.95, Pitch = 1.0, RollOffMax = 320 },
	},
	LightAssaultRifle = {
		NameKey = "weapon.light_assault_rifle.name", Slot = "Primary", WeightKg = 3.5,
		Damage = 12, HeadshotMultiplier = 1.6, Range = 480,
		FireCooldown = 0.12, Automatic = true, Magazine = 30,
		DefaultReserve = 90, MaxReserve = 210, ReloadSeconds = 1.9,
		FalloffStart = 130, FalloffEnd = 300, MinDamageFactor = 0.55,
		SpreadHip = 2.4, SpreadAim = 0.65, AimFov = 52, Scope = false,
		AmmoWeightKg = 0.02, Model = { Length = 3.1, Accent = Color3.fromRGB(255, 205, 80) },
		Sound = { Id = "rbxassetid://92011177452282", Volume = 0.85, Pitch = 1.1, RollOffMax = 300 },
	},
	SMG = {
		NameKey = "weapon.smg.name", Slot = "Primary", WeightKg = 3,
		Damage = 10, HeadshotMultiplier = 1.5, Range = 320,
		FireCooldown = 0.075, Automatic = true, Magazine = 32,
		DefaultReserve = 128, MaxReserve = 256, ReloadSeconds = 1.7,
		FalloffStart = 70, FalloffEnd = 180, MinDamageFactor = 0.45,
		SpreadHip = 3.4, SpreadAim = 1.4, AimFov = 55, Scope = false,
		AmmoWeightKg = 0.015, Model = { Length = 2.5, Accent = Color3.fromRGB(70, 230, 170) },
		Sound = { Id = "rbxassetid://140374131796632", Volume = 0.6, Pitch = 1.2, RollOffMax = 220 },
	},
	LMG = {
		NameKey = "weapon.lmg.name", Slot = "Primary", WeightKg = 9,
		Damage = 12, HeadshotMultiplier = 1.5, Range = 520,
		FireCooldown = 0.095, Automatic = true, Magazine = 75,
		DefaultReserve = 225, MaxReserve = 450, ReloadSeconds = 3.8,
		FalloffStart = 150, FalloffEnd = 340, MinDamageFactor = 0.6,
		SpreadHip = 3.8, SpreadAim = 1.6, AimFov = 54, Scope = false,
		AmmoWeightKg = 0.02, Model = { Length = 4.0, Accent = Color3.fromRGB(80, 160, 255) },
		Sound = { Id = "rbxassetid://104958241297006", Volume = 1.0, Pitch = 0.8, RollOffMax = 340 },
	},
	HecateII = {
		NameKey = "weapon.hecate.name", Slot = "Primary", WeightKg = 7,
		Damage = 72, HeadshotMultiplier = 1.8, Range = 900,
		FireCooldown = 1.45, Automatic = false, Magazine = 5,
		DefaultReserve = 25, MaxReserve = 50, ReloadSeconds = 2.6,
		FalloffStart = 350, FalloffEnd = 800, MinDamageFactor = 0.65,
		SpreadHip = 4.5, SpreadAim = 0.05, AimFov = 32, Scope = true,
		AmmoWeightKg = 0.05, Model = { Length = 6.2, Accent = Color3.fromRGB(170, 110, 255) },
		Sound = { Id = "rbxassetid://6756664398", Volume = 1.3, Pitch = 0.85, RollOffMax = 650 },
	},
	Pistol = {
		NameKey = "weapon.pistol.name", Slot = "Secondary", WeightKg = 2,
		Damage = 16, HeadshotMultiplier = 1.7, Range = 300,
		FireCooldown = 0.28, Automatic = false, Magazine = 12,
		DefaultReserve = 48, MaxReserve = 96, ReloadSeconds = 1.4,
		FalloffStart = 80, FalloffEnd = 200, MinDamageFactor = 0.5,
		SpreadHip = 2.2, SpreadAim = 0.8, AimFov = 58, Scope = false,
		AmmoWeightKg = 0.01, Model = { Length = 1.3, Accent = Color3.fromRGB(0, 229, 255) },
		Sound = { Id = "rbxassetid://92011177452282", Volume = 0.9, Pitch = 1.2, RollOffMax = 240 },
	},
	CompactPistol = {
		NameKey = "weapon.compact_pistol.name", Slot = "Secondary", WeightKg = 1.5,
		Damage = 14, HeadshotMultiplier = 1.7, Range = 260,
		FireCooldown = 0.24, Automatic = false, Magazine = 10,
		DefaultReserve = 40, MaxReserve = 80, ReloadSeconds = 1.2,
		FalloffStart = 65, FalloffEnd = 170, MinDamageFactor = 0.5,
		SpreadHip = 2.5, SpreadAim = 1.0, AimFov = 58, Scope = false,
		AmmoWeightKg = 0.01, Model = { Length = 1.1, Accent = Color3.fromRGB(170, 110, 255) },
		Sound = { Id = "rbxassetid://140374131796632", Volume = 0.8, Pitch = 1.3, RollOffMax = 210 },
	},
	LightPistol = {
		NameKey = "weapon.light_pistol.name", Slot = "Secondary", WeightKg = 1.5,
		Damage = 13, HeadshotMultiplier = 1.6, Range = 260,
		FireCooldown = 0.22, Automatic = false, Magazine = 12,
		DefaultReserve = 48, MaxReserve = 96, ReloadSeconds = 1.15,
		FalloffStart = 65, FalloffEnd = 170, MinDamageFactor = 0.5,
		SpreadHip = 2.3, SpreadAim = 0.9, AimFov = 58, Scope = false,
		AmmoWeightKg = 0.01, Model = { Length = 1.15, Accent = Color3.fromRGB(70, 230, 170) },
		Sound = { Id = "rbxassetid://140374131796632", Volume = 0.75, Pitch = 1.4, RollOffMax = 200 },
	},
}
Config.PrimaryOrder = { "AssaultRifle", "SMG", "LMG", "HecateII", "LightAssaultRifle" }
Config.SecondaryOrder = { "Pistol", "CompactPistol", "LightPistol" }

-- Oggetti consumabili --------------------------------------------------------
-- Medikit = salute. Food = energia. Armor = protezione. Tre risorse distinte.
Config.Items = {
	Medikit = { NameKey = "hud.medikit", WeightKg = 1, Heal = 45, UseSeconds = 1.2, MaxCount = 5 },
	Food = { NameKey = "hud.food", WeightKg = 0.5, Energy = 60, UseSeconds = 0.8, MaxCount = 6 },
}

-- Classi: configurazioni iniziali, non vincoli -------------------------------
-- Stats (1-10) descrivono l'efficacia della configurazione iniziale,
-- NON bonus innati: servono solo a comunicare il ruolo in UI.
local function loadout(primary, secondary, armor, medikits, food, primaryReserve, secondaryReserve)
	return {
		Primary = primary, Secondary = secondary, ArmorTier = armor,
		Medikits = medikits, Food = food,
		PrimaryReserve = primaryReserve, SecondaryReserve = secondaryReserve,
	}
end

Config.Classes = {
	PlayerKiller = {
		DisplayName = "Player Killer", Icon = "PK",
		DescriptionKey = "class.player_killer.description",
		Stats = { Attack = 9, Defense = 5, Mobility = 8, Accuracy = 6, Support = 2 },
		Loadout = loadout("AssaultRifle", "Pistol", "Light", 1, 1, 120, 48),
		Color = Color3.fromRGB(255, 70, 85),
	},
	Tank = {
		DisplayName = "Tank", Icon = "TK",
		DescriptionKey = "class.tank.description",
		Stats = { Attack = 7, Defense = 10, Mobility = 3, Accuracy = 5, Support = 4 },
		Loadout = loadout("LMG", "Pistol", "Heavy", 2, 1, 225, 48),
		Color = Color3.fromRGB(80, 160, 255),
	},
	Sniper = {
		DisplayName = "Sniper", Icon = "SN",
		DescriptionKey = "class.sniper.description",
		Stats = { Attack = 9, Defense = 3, Mobility = 5, Accuracy = 10, Support = 3 },
		Loadout = loadout("HecateII", "CompactPistol", "Light", 1, 1, 25, 40),
		Color = Color3.fromRGB(170, 110, 255),
	},
	Scout = {
		DisplayName = "Scout", Icon = "SC",
		DescriptionKey = "class.scout.description",
		Stats = { Attack = 5, Defense = 2, Mobility = 10, Accuracy = 6, Support = 7 },
		Loadout = loadout("SMG", "LightPistol", "Ultralight", 1, 1, 128, 48),
		Color = Color3.fromRGB(70, 230, 170),
	},
	Support = {
		DisplayName = "Support", Icon = "SU",
		DescriptionKey = "class.support.description",
		Stats = { Attack = 5, Defense = 6, Mobility = 5, Accuracy = 5, Support = 10 },
		Loadout = loadout("LightAssaultRifle", "Pistol", "Medium", 3, 3, 90, 48),
		Color = Color3.fromRGB(255, 205, 80),
	},
}
Config.ClassOrder = { "PlayerKiller", "Tank", "Sniper", "Scout", "Support" }
Config.DefaultClass = "Sniper"

-- Peso totale di un loadout.
-- weaponsState (opzionale): { [weaponId] = { Ammo = n, Reserve = n } }
-- Se assente, usa caricatore pieno + riserve del loadout.
function Config.GetLoadoutWeightKg(loadoutData, weaponsState)
	local total = 0
	local function addWeapon(weaponId, reserveFallback)
		if not weaponId then
			return
		end
		local weapon = Config.Weapons[weaponId]
		if not weapon then
			return
		end
		total = total + weapon.WeightKg
		local state = weaponsState and weaponsState[weaponId]
		local bullets = state and (state.Ammo + state.Reserve)
			or (weapon.Magazine + (reserveFallback or weapon.DefaultReserve))
		total = total + bullets * weapon.AmmoWeightKg
	end
	addWeapon(loadoutData.Primary, loadoutData.PrimaryReserve)
	addWeapon(loadoutData.Secondary, loadoutData.SecondaryReserve)
	local armor = Config.ArmorTiers[loadoutData.ArmorTier]
	if armor then
		total = total + armor.WeightKg
	end
	total = total + (loadoutData.Medikits or 0) * Config.Items.Medikit.WeightKg
	total = total + (loadoutData.Food or 0) * Config.Items.Food.WeightKg
	return total
end

-- SQUAD JAM ------------------------------------------------------------------
-- 6 squadre da 4 (umani + BOT a riempire), 10 minuti, fuoco amico attivo.
-- Tutti i numeri della modalita vivono qui: tarali liberamente.
Config.SquadJam = {
	TeamCount = 6,
	TeamSize = 4,
	QueueSeconds = 30, -- attesa in lobby prima del via (tasto SKIP)
	MatchSeconds = 600, -- 10 minuti
	PointsHit = 10, -- colpire un avversario vivo
	PointsKill = 50, -- eliminazione normale
	PointsOneShotKill = 100, -- un colpo da salute piena: niente stato a terra
	PointsRevive = 30, -- rianimare un compagno a terra
	PointsTeamKill = -30, -- uccidere un compagno (fuoco amico)
	RespawnBaseCost = 50, -- costo respawn: 50 * (respawn gia fatti + 1)
	RespawnDelaySeconds = 5,
	BleedoutSeconds = 30, -- tempo a terra prima dell'eliminazione
	ReviveSeconds = 3, -- tieni premuto E vicino al compagno
	ReviveRange = 8,
	ReviveHealth = 40,
	DownedHealth = 50, -- colpi extra necessari per finire un a-terra
	BotShootRangeFactor = 0.75, -- i BOT sparano entro il 75% del raggio arma
	TeamColors = {
		Color3.fromRGB(255, 140, 40), -- arancione
		Color3.fromRGB(60, 170, 255), -- azzurro
		Color3.fromRGB(90, 210, 110), -- verde
		Color3.fromRGB(255, 80, 110), -- rosa/rosso
		Color3.fromRGB(255, 215, 70), -- giallo
		Color3.fromRGB(180, 120, 255), -- viola
	},

	-- BOT --------------------------------------------------------------------
	-- I BOT hanno le STESSE limitazioni fisiche e di equipaggiamento degli
	-- umani: stessa salute, stessa stamina, stesso peso in kg che determina
	-- la mobilita, stesse armi/armature/risorse e stessa capacita di 45 kg.
	-- La difficolta NON tocca salute, danni o velocita: cambia solo
	-- percezione e comportamento (tempi di reazione, precisione di mira,
	-- rumore nelle decisioni, uso delle coperture e qualita/rapidita delle
	-- informazioni condivise con la squadra). La personalita orienta le
	-- scelte tattiche tramite pesi relativi, senza alcun bonus innato.
	Bot = {
		ViewRange = 220, -- stud: distanza massima di avvistamento visivo
		ViewConeDegrees = 120, -- ampiezza del cono visivo frontale
		CloseSenseRange = 25, -- stud: percezione ravvicinata fuori dal cono
		MemorySeconds = 20, -- per quanto ricorda l'ultima posizione nota
		TeamIntelSeconds = 15, -- validita delle informazioni di squadra
		SearchSeconds = 8, -- durata della ricerca dopo aver perso il contatto
		DebugState = false, -- true: mostra lo stato decisionale (solo debug)
		ForceDifficulty = "", -- "" = nessuna forzatura; altrimenti chiave di Difficulties
		-- Pesi percentuali per assegnare la difficolta quando non e forzata
		-- ne fissata dal profilo.
		DifficultyMix = { Rookie = 20, Soldier = 40, Veteran = 30, Elite = 10 },
		-- Reaction/IntelDelay in secondi; Accuracy e FocusFire sono fattori;
		-- DecisionNoise e CoverSkill vanno da 0 a 1; IntelError in stud.
		Difficulties = {
			Rookie = { Label = "Rookie", Reaction = 1.2, Accuracy = 0.55, DecisionNoise = 0.35, CoverSkill = 0.4, IntelDelay = 2.5, IntelError = 25, FocusFire = 0.4 },
			Soldier = { Label = "Soldier", Reaction = 0.8, Accuracy = 0.75, DecisionNoise = 0.2, CoverSkill = 0.65, IntelDelay = 1.5, IntelError = 15, FocusFire = 0.65 },
			Veteran = { Label = "Veteran", Reaction = 0.5, Accuracy = 0.92, DecisionNoise = 0.1, CoverSkill = 0.85, IntelDelay = 0.8, IntelError = 8, FocusFire = 0.85 },
			Elite = { Label = "Elite", Reaction = 0.3, Accuracy = 1.05, DecisionNoise = 0.04, CoverSkill = 1.0, IntelDelay = 0.4, IntelError = 4, FocusFire = 1.0 },
		},
		-- Weights: pesi relativi (0-1) delle azioni candidate.
		-- RetreatHealth/HealHealth: soglie di salute (su 100).
		-- EngageRangeFactor: moltiplicatore degli EngageRanges di classe.
		-- PeekSeconds/CoverSeconds: tempi di esposizione/copertura.
		-- FollowDistance: distanza preferita dai compagni, in stud.
		Personalities = {
			-- Aggressivo: attacca e investiga, si ritira tardi, si espone a lungo.
			Aggressive = {
				Label = "Aggressive",
				Weights = { Attack = 0.95, Flank = 0.65, Cover = 0.25, Retreat = 0.10, Heal = 0.30, Revive = 0.35, Share = 0.25, Investigate = 0.85, Patrol = 0.35 },
				RetreatHealth = 15, HealHealth = 30, EngageRangeFactor = 1.15,
				PeekSeconds = 2.2, CoverSeconds = 0.8, FollowDistance = 28,
			},
			-- Prudente: copertura, cura e ritirata prima di tutto.
			Cautious = {
				Label = "Cautious",
				Weights = { Attack = 0.45, Flank = 0.35, Cover = 0.90, Retreat = 0.80, Heal = 0.85, Revive = 0.55, Share = 0.50, Investigate = 0.30, Patrol = 0.55 },
				RetreatHealth = 40, HealHealth = 65, EngageRangeFactor = 0.90,
				PeekSeconds = 0.8, CoverSeconds = 2.5, FollowDistance = 20,
			},
			-- Difensivo: tiene la posizione in copertura, pattuglia poco.
			Defensive = {
				Label = "Defensive",
				Weights = { Attack = 0.40, Flank = 0.20, Cover = 0.95, Retreat = 0.55, Heal = 0.60, Revive = 0.60, Share = 0.45, Investigate = 0.25, Patrol = 0.15 },
				RetreatHealth = 30, HealHealth = 55, EngageRangeFactor = 0.80,
				PeekSeconds = 1.0, CoverSeconds = 3.0, FollowDistance = 14,
			},
			-- Opportunista: aggira e colpisce quando conviene.
			Opportunist = {
				Label = "Opportunist",
				Weights = { Attack = 0.85, Flank = 0.95, Cover = 0.45, Retreat = 0.45, Heal = 0.40, Revive = 0.30, Share = 0.20, Investigate = 0.60, Patrol = 0.50 },
				RetreatHealth = 25, HealHealth = 40, EngageRangeFactor = 1.00,
				PeekSeconds = 1.5, CoverSeconds = 1.2, FollowDistance = 24,
			},
			-- Cooperativo: rianima, condivide risorse, resta vicino alla squadra.
			Cooperative = {
				Label = "Cooperative",
				Weights = { Attack = 0.55, Flank = 0.30, Cover = 0.60, Retreat = 0.50, Heal = 0.75, Revive = 0.95, Share = 0.95, Investigate = 0.40, Patrol = 0.45 },
				RetreatHealth = 30, HealHealth = 55, EngageRangeFactor = 0.90,
				PeekSeconds = 1.2, CoverSeconds = 1.8, FollowDistance = 10,
			},
			-- Esploratore: investiga, pattuglia e aggira, lontano dai compagni.
			Explorer = {
				Label = "Explorer",
				Weights = { Attack = 0.50, Flank = 0.75, Cover = 0.35, Retreat = 0.35, Heal = 0.45, Revive = 0.40, Share = 0.35, Investigate = 0.95, Patrol = 0.90 },
				RetreatHealth = 25, HealHealth = 45, EngageRangeFactor = 1.05,
				PeekSeconds = 1.4, CoverSeconds = 1.0, FollowDistance = 34,
			},
		},
		-- Distanza di ingaggio preferita per classe { minima, massima } in stud:
		-- deriva dal ruolo/equipaggiamento, non da bonus innati.
		EngageRanges = {
			PlayerKiller = { 25, 60 },
			Tank = { 20, 55 },
			Sniper = { 120, 220 },
			Scout = { 25, 60 },
			Support = { 40, 90 },
		},
		-- Roster dei BOT: callsign originali, classe/personalita/difficolta.
		-- Variant (opzionale) sovrascrive campi del loadout di classe
		-- (ArmorTier, Medikits, Food) restando entro la capacita di 45 kg:
		-- il peso risultante continua a determinare la mobilita come per
		-- un giocatore umano con lo stesso equipaggiamento.
		Profiles = {
			{ Name = "RAVEN-07", ClassName = "Sniper", Personality = "Cautious", Difficulty = "Veteran", Variant = { ArmorTier = "Light" } },
			{ Name = "VIPER-03", ClassName = "PlayerKiller", Personality = "Aggressive", Difficulty = "Elite", Variant = { Medikits = 2, Food = 2 } },
			{ Name = "GHOST-11", ClassName = "Scout", Personality = "Explorer", Difficulty = "Veteran", Variant = { ArmorTier = "Light" } },
			{ Name = "FALCON-02", ClassName = "Scout", Personality = "Opportunist", Difficulty = "Soldier", Variant = { Food = 2 } },
			{ Name = "BADGER-05", ClassName = "Tank", Personality = "Defensive", Difficulty = "Veteran", Variant = { Medikits = 3, Food = 2 } },
			{ Name = "HAVEN-04", ClassName = "Support", Personality = "Cooperative", Difficulty = "Soldier", Variant = { Medikits = 4, Food = 3 } },
			{ Name = "JACKAL-09", ClassName = "PlayerKiller", Personality = "Opportunist", Difficulty = "Soldier" },
			{ Name = "ORCHID-06", ClassName = "Sniper", Personality = "Defensive", Difficulty = "Soldier", Variant = { Medikits = 2 } },
			{ Name = "NOMAD-12", ClassName = "Scout", Personality = "Explorer", Difficulty = "Rookie", Variant = { Food = 3 } },
			{ Name = "BASTION-01", ClassName = "Tank", Personality = "Cautious", Difficulty = "Soldier", Variant = { ArmorTier = "Heavy" } },
			{ Name = "PULSE-08", ClassName = "Support", Personality = "Cooperative", Difficulty = "Veteran", Variant = { Medikits = 4, Food = 4 } },
			{ Name = "EMBER-10", ClassName = "PlayerKiller", Personality = "Aggressive", Difficulty = "Rookie", Variant = { ArmorTier = "Medium" } },
			{ Name = "WRAITH-13", ClassName = "Sniper", Personality = "Opportunist", Difficulty = "Elite", Variant = { ArmorTier = "Ultralight", Food = 2 } },
			{ Name = "COBALT-14", ClassName = "Tank", Personality = "Defensive", Difficulty = "Rookie", Variant = { Medikits = 2, Food = 2 } },
			{ Name = "MANTIS-15", ClassName = "Scout", Personality = "Aggressive", Difficulty = "Soldier", Variant = { ArmorTier = "Light", Food = 2 } },
			{ Name = "LUMEN-16", ClassName = "Support", Personality = "Cautious", Difficulty = "Veteran", Variant = { Medikits = 3, Food = 4 } },
			{ Name = "DUNE-17", ClassName = "PlayerKiller", Personality = "Explorer", Difficulty = "Soldier", Variant = { Food = 3 } },
			{ Name = "HARBOR-18", ClassName = "Support", Personality = "Cooperative", Difficulty = "Rookie", Variant = { Medikits = 4, Food = 2 } },
			{ Name = "ONYX-19", ClassName = "Sniper", Personality = "Cautious", Difficulty = "Soldier", Variant = { ArmorTier = "Medium", Medikits = 2 } },
			{ Name = "RHINO-20", ClassName = "Tank", Personality = "Aggressive", Difficulty = "Veteran", Variant = { Food = 3 } },
			{ Name = "QUIVER-21", ClassName = "Scout", Personality = "Cooperative", Difficulty = "Soldier", Variant = { Medikits = 3, Food = 2 } },
			{ Name = "SOLACE-22", ClassName = "Support", Personality = "Defensive", Difficulty = "Elite", Variant = { Medikits = 5, Food = 4 } },
			{ Name = "TALON-23", ClassName = "PlayerKiller", Personality = "Opportunist", Difficulty = "Veteran", Variant = { ArmorTier = "Medium", Medikits = 2 } },
			{ Name = "ZEPHYR-24", ClassName = "Sniper", Personality = "Explorer", Difficulty = "Rookie", Variant = { ArmorTier = "Ultralight", Food = 2 } },
		},
	},
}

return Config
