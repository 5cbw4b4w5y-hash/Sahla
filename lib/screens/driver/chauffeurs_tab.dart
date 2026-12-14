import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../models/chauffeur.dart';
import '../../models/vehicle.dart';
import '../../widgets/async_view.dart';
import '../../widgets/formatting.dart';
import '../../widgets/license_photo_picker.dart';
import '../../widgets/status_chip.dart';
import '../sign_in_screen.dart';

/// Wer fährt: der Anbieter selbst und/oder seine Fahrer, jeweils mit
/// geprüftem Führerschein.
class ChauffeursTab extends StatelessWidget {
  const ChauffeursTab({super.key});

  @override
  Widget build(BuildContext context) {
    final backend = AppScope.of(context);
    return Stack(
      children: [
        AsyncView<List<Chauffeur>>(
          load: backend.myChauffeurs,
          builder: (context, list) {
            final today = backend.today();
            final hasSelf = list.any((c) => c.isSelf);
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                if (!hasSelf) const _SelfCard(),
                for (final c in list) _ChauffeurCard(c, today: today),
                if (list.isEmpty)
                  const EmptyNote(
                    'لتقديم العروض يلزم سائق برخصة قيادة مهنية سارية. '
                    'إذا كنت تقود بنفسك أضف رخصتك، أو أضف السائقين '
                    'الذين يعملون معك.',
                  ),
              ],
            );
          },
        ),
        PositionedDirectional(
          start: 16,
          bottom: 16,
          child: FloatingActionButton.extended(
            key: const Key('addChauffeur'),
            icon: const Icon(Icons.person_add),
            label: const Text('إضافة سائق'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const ChauffeurFormScreen(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Ein Tippen: „Ich fahre selbst“, Name und Nummer kommen aus dem Konto.
class _SelfCard extends StatelessWidget {
  const _SelfCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'هل تقود بنفسك؟',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            const Text('أضف رخصتك مرة واحدة، وبعد المراجعة تختار نفسك سائقاً.'),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('addSelf'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ChauffeurFormScreen(isSelf: true),
                ),
              ),
              child: const Text('أنا السائق'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChauffeurCard extends StatelessWidget {
  const _ChauffeurCard(this.chauffeur, {required this.today});

  final Chauffeur chauffeur;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final c = chauffeur;
    final state = c.stateOn(today);
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    c.isSelf ? 'أنا (${c.name})' : c.name,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                switch (state) {
                  VehicleState.approved => const StatusChip(
                    'معتمد',
                    tone: StatusTone.good,
                  ),
                  VehicleState.pending => const StatusChip(
                    'قيد المراجعة',
                    tone: StatusTone.wait,
                  ),
                  VehicleState.rejected => const StatusChip(
                    'مرفوض',
                    tone: StatusTone.bad,
                  ),
                  VehicleState.frozen => const StatusChip(
                    'الرخصة منتهية',
                    tone: StatusTone.bad,
                  ),
                },
              ],
            ),
            const SizedBox(height: 6),
            Text(c.grade.nameAr),
            Text('الرخصة سارية حتى ${formatDate(context, c.licenseExpires)}'),
            if (state == VehicleState.rejected && c.rejectReason != null)
              Text('السبب: ${c.rejectReason}'),
            if (state == VehicleState.frozen ||
                state == VehicleState.rejected) ...[
              const SizedBox(height: 8),
              FilledButton(
                key: Key('renewChauffeur-${c.id}'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ChauffeurFormScreen(existing: c),
                  ),
                ),
                child: const Text('تسجيل الرخصة الجديدة'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Fahrer anlegen, sich selbst eintragen oder neuen Führerschein erfassen.
class ChauffeurFormScreen extends StatefulWidget {
  const ChauffeurFormScreen({super.key, this.isSelf = false, this.existing});

  final bool isSelf;

  /// Gesetzt: nur Führerschein erneuern.
  final Chauffeur? existing;

  @override
  State<ChauffeurFormScreen> createState() => _ChauffeurFormScreenState();
}

class _ChauffeurFormScreenState extends State<ChauffeurFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  LicenseGrade? _grade;
  DateTime? _expires;
  Uint8List? _photo;
  bool _busy = false;

  bool get _renewing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _grade = widget.existing?.grade;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final me = AppScope.of(context).currentUser;
    if (widget.isSelf && me != null && _name.text.isEmpty) {
      _name.text = me.name;
      _phone.text = me.phone;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = AppScope.of(context).today();
    final date = await showDatePicker(
      context: context,
      helpText: 'تاريخ انتهاء الرخصة',
      firstDate: today,
      lastDate: today.add(const Duration(days: 365 * 10)),
      initialDate: today.add(const Duration(days: 365)),
    );
    if (date != null) setState(() => _expires = date);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final grade = _grade, expires = _expires, photo = _photo;
    if (grade == null || expires == null || photo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أكمل نوع الرخصة والتاريخ والصورة')),
      );
      return;
    }
    setState(() => _busy = true);
    final backend = AppScope.of(context);
    try {
      if (_renewing) {
        await backend.renewChauffeurLicense(
          widget.existing!.id,
          grade: grade,
          licenseExpires: expires,
          licensePhoto: photo,
        );
      } else {
        await backend.addChauffeur(
          name: _name.text.trim(),
          phone: westernDigits(_phone.text.trim()),
          grade: grade,
          licenseExpires: expires,
          licensePhoto: photo,
          isSelf: widget.isSelf,
        );
      }
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لم يتم الحفظ. حاول مرة أخرى.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final fixedPerson = widget.isSelf || _renewing;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _renewing
              ? 'الرخصة الجديدة'
              : widget.isSelf
              ? 'رخصتي'
              : 'سائق جديد',
        ),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_renewing)
              Text(
                widget.existing!.name,
                style: Theme.of(context).textTheme.titleLarge,
              )
            else ...[
              TextFormField(
                key: const Key('chauffeurName'),
                controller: _name,
                readOnly: fixedPerson,
                decoration: const InputDecoration(labelText: 'الاسم'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('chauffeurPhone'),
                controller: _phone,
                readOnly: fixedPerson,
                keyboardType: TextInputType.phone,
                inputFormatters: digitInput,
                decoration: const InputDecoration(labelText: 'رقم الموبايل'),
                validator: fixedPerson ? null : validateEgyptPhone,
              ),
            ],
            const SizedBox(height: 12),
            DropdownButtonFormField<LicenseGrade>(
              key: const Key('licenseGrade'),
              initialValue: _grade,
              decoration: const InputDecoration(labelText: 'نوع الرخصة'),
              items: [
                for (final g in LicenseGrade.values)
                  DropdownMenuItem(value: g, child: Text(g.nameAr)),
              ],
              onChanged: (g) => setState(() => _grade = g),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('chauffeurExpiry'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              icon: const Icon(Icons.event),
              label: Text(
                _expires == null
                    ? 'تاريخ انتهاء الرخصة'
                    : 'سارية حتى ${formatDate(context, _expires!)}',
              ),
              onPressed: _pickDate,
            ),
            const SizedBox(height: 12),
            LicensePhotoPicker(
              photo: _photo,
              onChanged: (p) => setState(() => _photo = p),
            ),
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('saveChauffeur'),
              onPressed: _busy ? null : _save,
              child: const Text('إرسال للمراجعة'),
            ),
          ],
        ),
      ),
    );
  }
}
