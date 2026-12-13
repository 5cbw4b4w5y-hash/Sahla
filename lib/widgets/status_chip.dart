import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Kleines farbiges Schild für einen Status.
class StatusChip extends StatelessWidget {
  const StatusChip(this.text, {super.key, this.tone = StatusTone.neutral});

  final String text;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      StatusTone.good => (const Color(0xFFD7F0E1), const Color(0xFF1E6B3E)),
      StatusTone.bad => (const Color(0xFFF8DCDC), const Color(0xFF9B2C2C)),
      StatusTone.wait => (const Color(0xFFFCEFD2), const Color(0xFF8A5A00)),
      StatusTone.neutral => (AppColors.sand, AppColors.primary),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(color: fg, fontWeight: FontWeight.bold, fontSize: 14),
      ),
    );
  }
}

enum StatusTone { neutral, good, bad, wait }
