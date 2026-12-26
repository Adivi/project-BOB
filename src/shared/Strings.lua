-- PROJECT BOB - file di risorse testuali (localizzazione)
--
-- TUTTI i testi visibili al giocatore vivono qui, separati dal codice.
-- Lingua predefinita: inglese ("en"). L'italiano ("it") e gia incluso:
-- per cambiare lingua basta Config.Language in Config.lua
-- ("en", "it", oppure "auto" per usare la lingua del giocatore Roblox).
--
-- Per aggiungere una lingua: copia la tabella "en", rinominala con il
-- codice lingua (es. "es", "pt", "de") e traduci i valori.
-- I segnaposto come {name} vengono sostituiti a runtime.
--
-- Nota Roblox: un gioco pubblicato non puo leggere un file dal computer
-- del giocatore, quindi questo file viaggia dentro la place come
-- ModuleScript (con Rojo viene sincronizzato automaticamente).
-- La copia per traduttori in formato CSV si genera con
-- tools/export_localization_csv.py -> localization/strings.csv

local Strings = {}

Strings.DefaultLanguage = "en"
Strings.Language = "en" -- impostata dal client in base a Config.Language

Strings.Languages = {
	en = {
		["hud.health"] = "HEALTH",
		["hud.stamina"] = "STAMINA",
		["hud.speed"] = "SPEED {speed} / {max} stud/s",
		["hud.weight"] = "Weight",
		["hud.armor"] = "Armor",
		["hud.medikit"] = "Medikit",
		["hud.food"] = "Food",
		["hud.reloading"] = "RELOADING...",
		["hud.you"] = "YOU",
		["hud.controls"] = "Click: shoot  |  Right click: aim  |  1/2: weapon  |  R: reload  |  Move: auto-accelerate  |  Q: dodge  |  H: medikit  |  G: food  |  C: loadout",
		["hud.fire"] = "FIRE",
		["hud.aim"] = "AIM",
		["hud.dodge"] = "DODGE",
		["hud.reload"] = "RELOAD",
		["hud.empty_mag"] = "EMPTY MAG - R",
		["hud.eliminated"] = "ELIMINATED  +{damage}",
		["hud.headshot"] = "HEADSHOT  {damage}",

		["weight.medium"] = "Medium",
		

		["class.player_killer.description"] = "Assault and close combat. Fast, deadly, lightly protected.",
		["class.tank.description"] = "Resistance and territory control. Heavy gear, slow movement.",
		["class.sniper.description"] = "Long-range elimination. Precision from the rifle, not from innate bonuses.",
		["class.scout.description"] = "Recon and mobility. Fastest setup, minimal protection.",
		["class.support.description"] = "Squad assistance and survival. More healing and shared resources.",

		["weapon.hecate.tooltip"] = "Precision rifle - hold right click to aim",
		["target.name"] = "Practice Target",

		["banner.duel"] = "DUEL",
		["banner.versus"] = "{a}  vs  {b}",
		["banner.get_ready"] = "Get ready...",
		["banner.go"] = "GO!",
		["banner.first_to"] = "First to {rounds} rounds wins the Duel",
		["banner.round_to"] = "ROUND TO {name}",
		["banner.score"] = "{a} - {b}",
		["banner.draw"] = "DRAW",
		["banner.no_points"] = "No points awarded",
		["banner.victory"] = "{name} WINS",
		["banner.returning_lobby"] = "Returning to lobby...",
		["banner.title"] = "PROJECT BOB",
		["banner.waiting"] = "Waiting for 2 players for the Duel - train at the range meanwhile",
		["banner.welcome"] = "Pick a class and train at the range: the Duel starts with 2 players",
		["hud.armor_points"] = "ARMOR",
		["hud.primary"] = "PRIMARY",
		["hud.secondary"] = "SECONDARY",
		["hud.customize"] = "CUSTOMIZE LOADOUT [C]",
		["hud.apply"] = "APPLY",
		["hud.close"] = "CLOSE",
		["hud.none"] = "None",
		["hud.capacity"] = "Capacity",
		["hud.loadout"] = "LOADOUT",
		["hud.stats"] = "ATK {attack}  DEF {defense}  MOB {mobility}  ACC {accuracy}  SUP {support}",
		["hud.preset_note"] = "Preset stats describe the starting gear, not innate bonuses.",
		["hud.over_capacity"] = "OVER CAPACITY",
		["hud.reserve_ammo"] = "Primary reserve ammo",
		["loot.pickup"] = "Pick up",
		["loot.medikit"] = "Medikit x{count}",
		["loot.food"] = "Food x{count}",
		["weight.maximum"] = "Maximum",
		["weight.high"] = "High",
		["weight.reduced"] = "Reduced",
		["weight.very_reduced"] = "Very reduced",
		["armor.none"] = "No armor",
		["armor.ultralight"] = "Ultralight armor",
		["armor.light"] = "Light armor",
		["armor.medium"] = "Medium armor",
		["armor.heavy"] = "Heavy armor",
		["weapon.assault_rifle.name"] = "Assault Rifle",
		["weapon.light_assault_rifle.name"] = "Light Assault Rifle",
		["weapon.smg.name"] = "Compact SMG",
		["weapon.lmg.name"] = "Light Machine Gun",
		["weapon.hecate.name"] = "Hecate II",
		["weapon.pistol.name"] = "Pistol",
		["weapon.compact_pistol.name"] = "Compact Pistol",
		["weapon.light_pistol.name"] = "Light Pistol",
		["weapon.tooltip"] = "Hold right click to aim - 1/2 to switch weapon",

		["squad.title"] = "SQUAD JAM",
		["squad.queue"] = "Starting in {seconds}s - {players} in queue",
		["squad.skip"] = "SKIP",
		["squad.skip_wait"] = "SKIP ({done}/{total})",
		["squad.team"] = "TEAM {team}",
		["squad.points"] = "{points} pts",
		["squad.time_left"] = "{time}",
		["squad.alive"] = "ALIVE",
		["squad.downed"] = "DOWNED",
		["squad.eliminated"] = "ELIMINATED",
		["squad.respawn_cost"] = "Respawn cost: {cost} pts",
		["squad.respawn_wait"] = "Respawning in {seconds}s (cost {cost})",
		["squad.respawn_no_points"] = "Not enough points to respawn ({cost} needed)",
		["squad.downed_you"] = "YOU ARE DOWN - a teammate can revive you [hold E]",
		["squad.revive_hint"] = "Hold E to revive your teammate",
		["squad.toast_hit"] = "+{points} HIT",
		["squad.toast_kill"] = "+{points} KILL",
		["squad.toast_oneshot"] = "+{points} ONE SHOT KILL",
		["squad.toast_revive"] = "+{points} REVIVE",
		["squad.toast_teamkill"] = "{points} TEAM KILL",
		["squad.toast_respawn"] = "-{cost} RESPAWN",
		["squad.toast_contact"] = "CONTACT {direction} {distance}m",
		["squad.toast_share_medikit"] = "{name} gave you a medikit",
		["squad.toast_share_food"] = "{name} gave you food",
		["squad.profile_stats"] = "{name} K{kills}/D{deaths} {points}pts",
		["banner.squad_start"] = "SQUAD JAM - GO!",
		["banner.squad_win"] = "TEAM {team} WINS SQUAD JAM",
		["banner.squad_draw"] = "SQUAD JAM DRAW",
		["banner.squad_queue"] = "SQUAD JAM queue - step on the orange pad",
	},
	it = {
		["hud.health"] = "SALUTE",
		["hud.stamina"] = "STAMINA",
		["hud.speed"] = "VELOCITA {speed} / {max} stud/s",
		["hud.weight"] = "Peso",
		["hud.armor"] = "Armatura",
		["hud.medikit"] = "Medikit",
		["hud.food"] = "Cibo",
		["hud.reloading"] = "RICARICA...",
		["hud.you"] = "TU",
		["hud.controls"] = "Click: spara  |  Tasto destro: mira  |  1/2: arma  |  R: ricarica  |  Muoviti: accelerazione automatica  |  Q: schivata  |  H: medikit  |  G: cibo  |  C: equipaggiamento",
		["hud.fire"] = "FUOCO",
		["hud.aim"] = "MIRA",
		["hud.dodge"] = "SCHIVA",
		["hud.reload"] = "RICARICA",
		["hud.empty_mag"] = "CARICATORE VUOTO - R",
		["hud.eliminated"] = "ELIMINATO  +{damage}",
		["hud.headshot"] = "HEADSHOT  {damage}",

		["weight.medium"] = "Media",
		

		["class.player_killer.description"] = "Assalto e combattimento ravvicinato. Veloce, letale, poco protetto.",
		["class.tank.description"] = "Resistenza e controllo del territorio. Equipaggiamento pesante, lento.",
		["class.sniper.description"] = "Eliminazione a lunga distanza. La precisione viene dal fucile, non da bonus innati.",
		["class.scout.description"] = "Ricognizione e mobilita. Configurazione piu veloce, protezione minima.",
		["class.support.description"] = "Assistenza e sopravvivenza della squadra. Piu cure e risorse condivisibili.",

		["weapon.hecate.tooltip"] = "Fucile di precisione - tasto destro per mirare",
		["target.name"] = "Bersaglio",

		["banner.duel"] = "DUEL",
		["banner.versus"] = "{a}  vs  {b}",
		["banner.get_ready"] = "Preparati...",
		["banner.go"] = "VIA!",
		["banner.first_to"] = "Primo a {rounds} round vince il Duel",
		["banner.round_to"] = "ROUND A {name}",
		["banner.score"] = "{a} - {b}",
		["banner.draw"] = "PAREGGIO",
		["banner.no_points"] = "Nessun punto assegnato",
		["banner.victory"] = "VITTORIA DI {name}",
		["banner.returning_lobby"] = "Torno in lobby...",
		["banner.title"] = "PROJECT BOB",
		["banner.waiting"] = "In attesa di 2 giocatori per il Duel - intanto allenati al poligono",
		["banner.welcome"] = "Scegli una classe, allenati al poligono: il Duel parte con 2 giocatori",
		["hud.armor_points"] = "ARMATURA",
		["hud.primary"] = "PRIMARIA",
		["hud.secondary"] = "SECONDARIA",
		["hud.customize"] = "PERSONALIZZA [C]",
		["hud.apply"] = "APPLICA",
		["hud.close"] = "CHIUDI",
		["hud.none"] = "Nessuna",
		["hud.capacity"] = "Capacita",
		["hud.loadout"] = "EQUIPAGGIAMENTO",
		["hud.stats"] = "ATT {attack}  DIF {defense}  MOB {mobility}  PRE {accuracy}  SUP {support}",
		["hud.preset_note"] = "Le statistiche descrivono l'equipaggiamento iniziale, non bonus innati.",
		["hud.over_capacity"] = "OLTRE LA CAPACITA",
		["hud.reserve_ammo"] = "Munizioni riserva primaria",
		["loot.pickup"] = "Raccogli",
		["loot.medikit"] = "Medikit x{count}",
		["loot.food"] = "Cibo x{count}",
		["weight.maximum"] = "Massima",
		["weight.high"] = "Elevata",
		["weight.reduced"] = "Ridotta",
		["weight.very_reduced"] = "Molto ridotta",
		["armor.none"] = "Nessuna armatura",
		["armor.ultralight"] = "Armatura ultraleggera",
		["armor.light"] = "Armatura leggera",
		["armor.medium"] = "Armatura media",
		["armor.heavy"] = "Armatura pesante",
		["weapon.assault_rifle.name"] = "Fucile d'assalto",
		["weapon.light_assault_rifle.name"] = "Fucile d'assalto leggero",
		["weapon.smg.name"] = "SMG compatta",
		["weapon.lmg.name"] = "Mitragliatrice leggera",
		["weapon.hecate.name"] = "Hecate II",
		["weapon.pistol.name"] = "Pistola",
		["weapon.compact_pistol.name"] = "Pistola compatta",
		["weapon.light_pistol.name"] = "Pistola leggera",
		["weapon.tooltip"] = "Tasto destro per mirare - 1/2 per cambiare arma",
		["squad.title"] = "SQUAD JAM",
		["squad.queue"] = "Partenza tra {seconds}s - {players} in coda",
		["squad.skip"] = "SALTA",
		["squad.skip_wait"] = "SALTA ({done}/{total})",
		["squad.team"] = "SQUADRA {team}",
		["squad.points"] = "{points} punti",
		["squad.time_left"] = "{time}",
		["squad.alive"] = "VIVO",
		["squad.downed"] = "A TERRA",
		["squad.eliminated"] = "ELIMINATO",
		["squad.respawn_cost"] = "Costo respawn: {cost} punti",
		["squad.respawn_wait"] = "Respawn tra {seconds}s (costo {cost})",
		["squad.respawn_no_points"] = "Punti insufficienti per il respawn (servono {cost})",
		["squad.downed_you"] = "SEI A TERRA - un compagno puo rianimarti [tieni E]",
		["squad.revive_hint"] = "Tieni premuto E per rianimare il compagno",
		["squad.toast_hit"] = "+{points} COLPITO",
		["squad.toast_kill"] = "+{points} KILL",
		["squad.toast_oneshot"] = "+{points} KILL ONE SHOT",
		["squad.toast_revive"] = "+{points} RIANIMAZIONE",
		["squad.toast_teamkill"] = "{points} FUOCO AMICO",
		["squad.toast_respawn"] = "-{cost} RESPAWN",
		["squad.toast_contact"] = "CONTATTO {direction} {distance}m",
		["squad.toast_share_medikit"] = "{name} ti ha dato un medikit",
		["squad.toast_share_food"] = "{name} ti ha dato del cibo",
		["squad.profile_stats"] = "{name} K{kills}/D{deaths} {points} punti",
		["banner.squad_start"] = "SQUAD JAM - VIA!",
		["banner.squad_win"] = "LA SQUADRA {team} VINCE LA SQUAD JAM",
		["banner.squad_draw"] = "SQUAD JAM IN PAREGGIO",
		["banner.squad_queue"] = "Coda SQUAD JAM - sali sul pad arancione",
	},
}

-- Restituisce il testo per la chiave nella lingua attiva.
-- Se la chiave non esiste, restituisce la chiave stessa: cosi il server
-- puo inviare anche testi letterali (numeri del countdown, nomi).
function Strings.T(key, params)
	if typeof(key) ~= "string" then
		return ""
	end
	local language = Strings.Languages[Strings.Language]
	local fallback = Strings.Languages[Strings.DefaultLanguage]
	local text = (language and language[key]) or (fallback and fallback[key]) or key
	if params then
		text = string.gsub(text, "{(%w+)}", function(name)
			local value = params[name]
			return value ~= nil and tostring(value) or ("{" .. name .. "}")
		end)
	end
	return text
end

return Strings
