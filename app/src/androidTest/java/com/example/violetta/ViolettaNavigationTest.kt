package com.example.violetta

import android.view.ViewGroup
import android.webkit.WebView
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.rule.ActivityTestRule
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicReference

@RunWith(AndroidJUnit4::class)
class ViolettaNavigationTest {
    @get:Rule
    val activityRule = ActivityTestRule(MainActivity::class.java)

    private fun page(): WebView = activityRule.activity
        .findViewById<ViewGroup>(android.R.id.content)
        .getChildAt(0) as WebView

    private fun evaluate(script: String): String? {
        val result = AtomicReference<String?>()
        val latch = CountDownLatch(1)
        activityRule.runOnUiThread {
            page().evaluateJavascript(script) { value ->
                result.set(value)
                latch.countDown()
            }
        }
        check(latch.await(8, TimeUnit.SECONDS)) { "WebView JavaScript did not return" }
        return result.get()?.trim('"')
    }

    private fun waitForApp() {
        val latch = CountDownLatch(1)
        activityRule.runOnUiThread { page().postDelayed({ latch.countDown() }, 1500) }
        check(latch.await(5, TimeUnit.SECONDS))
    }

    @Test
    fun navigationTutorialSettingsAndDialogsWork() {
        waitForApp()
        assertEquals("home", evaluate("document.querySelector('.screen.active').id"))
        evaluate("document.querySelector('[data-go=products]').click()")
        assertEquals("products", evaluate("document.querySelector('.screen.active').id"))
        evaluate("document.getElementById('addSample').click()")
        assertEquals("false", evaluate("document.getElementById('productDialog').classList.contains('hidden')"))
        evaluate("document.querySelector('[data-modal-close=productDialog]').click()")

        evaluate("document.getElementById('tutorialToggle').click()")
        assertEquals("true", evaluate("document.getElementById('tutorialToggle').getAttribute('aria-expanded')"))
        assertEquals("6", evaluate("document.querySelectorAll('.tutorial-option').length"))
        evaluate("document.querySelector('.tutorial-option').click()")
        assertEquals("true", evaluate("!!document.querySelector('.tutorial-detail svg')"))
        evaluate("document.querySelector('.tutorial-go').click()")
        assertEquals("products", evaluate("document.querySelector('.screen.active').id"))

        evaluate("document.querySelector('[data-go=settings]').click()")
        assertEquals("settings", evaluate("document.querySelector('.screen.active').id"))
        assertEquals("6", evaluate("document.querySelectorAll('#settings .settings-group').length"))
        evaluate("document.querySelector('[data-theme-choice=sober]').click()")
        assertEquals("true", evaluate("JSON.parse(localStorage.getItem('violetta.settings.v2')).appearance==='sober'"))

        evaluate("document.getElementById('supportOpen').click()")
        assertEquals("help", evaluate("document.querySelector('.screen.active').id"))
        assertEquals("false", evaluate("document.getElementById('supportDialog').classList.contains('hidden')"))
        evaluate("document.getElementById('supportDraftModal').value='consulta de prueba';document.getElementById('supportModalForm').dispatchEvent(new Event('submit',{cancelable:true,bubbles:true}))")
        assertEquals("true", evaluate("Array.from(document.querySelectorAll('.chat-bubble small')).some(x=>x.textContent.includes('no enviado'))"))
    }
}
