<div align="center">

# DDCControl

**Controlla luminosità, contrasto e altro dei tuoi monitor esterni dalla barra dei menu di macOS.**

[![Platform](https://img.shields.io/badge/platform-macOS-blue.svg)](https://www.apple.com/macos/)
[![Swift](https://img.shields.io/badge/Swift-5.9-orange.svg)](https://swift.org)
[![License](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)
[![Release](https://img.shields.io/github/v/release/ftdjsxo/DDCControl?include_prereleases)](https://github.com/ftdjsxo/DDCControl/releases)

</div>

---

DDCControl è una piccola app per la barra dei menu che usa il protocollo **DDC/CI** (tramite
[`m1ddc`](https://github.com/waydabber/m1ddc)) per regolare i monitor esterni come se fossero il
display integrato di un Mac: luminosità, contrasto, input, volume, mute e PBP — il tutto con uno
slider e qualche scorciatoia da tastiera.

## ✨ Caratteristiche

- 🎚️ **Slider unico 0–100** che mappa luminanza e contrasto su intervalli personalizzabili.
- ⚙️ **Pannello impostazioni** con limiti min/max separati per luminosità e contrasto.
- 🧰 **Controlli avanzati**: `set` / `get` / `max` / `chg`, selezione input (anche `input-alt`),
  mute, PBP e PBP-input.
- 🖥️ **Multi-monitor**: rilevamento automatico dei display e selezione rapida.
- ⌨️ **Scorciatoie globali**: `⌥ F10` per abbassare e `⌥ F11` per alzare la luminosità.
- 📋 **Log integrato** con comando, stdout, stderr ed exit code per ogni operazione.
- 📦 **Installazione automatica delle dipendenze**: se `m1ddc` non è presente, l'app lo installa
  da sola (vedi sotto).

## 📥 Installazione

### Dal release

1. Scarica `DDCControl-x.x.x-macOS.zip` dalla pagina [Releases](https://github.com/ftdjsxo/DDCControl/releases) ed estrailo.
2. Apri un terminale nella cartella estratta ed esegui:
   ```bash
   bash install.sh
   ```
   Lo script copia l'app in `/Applications` e rimuove l'attributo di quarantena che causa il messaggio **"danneggiato"** di macOS sulle app non notarizzate.

**Metodo manuale alternativo:**
```bash
cp -R DDCControl.app /Applications/
xattr -cr /Applications/DDCControl.app
```

### Dai sorgenti

```bash
git clone https://github.com/ftdjsxo/DDCControl.git
cd DDCControl
xcodebuild -project DDCControl.xcodeproj -scheme DDCControl -configuration Release build
```

## 🔧 Dipendenze e installazione automatica

DDCControl si appoggia a [`m1ddc`](https://github.com/waydabber/m1ddc) per dialogare con i monitor.
Al primo avvio, se il binario non viene trovato, l'app esegue un **flusso di setup completo** che
chiede solo i permessi strettamente necessari:

1. **Command Line Tools** — se mancano, viene avviato l'installer di sistema (`xcode-select --install`)
   e l'app attende il completamento.
2. **Homebrew** — se già presente, viene usato per installare `m1ddc` (`brew install m1ddc`).
3. **Compilazione dai sorgenti** — fallback autosufficiente: scarica e compila `m1ddc` con `make`,
   installandolo in `~/Library/Application Support/DDCControl/` **senza password di amministratore**.
4. **Installazione di Homebrew** — ultima risorsa, con richiesta della password admin.

Il binario viene cercato in `/opt/homebrew/bin`, `/usr/local/bin` e nella cartella di supporto
dell'app, quindi funziona sia su Apple Silicon che su Intel.

## ⌨️ Scorciatoie

| Azione                  | Tasti       |
| ----------------------- | ----------- |
| Diminuisci luminosità   | `⌥ F10`     |
| Aumenta luminosità      | `⌥ F11`     |

> Le scorciatoie globali richiedono il permesso di **Accessibilità**
> (Impostazioni di Sistema → Privacy e sicurezza → Accessibilità).

## 🖥️ Requisiti

- macOS 15.6 o successivo
- Un monitor esterno compatibile con DDC/CI
- Xcode 16+ per compilare dai sorgenti

## 🏗️ Architettura

| File                   | Ruolo                                                            |
| ---------------------- | --------------------------------------------------------------- |
| `DDCControlApp.swift`  | Entry point, scene `MenuBarExtra` e finestra impostazioni.      |
| `ContentView.swift`    | UI principale della barra dei menu e schermata di setup.        |
| `SettingsView.swift`   | Tab Generali / Avanzate / Log.                                  |
| `AppState.swift`       | Stato osservabile, mapping, comandi `m1ddc` e setup dipendenze. |
| `HotKeyManager.swift`  | Registrazione delle scorciatoie globali (Carbon + event tap).   |

## 🤝 Contribuire

Pull request e issue sono benvenute. Per modifiche importanti, apri prima una issue per discutere
cosa vorresti cambiare.

## 📄 Licenza

Distribuito con licenza MIT. Vedi [`LICENSE`](LICENSE) per i dettagli.

## 🙏 Crediti

- [`m1ddc`](https://github.com/waydabber/m1ddc) di [@waydabber](https://github.com/waydabber) —
  lo strumento che rende possibile il controllo DDC su Apple Silicon.
