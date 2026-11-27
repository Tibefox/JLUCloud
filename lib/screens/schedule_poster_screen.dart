import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../data/app_controller.dart';
import '../services/course_appearance.dart';
import '../widgets/week_schedule_grid.dart';

class SchedulePosterScreen extends StatefulWidget {
  const SchedulePosterScreen({
    super.key,
    required this.controller,
    required this.week,
    required this.maxWeek,
  });
  final AppController controller;
  final int week, maxWeek;
  @override
  State<SchedulePosterScreen> createState() => _SchedulePosterScreenState();
}

class _SchedulePosterScreenState extends State<SchedulePosterScreen> {
  final _poster = GlobalKey();
  late int _week = widget.week.clamp(1, widget.maxWeek);
  int _style = 0;
  bool _busy = false;
  Future<void> _export(String operation) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          _poster.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) throw StateError('图片生成失败');
      await const MethodChannel('com.jlu.jlu_cloud/gallery').invokeMethod(
        operation,
        {
          'bytes': data.buffer.asUint8List(),
          'name': 'JLU课表-第$_week周-${DateTime.now().millisecondsSinceEpoch}.png',
        },
      );
      if (mounted && operation == 'save')
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('已保存到相册')));
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('图片操作失败，请重试')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final background = [
      const Color(0xfff4f7fc),
      const Color(0xffedf8f4),
      const Color(0xff152238),
    ][_style];
    final grid = [
      const Color(0xffe4ebf5),
      const Color(0xffd6eee5),
      const Color(0xff20334b),
    ][_style];
    final ink = _style == 2 ? Colors.white : const Color(0xff29394e);
    final monday = c.firstWeekDate()?.add(Duration(days: (_week - 1) * 7));
    final sunday = monday?.add(const Duration(days: 6));
    final items = c.schedule.where((x) => c.inWeek(x, _week)).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('课表海报'),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => _export('save'),
            child: const Text('保存'),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: CourseAppearance.instance,
        builder: (context, _) => SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: RepaintBoundary(
            key: _poster,
            child: MediaQuery.withNoTextScaling(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 4, 4, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.currentSemester?.label ?? '学期课表',
                            style: TextStyle(
                              color: ink.withValues(alpha: .7),
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Text(
                                '第 $_week 周',
                                style: TextStyle(
                                  color: ink,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 12),
                              if (monday != null && sunday != null)
                                Text(
                                  '${monday.month}/${monday.day}–${sunday.month}/${sunday.day}',
                                  style: TextStyle(
                                    color: ink.withValues(alpha: .7),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    WeekScheduleGrid(
                      key: ValueKey('poster-grid-$_style-$_week'),
                      items: items,
                      times: c.sectionTimes,
                      monday: monday,
                      colors: {
                        for (final item in items)
                          item.courseName: CourseAppearance.instance.color(
                            c.currentSemester?.id ?? '',
                            item.courseName,
                          ),
                      },
                      background: grid,
                      foreground: ink,
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: grid,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        '本周 ${items.map((x) => x.courseName).toSet().length} 门课 · ${items.length} 次课程 · ${items.fold<int>(0, (sum, x) => sum + x.span)} 小节',
                        style: TextStyle(
                          color: ink,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'JLU 云教务',
                      style: TextStyle(
                        color: ink.withValues(alpha: .6),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('极简')),
                  ButtonSegment(value: 1, label: Text('薄荷')),
                  ButtonSegment(value: 2, label: Text('夜空')),
                ],
                selected: {_style},
                onSelectionChanged: _busy
                    ? null
                    : (values) => setState(() => _style = values.first),
              ),
              Row(
                children: [
                  const Text('周次'),
                  Expanded(
                    child: Slider(
                      value: _week.toDouble(),
                      min: 1,
                      max: widget.maxWeek.toDouble(),
                      divisions: widget.maxWeek - 1,
                      label: '第$_week周',
                      onChanged: _busy
                          ? null
                          : (value) => setState(() => _week = value.round()),
                    ),
                  ),
                  Text('第$_week周'),
                ],
              ),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _busy ? null : () => _export('share'),
                  icon: const Icon(Icons.ios_share),
                  label: Text(_busy ? '正在生成…' : '分享课表海报'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
