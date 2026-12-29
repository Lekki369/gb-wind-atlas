import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/domain/uk_time.dart';
import '../../../../core/infrastructure/providers.dart';
import '../../../../core/presentation/layout/page_body.dart';
import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/utils/format_time.dart';
import '../../../../core/presentation/widgets/elexon_licence_link.dart';
import '../../../../core/presentation/widgets/panel.dart';
import '../../../../core/presentation/widgets/source_link.dart';
import '../../../overview/presentation/providers/overview_notifier.dart';
import '../../../overview/presentation/widgets/reading_builder.dart';
import '../../../replay/presentation/widgets/timeline.dart';
import '../providers/market_providers.dart';
import '../widgets/day_chart.dart';
import '../widgets/day_figures.dart';
import '../widgets/price_headline.dart';
import '../widgets/price_notes.dart';
import '../widgets/week_table.dart';

/// The market price beside wind output, for the half hour, day and week on the
/// timeline.
class PricesScreen extends ConsumerWidget {
  const PricesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = ref.watch(selectedDayProvider);
    return SafeArea(
      top: false,
      child: Column(
        children: [
          Expanded(
            child: PageBody(
              onRefresh: ref.read(overviewProvider.notifier).refresh,
              children: [
                ReadingBuilder(
                  builder: (snapshot) => PriceHeadline(snapshot: snapshot),
                ),
                if (day != null) ...[
                  Panel(
                    title:
                        'Price and wind on ${formatDay(toUkTime(day.start))}',
                    subtitle:
                        'Prices are in £ per MWh.'
                        '${day.isFinished ? '' : ' The newest reading ends at ${formatUkClock(day.through)}.'}',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 24,
                      children: [
                        DayFigures(day: day),
                        DayChart(day: day),
                      ],
                    ),
                  ),
                  const _WeekAndNotes(),
                  const _Sources(),
                ],
              ],
            ),
          ),
          const Timeline(),
        ],
      ),
    );
  }
}

class _WeekAndNotes extends StatelessWidget {
  const _WeekAndNotes();

  @override
  Widget build(BuildContext context) {
    const week = Panel(
      title: 'The last seven days and today',
      subtitle: 'Choose a day to see it above.',
      child: WeekTable(),
    );
    const notes = Panel(title: 'What these prices mean', child: PriceNotes());
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth >= 840
          ? const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 24,
              children: [
                Expanded(child: week),
                Expanded(child: notes),
              ],
            )
          : const Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [week, notes],
            ),
    );
  }
}

class _Sources extends ConsumerWidget {
  const _Sources();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Prices are Elexon’s market index price. '
          '${elexonCredit(ref.watch(clockProvider)())}',
          style: TextStyle(color: AppColors.of(context).mutedInk),
        ),
        Wrap(
          spacing: 16,
          children: [
            const ElexonLicenceLink(),
            SourceLink(
              label: 'How the market index price is set',
              uri: Uri.https(
                'bscdocs.elexon.co.uk',
                '/bsc-module/category-3-documents/'
                    'market-index-definition-statement',
              ),
            ),
          ],
        ),
      ],
    );
  }
}
