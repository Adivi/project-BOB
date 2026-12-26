# PROJECT BOB — prototipo Duel v0.9

Duel 1v1 sull'isola battle royale **Broken Isle** (~1400 stud,
costruita da codice: deserto, città in rovina con torre centrale,
prateria, campi, foresta, montagne, fiume con ponte di ferro rosso),
lobby con poligono di tiro e sistema classi completo:
nessun bonus innato, identità data solo dall'equipaggiamento. Ogni classe
ha arma primaria e secondaria, armatura con punti separati dalla salute,
medikit (salute), food (energia) e peso totale in kg che determina la
mobilità in modo continuo. Loadout personalizzabile entro 45 kg di
capacità; alla morte tutto l'equipaggiamento cade a terra e può essere
raccolto dagli altri giocatori (tasto E).

Repository ufficiale: https://github.com/Adivi/project-BOB
Versioning: ogni versione del prototipo viene committata qui
(vedi `CHANGELOG.md`). La key art binaria `assets/concept-key-art.webp`
non è ancora nel repository: verrà aggiunta con un normale push Git.

## Come provarlo in Roblox Studio

### Opzione A — Rojo (consigliata per sviluppare insieme)

1. Installa il plugin **Rojo** in Roblox Studio e Rojo sul computer
   (https://rojo.space).
2. In questa cartella esegui: `rojo serve`
3. In Roblox Studio apri il plugin Rojo e premi **Connect**.
4. Premi **Play**. Per il Duel: scheda **Test → Players: 2 → Start**.

### Opzione B — copia manuale (nessuna installazione)

In una place vuota crea questa struttura e incolla il contenuto dei file:

| File | Dove in Studio | Tipo |
| --- | --- | --- |
| `src/shared/Config.lua` | `ReplicatedStorage > BOBShared > Config` | ModuleScript |
| `src/shared/Strings.lua` | `ReplicatedStorage > BOBShared > Strings` | ModuleScript |
| `src/server/Main.server.lua` | `ServerScriptService > BOB > Main` | Script |
| `src/server/Arena.lua` | `ServerScriptService > BOB > Arena` | ModuleScript |
| `src/server/WeaponFactory.lua` | `ServerScriptService > BOB > WeaponFactory` | ModuleScript |
| `src/client/Main.client.lua` | `StarterPlayer > StarterPlayerScripts > BOBClient > Main` | LocalScript |

`BOBShared`, `BOB` e `BOBClient` sono semplici Folder.
Arena, lobby, bersagli, remote e HUD vengono creati dal codice:
non serve costruire nulla a mano nella place.

## Controlli

| Tasto | Azione |
| --- | --- |
| Click sinistro | Spara (automatico per fucili/SMG/LMG) |
| 1 / 2 | Arma primaria / secondaria |
| C | Editor loadout personalizzato |
| E (vicino a un drop) | Raccogli equipaggiamento |
| E tenuto (Squad Jam) | Rianima compagno a terra |
| Invio / SKIP (coda Squad Jam) | Salta l'attesa |
| Tasto destro (tenuto) | Mira con ottica |
| R | Ricarica |
| Movimento (WASD/stick) | Accelerazione automatica a inerzia, nessun tasto Sprint |
| Q | Schivata (consuma stamina, cooldown in base al peso) |
| H | Medikit |
| G | Cibo (ripristina stamina) |
| Pulsanti a sinistra | Cambia classe (non a round in corso) |

Ci sono anche pulsanti FUOCO / MIRA / SCHIVA / RICARICA per touch.

## Squad Jam (v0.11.0)

In lobby c'e l'ingresso **SQUAD JAM** (arco + pad arancione): toccando il
pad entri in coda e vieni assegnato alla prima squadra libera, sulla sua
postazione colorata (6 squadre x 4 slot). Timer di **30 secondi** con
pulsante **SKIP** (o Invio): se tutti i giocatori in coda premono skip, la
partita parte subito. Allo scadere le squadre incomplete vengono riempite
da **BOT** (sempre 6 squadre complete da 4). Ogni squadra spawna in un
punto casuale diverso dell'isola. La partita dura **10 minuti**; vince la
squadra con piu punti. **Fuoco amico attivo.**

| Azione | Punti squadra |
| --- | ---: |
| Colpire un avversario vivo | +10 |
| Kill normale (finire un a-terra / bleedout) | +50 |
| Kill One Shot (un colpo da salute piena, salta l'a-terra) | +100 |
| Rianimare un compagno (tieni E vicino, 3 s) | +30 |
| Uccidere un compagno | -30 |
| Respawn di un membro eliminato | -50, poi -100, -150... (50 x n) |

A salute zero vai **a terra** (bleedout 30 s): un compagno puo rianimarti
a 40 salute, oppure i nemici possono finirti. Il respawn costa punti alla
squadra e cresce a ogni respawn dello stesso membro; il punteggio non va
mai sotto zero e **se i punti non bastano non respawni** finche la squadra
non ne guadagna abbastanza. Tutti i numeri sono in `Config.SquadJam`.

### BOT (v0.11.0)

I BOT che riempiono le squadre decidono con **Utility AI + macchina a
stati** e hanno cinque capacita:

1. **Percezione limitata** — niente onniscienza: vedono fino a 220 stud
   dentro un cono di 120 gradi e solo con linea di vista libera; sentono
   gli spari e ricordano l'ultima posizione nota di un nemico, poi la
   memoria decade.
2. **Movimento** — stesse regole dei giocatori: peso dell'equipaggiamento
   e stamina determinano velocita e accelerazione; usano pathfinding,
   cercano coperture e fanno peek per affacciarsi.
3. **Combattimento** — tempo di reazione prima di sparare, raffiche
   controllate, munizioni finite con ricarica, distanza d'ingaggio adatta
   alla classe e ritirata quando lo scontro e sfavorevole.
4. **Sopravvivenza** — usano medikit e food e valutano il rischio prima
   di esporsi o attraversare zone scoperte.
5. **Cooperazione** — condividono l'intel in squadra (ping visibili anche
   nell'HUD dei giocatori), rianimano i compagni, condividono le risorse,
   concentrano il fuoco sullo stesso bersaglio (focus fire) e rispettano
   ruoli tattici.

Ogni BOT ha una **personalita** — Aggressive, Cautious, Defensive,
Opportunist, Cooperative, Explorer — che orienta le sue scelte, e una
**difficolta** che ne regola il tempo di reazione: Rookie 1.2 s, Soldier
0.8 s, Veteran 0.5 s, Elite 0.3 s. La difficolta cambia solo precisione,
reazione, qualita delle decisioni, uso delle coperture e coordinazione:
**mai salute, danni o velocita**.

I BOT sono **profili persistenti**: 24 callsign (es. **RAVEN-07**, Sniper
Cautious Veteran) con statistiche salvate in DataStore — con fallback in
memoria se il DataStore non e disponibile — cosi gli stessi BOT tornano
partita dopo partita. Nel pannello Squad Jam, sotto il nome di ogni BOT
compaiono classe, personalita, difficolta e statistiche.

> **REGOLA FONDAMENTALE**: i BOT hanno le stesse limitazioni dei
> giocatori umani — stessa percezione, stesso movimento, stesse armi,
> munizioni, salute e risorse. Sono avversari e compagni credibili, non
> cheat con statistiche gonfiate.

## Classi e bilanciamento (v0.3)

Tutti i numeri sono in `src/shared/Config.lua`. Senza equipaggiamento
tutti i personaggi sono identici (100 salute, 100 energia): niente bonus
di classe, la precisione dipende dall'arma e dalla situazione.

| Classe | Primaria | Secondaria | Armatura | Peso | Vel. max | Accelerazione |
| --- | --- | --- | --- | --- | --- | --- |
| PK | Assault Rifle | Pistol | Light (35) | 14.1 kg | 23 stud/s | 2.0 s |
| Tank | LMG | Pistol | Heavy (115) | 32.1 kg | 14 stud/s | 4.0 s |
| Sniper | Hécate II | Compact Pistol | Light (35) | 15.0 kg | 20 stud/s | 2.5 s |
| Scout | Compact SMG | Light Pistol | Ultralight (20) | 11.0 kg | 26 stud/s | 1.5 s |
| Support | Light Assault Rifle | Pistol | Medium (65) | 20.0 kg | 19 stud/s | 3.0 s |

Velocità massima e tempo di accelerazione (da 8 stud/s iniziali) dipendono
solo dal peso totale, interpolate in modo continuo tra le ancore dei preset:
cambiando equipaggiamento cambiano le prestazioni, mai per bonus di classe.

- **Peso in kg per oggetto** (armi, armatura, medikit 1 kg, food 0.5 kg,
  munizioni incluse): velocità massima, accelerazione, inerzia, schivata e
  salto variano in modo continuo col carico. Sparare e consumare oggetti
  alleggerisce davvero.
- **Movimento a inerzia, niente Sprint**: si parte a 8 stud/s e si accelera
  da soli. Correzioni leggere (W → W+A) conservano ~90% della velocità,
  curve a 90° ~75%, inversioni a 180° frenano fino a circa metà velocità
  prima di riaccelerare. Chi è pesante accelera piano ma conserva più
  inerzia e recupera più lentamente. Rilasciando il comando si decelera
  progressivamente. Mirando: tetto 10 stud/s, accelerazione ridotta,
  maggiore stabilità dell'arma (la dispersione cresce con la velocità).
- **Stamina dalla velocità effettiva**: fino a 12 stud/s nessun consumo,
  12–18 leggero, oltre 18 crescente (amplificato dal peso). A stamina
  esaurita non ci si ferma: il tetto torna alla camminata, 12 stud/s.
- **Armatura separata**: assorbe una quota del danno (50–75% secondo il
  tipo) e si deteriora; i medikit curano la salute ma non la riparano.
- **Tre risorse distinte**: medikit = salute, food = energia, armor =
  protezione.
- **Personalizzazione (tasto C)**: cambia primaria, secondaria (anche
  nessuna), armatura, medikit, food e munizioni di riserva entro 45 kg.
  Esempio: Sniper con armatura media, senza pistola e con 2 medikit =
  più resistente, meno mobile.
- **Drop alla morte**: armi con munizioni, armatura coi punti rimasti,
  medikit e cibo cadono a terra per 90 secondi; raccolta con E, con
  scambio automatico dell'oggetto sostituito.
- Esempio: un headshot Hécate II (130 danni) elimina uno Scout, ma un
  Tank perde solo ~32 salute e resta con ~18 punti armatura.

## Asset grafici

In `assets/icons/` ci sono le icone originali (PNG con fondo trasparente,
1024×512 le armi, 512×512 gli oggetti): le 8 armi con l'accento neon del
loro modello, medikit (valigetta bianca, croce verde), razione food e
armatura. Anteprima completa in `assets/icons/contact-sheet.png`.
Si rigenerano con `python3 tools/generate_icons.py`.

Per vederle nell'HUD vanno caricate in Roblox: in Studio apri
**Asset Manager → Images → Bulk Import** e seleziona i PNG, poi copia
l'ID di ciascuna immagine in `Config.Icons` (`src/shared/Config.lua`)
come `"rbxassetid://123456789"`. Finché l'ID è vuoto l'icona resta
nascosta e l'HUD mostra solo i testi.

La vecchia mappa cittadina **Ashfall District** (concept art + mappa tattica con
zone, spawn e rotte) è in `assets/maps/`; si rigenera la tattica con
`python3 tools/generate_map.py`.

In partita i drop a terra hanno già modelli 3D coerenti con le icone:
valigetta medikit con croce verde, pacco razione, piastra armatura e
sagoma dell'arma con il suo colore accento.

## File di progetto .rbxl

`PROJECT-BOB-v0.6.rbxl` (consegnato con la v0.6) si apre direttamente in
Roblox Studio: contiene gia script server/client e moduli condivisi nelle
posizioni giuste; la mappa Broken Isle viene costruita dagli script
all'avvio. Per rigenerarlo dai sorgenti con Rojo:

```bash
rojo build default.project.json -o PROJECT-BOB.rbxl
```

## Audio degli spari

Ogni arma ha suono posizionale proprio (`Config.Weapons.<arma>.Sound`:
ID, volume, pitch, distanza). Gli ID attuali sono pubblici provvisori;
i WAV originali in `assets/audio/` (rigenerabili con
`python3 tools/generate_sounds.py`) vanno caricati in Asset Manager e
i loro ID sostituiti in Config per suoni definitivi.

## Struttura del codice

- `src/shared/Config.lua` — classi, arma, oggetti, formule peso, lingua UI.
- `src/shared/Strings.lua` — **file di risorse testuali**: tutti i testi UI, inglese predefinito, italiano incluso.
- `src/server/Main.server.lua` — match Duel, danni, munizioni, energia,
  schivata, oggetti, drop/raccolta equipaggiamento, validazione loadout
  personalizzati, bersagli. Tutto autoritativo.
- `src/server/Arena.lua` — arena, lobby e poligono generati da codice.
- `src/server/WeaponFactory.lua` — modelli originali di tutte le armi con Parts (Hécate II dettagliata).
- `src/client/Main.client.lua` — HUD (con velocità attuale/massima), ottica,
  input, controller di movimento a inerzia, fuoco automatico, dispersione
  in funzione della velocità, editor loadout, traccianti, hitmarker.

## Limiti noti del prototipo

- Con più di 2 giocatori duellano i primi due; gli altri restano in lobby
  (coda/rotazione in arrivo con le modalità a squadre).
- Niente animazioni personalizzate, suoni o viewmodel in prima persona.
- La personalizzazione è già attiva (tasto C), ma mancano accessori per
  le armi e oggetti speciali (granate, visori): Fase 3 da completare.
- Da verificare in Studio: orientamento dell'arma in mano e sensibilità
  dell'ottica, poi si tarano i numeri in `Config.lua`.

## Prossimi passi proposti

1. Test in Studio (solo al poligono + Duel a 2) e taratura numeri.
2. Accessori armi e oggetti speciali (granate, visori).
3. Inventario a griglia / zaini con capacità diverse (Fase 3).
4. Squad Jam 2v2 (Fase 5) riusando il sistema di match.

## Lingua e file di risorse

La UI è in **inglese** e nessun testo visibile è scritto nel codice:
tutto passa da `src/shared/Strings.lua` con chiavi tipo `hud.health`,
`banner.victory`, `class.tank.description`. Anche i banner del server
viaggiano come chiavi, così ogni giocatore li vede nella propria lingua.

- Cambiare lingua: `Config.Language` in `src/shared/Config.lua`
  (`"en"` predefinita, `"it"`, oppure `"auto"` per seguire la lingua
  del giocatore Roblox, con fallback inglese).
- Aggiungere una lingua: copia la tabella `en` in `Strings.lua`,
  rinominala col codice lingua (`es`, `pt`, `de`...) e traduci i valori.
- Copia per traduttori: `localization/strings.csv`, rigenerabile con
  `python3 tools/export_localization_csv.py`. È anche la base per una
  futura LocalizationTable ufficiale di Roblox.
- Perché non un file esterno letto a runtime? Un gioco Roblox pubblicato
  non può leggere file dal computer del giocatore: le risorse devono
  stare dentro la place (ModuleScript, sincronizzato da Rojo) oppure
  essere scaricate da un URL con HttpService, sconsigliato per i testi UI.

## Identità grafica

Direzione approvata: **ciano / magenta** su fondo scuro, Tank pesante
contro Scout leggero (`assets/concept-key-art.webp`). Logo, thumbnail e
HUD seguono questa palette.
