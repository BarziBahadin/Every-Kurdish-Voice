package org.everykurdishvoice.app.commands

import android.Manifest
import android.annotation.SuppressLint
import android.content.ContentValues
import android.content.Context
import android.graphics.ImageFormat
import android.graphics.Rect
import android.graphics.SurfaceTexture
import android.hardware.camera2.CameraCaptureSession
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraDevice
import android.hardware.camera2.CameraManager
import android.hardware.camera2.CaptureFailure
import android.hardware.camera2.CaptureRequest
import android.media.ImageReader
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.HandlerThread
import android.provider.MediaStore
import android.util.Log
import android.util.Size
import android.view.Surface
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch
import org.everykurdishvoice.app.R
import org.everykurdishvoice.core.answers.QuickAnswer
import java.io.IOException
import kotlin.math.abs

/**
 * Our own small camera, so every word on it is Kurdish: a selfie, or a magnifier with a light. Plain Camera2, no library.
 * Ordinary photos open the phone's camera app. Everything with the camera runs on one thread, in order.
 * shortcut: for phones held upright; a tablet that is wide by nature would show the picture turned.
 */
class CameraSession(
    private val context: Context, private val selfie: Boolean, private val permissions: PermissionAsker, private val scope: CoroutineScope,
    /** The screen's words, in the interface language. */
    private val words: (Int) -> String,
    private val kurmanji: Boolean,
) {
    private val _note = MutableStateFlow("")
    /** What to tell the person. */
    val note: StateFlow<String> = _note

    private val manager = context.getSystemService(CameraManager::class.java)
    private val thread = HandlerThread("command-camera").apply { start() }
    private val handler = Handler(thread.looper)

    // Only touched on [handler].
    private var closed = false
    private var opening = false
    private var camera: CameraDevice? = null
    private var session: CameraCaptureSession? = null
    private var preview: Surface? = null
    private var photos: ImageReader? = null
    private var features: CameraCharacteristics? = null
    private var zoom = 1f
    private var light = false

    fun start(screen: SurfaceTexture) = onCamera { open(screen) }

    @SuppressLint("MissingPermission") // the command asked before showing this screen
    private fun open(screen: SurfaceTexture) {
        val facing = if (selfie) CameraCharacteristics.LENS_FACING_FRONT else CameraCharacteristics.LENS_FACING_BACK
        val id = manager.cameraIdList.firstOrNull { manager.getCameraCharacteristics(it)[CameraCharacteristics.LENS_FACING] == facing } ?: return broken()
        val features = manager.getCameraCharacteristics(id).also { features = it }
        val sizes = features[CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP] ?: return broken()
        val shown = sizes.getOutputSizes(SurfaceTexture::class.java).largest(1920) ?: return broken()
        val taken = sizes.getOutputSizes(ImageFormat.JPEG).largest(4100) ?: return broken()
        screen.setDefaultBufferSize(shown.width, shown.height)
        val preview = Surface(screen).also { preview = it }
        val photos = ImageReader.newInstance(taken.width, taken.height, ImageFormat.JPEG, 2).also { photos = it }
        photos.setOnImageAvailableListener({ reader ->
            val bytes = reader.acquireNextImage()?.use { image -> image.planes[0].buffer.let { ByteArray(it.remaining()).also(it::get) } }
            if (bytes != null) scope.launch(Dispatchers.IO) { save(bytes) }
        }, handler)
        opening = true
        manager.openCamera(id, object : CameraDevice.StateCallback() {
            override fun onOpened(device: CameraDevice) {
                opening = false
                if (closed) { // the screen went away meanwhile
                    device.close()
                    thread.quitSafely()
                    return
                }
                camera = device
                attempt { connect(device, listOf(preview, photos.surface)) }
            }
            override fun onDisconnected(device: CameraDevice) = lost(device)
            override fun onError(device: CameraDevice, error: Int) = lost(device)
        }, handler)
    }

    @Suppress("DEPRECATION") // the new way needs Android 9; this one works on all
    private fun connect(device: CameraDevice, surfaces: List<Surface>) = device.createCaptureSession(surfaces, object : CameraCaptureSession.StateCallback() {
        override fun onConfigured(ready: CameraCaptureSession) {
            if (closed) return
            session = ready
            attempt(::show)
        }
        override fun onConfigureFailed(failed: CameraCaptureSession) = broken()
    }, handler)

    private fun show() {
        val session = session ?: return
        session.setRepeatingRequest(request(CameraDevice.TEMPLATE_PREVIEW, preview ?: return), null, handler)
    }

    private fun request(template: Int, target: Surface): CaptureRequest = camera!!.createCaptureRequest(template).apply {
        addTarget(target)
        set(CaptureRequest.CONTROL_AF_MODE, CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_PICTURE)
        val whole = features?.get(CameraCharacteristics.SENSOR_INFO_ACTIVE_ARRAY_SIZE)
        if (whole != null && zoom > 1) {
            val width = (whole.width() / zoom).toInt()
            val height = (whole.height() / zoom).toInt()
            val left = (whole.width() - width) / 2
            val top = (whole.height() - height) / 2
            set(CaptureRequest.SCALER_CROP_REGION, Rect(left, top, left + width, top + height))
        }
        if (light) set(CaptureRequest.FLASH_MODE, CaptureRequest.FLASH_MODE_TORCH)
    }.build()

    fun zoom(factor: Float) = onCamera {
        zoom = factor.coerceIn(1f, features?.get(CameraCharacteristics.SCALER_AVAILABLE_MAX_DIGITAL_ZOOM)?.coerceAtLeast(1f) ?: factor)
        show()
    }

    fun toggleLight() = onCamera {
        if (features?.get(CameraCharacteristics.FLASH_INFO_AVAILABLE) != true) {
            _note.value = QuickAnswer.torchFailed(kurmanji)
        } else {
            light = !light
            show()
        }
    }

    fun takePhoto() = onCamera {
        val session = session ?: return@onCamera
        val still = camera!!.createCaptureRequest(CameraDevice.TEMPLATE_STILL_CAPTURE).apply {
            addTarget(photos!!.surface)
            set(CaptureRequest.JPEG_ORIENTATION, features?.get(CameraCharacteristics.SENSOR_ORIENTATION) ?: 0)
        }.build()
        session.capture(still, object : CameraCaptureSession.CaptureCallback() {
            override fun onCaptureFailed(session: CameraCaptureSession, request: CaptureRequest, failure: CaptureFailure) {
                _note.value = words(R.string.photo_not_taken)
            }
        }, handler)
    }

    /** Also turns the light off. */
    fun stop() {
        handler.post {
            closed = true
            camera?.close()
            photos?.close()
            preview?.release()
            if (!opening) thread.quitSafely() // else once Android hands over the camera, so it can be closed
        }
    }

    /** Into the phone's photos, where the family will look for it. */
    private suspend fun save(jpeg: ByteArray) {
        val old = Build.VERSION.SDK_INT < Build.VERSION_CODES.Q
        if (old && !permissions.ask(Manifest.permission.WRITE_EXTERNAL_STORAGE)) {
            _note.value = words(R.string.allow_photos)
            return
        }
        val resolver = context.contentResolver
        val details = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, "EKV_${System.currentTimeMillis()}.jpg")
            put(MediaStore.Images.Media.MIME_TYPE, "image/jpeg")
            if (!old) put(MediaStore.Images.Media.RELATIVE_PATH, Environment.DIRECTORY_DCIM + "/Camera")
        }
        _note.value = try {
            val file = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, details) ?: throw IOException("no place for the photo")
            try {
                (resolver.openOutputStream(file) ?: throw IOException("cannot write the photo")).use { it.write(jpeg) }
            } catch (e: IOException) {
                resolver.delete(file, null, null) // leave no empty picture behind
                throw e
            }
            words(R.string.photo_saved)
        } catch (e: Exception) {
            Log.w(TAG, "Photo not saved", e)
            words(R.string.photo_not_saved)
        }
    }

    private fun lost(device: CameraDevice) {
        opening = false
        device.close()
        if (closed) thread.quitSafely() else broken()
    }

    private fun broken() { _note.value = words(R.string.camera_broken) }

    private fun onCamera(work: () -> Unit) { handler.post { if (!closed) attempt(work) } }

    /** The camera can be taken away at any moment, by a call or another app. */
    private fun attempt(work: () -> Unit) = try {
        work()
    } catch (e: Exception) {
        Log.w(TAG, "Camera failed", e)
        if (camera == null) opening = false
        broken()
    }

    /** The largest 4:3 picture up to [side] wide: the shape of the sensor, so the preview shows exactly what is taken. */
    private fun Array<Size>?.largest(side: Int): Size? {
        val fitting = orEmpty().filter { it.width <= side }
        return fitting.filter { abs(it.width * 3 - it.height * 4) < 32 }.maxByOrNull { it.width } ?: fitting.maxByOrNull { it.width }
    }

    private companion object {
        const val TAG = "CameraSession"
    }
}
