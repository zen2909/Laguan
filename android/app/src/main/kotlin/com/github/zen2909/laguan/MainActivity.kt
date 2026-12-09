package com.github.zen2909.laguan

import android.Manifest
import android.app.Activity
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.net.Uri
import android.os.Build
import android.provider.DocumentsContract
import android.provider.MediaStore
import android.provider.Settings
import android.util.Size
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class MainActivity : AudioServiceActivity() {
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingFolderResult: MethodChannel.Result? = null

    private val audioPermission: String
        get() = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Manifest.permission.READ_MEDIA_AUDIO
        } else {
            Manifest.permission.READ_EXTERNAL_STORAGE
        }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasPermission" -> result.success(hasAudioPermission())
                    "requestPermission" -> requestPermission(result)
                    "openSettings" -> {
                        startActivity(
                            Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.fromParts("package", packageName, null),
                            ),
                        )
                        result.success(null)
                    }
                    "songs" -> {
                        if (!hasAudioPermission()) {
                            result.error("missing_permission", "Audio permission not granted", null)
                        } else {
                            result.success(querySongs())
                        }
                    }
                    "pickFolder" -> pickFolder(result)
                    "folder" -> result.success(folderPrefix())
                    "clearFolder" -> {
                        prefs().edit().remove(KEY_FOLDER).apply()
                        result.success(null)
                    }
                    "artwork" -> loadArtwork(call, result)
                    else -> result.notImplemented()
                }
            }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST_CODE) return
        val result = pendingPermissionResult ?: return
        pendingPermissionResult = null
        val granted = grantResults.isNotEmpty() &&
            grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        result.success(
            when {
                granted -> "granted"
                ActivityCompat.shouldShowRequestPermissionRationale(this, audioPermission) -> "denied"
                else -> "permanentlyDenied"
            },
        )
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != PICK_FOLDER_REQUEST) return
        val result = pendingFolderResult ?: return
        pendingFolderResult = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success("")
            return
        }
        try {
            contentResolver.takePersistableUriPermission(
                uri,
                Intent.FLAG_GRANT_READ_URI_PERMISSION,
            )
        } catch (error: SecurityException) {
            result.error("permission", error.message, null)
            return
        }
        val prefix = pathPrefixFor(uri)
        if (prefix == null) {
            result.success(null)
            return
        }
        prefs().edit().putString(KEY_FOLDER, prefix).apply()
        result.success(prefix)
    }

    private fun pickFolder(result: MethodChannel.Result) {
        if (pendingFolderResult != null) {
            result.error("busy", "A folder picker is already open", null)
            return
        }
        pendingFolderResult = result
        startActivityForResult(
            Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).addFlags(
                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
            ),
            PICK_FOLDER_REQUEST,
        )
    }

    // Only primary shared storage maps onto a MediaStore DATA prefix.
    // shortcut: SD cards and other volumes need a SAF tree walk to be indexed.
    private fun pathPrefixFor(treeUri: Uri): String? {
        val documentId = DocumentsContract.getTreeDocumentId(treeUri)
        val parts = documentId.split(':', limit = 2)
        if (parts.size != 2 || parts[0] != "primary") return null
        val relative = parts[1].trim('/')
        return if (relative.isEmpty()) "/storage/emulated/0" else "/storage/emulated/0/$relative"
    }

    private fun prefs() = getSharedPreferences("laguan", Context.MODE_PRIVATE)

    private fun folderPrefix(): String? = prefs().getString(KEY_FOLDER, null)

    private fun loadArtwork(call: MethodCall, result: MethodChannel.Result) {
        val id = call.argument<String>("id")
        if (id == null) {
            result.success(null)
            return
        }
        val albumId = call.argument<String>("albumId")
        val size = call.argument<Int>("size") ?: 256
        val resolver = applicationContext.contentResolver
        // Decoding must stay off the UI thread.
        Thread {
            val bytes = try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    val song = ContentUris.withAppendedId(
                        MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                        id.toLong(),
                    )
                    val bitmap = resolver.loadThumbnail(song, Size(size, size), null)
                    ByteArrayOutputStream().use { out ->
                        bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
                        out.toByteArray()
                    }
                } else if (albumId != null) {
                    // shortcut: the albumart provider is empty on API 29+, so this
                    // branch only serves Android 8 and 9.
                    val art = ContentUris.withAppendedId(ALBUM_ART_URI, albumId.toLong())
                    resolver.openInputStream(art)?.use { it.readBytes() }
                } else {
                    null
                }
            } catch (error: Exception) {
                null
            }
            runOnUiThread { result.success(bytes) }
        }.start()
    }

    private fun hasAudioPermission(): Boolean =
        ContextCompat.checkSelfPermission(this, audioPermission) ==
            PackageManager.PERMISSION_GRANTED

    private fun requestPermission(result: MethodChannel.Result) {
        if (hasAudioPermission()) {
            result.success("granted")
            return
        }
        pendingPermissionResult = result
        ActivityCompat.requestPermissions(this, arrayOf(audioPermission), REQUEST_CODE)
    }

    private fun querySongs(): List<Map<String, Any>> {
        val projection = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.ALBUM_ID,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.YEAR,
            MediaStore.Audio.Media.TRACK,
            MediaStore.Audio.Media.DATA,
        )
        val songs = mutableListOf<Map<String, Any>>()
        var selection = "${MediaStore.Audio.Media.IS_MUSIC} != 0"
        val selectionArgs = mutableListOf<String>()
        folderPrefix()?.let { prefix ->
            selection += " AND ${MediaStore.Audio.Media.DATA} LIKE ?"
            selectionArgs.add("$prefix/%")
        }
        contentResolver.query(
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
            projection,
            selection,
            selectionArgs.toTypedArray(),
            "${MediaStore.Audio.Media.TITLE} COLLATE NOCASE ASC",
        )?.use { cursor ->
            val idColumn = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
            val titleColumn = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
            val artistColumn = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
            val albumColumn = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
            val albumIdColumn = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM_ID)
            val durationColumn = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
            val yearColumn = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.YEAR)
            val trackColumn = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.TRACK)
            val pathColumn = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DATA)
            while (cursor.moveToNext()) {
                val id = cursor.getLong(idColumn)
                songs.add(
                    mapOf(
                        "id" to id.toString(),
                        "title" to (cursor.getString(titleColumn) ?: ""),
                        "artist" to (cursor.getString(artistColumn) ?: ""),
                        "album" to (cursor.getString(albumColumn) ?: ""),
                        "albumId" to cursor.getLong(albumIdColumn).toString(),
                        "durationMs" to cursor.getLong(durationColumn),
                        "year" to cursor.getInt(yearColumn),
                        "track" to cursor.getInt(trackColumn),
                        "path" to (cursor.getString(pathColumn) ?: ""),
                        "uri" to ContentUris.withAppendedId(
                            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                            id,
                        ).toString(),
                    ),
                )
            }
        }
        return songs
    }

    private companion object {
        const val CHANNEL = "com.github.zen2909.laguan/media_store"
        const val REQUEST_CODE = 4301
        const val PICK_FOLDER_REQUEST = 4302
        const val KEY_FOLDER = "music_folder_path"
        val ALBUM_ART_URI: Uri = Uri.parse("content://media/external/audio/albumart")
    }
}
