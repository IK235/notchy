# Koppla Notchy-appen med Lovable-webbsidan

Distribution **utan Apple Developer** — direktnedladdning via .dmg, med tydlig installationsguide på hemsidan.

## Översikt

```
┌─────────────────┐     fetch JSON      ┌──────────────────────┐
│  Lovable-sida   │ ──────────────────► │  releases/latest.json │
│  (notchy.app)   │                     │  (GitHub / CDN)       │
└────────┬────────┘                     └──────────┬───────────┘
         │                                           │
         │  "Ladda ner"-knapp                         │  pekar på
         ▼                                           ▼
┌─────────────────┐                     ┌──────────────────────┐
│  Installations- │                     │  Notchy.dmg          │
│  guide + FAQ    │                     │  (osignerad, gratis) │
└─────────────────┘                     └──────────────────────┘
```

**Princip:** Webbsidan äger design, copy och **installationsinstruktioner**. App-repot bygger DMG + JSON-manifest.

---

## Steg 1 — Bygg och publicera (ingen Apple Developer)

```bash
chmod +x Scripts/*.sh
./Scripts/release.sh          # bygger osignerad DMG + uppdaterar latest.json

git tag v0.3.0
git push origin v0.3.0          # GitHub Actions publicerar release
```

Efter release:
- `https://github.com/IK235/notchy/releases/latest/download/Notchy.dmg`
- `releases/latest.json`

---

## Steg 2 — Lovable: nedladdning + installationsguide

### Färdig komponent (kopiera in)

Filen `docs/lovable/InstallGuide.tsx` innehåller:
- **InstallGuide** — 5 steg med Gatekeeper-förklaring
- **InstallFAQ** — vanliga frågor (varför varning, App Store, krav, pris)

Lägg till på landningssidan i denna ordning:

```
Hero + DownloadButton
    ↓
InstallGuide          ← docs/lovable/InstallGuide.tsx
    ↓
Features (8 lägen)
    ↓
InstallFAQ
    ↓
Footer
```

### Prompt till Lovable

> Bygg landningssida för Notchy (macOS notch-app, direktnedladdning utan App Store).
>
> Hämta release från `https://raw.githubusercontent.com/IK235/notchy/main/releases/latest.json`.
>
> Design: mörk bakgrund, orange accent, glassmorphism.
>
> Sektioner:
> 1. Hero med dynamisk nedladdningsknapp (version från JSON)
> 2. **Installationsguide** — 5 steg: ladda ner → öppna DMG → tillåt i Systeminställningar (Gatekeeper) → dra till Applications → ge behörigheter. Inkludera gult tips-block om högerklicka → Öppna.
> 3. Features-grid: 8 lägen (musik, anteckningar, timer, urklipp, kalender, system, väder, notiser)
> 4. **FAQ** — varför "kan inte verifieras", behövs App Store, macOS-krav, pris, avinstallation
> 5. Footer
>
> Appen är **osignerad** — var tydlig och lugn kring macOS-varningen, inte teknisk.
>
> Använd komponenten i docs/lovable/InstallGuide.tsx som referens.

### Download-knapp (React)

```tsx
// hooks/useNotchyRelease.ts
const MANIFEST_URL =
  "https://raw.githubusercontent.com/IK235/notchy/main/releases/latest.json";

export type NotchyRelease = {
  version: string;
  min_macos: string;
  download_url: string;
  download_size_mb: number;
  signed: boolean;
  install_note: string;
};
```

```tsx
// Under nedladdningsknappen:
{release && !release.signed && (
  <p className="text-xs text-muted-foreground mt-2 max-w-sm mx-auto">
    {release.install_note}
  </p>
)}
```

---

## Vad användaren ser (osignerad app)

| Steg | Vad som händer |
|------|----------------|
| Ladda ner DMG | Fungerar direkt |
| Öppna DMG | Kan varna — normalt |
| Öppna Notchy.app | Gatekeeper: *"kan inte verifieras"* |
| **Lösning** | Systeminställningar → Integritet → **Öppna ändå** |
| **Alternativ** | Högerklicka Notchy.app → Öppna → Öppna |
| Efter det | Fungerar som vanligt — behövs bara en gång |

---

## Checklista vid varje release

- [ ] Bumpa version i `Notchy/Info.plist`
- [ ] `./Scripts/release.sh` (ingen `--sign`)
- [ ] `git tag vX.Y.Z && git push origin vX.Y.Z`
- [ ] Verifiera DMG-nedladdning från GitHub
- [ ] Verifiera att Lovable visar rätt version
- [ ] Testa installation på ren Mac (följ guiden)

---

## Framtida utökningar

| Funktion | Hur |
|----------|-----|
| **Apple Developer** | `./Scripts/release.sh --sign --notarize` — ta bort install-guide-varningen |
| **Auto-uppdatering** | Sparkle + `appcast.xml` |
| **Analytics** | Plausible på Lovable-sidan |
