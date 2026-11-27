import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CourseAppearance extends ChangeNotifier {
  static final instance = CourseAppearance();
  static const palette = <Color>[
    Color(0xff337db8),
    Color(0xffb95d40),
    Color(0xff198c80),
    Color(0xff8063ad),
    Color(0xffad761c),
    Color(0xff296984),
    Color(0xffbd4868),
    Color(0xff5761ae),
    Color(0xff39784c),
    Color(0xffa45089),
    Color(0xff476781),
    Color(0xff9d652d),
  ];
  final Map<String, int> _colors = {};
  Future<void>? _loading;
  String _key(String semester, String name) => jsonEncode([semester, name]);
  Future<void> load() => _loading ??= _load();
  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('jlu_course_colors');
      if (raw != null) {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        for (final entry in data.entries) {
          if (entry.value is int)
            _colors.putIfAbsent(entry.key, () => entry.value as int);
        }
      }
      notifyListeners();
    } catch (_) {}
  }

  Color color(String semester, String name) {
    final saved = _colors[_key(semester, name)];
    if (saved != null) return Color(saved);
    var hash = 0;
    for (final unit in name.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return palette[hash % palette.length];
  }

  Future<void> setColor(String semester, String name, Color color) async {
    await load();
    final next = Map<String, int>.of(_colors)
      ..[_key(semester, name)] = color.toARGB32();
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString('jlu_course_colors', jsonEncode(next))) {
      throw StateError('课程颜色保存失败');
    }
    _colors.clear();
    _colors.addAll(next);
    notifyListeners();
  }
}

String compactCourseLocation(String location) {
  final parts = location.trim().split(RegExp(r'\s+'));
  final kept = <String>[];
  for (var i = 0; i < parts.length; i++) {
    final part = parts[i];
    if (i + 1 < parts.length) {
      final next = parts[i + 1];
      if (next == part ||
          (next.startsWith(part) &&
              RegExp(r'^[-—－/]').hasMatch(next.substring(part.length)))) {
        continue;
      }
    }
    if (part.isNotEmpty) kept.add(part);
  }
  return kept.join(' ');
}

String sectionTime(Map<int, String> times, int section) {
  const fallback = {
    1: '08:00-08:45',
    2: '08:55-09:40',
    3: '10:00-10:45',
    4: '10:55-11:40',
    5: '13:30-14:15',
    6: '14:25-15:10',
    7: '15:30-16:15',
    8: '16:25-17:10',
    9: '18:20-19:05',
    10: '19:05-19:50',
    11: '20:00-20:45',
    12: '20:45-21:30',
  };
  return times[section] ?? fallback[section] ?? '';
}
