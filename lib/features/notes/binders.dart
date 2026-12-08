import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/own_notes.dart';

/// The curriculum tree read as subject → chapter → topic, for «دفتر»s: the
/// shelf keeps one binder per subject, and a new note is filed by picking
/// its subject, chapter and topic.
///
/// The admin's tree can be deeper on top (major, grade). A subject is a node
/// two levels above the leaves (its children are chapters, theirs topics);
/// a tree with no such node uses the nodes right above the leaves.
class CurriculumIndex {
  CurriculumIndex(List<CurriculumNode> tree) {
    for (final n in tree) {
      _byId[n.id] = n;
    }
    for (final n in tree) {
      final p = n.parentId;
      if (p != null && _byId.containsKey(p)) (_children[p] ??= []).add(n);
    }
    for (final n in tree) {
      _height(n.id);
    }
    var subjects = [
      for (final n in tree)
        if (_heights[n.id] == 2) n
    ];
    if (subjects.isEmpty) {
      subjects = [
        for (final n in tree)
          if (_heights[n.id] == 1) n
      ];
    }
    this.subjects = subjects;
    _subjectIds = {for (final s in subjects) s.id};
    _labels = _makeLabels(subjects);
  }

  final _byId = <String, CurriculumNode>{};
  final _children = <String, List<CurriculumNode>>{};
  final _heights = <String, int>{};

  /// The subjects (binders), in the tree's order.
  late final List<CurriculumNode> subjects;
  late final Set<String> _subjectIds;
  late final Map<String, String> _labels;

  bool get isEmpty => subjects.isEmpty;

  CurriculumNode? node(String? id) => id == null ? null : _byId[id];

  int _height(String id) {
    final kept = _heights[id];
    if (kept != null) return kept;
    _heights[id] = 0; // guards against a loop in bad data
    var h = 0;
    for (final c in _children[id] ?? const <CurriculumNode>[]) {
      final ch = _height(c.id) + 1;
      if (ch > h) h = ch;
    }
    return _heights[id] = h;
  }

  List<CurriculumNode> children(String id) => _children[id] ?? const [];

  /// A subject's name on the shelf; subjects with the same title (one per
  /// major, say) get the closest place that tells them apart: «فیزیک ۳ (تجربی)».
  String label(CurriculumNode subject) => _labels[subject.id] ?? subject.title;

  Map<String, String> _makeLabels(List<CurriculumNode> subjects) {
    final out = <String, String>{};
    final byTitle = <String, List<CurriculumNode>>{};
    for (final s in subjects) {
      (byTitle[s.title.trim()] ??= []).add(s);
    }
    for (final same in byTitle.values) {
      if (same.length == 1) {
        out[same.first.id] = same.first.title.trim();
        continue;
      }
      // The nearest ancestor level where their titles differ.
      final chains = [for (final s in same) _ancestors(s)];
      String? Function(int) at(int i) => (k) => k < chains[i].length ? chains[i][k].title.trim() : null;
      var level = -1;
      for (var k = 0; k < 8 && level < 0; k++) {
        final names = {for (var i = 0; i < same.length; i++) at(i)(k)};
        if (names.length == same.length && !names.contains(null)) level = k;
      }
      for (var i = 0; i < same.length; i++) {
        final extra = level < 0 ? null : at(i)(level);
        out[same[i].id] = extra == null ? same[i].title.trim() : '${same[i].title.trim()} ($extra)';
      }
    }
    return out;
  }

  /// Parents of [n], nearest first.
  List<CurriculumNode> _ancestors(CurriculumNode n) {
    final out = <CurriculumNode>[];
    var p = node(n.parentId);
    while (p != null && out.length < 16) {
      out.add(p);
      p = node(p.parentId);
    }
    return out;
  }

  /// Where node [id] sits: its subject, chapter and topic (deeper nodes count
  /// as their topic). Null when it isn't under a subject.
  TreePlace? place(String? id) {
    final n = node(id);
    if (n == null) return null;
    final path = [n, ..._ancestors(n)].reversed.toList(); // root first
    final i = path.indexWhere((p) => _subjectIds.contains(p.id));
    if (i < 0) return null;
    return TreePlace(
      subject: path[i],
      chapter: i + 1 < path.length ? path[i + 1] : null,
      topic: i + 2 < path.length ? path[i + 2] : null,
    );
  }

  /// The deepest node of a place, the one a note is filed under.
  static String nodeOf(CurriculumNode subject, CurriculumNode? chapter, CurriculumNode? topic) => (topic ?? chapter ?? subject).id;
}

/// A subject, and maybe a chapter and topic under it.
class TreePlace {
  const TreePlace({required this.subject, this.chapter, this.topic});
  final CurriculumNode subject;
  final CurriculumNode? chapter;
  final CurriculumNode? topic;
}

/// One subject's notes: the student's own and the bought ones.
class Binder {
  Binder({required this.subject, required this.label});

  /// Null for «بقیه»: notes filed nowhere (or outside every subject).
  final CurriculumNode? subject;
  final String label;
  final own = <OwnNote>[];
  final bought = <StoreNote>[];

  int get count => own.length + bought.length;

  /// Chapters with at least one note.
  int chapters(CurriculumIndex index) {
    final ids = <String>{};
    for (final id in [for (final n in own) n.nodeId, for (final n in bought) n.nodeId]) {
      final c = index.place(id)?.chapter;
      if (c != null) ids.add(c.id);
    }
    return ids.length;
  }
}

/// The shelf's binders: one per subject that holds a note, in the tree's
/// order, then «بقیه» (null subject) for the rest when there is any.
List<Binder> buildBinders(CurriculumIndex index, List<OwnNote> own, List<StoreNote> bought) {
  final bySubject = <String, Binder>{};
  final loose = Binder(subject: null, label: 'بقیه');
  Binder target(String? nodeId) {
    final p = index.place(nodeId);
    if (p == null) return loose;
    return bySubject[p.subject.id] ??= Binder(subject: p.subject, label: index.label(p.subject));
  }

  for (final n in own) {
    target(n.nodeId).own.add(n);
  }
  for (final n in bought) {
    target(n.nodeId).bought.add(n);
  }
  final order = {for (var i = 0; i < index.subjects.length; i++) index.subjects[i].id: i};
  final out = bySubject.values.toList()..sort((a, b) => order[a.subject!.id]!.compareTo(order[b.subject!.id]!));
  if (loose.count > 0) out.add(loose);
  return out;
}

/// What a chapter of a binder holds, for the binder page.
class ChapterView {
  ChapterView(this.chapter);
  final CurriculumNode chapter;

  /// Notes filed on the chapter itself.
  final own = <OwnNote>[];
  final bought = <StoreNote>[];

  /// Its topics in order, each with its notes (empty: not written yet).
  final topics = <TopicView>[];

  int get filledTopics => topics.where((t) => t.count > 0).length;
  int get count => own.length + bought.length + topics.fold(0, (s, t) => s + t.count);
}

class TopicView {
  TopicView(this.topic);
  final CurriculumNode topic;
  final own = <OwnNote>[];
  final bought = <StoreNote>[];
  int get count => own.length + bought.length;
}

/// A binder laid out by the textbook: notes on the subject itself, then
/// every chapter with its topics.
class BinderLayout {
  BinderLayout(CurriculumIndex index, Binder binder) {
    final subject = binder.subject!;
    for (final c in index.children(subject.id)) {
      final view = ChapterView(c);
      for (final t in index.children(c.id)) {
        view.topics.add(TopicView(t));
      }
      chapters.add(view);
    }
    final byChapter = {for (final c in chapters) c.chapter.id: c};
    for (final n in binder.own) {
      final p = index.place(n.nodeId);
      final c = p?.chapter == null ? null : byChapter[p!.chapter!.id];
      if (c == null) {
        own.add(n);
      } else if (p!.topic == null) {
        c.own.add(n);
      } else {
        c.topics.firstWhere((t) => t.topic.id == p.topic!.id).own.add(n);
      }
    }
    for (final n in binder.bought) {
      final p = index.place(n.nodeId);
      final c = p?.chapter == null ? null : byChapter[p!.chapter!.id];
      if (c == null) {
        bought.add(n);
      } else if (p!.topic == null) {
        c.bought.add(n);
      } else {
        c.topics.firstWhere((t) => t.topic.id == p.topic!.id).bought.add(n);
      }
    }
  }

  /// Notes filed on the subject as a whole.
  final own = <OwnNote>[];
  final bought = <StoreNote>[];
  final chapters = <ChapterView>[];

  int get topics => chapters.fold(0, (s, c) => s + c.topics.length);
  int get filledTopics => chapters.fold(0, (s, c) => s + c.filledTopics);
}

/// Topics (or chapters, in a tree without topics) that already have a note,
/// to tick them in the new-note sheet.
Set<String> filledNodes(List<OwnNote> own, List<StoreNote> bought) => {
      for (final n in own)
        if (n.nodeId != null) n.nodeId!,
      for (final n in bought)
        if (n.nodeId != null) n.nodeId!,
    };
