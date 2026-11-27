import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jlu_cloud/data/jlu_parser.dart';

void main() {
  test('考试地点兼容 KSDD_DISPLAY 字段', () {
    final response = jsonEncode({
      'datas': {
        'cxxsksap': {
          'rows': [
            {
              'KCM': '测试课程',
              'KSRQ': '2026-06-30',
              'KSSJMS': '13:00-15:00',
              'KSDD_DISPLAY': '前卫南区逸夫楼101',
              'ZWH_DISPLAY': '12',
            },
          ],
        },
      },
    });

    final exams = JluParser.exams(response);

    expect(exams, hasLength(1));
    expect(exams.single.location, '前卫南区逸夫楼101');
    expect(exams.single.seat, '12');
  });
}
