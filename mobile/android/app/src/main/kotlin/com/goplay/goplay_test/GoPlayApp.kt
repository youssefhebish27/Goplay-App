package com.goplay.goplay_test

import android.app.Application
import com.goplay.lock.OwnScreen

/** Starts the policy sync whenever the app's process starts (the lock guard keeps that process alive). */
class GoPlayApp : Application() {
    override fun onCreate() {
        super.onCreate()
        OwnScreen.watch(this) // before any screen opens: time in GoPlay is never counted
        PolicySync.start(this)
    }
}
