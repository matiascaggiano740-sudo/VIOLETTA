package com.example.violetta

import android.annotation.SuppressLint
import android.graphics.Color as AndroidColor
import android.net.Uri
import android.content.Intent
import android.os.Bundle
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.webkit.ValueCallback
import android.webkit.WebChromeClient
import androidx.activity.ComponentActivity
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.OnBackPressedCallback
import androidx.webkit.WebViewAssetLoader
import androidx.webkit.WebViewClientCompat
import android.webkit.JavascriptInterface
import android.content.Context
import android.util.Base64
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import com.google.mlkit.vision.codescanner.GmsBarcodeScannerOptions
import com.google.mlkit.vision.codescanner.GmsBarcodeScanning
import org.json.JSONObject

/**
 * Android shell for the VIOLETTA interface and workflows bundled in local assets.
 * UI and product workflows load from local assets. Internet is used for Supabase auth/sync and optional product barcode references.
 */
class MainActivity : ComponentActivity() {
    private var webView: WebView? = null
    private var fileChooserCallback: ValueCallback<Array<Uri>>? = null

    private fun violettaKey(): SecretKey {
        val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val alias = "violetta.supabase.session.v1"
        (ks.getKey(alias, null) as? SecretKey)?.let { return it }
        val generator = KeyGenerator.getInstance("AES", "AndroidKeyStore")
        generator.init(android.security.keystore.KeyGenParameterSpec.Builder(
            alias, android.security.keystore.KeyProperties.PURPOSE_ENCRYPT or android.security.keystore.KeyProperties.PURPOSE_DECRYPT
        ).setBlockModes(android.security.keystore.KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(android.security.keystore.KeyProperties.ENCRYPTION_PADDING_NONE)
            .setRandomizedEncryptionRequired(true).build())
        return generator.generateKey()
    }

    private fun saveEncryptedSession(value: String?) {
        val prefs = getSharedPreferences("violetta_secure", Context.MODE_PRIVATE)
        if (value.isNullOrBlank()) { prefs.edit().remove("session").apply(); return }
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, violettaKey())
        val encrypted = cipher.doFinal(value.toByteArray(Charsets.UTF_8))
        prefs.edit().putString("session", Base64.encodeToString(cipher.iv + encrypted, Base64.NO_WRAP)).apply()
    }

    private fun readEncryptedSession(): String? {
        val encoded = getSharedPreferences("violetta_secure", Context.MODE_PRIVATE).getString("session", null) ?: return null
        return try {
            val packed = Base64.decode(encoded, Base64.NO_WRAP)
            val iv = packed.copyOfRange(0, 12)
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.DECRYPT_MODE, violettaKey(), GCMParameterSpec(128, iv))
            String(cipher.doFinal(packed.copyOfRange(12, packed.size)), Charsets.UTF_8)
        } catch (_: Exception) { null }
    }
    private val filePicker = registerForActivityResult(ActivityResultContracts.GetContent()) { uri ->
        fileChooserCallback?.onReceiveValue(if (uri == null) null else arrayOf(uri))
        fileChooserCallback = null
    }

    @SuppressLint("SetJavaScriptEnabled")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.statusBarColor = AndroidColor.rgb(33, 21, 46)
        window.navigationBarColor = AndroidColor.rgb(23, 19, 27)

        val assetLoader = WebViewAssetLoader.Builder()
            .addPathHandler("/assets/", WebViewAssetLoader.AssetsPathHandler(this))
            .build()
        val view = WebView(this).apply {
            importantForAutofill = android.view.View.IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS
            setBackgroundColor(AndroidColor.rgb(23, 19, 27))
            settings.javaScriptEnabled = true
            settings.mixedContentMode = android.webkit.WebSettings.MIXED_CONTENT_NEVER_ALLOW
            settings.allowUniversalAccessFromFileURLs = false
            settings.allowFileAccessFromFileURLs = false
            settings.safeBrowsingEnabled = true
            settings.domStorageEnabled = true
            settings.allowFileAccess = false
            settings.allowContentAccess = false
            settings.javaScriptCanOpenWindowsAutomatically = false
            settings.setSupportMultipleWindows(false)
            addJavascriptInterface(object {
                @JavascriptInterface
                fun getSession(): String = readEncryptedSession() ?: ""

                @JavascriptInterface
                fun saveSession(value: String) { saveEncryptedSession(value) }

                @JavascriptInterface
                fun clearSession() { saveEncryptedSession(null) }
            }, "ViolettaSecure")
            addJavascriptInterface(object {
                @JavascriptInterface
                fun openEmail(to: String, subject: String, body: String) {
                    runOnUiThread {
                        try {
                            val intent = android.content.Intent(android.content.Intent.ACTION_SENDTO).apply {
                                data = Uri.parse("mailto:")
                                putExtra(android.content.Intent.EXTRA_EMAIL, arrayOf(to))
                                putExtra(android.content.Intent.EXTRA_SUBJECT, subject)
                                putExtra(android.content.Intent.EXTRA_TEXT, body)
                            }
                            startActivity(intent)
                        } catch (_: Exception) {
                            webView?.evaluateJavascript("window.onEmailComposerUnavailable && window.onEmailComposerUnavailable()", null)
                        }
                    }
                }
            }, "ViolettaEmail")
            addJavascriptInterface(object {
                @JavascriptInterface
                fun scanBarcode() {
                    runOnUiThread {
                        val options = GmsBarcodeScannerOptions.Builder().build()
                        GmsBarcodeScanning.getClient(this@MainActivity, options).startScan()
                            .addOnSuccessListener { barcode ->
                                webView?.evaluateJavascript("window.onViolettaBarcodeResult && window.onViolettaBarcodeResult(${JSONObject.quote(barcode.rawValue)})", null)
                            }
                            .addOnCanceledListener { webView?.evaluateJavascript("window.onViolettaBarcodeResult && window.onViolettaBarcodeResult(null)", null) }
                            .addOnFailureListener { webView?.evaluateJavascript("window.onViolettaBarcodeResult && window.onViolettaBarcodeResult(null)", null) }
                    }
                }
            }, "ViolettaScanner")
            webChromeClient = object : WebChromeClient() {
                override fun onShowFileChooser(
                    webView: WebView?,
                    filePathCallback: ValueCallback<Array<Uri>>?,
                    fileChooserParams: FileChooserParams?
                ): Boolean {
                    this@MainActivity.fileChooserCallback?.onReceiveValue(null)
                    this@MainActivity.fileChooserCallback = filePathCallback
                    filePicker.launch("image/*")
                    return true
                }
            }
            webViewClient = object : WebViewClientCompat() {
                override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse? {
                    return assetLoader.shouldInterceptRequest(request.url)
                }

                override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                    if(request.url.scheme=="mailto") {
                        try { startActivity(android.content.Intent(android.content.Intent.ACTION_SENDTO,Uri.parse(request.url.toString()))) } catch (_: Exception) {}
                        return true
                    }
                    // The local app-assets origin is the only permitted page or navigation.
                    return request.url.scheme != "https" || request.url.host != "appassets.androidplatform.net" ||
                        request.url.path != "/assets/index.html"
                }
            }
            loadUrl("https://appassets.androidplatform.net/assets/index.html")
        }
        webView = view
        setContentView(view)

        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() {
                val page = webView ?: run { finish(); return }
                page.evaluateJavascript(
                    "(function(){var d=document.getElementById('tutorialMenu');if(d&&!d.classList.contains('hidden')){d.classList.add('hidden');document.getElementById('tutorialToggle').setAttribute('aria-expanded','false');return 'menu';}" +
                        "var m=document.querySelector('.modal-backdrop:not(.hidden)');if(m){m.classList.add('hidden');return 'modal';}" +
                        "var active=document.querySelector('.screen.active');if(active&&active.id!=='home'){var target=localStorage.getItem('violetta.lastMain')||'home';" +
                        "document.querySelectorAll('.screen').forEach(function(s){s.classList.toggle('active',s.id===target)});" +
                        "document.querySelectorAll('.nav button').forEach(function(b){var on=b.dataset.go===target;b.classList.toggle('selected',on);if(on)b.setAttribute('aria-current','page');else b.removeAttribute('aria-current');});" +
                        "window.scrollTo(0,0);return target;}return 'exit';})()"
                ) { result ->
                    if (result?.contains("exit") == true) finish()
                }
            }
        })
    }

    override fun onDestroy() {
        fileChooserCallback?.onReceiveValue(null)
        fileChooserCallback = null
        webView?.apply {
            stopLoading()
            loadUrl("about:blank")
            clearHistory()
            removeAllViews()
            destroy()
        }
        webView = null
        super.onDestroy()
    }
}
