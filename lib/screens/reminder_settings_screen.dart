import 'package:flutter/material.dart';

import '../services/reminders.dart';

class ReminderSettingsScreen extends StatefulWidget {
  const ReminderSettingsScreen({super.key});
  @override
  State<ReminderSettingsScreen> createState() => _ReminderSettingsScreenState();
}

class _ReminderSettingsScreenState extends State<ReminderSettingsScreen>
    with WidgetsBindingObserver {
  final r = Reminders.instance;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    r.refreshAccess();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      r.refreshAccess();
      r.reschedule();
    }
  }

  Future<void> change(VoidCallback action, {bool enabling = false}) async {
    if (busy) return;
    final before = ReminderSettings.fromJson(r.settings.toJson());
    setState(() => busy = true);
    try {
      if (enabling && !r.permission && !await r.requestAccess()) {
        if (mounted)
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('系统未允许通知，请先开启通知权限')));
        return;
      }
      action();
      await r.save();
    } catch (_) {
      r.settings = before;
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('设置未保存，请重试')));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget toggle(
    String title,
    String description,
    bool value,
    void Function(bool) set,
  ) => SwitchListTile(
    title: Text(title),
    subtitle: Text(description),
    value: value,
    onChanged: busy ? null : (v) => change(() => set(v), enabling: v),
  );
  Widget lead(
    String title,
    int value,
    List<int> values,
    void Function(int) set,
  ) => ListTile(
    title: Text(title),
    trailing: DropdownButton<int>(
      value: value,
      items: ({...values, value}.toList()..sort())
          .map(
            (v) => DropdownMenuItem(
              value: v,
              child: Text(v == 0 ? '开始时' : '提前 $v 分钟'),
            ),
          )
          .toList(),
      onChanged: busy
          ? null
          : (v) {
              if (v != null) change(() => set(v));
            },
    ),
  );
  Widget time(String title, int value, void Function(int) set) => ListTile(
    title: Text(title),
    trailing: Text('${clockText(value)}  ›'),
    onTap: busy
        ? null
        : () async {
            final t = await showTimePicker(
              context: context,
              helpText: '选择提醒时间',
              cancelText: '取消',
              confirmText: '确定',
              hourLabelText: '时',
              minuteLabelText: '分',
              initialTime: TimeOfDay(hour: value ~/ 60, minute: value % 60),
            );
            if (t != null && mounted)
              await change(() => set(t.hour * 60 + t.minute));
          },
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('通知提醒')),
    body: ListenableBuilder(
      listenable: r,
      builder: (context, _) {
        final s = r.settings;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const Text('默认关闭，按需开启。提醒使用本地已保存的数据；刷新数据后会更新安排。'),
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(
                      r.permission
                          ? Icons.notifications_active_outlined
                          : Icons.notifications_off_outlined,
                    ),
                    title: Text(r.permission ? '系统通知已开启' : '系统通知未开启'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => r.systemSettings(false),
                  ),
                  ListTile(
                    leading: const Icon(Icons.alarm),
                    title: Text(r.exact ? '准时提醒已允许' : '准时提醒未允许'),
                    subtitle: Text(
                      r.exact ? '系统省电或强制停止仍可能影响提醒' : '提醒可能延迟，点击进入系统设置允许准时提醒',
                    ),
                    onTap: () => r.systemSettings(true),
                  ),
                ],
              ),
            ),
            Card(
              child: Column(
                children: [
                  toggle('上课提醒', '课程名、时间与教室', s.classes, (v) => s.classes = v),
                  if (s.classes)
                    lead('提醒时间', s.classMinutes, [
                      0,
                      5,
                      10,
                      15,
                      20,
                      30,
                      45,
                      60,
                      90,
                      120,
                      180,
                    ], (v) => s.classMinutes = v),
                ],
              ),
            ),
            Card(
              child: Column(
                children: [
                  toggle('考试提醒', '考试时间、地点与座位', s.exams, (v) => s.exams = v),
                  if (s.exams)
                    lead('提醒时间', s.examMinutes, [
                      0,
                      15,
                      30,
                      60,
                      90,
                      120,
                      180,
                      360,
                      720,
                      1440,
                    ], (v) => s.examMinutes = v),
                ],
              ),
            ),
            Card(
              child: Column(
                children: [
                  toggle(
                    '明日课程',
                    '汇总明天的课程；无课时不提醒',
                    s.tomorrow,
                    (v) => s.tomorrow = v,
                  ),
                  if (s.tomorrow)
                    time(
                      '每天提醒时间',
                      s.tomorrowMinute,
                      (v) => s.tomorrowMinute = v,
                    ),
                ],
              ),
            ),
            Card(
              child: Column(
                children: [
                  toggle(
                    '数据刷新提醒',
                    '超过设定天数未成功刷新，每轮只提醒一次',
                    s.stale,
                    (v) => s.stale = v,
                  ),
                  if (s.stale)
                    ListTile(
                      title: const Text('未刷新天数'),
                      trailing: DropdownButton<int>(
                        value: s.staleDays,
                        items: [
                          for (var d = 1; d <= 14; d++)
                            DropdownMenuItem(value: d, child: Text('$d 天')),
                        ],
                        onChanged: busy
                            ? null
                            : (v) {
                                if (v != null) change(() => s.staleDays = v);
                              },
                      ),
                    ),
                  toggle(
                    '版本更新提醒',
                    '检查到新版后，每个版本提醒一次；不在后台联网检查',
                    s.updates,
                    (v) => s.updates = v,
                  ),
                  if (s.stale || s.updates)
                    time('数据／版本提醒时间', s.adminMinute, (v) => s.adminMinute = v),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(r.error ?? '已安排 ${r.scheduled} 条提醒。未来 180 天内的已保存课程与考试会自动安排。'),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.notification_add_outlined),
              label: const Text('发送测试通知'),
              onPressed: busy || !r.permission
                  ? null
                  : () async {
                      try {
                        await r.test();
                      } catch (_) {
                        if (context.mounted)
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('测试通知失败，请检查系统权限')),
                          );
                      }
                    },
            ),
          ],
        );
      },
    ),
  );
}
