package org.everykurdishvoice.app.ui

import android.app.Activity
import android.content.pm.ActivityInfo
import android.graphics.SurfaceTexture
import android.view.TextureView
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.FlashlightOn
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Slider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.lifecycle.compose.LifecycleStartEffect
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import org.everykurdishvoice.app.R
import org.everykurdishvoice.app.commands.CameraSession
import org.everykurdishvoice.app.container
import androidx.compose.material3.SliderDefaults

/** A selfie with one big white button, or a magnifier with zoom and light. */
@Composable
fun CommandCamera(selfie: Boolean, onClose: () -> Unit) {
    val context = LocalContext.current
    val activity = context as Activity
    var zoom by remember { mutableFloatStateOf(3f) }
    // Built again each time the screen comes back: Android takes the camera from an app in the background.
    var session by remember { mutableStateOf<CameraSession?>(null) }
    LifecycleStartEffect(selfie) {
        val opened = CameraSession(
            context.applicationContext, selfie, context.container.permissions, context.container.scope, context::getString, context.container.interfaceKurmanji(),
        )
        if (!selfie) opened.zoom(zoom)
        session = opened
        onStopOrDispose { opened.stop(); session = null }
    }
    DisposableEffect(activity) {
        activity.requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
        onDispose {
            if (!activity.isChangingConfigurations) activity.requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED
        }
    }

    Box(Modifier.fillMaxSize().background(Color.Black), contentAlignment = Alignment.Center) {
        session?.let { camera -> key(camera) { Preview(camera) } }
        Column(
            Modifier.fillMaxSize().safeDrawingPadding().padding(16.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(24.dp),
        ) {
            DarkButton(stringResource(R.string.close), Icons.Filled.Close, onClose, Modifier.align(Alignment.End))
            Spacer(Modifier.weight(1f))
            session?.let { camera ->
                val note by camera.note.collectAsStateWithLifecycle()
                if (note.isNotEmpty()) {
                    Text(
                        note, style = MaterialTheme.typography.headlineMedium, color = Color.White, textAlign = TextAlign.Center,
                        modifier = Modifier.background(Shade, RoundedCornerShape(16.dp)).padding(16.dp),
                    )
                }
                if (selfie) {
                    val label = stringResource(R.string.take_photo)
                    Box(
                        Modifier.padding(bottom = 24.dp).size(side(112)).clip(CircleShape).clickable(onClick = camera::takePhoto)
                            .semantics { contentDescription = label; role = Role.Button }
                            .border(4.dp, Color.White, CircleShape).padding(12.dp).background(Color.White, CircleShape),
                    )
                } else {
                    val label = stringResource(R.string.zoom)
                    Slider(
                        zoom, { zoom = it; camera.zoom(it) }, valueRange = 1f..8f,
                        colors = SliderDefaults.colors(thumbColor = Color.White, activeTrackColor = Color.White, inactiveTrackColor = Color.White.copy(alpha = 0.6f)),
                        modifier = Modifier.fillMaxWidth().background(Shade, CircleShape).padding(horizontal = 24.dp, vertical = 12.dp).heightIn(min = 60.dp)
                            .semantics { contentDescription = label },
                    )
                    DarkButton(stringResource(R.string.light), Icons.Filled.FlashlightOn, camera::toggleLight)
                }
            }
        }
    }
}

private val Shade = Color.Black.copy(alpha = 0.6f)

/** The phone turns the picture upright itself when the phone is held upright; its shape is then 3:4. */
@Composable
private fun Preview(camera: CameraSession) = AndroidView(
    factory = { context ->
        TextureView(context).apply {
            surfaceTextureListener = object : TextureView.SurfaceTextureListener {
                override fun onSurfaceTextureAvailable(surface: SurfaceTexture, width: Int, height: Int) { camera.start(surface) }
                override fun onSurfaceTextureSizeChanged(surface: SurfaceTexture, width: Int, height: Int) = Unit
                override fun onSurfaceTextureDestroyed(surface: SurfaceTexture) = true
                override fun onSurfaceTextureUpdated(surface: SurfaceTexture) = Unit
            }
        }
    },
    modifier = Modifier.fillMaxWidth().aspectRatio(3f / 4f),
)

@Composable
private fun DarkButton(text: String, icon: ImageVector, onClick: () -> Unit, modifier: Modifier = Modifier) {
    Button(
        onClick, modifier.heightIn(min = side(72)),
        colors = ButtonDefaults.buttonColors(containerColor = Shade, contentColor = Color.White),
    ) {
        Icon(icon, null, Modifier.size(part(32)))
        Spacer(Modifier.width(12.dp))
        Text(text, style = MaterialTheme.typography.titleLarge.onButton())
    }
}
