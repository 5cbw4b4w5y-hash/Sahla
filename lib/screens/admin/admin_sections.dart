import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_scope.dart';
import '../../data/city.dart';
import '../../models/admin_data.dart';
import '../../models/app_user.dart';
import '../../models/payment.dart';
import '../../models/trip_request.dart';
import '../../widgets/async_view.dart';
import '../../widgets/formatting.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/trip_link_button.dart';
import 'admin_home_screen.dart';

// Bereiche des Backoffice (außer Prüfung und Zahlungen, die eigene Dateien
// haben). Alle Listen laden einmal und filtern dann auf dem Gerät.

const _gap = SizedBox(height: 12);

String _cityName(String name) =>
    City.values.where((c) => c.name == name).firstOrNull?.nameAr ?? name;

/// Telefon mit Knopf für WhatsApp.
class _Phone extends StatelessWidget {
  const _Phone(this.phone);

  final String phone;

  @override
  Widget build(BuildContext context) {
    if (phone.isEmpty) return const SizedBox.shrink();
    return InkWell(
      onTap: () => launchUrl(
        Uri.parse('https://wa.me/${TripLinkButton.waNumber(phone)}'),
        mode: LaunchMode.externalApplication,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Text(
          phone,
          textDirection: TextDirection.ltr,
          style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            decoration: TextDecoration.underline,
          ),
        ),
      ),
    );
  }
}

/// Suchfeld oben in einer Liste.
class _Search extends StatelessWidget {
  const _Search({required this.onChanged, required this.hint});

  final ValueChanged<String> onChanged;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: const Key('adminSearch'),
      onChanged: onChanged,
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.search),
        hintText: hint,
      ),
    );
  }
}

bool _matches(String query, List<String?> fields) {
  final q = westernDigits(query.trim().toLowerCase());
  if (q.isEmpty) return true;
  return fields.any((f) => (f ?? '').toLowerCase().contains(q));
}

// Übersicht ----------------------------------------------------------------

class OverviewSection extends StatelessWidget {
  const OverviewSection({super.key, required this.onOpen});

  final ValueChanged<AdminSection> onOpen;

  @override
  Widget build(BuildContext context) {
    final backend = AppScope.of(context);
    return AsyncView<AdminOverview>(
      load: backend.adminOverview,
      builder: (context, o) {
        final todo = [
          (
            'بانتظار المراجعة',
            o['vehicles_pending'] + o['chauffeurs_pending'],
            AdminSection.review,
          ),
          ('مدفوعات للتأكيد', o['payments_reported'], AdminSection.payments),
          ('شكاوى مفتوحة', o['issues_open'], AdminSection.feedback),
          ('تحويلات للسائقين', o['payouts_open'], AdminSection.payments),
          ('تراخيص تنتهي خلال شهر', o['expiring'], AdminSection.licenses),
        ];
        final stats = [
          ('رحلات اليوم', '${o['trips_today']}', AdminSection.trips),
          ('رحلات قادمة', '${o['trips_upcoming']}', AdminSection.trips),
          ('طلبات بانتظار عروض', '${o['requests_open']}', AdminSection.trips),
          ('شركات سياحة', '${o['customers']}', AdminSection.users),
          ('سائقون وأصحاب سيارات', '${o['drivers']}', AdminSection.users),
          (
            'المدفوع هذا الشهر',
            formatPrice(o['volume_month']),
            AdminSection.payments,
          ),
          (
            'العمولة هذا الشهر',
            formatPrice(o['revenue_month']),
            AdminSection.payments,
          ),
        ];
        final theme = Theme.of(context);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('للمتابعة', style: theme.textTheme.titleLarge),
            _gap,
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final (label, n, s) in todo)
                  _Tile(
                    label: label,
                    value: '$n',
                    alert: n > 0,
                    onTap: () => onOpen(s),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Text('الأرقام', style: theme.textTheme.titleLarge),
            _gap,
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final (label, v, s) in stats)
                  _Tile(label: label, value: v, onTap: () => onOpen(s)),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.value,
    required this.onTap,
    this.alert = false,
  });

  final String label;
  final String value;
  final VoidCallback onTap;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 200,
      child: Card(
        color: alert ? theme.colorScheme.primary : null,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: alert ? theme.colorScheme.onPrimary : null,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: TextStyle(
                    color: alert ? theme.colorScheme.onPrimary : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Anfragen und Fahrten -----------------------------------------------------

class TripsSection extends StatelessWidget {
  const TripsSection({super.key});

  @override
  Widget build(BuildContext context) {
    return AsyncView<List<AdminTrip>>(
      load: AppScope.of(context).adminTrips,
      builder: (context, trips) => _TripsList(trips),
    );
  }
}

enum _TripFilter {
  all('الكل'),
  open('بانتظار عروض'),
  booked('محجوزة'),
  cancelled('ملغاة');

  const _TripFilter(this.label);
  final String label;
}

class _TripsList extends StatefulWidget {
  const _TripsList(this.trips);

  final List<AdminTrip> trips;

  @override
  State<_TripsList> createState() => _TripsListState();
}

class _TripsListState extends State<_TripsList> {
  String _query = '';
  _TripFilter _filter = _TripFilter.all;

  @override
  Widget build(BuildContext context) {
    final list = widget.trips.where((t) {
      final okStatus = switch (_filter) {
        _TripFilter.all => true,
        _TripFilter.open => t.status == RequestStatus.open,
        _TripFilter.booked => t.status == RequestStatus.booked,
        _TripFilter.cancelled => t.status == RequestStatus.cancelled,
      };
      return okStatus &&
          _matches(_query, [
            t.from,
            t.to,
            t.customer,
            t.customerPhone,
            t.driver,
            t.driverPhone,
          ]);
    }).toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _Search(
          hint: 'بحث بالاسم أو الرقم أو المكان',
          onChanged: (v) => setState(() => _query = v),
        ),
        _gap,
        Wrap(
          spacing: 8,
          children: [
            for (final f in _TripFilter.values)
              ChoiceChip(
                label: Text(f.label),
                selected: _filter == f,
                onSelected: (_) => setState(() => _filter = f),
              ),
          ],
        ),
        _gap,
        if (list.isEmpty) const EmptyNote('لا توجد طلبات.'),
        for (final t in list) _TripCard(t),
      ],
    );
  }
}

class _TripCard extends StatelessWidget {
  const _TripCard(this.t);

  final AdminTrip t;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (label, tone) = switch (t.status) {
      RequestStatus.open => ('بانتظار عروض (${t.offers})', StatusTone.wait),
      RequestStatus.booked => ('محجوزة', StatusTone.good),
      RequestStatus.cancelled => ('ملغاة', StatusTone.neutral),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'من ${t.from} إلى ${t.to}',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                StatusChip(label, tone: tone),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${_cityName(t.city)} · ${formatDateTime(context, t.pickupAt)}'
              ' · ${t.passengers} ركاب'
              '${t.vehicleType == null ? '' : ' · ${t.vehicleType!.nameAr}'}',
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 24,
              runSpacing: 8,
              children: [
                _Person('الشركة', t.customer, t.customerPhone),
                if (t.driver != null)
                  _Person('صاحب السيارة', t.driver!, t.driverPhone ?? ''),
                if (t.customerPrice != null)
                  _Label(
                    'السعر',
                    '${formatPrice(t.customerPrice!)} · للسائق ${formatPrice(t.driverPrice ?? 0)}',
                  ),
                if (t.payment != null) _Label('الدفع', _payLabel(t)),
                if (t.stars != null) _Label('التقييم', '${t.stars} من 5'),
              ],
            ),
            if (t.issue != null) ...[
              const SizedBox(height: 8),
              Text(
                'شكوى: ${t.issue}',
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _payLabel(AdminTrip t) {
    if (t.paidOut) return 'تم التحويل للسائق';
    return switch (t.payment!) {
      PaymentStatus.due => 'لم تدفع بعد',
      PaymentStatus.reported => 'أبلغت عن الدفع',
      PaymentStatus.confirmed => 'مدفوع',
    };
  }
}

class _Label extends StatelessWidget {
  const _Label(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        Text(value),
      ],
    );
  }
}

class _Person extends StatelessWidget {
  const _Person(this.label, this.name, this.phone);

  final String label;
  final String name;
  final String phone;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        Text(name),
        _Phone(phone),
      ],
    );
  }
}

// Nutzer -------------------------------------------------------------------

class UsersSection extends StatelessWidget {
  const UsersSection({super.key});

  @override
  Widget build(BuildContext context) {
    return AsyncView<List<AdminUserRow>>(
      load: AppScope.of(context).adminUsers,
      builder: (context, users) => _UsersList(users),
    );
  }
}

class _UsersList extends StatefulWidget {
  const _UsersList(this.users);

  final List<AdminUserRow> users;

  @override
  State<_UsersList> createState() => _UsersListState();
}

class _UsersListState extends State<_UsersList> {
  String _query = '';
  UserRole? _role;

  @override
  Widget build(BuildContext context) {
    final list = widget.users
        .where(
          (u) =>
              (_role == null || u.role == _role) &&
              _matches(_query, [u.name, u.phone, u.company]),
        )
        .toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _Search(
          hint: 'بحث بالاسم أو الرقم',
          onChanged: (v) => setState(() => _query = v),
        ),
        _gap,
        Wrap(
          spacing: 8,
          children: [
            for (final (label, role) in [
              ('الكل', null),
              ('شركات سياحة', UserRole.customer),
              ('سائقون وأصحاب سيارات', UserRole.driver),
            ])
              ChoiceChip(
                label: Text(label),
                selected: _role == role,
                onSelected: (_) => setState(() => _role = role),
              ),
          ],
        ),
        _gap,
        if (list.isEmpty) const EmptyNote('لا يوجد أحد.'),
        for (final u in list) _UserCard(u),
      ],
    );
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard(this.u);

  final AdminUserRow u;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDriver = u.role == UserRole.driver;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    u.company == null || u.company!.isEmpty
                        ? u.name
                        : '${u.name} · ${u.company}',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                if (u.blocked)
                  const StatusChip('محظور', tone: StatusTone.bad)
                else
                  StatusChip(isDriver ? 'سائق / صاحب سيارة' : 'شركة سياحة'),
              ],
            ),
            _Phone(u.phone),
            const SizedBox(height: 4),
            Text(
              isDriver
                  ? '${u.vehicles} سيارات · ${u.trips} رحلات'
                        '${u.rating == null ? '' : ' · التقييم ${u.rating!.toStringAsFixed(1)} (${u.ratings})'}'
                  : '${u.requests} طلبات',
            ),
            if (u.blocked && (u.blockReason ?? '').isNotEmpty)
              Text('سبب الحظر: ${u.blockReason}'),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                key: Key('block-${u.id}'),
                onPressed: () => _toggle(context),
                child: Text(u.blocked ? 'إلغاء الحظر' : 'حظر'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggle(BuildContext context) async {
    final backend = AppScope.of(context);
    if (u.blocked) {
      await backend.adminSetBlocked(u.phone, false);
      return;
    }
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('حظر ${u.name}؟'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'لن يستطيع الدخول أو إرسال طلبات أو عروض جديدة. الرحلات المحجوزة تبقى كما هي.',
            ),
            _gap,
            TextField(
              key: const Key('blockReason'),
              controller: reason,
              decoration: const InputDecoration(labelText: 'السبب'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('رجوع'),
          ),
          FilledButton(
            key: const Key('blockConfirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('حظر'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await backend.adminSetBlocked(u.phone, true, reason: reason.text);
    }
  }
}

// Lizenzen -----------------------------------------------------------------

class LicensesSection extends StatelessWidget {
  const LicensesSection({super.key});

  @override
  Widget build(BuildContext context) {
    final backend = AppScope.of(context);
    return AsyncView<List<ExpiringItem>>(
      load: () => backend.adminExpiring(days: 30),
      builder: (context, items) {
        final now = backend.today();
        final today = DateTime(now.year, now.month, now.day);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'تراخيص السيارات ورخص القيادة التي تنتهي خلال 30 يوماً. '
              'يصل لصاحب السيارة تذكير قبل الانتهاء بشهر وأسبوع ويوم.',
            ),
            _gap,
            if (items.isEmpty)
              const EmptyNote('لا توجد تراخيص قريبة الانتهاء.'),
            for (final i in items)
              Card(
                child: ListTile(
                  leading: Icon(
                    i.isVehicle ? Icons.directions_bus : Icons.badge_outlined,
                  ),
                  title: Text(i.title),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${i.isVehicle ? 'ترخيص السيارة' : 'رخصة القيادة'} حتى ${formatDate(context, i.expires)}',
                      ),
                      Text(i.owner),
                      _Phone(i.ownerPhone),
                    ],
                  ),
                  trailing: _daysChip(i.expires.difference(today).inDays),
                ),
              ),
          ],
        );
      },
    );
  }

  static Widget _daysChip(int days) {
    if (days < 0) return const StatusChip('منتهية', tone: StatusTone.bad);
    if (days == 0) return const StatusChip('تنتهي اليوم', tone: StatusTone.bad);
    if (days == 1) return const StatusChip('تنتهي غداً', tone: StatusTone.bad);
    return StatusChip('باقي $days يوم', tone: StatusTone.wait);
  }
}

// Beschwerden und Bewertungen ---------------------------------------------

class FeedbackSection extends StatelessWidget {
  const FeedbackSection({super.key});

  @override
  Widget build(BuildContext context) {
    final backend = AppScope.of(context);
    return AsyncView<(List<IssueItem>, List<RatingItem>)>(
      load: backend.adminFeedback,
      builder: (context, data) {
        final (issues, ratings) = data;
        final theme = Theme.of(context);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('الشكاوى', style: theme.textTheme.titleLarge),
            _gap,
            if (issues.isEmpty) const EmptyNote('لا توجد شكاوى.'),
            for (final i in issues)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(i.text, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        i.pickupAt == null
                            ? i.route
                            : '${i.route} · ${formatDateTime(context, i.pickupAt!)}',
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 24,
                        runSpacing: 8,
                        children: [
                          _Person('الشركة', i.customer, i.customerPhone),
                          _Person('صاحب السيارة', i.driver, i.driverPhone),
                        ],
                      ),
                      if (!i.paidOut)
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: TextButton(
                            key: Key('clearIssue-${i.requestId}'),
                            onPressed: () =>
                                backend.adminClearIssue(i.requestId),
                            child: const Text('تم الحل، يمكن التحويل للسائق'),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 24),
            Text('التقييمات', style: theme.textTheme.titleLarge),
            _gap,
            if (ratings.isEmpty) const EmptyNote('لا توجد تقييمات بعد.'),
            for (final r in ratings)
              Card(
                child: ListTile(
                  leading: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${r.stars}', style: theme.textTheme.titleMedium),
                      Icon(
                        Icons.star,
                        size: 20,
                        color: r.stars <= 2
                            ? theme.colorScheme.error
                            : theme.colorScheme.primary,
                      ),
                    ],
                  ),
                  title: Text('${r.driver} · ${r.route}'),
                  subtitle: Text(
                    [
                      'من ${r.customer}',
                      if ((r.comment ?? '').isNotEmpty) r.comment!,
                    ].join('\n'),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// Einstellungen ------------------------------------------------------------

class SettingsSection extends StatelessWidget {
  const SettingsSection({super.key});

  @override
  Widget build(BuildContext context) {
    return AsyncView<AdminSettings>(
      load: AppScope.of(context).adminSettings,
      builder: (context, s) => _SettingsForm(s),
    );
  }
}

class _SettingsForm extends StatefulWidget {
  const _SettingsForm(this.settings);

  final AdminSettings settings;

  @override
  State<_SettingsForm> createState() => _SettingsFormState();
}

class _SettingsFormState extends State<_SettingsForm> {
  late final _commission = TextEditingController(
    text: _num(widget.settings.commissionPercent),
  );
  late final _instapay = TextEditingController(
    text: widget.settings.instapay ?? '',
  );
  late final _wallet = TextEditingController(
    text: widget.settings.wallet ?? '',
  );
  bool _busy = false;

  static String _num(num n) =>
      n == n.roundToDouble() ? n.round().toString() : n.toString();

  @override
  void dispose() {
    _commission.dispose();
    _instapay.dispose();
    _wallet.dispose();
    super.dispose();
  }

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _save() async {
    final pct = num.tryParse(westernDigits(_commission.text.trim()));
    if (pct == null || pct < 0 || pct > 50) {
      _say('العمولة بين 0 و 50.');
      return;
    }
    setState(() => _busy = true);
    try {
      await AppScope.of(context).adminSaveSettings(
        commissionPercent: pct,
        instapay: _instapay.text,
        wallet: _wallet.text,
      );
      _say('تم الحفظ.');
    } catch (_) {
      _say('تعذر الحفظ.');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _lockOthers() async {
    final backend = AppScope.of(context);
    final n = await backend.adminLockOtherDevices();
    if (mounted) _say('تم إنهاء الدخول على $n أجهزة أخرى.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('العمولة والدفع', style: theme.textTheme.titleLarge),
        _gap,
        TextField(
          key: const Key('commission'),
          controller: _commission,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'العمولة %',
            helperText: 'تضاف على سعر السائق في العروض الجديدة.',
          ),
        ),
        _gap,
        TextField(
          key: const Key('instapay'),
          controller: _instapay,
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(labelText: 'رابط InstaPay'),
        ),
        _gap,
        TextField(
          key: const Key('wallet'),
          controller: _wallet,
          textDirection: TextDirection.ltr,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'رقم المحفظة'),
        ),
        _gap,
        FilledButton(
          key: const Key('saveSettings'),
          onPressed: _busy ? null : _save,
          child: const Text('حفظ'),
        ),
        const SizedBox(height: 32),
        Text('أجهزة الإدارة', style: theme.textTheme.titleLarge),
        _gap,
        Text(
          'الدخول مفتوح الآن على ${widget.settings.adminDevices} جهاز. '
          'كل جهاز يحتاج رمز الإدارة، والدخول ينتهي بعد 30 يوماً.',
        ),
        _gap,
        OutlinedButton(
          key: const Key('lockOthers'),
          onPressed: _lockOthers,
          child: const Text('إنهاء الدخول على كل الأجهزة الأخرى'),
        ),
      ],
    );
  }
}
