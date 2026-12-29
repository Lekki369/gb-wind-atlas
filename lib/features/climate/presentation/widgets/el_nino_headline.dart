import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/utils/format_time.dart';
import '../../../../core/presentation/widgets/source_link.dart';
import '../../domain/models/climate_report.dart';
import '../../domain/models/el_nino_impacts.dart';

class ElNinoHeadline extends StatelessWidget {
  const ElNinoHeadline({
    required this.report,
    required this.impacts,
    super.key,
  });

  final ClimateReport report;
  final ElNinoImpacts impacts;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final week = report.weekly.last;
    final citation = impacts.outlookCitation;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'The central Pacific is warmer than normal by',
          style: text.titleMedium?.copyWith(color: colors.mutedInk),
        ),
        Text.rich(
          TextSpan(
            text: week.value.toStringAsFixed(1),
            children: [
              TextSpan(
                text: ' °C',
                style: TextStyle(fontSize: 28, color: colors.mutedInk),
              ),
            ],
          ),
          style: const TextStyle(
            fontSize: 72,
            height: 1.15,
            fontWeight: FontWeight.w700,
            letterSpacing: -2,
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Text(impacts.outlook, style: text.titleMedium),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Week of ${formatDate(week.date)}, compared with the 1991 to 2020 '
              'average (Niño 3.4 region)',
              style: TextStyle(color: colors.mutedInk),
            ),
            SourceLink(
              label:
                  '${citation.source} outlook, '
                  '${formatDay(citation.published)}',
              uri: citation.uri,
            ),
            Text(
              'Next outlook ${formatDate(impacts.nextOutlook)}',
              style: TextStyle(color: colors.mutedInk),
            ),
          ],
        ),
      ],
    );
  }
}
