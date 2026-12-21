import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/vehicle.dart';

/// Fotos des Fahrzeugs mit Anleitung: je Platz ein Titel, ein Satz, wie
/// das Foto aussehen soll, und ein Knopf zum Fotografieren.
class VehiclePhotosPicker extends StatelessWidget {
  const VehiclePhotosPicker({
    super.key,
    required this.photos,
    required this.onChanged,
  });

  /// Je Platz ein Foto oder null.
  final List<Uint8List?> photos;
  final ValueChanged<List<Uint8List?>> onChanged;

  Future<void> _pick(BuildContext context, int slot) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('التقاط صورة'),
              onTap: () => Navigator.of(context).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('اختيار صورة'),
              onTap: () => Navigator.of(context).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final file = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 70,
    );
    if (file == null) return;
    final next = [...photos];
    next[slot] = await file.readAsBytes();
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('صور السيارة', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        const Text('تظهر الصور للعملاء مع عرضك. قبل التصوير:'),
        for (final tip in vehiclePhotoTipsAr) Text('• $tip'),
        const SizedBox(height: 8),
        for (final slot in VehiclePhotoSlot.values)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  _Thumb(bytes: photos[slot.index]),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${slot.index + 1}. ${slot.titleAr}',
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(slot.hintAr, style: theme.textTheme.bodySmall),
                        TextButton.icon(
                          key: Key('carPhoto-${slot.name}'),
                          icon: const Icon(Icons.photo_camera),
                          label: Text(
                            photos[slot.index] == null ? 'تصوير' : 'تغيير',
                          ),
                          onPressed: () => _pick(context, slot.index),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// Alle Pflichtfotos vorhanden?
  static bool complete(List<Uint8List?> photos) => VehiclePhotoSlot.values
      .where((s) => s.required)
      .every((s) => photos[s.index] != null);

  /// Leere Liste mit einem Platz je Foto.
  static List<Uint8List?> empty() =>
      List.filled(VehiclePhotoSlot.values.length, null);
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.bytes});

  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    final b = bytes;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: 72,
        height: 56,
        child: b == null
            ? const ColoredBox(
                color: Color(0xFFCDE6EA),
                child: Icon(Icons.directions_car),
              )
            : Image.memory(b, fit: BoxFit.cover),
      ),
    );
  }
}

/// Fotos eines Fahrzeugs als Reihe; Tippen zeigt das Foto groß.
class VehiclePhotoStrip extends StatelessWidget {
  const VehiclePhotoStrip({super.key, required this.paths});

  final List<String> paths;

  @override
  Widget build(BuildContext context) {
    if (paths.isEmpty) return const SizedBox.shrink();
    final backend = AppScope.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: SizedBox(
        height: 72,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: paths.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, i) => FutureBuilder<Uint8List?>(
            future: backend.vehiclePhoto(paths[i]),
            builder: (context, snap) {
              final b = snap.data;
              return GestureDetector(
                onTap: b == null
                    ? null
                    : () => showDialog<void>(
                        context: context,
                        builder: (context) => Dialog(
                          insetPadding: const EdgeInsets.all(12),
                          child: InteractiveViewer(child: Image.memory(b)),
                        ),
                      ),
                child: SizedBox(width: 96, child: _Thumb(bytes: b)),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Eigene Seite: Fotos für ein schon eingetragenes Fahrzeug.
class VehiclePhotosScreen extends StatefulWidget {
  const VehiclePhotosScreen({super.key, required this.vehicle});

  final Vehicle vehicle;

  @override
  State<VehiclePhotosScreen> createState() => _VehiclePhotosScreenState();
}

class _VehiclePhotosScreenState extends State<VehiclePhotosScreen> {
  List<Uint8List?> _photos = VehiclePhotosPicker.empty();
  bool _busy = false;

  Future<void> _save() async {
    if (!VehiclePhotosPicker.complete(_photos)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أضف الصور الأربع المطلوبة')),
      );
      return;
    }
    setState(() => _busy = true);
    await AppScope.of(context).setVehiclePhotos(
      widget.vehicle.id,
      _photos.whereType<Uint8List>().toList(),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('صور السيارة')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          VehiclePhotosPicker(
            photos: _photos,
            onChanged: (p) => setState(() => _photos = p),
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('saveCarPhotos'),
            onPressed: _busy ? null : _save,
            child: const Text('حفظ الصور'),
          ),
        ],
      ),
    );
  }
}
