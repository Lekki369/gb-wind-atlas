import 'package:material_ui/material_ui.dart';

/// Colours for charts and status labels. Blue is wind, orange is cables, aqua is
/// price and magenta is our wind forecast. Any that share a chart stay distinct
/// for people with colour vision deficiency, on both surfaces.
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.page,
    required this.surface,
    required this.ink,
    required this.mutedInk,
    required this.line,
    required this.quietMark,
    required this.quietArea,
    required this.blue,
    required this.paleBlue,
    required this.orange,
    required this.aqua,
    required this.magenta,
    required this.warning,
    required this.sea,
    required this.land,
    required this.greatBritain,
    required this.coast,
  });

  final Color page;
  final Color surface;
  final Color ink;
  final Color mutedInk;
  final Color line;

  /// Marks that give context to the highlighted one.
  final Color quietMark;
  final Color quietArea;
  final Color blue;

  /// Less of what [blue] stands for.
  final Color paleBlue;
  final Color orange;
  final Color aqua;
  final Color magenta;
  final Color warning;

  /// The wind map. [land] is every country except Great Britain.
  final Color sea;
  final Color land;
  final Color greatBritain;
  final Color coast;

  static const light = AppColors(
    page: Color(0xFFF3F6F8),
    surface: Color(0xFFFFFFFF),
    ink: Color(0xFF15212B),
    mutedInk: Color(0xFF566673),
    line: Color(0xFFE1E7EB),
    quietMark: Color(0xFF98A5AF),
    quietArea: Color(0xFFDCE3E8),
    blue: Color(0xFF257DE0),
    paleBlue: Color(0xFF84B9F3),
    orange: Color(0xFFF47230),
    aqua: Color(0xFF00B894),
    magenta: Color(0xFFD63A7C),
    warning: Color(0xFFFBB315),
    sea: Color(0xFFD6E4EC),
    land: Color(0xFFE9EEF0),
    greatBritain: Color(0xFFFFFFFF),
    coast: Color(0xFF7FA3B5),
  );

  static const dark = AppColors(
    page: Color(0xFF0B1117),
    surface: Color(0xFF141C24),
    ink: Color(0xFFEDF2F5),
    mutedInk: Color(0xFF9DADB8),
    line: Color(0xFF2A3640),
    quietMark: Color(0xFF6C7B87),
    quietArea: Color(0xFF33414D),
    blue: Color(0xFF338CED),
    paleBlue: Color(0xFF1757AC),
    orange: Color(0xFFE76624),
    aqua: Color(0xFF00A888),
    magenta: Color(0xFFE24D8B),
    warning: Color(0xFFFBB315),
    sea: Color(0xFF0D1B26),
    land: Color(0xFF16232D),
    greatBritain: Color(0xFF1C3540),
    coast: Color(0xFF4E8296),
  );

  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>()!;

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

ThemeData buildAppTheme(Brightness brightness) {
  final colors = brightness == Brightness.light
      ? AppColors.light
      : AppColors.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: colors.blue,
    brightness: brightness,
    surface: colors.surface,
    onSurface: colors.ink,
    onSurfaceVariant: colors.mutedInk,
    outlineVariant: colors.line,
  );
  final base = ThemeData(colorScheme: scheme);
  return base.copyWith(
    scaffoldBackgroundColor: colors.page,
    dividerColor: colors.line,
    extensions: [colors],
    navigationBarTheme: NavigationBarThemeData(backgroundColor: colors.surface),
    popupMenuTheme: PopupMenuThemeData(color: colors.surface),
    textTheme: base.textTheme.copyWith(
      headlineMedium: base.textTheme.headlineMedium?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: -0.4,
        height: 1.2,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w600,
        height: 1.25,
      ),
      bodyLarge: base.textTheme.bodyLarge?.copyWith(letterSpacing: 0),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(
        letterSpacing: 0,
        height: 1.5,
      ),
    ),
  );
}
