# Zen Browser (ZenPad) for iPadOS

Un client browser nativo per **iPadOS 17+** scritto in **SwiftUI** e **WebKit**, ispirato all'interfaccia e al workflow di **Zen Browser**.

## Funzionalità principali

- **Interfaccia adattiva Touch ↔ Tastiera / Trackpad**
  - **Modalità Touch:** barra superiore a tutta larghezza (`◧ ← → ↻ ⌂`, barra URL/ricerca, controlli sito/estensioni, selettore schede aperte `[N]`, impostazioni `···`), con apertura della sidebar tramite `◧` o swipe dal bordo.
  - **Modalità Tastiera / Trackpad:** sidebar laterale classica con cornice continua, ridimensionabile dal bordo (`180–520 px`) e nascondibile con `⌘S` / `⌘B` (si riapre al passaggio del cursore come pannello flottante).
- **Zen Glance (`Sguardo`) & Split View**
  - **Touch:** pressione prolungata (`420 ms`) su qualsiasi link per aprire direttamente **Zen Glance** (con pulsanti circolari per chiudere, espandere in nuova scheda, aprire in Split View o condividere).
  - **Tastiera / Trackpad:** `Option + Click` (`⌥ + Click`) apre **Zen Glance**; `Cmd + Option + Click` (`⌘⌥ + Click`) apre il link affiancato in **Split View**; tasto destro apre il menu contestuale nativo iPadOS.
- **Gestione Spazi, Cartelle ed Essentials**
  - Griglia Essentials dinamica con favicon reali, estrazione del colore dominante dell'icona e persistenza automatica dello stato in `UserDefaults`.
  - Cartelle espandibili, schede fissate e menu contestuali completi nella sidebar (inclusa creazione rapida di cartelle).
- **AdBlock & Userscript (`.user.js`)**
  - Motore **uBlock** nativo basato su `WKContentRuleListStore` + filtri cosmetici CSS, YouTube Ad-Skipper e whitelist per singolo sito.
  - Gestore **Userscript (`.user.js`)** con importazione da File, installazione a 1 tap da **Greasy Fork** e script consigliati integrati.
- **Azioni Rapide sulla Home di iPadOS**
  - Tenendo premuto l'icona di **Zen Browser** nella schermata Home mostra `Nuova scheda`, `Mostra segnalibri` e le schede aperte recenti.

## Scorciatoie principali

| Scorciatoia | Azione |
| --- | --- |
| `⌘ T` / `⌘ W` | Nuova scheda / Chiudi scheda (o scarica scheda fissata) |
| `⇧ ⌘ T` | Riapri ultima scheda chiusa |
| `⌘ L` | Barra di ricerca flottante Zen |
| `⌘ S` / `⌘ B` | Mostra / Nascondi barra laterale |
| `⌥ + Click` | Apri link in **Zen Glance** (`Esc` per chiudere) |
| `⌘ ⌥ + Click` | Apri link in **Split View** |
| `⌘ ⇧ C` | Copia URL corrente |
| `⌘ F` | Trova nella pagina |
| `⌘ +` / `⌘ -` / `⌘ 0` | Zoom pagina |
| `⌘ ,` | Apri Impostazioni |

## Build da sorgente (con `xtool`)

```bash
xtool dev build --ipa
xtool install --usb xtool/ZenPad.ipa
```

Oppure scarica direttamente `ZenPad.ipa` dalla sezione [Releases](../../releases).
