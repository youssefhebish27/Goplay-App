package com.goplay.lock

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import java.time.Instant
import java.time.format.DateTimeFormatter

/**
 * C-04b Time warning (BR-30): a heads-up notification 5 and 1 minutes before the phone locks —
 * before the daily time runs out, and before a schedule (Bedtime) starts. Each warning is sent
 * once: the key remembers the day, the kind and the minutes allowed (Add time → new warnings).
 * Called by GuardService after every decision.
 */
object Warnings {
    private const val CH = "goplay_warnings_v2" // no heads-up: our own banner (below) shows on top of every app
    private const val OLD_CH = "goplay_warnings"
    private const val ID = 8
    private val HM = DateTimeFormatter.ofPattern("HH:mm")

    fun check(c: Context, p: Policy, state: LockState, nowMs: Long) {
        val sp = c.getSharedPreferences("goplay_warnings", Context.MODE_PRIVATE)
        val today = CairoDay.of(nowMs)
        if (sp.getString("day", null) != today) sp.edit().clear().putString("day", today).apply()
        val now = Instant.ofEpochMilli(nowMs).atZone(PolicyEngine.CAIRO)

        // 1. the daily time is almost used up (or the time the parent opened during Bedtime)
        if (state is LockState.Open && state.minutesLeft in 1..5) {
            val left = state.minutesLeft
            val at = if (left <= 1) 1 else 5
            val allowed = p.todayLimitMin + p.earnedMin + p.bonusMin
            val key = if (state.untilMs != null) "open_${state.untilMs}_$at" else "time_${allowed}_$at"
            // the time would end after midnight: the new day's time starts at 00:00, so no lock comes
            val crossesMidnight = state.untilMs == null && now.plusMinutes(left.toLong()).toLocalDate() != now.toLocalDate()
            if (!crossesMidnight && !sp.getBoolean(key, false)) {
                sp.edit().putBoolean(key, true).apply()
                val rests = now.plusMinutes(left.toLong()).format(HM)
                if (ar(c)) show(c, "فاضل ${mins(c, left)}!", "خلّص اللي بتعمله. تليفونك هيرتاح الساعة $rests.", "⏳")
                else show(c, "${mins(c, left)} left!", "Finish what you're doing. Your phone rests at $rests.", "⏳")
            }
        }

        // 2. a schedule (Bedtime, School) starts soon
        if (state is LockState.Open) for (s in p.schedules) {
            if (s.pausedToday || now.dayOfWeek.name.take(3) !in s.days) continue
            val start = now.with(s.start).withSecond(0).withNano(0)
            if (!start.isAfter(now)) continue
            val min = ((java.time.Duration.between(now, start).seconds + 59) / 60).toInt() // the real minutes left, rounded up
            if (min > 5) continue
            val at = if (min <= 1) 1 else 5
            val key = "sch_${s.name}_${s.start}_$at"
            if (sp.getBoolean(key, false)) continue
            sp.edit().putBoolean(key, true)
                .apply { if (at == 1) putBoolean("sch_${s.name}_${s.start}_5", true) } // set up late: one warning only
                .apply()
            val bed = listOf("bed", "sleep", "night", "نوم").any { s.name.contains(it, true) }
            val at2 = s.start.format(HM)
            if (ar(c)) {
                if (bed) show(c, "ميعاد النوم قرّب", "تليفونك هينام الساعة $at2، بعد ${mins(c, min)}. يلا قول تصبحوا على خير!", "🌙", night = true)
                else show(c, "${s.name} بعد ${mins(c, min)}", "تليفونك هيرتاح الساعة $at2. يلا خلّص!", "⏰")
            } else {
                if (bed) show(c, "Bedtime is coming", "Your phone goes to sleep at $at2, in ${mins(c, min)}. Time to say goodnight!", "🌙", night = true)
                else show(c, "${s.name} in ${mins(c, min)}", "Your phone rests at $at2. Time to finish up!", "⏰")
            }
        }
    }

    private fun ar(c: Context) = Prefs.get(c).ar()

    private fun mins(c: Context, n: Int) = if (ar(c)) when (n) {
        1 -> "دقيقة"
        2 -> "دقيقتين"
        in 3..10 -> "$n دقايق"
        else -> "$n دقيقة"
    } else if (n == 1) "1 minute" else "$n minutes"

    private fun show(c: Context, title: String, text: String, emoji: String, night: Boolean = false) {
        Banner.show(c, "$emoji  $title", text, night) // on top of any app (MIUI hides heads-up notifications by default)
        val nm = c.getSystemService(NotificationManager::class.java)
        runCatching { nm.deleteNotificationChannel(OLD_CH) } // the old loud channel (it popped up twice)
        if (nm.getNotificationChannel(CH) == null)
            nm.createNotificationChannel(NotificationChannel(CH, if (ar(c)) "تنبيهات الوقت" else "Time warnings", NotificationManager.IMPORTANCE_DEFAULT))
        val open = c.packageManager.getLaunchIntentForPackage(c.packageName)?.let {
            PendingIntent.getActivity(c, 0, it, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        }
        val n = Notifs.styled(c, Notification.Builder(c, CH))
            .setContentTitle("$emoji $title")
            .setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text))
            .setAutoCancel(true)
            .apply { if (open != null) setContentIntent(open) }
            .build()
        runCatching { nm.notify(ID, n) } // no notification permission → nothing, the lock still works
    }
}

/**
 * GoPlay's own heads-up card at the top of the screen, over any app (the overlay permission is one of the
 * required ones): the child's hero, a title and a line. It slides down, stays 7 s, and goes away on a tap or
 * an upward swipe. Tapping opens GoPlay.
 */
object Banner {
    private val main = Handler(Looper.getMainLooper())
    private var view: View? = null
    private val hideLater = Runnable { hide() }

    /** [night] = bedtime: a dark night-sky card with the hero sleeping. */
    fun show(c: Context, title: String, text: String, night: Boolean = false) = main.post {
        val ctx = c.applicationContext
        if (!Settings.canDrawOverlays(ctx)) return@post
        hide(now = true)
        val dp = ctx.resources.displayMetrics.density
        fun px(v: Float) = (v * dp).toInt()

        val card = LinearLayout(ctx).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(px(12f), px(12f), px(16f), px(12f))
            background = if (night) GradientDrawable(
                GradientDrawable.Orientation.TL_BR, intArrayOf(Color.parseColor("#1E2A5E"), Color.parseColor("#3B2A7A")),
            ).apply { cornerRadius = 24 * dp }
            else GradientDrawable().apply { setColor(Color.WHITE); cornerRadius = 24 * dp }
            elevation = 10 * dp
        }
        Notifs.hero(ctx, if (night) "sleep" else null)?.let { bmp ->
            card.addView(ImageView(ctx).apply {
                setImageBitmap(bmp)
                scaleType = ImageView.ScaleType.CENTER_CROP
                clipToOutline = true
                background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(Color.parseColor(if (night) "#2E3A78" else "#EAF3FF")) }
            }, LinearLayout.LayoutParams(px(52f), px(52f)).apply { marginEnd = px(12f) })
        }
        val texts = LinearLayout(ctx).apply { orientation = LinearLayout.VERTICAL }
        texts.addView(TextView(ctx).apply {
            this.text = title
            setTextColor(Color.parseColor(if (night) "#FFD66B" else "#0B1B3F"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 17f)
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        })
        texts.addView(TextView(ctx).apply {
            this.text = text
            setTextColor(Color.parseColor(if (night) "#D5DCF7" else "#5B6B82"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14.5f)
            setPadding(0, px(2f), 0, 0)
        })
        card.addView(texts, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f))

        val frame = FrameLayout(ctx).apply { setPadding(px(12f), px(8f), px(12f), px(12f)); clipToPadding = false }
        frame.addView(card)

        var downY = 0f
        frame.setOnTouchListener { _, e ->
            when (e.action) {
                MotionEvent.ACTION_DOWN -> downY = e.rawY
                MotionEvent.ACTION_MOVE -> card.translationY = minOf(0f, e.rawY - downY)
                MotionEvent.ACTION_UP -> {
                    if (e.rawY - downY < -px(24f)) hide()
                    else if (kotlin.math.abs(e.rawY - downY) < px(8f)) {
                        hide()
                        ctx.packageManager.getLaunchIntentForPackage(ctx.packageName)
                            ?.addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)
                            ?.let { runCatching { ctx.startActivity(it) } }
                    } else card.animate().translationY(0f).setDuration(150).start()
                }
            }
            true
        }

        val statusBar = ctx.resources.getIdentifier("status_bar_height", "dimen", "android")
            .let { if (it > 0) ctx.resources.getDimensionPixelSize(it) else px(24f) }
        // Phones in portrait: the full width. Tablets and landscape: a card in the middle, like Android's own.
        val wide = ctx.resources.displayMetrics.widthPixels / dp > 520
        val lp = WindowManager.LayoutParams(
            if (wide) px(480f) else WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            android.graphics.PixelFormat.TRANSLUCENT,
        ).apply { gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL; y = statusBar }
        runCatching { ctx.getSystemService(WindowManager::class.java).addView(frame, lp) }.onFailure { return@post }
        view = frame
        card.translationY = -px(140f).toFloat()
        card.alpha = 0f
        card.animate().translationY(0f).alpha(1f).setDuration(260).start()
        main.postDelayed(hideLater, 7000)
    }

    fun hide(now: Boolean = false) {
        main.removeCallbacks(hideLater)
        val v = view ?: return
        view = null
        val wm = v.context.getSystemService(WindowManager::class.java)
        if (now) { runCatching { wm.removeView(v) }; return }
        val card = (v as? FrameLayout)?.getChildAt(0)
        if (card == null) { runCatching { wm.removeView(v) }; return }
        card.animate().translationY(-card.height.toFloat() - 40).alpha(0f).setDuration(200)
            .withEndAction { runCatching { wm.removeView(v) } }.start()
    }
}
