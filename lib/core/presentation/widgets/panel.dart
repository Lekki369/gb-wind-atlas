import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class Panel extends StatelessWidget {
  const Panel({required this.child, this.title, this.subtitle, super.key});

  final String? title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final compact = MediaQuery.sizeOf(context).width < 720;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: EdgeInsets.all(compact ? 16 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title case final title?)
              Semantics(
                header: true,
                child: Text(title, style: text.titleLarge),
              ),
            if (subtitle case final subtitle?)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  subtitle,
                  style: text.bodyMedium?.copyWith(color: colors.mutedInk),
                ),
              ),
            if (title != null || subtitle != null) const SizedBox(height: 20),
            child,
          ],
        ),
      ),
    );
  }
}
