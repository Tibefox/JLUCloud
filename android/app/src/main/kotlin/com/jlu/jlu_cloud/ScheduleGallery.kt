package com.jlu.jlu_cloud

import android.Manifest
import android.content.ContentValues
import android.content.Intent
import android.content.ClipData
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

class ScheduleGallery(private val activity: MainActivity) {
    private var pending: Pair<MethodCall, MethodChannel.Result>? = null
    fun handle(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "share") {
            try {
                val bytes = call.argument<ByteArray>("bytes") ?: error("图片为空")
                val folder = File(activity.cacheDir, "schedule_shares").apply { mkdirs() }
                val name = File(call.argument<String>("name") ?: "JLU课表.png").name
                val file = File(folder, name)
                file.writeBytes(bytes)
                val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.fileProvider", file)
                val intent = Intent(Intent.ACTION_SEND).apply {
                    type = "image/png"
                    putExtra(Intent.EXTRA_STREAM, uri)
                    clipData = ClipData.newUri(activity.contentResolver, "课表海报", uri)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
                activity.startActivity(Intent.createChooser(intent, "分享课表海报"))
                result.success(null)
            } catch (e: Exception) { result.error("SHARE_ERROR", e.message, null) }
            return
        }
        if (call.method != "save") { result.notImplemented(); return }
        if (Build.VERSION.SDK_INT < 29 && ContextCompat.checkSelfPermission(activity,
                Manifest.permission.WRITE_EXTERNAL_STORAGE) != PackageManager.PERMISSION_GRANTED) {
            if (pending != null) { result.error("BUSY", "正在等待权限", null); return }
            pending = call to result
            ActivityCompat.requestPermissions(activity, arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE), 9413)
        } else save(call, result)
    }
    fun permissionResult(code: Int, grants: IntArray) {
        if (code != 9413) return
        val request = pending ?: return
        pending = null
        if (grants.firstOrNull() == PackageManager.PERMISSION_GRANTED) save(request.first, request.second)
        else request.second.error("PERMISSION", "未获得相册存储权限", null)
    }
    private fun save(call: MethodCall, result: MethodChannel.Result) {
        try {
            val bytes = call.argument<ByteArray>("bytes") ?: error("图片为空")
            val name = call.argument<String>("name") ?: error("名称为空")
            if (Build.VERSION.SDK_INT >= 29) {
                val resolver = activity.contentResolver
                val values = ContentValues().apply {
                    put(MediaStore.Images.Media.DISPLAY_NAME, name)
                    put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                    put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/JLUCloud")
                    put(MediaStore.Images.Media.IS_PENDING, 1)
                }
                val uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values) ?: error("无法创建图片")
                try {
                    (resolver.openOutputStream(uri) ?: error("无法写入图片")).use { it.write(bytes) }
                    values.clear(); values.put(MediaStore.Images.Media.IS_PENDING, 0)
                    resolver.update(uri, values, null, null)
                } catch (e: Exception) { resolver.delete(uri, null, null); throw e }
            } else {
                val folder = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_PICTURES), "JLUCloud")
                if (!folder.exists() && !folder.mkdirs()) error("无法创建相册目录")
                val file = File(folder, name)
                file.writeBytes(bytes)
                MediaScannerConnection.scanFile(activity, arrayOf(file.absolutePath), arrayOf("image/png"), null)
            }
            result.success(null)
        } catch (e: Exception) { result.error("SAVE_ERROR", e.message, null) }
    }
}
