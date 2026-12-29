import 'package:material_ui/material_ui.dart';

/// Scrolling page content with a readable maximum width.
class PageBody extends StatelessWidget {
  const PageBody({required this.children, this.onRefresh, super.key});

  final List<Widget> children;
  final RefreshCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 720;
    final scroll = SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 16 : 32,
        vertical: compact ? 20 : 32,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: compact ? 16 : 24,
            children: children,
          ),
        ),
      ),
    );
    final refresh = onRefresh;
    return SafeArea(
      child: refresh == null
          ? scroll
          : RefreshIndicator(onRefresh: refresh, child: scroll),
    );
  }
}
