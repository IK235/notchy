# Notchy

En komplett Dynamic Island för Mac — notchen förvandlas till olika verktyg med ett knapptryck.

Notchy är en menyradsapp som utnyttjar MacBook-notchen till musik, anteckningar, timer, urklipp, kalender och systeminfo. Hovra för att expandera, tryck på ikonerna längst ner för att byta läge.

![Notchy koncept](assets/notchy-concept.png)

## Lägen

| Läge | Ikon | Kortkommando (standard) | Vad det gör |
|------|------|-------------------------|-------------|
| **Musik** | 🎵 | ⌘1 | Now Playing, albumomslag, progress, play/pause |
| **Anteckningar** | 📝 | ⌘2 | Snabb scratchpad som sparas automatiskt |
| **Timer** | ⏱ | ⌘3 | Nedräkning med förval (5–30 min) |
| **Urklipp** | 📋 | ⌘4 | Historik över senaste kopierade text |
| **Kalender** | 📅 | ⌘5 | Kommande händelser idag/imorgon |
| **System** | 🔋 | ⌘6 | Batteri, minnesanvändning |
| **Väder** | 🌤 | ⌘7 | Lokalt väder via Open-Meteo |
| **Notiser** | 🔔 | ⌘8 | Notiser från Notification Center |

Alla kortkommandon går att **ändra** under Inställningar → Kortkommandon.

### Flytande glas-widget

- **⌘W** eller menyraden → "Visa flytande widget"
- Stor glaspanel med blur-effekt — som i mockupen
- Dra den var som helst på skrivbordet
- Visar samma lägen som notchen (stort albumomslag i musikläge)

### Så byter du läge

1. **Hovra** över notchen → expandera
2. **Tryck på ikonerna** längst ner i den expanderade vyn
3. Eller via **menyraden** → Byt läge

I ihopfällt läge visar notchen en kompakt preview av aktivt läge (låtnamn, timer, batteri%, etc.).

## Funktioner (v0.5)

- **Lazy loading** — väder, kalender, notiser m.m. hämtas bara i aktivt läge
- **Anpassning** — slå av/på lägen, accentfärg, ihopfällt musikvisning
- **Globala kortkommandon** — ⌘1–⌘8 i hela macOS (Tillgänglighet krävs)
- **Volymkontroll** — systemvolym i musikläget
- **MediaRemote** — stöd för fler musikappar än Spotify/Music
- **Uppdateringscheck** — vid start + manuellt från menyn
- **Live island** — kompakt preview i alla lägen
- **Multi-mode notch** — 8 lägen i samma pill
- **Onboarding + starta vid inloggning**
- **Kodsignering** — se [docs/SIGNING.md](docs/SIGNING.md)

## Krav

- macOS 14.0+
- MacBook med notch (fungerar utan — kompakt pill högst upp)
- Xcode 16+ (för att bygga)

## Bygga lokalt

```bash
chmod +x Scripts/*.sh
./Scripts/build-app.sh      # → dist/Notchy.app
./Scripts/create-dmg.sh     # → dist/Notchy.dmg
```

```bash
open dist/Notchy.app
```

## Distribution + Lovable-webbsida

Appen och marknadsföringssidan kopplas via en JSON-fil — webben läser version/nedladdningslänk, app-repot bygger DMG:n.

```bash
./Scripts/release.sh                          # bygg + uppdatera releases/latest.json
git tag v0.5.0 && git push origin v0.5.0        # GitHub Actions publicerar release
```

Full guide: [docs/website-integration.md](docs/website-integration.md)

Lovable-komponent för installation (osignerad app): [docs/lovable/InstallGuide.tsx](docs/lovable/InstallGuide.tsx)

## Arkitektur

```
Notchy/
├── App/              AppDelegate, AppState (lägeshantering)
├── Notch/            NSPanel, geometri, hover, ModeSwitcher
│   └── Views/Modes/  En vy per läge
├── Services/         Notes, Timer, Clipboard, Calendar, System
├── Media/            Apple Music & Spotify
├── MenuBar/          NSStatusItem
└── Settings/         Lägeöversikt + inställningar
```

## Framtida lägen (idéer)

- **Väder** — temperatur + ikon
- **AirDrop / fil-drop** — släpp filer i notchen
- **Pomodoro** — arbets-/pauscykler med statistik
- **Notifikationer** — inkommande meddelanden
- **Flytande widget** — stor glaspanel (som i mockupen)
- **Kortkommandon** — ⌘1–6 byter läge

## Roadmap

- [ ] Flytande widget med glassmorphism
- [ ] Volymkontroll i musikläge
- [ ] MediaRemote (alla musikappar)
- [ ] Kodsignering + notarisering
- [ ] Hemsida med nedladdning

## Licens

MIT
