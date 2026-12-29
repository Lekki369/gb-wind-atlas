import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/widgets/note.dart';

/// What each price means, in plain words.
class PriceNotes extends StatelessWidget {
  const PriceNotes({super.key});

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 16,
    children: [
      Note(
        'Wholesale price',
        'The average price of short-term trades for each half hour on the EPEX '
            'SPOT exchange. £100 per MWh is 10p per kWh, before the network '
            'costs, taxes and supplier costs in a home bill.',
      ),
      Note(
        'Average price for wind',
        'Each half hour counts in proportion to the wind generated in it. When '
            'this is lower than the average price, the wind blew most when '
            'power was cheap. Many wind farms are paid a fixed price instead, '
            'so it is not their income.',
      ),
      Note(
        'Below zero',
        'When there is more power than Britain needs, some sellers pay to keep '
            'generating.',
      ),
      Note(
        'Missing prices',
        'Elexon has no price when too little was traded. A day with a gap '
            'shows no average, because the remaining half hours would mislead.',
      ),
    ],
  );
}
