# Moffo: contesto per riprendere il lavoro

Aggiornato al 9/12/2026. Fonti: git log, `README.md`.

## Cos'è
Tamagotchi gelatinoso nella barra dei menu di macOS. App SwiftUI senza dipendenze, in italiano e inglese. Istruzioni complete nel `README.md`.

## Stato
- Branch: `main`.
- Ultimi lavori (2-3/12): notifiche che insistono e avvisano prima della malattia, sonno che protegge Moffo di notte (bisogni più lenti, niente sveglia alle 3, avvisi silenziosi).

## Come funziona la distribuzione
- Ogni push su `main` pubblica una release su GitHub (vedi `.github/`).
- L'app è firmata ad hoc, non notarizzata: al primo avvio macOS va autorizzata da Impostazioni → Privacy e sicurezza.
- Solo Apple Silicon per ora.

## Come costruirla
```bash
./scripts/build-app.sh
```
Richiede Xcode o gli strumenti da riga di comando (Swift 5.9+).
