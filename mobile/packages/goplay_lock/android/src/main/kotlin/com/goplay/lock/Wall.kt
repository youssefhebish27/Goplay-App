package com.goplay.lock

import android.content.Context
import android.content.Intent
import android.graphics.PixelFormat
import android.provider.Settings
import android.util.Log
import android.view.WindowManager
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterTextureView
import io.flutter.embedding.android.FlutterView
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.FlutterEngineGroup
import io.flutter.embedding.engine.dart.DartExecutor

/**
 * The wall: a full-screen window on top of every app, drawn by Flutter (the app's lockMain()).
 *
 * It is a window from the accessibility service (TYPE_ACCESSIBILITY_OVERLAY), not an Activity:
 * no extra permission, shows at once (no 5-second delay after Home), and Home / Recents can't
 * remove it. Backup when accessibility is off: "Display over other apps".
 */
object Wall {
    @Volatile var showing = false; private set
    private var view: FlutterView? = null
    private var wm: WindowManager? = null

    fun show(c: Context, s: LockState) {
        if (showing) return // the Flutter screen follows the state by itself (events)
        val acc = GuardAccessibilityService.instance
        val (ctx, type) = when {
            acc != null -> acc to WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY
            Settings.canDrawOverlays(c) -> c.applicationContext to WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            else -> { Log.w(GuardService.TAG, "can't show the wall: no accessibility and no overlay permission"); return }
        }
        val engine = LockEngine.get(c) ?: return
        // The whole screen, the status bar and the button bar included: nothing of the app behind shows
        // (no black bars when a button is pressed) and the notification shade can't be pulled down over it.
        val lp = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT, WindowManager.LayoutParams.MATCH_PARENT, type,
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
                WindowManager.LayoutParams.FLAG_FULLSCREEN or WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = android.view.Gravity.TOP or android.view.Gravity.START
            if (android.os.Build.VERSION.SDK_INT >= 28)
                layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            if (android.os.Build.VERSION.SDK_INT >= 30) fitInsetsTypes = 0
        }
        val w = ctx.getSystemService(WindowManager::class.java)
        val v = FlutterView(ctx, FlutterTextureView(ctx))
        @Suppress("DEPRECATION")
        v.systemUiVisibility = android.view.View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY or android.view.View.SYSTEM_UI_FLAG_FULLSCREEN or
            android.view.View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or android.view.View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN or
            android.view.View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION or android.view.View.SYSTEM_UI_FLAG_LAYOUT_STABLE
        try {
            v.attachToFlutterEngine(engine)
            w.addView(v, lp)
            engine.lifecycleChannel.appIsResumed()
        } catch (e: Exception) {
            Log.e(GuardService.TAG, "wall addView failed", e)
            v.detachFromFlutterEngine(); return
        }
        wm = w; view = v; showing = true
        Log.i(GuardService.TAG, "wall up: $s")
    }

    fun hide() {
        val v = view ?: return
        try { wm?.removeView(v) } catch (_: Exception) {}
        v.detachFromFlutterEngine()
        LockEngine.cached()?.lifecycleChannel?.appIsPaused()
        view = null; wm = null; showing = false
        Log.i(GuardService.TAG, "wall down")
    }

    /** "Open GoPlay" on the wall: GoPlay itself is allowed while locked. */
    fun openApp(c: Context, route: String?) {
        Foreground.pkg = c.packageName // our own window events are ignored while the wall is up
        hide()
        // From the accessibility service Android lets us open a screen even from the background (Android 10+).
        val from: Context = GuardAccessibilityService.instance ?: c
        from.packageManager.getLaunchIntentForPackage(from.packageName)?.let {
            if (route != null) it.putExtra("route", route)
            from.startActivity(it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT))
        }
    }

    /** Lock now from inside GoPlay: leave GoPlay so the wall can go up. */
    fun showNow(c: Context) {
        val acc = GuardAccessibilityService.instance
        Foreground.pkg = Apps.home(c)
        acc?.performGlobalAction(android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_HOME)
        GuardService.kick(c)
    }
}

/** A ready Flutter engine that runs the app's lockMain() — the lock screens. */
object LockEngine {
    private const val ID = "goplay_lock_engine"
    @Volatile private var group: FlutterEngineGroup? = null

    /**
     * One group for all of the app's Flutter engines (the app screen and the lock screen).
     * The second engine shares the first one's code, fonts and pictures, so it costs far less
     * memory and starts faster. The app's MainActivity should make its engine here too.
     */
    fun group(c: Context): FlutterEngineGroup =
        group ?: synchronized(this) { group ?: FlutterEngineGroup(c.applicationContext).also { group = it } }

    fun cached(): FlutterEngine? = FlutterEngineCache.getInstance().get(ID)

    fun get(c: Context): FlutterEngine? = cached() ?: try {
        val g = group(c) // also gets Flutter itself ready
        val entry = DartExecutor.DartEntrypoint(FlutterInjector.instance().flutterLoader().findAppBundlePath(), "lockMain")
        g.createAndRunEngine(c.applicationContext, entry).also { // plugins (incl. goplay_lock) register by themselves
            FlutterEngineCache.getInstance().put(ID, it)
            Log.i(GuardService.TAG, "lock engine ready")
        }
    } catch (e: Exception) {
        Log.e(GuardService.TAG, "lock engine failed", e); null
    }
}
