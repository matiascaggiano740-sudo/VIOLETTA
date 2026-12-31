# VIOLETTA Android

Aplicación Android de demostración: conserva flujos existentes de venta, productos, caja y ajustes; los cambios de interfaz se aplican sobre ellos, no son una maqueta separada. UI local integrada en `app/src/main/assets/index.html` y cargada por `WebViewAssetLoader` en el origen seguro `appassets.androidplatform.net` (sin INTERNET ni página remota).

## Incluido en la versión 0.15.0 (versionCode 15)

- Identidad visual propia VIOLETTA, marca del encabezado, vector drawable de launcher y ventana de inicio.
- Barra fija SVG con Inicio, Vender, Productos y Caja; el área segura se incorpora al padding inferior.
- Inicio compacto, estado de caja y acceso directo a las tres tareas.
- Tutorial desplegable encima de la pantalla actual: seis guías paso a paso e ilustraciones vectoriales propias.
- Acceso Soporte a vista tipo chat. Solo crea borradores locales marcados “no enviado”; NO es un servicio en vivo.
- Crear productos con validación de nombre/precio/stock/código; actualiza inventario local de sesión.
- Configuración conservada: comercio, logo, métodos/descuentos, arqueo, stock, tema y aviso de ARCA.
- Modo tutorial y diálogo participan en el botón Atrás de Android.
- `androidTest` de navegación/flujo en `app/src/androidTest/java/com/example/violetta/ViolettaNavigationTest.kt`.

## Identidad, actualizaciones y firma

- Package/applicationId conservado: `com.example.violetta`.
- El APK debug anterior se firmó con un certificado Android Debug de SHA-256 `C6:DD:4F:24:3A:AA:2F:44:B5:CC:2A:C2:09:4F:F2:81:13:94:AD:85:2F:AD:27:CB:4A:4F:50:C4:B9:39:55:DC`. El nuevo APK debug solo actualiza una instalación previa si el certificado coincide; verificá el APK final. Para distribución directa estable hace falta un keystore release duradero y guardarlo en GitHub Secrets, nunca subirlo al repo. El workflow genera un AAB release de preview firmado con clave debug cuando no hay secretos: sirve para verificar la estructura, NO para subir a Google Play como release de producción. Para Play, configurá `VIOLETTA_RELEASE_STORE`, `VIOLETTA_RELEASE_STORE_PASSWORD`, `VIOLETTA_RELEASE_KEY_ALIAS` y `VIOLETTA_RELEASE_KEY_PASSWORD` con una clave apropiada, o activa Play App Signing y subí un AAB firmado con la upload key correspondiente. Nunca publicar desde esta build preview.
- VersionCode se aumentó a 15. Para releases posteriores, incrementarlo en cada entrega. Android solo actualiza sobre una instalación si coinciden package y certificado compatible.
- Google Play: compilar un AAB firmado con el keystore de Play/App Signing en una ficha de Play; este workflow genera APK debug para prueba, no publica en Play.
- No descarga ni instala actualizaciones dentro de la app.

## Build y pruebas

`./gradlew assembleDebug` (JDK 17, Android SDK 35). CI compila APK debug y bundleRelease preview; el AAB preview firmado con debug NO sirve para producción Play. Para un release, aprovisioná un keystore permanente mediante los cuatro secretos VIOLETTA_RELEASE_* descritos arriba (sin commitear secretos) o usa Play App Signing con su upload key y publica en la ficha existente. Instrumentación: `./gradlew connectedDebugAndroidTest` requiere emulador/dispositivo; este workflow no afirma QA físico.

## Dependencias fuera del APK

- Soporte en vivo: backend autenticado, endpoint HTTPS, persistencia de mensajes, identidades de usuario y panel del propietario. Hoy la UI guarda texto solo como borrador en memoria y lo rotula no enviado.
- ARCA: integración oficial y credenciales del contribuyente/configuración fiscal. Aún no conectada; nunca se simula autorización.
- Persistencia comercial: productos, ventas y turnos siguen siendo datos de muestra en memoria; solo ajustes están en localStorage.
- Escaneo, catálogo remoto y publicación Play no incluidos.
