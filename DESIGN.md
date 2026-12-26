# PROJECT BOB — Battle of Bullets

Tactical shooter / battle royale / PvP competitivo per Roblox, ispirato a
Gun Gale Online e alle Clan Battle. Identità originale: nomi, asset e
ambientazioni di BOB vanno sviluppati come proprietà del progetto, usando
l'ispirazione solo come riferimento di genere e atmosfera.

## Filosofia

Non vince necessariamente chi spara meglio, ma chi combina abilità
individuale, equipaggiamento, strategia, gestione delle risorse, mobilità e
collaborazione. **Ogni vantaggio comporta uno svantaggio.**

## Equipaggiamento

Quattro categorie: Weapon, Armor, Food, Medikit.

Il peso totale influisce su velocità massima, accelerazione, inerzia e
capacità di schivata:

| Peso | Protezione | Velocità |
| --- | --- | --- |
| Leggero | Bassa | Alta |
| Medio | Media | Media |
| Pesante | Alta | Bassa |

## Classi (configurazioni flessibili, non vincoli rigidi)

Nessuna abilità soprannaturale, nessun bonus innato: senza
equipaggiamento tutti i personaggi sono identici. L'identità deriva da
equipaggiamento iniziale, peso trasportato, tipologia di armi, quantità
di risorse e ruolo tattico. Le statistiche 1–10 descrivono l'efficacia
della configurazione iniziale, non bonus del personaggio (lo Sniper non
ha bonus di precisione: dipende da arma, accessori e abilità del giocatore).

| Classe | Ruolo | Primaria | Secondaria | Armatura | Medikit | Att | Dif | Mob | Pre | Sup |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| PK | Assalto/ravvicinato | Assault Rifle | Pistol | Light | 1 | 9 | 5 | 8 | 6 | 2 |
| Tank | Resistenza/controllo | LMG | Pistol | Heavy | 2 | 7 | 10 | 3 | 5 | 4 |
| Sniper | Lunga distanza | Hécate II | Compact Pistol | Light | 1 | 9 | 3 | 5 | 10 | 3 |
| Scout | Ricognizione/mobilità | Compact SMG | Light Pistol | Ultralight | 1 | 5 | 2 | 10 | 6 | 7 |
| Support | Assistenza squadra | Light Assault Rifle | Pistol | Medium | 3 | 5 | 6 | 5 | 5 | 10 |

Valore per modalità (ruolo previsto): PK ottimo ovunque; Tank buono in
Solo/Duel, ottimo in Squad/Clan; Sniper ottimo ovunque tranne Duel
situazionale; Scout ottimo ovunque, buono in Duel; Support situazionale
in Solo, limitato in Duel, essenziale in Squad/Clan. In Solo le risorse
extra del Support diventano vantaggio personale.

### Peso per oggetto e classi personalizzate

Ogni oggetto pesa (pistola 2 kg, SMG 3, fucile d'assalto 4, precisione 7,
mitragliatrice 9, armatura leggera 3 / media 7 / pesante 12, medikit 1,
razione 0.5, munizioni incluse). La mobilità cala in modo continuo col
carico: 0–10 kg massima, 10–20 elevata, 20–30 media, 30–40 ridotta,
oltre 40 molto ridotta. Capacità inventario 45 kg.

Il giocatore sceglie una classe preimpostata oppure personalizza
l'equipaggiamento (es. Sniper con armatura media, senza pistola, secondo
medikit, meno munizioni: più resistente, meno mobile). La classe è il
punto di partenza, non impone lo stile di gioco.

### Risorse e drop

- Salute e armatura separate: l'armatura assorbe parte dei danni e si
  deteriora; i medikit recuperano salute, non riparano l'armatura.
- Food = energia per velocità e movimenti impegnativi; medikit = salute;
  armor = protezione. Tre risorse, tre funzioni.
- Inventario limitato: più munizioni o medikit = più peso, meno mobilità.
- Alla morte, drop di tutto l'equipaggiamento, raccoglibile dagli altri.

## Movimento a inerzia (niente tasto Sprint)

Il personaggio parte camminando (8 stud/s) e accelera automaticamente
finché continua a muoversi, senza tasti aggiuntivi. Velocità massima e
tempo di accelerazione dipendono solo dal peso totale (valori dei preset:
Scout 26 stud/s in 1.5 s, PK 23 in 2 s, Sniper 20 in 2.5 s, Support 19 in
3 s, Tank 14 in 4 s; interpolati in modo continuo al variare del carico).
Accelerazione e velocità massima non sono proporzionali: il Tank accelera
piano ma conserva più inerzia.

- Cambio leggero di direzione (W → W+A): perdita minima (~10%).
- Curva stretta (90°): rallentamento moderato (~25%).
- Inversione (180°): forte decelerazione, fino a circa metà velocità,
  prima di riaccelerare in direzione opposta.
- Rilascio del comando: decelerazione progressiva, senza scivolata
  eccessiva; l'inerzia cresce col peso.
- Mira di precisione: velocità massima limitata (10 stud/s), accelerazione
  ridotta, stabilità dell'arma maggiore; la dispersione cresce con la
  velocità effettiva.
- Stamina legata alla velocità effettiva: 0–12 stud/s nessun consumo,
  12–18 consumo leggero, oltre 18 consumo progressivamente maggiore
  (amplificato dal peso). A stamina esaurita il personaggio non si ferma:
  continua alla normale velocità di camminata (12 stud/s).

## Mappa: Broken Isle (isola battle royale, sostituisce Ashfall District)

Concept art e mappa tattica in `assets/maps/`
(`ashfall-district-concept.webp`, `ashfall-district-tactical.png`,
generatore `tools/generate_map.py`). Distretto urbano notturno ciano/magenta,
240×180 stud, pensato per Duel e Squad Jam:

- **Crater Plaza** centrale con monumento spezzato: arena aperta, coperture
  basse, loot conteso.
- **Spawn A/B** simmetrici ovest/est; tre rotte: nord (Neon Market, bancarelle
  e vicoli per PK/Scout), centro (plaza), sud (Subway e Canal con due ponti,
  per aggiramenti e Support).
- **Elevated Rail** diagonale interrotta al centro: linea di tiro lunga per
  Sniper, esposta e senza coperture.
- **Sniper Tower** ovest e **Rooftop** est: postazioni elevate speculari.
- Zone secondarie: Ruined Towers, Hotel Ruins, Depot.

Costruita in codice (`src/server/Arena.lua`, v0.6) come arena Duel;
dimensioni e linee di tiro da tarare in playtest (velocità 14–26 stud/s).

## Modalità previste

1. **BOB Tournament** — torneo competitivo, un solo vincitore
2. **Duel Arena** — 1 contro 1 (prima modalità del prototipo)
3. **Squad Jam** — 6 squadre da 4 (umani + BOT), 10 minuti, punteggio squadra, fuoco amico (implementata v0.10.0, regole nel README)
4. **Clan Battle** — competizione tra clan
5. **Boss Raid** — cooperativa contro boss
6. **Sniper Challenge** — solo fucili di precisione
7. **Death Gun Event** — un giocatore con abilità speciali da individuare

## BOT (AI, v0.11.0 in Squad Jam)

I BOT riempiono le squadre in Squad Jam e sono progettati come giocatori
simulati, non come nemici scriptati: decidono con **Utility AI + macchina
a stati**, scegliendo di volta in volta l'azione più utile tra combattere,
muoversi, curarsi, rianimare, ritirarsi o esplorare.

> **REGOLA FONDAMENTALE**: i BOT hanno le stesse limitazioni dei
> giocatori umani — percezione limitata, stesso sistema di
> peso/stamina/mobilità, stesse armi con munizioni finite, stessa salute,
> armatura e risorse. La difficoltà non tocca mai salute, danni o
> velocità: un BOT migliore è un BOT che decide e mira meglio, non un
> BOT con statistiche gonfiate.

Ordine di sviluppo delle capacità:

1. **Percezione limitata** — vista 220 stud, cono 120°, linea di vista
   richiesta, rumori di sparo, memoria dell'ultima posizione nota; niente
   onniscienza.
2. **Movimento** — peso e stamina come i giocatori, pathfinding,
   coperture e peek.
3. **Combattimento** — tempo di reazione, raffiche, munizioni finite,
   ricarica, distanza d'ingaggio per classe, ritirata.
4. **Sopravvivenza** — medikit, food, valutazione del rischio.
5. **Cooperazione** — intel condivisa in squadra, ping nell'HUD, revive,
   condivisione risorse, focus fire, ruoli tattici.
6. **Personalità** — Aggressive, Cautious, Defensive, Opportunist,
   Cooperative, Explorer: pesi diversi nelle decisioni Utility AI.
7. **Difficoltà** — Rookie (reazione 1.2 s), Soldier (0.8 s), Veteran
   (0.5 s), Elite (0.3 s); agisce solo su precisione, reazione, qualità
   delle decisioni, uso delle coperture e coordinazione.
8. **Profili persistenti** — 24 callsign (es. RAVEN-07, Sniper Cautious
   Veteran) con statistiche in DataStore e fallback in memoria: gli
   stessi BOT tornano partita dopo partita e si riconoscono nell'HUD
   (classe · personalità · difficoltà + statistiche).

**Predisposizione al riuso**: il sistema BOT è separato dalle regole di
Squad Jam (percezione, movimento, combattimento, sopravvivenza e
cooperazione non dipendono da punti/respawn della modalità), così da
poterlo riusare in Duel (avversario singolo), BOB Tournament e Clan
Battle (riempimento squadre), Boss Raid e Sniper Challenge (compagni o
avversari con classe vincolata) cambiando solo obiettivi e parametri.

## Armi

Combattimento basato su precisione, posizionamento, gestione munizioni e
differenze tra categorie. Prima arma: **Hécate II**, modello originale
stilizzato ispirato al fucile reale.

## Piano di sviluppo

| Fase | Obiettivo | Stato |
| --- | --- | --- |
| 1 | Personaggio, movimento, telecamera | Prototipo v0.1 |
| 2 | Sistema armi e combattimento | Prototipo v0.1 |
| 3 | Inventario, armature e peso | Classi/peso/drop v0.3, accessori da fare |
| 4 | Arena PvP e modalità Duel | Prototipo v0.1 |
| 5 | Tornei, squadre, altre modalità | Da fare |

Prima versione giocabile: piccola arena, due giocatori, un'arma, salute e
danni, equipaggiamento con peso, vittoria e sconfitta.

## Identità visiva e lingua

- Palette approvata: ciano/magenta su fondo scuro; key art con Tank
  pesante contro Scout leggero (`assets/concept-key-art.webp`).
- UI in inglese, testi in file di risorse separato
  (`src/shared/Strings.lua`, italiano già incluso, altre lingue
  aggiungibili senza toccare il codice).

## Ancora da progettare

Mira e balistica avanzata, munizioni dettagliate, dimensioni mappe, numero
partecipanti ai tornei, economia e progressione, sistema clan, interfaccia grafica definitiva (palette e lingua decise), monetizzazione.
