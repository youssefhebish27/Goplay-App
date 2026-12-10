package com.goplay.goplay_test

import android.app.Application

/** Starts the policy sync whenever the app's process starts (the lock guard keeps that process alive). */
class GoPlayApp : Application() {
    override fun onCreate() {
        super.onCreate()
        PolicySync.start(this)
    }
}
