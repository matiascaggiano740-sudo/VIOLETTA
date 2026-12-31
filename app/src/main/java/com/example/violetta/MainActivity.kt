package com.example.violetta

import android.annotation.SuppressLint
import android.graphics.Color as AndroidColor
import android.net.Uri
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
import com.google.android.gms.mlkit.vision.barcode.common.Barcode
import com.google.mlkit.vision.codescanner.GmsBarcodeScannerOptions
import com.google.mlkit.vision.codescanner.GmsBarcodeScanning
import org.json.JSONObject

/**
 * Android shell for the VIOLETTA interface and workflows bundled in local assets.
 * UI and product workflows load from local assets. Internet is used only for the opt-in barcode reference lookup.
 */
class MainActivity : ComponentActivity() {
    private var webView: WebView? = null
    private var fileChooserCallback: ValueCallback<Array<Uri>>? = null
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
            settings.domStorageEnabled = true
            settings.allowFileAccess = false
            settings.allowContentAccess = false
            settings.javaScriptCanOpenWindowsAutomatically = false
            settings.setSupportMultipleWindows(false)
            addJavascriptInterface(object {
                @JavascriptInterface
                fun scanBarcode() {
                    runOnUiThread {
                        val options = GmsBarcodeScannerOptions.Builder()
                            .setBarcodeFormats(
                                Barcode.FORMAT_EAN_13,
                                Barcode.FORMAT_EAN_8,
                                Barcode.FORMAT_UPC_A,
                                Barcode.FORMAT_UPC_E,
                                Barcode.FORMAT_CODE_128
                            )
                            .build()
                        GmsBarcodeScanning.getClient(this@MainActivity, options).startScan()
                            .addOnSuccessListener { barcode ->
                                val value = barcode.rawValue
                                webView?.evaluateJavascript(
                                    "window.onViolettaBarcodeResult && window.onViolettaBarcodeResult(${JSONObject.quote(value)})",
                                    null
                                )
                            }
                            .addOnCanceledListener {
                                webView?.evaluateJavascript("window.onViolettaBarcodeResult && window.onViolettaBarcodeResult(null)", null)
                            }
                            .addOnFailureListener {
                                webView?.evaluateJavascript("window.onViolettaBarcodeResult && window.onViolettaBarcodeResult(null)", null)
                            }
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
