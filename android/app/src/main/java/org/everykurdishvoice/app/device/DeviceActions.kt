package org.everykurdishvoice.app.device

import android.app.Activity
import android.content.Context
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.os.BatteryManager
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.everykurdishvoice.core.answers.QuickAnswer
import java.lang.ref.WeakReference

/** Torch, screen brightness and battery for the fixed answers. Each returns a Kurdish sentence if it fails. */
class DeviceActions(private val context: Context) {
    /** Set by the visible activity; brightness belongs to a window, so it only works with the app open. */
    var activity: WeakReference<Activity>? = null

    fun torch(on: Boolean, kurmanji: Boolean): String? = try {
        val cameras = context.getSystemService(CameraManager::class.java)
        val id = cameras.cameraIdList.first { cameras.getCameraCharacteristics(it).get(CameraCharacteristics.FLASH_INFO_AVAILABLE) == true }
        cameras.setTorchMode(id, on)
        null
    } catch (e: Exception) {
        QuickAnswer.torchFailed(kurmanji)
    }

    suspend fun brightness(up: Boolean, kurmanji: Boolean): String? = withContext(Dispatchers.Main) {
        val window = activity?.get()?.window ?: return@withContext QuickAnswer.brightnessFailed(kurmanji)
        val attributes = window.attributes
        val current = if (attributes.screenBrightness < 0) 0.5f else attributes.screenBrightness
        attributes.screenBrightness = QuickAnswer.nextBrightness(current.toDouble(), up).toFloat()
        window.attributes = attributes
        null
    }

    fun battery(): Int? = context.getSystemService(BatteryManager::class.java)
        .getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY).takeIf { it in 0..100 }
}
