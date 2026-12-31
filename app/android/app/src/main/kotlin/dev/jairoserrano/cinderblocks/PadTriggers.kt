package dev.jairoserrano.cinderblocks

import android.util.Log
import android.view.InputDevice
import android.view.KeyEvent
import android.view.MotionEvent

/**
 * Muchos mandos genéricos ("Generic X-Box pad") no están en la lista de Android, que entonces entrega sus gatillos en los
 * ejes Z y RZ, los de la palanca derecha en los demás mandos: al apretarlos giraba la cámara y no se podía construir.
 * Aquí se convierten en pulsaciones de L2 y R2 y se borran de esos ejes.
 */
class PadTriggers(private val send: (KeyEvent) -> Unit) {
    private class Trigger(val axis: Int, val key: Int) {
        val down = mutableSetOf<Int>()
    }

    private val triggers = listOf(
        Trigger(MotionEvent.AXIS_Z, KeyEvent.KEYCODE_BUTTON_L2),
        Trigger(MotionEvent.AXIS_RZ, KeyEvent.KEYCODE_BUTTON_R2),
    )
    private val affected = mutableMapOf<String, Boolean>()

    /** El evento que debe seguir su camino: el mismo si el mando es de los normales. */
    fun translate(event: MotionEvent): MotionEvent {
        val device = event.device ?: return event
        if (event.source and InputDevice.SOURCE_JOYSTICK != InputDevice.SOURCE_JOYSTICK || !affected.getOrPut(device.descriptor) { swapped(device) }) return event
        for (t in triggers) {
            val range = device.getMotionRange(t.axis, InputDevice.SOURCE_JOYSTICK) ?: continue
            val pull = (event.getAxisValue(t.axis) - range.min) / range.range
            val was = event.deviceId in t.down
            val now = pull > if (was) 0.35f else 0.5f
            if (now == was) continue
            if (now) t.down += event.deviceId else t.down -= event.deviceId
            val action = if (now) KeyEvent.ACTION_DOWN else KeyEvent.ACTION_UP
            send(KeyEvent(event.eventTime, event.eventTime, action, t.key, 0, 0, event.deviceId, 0, 0, InputDevice.SOURCE_GAMEPAD))
        }
        val pointer = arrayOf(MotionEvent.PointerProperties().also { event.getPointerProperties(0, it) })
        val at = arrayOf(MotionEvent.PointerCoords().also { event.getPointerCoords(0, it) })
        for (t in triggers) at[0].setAxisValue(t.axis, 0f)
        return MotionEvent.obtain(
            event.downTime, event.eventTime, event.action, 1, pointer, at, event.metaState, event.buttonState,
            event.xPrecision, event.yPrecision, event.deviceId, event.edgeFlags, event.source, event.flags,
        )
    }

    /** Tiene otra palanca derecha (RX y RY), ningún eje de gatillo con nombre, y Z y RZ no tienen el juego en reposo de una palanca. */
    private fun swapped(device: InputDevice): Boolean {
        fun range(axis: Int) = device.getMotionRange(axis, InputDevice.SOURCE_JOYSTICK)
        val named = listOf(
            MotionEvent.AXIS_LTRIGGER, MotionEvent.AXIS_RTRIGGER, MotionEvent.AXIS_BRAKE, MotionEvent.AXIS_GAS, MotionEvent.AXIS_THROTTLE,
        )
        val z = range(MotionEvent.AXIS_Z)
        val rz = range(MotionEvent.AXIS_RZ)
        val rx = range(MotionEvent.AXIS_RX)
        val ry = range(MotionEvent.AXIS_RY)
        if (z == null || rz == null || rx == null || ry == null || named.any { range(it) != null }) return false
        val swapped = z.flat < rx.flat && rz.flat < ry.flat
        if (swapped) Log.i("Cinderblocks", "mando «${device.name}»: gatillos en Z y RZ, corregidos")
        return swapped
    }
}
