import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../../grid_map/presentation/widgets/cable_layer.dart';
import '../../domain/models/generation_snapshot.dart';
import '../../domain/models/interconnector.dart';

class CableFlows extends StatelessWidget {
  const CableFlows({required this.snapshot, super.key});

  final GenerationSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: AppColors.of(context).mutedInk);
    return Column(
      spacing: 8,
      children: [
        for (final cable in Interconnector.values)
          MergeSemantics(
            child: Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      text: cable.label,
                      children: [
                        TextSpan(text: '  ${cable.country}', style: muted),
                      ],
                    ),
                  ),
                ),
                Text(describeFlow(snapshot.importsThrough([cable]))),
              ],
            ),
          ),
      ],
    );
  }
}
