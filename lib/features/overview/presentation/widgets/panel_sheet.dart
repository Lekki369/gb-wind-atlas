import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';

/// A sheet over the bottom of the map that opens to show the full panel.
class PanelSheet extends HookWidget {
  const PanelSheet({
    required this.height,
    required this.subject,
    required this.child,
    super.key,
  });

  /// The part that stays visible when closed.
  static const peek = 134.0;

  final double height;

  /// What the panel is about. The sheet closes when it changes, so that the
  /// map is in view.
  final Object? subject;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final sheet = useMemoized(DraggableScrollableController.new);
    useEffect(() => sheet.dispose, [sheet]);
    final open = useState(false);
    final closed = (peek / height).clamp(0.1, 0.9);

    void resize(double size) {
      if (!sheet.isAttached) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        sheet.jumpTo(size);
      } else {
        sheet.animateTo(
          size,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    }

    final previous = usePrevious(subject);
    useEffect(() {
      if (subject != previous) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) resize(closed);
        });
      }
      return null;
    }, [subject]);

    return NotificationListener<DraggableScrollableNotification>(
      onNotification: (notification) {
        open.value = notification.extent > closed + 0.05;
        return false;
      },
      child: DraggableScrollableSheet(
        controller: sheet,
        initialChildSize: closed,
        minChildSize: closed,
        maxChildSize: 0.95,
        snap: true,
        builder: (context, scroll) => Material(
          color: colors.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: colors.line),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: SingleChildScrollView(
            key: ValueKey(subject),
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Stack(
              children: [
                child,
                Positioned(
                  top: 0,
                  right: -8,
                  child: IconButton(
                    tooltip: open.value ? 'Show the map' : 'Show all figures',
                    onPressed: () => resize(open.value ? closed : 0.95),
                    icon: Icon(
                      open.value ? Icons.expand_more : Icons.expand_less,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
