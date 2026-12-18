# DeskbarCatalina / WinDock: bygga på macOS 10.15 Catalina

Det här är en fork av [rajeshgoli/deskbar](https://github.com/rajeshgoli/deskbar) (MIT) som har gjorts om så att den byggs med **Xcode 12.4 / Swift 5.3** och körs på **macOS 10.15 Catalina**.

## Krav

- macOS **10.15.4 eller senare** (det kräver Xcode 12.4)
- **Command Line Tools** (räcker, hela Xcode behövs inte): kör `xcode-select --install` i Terminal.
- Kontrollera: `swift --version` ska visa Swift version 5.3.x.

## Bygga och köra

```bash
git clone -b catalina https://github.com/Thermoptic/DeskbarCatalina.git
cd DeskbarCatalina
bash scripts/build-catalina.sh
bash scripts/package.sh
ditto .build/release/DeskBar.app /Applications/DeskBar.app
open /Applications/DeskBar.app
```

`package.sh` varnar om att appen är ad-hoc-signerad. Det är väntat: se "Signering" nedan.

**Om bygget misslyckas:** kopiera de rader som innehåller `error:` och skicka dem till Claude. Omvandlingen gjordes utan tillgång till en Swift 5.3-kompilator, så några rättningsvändor är troliga.

`build-catalina.sh` anropar `swiftc` direkt. `swift build` (SwiftPM) fungerar inte med bara Command Line Tools på Catalina: det avbryter med `unable to find utility "xctest"`. Har du hela Xcode 12.4 installerat fungerar även `swift build -c release`.

## Behörigheter vid första start

1. **Hjälpmedel (Accessibility):** Systeminställningar → Säkerhet och integritet → Integritet → Hjälpmedel → lägg till DeskBar. Krävs för fönsterlistan.
2. **Skärminspelning (valfritt):** samma ställe → Skärminspelning. Krävs för förhandsbilder och för fönstertitlar på Catalina.

## Signering

Kör en gång, efter första lyckade bygget:

```bash
bash scripts/setup-signing.sh
```

Skriptet skapar certifikatet "WinDock Local Signing" i din nyckelring och fyller i `config/signing.env`. Ge sedan DeskBar Hjälpmedel-behörighet en sista gång. Därefter behåller macOS behörigheten när du bygger om. Frågar macOS om codesign får använda nyckeln, klicka **Tillåt alltid**.

## Vad som ändrats jämfört med deskbar

| Ändring | Varför |
|---|---|
| `Package.swift`: swift-tools 5.3, `.macOS(.v10_15)`, `.target` istället för `.executableTarget` | Xcode 12.4 / SwiftPM 5.3 |
| Testerna (swift-testing) borttagna | swift-testing kräver Swift 6 |
| Session Manager-pluginet ersatt med en tom stub, borttaget ur inställningarna | Originalförfattarens privata AI-agentverktyg, inte en del av WinDock |
| `ThumbnailService`: ScreenCaptureKit → `CGWindowListCreateImage`, async → completion handlers | ScreenCaptureKit kräver macOS 12.3 |
| SF Symbols via `SymbolImage` (riktiga symboler på 11+, inbyggda/ritade ikoner på 10.15) | SF Symbols kräver macOS 11 |
| `Task { @MainActor … }` → `DispatchQueue.main.async`, `@MainActor`/`nonisolated` borttagna | Swift Concurrency finns inte i Swift 5.3 |
| `if let x {` → `if let x = x {` (203 ställen) | Förkortningen kom i Swift 5.7 |
| Explicit `self.` i `[weak self]`-closures, explicita CGFloat/Double-konverteringar, `any` borttaget | Swift 5.8 / 5.5 / 5.6-funktioner |
| `Info.plist`: `LSMinimumSystemVersion` 10.15 | |
| `config/signing.env`: originalförfattarens certifikat borttaget | Finns bara på hans dator |

## Felsökning

Starta med loggning (kräver att Terminal har Hjälpmedel-behörighet):

```bash
WINDOCK_DEBUG=1 ./.build/release/DeskBar.app/Contents/MacOS/DeskBar 2>&1 | tee windock.log
```

Kraschrapporter finns i `~/Library/Logs/DiagnosticReports/DeskBar*`.

## Att testa extra noga på Catalina

- Fönsterknappar: klicka för att aktivera, minimera och återställa
- Alt+Tab-växlaren (Option+Tab)
- Förhandsbilder vid hovring (kräver Skärminspelning)
- Dock-lägena (auto-hide / dold) under Inställningar → General
- Flera skärmar
