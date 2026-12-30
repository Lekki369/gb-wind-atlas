import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/utils/format_number.dart';
import '../../../../core/presentation/utils/format_time.dart';
import '../../../../core/presentation/widgets/note.dart';
import '../../../../core/presentation/widgets/note_columns.dart';
import '../../domain/models/calm_record.dart';

/// What the calendar's numbers mean, and how far to trust them.
class CalmNotes extends StatelessWidget {
  const CalmNotes({required this.record, super.key});

  final CalmRecord record;

  @override
  Widget build(BuildContext context) {
    final test = record.test;
    final (:calm, :all) = record.highPressure;
    return NoteColumns([
      const Note(
        'Calm and dark',
        'On a calm day, wind makes less than 12% of the electricity supplied, '
            'imports included. On a dark day, solar makes less than 8%. There '
            'is no official limit. These are from StromNetz Live, a site about '
            'Germany’s grid.',
      ),
      const Note(
        'Wind power',
        'These are daily averages. They include an estimate for the small wind '
            'farms that feed local networks, so they are higher than the wind '
            'power on the other pages.',
      ),
      Note(
        'Today’s wind farms',
        'A model learned how much power wind farms make at each wind speed. We '
            'give the wind farms of ${formatMonth(record.fleetMonth)} the wind '
            'of every hour since 2009, and compare the result with what Britain '
            'uses now in the same month. So only the weather differs between '
            'years. It counts power that the grid might have turned down.',
      ),
      Note(
        'How close that is',
        'We tested it on ${test.days} days that the model had not seen. It was '
            '${formatGigawatts(test.error)} GW out on average, when the wind '
            'could have made ${formatGigawatts(test.average)} GW. It found '
            '${test.found} of the ${test.calm} calm days, and called '
            '${test.falseAlarms} other days calm.',
      ),
      Note(
        'Weather',
        'Each day has a Lamb weather type, worked out from the air pressure '
            'around Britain at midday. There was high pressure on '
            '${formatPercent(calm)} of the days that would be calm with today’s '
            'wind farms, but on only ${formatPercent(all)} of all days. Wind '
            'speeds are 100 m up, near the height of a turbine’s hub.',
      ),
      const Note(
        'The newest days',
        'Each day’s numbers are added the next day. The best record of past '
            'weather is about six days late. Until it is in, the newest days use '
            'a weather forecast model, so they can change a little.',
      ),
    ]);
  }
}
