package com.goplay.lock

import android.app.admin.DeviceAdminReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

/** Device admin: GoPlay can't be uninstalled until this is turned off first (and we guard that page later). */
class AdminReceiver : DeviceAdminReceiver() {
    override fun onDisableRequested(c: Context, i: Intent): CharSequence =
        if (Prefs.get(c).ar()) "لو شلت حماية GoPlay، بابا أو ماما هيعرفوا." else "Removing GoPlay protection will alert your parent."
    override fun onDisabled(c: Context, i: Intent) { Log.w(GuardService.TAG, "device admin turned off"); Permissions.changed() }
    override fun onEnabled(c: Context, i: Intent) = Permissions.changed()
}
