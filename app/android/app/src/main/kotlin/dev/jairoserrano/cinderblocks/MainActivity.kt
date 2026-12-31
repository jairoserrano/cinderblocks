package dev.jairoserrano.cinderblocks

import android.app.UiModeManager
import android.content.res.Configuration
import android.hardware.input.InputManager
import android.net.wifi.WifiManager
import android.os.Handler
import android.view.KeyEvent
import android.view.MotionEvent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.flame_engine.gamepads_android.GamepadsCompatibleActivity

class MainActivity : FlutterActivity(), GamepadsCompatibleActivity {
    private var keyHandler: ((KeyEvent) -> Boolean)? = null
    private var motionHandler: ((MotionEvent) -> Boolean)? = null
    private val triggers = PadTriggers { keyHandler?.invoke(it) }

    private var ears: WifiManager.MulticastLock? = null

    /** Con la isla abierta, la Wi-Fi debe dejar pasar las preguntas que se hacen a toda la red. */
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cinderblocks/red").setMethodCallHandler { call, result ->
            if (call.method != "escuchar") return@setMethodCallHandler result.notImplemented()
            if (call.arguments == true) {
                if (ears == null) {
                    val wifi = applicationContext.getSystemService(WIFI_SERVICE) as? WifiManager
                    ears = wifi?.createMulticastLock("cinderblocks")?.apply { setReferenceCounted(false); acquire() }
                }
            } else {
                ears?.release()
                ears = null
            }
            result.success(null)
        }
    }

    override fun onDestroy() {
        ears?.release()
        ears = null
        super.onDestroy()
    }

    /** Avisa a Dart de que corre en una tele: cambia la calidad y los controles. */
    override fun getDartEntrypointArgs(): List<String> {
        val ui = getSystemService(UI_MODE_SERVICE) as UiModeManager
        return if (ui.currentModeType == Configuration.UI_MODE_TYPE_TELEVISION) listOf("tv") else emptyList()
    }

    // Los mandos de juego pasan primero por su complemento; el resto sigue su camino normal.
    override fun dispatchKeyEvent(event: KeyEvent): Boolean = keyHandler?.invoke(event) == true || super.dispatchKeyEvent(event)

    override fun dispatchGenericMotionEvent(event: MotionEvent): Boolean {
        val fixed = triggers.translate(event)
        val handled = motionHandler?.invoke(fixed) == true
        if (fixed !== event) fixed.recycle()
        return handled || super.dispatchGenericMotionEvent(event)
    }

    override fun registerInputDeviceListener(listener: InputManager.InputDeviceListener, handler: Handler?) {
        (getSystemService(INPUT_SERVICE) as InputManager).registerInputDeviceListener(listener, handler)
    }

    override fun registerKeyEventHandler(handler: (KeyEvent) -> Boolean) {
        keyHandler = handler
    }

    override fun registerMotionEventHandler(handler: (MotionEvent) -> Boolean) {
        motionHandler = handler
    }
}
