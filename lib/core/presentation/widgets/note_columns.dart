import 'package:material_ui/material_ui.dart';

import 'note.dart';

/// Notes in two columns when there is room.
class NoteColumns extends StatelessWidget {
  const NoteColumns(this.notes, {super.key});

  final List<Note> notes;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = 48.0;
      final width = constraints.maxWidth >= 760
          ? (constraints.maxWidth - gap) / 2
          : constraints.maxWidth;
      return Wrap(
        spacing: gap,
        runSpacing: 20,
        children: [
          for (final note in notes) SizedBox(width: width, child: note),
        ],
      );
    },
  );
}
