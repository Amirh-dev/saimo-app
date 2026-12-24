import 'package:flutter/material.dart';
import 'package:simo_learn/features/focus/focus_mode.dart';
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/utils/colors.dart';

/// Asks for Do Not Disturb access once, before the first timer or exam.
/// Never in the way: «فعلاً نه» (or closing it) goes on to the start.
Future<void> askFocusOnce(BuildContext context) async {
  final focus = FocusMode.instance;
  if (!focus.shouldAsk) return;
  await focus.markAsked();
  if (!context.mounted) return;
  await _show<void>(context, const _AskSheet());
}

/// The two switches of focus mode.
Future<void> showFocusSheet(BuildContext context) => _show<void>(context, const _FocusSheet());

Future<T?> _show<T>(BuildContext context, Widget body) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .86),
          padding: EdgeInsets.fromLTRB(20, 12, 20, 18 + MediaQuery.paddingOf(context).bottom),
          decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                    width: 44, height: 5, decoration: BoxDecoration(color: AppColors.gray2, borderRadius: BorderRadius.circular(100))),
              ),
              const SizedBox(height: 14),
              Flexible(child: body),
            ],
          ),
        ),
      ),
    );

Widget _title(String text) =>
    ReText(text, fontSize: 18, fontWeight: 1000, color: AppColors.black1, textAlign: TextAlign.right, overflow: TextOverflow.visible);

Widget _text(String text) => ReText(text,
    fontSize: 12.5,
    fontWeight: 600,
    color: const Color(0xFF6B6B73),
    lineHeight: 1.9,
    overflow: TextOverflow.visible,
    textAlign: TextAlign.right);

Widget _button(String label, {Key? key, required VoidCallback? onTap, bool main = true}) => SizedBox(
      height: 52,
      child: FilledButton(
        key: key,
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: main ? AppColors.primary : AppColors.gray1,
          disabledBackgroundColor: AppColors.gray2,
          shape: const StadiumBorder(),
        ),
        child: ReText(label,
            fontSize: 15, fontWeight: 1000, color: onTap == null ? AppColors.gray : (main ? Colors.white : AppColors.black1)),
      ),
    );

// -------------------------------------------------------------- first ask

class _AskSheet extends StatefulWidget {
  const _AskSheet();

  @override
  State<_AskSheet> createState() => _AskSheetState();
}

class _AskSheetState extends State<_AskSheet> {
  final _focus = FocusMode.instance;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_check);
  }

  @override
  void dispose() {
    _focus.removeListener(_check);
    super.dispose();
  }

  /// Back from the settings with the permission given: straight to the start.
  void _check() {
    if (!mounted || !_focus.quietReady) return;
    _focus.removeListener(_check);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: .1), shape: BoxShape.circle),
                child: const Icon(Icons.notifications_off_rounded, color: AppColors.primary, size: 28),
              ),
            ),
            const SizedBox(height: 14),
            _title('موقع درس، گوشیت ساکت باشه؟'),
            const SizedBox(height: 4),
            _text('تا وقتی تایمر یا آزمون روشنه، اعلان برنامه‌های دیگه بی‌صدا می‌شه و بعدش گوشیت خودش برمی‌گرده به حالت قبل. '
                'تو صفحه‌ای که باز می‌شه، سایمو رو روشن کن و برگرد.'),
            const SizedBox(height: 16),
            _button('روشنش می‌کنم', key: const ValueKey('focus-ask-open'), onTap: () => _focus.open(FocusNeed.quiet)),
            const SizedBox(height: 8),
            _button('فعلاً نه', key: const ValueKey('focus-ask-later'), main: false, onTap: () => Navigator.of(context).pop()),
          ],
        ),
      );
}

// --------------------------------------------------------------- settings

class _FocusSheet extends StatelessWidget {
  const _FocusSheet();

  Future<void> _toggleQuiet() async {
    final focus = FocusMode.instance;
    if (focus.quietReady) return focus.setQuiet(false);
    await focus.setQuiet(true);
    if (!focus.quietReady) await focus.open(FocusNeed.quiet);
  }

  Future<void> _toggleLock(BuildContext context) async {
    final focus = FocusMode.instance;
    if (focus.lockReady) return focus.setLock(false);
    if (focus.lockNeeds.isNotEmpty) {
      await _show<void>(context, const _LockNeedsSheet());
      if (focus.lockNeeds.isNotEmpty || !context.mounted) return;
    }
    if (focus.lockedApps.isEmpty) {
      await _show<void>(context, const FocusAppsSheet());
      if (focus.lockedApps.isEmpty) return;
    }
    await focus.setLock(true);
  }

  @override
  Widget build(BuildContext context) {
    final focus = FocusMode.instance;
    return ListenableBuilder(
      listenable: focus,
      builder: (context, _) => SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _title('حالت تمرکز'),
            const SizedBox(height: 4),
            _text('فقط وقتی تایمر یا آزمون روشنه کار می‌کنه. با توقف یا استراحت، همه‌چی برمی‌گرده به حالت قبل.'),
            const SizedBox(height: 14),
            _SwitchRow(
              key: const ValueKey('focus-quiet'),
              icon: Icons.notifications_off_rounded,
              title: 'بی‌صدا کردن بقیه‌ی برنامه‌ها',
              hint: focus.quiet && !focus.quietReady ? 'اجازه‌ش داده نشده. بزن تا روشنش کنی.' : 'زنگ ساعت و اعلان‌های خود سایمو سر جاشونن.',
              value: focus.quietReady,
              onTap: _toggleQuiet,
            ),
            const SizedBox(height: 10),
            _SwitchRow(
              key: const ValueKey('focus-lock'),
              icon: Icons.lock_rounded,
              title: 'قفل برنامه‌های دیگه',
              hint: 'برنامه‌هایی که خودت انتخاب می‌کنی باز نمی‌شن.',
              value: focus.lockReady,
              onTap: () => _toggleLock(context),
            ),
            if (focus.lockReady) ...[
              const SizedBox(height: 10),
              _button('${focus.lockedApps.length} برنامه قفل می‌شه، تغییرش بده',
                  key: const ValueKey('focus-apps'), main: false, onTap: () => _show<void>(context, const FocusAppsSheet())),
            ],
          ],
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({super.key, required this.icon, required this.title, required this.hint, required this.value, required this.onTap});

  final IconData icon;
  final String title;
  final String hint;
  final bool value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        toggled: value,
        child: Material(
          color: AppColors.gray1,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                Icon(icon, size: 22, color: AppColors.black1),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    ReText(title, fontSize: 14, fontWeight: 900, color: AppColors.black1, textAlign: TextAlign.right),
                    const SizedBox(height: 2),
                    ReText(hint,
                        fontSize: 11.5,
                        fontWeight: 600,
                        color: AppColors.gray,
                        textAlign: TextAlign.right,
                        lineHeight: 1.6,
                        overflow: TextOverflow.visible),
                  ]),
                ),
                const SizedBox(width: 10),
                IgnorePointer(child: Switch(value: value, activeTrackColor: AppColors.primary, onChanged: (_) {})),
              ]),
            ),
          ),
        ),
      );
}

/// On the exam's first page: whether the phone will be quiet, and the way to
/// the switches. Hidden where focus mode does not exist.
class FocusEntryCard extends StatelessWidget {
  const FocusEntryCard({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: FocusMode.instance,
        builder: (context, _) {
          final focus = FocusMode.instance;
          if (!focus.available) return const SizedBox.shrink();
          final state = switch ((focus.quietReady, focus.lockReady)) {
            (true, true) => 'بقیه‌ی برنامه‌ها بی‌صدا و قفل می‌شن',
            (true, false) => 'بقیه‌ی برنامه‌ها بی‌صدا می‌شن',
            (false, true) => 'برنامه‌ها قفل می‌شن',
            _ => 'خاموشه',
          };
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Material(
              color: AppColors.whiteSec,
              borderRadius: BorderRadius.circular(24),
              child: InkWell(
                key: const ValueKey('focus-entry'),
                borderRadius: BorderRadius.circular(24),
                onTap: () => showFocusSheet(context),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    const Icon(Icons.notifications_off_rounded, size: 22, color: AppColors.black1),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const ReText('حالت تمرکز', fontSize: 14, fontWeight: 900, color: AppColors.black1, textAlign: TextAlign.right),
                        ReText(state, fontSize: 12, fontWeight: 600, color: AppColors.gray, textAlign: TextAlign.right),
                      ]),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: AppColors.gray),
                  ]),
                ),
              ),
            ),
          );
        },
      );
}

// ----------------------------------------------------- app lock: settings

class _LockNeedsSheet extends StatefulWidget {
  const _LockNeedsSheet();

  @override
  State<_LockNeedsSheet> createState() => _LockNeedsSheetState();
}

class _LockNeedsSheetState extends State<_LockNeedsSheet> {
  final _focus = FocusMode.instance;

  /// Stay listed, ticked, once they are done.
  late final List<FocusNeed> _needs = _focus.lockNeeds;

  static (String, String) _copy(FocusNeed need) => switch (need) {
        FocusNeed.quiet => ('مزاحم نشوید', ''),
        FocusNeed.usage => ('دسترسی به میزان استفاده', 'که بفهمیم کدوم برنامه باز شده'),
        FocusNeed.overlay => ('نمایش روی برنامه‌های دیگه', 'که صفحه‌ی قفل رو نشون بدیم'),
        FocusNeed.popup => ('نمایش پنجره در پس‌زمینه', 'تو «سایر مجوزها» روشنش کن'),
      };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _focus,
        builder: (context, _) {
          final left = _focus.lockNeeds;
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _title('برای قفل کردن برنامه‌ها'),
                const SizedBox(height: 4),
                _text('این‌ها رو روشن کن. هر کدوم رو بزنی صفحه‌ش باز می‌شه، سایمو رو روشن کن و برگرد. '
                    'اسم برنامه‌هات فقط روی گوشی خودت می‌مونه.'),
                const SizedBox(height: 14),
                for (final need in _needs) ...[
                  _needRow(need, done: !left.contains(need)),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 8),
                _button('ادامه', key: const ValueKey('focus-needs-done'), onTap: left.isEmpty ? () => Navigator.of(context).pop() : null),
              ],
            ),
          );
        },
      );

  Widget _needRow(FocusNeed need, {required bool done}) {
    final (title, hint) = _copy(need);
    return Material(
      color: AppColors.gray1,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: ValueKey('focus-need-${need.name}'),
        borderRadius: BorderRadius.circular(18),
        onTap: done ? null : () => _focus.open(need),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ReText(title, fontSize: 13.5, fontWeight: 800, color: AppColors.black1, textAlign: TextAlign.right),
                const SizedBox(height: 2),
                ReText(hint, fontSize: 11.5, color: AppColors.gray, textAlign: TextAlign.right),
              ]),
            ),
            const SizedBox(width: 8),
            if (done)
              const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 24)
            else
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(999)),
                child: const ReText('روشن کن', fontSize: 12, fontWeight: 800, color: Colors.white),
              ),
          ]),
        ),
      ),
    );
  }
}

// --------------------------------------------------------- app lock: apps

/// Which apps to lock. The first time, games, messengers and feeds are
/// already ticked.
class FocusAppsSheet extends StatefulWidget {
  const FocusAppsSheet({super.key});

  @override
  State<FocusAppsSheet> createState() => _FocusAppsSheetState();
}

class _FocusAppsSheetState extends State<FocusAppsSheet> {
  final _focus = FocusMode.instance;
  List<PhoneApp>? _apps;
  bool _failed = false;
  Set<String> _picked = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final apps = [...await _focus.apps()];
      if (!mounted) return;
      final before = _focus.lockedApps;
      // Uninstalled apps drop out.
      final picked = {
        for (final a in apps)
          if (before.isEmpty ? a.distracting : before.contains(a.id)) a.id,
      };
      int rank(PhoneApp a) => picked.contains(a.id) ? 0 : (a.distracting ? 1 : 2);
      apps.sort((a, b) {
        final byRank = rank(a).compareTo(rank(b));
        return byRank != 0 ? byRank : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
      setState(() {
        _apps = apps;
        _picked = picked;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _toggle(String id) => setState(() => _picked.contains(id) ? _picked.remove(id) : _picked.add(id));

  Future<void> _save() async {
    await _focus.setLockedApps(_picked);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final apps = _apps;
    final all = apps != null && _picked.length == apps.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(child: _title('کدوم‌ها قفل بشن؟')),
          if (apps != null)
            TextButton(
              key: const ValueKey('focus-apps-all'),
              onPressed: () => setState(() => _picked = all ? {} : {for (final a in apps) a.id}),
              child: ReText(all ? 'هیچ‌کدوم' : 'همه', fontSize: 13, fontWeight: 900, color: AppColors.black1),
            ),
        ]),
        _text('تماس، پیامک، ساعت و تنظیمات همیشه باز می‌مونن.'),
        const SizedBox(height: 8),
        if (_failed) ...[
          _text('لیست برنامه‌ها باز نشد.'),
          const SizedBox(height: 12),
          _button('دوباره امتحان کن', main: false, onTap: _load),
        ] else if (apps == null)
          const SizedBox(height: 160, child: Center(child: ReDotsLoader(color: AppColors.black1)))
        else ...[
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: apps.length,
              itemBuilder: (_, i) => _row(apps[i]),
            ),
          ),
          const SizedBox(height: 12),
          _button(_picked.isEmpty ? 'یه برنامه انتخاب کن' : 'قفل کردن ${_picked.length} برنامه',
              key: const ValueKey('focus-apps-save'), onTap: _picked.isEmpty ? null : _save),
        ],
      ],
    );
  }

  Widget _row(PhoneApp app) {
    final on = _picked.contains(app.id);
    return Semantics(
      checked: on,
      child: InkWell(
        key: ValueKey('focus-app-${app.id}'),
        borderRadius: BorderRadius.circular(16),
        onTap: () => _toggle(app.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
          child: Row(children: [
            SizedBox(
              width: 38,
              height: 38,
              child: app.icon == null
                  ? const Icon(Icons.apps_rounded, color: AppColors.gray)
                  : Image.memory(app.icon!, gaplessPlayback: true, cacheWidth: 96),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ReText(app.name,
                  isPersian: false, fontSize: 14, fontWeight: 800, color: AppColors.black1, textAlign: TextAlign.right, maxLines: 1),
            ),
            const SizedBox(width: 8),
            Icon(on ? Icons.check_circle_rounded : Icons.circle_outlined, color: on ? AppColors.black1 : AppColors.gray2, size: 26),
          ]),
        ),
      ),
    );
  }
}
