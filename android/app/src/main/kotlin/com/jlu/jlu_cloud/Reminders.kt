package com.jlu.jlu_cloud

import android.Manifest
import android.app.*
import android.content.*
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.content.pm.PackageManager
import androidx.core.app.*
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Locale

class Reminders(private val activity: MainActivity) {
    private var pending: MethodChannel.Result? = null
    fun handle(call: MethodCall, result: MethodChannel.Result) {
        try {
            when(call.method) {
                "status" -> result.success(mapOf("permission" to allowed(activity), "exact" to precise(activity)))
                "request" -> {
                    channels(activity)
                    if(Build.VERSION.SDK_INT >= 33 && ContextCompat.checkSelfPermission(activity, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                        if(pending != null) { result.error("BUSY", "权限请求处理中", null); return }
                        pending = result
                        ActivityCompat.requestPermissions(activity, arrayOf(Manifest.permission.POST_NOTIFICATIONS), 9414)
                    } else result.success(allowed(activity))
                }
                "replace" -> {
                    val events = call.argument<String>("events") ?: "[]"
                    JSONArray(events)
                    prefs(activity).edit().putString("events", events).apply()
                    if(JSONArray(events).length()==0) NotificationManagerCompat.from(activity).cancelAll()
                    result.success(mapOf("count" to schedule(activity)))
                }
                "test" -> { if(!allowed(activity)) error("系统通知未开启"); show(activity, JSONObject().put("key","test").put("title","提醒测试").put("body","通知已开启，课程与考试提醒将按设置发送。").put("kind","test")); result.success(null) }
                "tap" -> result.success(activity.intent.getStringExtra("reminderKind"))
                "exactSettings" -> { if(Build.VERSION.SDK_INT>=31) activity.startActivity(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:${activity.packageName}"))); result.success(null) }
                "notificationSettings" -> { activity.startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE,activity.packageName)); result.success(null) }
                else -> result.notImplemented()
            }
        } catch(e: Exception) { result.error("REMINDERS",e.message,null) }
    }
    fun permissionResult(code: Int) {
        if(code!=9414) return
        pending?.success(allowed(activity)); pending=null
    }
    companion object {
        private const val CHANNEL="jlu_reminders"
        fun prefs(c:Context)=c.getSharedPreferences("jlu_native_reminders",Context.MODE_PRIVATE)
        fun allowed(c:Context)=NotificationManagerCompat.from(c).areNotificationsEnabled() &&
            (Build.VERSION.SDK_INT<33 || ContextCompat.checkSelfPermission(c,Manifest.permission.POST_NOTIFICATIONS)==PackageManager.PERMISSION_GRANTED)
        fun precise(c:Context)=Build.VERSION.SDK_INT<31 || (c.getSystemService(Context.ALARM_SERVICE) as AlarmManager).canScheduleExactAlarms()
        fun channels(c:Context) {
            if(Build.VERSION.SDK_INT>=26) {
                val manager=c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                manager.createNotificationChannel(NotificationChannel(CHANNEL,"课程与教务提醒",NotificationManager.IMPORTANCE_DEFAULT).apply { description="用户开启的课程、考试、明日课程及数据版本提醒" })
            }
        }
        private fun alarm(c:Context)=PendingIntent.getBroadcast(c,9414,Intent(c,ReminderAlarmReceiver::class.java),PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        fun at(e:JSONObject):Long = try {
            SimpleDateFormat("yyyy-MM-dd HH:mm",Locale.US).apply { isLenient=false }.parse(e.getString("wall"))!!.time
        } catch(_:Exception) { e.optLong("at") }
        fun schedule(c:Context):Int {
            val manager=c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent=alarm(c); manager.cancel(intent)
            if(!allowed(c)) return 0
            val list=JSONArray(prefs(c).getString("events","[]"))
            val fired=prefs(c).getStringSet("fired",emptySet()) ?: emptySet()
            val now=System.currentTimeMillis()
            var next=Long.MAX_VALUE; var count=0
            for(i in 0 until list.length()) {
                val e=list.getJSONObject(i); val time=at(e)
                if(time>now && !fired.contains(e.getString("key"))) { next=minOf(next,time); count++ }
            }
            if(next!=Long.MAX_VALUE) {
                if(precise(c)) manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,next,intent)
                else manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,next,intent)
            }
            return count
        }
        fun deliver(c:Context) {
            val p=prefs(c); val list=JSONArray(p.getString("events","[]"))
            val fired=(p.getStringSet("fired",emptySet()) ?: emptySet()).toMutableSet()
            val now=System.currentTimeMillis()
            for(i in 0 until list.length()) {
                val e=list.getJSONObject(i); val time=at(e); val key=e.getString("key")
                if(time<=now+1000 && !fired.contains(key)) {
                    if(now-time<=6*60*60*1000 && allowed(c)) show(c,e)
                    fired.add(key)
                }
            }
            p.edit().putStringSet("fired",fired).apply()
            schedule(c)
        }
        fun show(c:Context,e:JSONObject) {
            if(!allowed(c)) return
            channels(c)
            val id=e.getString("key").hashCode() and 0x7fffffff
            val tap=PendingIntent.getActivity(c,id,Intent(c,MainActivity::class.java).putExtra("reminderKind",e.optString("kind")).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP),PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            val notice=NotificationCompat.Builder(c,CHANNEL).setSmallIcon(R.drawable.ic_notification)
                .setContentTitle(e.optString("title")).setContentText(e.optString("body"))
                .setStyle(NotificationCompat.BigTextStyle().bigText(e.optString("body")))
                .setContentIntent(tap).setAutoCancel(true).setVisibility(NotificationCompat.VISIBILITY_PUBLIC).build()
            NotificationManagerCompat.from(c).notify(id,notice)
        }
    }
}

class ReminderAlarmReceiver: BroadcastReceiver() {
    override fun onReceive(context:Context,intent:Intent) { try { Reminders.deliver(context) } catch(_:Exception) {} }
}
class ReminderRestoreReceiver: BroadcastReceiver() {
    override fun onReceive(context:Context,intent:Intent) { try { Reminders.schedule(context) } catch(_:Exception) {} }
}
