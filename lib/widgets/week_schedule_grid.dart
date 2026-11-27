import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/course_appearance.dart';

/// Fixed section geometry shared by the interactive grid and exported poster.
class WeekScheduleGrid extends StatelessWidget {
  const WeekScheduleGrid({
    super.key,
    required this.items,
    required this.times,
    required this.colors,
    this.monday,
    this.onCourseTap,
    this.background = const Color(0xffedf2f8),
    this.foreground = const Color(0xff29394e),
  });
  final List<ScheduleItem> items;
  final Map<int, String> times;
  final Map<String, Color> colors;
  final DateTime? monday;
  final ValueChanged<ScheduleItem>? onCourseTap;
  final Color background, foreground;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final gutter = width * .12;
      final dayWidth = (width - gutter) / 7;
      final rowHeight = dayWidth * 1.12 * 1.15;
      const header = 42.0;
      final courses = items
          .where(
            (x) =>
                x.weekday >= 1 &&
                x.weekday <= 7 &&
                x.startSection <= 12 &&
                x.endSection >= 1,
          )
          .toList();
      final lanes = <ScheduleItem, int>{};
      final counts = <ScheduleItem, int>{};
      // Assign a consistent lane width to each connected overlap group.
      for (var day = 1; day <= 7; day++) {
        final sorted = courses.where((x) => x.weekday == day).toList()
          ..sort((a, b) => a.startSection.compareTo(b.startSection));
        var group = <ScheduleItem>[];
        var ends = <int>[];
        var groupEnd = -1;
        void finish() {
          for (final item in group) {
            counts[item] = ends.length;
          }
          group = [];
          ends = [];
        }

        for (final item in sorted) {
          if (item.startSection > groupEnd && group.isNotEmpty) finish();
          var lane = ends.indexWhere((end) => end < item.startSection);
          if (lane < 0) {
            lane = ends.length;
            ends.add(item.endSection);
          } else {
            ends[lane] = item.endSection;
          }
          lanes[item] = lane;
          group.add(item);
          groupEnd = group.length == 1
              ? item.endSection
              : (groupEnd > item.endSection ? groupEnd : item.endSection);
        }
        if (group.isNotEmpty) finish();
      }
      final now = DateTime.now();
      return SizedBox(
        height: header + rowHeight * 12,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Stack(
            children: [
              for (var day = 1; day <= 7; day++)
                Positioned(
                  left: gutter + (day - 1) * dayWidth,
                  top: 0,
                  width: dayWidth,
                  height: header,
                  child: Builder(
                    builder: (_) {
                      final date = monday?.add(Duration(days: day - 1));
                      final today =
                          date != null &&
                          date.year == now.year &&
                          date.month == now.month &&
                          date.day == now.day;
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              ['一', '二', '三', '四', '五', '六', '日'][day - 1],
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: today
                                    ? const Color(0xff2786cb)
                                    : foreground,
                              ),
                            ),
                            if (date != null)
                              Text(
                                '${date.month}/${date.day}',
                                style: TextStyle(
                                  fontSize: 9,
                                  color: foreground.withValues(alpha: .7),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              for (var section = 1; section <= 12; section++) ...[
                Positioned(
                  left: gutter,
                  right: 0,
                  top: header + (section - 1) * rowHeight,
                  child: Container(
                    height: .5,
                    color: foreground.withValues(alpha: .06),
                  ),
                ),
                Positioned(
                  left: 0,
                  top: header + (section - 1) * rowHeight,
                  width: gutter,
                  height: rowHeight,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$section',
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: foreground,
                            ),
                          ),
                          for (final time in sectionTime(
                            times,
                            section,
                          ).split('-'))
                            Text(
                              time,
                              maxLines: 1,
                              softWrap: false,
                              textScaler: TextScaler.noScaling,
                              style: TextStyle(
                                fontSize: 8,
                                height: 1.2,
                                color: foreground.withValues(alpha: .75),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              for (final item in courses)
                Positioned(
                  left:
                      gutter +
                      (item.weekday - 1) * dayWidth +
                      lanes[item]! * dayWidth / counts[item]! +
                      1.5,
                  top:
                      header +
                      (item.startSection.clamp(1, 12) - 1) * rowHeight +
                      2,
                  width: dayWidth / counts[item]! - 3,
                  height:
                      (item.endSection.clamp(1, 12) -
                              item.startSection.clamp(1, 12) +
                              1) *
                          rowHeight -
                      4,
                  child: Material(
                    color:
                        colors[item.courseName] ??
                        CourseAppearance.palette.first,
                    borderRadius: BorderRadius.circular(8),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: onCourseTap == null
                          ? null
                          : () => onCourseTap!(item),
                      child: Container(
                        key: ValueKey(
                          'grid-${item.courseName}-${item.weekday}-${item.startSection}',
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: item.conflict
                                ? Colors.redAccent
                                : Colors.white.withValues(alpha: .7),
                            width: 1,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 3,
                          vertical: 4,
                        ),
                        child: LayoutBuilder(
                          builder: (context, card) {
                            final location = compactCourseLocation(
                              item.location,
                            );
                            const titleStyle = TextStyle(
                              fontSize: 10,
                              height: 1.15,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            );
                            const locationStyle = TextStyle(
                              fontSize: 8.5,
                              height: 1.1,
                              color: Colors.white,
                            );
                            final reserve = location.isEmpty ? 0.0 : 13.35;
                            final titleLines =
                                ((card.maxHeight - reserve) / 11.5)
                                    .floor()
                                    .clamp(1, 100);
                            final painter = TextPainter(
                              text: TextSpan(
                                text: item.courseName,
                                style: DefaultTextStyle.of(context).style
                                    .merge(titleStyle),
                              ),
                              textDirection: Directionality.of(context),
                              textScaler: TextScaler.noScaling,
                              maxLines: titleLines,
                              ellipsis: '…',
                            )..layout(maxWidth: card.maxWidth);
                            final titleHeight = painter.height;
                            painter.dispose();
                            final locationLines =
                                ((card.maxHeight - titleHeight - 4) / 9.35)
                                    .floor()
                                    .clamp(0, 100);
                            return Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  item.courseName,
                                  maxLines: titleLines,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  textScaler: TextScaler.noScaling,
                                  style: titleStyle,
                                ),
                                if (locationLines > 0 &&
                                    location.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    '@$location',
                                    maxLines: locationLines,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    textScaler: TextScaler.noScaling,
                                    style: locationStyle,
                                  ),
                                ],
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
