package com.goplay.goplay_pairing

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import com.goplay.lock.LockEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * A small bridge for things Flutter can't do alone (so we don't add more packages):
 * the phone model for POST /child/connect, the app's Settings page (camera refused),
 * and a private place on the phone to keep the pairing.
 */
class MainActivity : FlutterActivity() {
    // The app screen and the lock screen share one Flutter engine group (like the lock module's example).
    override fun provideFlutterEngine(context: Context): FlutterEngine =
        LockEngine.group(context).createAndRunDefaultEngine(context)

    override fun shouldDestroyEngineWithHost() = true

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        val prefs = getSharedPreferences("goplay_pairing", Context.MODE_PRIVATE)
        MethodChannel(engine.dartExecutor.binaryMessenger, "goplay/device").setMethodCallHandler { call, result ->
            when (call.method) {
                "info" -> result.success(mapOf(
                    "model" to "${Build.MANUFACTURER.replaceFirstChar { it.uppercase() }} ${Build.MODEL}",
                    "androidVersion" to Build.VERSION.RELEASE,
                ))
                "openAppSettings" -> {
                    startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                    result.success(null)
                }
                "read" -> result.success(prefs.getString(call.argument<String>("key"), null))
                "write" -> {
                    val key = call.argument<String>("key")
                    val value = call.argument<String>("value")
                    prefs.edit().apply { if (value == null) remove(key) else putString(key, value) }.apply()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }
}
