import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

/// Foto der Fahrzeuglizenz aufnehmen oder aus der Galerie wählen.
class LicensePhotoPicker extends StatelessWidget {
  const LicensePhotoPicker({
    super.key,
    required this.photo,
    required this.onChanged,
  });

  final Uint8List? photo;
  final ValueChanged<Uint8List> onChanged;

  Future<void> _pick(BuildContext context) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('تصوير الترخيص'),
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
    if (file != null) onChanged(await file.readAsBytes());
  }

  @override
  Widget build(BuildContext context) {
    final p = photo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (p != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(p, height: 180, fit: BoxFit.cover),
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          key: const Key('pickLicensePhoto'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
          ),
          icon: const Icon(Icons.photo_camera),
          label: Text(p == null ? 'صورة الترخيص' : 'تغيير الصورة'),
          onPressed: () => _pick(context),
        ),
      ],
    );
  }
}
