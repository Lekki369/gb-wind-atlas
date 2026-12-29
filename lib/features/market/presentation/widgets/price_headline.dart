import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/utils/format_number.dart';
import '../../../../core/presentation/widgets/headline_figure.dart';
import '../../../overview/domain/models/generation_snapshot.dart';
import '../../../overview/presentation/widgets/reading_time.dart';

class PriceHeadline extends StatelessWidget {
  const PriceHeadline({required this.snapshot, super.key});

  final GenerationSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final wind = snapshot.wind;
    final share = snapshot.windShare;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        HeadlineFigure(
          label: 'Wholesale electricity price in Great Britain',
          value: switch (snapshot.price) {
            null => null,
            final price => formatPounds(price),
          },
          unit: 'per MWh',
          meaning: wind == null
              ? 'Wind not reported'
              : 'With ${formatGigawatts(wind)} GW of wind'
                    '${share == null ? '' : ', ${(share * 100).round()}% of the electricity generated'}',
        ),
        const SizedBox(width: 320, child: ReadingTime()),
      ],
    );
  }
}
