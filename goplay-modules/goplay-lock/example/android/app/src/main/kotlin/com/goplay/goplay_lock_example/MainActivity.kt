package com.goplay.goplay_lock_example

import android.content.Context
import com.goplay.lock.LockEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    // The app screen and the lock screen share one Flutter engine group: less memory, faster start.
    override fun provideFlutterEngine(context: Context): FlutterEngine =
        LockEngine.group(context).createAndRunDefaultEngine(context)

    // This engine belongs to this screen only: free it when the screen closes.
    override fun shouldDestroyEngineWithHost() = true
}
