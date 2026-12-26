package com.ahmadrob.taahad

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Color
import android.graphics.drawable.Icon
import android.net.ConnectivityManager
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.util.Log
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Keeps the app awake while the Mushaf is being saved, with a bar and a pause
 * button in the notifications. The pages themselves are fetched in Dart.
 */
class DownloadService : Service() {
    private var awake: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        running = this
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == PAUSE) {
            channel?.invokeMethod("pause", null)
            if (notice == null || channel == null) stopSelf()
            return START_NOT_STICKY
        }
        starting = false
        val n = notice ?: last
        if (n == null) {
            stopSelf()
            return START_NOT_STICKY
        }
        try {
            // Always, even if it is over by now: Android closes an app that
            // asked for this and then shows nothing.
            if (Build.VERSION.SDK_INT >= 29) {
                startForeground(ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
            } else {
                startForeground(ID, n)
            }
            if (notice == null) {
                stopSelf()
            } else if (awake == null) {
                awake = (getSystemService(Context.POWER_SERVICE) as PowerManager)
                    .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "taahad:mushaf")
                    .apply { acquire(60 * 60 * 1000L) }
            }
        } catch (e: Exception) {
            Log.w("taahad", "Download notice", e)
            stopSelf()
        }
        return START_NOT_STICKY
    }

    /** Android allows this kind of work only for some hours a day. */
    override fun onTimeout(startId: Int, fgsType: Int) {
        channel?.invokeMethod("pause", null)
        stopSelf()
    }

    override fun onDestroy() {
        running = null
        awake?.let { if (it.isHeld) it.release() }
        awake = null
        super.onDestroy()
    }

    companion object {
        private const val ID = 700
        private const val PAUSE = "com.ahmadrob.taahad.PAUSE_DOWNLOAD"
        private const val CHANNEL = "mushaf_download"

        private var running: DownloadService? = null
        private var notice: Notification? = null
        private var last: Notification? = null

        /** Asked for, not there yet. */
        private var starting = false
        var channel: MethodChannel? = null

        fun handle(context: Context, call: MethodCall, result: MethodChannel.Result) {
            val manager =
                context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            try {
                when (call.method) {
                    "metered" -> result.success(
                        (context.getSystemService(Context.CONNECTIVITY_SERVICE)
                            as ConnectivityManager).let {
                            it.activeNetwork != null && it.isActiveNetworkMetered
                        })
                    "show" -> {
                        if (Build.VERSION.SDK_INT >= 26) {
                            manager.createNotificationChannel(
                                NotificationChannel(
                                    CHANNEL, call.argument<String>("channel"),
                                    NotificationManager.IMPORTANCE_LOW))
                        }
                        val pause = PendingIntent.getService(
                            context, 1,
                            Intent(context, DownloadService::class.java).setAction(PAUSE),
                            PendingIntent.FLAG_IMMUTABLE)
                        val b = base(context, call)
                            .setProgress(100, call.argument<Int>("percent") ?: 0, false)
                            .setOngoing(true)
                            .addAction(
                                Notification.Action.Builder(
                                    null as Icon?, call.argument<String>("pause"), pause)
                                    .build())
                        if (Build.VERSION.SDK_INT >= 31) {
                            b.setForegroundServiceBehavior(
                                Notification.FOREGROUND_SERVICE_IMMEDIATE)
                        }
                        val n = b.build()
                        notice = n
                        last = n
                        if (starting) {
                            // It takes the newest when it is there.
                        } else if (running != null) {
                            manager.notify(ID, n)
                        } else {
                            starting = true
                            val i = Intent(context, DownloadService::class.java)
                            if (Build.VERSION.SDK_INT >= 26) {
                                context.startForegroundService(i)
                            } else {
                                context.startService(i)
                            }
                        }
                        result.success(null)
                    }
                    "hide" -> {
                        notice = null
                        // When it is only starting, it stops itself.
                        if (!starting) running?.stopSelf()
                        manager.cancel(ID)
                        if (call.argument<String>("text") != null) {
                            manager.notify(
                                ID + 1, base(context, call).setAutoCancel(true).build())
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                // Such as a start that Android refuses in the background: the
                // download goes on for as long as the app is awake.
                Log.w("taahad", "Download notice", e)
                starting = false
                result.success(null)
            }
        }

        private fun base(context: Context, call: MethodCall) =
            (if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL)
            else @Suppress("DEPRECATION") Notification.Builder(context))
                .setSmallIcon(R.drawable.ic_stat_taahad)
                .setColor(Color.rgb(0, 77, 64))
                .setContentTitle(call.argument<String>("title"))
                .setContentText(call.argument<String>("text"))
                .setOnlyAlertOnce(true)
                .setContentIntent(
                    PendingIntent.getActivity(
                        context, 0,
                        Intent(context, MainActivity::class.java)
                            .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
                        PendingIntent.FLAG_IMMUTABLE))
    }
}
