import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/link.dart';

/// An inline link that opens outside the app.
class SourceLink extends StatelessWidget {
  const SourceLink({
    required this.label,
    required this.uri,
    this.small = false,
    super.key,
  });

  final String label;
  final Uri uri;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Link(
      uri: uri,
      target: LinkTarget.blank,
      builder: (context, follow) => InkWell(
        onTap: follow,
        borderRadius: BorderRadius.circular(4),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: color,
              decoration: TextDecoration.underline,
              decorationColor: color,
              fontSize: small ? 11 : null,
            ),
          ),
        ),
      ),
    );
  }
}
