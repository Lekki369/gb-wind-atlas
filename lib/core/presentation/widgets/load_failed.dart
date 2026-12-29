import 'package:material_ui/material_ui.dart';

import '../../domain/failures/failure.dart';
import 'panel.dart';

class LoadFailed extends StatelessWidget {
  const LoadFailed({required this.error, required this.onRetry, super.key});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Panel(
      title: 'No reading available',
      subtitle: switch (error) {
        RequestTimedOut() => 'The data service took too long to reply.',
        UnexpectedResponse() =>
          'The data service replied, but without a usable reading.',
        _ => 'Could not reach the data service. Check your connection.',
      },
      child: Align(
        alignment: Alignment.centerLeft,
        child: FilledButton(onPressed: onRetry, child: const Text('Try again')),
      ),
    );
  }
}
