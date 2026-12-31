# VIOLETTA Android APK

Android demo packaging the VIOLETTA interface in a local WebView with a modern asset origin. The HTML/CSS/JavaScript live in `app/src/main/assets/index.html`; no network permission or remote page is required. It retains the existing dashboard, sale flow, inventory, cash close and quick-guide/support screens, with fixed safe-area-aware navigation and the six-section Settings page.

## Settings included

- Store name, CUIT, address and logo (on-device WebView localStorage).
- Enable/disable, rename, add and configure percentage discounts for payment methods.
- Per-method calculated/manual cash reconciliation and configurable cash-count denominations.
- Low-stock threshold and alert toggle.
- Clear unavailable ARCA status; no fiscal authorization is simulated.
- VIOLETTA and sober themes.

## Build

`./gradlew assembleDebug` on JDK 17 with Android SDK platform 35/build tools 35.0.0. GitHub Actions produces a debug APK.

## Limits

Settings persist in local storage on this device. Sample products, sale records, shift state and cash-count values remain in memory and reset when the app process restarts. There is no ARCA, barcode-camera integration, catalog sync, support backend, signed release, Play publication or physical-device QA. This is not production accounting or tax software.
