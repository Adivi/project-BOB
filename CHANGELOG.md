# Changelog — PROJECT BOB

## v0.6.2 — Mira con mouse bloccato al centro
- Tenendo premuto il tasto destro per mirare, il mouse si blocca al
  centro schermo: muovendolo si ruota la telecamera e il mirino segue
  lo sguardo, come negli shooter. Rilasciando, il cursore torna libero
  per i pulsanti HUD.

## v0.6.1 — Fix movimento personaggio
- Il momentum a inerzia viene applicato con il movimento nativo
  dell'Humanoid (WalkSpeed = velocita istantanea + Humanoid:Move nella
  direzione del momentum) invece del constraint LinearVelocity creato
  dal client, che in Studio lasciava il personaggio fermo.

## v0.6 — Ashfall District giocabile in Roblox
- `Arena.lua` riscritto: città distopica 240×180 stud costruita da codice
  dalla mappa tattica (Crater Plaza con monumento spezzato, Neon Market con
  bancarelle, Subway con arco e scale, Canal con acqua e due ponti,
  Elevated Rail diagonale interrotta con rampe di accesso, Sniper Tower e
  Rooftop con rampe, edifici distrutti con finestre neon, relitti d'auto,
  lampioni con luci puntiformi, insegne di zona in inglese).
- Spawn Duel simmetrici ovest/est, tre rotte nord/centro/sud, illuminazione
  notturna ciano/magenta. Lobby e poligono restano separati.

## v0.5 — Asset grafici armi e medikit
- Icone originali PNG trasparenti per le 8 armi (accento neon per modello),
  medikit, razione food e armatura, con contact sheet di anteprima.
  Generatore riproducibile: `tools/generate_icons.py`.
- Slot icona nell'HUD (arma equipaggiata + medikit): si attivano incollando
  gli ID Roblox in `Config.Icons` dopo l'upload in Asset Manager.
- Drop a terra con modelli 3D: valigetta medikit con croce verde, pacco
  razione, piastra armatura, sagoma arma con accento (niente più cubi neon).

## v0.4 — Movimento a inerzia, niente Sprint
- Rimossi tasto Shift e remote Sprint: accelerazione automatica da 8 stud/s.
- Velocità massima e tempo di accelerazione dal solo peso totale, ancore sui
  preset (Scout 26/1.5 s, PK 23/2 s, Sniper 20/2.5 s, Support 19/3 s,
  Tank 14/4 s) interpolate in modo continuo.
- Inerzia strategica: correzioni leggere ~90% velocità conservata, curve
  90° ~75%, inversioni 180° frenata a circa metà velocità; arresto
  progressivo; chi è pesante ruota e recupera più lentamente.
- Mira: tetto 10 stud/s, accelerazione ridotta, dispersione legata alla
  velocità effettiva (stabilità).
- Stamina dalla velocità: gratis fino a 12 stud/s, leggera 12-18, crescente
  oltre 18 e amplificata dal peso; a zero tetto alla camminata (12).
- HUD con velocità attuale/massima; schivata integrata nel momentum.

## v0.3 — Sistema classi da equipaggiamento
- Nessun bonus innato: identità delle classi solo da equipaggiamento e peso.
- 5 classi preset (PK, Tank, Sniper, Scout, Support) con primaria + secondaria:
  8 armi modellate, fuoco automatico, dispersione, cambio arma 1/2.
- Peso in kg per oggetto (munizioni incluse), mobilità continua, capacità 45 kg.
- Armatura a punti separata dalla salute, assorbe e si deteriora.
- Medikit = salute, food = energia, armor = protezione.
- Editor loadout personalizzato (tasto C) con validazione server.
- Drop completo dell'equipaggiamento alla morte, raccolta con E e scambio.

## v0.2 — Identità grafica e localizzazione
- Direzione grafica ciano/magenta approvata, key art Tank vs Scout.
- UI in inglese, testi separati in `src/shared/Strings.lua`
  (italiano incluso, `Config.Language` anche `"auto"`).
- `localization/strings.csv` + exporter per traduttori.

## v0.1 — Prototipo Duel
- Arena Duel 1v1, lobby con poligono di tiro, Hécate II con ottica.
- Classi con peso, HUD, match al primo a 3 round, server autoritativo.
