package dev.jairoserrano.cinderblocks

import android.app.UiModeManager
import android.content.res.Configuration
import android.hardware.input.InputManager
import android.os.Handler
import android.view.KeyEvent
import android.view.MotionEvent
import io.flutter.embedding.android.FlutterActivity
import org.flame_engine.gamepads_android.GamepadsCompatibleActivity

class MainActivity : FlutterActivity(), GamepadsCompatibleActivity {
    private var keyHandler: ((KeyEvent) -> Boolean)? = null
    private var motionHandler: ((MotionEvent) -> Boolean)? = null

    /** Avisa a Dart de que corre en una tele: cambia la calidad y los controles. */
    override fun getDartEntrypointArgs(): List<String> {
        val ui = getSystemService(UI_MODE_SERVICE) as UiModeManager
        return if (ui.currentModeType == Configuration.UI_MODE_TYPE_TELEVISION) listOf("tv") else emptyList()
    }

    // Los mandos de juego pasan primero por su complemento; el resto sigue su camino normal.
    override fun dispatchKeyEvent(event: KeyEvent): Boolean = keyHandler?.invoke(event) == true || super.dispatchKeyEvent(event)

    override fun dispatchGenericMotionEvent(event: MotionEvent): Boolean = motionHandler?.invoke(event) == true || super.dispatchGenericMotionEvent(event)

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
