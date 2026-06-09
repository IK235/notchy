# Kodsignering och notarisering

Notchy byggs som standard **ad-hoc-signerad** (`codesign -`). Det räcker för lokal utveckling men ger varning vid första öppning för andra användare.

## Snabb release (ad-hoc)

```bash
chmod +x Scripts/sign-release.sh
./Scripts/sign-release.sh
```

## Developer ID + notarisering

1. Skaffa **Developer ID Application**-certifikat i Apple Developer.
2. Bygg och signera:

```bash
export DEVELOPER_ID="Developer ID Application: Ditt Namn (TEAMID)"
./Scripts/sign-release.sh
```

3. Notarisera DMG:

```bash
export APPLE_ID="din@email.com"
export APPLE_APP_SPECIFIC_PASSWORD="xxxx-xxxx-xxxx-xxxx"
export TEAM_ID="XXXXXXXXXX"
./Scripts/notarize-dmg.sh dist/Notchy.dmg
```

4. Publicera release:

```bash
./Scripts/release.sh
git tag v0.5.0 && git push origin v0.5.0
```

## Behörigheter användare behöver godkänna

| Funktion | Behörighet |
|----------|------------|
| Spotify-styrning | Automation → Spotify |
| Globala kortkommandon | Integritet → Tillgänglighet |
| Väder | Plats |
| Kalender | Kalender |
| Notiser | Notifikationer |
