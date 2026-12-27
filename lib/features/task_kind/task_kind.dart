import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/utils/_utils.dart';

/// What kind of work a task is. There is no field for it on the server: it
/// is one of the server's activity tags, shown as its own row instead of a
/// tag chip. A task may be more than one kind; one with none of these tags
/// counts as [study].
enum TaskKind {
  study('مطالعه', 'مطالعه', 'مطالعه', Icons.menu_book_rounded),
  test('آزمون / تست', 'تست و سوال', 'تست', Icons.fact_check_outlined),
  review('مرور', 'مرور', 'مرور', Icons.refresh_rounded);

  const TaskKind(this.tag, this.label, this.short, this.icon);

  /// The server's tag, as [canonicalKindTag] writes names.
  final String tag;
  final String label;

  /// In running text and the task list: «۴۵ دقیقه تست».
  final String short;
  final IconData icon;

  static TaskKind? ofTag(String name) {
    final canonical = canonicalKindTag(name);
    for (final kind in values) {
      if (kind.tag == canonical) return kind;
    }
    return null;
  }
}

/// A tag name in the server's form (its canonicalizeTagName): Persian
/// letters, lower case, single spaces.
String canonicalKindTag(String name) => name
    .replaceAll('ي', 'ی')
    .replaceAll('ك', 'ک')
    .toLowerCase()
    .split(RegExp(r'\s+'))
    .where((word) => word.isNotEmpty)
    .join(' ');

bool isKindTag(String name) => TaskKind.ofTag(name) != null;

/// The kinds [tags] name, in [TaskKind] order; [TaskKind.study] when none.
List<TaskKind> kindsOfTags(Iterable<String> tags) {
  final found = {for (final tag in tags) TaskKind.ofTag(tag)}..remove(null);
  if (found.isEmpty) return const [TaskKind.study];
  return [for (final kind in TaskKind.values) if (found.contains(kind)) kind];
}

/// [tags] without the kind tags, for showing as subjects.
List<String> withoutKindTags(Iterable<String> tags) =>
    [for (final tag in tags) if (!isKindTag(tag)) tag];

/// [tags] with a kind tag: «مطالعه» added when there is none, so every task
/// saved says what it is.
List<String> withKindTag(Iterable<String> tags) {
  final list = [...tags];
  if (!list.any(isKindTag)) list.add(TaskKind.study.tag);
  return list;
}

/// «مطالعه»، «مطالعه و تست»، «مطالعه، تست و مرور».
String kindsText(List<TaskKind> kinds) {
  final words = [for (final kind in kinds) kind.short];
  if (words.length <= 1) return words.join();
  return '${words.sublist(0, words.length - 1).join('، ')} و ${words.last}';
}

/// The three kinds as pills; more than one may be on, never none.
class TaskKindRow extends StatelessWidget {
  const TaskKindRow({
    super.key,
    required this.selected,
    required this.onToggle,
    this.keyPrefix = 'task-kind',
    this.showLabel = true,
  });

  final List<TaskKind> selected;
  final ValueChanged<TaskKind> onToggle;
  final String keyPrefix;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showLabel) ...[
            const Row(
              children: [
                ReText('چه کاری؟', fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.black1),
                Spacer(),
                ReText('می‌تونی چندتا رو بزنی', fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.gray),
              ],
            ).hMargin(4),
            const SizedBox(height: 10),
          ],
          Row(
            children: [
              for (final (i, kind) in TaskKind.values.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _KindPill(
                    key: ValueKey('$keyPrefix-${kind.name}'),
                    kind: kind,
                    on: selected.contains(kind),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onToggle(kind);
                    },
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _KindPill extends StatelessWidget {
  const _KindPill({super.key, required this.kind, required this.on, required this.onTap});

  final TaskKind kind;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = on ? AppColors.onDark : const ThemeColor(0xFF6B6E7B, 0xFFA5ACCB);
    return Semantics(
      button: true,
      selected: on,
      label: kind.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              height: 48,
              decoration: BoxDecoration(
                color: on ? AppColors.inverse : AppColors.white,
                borderRadius: BorderRadius.circular(100),
                border: Border.all(color: on ? AppColors.black1 : AppColors.gray2, width: 1.5),
                boxShadow: on
                    ? [BoxShadow(color: AppColors.scrim.withValues(alpha: 0.2), blurRadius: 10, offset: const Offset(0, 4))]
                    : null,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(kind.icon, size: 18, color: color),
                  const SizedBox(width: 5),
                  Flexible(
                    child: ReText(kind.label, fontSize: 13, fontWeight: FontWeight.w900, color: color, maxLines: 1),
                  ),
                ],
              ),
            ),
            if (on)
              PositionedDirectional(
                top: -4,
                start: -2,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: AppColors.success,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.white, width: 2),
                  ),
                  child: const Icon(Icons.check_rounded, size: 11, color: AppColors.onDark),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// «[icon] تست» before a task's subject in lists.
class TaskKindLabel extends StatelessWidget {
  const TaskKindLabel({super.key, required this.kinds, this.fontSize = 11.5, this.color = AppColors.black1});

  final List<TaskKind> kinds;
  final double fontSize;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      textDirection: TextDirection.rtl,
      children: [
        for (final kind in kinds) Icon(kind.icon, size: fontSize + 2, color: color),
        const SizedBox(width: 3),
        ReText(kindsText(kinds), fontSize: fontSize, fontWeight: FontWeight.w800, color: color, maxLines: 1),
      ],
    );
  }
}

/// Tag names from a task's `tags`, whether names or the server's tag maps.
List<String> tagNamesOf(Object? tags) {
  if (tags is! List) return const [];
  return [
    for (final tag in tags)
      if (tag is String)
        tag
      else if (tag is Map && tag['name'] is String)
        tag['name'] as String,
  ];
}

/// The tags to save when a session is named afterwards: the [named] tags
/// for its subject, and the kind it was started as ([started], its tags
/// until then). The kind is not asked again, so the title cannot change it.
List<String> namedSessionTags(List<String> named, Object? started) => [
      ...withoutKindTags(named),
      ...[for (final kind in kindsOfTags(tagNamesOf(started))) kind.tag],
    ];

/// Whether a task with these `tags` is (also) answering test questions, so
/// its report asks for the counts straight away.
bool isTestTask(Object? tags) =>
    kindsOfTags(tagNamesOf(tags)).contains(TaskKind.test);
