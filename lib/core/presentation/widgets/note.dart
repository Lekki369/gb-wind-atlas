import 'package:material_ui/material_ui.dart';

/// A term and what it means, in plain words.
class Note extends StatelessWidget {
  const Note(this.name, this.meaning, {super.key});

  final String name;
  final String meaning;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      text: '$name\n',
      style: const TextStyle(fontWeight: FontWeight.w600),
      children: [
        TextSpan(
          text: meaning,
          style: const TextStyle(fontWeight: FontWeight.w400),
        ),
      ],
    ),
  );
}
