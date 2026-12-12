package com.tunetrend.tunetrend_mobile

import android.app.PictureInPictureParams
import android.content.Intent
import android.os.Build
import androidx.annotation.RequiresApi
import android.util.Rational
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var autoEnterPip = false
    private var deepLinkChannel: MethodChannel? = null
    private var initialLinkConsumed = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "tunetrend/pip_legacy")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "sdkInt" -> result.success(Build.VERSION.SDK_INT)
                    "isInPip" -> result.success(
                        Build.VERSION.SDK_INT >= Build.VERSION_CODES.N && isInPictureInPictureMode
                    )
                    "setAutoEnter" -> {
                        autoEnterPip = call.arguments as? Boolean ?: false
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        deepLinkChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "tunetrend/deep_link").also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialLink" -> {
                        val url = if (!initialLinkConsumed &&
                            intent?.action == Intent.ACTION_VIEW &&
                            (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) == 0
                        ) {
                            intent?.data?.toString()
                        } else null
                        initialLinkConsumed = true
                        result.success(url)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.action == Intent.ACTION_VIEW) {
            intent.data?.toString()?.let { deepLinkChannel?.invokeMethod("onLink", it) }
        }
    }

    // SDK 26-30 only; SDK 31+ is handled by the floating plugin (OnLeavePiP).
    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (autoEnterPip &&
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            Build.VERSION.SDK_INT <= Build.VERSION_CODES.R
        ) {
            enterLegacyPip()
        }
    }

    @RequiresApi(Build.VERSION_CODES.O)
    private fun enterLegacyPip() {
        try {
            enterPictureInPictureMode(
                PictureInPictureParams.Builder().setAspectRatio(Rational(16, 9)).build()
            )
        } catch (_: Exception) {
        }
    }
}
