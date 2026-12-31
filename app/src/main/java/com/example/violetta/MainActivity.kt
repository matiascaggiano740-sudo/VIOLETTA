package com.example.violetta

import android.annotation.SuppressLint
import android.graphics.Color as AndroidColor
import android.os.Bundle
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.activity.ComponentActivity
import androidx.activity.OnBackPressedCallback

/**
 * Offline APK shell for the approved VIOLETTA web prototype.
 * The HTML/CSS/JS are bundled in assets, so the screen works without a network connection.
 */
class MainActivity : ComponentActivity() {
    private var webView: WebView? = null

    @SuppressLint("SetJavaScriptEnabled")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.statusBarColor = AndroidColor.rgb(33, 21, 46)
        window.navigationBarColor = AndroidColor.rgb(23, 19, 27)

        val view = WebView(this).apply {
            setBackgroundColor(AndroidColor.rgb(23, 19, 27))
            settings.javaScriptEnabled = true
            settings.domStorageEnabled = false
            settings.allowFileAccess = true
            settings.allowContentAccess = false
            settings.allowFileAccessFromFileURLs = false
            settings.allowUniversalAccessFromFileURLs = false
            settings.javaScriptCanOpenWindowsAutomatically = false
            settings.setSupportMultipleWindows(false)
            webViewClient = object : WebViewClient() {
                override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                    // Only the bundled local page is allowed; the APK does not navigate to remote sites.
                    return request.url.scheme != "file" || !request.url.path.orEmpty().startsWith("/android_asset/")
                }
            }
            loadUrl("file:///android_asset/index.html")
        }
        webView = view
        setContentView(view)

        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() {
                val page = webView ?: run { finish(); return }
                page.evaluateJavascript(
                    "(function(){var active=document.querySelector('.screen.active');" +
                        "if(active&&active.id!=='home'){document.querySelectorAll('.screen').forEach(function(s){s.classList.toggle('active',s.id==='home')});" +
                        "document.querySelectorAll('.nav button').forEach(function(b){b.classList.toggle('selected',b.dataset.go==='home')});window.scrollTo(0,0);return 'home';}" +
                        "return 'exit';})()"
                ) { result ->
                    if (result?.contains("exit") == true) finish()
                }
            }
        })
    }

    override fun onDestroy() {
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
