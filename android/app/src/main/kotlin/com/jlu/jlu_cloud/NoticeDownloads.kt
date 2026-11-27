package com.jlu.jlu_cloud

import android.Manifest
import android.app.DownloadManager
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.webkit.CookieManager
import android.webkit.MimeTypeMap
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

class NoticeDownloads(private val activity: MainActivity) {
    private val manager = activity.getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
    private var pending: Pair<MethodCall, MethodChannel.Result>? = null
    private val permissionRequest = 9412

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "download" -> {
                    if (Build.VERSION.SDK_INT < 29 && ContextCompat.checkSelfPermission(
                            activity, Manifest.permission.WRITE_EXTERNAL_STORAGE
                        ) != PackageManager.PERMISSION_GRANTED
                    ) {
                        if (pending != null) {
                            result.error("BUSY", "请先完成下载权限确认", null)
                            return
                        }
                        pending = call to result
                        ActivityCompat.requestPermissions(activity,
                            arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE), permissionRequest)
                    } else {
                        enqueue(call, result)
                    }
                }
                "status" -> result.success(status(call.argument<Number>("id")!!.toLong()))
                "open", "share" -> {
                    val id = call.argument<Number>("id")!!.toLong()
                    val uri = manager.getUriForDownloadedFile(id)
                        ?: throw IllegalStateException("附件尚未下载完成或已经被移除")
                    val serverMime = manager.getMimeTypeForDownloadedFile(id)
                    val mime = serverMime?.takeUnless { it == "application/octet-stream" || it == "application/x-download" }
                        ?: MimeTypeMap.getSingleton().getMimeTypeFromExtension(
                            call.argument<String>("name")?.substringAfterLast('.')?.lowercase())
                        ?: "application/octet-stream"
                    val intent = if (call.method == "share") {
                        Intent(Intent.ACTION_SEND).apply {
                            type = mime
                            putExtra(Intent.EXTRA_STREAM, uri)
                        }
                    } else {
                        Intent(Intent.ACTION_VIEW).apply { setDataAndType(uri, mime) }
                    }
                    intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    intent.clipData = ClipData.newUri(activity.contentResolver, "通知附件", uri)
                    activity.startActivity(Intent.createChooser(intent,
                        if (call.method == "share") "分享附件" else "打开附件"))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (error: Exception) {
            result.error("DOWNLOAD_ERROR", error.message ?: "附件操作失败", null)
        }
    }

    fun permissionResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode != permissionRequest) return
        val request = pending ?: return
        pending = null
        if (grantResults.firstOrNull() != PackageManager.PERMISSION_GRANTED) {
            request.second.error("PERMISSION", "需要存储权限才能保存到下载目录", null)
            return
        }
        try { enqueue(request.first, request.second) }
        catch (error: Exception) {
            request.second.error("DOWNLOAD_ERROR", error.message ?: "下载失败", null)
        }
    }

    private fun enqueue(call: MethodCall, result: MethodChannel.Result) {
        val uri = Uri.parse(call.argument<String>("url") ?: "")
        require(uri.scheme == "https" && uri.host == "oa.jlu.edu.cn") { "无效的学校附件地址" }
        val rawName = call.argument<String>("name") ?: "通知附件"
        val safeName = rawName.replace(Regex("[\\\\/:*?\"<>|\\p{Cntrl}]"), "_")
            .trim().trim('.').ifBlank { "通知附件" }
        val extension = safeName.substringAfterLast('.', "").take(16)
        val stem = (if (extension.isNotEmpty()) safeName.substringBeforeLast('.') else safeName).take(120)
        val used = mutableSetOf<String>()
        manager.query(DownloadManager.Query())?.use { cursor ->
            while (cursor.moveToNext()) {
                used.add(cursor.getString(cursor.getColumnIndexOrThrow(DownloadManager.COLUMN_TITLE)))
            }
        }
        val directory = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
        var index = 0
        var name: String
        do {
            name = stem + (if (index == 0) "" else "($index)") +
                (if (extension.isEmpty()) "" else ".$extension")
            index++
        } while (name in used || File(directory, name).exists())
        val request = DownloadManager.Request(uri)
            .setTitle(name)
            .setDescription("吉林大学校内通知附件")
            .setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED)
            .setDestinationInExternalPublicDir(Environment.DIRECTORY_DOWNLOADS, name)
        CookieManager.getInstance().getCookie(uri.toString())?.takeIf { it.isNotBlank() }?.let {
            request.addRequestHeader("Cookie", it)
        }
        call.argument<String>("userAgent")?.takeIf { it.isNotBlank() }?.let {
            request.addRequestHeader("User-Agent", it)
        }
        call.argument<String>("referer")?.let {
            if (Uri.parse(it).host == uri.host) request.addRequestHeader("Referer", it)
        }
        result.success(mapOf("id" to manager.enqueue(request), "name" to name))
    }

    private fun status(id: Long): Map<String, Any?> {
        manager.query(DownloadManager.Query().setFilterById(id))?.use { cursor ->
            if (cursor.moveToFirst()) {
                val status = cursor.getInt(cursor.getColumnIndexOrThrow(DownloadManager.COLUMN_STATUS))
                val mime = cursor.getString(cursor.getColumnIndexOrThrow(DownloadManager.COLUMN_MEDIA_TYPE))
                if (status == DownloadManager.STATUS_SUCCESSFUL && mime?.startsWith("text/html") == true) {
                    manager.remove(id)
                    return mapOf("state" to "failed", "message" to "学校返回了网页，请在原网页确认登录后重试")
                }
                val reason = cursor.getInt(cursor.getColumnIndexOrThrow(DownloadManager.COLUMN_REASON))
                return mapOf(
                    "state" to when (status) {
                        DownloadManager.STATUS_SUCCESSFUL -> "complete"
                        DownloadManager.STATUS_FAILED -> "failed"
                        DownloadManager.STATUS_PAUSED -> "paused"
                        else -> "running"
                    },
                    "received" to cursor.getLong(cursor.getColumnIndexOrThrow(DownloadManager.COLUMN_BYTES_DOWNLOADED_SO_FAR)),
                    "total" to cursor.getLong(cursor.getColumnIndexOrThrow(DownloadManager.COLUMN_TOTAL_SIZE_BYTES)),
                    "message" to when (reason) {
                        DownloadManager.ERROR_INSUFFICIENT_SPACE -> "存储空间不足"
                        DownloadManager.ERROR_FILE_ALREADY_EXISTS -> "文件名已被占用，请重试"
                        401, 403 -> "附件需要登录，请在原网页确认登录后重试"
                        else -> "下载失败，请检查网络后重试"
                    }
                )
            }
        }
        return mapOf("state" to "failed", "message" to "下载记录已被移除")
    }
}
