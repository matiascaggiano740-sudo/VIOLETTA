# VIOLETTA Android APK

Instalable Android prototype that embeds the recovered VIOLETTA web interface in a local WebView. The HTML, CSS and JavaScript are bundled at `app/src/main/assets/index.html`; no network permission or remote content is needed to render the UI. The app keeps the original plum/gold palette, dashboard, sale flow, inventory, cash close with denomination count, quick guides and help screens.

## Build

Run `./gradlew assembleDebug` on JDK 17 with Android SDK platform 35/build tools 35.0.0. GitHub Actions builds a debug APK on changes to the app and uploads the artifact.

## Limits

This remains a demonstration prototype: products, sales, cash counts and shift data are in memory and are lost when the app is restarted. No ARCA issuance, camera/barcode scanner, external catalog, cloud sync, support channel, signed release, Play publication or physical-device QA is included. The fiscal option only marks a request as pending and does not issue or authorize an invoice. Do not use as production accounting/tax software.
