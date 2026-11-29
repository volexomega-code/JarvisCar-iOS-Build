# J.A.R.V.I.S. — Automotive Intelligence System (Ford Fusion)

Native iOS 17+ (`Swift` / `SwiftUI`) automotive voice companion designed for Osama's Ford Fusion (SYNC 3 + Wireless CarPlay adapter), operating 100% offline with pre-recorded British-style voice assets.

## Repository Layout
- `tools/` — Non-destructive Python audio ingestion, `faster-whisper` transcription, fuzzy matching, and `-19 LUFS` AAC/M4A normalization.
- `generated/` — `manifest.json`, `inventory.csv`, `review.csv`, `missing_reference_lines.csv`, `asset_report.md`, and normalized `audio/*.m4a` (git-ignored).
- `ios/` — Native SwiftUI + AVFoundation + AppIntents + optional CarPlayAdapter source, `JarvisCarTests`, and `project.yml` (XcodeGen).
- `.github/workflows/ios-build.yml` — Automated `macos-14` XcodeGen build, unit test run, and `.ipa` export for Sideloadly.
- `docs/` — Shortcuts setup, macOS/Windows Sideloadly build guide, physical-device QA checklist, and honest implementation status.

## Quick Start (Asset Ingestion on Windows)
```powershell
.\.venv\Scripts\python.exe tools\ingest_assets.py --source "D:\Jarvis Car" --out "D:\JarvisCar-iOS\generated"
.\.venv\Scripts\pytest.exe tools\test_ingest.py -v
```
