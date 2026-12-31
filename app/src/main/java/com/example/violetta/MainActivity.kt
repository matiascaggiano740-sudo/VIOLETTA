package com.example.violetta

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.snapshots.SnapshotStateList
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import java.util.Locale
import java.util.UUID

private val violeta = androidx.compose.ui.graphics.Color(0xFF4B247A)
private val dorado = androidx.compose.ui.graphics.Color(0xFFC9A646)
private val fondo = androidx.compose.ui.graphics.Color(0xFF17151B)

data class Producto(
    val id: String = UUID.randomUUID().toString(),
    val nombre: String,
    val precio: Double,
    val stock: Int,
    val codigo: String = ""
)

data class LineaCarrito(
    val productoId: String,
    val nombre: String,
    val precio: Double,
    val cantidad: Int
)

data class Venta(
    val id: String = UUID.randomUUID().toString(),
    val total: Double,
    val metodo: String
)

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent { ViolettaApp() }
    }
}

@Composable
fun ViolettaApp() {
    val productos = remember {
        mutableStateListOf(
            Producto(nombre = "Jabón líquido", precio = 2500.0, stock = 8),
            Producto(nombre = "Perfume", precio = 8500.0, stock = 5),
            Producto(nombre = "Vela aromática", precio = 3200.0, stock = 10)
        )
    }
    val ventas = remember { mutableStateListOf<Venta>() }
    val carrito = remember { mutableStateListOf<LineaCarrito>() }
    val metodos = remember {
        mutableStateListOf("Efectivo", "Tarjeta", "QR", "Transferencia")
    }

    var pantalla by remember { mutableStateOf("Inicio") }
    var cajaAbierta by remember { mutableStateOf(false) }
    var efectivoInicial by remember { mutableDoubleStateOf(0.0) }
    var mensaje by remember { mutableStateOf<String?>(null) }
    var mostrarNuevoProducto by remember { mutableStateOf(false) }
    var mostrarAjustes by remember { mutableStateOf(false) }

    MaterialTheme(
        colorScheme = darkColorScheme(
            primary = violeta,
            secondary = dorado,
            background = fondo,
            surface = androidx.compose.ui.graphics.Color(0xFF242129)
        )
    ) {
        Scaffold(
            topBar = {
                Column(Modifier.fillMaxWidth().padding(16.dp)) {
                    Text(
                        "VIOLETTA",
                        style = MaterialTheme.typography.headlineMedium,
                        color = dorado,
                        fontWeight = FontWeight.Bold
                    )
                    Text("Vendé rápido, controlá todo, sin enredos")
                    Row {
                        TextButton(onClick = { pantalla = "Tutorial" }) { Text("Tutorial") }
                        TextButton(onClick = { pantalla = "Ayuda" }) { Text("Ayuda / Soporte") }
                        TextButton(onClick = { mostrarAjustes = true }) { Text("Ajustes") }
                    }
                }
            },
            bottomBar = {
                NavigationBar {
                    listOf("Inicio", "Vender", "Productos", "Caja").forEach { destino ->
                        NavigationBarItem(
                            selected = pantalla == destino,
                            onClick = { pantalla = destino },
                            icon = { Text(destino.take(1)) },
                            label = { Text(destino) }
                        )
                    }
                }
            }
        ) { padding ->
            Column(Modifier.fillMaxSize().padding(padding).padding(16.dp)) {
                when (pantalla) {
                    "Inicio" -> Inicio(cajaAbierta, ventas) { pantalla = it }
                    "Productos" -> PantallaProductos(productos) { mostrarNuevoProducto = true }
                    "Vender" -> PantallaVenta(
                        productos = productos,
                        carrito = carrito,
                        metodos = metodos,
                        cajaAbierta = cajaAbierta,
                        irACaja = { pantalla = "Caja" },
                        confirmar = { metodo, total ->
                            val faltaStock = carrito.firstOrNull { linea ->
                                val producto = productos.find { it.id == linea.productoId }
                                producto == null || producto.stock < linea.cantidad
                            }
                            if (carrito.isEmpty()) {
                                mensaje = "Agregá al menos un producto."
                            } else if (faltaStock != null) {
                                mensaje = "Stock insuficiente para ${faltaStock.nombre}."
                            } else {
                                carrito.forEach { linea ->
                                    val indice = productos.indexOfFirst { it.id == linea.productoId }
                                    if (indice >= 0) {
                                        val producto = productos[indice]
                                        productos[indice] = producto.copy(stock = producto.stock - linea.cantidad)
                                    }
                                }
                                ventas.add(Venta(total = total, metodo = metodo))
                                carrito.clear()
                                mensaje = "Venta registrada."
                            }
                        }
                    )
                    "Caja" -> PantallaCaja(
                        cajaAbierta = cajaAbierta,
                        efectivoInicial = efectivoInicial,
                        ventas = ventas,
                        abrir = { inicial -> efectivoInicial = inicial; cajaAbierta = true; mensaje = "Caja abierta." },
                        cerrar = { cajaAbierta = false; mensaje = "Caja cerrada." }
                    )
                    "Tutorial" -> PantallaTexto(
                        "Tutorial",
                        "1. Abrí la caja. 2. Cargá productos. 3. Entrá en Vender y agregá artículos. 4. Elegí el medio de pago y confirmá."
                    )
                    "Ayuda" -> PantallaTexto(
                        "Ayuda y soporte",
                        "Esta versión no tiene chat en vivo. Para agregarlo hace falta conectar un servicio de soporte."
                    )
                }
            }
        }

        if (mostrarNuevoProducto) {
            DialogoProducto(
                cerrar = { mostrarNuevoProducto = false },
                guardar = { nombre, precio, stock, codigo ->
                    productos.add(Producto(nombre = nombre, precio = precio, stock = stock, codigo = codigo))
                    mostrarNuevoProducto = false
                    mensaje = "Producto agregado."
                }
            )
        }
        if (mostrarAjustes) {
            DialogoMetodos(
                metodos = metodos,
                cerrar = { mostrarAjustes = false },
                agregar = { nombre ->
                    if (nombre.isNotBlank() && metodos.none { it.equals(nombre.trim(), ignoreCase = true) }) {
                        metodos.add(nombre.trim())
                    }
                }
            )
        }
        mensaje?.let { texto ->
            AlertDialog(
                onDismissRequest = { mensaje = null },
                title = { Text("VIOLETTA") },
                text = { Text(texto) },
                confirmButton = { TextButton(onClick = { mensaje = null }) { Text("Aceptar") } }
            )
        }
    }
}

@Composable
private fun Inicio(cajaAbierta: Boolean, ventas: List<Venta>, irA: (String) -> Unit) {
    Text("Inicio", style = MaterialTheme.typography.headlineSmall)
    Spacer(Modifier.height(12.dp))
    Text(if (cajaAbierta) "Caja abierta" else "Caja cerrada")
    Text("Ventas del turno: ${ventas.size}")
    Text("Total vendido: ${moneda(ventas.sumOf { it.total })}")
    Spacer(Modifier.height(20.dp))
    Boton("Registrar venta") { irA("Vender") }
    Boton("Ver productos") { irA("Productos") }
    Boton("Abrir o cerrar caja") { irA("Caja") }
}

@Composable
private fun PantallaProductos(productos: List<Producto>, agregar: () -> Unit) {
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
        Text("Productos", style = MaterialTheme.typography.headlineSmall)
        Button(onClick = agregar) { Text("Agregar") }
    }
    Spacer(Modifier.height(12.dp))
    if (productos.isEmpty()) Text("Todavía no hay productos.") else {
        LazyColumn(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            items(productos, key = { it.id }) { producto ->
                Card(Modifier.fillMaxWidth()) {
                    Column(Modifier.padding(14.dp)) {
                        Text(producto.nombre, fontWeight = FontWeight.Bold)
                        Text("Precio: ${moneda(producto.precio)}")
                        Text("Stock: ${producto.stock}")
                        if (producto.codigo.isNotBlank()) Text("Código: ${producto.codigo}")
                    }
                }
            }
        }
    }
}

@Composable
private fun PantallaVenta(
    productos: List<Producto>,
    carrito: SnapshotStateList<LineaCarrito>,
    metodos: List<String>,
    cajaAbierta: Boolean,
    irACaja: () -> Unit,
    confirmar: (String, Double) -> Unit
) {
    var busqueda by remember { mutableStateOf("") }
    var metodoPago by remember { mutableStateOf("Efectivo") }
    var recibidoTexto by remember { mutableStateOf("") }
    val subtotal = carrito.sumOf { it.precio * it.cantidad }
    val recibido = recibidoTexto.replace(",", ".").toDoubleOrNull()
    val vuelto = if (metodoPago == "Efectivo" && recibido != null) recibido - subtotal else 0.0

    if (!cajaAbierta) {
        Text("Primero tenés que abrir la caja.")
        Spacer(Modifier.height(8.dp))
        Button(onClick = irACaja) { Text("Ir a caja") }
        return
    }
    Text("Nueva venta", style = MaterialTheme.typography.headlineSmall)
    Spacer(Modifier.height(8.dp))
    OutlinedTextField(
        value = busqueda,
        onValueChange = { busqueda = it },
        label = { Text("Buscar producto") },
        modifier = Modifier.fillMaxWidth(),
        singleLine = true
    )
    Spacer(Modifier.height(8.dp))
    val resultados = productos.filter {
        it.nombre.contains(busqueda, ignoreCase = true) || it.codigo.contains(busqueda, ignoreCase = true)
    }
    LazyColumn(modifier = Modifier.fillMaxWidth().heightIn(max = 260.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        items(resultados, key = { it.id }) { producto ->
            Card(Modifier.fillMaxWidth()) {
                Row(Modifier.fillMaxWidth().padding(10.dp), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text(producto.nombre, fontWeight = FontWeight.Bold)
                        Text("${moneda(producto.precio)} · Stock: ${producto.stock}")
                    }
                    TextButton(enabled = producto.stock > 0, onClick = {
                        val indice = carrito.indexOfFirst { it.productoId == producto.id }
                        if (indice >= 0) {
                            val linea = carrito[indice]
                            if (linea.cantidad < producto.stock) carrito[indice] = linea.copy(cantidad = linea.cantidad + 1)
                        } else if (producto.stock > 0) {
                            carrito.add(LineaCarrito(productoId = producto.id, nombre = producto.nombre, precio = producto.precio, cantidad = 1))
                        }
                    }) { Text("Agregar") }
                }
            }
        }
    }
    Spacer(Modifier.height(8.dp))
    Text("Carrito", style = MaterialTheme.typography.titleLarge)
    if (carrito.isEmpty()) Text("Todavía no agregaste productos.") else {
        carrito.forEach { linea ->
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) { Text(linea.nombre); Text("${linea.cantidad} × ${moneda(linea.precio)}") }
                TextButton(onClick = {
                    val indice = carrito.indexOfFirst { it.productoId == linea.productoId }
                    if (indice >= 0) {
                        if (linea.cantidad > 1) carrito[indice] = linea.copy(cantidad = linea.cantidad - 1)
                        else carrito.removeAt(indice)
                    }
                }) { Text("−") }
                TextButton(onClick = { carrito.removeAll { it.productoId == linea.productoId } }) { Text("Quitar") }
            }
        }
    }
    Spacer(Modifier.height(8.dp))
    Text("Método de pago", style = MaterialTheme.typography.titleMedium)
    metodos.forEach { metodo ->
        Row(verticalAlignment = Alignment.CenterVertically) {
            RadioButton(selected = metodoPago == metodo, onClick = { metodoPago = metodo; recibidoTexto = "" })
            Text(metodo)
        }
    }
    Text("Total: ${moneda(subtotal)}", fontWeight = FontWeight.Bold)
    if (metodoPago == "Efectivo") {
        OutlinedTextField(
            value = recibidoTexto,
            onValueChange = { recibidoTexto = it },
            label = { Text("¿Con cuánto te pagó?") },
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
            singleLine = true,
            modifier = Modifier.fillMaxWidth()
        )
        if (recibido != null && recibido >= subtotal) Text("Vuelto: ${moneda(vuelto)}")
        else if (recibido != null) Text("El monto recibido no alcanza para cubrir el total.")
    }
    Spacer(Modifier.height(8.dp))
    Button(
        modifier = Modifier.fillMaxWidth(),
        enabled = carrito.isNotEmpty() && (metodoPago != "Efectivo" || (recibido != null && recibido >= subtotal)),
        onClick = { confirmar(metodoPago, subtotal) }
    ) { Text("Confirmar venta") }
}

@Composable
private fun PantallaCaja(
    cajaAbierta: Boolean,
    efectivoInicial: Double,
    ventas: List<Venta>,
    abrir: (Double) -> Unit,
    cerrar: () -> Unit
) {
    var inicialTexto by remember { mutableStateOf("") }
    val metodos = listOf("Efectivo", "Tarjeta", "QR", "Transferencia")
    val totalEfectivo = ventas.filter { it.metodo == "Efectivo" }.sumOf { it.total }
    Text("Caja", style = MaterialTheme.typography.headlineSmall)
    Spacer(Modifier.height(8.dp))
    if (!cajaAbierta) {
        OutlinedTextField(
            value = inicialTexto,
            onValueChange = { inicialTexto = it },
            label = { Text("Efectivo inicial") },
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
            singleLine = true,
            modifier = Modifier.fillMaxWidth()
        )
        Spacer(Modifier.height(8.dp))
        val inicial = inicialTexto.replace(",", ".").toDoubleOrNull()
        Button(enabled = inicial != null && inicial >= 0, onClick = { if (inicial != null && inicial >= 0) abrir(inicial) }) {
            Text("Abrir caja")
        }
    } else {
        Text("Caja abierta · Efectivo inicial: ${moneda(efectivoInicial)}")
        Spacer(Modifier.height(12.dp))
        metodos.forEach { metodo ->
            val ventasDelMetodo = ventas.filter { it.metodo == metodo }
            Card(Modifier.fillMaxWidth().padding(bottom = 8.dp)) {
                Column(Modifier.padding(12.dp)) {
                    Text(metodo, fontWeight = FontWeight.Bold)
                    Text("Ventas: ${ventasDelMetodo.size}")
                    Text("Esperado: ${moneda(ventasDelMetodo.sumOf { it.total })}")
                }
            }
        }
        Text("Efectivo esperado en caja: ${moneda(efectivoInicial + totalEfectivo)}")
        Spacer(Modifier.height(8.dp))
        Button(onClick = cerrar) { Text("Cerrar caja") }
    }
}

@Composable
private fun DialogoProducto(cerrar: () -> Unit, guardar: (String, Double, Int, String) -> Unit) {
    var nombre by remember { mutableStateOf("") }
    var precioTexto by remember { mutableStateOf("") }
    var stockTexto by remember { mutableStateOf("") }
    var codigo by remember { mutableStateOf("") }
    val precio = precioTexto.replace(",", ".").toDoubleOrNull()
    val stock = stockTexto.toIntOrNull()
    AlertDialog(
        onDismissRequest = cerrar,
        title = { Text("Nuevo producto") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedTextField(value = nombre, onValueChange = { nombre = it }, label = { Text("Nombre") }, singleLine = true)
                OutlinedTextField(value = precioTexto, onValueChange = { precioTexto = it }, label = { Text("Precio") }, keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal), singleLine = true)
                OutlinedTextField(value = stockTexto, onValueChange = { stockTexto = it }, label = { Text("Stock") }, keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number), singleLine = true)
                OutlinedTextField(value = codigo, onValueChange = { codigo = it }, label = { Text("Código de barras (opcional)") }, singleLine = true)
            }
        },
        confirmButton = {
            TextButton(enabled = nombre.isNotBlank() && precio != null && precio >= 0 && stock != null && stock >= 0, onClick = {
                if (precio != null && stock != null) guardar(nombre.trim(), precio, stock, codigo.trim())
            }) { Text("Guardar") }
        },
        dismissButton = { TextButton(onClick = cerrar) { Text("Cancelar") } }
    )
}

@Composable
private fun DialogoMetodos(metodos: List<String>, cerrar: () -> Unit, agregar: (String) -> Unit) {
    var nuevoMetodo by remember { mutableStateOf("") }
    AlertDialog(
        onDismissRequest = cerrar,
        title = { Text("Métodos de pago") },
        text = {
            Column {
                metodos.forEach { metodo -> Text("• $metodo") }
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(value = nuevoMetodo, onValueChange = { nuevoMetodo = it }, label = { Text("Agregar método") }, singleLine = true)
            }
        },
        confirmButton = {
            TextButton(enabled = nuevoMetodo.isNotBlank(), onClick = { agregar(nuevoMetodo.trim()); nuevoMetodo = "" }) { Text("Agregar") }
        },
        dismissButton = { TextButton(onClick = cerrar) { Text("Listo") } }
    )
}

@Composable
private fun PantallaTexto(titulo: String, texto: String) {
    Text(titulo, style = MaterialTheme.typography.headlineSmall)
    Spacer(Modifier.height(12.dp))
    Text(texto)
}

@Composable
private fun Boton(texto: String, accion: () -> Unit) {
    Button(onClick = accion, modifier = Modifier.fillMaxWidth().padding(vertical = 5.dp)) { Text(texto) }
}

private fun moneda(valor: Double): String = "$" + String.format(Locale("es", "AR"), "%,.2f", valor)
