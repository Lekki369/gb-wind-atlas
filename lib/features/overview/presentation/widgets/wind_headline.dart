import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/utils/format_number.dart';
import '../../../../core/presentation/widgets/headline_figure.dart';
import '../../domain/models/generation_snapshot.dart';
import 'reading_time.dart';

class WindHeadline extends StatelessWidget {
  const WindHeadline({required this.snapshot, super.key});

  final GenerationSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final share = snapshot.windShare;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        HeadlineFigure(
          label: 'Wind power in Great Britain',
          value: switch (snapshot.wind) {
            null => null,
            final wind => formatGigawatts(wind),
          },
          unit: 'GW',
          meaning: share == null
              ? 'Share unknown: a source has not reported'
              : '${(share * 100).round()}% of the electricity generated',
        ),
        const ReadingTime(),
      ],
    );
  }
}
