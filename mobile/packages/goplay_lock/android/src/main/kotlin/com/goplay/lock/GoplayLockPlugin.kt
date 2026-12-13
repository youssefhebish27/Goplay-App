package com.goplay.lock

import android.content.Context
import android.app.Activity
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** The switchboard between Dart (lib/goplay_lock.dart) and Kotlin. Names here are the contract. */
class GoplayLockPlugin : FlutterPlugin, MethodChannel.MethodCallHandler, EventChannel.StreamHandler, ActivityAware {
    private lateinit var ctx: Context
    private lateinit var methods: MethodChannel
    private lateinit var events: EventChannel
    private var sink: EventChannel.EventSink? = null
    private var activity: Activity? = null // some Settings pages (device admin) open only from an app screen

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        ctx = binding.applicationContext
        methods = MethodChannel(binding.binaryMessenger, "goplay/lock").also { it.setMethodCallHandler(this) }
        events = EventChannel(binding.binaryMessenger, "goplay/lock/events").also { it.setStreamHandler(this) }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val prefs = Prefs.get(ctx)
        try {
            when (call.method) {
                "getStatus" -> result.success(Permissions.status(ctx))
                "openSettings" -> { Permissions.open(ctx, call.argument<String>("type")!!, activity); result.success(null) }
                "start" -> {
                    prefs.saveSession(call.argument<String>("deviceToken") ?: "", call.argument<String>("apiUrl") ?: "")
                    prefs.setActive(true)
                    GuardService.start(ctx)
                    result.success(null)
                }
                "savePolicy" -> { prefs.savePolicy(call.argument<String>("json")!!, serverConfirmed = false); GuardService.kick(ctx); result.success(null) }
                "syncNow" -> result.success(null) // the server link comes after the spike (SyncWorker)
                "getState" -> result.success(LockStateHolder.toMap())
                "setLanguage" -> { prefs.setLang(call.argument<String>("code") ?: "en"); result.success(null) }
                "language" -> result.success(prefs.lang())
                "openApp" -> { Wall.openApp(ctx, call.argument<String>("route")); result.success(null) }
                "showLock" -> { Wall.showNow(ctx); result.success(null) }
                "dial" -> { Dialer.open(ctx, call.argument<String>("number") ?: prefs.policy()?.parentPhone); result.success(null) }
                "stop" -> { prefs.setActive(false); GuardService.stop(ctx); Wall.hide(); prefs.clear(); result.success(null) }
                // --- for the spike / testing only ---
                "debugInfo" -> {
                    val date = CairoDay.of(TrustedClock.now(prefs))
                    result.success(mapOf(
                        "usedSec" to prefs.usedMs(date) / 1000, "front" to Foreground.pkg, "wall" to Wall.showing,
                        "policy" to prefs.policyJson(), "date" to date, "home" to Apps.home(ctx), "dialer" to Apps.dialer(ctx),
                    ))
                }
                "resetPermissions" -> {
                    // What an app may take back by itself: accessibility, device admin, the guard and its data.
                    // Usage access, overlay, battery and notifications only change from Settings (or adb).
                    prefs.setActive(false); GuardService.stop(ctx); Wall.hide(); prefs.clear()
                    GuardAccessibilityService.instance?.disableSelf()
                    ctx.getSystemService(android.app.admin.DevicePolicyManager::class.java)
                        .removeActiveAdmin(android.content.ComponentName(ctx, AdminReceiver::class.java))
                    result.success(null)
                }
                "resetUsage" ->{ prefs.resetUsed(CairoDay.of(TrustedClock.now(prefs))); GuardService.kick(ctx); result.success(null) }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("GOPLAY_LOCK", e.message, null)
        }
    }

    override fun onAttachedToActivity(b: ActivityPluginBinding) { activity = b.activity }
    override fun onDetachedFromActivityForConfigChanges() { activity = null }
    override fun onReattachedToActivityForConfigChanges(b: ActivityPluginBinding) { activity = b.activity }
    override fun onDetachedFromActivity() { activity = null }

    override fun onListen(arguments: Any?, s: EventChannel.EventSink) { sink = s; Events.add(s) }
    override fun onCancel(arguments: Any?) { Events.remove(sink); sink = null }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methods.setMethodCallHandler(null)
        events.setStreamHandler(null)
        Events.remove(sink)
    }
}
