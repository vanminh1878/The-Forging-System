package vn.hvp.hvp_forging

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createPushChannel()
    }

    /**
     * Pushes arrive in this high importance channel (see the manifest), so Android pops them up with a
     * sound. Without it they land silently in Firebase's fallback channel. Creating it again is a no-op.
     */
    private fun createPushChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(
            getString(R.string.push_channel_id),
            getString(R.string.push_channel_name),
            NotificationManager.IMPORTANCE_HIGH,
        )
        channel.description = getString(R.string.push_channel_description)
        getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }
}
