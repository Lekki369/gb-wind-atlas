import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// The numbers behind a chart, closed until the reader asks for them.
class DataTableTile extends StatelessWidget {
  const DataTableTile({required this.columns, required this.rows, super.key});

  final List<String> columns;
  final List<List<String>> rows;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.of(context).mutedInk;
    return ExpansionTile(
      title: Text('Show the numbers', style: TextStyle(color: muted)),
      tilePadding: EdgeInsets.zero,
      shape: const Border(),
      dense: true,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columnSpacing: 28,
            dataRowMinHeight: 32,
            dataRowMaxHeight: 40,
            columns: [
              for (final column in columns) DataColumn(label: Text(column)),
            ],
            rows: [
              for (final row in rows)
                DataRow(cells: [for (final cell in row) DataCell(Text(cell))]),
            ],
          ),
        ),
      ],
    );
  }
}
