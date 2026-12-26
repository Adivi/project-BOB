# Changelog — PROJECT BOB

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
