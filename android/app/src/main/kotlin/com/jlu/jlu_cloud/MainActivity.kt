package com.jlu.jlu_cloud

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private lateinit var noticeDownloads: NoticeDownloads
    private lateinit var gallery: ScheduleGallery
    private lateinit var reminders: Reminders

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        noticeDownloads = NoticeDownloads(this)
        gallery = ScheduleGallery(this)
        reminders = Reminders(this)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.jlu.jlu_cloud/reminders").setMethodCallHandler(reminders::handle)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.jlu.jlu_cloud/gallery").setMethodCallHandler(gallery::handle)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,
            "com.jlu.jlu_cloud/notice_downloads").setMethodCallHandler(noticeDownloads::handle)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.jlu.jlu_cloud/updater"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "primaryAbi" -> result.success(Build.SUPPORTED_ABIS.firstOrNull() ?: "arm64-v8a")
                "installApk" -> {
                    val path = call.argument<String>("path")
                    if (path.isNullOrBlank()) {
                        result.error("INVALID_PATH", "安装包路径为空", null)
                    } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                        !packageManager.canRequestPackageInstalls()
                    ) {
                        startActivity(
                            Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:$packageName")
                            )
                        )
                        result.success("permission")
                    } else {
                        val apk = File(path)
                        val uri = FileProvider.getUriForFile(
                            this,
                            "$packageName.fileProvider",
                            apk
                        )
                        startActivity(
                            Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(uri, "application/vnd.android.package-archive")
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                        )
                        result.success("installer")
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (::noticeDownloads.isInitialized) noticeDownloads.permissionResult(requestCode, grantResults)
        if (::gallery.isInitialized) gallery.permissionResult(requestCode, grantResults)
        if (::reminders.isInitialized) reminders.permissionResult(requestCode)
    }
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        intent.getStringExtra("reminderKind")?.let { kind ->
            flutterEngine?.dartExecutor?.binaryMessenger?.let { messenger ->
                MethodChannel(messenger,"com.jlu.jlu_cloud/reminders").invokeMethod("tap",kind)
            }
        }
    }
}
