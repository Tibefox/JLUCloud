import 'package:flutter/material.dart';

import '../data/app_controller.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class ExamsScreen extends StatelessWidget {
  const ExamsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final upcoming = controller.upcomingExams;
    final finished = controller.exams.where((e) => e.finished).toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                const Text(
                  '考试安排',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                ),
                const Spacer(),
                SemesterPicker(
                  semesters: controller.semesters,
                  selected: controller.currentSemester,
                  onChanged: controller.selectSemester,
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                if (upcoming.isEmpty)
                  const EmptyState(text: '当前学期暂无待考安排')
                else ...[
                  _sectionTitle(context, '待考 ${upcoming.length} 场'),
                  for (final e in upcoming) _examCard(context, e),
                ],
                if (finished.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _sectionTitle(context, '已结束 ${finished.length} 场'),
                  for (final e in finished)
                    _examCard(context, e, finished: true),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _examCard(BuildContext context, Exam e, {bool finished = false}) {
    final scheme = Theme.of(context).colorScheme;
    final color = finished ? scheme.outline : AppTheme.accent;
    final diff = e.date.difference(DateTime.now());
    final days = diff.inDays;
    final hours = diff.inHours % 24;
    final minutes = diff.inMinutes % 60;
    final details = [
      if (e.location.isNotEmpty) e.location,
      if (e.seat.isNotEmpty) '座位 ${e.seat}',
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 6,
                height: 58,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e.courseName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${_formatDate(e.date)}  ${e.time}',
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    if (details.isNotEmpty)
                      Text(
                        details,
                        style: TextStyle(fontSize: 12, color: scheme.outline),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (finished)
                    Text(
                      '已结束',
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.outline,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  else ...[
                    Text(
                      '$days天$hours时$minutes分',
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      '剩余',
                      style: TextStyle(fontSize: 11, color: scheme.outline),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime d) => '${d.year}-${_p(d.month)}-${_p(d.day)}';

  String _p(int v) => v.toString().padLeft(2, '0');
}
