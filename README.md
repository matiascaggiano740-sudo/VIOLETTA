# VIOLETTA Android — Jetpack Compose prototype

Native Android source based on the complete Kotlin code provided in chat. Includes home navigation, sample products, product entry, payment-method configuration, cash-change calculation, sales, cash opening and method-level expected totals. Fiscal issuance is not implemented.

## Build

Run `./gradlew assembleDebug` on a machine with JDK 17 and Android SDK platform 35/build tools 35.0.0 installed. The GitHub Actions workflow `.github/workflows/android-apk.yml` builds a debug APK on push to main/master or manually via `workflow_dispatch`, then uploads it as a 14-day workflow artifact.

## Current limits

- The provided implementation uses in-memory Compose state. Products, sales, payment methods and shift state are lost when the app process is closed.
- The cash close screen shows expected method totals but has no manual reconciliation, denomination-based cash count or audit history.
- No barcode camera scanning, online catalog, offline sync, support backend, ARCA fiscal integration, signed release, Play publication, or device QA.
- Treat as a prototype only. Do not use it for commercial/tax operations until implemented and validated.
