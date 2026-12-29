import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/domain/uk_time.dart';
import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/utils/format_number.dart';
import '../../../../core/presentation/utils/format_time.dart';
import '../../../replay/presentation/providers/replay_notifier.dart';
import '../../domain/models/market_day.dart';
import '../providers/market_providers.dart';

/// Every day in the replay, newest first. Choosing one moves the replay to it.
class WeekTable extends ConsumerWidget {
  const WeekTable({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(marketDaysProvider);
    final selected = ref.watch(selectedDayProvider);
    final muted = TextStyle(color: AppColors.of(context).mutedInk);
    String orDash(double? value, String Function(double) format) =>
        value == null ? '–' : format(value);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth),
              child: DataTable(
                showCheckboxColumn: false,
                horizontalMargin: 8,
                columnSpacing: 16,
                headingRowHeight: 60,
                headingTextStyle: muted,
                columns: const [
                  DataColumn(label: Text('Day')),
                  DataColumn(numeric: true, label: _Heading('Average\nwind')),
                  DataColumn(numeric: true, label: _Heading('Average\nprice')),
                  DataColumn(numeric: true, label: _Heading('Price\nfor wind')),
                  DataColumn(numeric: true, label: _Heading('Below\nzero')),
                ],
                rows: [
                  for (final day in days.reversed)
                    DataRow(
                      selected: day.start == selected?.start,
                      onSelectChanged: (_) => _open(ref, selected, day),
                      cells: [
                        DataCell(
                          Text.rich(
                            TextSpan(
                              text: formatDay(toUkTime(day.start)),
                              children: [
                                if (!day.isFinished)
                                  TextSpan(
                                    text: '\nso far',
                                    style: muted.copyWith(fontSize: 12),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            orDash(
                              day.averageWind,
                              (wind) => '${formatGigawatts(wind)} GW',
                            ),
                          ),
                        ),
                        DataCell(Text(orDash(day.averagePrice, formatPounds))),
                        DataCell(Text(orDash(day.windPrice, formatPounds))),
                        DataCell(
                          Text(formatHours(day.timeBelowZero, short: true)),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
        if (days.any((day) => day.missing > 0))
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              'A dash means that a price or wind reading is missing for part '
              'of that day.',
              style: muted,
            ),
          ),
      ],
    );
  }

  /// Keeps the time of day, unless [day] has not got that far yet.
  static void _open(WidgetRef ref, MarketDay? from, MarketDay day) {
    final time = ref.read(selectedSnapshotProvider)?.start;
    if (from == null || time == null) return;
    final same = day.start.add(time.difference(from.start));
    final last = day.halfHours.last.start;
    ref.read(replayProvider.notifier).select(same.isAfter(last) ? last : same);
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(text, textAlign: TextAlign.right);
}
