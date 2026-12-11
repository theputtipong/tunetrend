package com.tunetrend.tunetrend_mobile

import android.app.PictureInPictureParams
import android.os.Build
import androidx.annotation.RequiresApi
import android.util.Rational
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var autoEnterPip = false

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
