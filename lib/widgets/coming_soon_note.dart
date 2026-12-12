import 'package:material_ui/material_ui.dart';

/// Kleiner Hinweis „kommt bald“ für Teile, die wir noch bauen.
class ComingSoonNote extends StatelessWidget {
  const ComingSoonNote({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.schedule, color: theme.colorScheme.secondary),
        const SizedBox(width: 8),
        Text(text, style: theme.textTheme.bodyMedium),
      ],
    );
  }
}
