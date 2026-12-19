package com.goplay.goplay_test

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// The Flutter side saves a few strings here (language, login token) so they stay after the app closes.
class MainActivity : FlutterActivity() {
    private var linkChannel: MethodChannel? = null
    private var initialLink: String? = null

    // The parent's notifications: GoPlay on the screen → the app shows its own card and rings (see ParentNotify)
    override fun onResume() {
        super.onResume()
        ParentNotify.foreground = true
    }

    override fun onPause() {
        ParentNotify.foreground = false
        super.onPause()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        // Full screen also behind the camera notch (no black strip at the top where the status bar was)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            window.attributes.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
        }
        initialLink = intent?.data?.toString()
        super.onCreate(savedInstanceState)
    }

    // goplay://reset?token=… while the app is already open → tell the Flutter side
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        intent.data?.toString()?.let { linkChannel?.invokeMethod("link", it) }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The link that opened the app (the reset email button, P-04m → P-05). Given once.
        linkChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "goplay_test/link").apply {
            setMethodCallHandler { call, result ->
                if (call.method == "initial") { result.success(initialLink); initialLink = null } else result.notImplemented()
            }
        }
        val prefs = getSharedPreferences("goplay_test", Context.MODE_PRIVATE)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "goplay_test/store").setMethodCallHandler { call, result ->
            val key = call.argument<String>("key")
            when (call.method) {
                "get" -> result.success(prefs.getString(key, null))
                "set" -> { prefs.edit().putString(key, call.argument<String>("value")).apply(); result.success(null) }
                "remove" -> { prefs.edit().remove(key).apply(); result.success(null) }
                else -> result.notImplemented()
            }
        }
        // Child side (C-01): the phone model for POST /child/connect, and the app's Settings page (camera off).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "goplay_test/device").setMethodCallHandler { call, result ->
            when (call.method) {
                "info" -> result.success(mapOf("model" to "${Build.MANUFACTURER} ${Build.MODEL}", "androidVersion" to Build.VERSION.RELEASE))
                // The height of the status bar (dp): the camera is inside it, so nothing important goes above this line
                "statusBar" -> {
                    val id = resources.getIdentifier("status_bar_height", "dimen", "android")
                    result.success(if (id > 0) resources.getDimension(id).toDouble() / resources.displayMetrics.density else 0.0)
                }
                "openAppSettings" -> {
                    startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                    result.success(null)
                }
                // Parent: a phone notification for a new bell item (it comes over the live connection)
                "notify" -> {
                    ParentNotify.show(this, call.argument<String>("id") ?: "", call.argument<String>("title") ?: "GoPlay",
                        call.argument<String>("text") ?: "", call.argument<Boolean>("alert") == true)
                    result.success(null)
                }
                // Android 13+: ask once to allow notifications (parent phone)
                "askNotifications" -> {
                    if (Build.VERSION.SDK_INT >= 33 &&
                        checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED)
                        requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 41)
                    result.success(null)
                }
                // P-04 "Open email app": the phone's mail app (Gmail …)
                "openEmailApp" -> {
                    val mail = Intent.makeMainSelectorActivity(Intent.ACTION_MAIN, Intent.CATEGORY_APP_EMAIL)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    try {
                        startActivity(mail); result.success(true)
                    } catch (e: ActivityNotFoundException) {
                        val gmail = packageManager.getLaunchIntentForPackage("com.google.android.gm")
                        if (gmail != null) { startActivity(gmail); result.success(true) } else result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
