package com.factguide.app

import android.content.pm.ActivityInfo
import android.content.res.Configuration
import android.os.Bundle
import android.view.InputDevice
import android.view.KeyEvent
import android.view.MotionEvent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.FlutterView
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        letTabletsTurn(resources.configuration)
    }

    // Auch ein Klapphandy, das gerade auf- oder zugeklappt wird.
    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        letTabletsTurn(newConfig)
    }

    // P143: Handys bleiben hochkant, wie im Manifest. Tablets drehen sich, auch
    // vor Android 16, das die Sperre dort von selbst übergeht. Dieselbe Grenze
    // wie bigScreenFrom in lib/core/theme/big_screen.dart.
    private fun letTabletsTurn(configuration: Configuration) {
        requestedOrientation =
            if (configuration.smallestScreenWidthDp >= 600) {
                ActivityInfo.SCREEN_ORIENTATION_FULL_USER
            } else {
                ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
            }
    }

    // E-875: Die WebView der Figur bleibt auch in anderen Tabs im Fenster liegen
    // und verschluckt dort das Mausrad. Flutter bekommt es deshalb direkt.
    // Finger und Mausklicks gehen ihren alten Weg.
    override fun dispatchGenericMotionEvent(event: MotionEvent): Boolean {
        val isWheel =
            event.actionMasked == MotionEvent.ACTION_SCROLL &&
                event.isFromSource(InputDevice.SOURCE_CLASS_POINTER)
        val flutter = if (isWheel) findViewById<FlutterView>(FLUTTER_VIEW_ID) else null
        return flutter?.onGenericMotionEvent(event) == true ||
            super.dispatchGenericMotionEvent(event)
    }

    // E-1010: Solange nur getippt und gewischt wird, hat im Fenster nichts den
    // Fokus, und Android wirft Esc dann weg. Erst Tab oder ein Textfeld gab ihn
    // Flutter. Jetzt genügt die erste Taste.
    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (currentFocus == null) {
            findViewById<FlutterView>(FLUTTER_VIEW_ID)?.requestFocus()
        }
        return super.dispatchKeyEvent(event)
    }

    // P64: die IANA-Zone des Geräts für den Daily-Tag des Servers
    // (lib/services/time_zone/platform_time_zone.dart).
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fact/time_zone")
            .setMethodCallHandler { call, result ->
                if (call.method == "current") {
                    result.success(TimeZone.getDefault().id)
                } else {
                    result.notImplemented()
                }
            }
    }
}
