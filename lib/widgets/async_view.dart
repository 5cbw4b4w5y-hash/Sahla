import 'package:material_ui/material_ui.dart';

/// Lädt Daten und zeigt währenddessen einen Kreis.
/// Lädt neu, sobald sich im Backend etwas ändert (über AppScope).
class AsyncView<T> extends StatelessWidget {
  const AsyncView({super.key, required this.load, required this.builder});

  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data) builder;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: load(),
      builder: (context, snap) {
        if (snap.hasError) {
          return const Center(child: Text('حدث خطأ. حاول مرة أخرى.'));
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return builder(context, snap.data as T);
      },
    );
  }
}

/// Leerer Zustand: ein Satz, mittig.
class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyLarge,
      ),
    );
  }
}
