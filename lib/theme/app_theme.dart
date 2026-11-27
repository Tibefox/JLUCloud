import 'package:flutter/material.dart';

/// JLU Cloud 全局主题：Material 3，学术蓝为主色。
class AppTheme {
  const AppTheme._();

  /// 吉大蓝（偏学术的深蓝）
  static const Color seed = Color(0xFF1B6EC2);
  static const Color accent = Color(0xFF23B5AF); // 青绿点缀
  static const Color warning = Color(0xFFE6A23C); // 金黄警示
  static const Color danger = Color(0xFFE05555); // 挂科红
  static const Color pass = Color(0xFF3FB984); // 通过绿

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.light,
    );
    return _base(scheme);
  }

  static ThemeData dark() {
    // 深色模式：以学术蓝为基调，表面统一成偏蓝的深海军色，
    // 避免默认 Material 灰黑显得平淡、与吉大蓝不搭。
    final base = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.dark,
    );
    final scheme = base.copyWith(
      surface: const Color(0xFF0F1B2B),
      onSurface: const Color(0xFFE6ECF5),
      surfaceContainerLowest: const Color(0xFF0A1420),
      surfaceContainerLow: const Color(0xFF121F30),
      surfaceContainer: const Color(0xFF17263C),
      surfaceContainerHigh: const Color(0xFF1D2F49),
      surfaceContainerHighest: const Color(0xFF243A58),
      primaryContainer: const Color(0xFF17406B),
      onPrimaryContainer: const Color(0xFFD6E9FF),
      secondaryContainer: const Color(0xFF0E4A47),
      onSecondaryContainer: const Color(0xFFC2F2EE),
      outline: const Color(0xFF7E8CA3),
      outlineVariant: const Color(0xFF33455F),
    );
    return _base(scheme);
  }

  static ThemeData _base(ColorScheme scheme) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primary.withValues(alpha: 0.14),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        side: BorderSide.none,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: 0.4),
        space: 1,
      ),
    );
  }
}
