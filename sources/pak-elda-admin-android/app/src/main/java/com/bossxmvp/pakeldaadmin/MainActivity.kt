package com.bossxmvp.pakeldaadmin

import android.app.*
import android.content.*
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.media.RingtoneManager
import android.net.Uri
import android.os.*
import android.view.Gravity
import android.view.View
import android.widget.*
import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.URL
import java.text.SimpleDateFormat
import java.util.*
import java.util.concurrent.Executors

// Pak Elda Admin Android — no login, opens straight to orders (Hadi-only, do not share APK)
class MainActivity : Activity() {
    private val api = "https://pak-elda.bossxmvp.workers.dev"
    private val token = listOf("peapp_7d2d9fe9d3", "92d6e8654ad12d99", "87818058ecb3ea07", "c37ce90954a6fed9", "52f53e").joinToString("")
    private val bg = Color.rgb(23, 16, 8)
    private val card = Color.rgb(41, 28, 15)
    private val accent = Color.rgb(255, 158, 38)
    private val cream = Color.rgb(255, 247, 235)
    private val muted = Color.rgb(201, 178, 150)
    private val exec = Executors.newSingleThreadExecutor()
    private val handler = Handler(Looper.getMainLooper())
    private var orders: List<JSONObject> = emptyList()
    private var filter = "todos"
    private var knownIds: Set<String> = emptySet()
    private var firstLoad = true
    private var detailKey: String? = null
    private lateinit var root: LinearLayout
    private lateinit var listBox: LinearLayout
    private lateinit var statusTv: TextView

    private val refresher = object : Runnable {
        override fun run() { load(); handler.postDelayed(this, 10000) }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= 33) requestPermissions(arrayOf("android.permission.POST_NOTIFICATIONS"), 1)
        val nm = getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(NotificationChannel("pedidos", "Pedidos Pak Elda", NotificationManager.IMPORTANCE_HIGH))
        buildUi()
        handler.post(refresher)
    }
    override fun onDestroy() { handler.removeCallbacks(refresher); super.onDestroy() }

    private fun dp(v: Int) = (v * resources.displayMetrics.density).toInt()
    private fun rounded(c: Int, r: Float = 18f): GradientDrawable =
        GradientDrawable().apply { setColor(c); cornerRadius = r * resources.displayMetrics.density }
    private fun tv(text: String, size: Float = 16f, color: Int = cream, bold: Boolean = false): TextView =
        TextView(this).apply {
            this.text = text; textSize = size; setTextColor(color)
            if (bold) typeface = Typeface.DEFAULT_BOLD
        }
    private fun btn(text: String, bgc: Int, fg: Int = Color.BLACK, click: () -> Unit): Button =
        Button(this).apply {
            this.text = text; setTextColor(fg); background = rounded(bgc, 14f)
            setPadding(dp(14), dp(8), dp(14), dp(8)); setOnClickListener { click() }
            layoutParams = LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT)
                .apply { setMargins(dp(4), dp(4), dp(4), dp(4)) }
        }

    private fun buildUi() {
        root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL; setBackgroundColor(bg); setPadding(dp(16), dp(20), dp(16), dp(16))
        }
        val title = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL }
        title.addView(tv("🥙👑 Pak Elda", 26f, cream, true))
        title.addView(Space(this), LinearLayout.LayoutParams(0, 1, 1f))
        title.addView(btn("↻", accent) { load() })
        root.addView(title)
        root.addView(tv("Pedidos · sin login", 14f, muted))
        statusTv = tv("Cargando pedidos…", 14f, muted)
        root.addView(statusTv)
        val chips = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        val filters = listOf(
            "todos" to "Todos", "nuevo" to "🆕 Nuevo", "esperando" to "⏳ Esperando pago",
            "pagado" to "💳 Pagados", "preparacion" to "👨‍🍳 En preparación", "entregado" to "✅ Entregados"
        )
        for ((key, label) in filters) {
            chips.addView(btn(label, if (filter == key) accent else card, if (filter == key) Color.BLACK else cream) {
                filter = key; detailKey = null; buildUi(); render()
            })
        }
        root.addView(HorizontalScrollView(this).apply { addView(chips); isHorizontalScrollBarEnabled = false })
        val scroll = ScrollView(this)
        listBox = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        scroll.addView(listBox)
        root.addView(scroll, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f))
        setContentView(root)
        render()
    }

    private fun http(path: String, method: String = "GET", body: JSONObject? = null): JSONObject {
        val conn = URL(api + path).openConnection() as HttpURLConnection
        conn.requestMethod = method
        conn.setRequestProperty("Content-Type", "application/json")
        conn.setRequestProperty("Authorization", "Bearer $token")
        conn.connectTimeout = 15000; conn.readTimeout = 15000
        if (body != null) {
            conn.doOutput = true
            conn.outputStream.use { it.write(body.toString().toByteArray(Charsets.UTF_8)) }
        }
        val stream = if (conn.responseCode in 200..299) conn.inputStream else conn.errorStream
        val text = BufferedReader(InputStreamReader(stream, Charsets.UTF_8)).readText()
        return JSONObject(text)
    }

    private fun load() {
        exec.execute {
            try {
                val resp = http("/api/admin/orders")
                val arr: JSONArray = resp.optJSONArray("orders") ?: JSONArray()
                val list = (0 until arr.length()).map { arr.getJSONObject(it) }
                runOnUiThread {
                    val ids = list.map { it.optString("id") }.toSet()
                    if (!firstLoad) {
                        val fresh = list.filter { it.optString("id") !in knownIds && it.optString("status") == "nuevo" }
                        if (fresh.isNotEmpty()) alertNew(fresh.size)
                    }
                    firstLoad = false; knownIds = ids; orders = list
                    val nuevos = list.count { it.optString("status") == "nuevo" }
                    statusTv.text = if (nuevos > 0) "🔔 $nuevos pedido(s) nuevo(s)" else "Sin pedidos nuevos · actualizado " +
                        SimpleDateFormat("HH:mm:ss", Locale.getDefault()).format(Date())
                    render()
                }
            } catch (e: Exception) {
                runOnUiThread { statusTv.text = "⚠️ Sin conexión, reintentando…" }
            }
        }
    }

    private fun alertNew(count: Int) {
        try {
            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            RingtoneManager.getRingtone(this, uri)?.play()
        } catch (_: Exception) {}
        val vib = getSystemService(Vibrator::class.java)
        vib?.vibrate(VibrationEffect.createWaveform(longArrayOf(0, 300, 150, 300), -1))
        val intent = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val n = Notification.Builder(this, "pedidos")
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle("🥙 Nuevo pedido Pak Elda")
            .setContentText("$count pedido(s) nuevo(s) esperando")
            .setContentIntent(intent).setAutoCancel(true).build()
        getSystemService(NotificationManager::class.java).notify(1, n)
    }

    private fun action(path: String, body: JSONObject) {
        exec.execute {
            try { http(path, "POST", body) } catch (_: Exception) {}
            runOnUiThread { load() }
        }
    }
    private fun confirm(msg: String, ok: () -> Unit) {
        AlertDialog.Builder(this).setMessage(msg)
            .setPositiveButton("Sí") { _, _ -> ok() }
            .setNegativeButton("No", null).show()
    }

    private fun statusLabel(o: JSONObject) = when (o.optString("status")) {
        "nuevo" -> "🆕 Nuevo"; "preparacion" -> "👨‍🍳 En preparación"
        "entregado" -> "✅ Entregado"; else -> o.optString("status")
    }
    private fun payLabel(o: JSONObject) = when (o.optString("paymentState")) {
        "esperando" -> "⏳ Esperando pago"; "pagado" -> "💳 Pagado ✅"
        "fallido" -> "❌ Pago fallido"; else -> "💵 Pagar al recoger / entregar"
    }
    private fun total(o: JSONObject): String {
        val f = o.optString("totalFormatted")
        if (f.isNotEmpty()) return f
        val c = o.optInt("totalCents", 0)
        return String.format(Locale("es", "ES"), "%.2f €", c / 100.0).replace(".", ",")
    }
    private fun itemsSummary(o: JSONObject): String {
        val items = o.optJSONArray("items") ?: return ""
        return (0 until items.length()).joinToString(", ") {
            val it = items.getJSONObject(it); "${it.optInt("qty", 1)}× ${it.optString("name")}"
        }
    }

    private fun render() {
        if (!::listBox.isInitialized) return
        listBox.removeAllViews()
        val detail = orders.firstOrNull { it.optString("key") == detailKey }
        if (detail != null) { renderDetail(detail); return }
        val shown = orders.filter {
            filter == "todos" || it.optString("status") == filter || it.optString("paymentState") == filter
        }
        if (shown.isEmpty()) {
            listBox.addView(tv("No hay pedidos aquí todavía 🥙", 16f, muted))
            return
        }
        for (o in shown) {
            val c = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL; background = rounded(card)
                setPadding(dp(16), dp(14), dp(16), dp(14))
                layoutParams = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT)
                    .apply { setMargins(0, dp(6), 0, dp(6)) }
                setOnClickListener { detailKey = o.optString("key"); render() }
            }
            c.addView(tv("${o.optString("id")} · ${total(o)}", 18f, cream, true))
            c.addView(tv(itemsSummary(o), 15f, cream))
            c.addView(tv("${statusLabel(o)} · ${payLabel(o)}", 14f, accent))
            val who = listOf(o.optString("name"), o.optString("entrega"), o.optString("when"))
                .filter { it.isNotEmpty() }.joinToString(" · ")
            if (who.isNotEmpty()) c.addView(tv(who, 14f, muted))
            listBox.addView(c)
        }
    }

    private fun renderDetail(o: JSONObject) {
        val key = o.optString("key")
        listBox.addView(btn("← Pedidos", card, cream) { detailKey = null; render() })
        val c = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL; background = rounded(card)
            setPadding(dp(16), dp(14), dp(16), dp(14))
        }
        c.addView(tv("${o.optString("id")} · ${total(o)}", 22f, cream, true))
        c.addView(tv("${statusLabel(o)} · ${payLabel(o)}", 15f, accent))
        val items = o.optJSONArray("items") ?: JSONArray()
        for (i in 0 until items.length()) {
            val it = items.getJSONObject(i)
            c.addView(tv("${it.optInt("qty", 1)}× ${it.optString("name")}", 17f, cream, true))
            val meats = it.optJSONArray("meats")
            if (meats != null && meats.length() > 0)
                c.addView(tv("🍖 Carne: " + (0 until meats.length()).joinToString(", ") { meats.optString(it) }, 15f, accent))
            val drinks = it.optJSONArray("drinks")
            if (drinks != null && drinks.length() > 0)
                c.addView(tv("🥤 " + (0 until drinks.length()).joinToString(", ") { drinks.optString(it) }, 15f, cream))
        }
        val extras = o.optJSONArray("extras")
        if (extras != null && extras.length() > 0)
            c.addView(tv("🥬 " + (0 until extras.length()).joinToString(", ") { extras.optString(it) }, 15f, cream))
        if (o.optString("salsa").isNotEmpty()) c.addView(tv("🌶️ " + o.optString("salsa"), 15f, cream))
        if (o.optString("entrega").isNotEmpty()) c.addView(tv("🛵 " + o.optString("entrega"), 15f, cream))
        if (o.optString("name").isNotEmpty()) c.addView(tv("👤 " + o.optString("name"), 15f, cream))
        if (o.optString("address").isNotEmpty()) c.addView(tv("📍 " + o.optString("address"), 15f, cream))
        if (o.optString("notes").isNotEmpty()) c.addView(tv("📝 " + o.optString("notes"), 15f, muted))
        if (o.optString("payment").isNotEmpty()) c.addView(tv(o.optString("payment"), 14f, muted))
        listBox.addView(c)

        val actions = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        if (o.optString("paymentState") == "esperando") {
            actions.addView(btn("💳 Marcar Pagado ✅", accent) {
                confirm("¿Confirmas que este pedido está pagado en Revolut? Revisa importe y código PE- en Note.") {
                    action("/api/admin/mark-paid", JSONObject().put("key", key))
                }
            })
        }
        actions.addView(btn("👨‍🍳 Preparando", card, cream) {
            action("/api/admin/status", JSONObject().put("key", key).put("status", "preparacion"))
        })
        actions.addView(btn("✅ Entregado", card, cream) {
            action("/api/admin/status", JSONObject().put("key", key).put("status", "entregado"))
        })
        val phone = o.optString("phone")
        if (phone.isNotEmpty()) {
            actions.addView(btn("📞 Llamar $phone", card, cream) {
                startActivity(Intent(Intent.ACTION_DIAL, Uri.parse("tel:$phone")))
            })
        }
        actions.addView(btn("🗑️ Borrar", Color.rgb(120, 40, 30), cream) {
            confirm("¿Borrar este pedido?") {
                detailKey = null
                action("/api/admin/delete", JSONObject().put("key", key))
            }
        })
        listBox.addView(actions)
    }
}
