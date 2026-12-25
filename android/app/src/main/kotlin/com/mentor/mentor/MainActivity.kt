package com.mentor.mentor

import android.content.ContentValues
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {

    companion object {
        private const val CHANNEL = "com.mentor.mentor/notification_sound"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "saveNotificationSound" -> {
                    val path = call.argument<String>("path")
                    if (path.isNullOrBlank()) {
                        result.error("INVALID_PATH", "Sound file path is missing", null)
                    } else {
                        try {
                            result.success(saveNotificationSound(path))
                        } catch (error: Exception) {
                            result.error("SAVE_SOUND_FAILED", error.message, null)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun saveNotificationSound(sourcePath: String): String {
        val source = File(sourcePath)
        if (!source.exists() || !source.isFile) {
            throw IllegalArgumentException("Selected sound file cannot be found")
        }

        val resolver = contentResolver
        val fileName = "mentor_notification_${System.currentTimeMillis()}.mp3"

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
                put(MediaStore.MediaColumns.MIME_TYPE, "audio/mpeg")
                put(
                    MediaStore.MediaColumns.RELATIVE_PATH,
                    "${Environment.DIRECTORY_MUSIC}/MENTOR"
                )
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }

            val uri = resolver.insert(
                MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                values
            ) ?: throw IllegalStateException("Could not create sound file")

            try {
                resolver.openOutputStream(uri)?.use { output ->
                    source.inputStream().use { input ->
                        input.copyTo(output)
                    }
                } ?: throw IllegalStateException("Could not write sound file")

                val completed = ContentValues().apply {
                    put(MediaStore.MediaColumns.IS_PENDING, 0)
                }
                resolver.update(uri, completed, null, null)
                return uri.toString()
            } catch (error: Exception) {
                resolver.delete(uri, null, null)
                throw error
            }
        } else {
            val folder = File(
                Environment.getExternalStoragePublicDirectory(
                    Environment.DIRECTORY_MUSIC
                ),
                "MENTOR"
            )
            if (!folder.exists() && !folder.mkdirs()) {
                throw IllegalStateException("Could not create sound folder")
            }

            val destination = File(folder, fileName)
            source.copyTo(destination, overwrite = true)

            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DATA, destination.absolutePath)
                put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
                put(MediaStore.MediaColumns.MIME_TYPE, "audio/mpeg")
            }

            val uri = resolver.insert(
                MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                values
            ) ?: throw IllegalStateException("Could not register sound file")

            return uri.toString()
        }
    }
}
