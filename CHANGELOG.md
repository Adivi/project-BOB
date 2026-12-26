# Changelog — PROJECT BOB

## v0.11.0 — AI BOT Squad Jam potenziata
- Percezione limitata, niente onniscienza: vista 220 stud, cono 120 gradi,
  linea di vista richiesta, rumori di sparo udibili, memoria dell'ultima
  posizione nota del nemico.
- Movimento con le stesse regole dei giocatori: peso, stamina,
  pathfinding, coperture con peek. Combattimento: tempo di reazione,
  raffiche, munizioni finite, ricarica, distanza d'ingaggio per classe,
  ritirata quando serve. Sopravvivenza: medikit, food, valutazione del
  rischio prima di esporsi.
- Cooperazione: intel condivisa in squadra, ping visibili nell'HUD,
  revive dei compagni, condivisione risorse, focus fire, ruoli tattici.
  Decisioni con Utility AI + macchina a stati.
- Personalita: Aggressive, Cautious, Defensive, Opportunist, Cooperative,
  Explorer. Difficolta Rookie (reazione 1.2 s), Soldier (0.8 s), Veteran
  (0.5 s), Elite (0.3 s): cambiano solo precisione, reazione, qualita
  delle decisioni, uso delle coperture e coordinazione, MAI salute, danni
  o velocita.
- Profili persistenti: 24 callsign (es. RAVEN-07, Sniper Cautious Veteran)
  con statistiche salvate in DataStore e fallback in memoria se il
  DataStore non e disponibile. Nel pannello Squad Jam ogni BOT mostra
  classe/personalita/difficolta e statistiche sotto il nome.

## v0.10.0 — Modalita SQUAD JAM
- Ingresso in lobby (arco + pad arancione), 6 postazioni squadra da 4,
  coda 30 s con SKIP (tutti devono premerlo), BOT a riempire le squadre,
  spawn casuale per squadra su Broken Isle, partita 10 minuti.
- Punteggio squadra mai negativo: colpito +10, kill +50, one shot +100
  (salta l'a-terra), rianimazione +30 (E tenuto 3 s), team kill -30,
  respawn a pagamento crescente 50/100/150...; senza punti niente respawn.
- Stato a terra con bleedout 30 s, fuoco amico pieno, AI BOT (seguono,
  ingaggiano, rianimano), HUD classifica/membri/toast punti.
- Numeri tarabili in Config.SquadJam; testi EN/IT in Strings.lua.

## v0.9.3 — Tetti a capanna e niente alberi nelle case
- Falde tetto invertite (profilo a M): ora colmo centrale con trave.
- Registro posizioni case: alberi non nascono entro 34 stud.

## v0.9.2 — Fix flicker ai confini tra zone
- I suoli di zona erano complanari (stessa quota) e ai confini
  flickeravano (z-fighting). Quote sfalsate di 0.18 stud per zona,
  citta/strade/piazza sopra a cascata.

## v0.9.1 — Fix orientamento cilindri mappa (alberi/torre/cactus)
- In Roblox l'asse dei cilindri e X: tronchi, cactus e torre erano
  sdraiati e le chiome galleggiavano. Helper vcyl verticale, pini con
  tronco visibile e chioma a piani, alberi con rami, colture basse.

## v0.9.0 — Nuova mappa isola Broken Isle (niente neon)
- Ashfall District sostituita da un'isola battle royale ~1400 stud con
  ambienti enormi: deserto nord (dune, cactus, grotte), citta in rovina
  centrale con torre ~245 stud, prateria ovest, campi est, foresta
  sud-est (120 pini), montagne innevate sud, fiume con ponte di ferro
  rosso. Colori naturali, luce diurna/crepuscolo, oceano intorno.
- Spawn Duel ai margini opposti della citta (-240/+240).

## v0.8.0 — Primo sparo senza ritardo audio
- Cache di istanze Sound per arma create all'avvio, precaricate e
  riscaldate con riproduzione muta: il primo utilizzo dell'arma di
  default non aspetta piu il download dell'asset (~1 s di ritardo).

## v0.7.9 — Caselle inventario: attiva rossa, altre bianche
- Rimossa outline ciano dalle caselle [1]/[2]: arma attiva con testo
  rosso, le altre in bianco.

## v0.7.8 — Niente suono a caricatore vuoto
- Con caricatore vuoto o ricarica in corso il click non produce sparo
  ne suono; il suono locale rispetta anche la cadenza dell'arma.

## v0.7.7 — Suoni da armi da fuoco reali
- Sostituito il campione sintetico "laser" con registrazioni da fuoco
  reali (tipo Audio verificato via API Roblox): sniper dedicato per
  l'Hecate II, fucile/pistola realistico per assalto e pistola, sparo
  secco per SMG e pistole compatte. LMG invariata (piaceva gia).

## v0.7.6 — ID audio sparo verificato
- Gli ID precedenti non erano asset audio ("Asset type does not match
  requested type"). Sostituiti con un campione sparo CC0 verificato
  (rbxassetid://104958241297006); carattere per arma via pitch/volume:
  Hecate II grave e forte, SMG acuta e discreta, pistole secche.

## v0.7.5 — Fix errore FindFirstChild su stringa (suoni/cambio arma)
- equippedWeapon() restituisce (weaponId, weapon): il codice suono e
  l'evidenziazione caselle lo trattavano come Tool, generando
  "attempt to call missing method FindFirstChild of string" e
  bloccando il suono di sparo. Corretti entrambi gli usi.

## v0.7.4 — Caselle inventario BOB e suono shooter garantito
- Hotbar Roblox disattivata (ordine caselle non controllabile: la
  primaria finiva nella casella 2). Caselle BOB in basso: [1] arma
  primaria sempre, [2] secondaria sempre, evidenziata quella in mano.
- Suono di chi spara riprodotto in SoundService: sempre udibile e
  immediato. Gli altri giocatori lo sentono posizionale dal tracer.

## v0.7.3 — Fix suoni sparo spariti
- La dichiarazione di playShotSound era dopo shoot(): in Lua la
  funzione vedeva una globale vuota e il suono locale non partiva.
  Dichiarazione spostata prima di shoot().

## v0.7.2 — Fix arma invisibile dopo Scope, suoni immediati
- Uscendo dal cannocchiale l'arma ricompare: il ripristino visibilita
  ora tocca anche le parti del Tool (prima restavano trasparenti).
- Suono di sparo immediato per chi spara (locale, senza attesa del
  server), precaricamento degli audio all'avvio, rimossa la variazione
  casuale di pitch che rendeva i suoni robotici.

## v0.7.1 — Fix arma primaria non visibile di default
- La primaria (es. Hecate II dello Sniper) viene equipaggiata subito
  lato server a spawn/cambio classe/round: il modello compare in mano
  senza dover cambiare arma. Fallback client: arma nuova nello zaino
  con mani vuote -> equipaggio automatico della primaria.

## v0.7.0 — Effetti audio degli spari per tipo di arma
- Ogni arma ha il suo suono di sparo posizionale (volume, pitch e
  distanza di udibilita in Config.Weapons.<arma>.Sound): Hecate II
  profonda e lontana, LMG pesante, SMG silenziata e corta, pistole
  secche e acute, fucili d'assalto nel mezzo. Piccola variazione
  casuale di pitch per raffiche meno monotone.
- ID pubblici provvisori; WAV originali generati da
  tools/generate_sounds.py in assets/audio/ da caricare in Asset
  Manager per sostituire gli ID con suoni definitivi propri.

## v0.6.7 — Mira tasto destro solo per il fucile da cecchino
- Il tasto destro attiva la modalita mirino solo con l'Hecate II
  (ottica Scope); per tutte le altre armi non ha alcun effetto
  (niente zoom, niente avatar nascosto, niente rallentamento).

## v0.6.6 — Mirino custom subito per ogni arma
- Fix: premendo il tasto destro appena cambiata classe/spawn, il mirino
  custom (ottica Scope per l'Hecate II, mirino mouse per le altre armi)
  appare subito anche se il Tool non e ancora in mano: la mira legge
  l'arma dall'attributo server, riequipaggia la primaria e si rinfresca
  quando il Tool arriva nel personaggio.

## v0.6.5 — Zoom salvato/ripristinato e cursore fuori finestra
- Entrando in mira si salvano distanza di zoom e FOV; uscendo vengono
  ripristinati esattamente com'erano.
- Se il cursore esce dalla finestra di gioco il mirino si nasconde; se
  la finestra perde il focus, fuoco e mira si chiudono da soli (con
  ripristino zoom) invece di restare bloccati.

## v0.6.4 — Mirino collegato al mouse
- Il mirino segue il puntatore del mouse e gli spari vanno dove punta
  il mouse (con ottica Scope resta al centro, prima persona).
- Niente spari all'indietro: la direzione di tiro e limitata a 80 gradi
  rispetto a dove guarda il personaggio; oltre il limite il mirino
  diventa rosso e il colpo viene deviato al limite.

## v0.6.3 — Mira in prima persona, avatar nascosto
- Mirando (tasto destro) si passa in prima persona e l'avatar scompare
  per chi gioca; con l'ottica Scope scompare anche l'arma, resta solo il
  reticolo. Fuori mira, telecamera sulla spalla destra: il personaggio
  non sta piu sotto il mirino centrale.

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
