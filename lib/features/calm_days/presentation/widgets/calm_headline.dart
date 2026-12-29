import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/utils/format_time.dart';
import '../../domain/models/calm_record.dart';
import '../../domain/models/wind_day.dart';

/// How many calm days the year has had, and how many there were ten years before.
class CalmHeadline extends StatelessWidget {
  const CalmHeadline({required this.record, super.key});

  final CalmRecord record;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: AppColors.of(context).mutedInk);
    final text = Theme.of(context).textTheme;
    final year = record.year(record.mainYear, Fleet.then);
    final calm = year.calmDays.length;
    final before = record.years.contains(year.year - 10)
        ? record.year(year.year - 10, Fleet.then).calmDays.length
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Calm days in ${year.year}${year.isOver ? '' : ', so far'}',
          style: text.titleMedium?.merge(muted),
        ),
        Text.rich(
          TextSpan(
            text: '$calm',
            children: [
              TextSpan(
                text: calm == 1 ? ' day' : ' days',
                style: muted.copyWith(fontSize: 28),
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
          child: Text(
            'On a calm day, wind makes less than 12% of Britain’s electricity.'
            '${before == null ? '' : ' Ten years earlier, there were $before.'}',
            style: text.titleMedium,
          ),
        ),
        const SizedBox(height: 8),
        Text('Up to ${formatDate(record.newest)}', style: muted),
      ],
    );
  }
}
