import 'package:material_ui/material_ui.dart';

import '../widgets/coming_soon_note.dart';

/// Startseite für Transportanbieter: ein Hauptbildschirm mit
/// neuen Aufträgen und den Fahrten von heute (Inhalt ab Etappe 3).
class ProviderHomeScreen extends StatelessWidget {
  const ProviderHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('طلباتي')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('طلبات جديدة', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          const _EmptyCard(text: 'لا توجد طلبات جديدة الآن'),
          const SizedBox(height: 24),
          Text('رحلات اليوم', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          const _EmptyCard(text: 'لا توجد رحلات اليوم'),
          const SizedBox(height: 16),
          const ComingSoonNote(text: 'قبول ورفض الطلبات قريباً'),
        ],
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      ),
    );
  }
}
