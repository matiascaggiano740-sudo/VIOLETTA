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
        // Sale flow: scanning a known code adds exactly one unit; unknown code offers manual creation.
        evaluate("document.querySelector('[data-go=sale]').click()")
        assertEquals("true", evaluate("!!document.getElementById('scanSaleCode')"))
        evaluate("scanPurpose='sale';window.onViolettaBarcodeResult('7791234500012')")
        assertEquals("true", evaluate("document.getElementById('cart').textContent.includes('Café molido 250 g')"))
        assertEquals("true", evaluate("document.getElementById('saleScanMessage').textContent.includes('Agregado al carrito')"))
        evaluate("scanPurpose='sale';window.onViolettaBarcodeResult('7799988776657')")
        assertEquals("false", evaluate("document.getElementById('saleMissingProductDialog').classList.contains('hidden')"))
        evaluate("document.getElementById('saleCreateMissingProduct').click()")
        assertEquals("products", evaluate("document.querySelector('.screen.active').id"))
        assertEquals("7799988776657", evaluate("document.getElementById('newProductCode').value"))
        evaluate("document.getElementById('newProductName').value='Producto escaneado';document.getElementById('newProductPrice').value='1500';document.getElementById('newProductStock').value='2';document.getElementById('saveNewProduct').click()")
        assertEquals("sale", evaluate("document.querySelector('.screen.active').id"))
        assertEquals("true", evaluate("document.getElementById('cart').textContent.includes('Producto escaneado')"))
        evaluate("cart={};drawCart();products=products.filter(function(p){return p.code!=='7799988776657'});drawCatalog()")
        evaluate("document.querySelector('[data-go=products]').click()")
        assertEquals("products", evaluate("document.querySelector('.screen.active').id"))
        evaluate("document.getElementById('addSample').click()")
        assertEquals("false", evaluate("document.getElementById('productDialog').classList.contains('hidden')"))
        assertEquals("true", evaluate("!!document.getElementById('scanCodeInDialog')"))
        evaluate("document.querySelector('[data-modal-close=productDialog]').click()")

        // Product lookup is informational only: no product fields are auto-filled.
        evaluate("window.fetch=function(){return Promise.resolve({ok:true,json:function(){return Promise.resolve({status:1,product:{product_name:'Referencia de prueba',brands:'Marca demo',quantity:'1 unidad'}})}})};window.onViolettaBarcodeResult('7799988776655')")
        waitForApp()
        assertEquals("7799988776655", evaluate("document.getElementById('newProductCode').value"))
        assertEquals("", evaluate("document.getElementById('newProductName').value"))
        assertEquals("", evaluate("document.getElementById('newProductPrice').value"))
        assertEquals("", evaluate("document.getElementById('newProductStock').value"))
        assertEquals("true", evaluate("document.getElementById('barcodeLookupStatus').textContent.includes('Referencia de prueba')"))
        assertEquals("true", evaluate("document.getElementById('barcodeLookupStatus').textContent.includes('precio')"))
        evaluate("document.querySelector('[data-modal-close=productDialog]').click()")
        evaluate("window.fetch=function(){return Promise.resolve({ok:true,json:function(){return Promise.resolve({status:0,status_verbose:'product not found'})}})};window.onViolettaBarcodeResult('7799988776656')")
        waitForApp()
        assertEquals("", evaluate("document.getElementById('newProductName').value"))
        assertEquals("true", evaluate("document.getElementById('barcodeLookupStatus').textContent.includes('cargarlo manualmente')"))
        evaluate("document.querySelector('[data-modal-close=productDialog]').click()")
        evaluate("document.getElementById('productMessage').classList.add('hidden')")
        evaluate("window.fetch=undefined")
        evaluate("window.onViolettaBarcodeResult('7791234500012')")
        assertEquals("true", evaluate("document.getElementById('productMessage').textContent.includes('ya está en tu inventario')"))
        evaluate("document.getElementById('productMessage').classList.add('hidden')")
        evaluate("document.querySelector('[data-go=home]').click()")
        evaluate("document.querySelector('[data-go=products]').click()")
        evaluate("document.querySelector('[data-modal-close=productDialog]')?.click()")
        evaluate("document.getElementById('productDialog').classList.add('hidden')")
        evaluate("document.getElementById('productMessage').classList.add('hidden')")
        evaluate("document.getElementById('addSample').click()")
        evaluate("document.querySelector('[data-modal-close=productDialog]').click()")

        evaluate("document.getElementById('tutorialToggle').click()")
        assertEquals("true", evaluate("document.getElementById('tutorialToggle').getAttribute('aria-expanded')"))
        assertEquals("true", evaluate("!!document.querySelector('.tutorial-picker')"))
        assertEquals("6", evaluate("document.querySelectorAll('.tutorial-picker option').length"))
        assertEquals("false", evaluate("document.getElementById('tutorialMenu').scrollWidth>window.innerWidth"))
        evaluate("document.querySelector('.tutorial-picker').value='1';document.querySelector('.tutorial-picker').dispatchEvent(new Event('change'))")
        assertEquals("true", evaluate("document.querySelector('.tutorial-picker')!==null"))
        evaluate("document.querySelector('.tutorial-picker').value='0';document.querySelector('.tutorial-picker').dispatchEvent(new Event('change'))")
        evaluate("cloud.session={access_token:'test'};cloud.role='owner';cloud.tenant='test';applyRoleAccess()")
        assertEquals("false", evaluate("document.querySelector('[data-go=settings]').classList.contains('hidden')"))
        assertEquals("false", evaluate("document.querySelector('#settings .settings-group').classList.contains('hidden')"))
        evaluate("cloud.session=null;cloud.role=null;cloud.tenant=null;applyRoleAccess()")
        evaluate("document.querySelector('.tutorial-picker').dispatchEvent(new Event('change'))")
        assertEquals("true", evaluate("!!document.querySelector('.tutorial-detail svg')"))
        evaluate("document.querySelector('.tutorial-go').click()")
        assertEquals("products", evaluate("document.querySelector('.screen.active').id"))

        evaluate("document.querySelector('[data-go=settings]').click()")
        assertEquals("settings", evaluate("document.querySelector('.screen.active').id"))
        evaluate("cloud.session={access_token:'test'};cloud.role='manager';cloud.tenant='test';applyRoleAccess()")
        assertEquals("false", evaluate("document.querySelector('[data-go=settings]').classList.contains('hidden')"))
        evaluate("cloud.session=null;cloud.role=null;cloud.tenant=null;applyRoleAccess()")
        assertEquals("7", evaluate("document.querySelectorAll('#settings .settings-group').length"))
        evaluate("document.querySelector('[data-theme-choice=sober]').click()")
        assertEquals("true", evaluate("JSON.parse(localStorage.getItem('violetta.settings.v2')).appearance==='sober'"))

        evaluate("document.getElementById('supportOpen').click()")
        assertEquals("help", evaluate("document.querySelector('.screen.active').id"))
        assertEquals("false", evaluate("document.getElementById('supportDialog').classList.contains('hidden')"))
        evaluate("document.getElementById('supportDraftModal').value='consulta de prueba';document.getElementById('supportModalForm').dispatchEvent(new Event('submit',{cancelable:true,bubbles:true}))")
        assertEquals("true", evaluate("document.getElementById('supportForm').querySelector('button').textContent.includes('Enviar')"))

        evaluate("document.querySelector('[data-go=cash]').click()")
        assertEquals("true", evaluate("!!document.getElementById('viewCloseHistory')"))
        evaluate("localStorage.removeItem('violetta.closeHistory.v1');document.getElementById('openingCash').value='10000';document.getElementById('openShift').click()")
        evaluate("document.getElementById('closeShift').click()")
        assertEquals("true", evaluate("JSON.parse(localStorage.getItem('violetta.closeHistory.v1')).length>=1"))
        evaluate("document.getElementById('viewCloseHistory').click()")
        assertEquals("true", evaluate("document.getElementById('closeHistoryList').textContent.includes('Efectivo inicial')"))
        assertEquals("true", evaluate("document.getElementById('closeHistoryList').textContent.includes('$10.000')"))
        evaluate("document.querySelector('[data-modal-close=closeHistoryDialog]').click()")
        evaluate("localStorage.removeItem('violetta.closeHistory.v1')")
        evaluate("location.reload()")
        waitForApp()
    }
}
