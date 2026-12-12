package com.dughry.dughry

import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import com.valhalla.valhalla.Valhalla
import com.valhalla.valhalla.config.ValhallaConfigFactory
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val navigationChannelName = "com.dughry/navigation"
    private val navigationExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var navigationEngine: Valhalla? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            navigationChannelName
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "initialize" -> runNavigationTask(result, "NAVIGATION_INIT") {
                    initializeNavigation()
                }
                "route" -> {
                    val startLat = call.argument<Number>("startLat")?.toDouble()
                    val startLon = call.argument<Number>("startLon")?.toDouble()
                    val endLat = call.argument<Number>("endLat")?.toDouble()
                    val endLon = call.argument<Number>("endLon")?.toDouble()
                    if (startLat == null || startLon == null || endLat == null || endLon == null) {
                        result.error("NAVIGATION_ARGUMENT", "إحداثيات الطريق غير مكتملة.", null)
                    } else {
                        runNavigationTask(result, "NAVIGATION_ROUTE") {
                            calculateRoute(startLat, startLon, endLat, endLon)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun runNavigationTask(
        result: MethodChannel.Result,
        errorCode: String,
        task: () -> Any?
    ) {
        navigationExecutor.execute {
            try {
                val value = task()
                mainHandler.post { result.success(value) }
            } catch (error: Throwable) {
                val message = error.message ?: error.javaClass.simpleName
                mainHandler.post { result.error(errorCode, message, null) }
            }
        }
    }

    private fun initializeNavigation(): Boolean {
        if (navigationEngine != null) return true

        val navigationDirectory = File(filesDir, "navigation")
        if (!navigationDirectory.exists() && !navigationDirectory.mkdirs()) {
            throw IllegalStateException("تعذر تجهيز مساحة بيانات الملاحة.")
        }

        val assetVersion = assets.open("navigation_tiles_version.txt").bufferedReader().use {
            it.readText().trim()
        }
        if (assetVersion.isEmpty()) {
            throw IllegalStateException("إصدار بيانات الملاحة غير محدد.")
        }

        val tileFile = File(navigationDirectory, "valhalla_tiles.tar")
        val versionFile = File(navigationDirectory, "tiles.version")
        val installedVersion = if (versionFile.exists()) versionFile.readText().trim() else ""
        if (!tileFile.exists() || tileFile.length() == 0L || installedVersion != assetVersion) {
            val temporaryFile = File(navigationDirectory, "valhalla_tiles.tar.part")
            assets.open("valhalla_tiles.tar").use { input ->
                temporaryFile.outputStream().buffered().use { output ->
                    input.copyTo(output)
                }
            }
            if (tileFile.exists() && !tileFile.delete()) {
                temporaryFile.delete()
                throw IllegalStateException("تعذر استبدال بيانات الملاحة القديمة.")
            }
            if (!temporaryFile.renameTo(tileFile)) {
                temporaryFile.copyTo(tileFile, overwrite = true)
                temporaryFile.delete()
            }
            if (tileFile.length() == 0L) {
                throw IllegalStateException("ملف بيانات الملاحة فارغ.")
            }
            versionFile.writeText(assetVersion)
        }

        val config = ValhallaConfigFactory.usingTileExtract(tileFile.absolutePath)
        navigationEngine = Valhalla(applicationContext, config)
        return true
    }

    private fun calculateRoute(
        startLat: Double,
        startLon: Double,
        endLat: Double,
        endLon: Double
    ): String {
        val engine = navigationEngine
            ?: throw IllegalStateException("يجب تجهيز محرك الملاحة أولاً.")

        val locations = JSONArray()
            .put(JSONObject().put("lat", startLat).put("lon", startLon))
            .put(JSONObject().put("lat", endLat).put("lon", endLon))
        val request = JSONObject()
            .put("locations", locations)
            .put("costing", "auto")
            .put("units", "kilometers")
            .put("directions_type", "none")

        return engine.routeRaw(request.toString())
    }

    override fun onDestroy() {
        val engine = navigationEngine
        navigationEngine = null
        navigationExecutor.execute { engine?.close() }
        navigationExecutor.shutdown()
        super.onDestroy()
    }
}
