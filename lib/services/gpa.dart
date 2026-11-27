/// 百分制 -> 绩点 的换算工具（标准 4.0 表，可替换为学校正式表）。
library;

import 'package:flutter/material.dart';

double gradePoint(double score) {
  if (score >= 90) return 4.0;
  if (score >= 85) return 3.7;
  if (score >= 82) return 3.3;
  if (score >= 78) return 3.0;
  if (score >= 75) return 2.7;
  if (score >= 72) return 2.3;
  if (score >= 68) return 2.0;
  if (score >= 64) return 1.5;
  if (score >= 60) return 1.0;
  return 0.0;
}

/// 根据分数返回一个“档次”颜色，用于 UI 标识。
Color gradeColor(double score, {required bool dark}) {
  if (score >= 90) return const Color(0xFF3FB984);
  if (score >= 80) return const Color(0xFF4A90D9);
  if (score >= 70) return const Color(0xFFE6A23C);
  if (score >= 60) return const Color(0xFFB9B9B9);
  return const Color(0xFFE05555);
}

String formatGpa(double gpa) => gpa.toStringAsFixed(2);

String formatScore(double score) =>
    score == score.roundToDouble() ? score.toInt().toString() : score.toStringAsFixed(1);

/// 均分：固定两位小数。
String formatScore2(double score) => score.toStringAsFixed(2);
