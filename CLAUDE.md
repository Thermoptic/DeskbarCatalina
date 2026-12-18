# DeskbarCatalina (WinDock)

Fork of rajeshgoli/deskbar, converted to build with Xcode 12.4 / Swift 5.3 on macOS 10.15 Catalina.

Rules for changes:
- All code must compile with **Swift 5.3** and run on **macOS 10.15**. No async/await, no `if let x {` shorthand,
  no implicit `self` after `guard let self`, no Double<->CGFloat implicit conversion, no `any` keyword.
- APIs newer than 10.15 only behind `if #available(macOS 11.0, *)` with a 10.15 fallback (see `Utilities/SymbolImage.swift`).
- Build: `bash scripts/build-catalina.sh && bash scripts/package.sh` (swiftc directly; SwiftPM fails with CLT only). See CATALINA.md.
- The Session Manager plugin is stubbed out (`Plugins/SMPlugin/SMPluginService.swift`); do not re-enable it.
