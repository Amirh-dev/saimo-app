/// The friendly way to write a formula, and its conversion to TeX.
///
/// The formula sheet lets a student write `v_av = dv / dt` or
/// `sqrt(a^2 + b^2)`; notes store the TeX (`$…$`, see math_text.dart). Both
/// directions live here so a saved formula can be opened again.
///
/// What the source understands:
///  * `a / b` is a fraction. Its two sides are the run of letters and digits
///    touching the slash (`dv/dt`, `2g`, `x^2`) or a bracket group
///    (`(a+b)/(c)`); a space ends a side.
///  * `^` and `_` are a power and a subscript. A subscript of two or more
///    letters is upright (`v_av`), like a label; `^` takes one letter, a number
///    or a bracket group.
///  * `sqrt(…)` or `√x`, `vec(v)`, `hat(i)`, `bar(x)`, `abs(x)`.
///  * Greek by name (`theta`, `pi`, `Delta`; `delta` also means Δ, the usual
///    change) or by letter, `* × ÷ <= >= != ~=`, `"m/s"` for upright text.
///  * TeX itself passes through, so `\frac{a}{b}` works too.
///  * `▢` is an empty slot the sheet leaves for the student to fill.
library;

/// The mark of an empty slot in a formula source.
const formulaSlot = '▢';

class FormulaSource {
  /// The TeX for [src]. With [previewSlots] an empty slot is drawn as a
  /// coloured box; without it a slot is dropped.
  static String toTex(String src, {bool previewSlots = false}) => _ToTex(src, previewSlots).run();

  /// The source for a TeX formula, as close to what a student would have
  /// typed as the supported pieces allow; anything else stays TeX.
  static String fromTex(String tex) => _FromTex(tex).run();

  static bool hasSlot(String src) => src.contains(formulaSlot);

  /// The TeX of a one-character symbol (Δ → Delta), or null.
  static String? texOfSymbol(String symbol) => _unicodeToTex[symbol];

  /// The letter a Greek name stands for (`theta` → θ), or null.
  static String? symbolFor(String name) {
    final tex = _greekNames[name];
    return tex == null ? null : _texToUnicode[tex];
  }

}

const _slotTex = r'\textcolor{#F14922}{\square}';

/// Greek by name. Lowercase `delta` is Δ on purpose: a change in a quantity.
const _greekNames = {
  'alpha': r'\alpha',
  'beta': r'\beta',
  'gamma': r'\gamma',
  'delta': r'\Delta',
  'epsilon': r'\varepsilon',
  'theta': r'\theta',
  'lambda': r'\lambda',
  'mu': r'\mu',
  'nu': r'\nu',
  'pi': r'\pi',
  'rho': r'\rho',
  'sigma': r'\sigma',
  'tau': r'\tau',
  'phi': r'\varphi',
  'omega': r'\omega',
  'Delta': r'\Delta',
  'Gamma': r'\Gamma',
  'Theta': r'\Theta',
  'Lambda': r'\Lambda',
  'Sigma': r'\Sigma',
  'Phi': r'\Phi',
  'Omega': r'\Omega',
  'Pi': r'\Pi',
  'inf': r'\infty',
  'infty': r'\infty',
};

/// Names that may be followed by more letters (`Deltax`); the short ones
/// would eat ordinary variables (`pi` in `api`).
bool _prefixOk(String name) => name.length >= 5;

/// Characters that stand for a TeX command, both ways.
const _unicodeToTex = {
  'Δ': r'\Delta',
  'Γ': r'\Gamma',
  'Θ': r'\Theta',
  'Λ': r'\Lambda',
  'Σ': r'\Sigma',
  'Φ': r'\Phi',
  'Ω': r'\Omega',
  'Π': r'\Pi',
  'α': r'\alpha',
  'β': r'\beta',
  'γ': r'\gamma',
  'δ': r'\delta',
  'ε': r'\varepsilon',
  'θ': r'\theta',
  'λ': r'\lambda',
  'μ': r'\mu',
  'ν': r'\nu',
  'π': r'\pi',
  'ρ': r'\rho',
  'σ': r'\sigma',
  'τ': r'\tau',
  'φ': r'\varphi',
  'ω': r'\omega',
  '∞': r'\infty',
  '×': r'\times',
  '÷': r'\div',
  '±': r'\pm',
  '≤': r'\le',
  '≥': r'\ge',
  '≠': r'\ne',
  '≈': r'\approx',
  '→': r'\to',
  '·': r'\cdot',
};

/// Commands that read better as the character in the source. Includes the
/// spellings TeX has for the same thing.
final _texToUnicode = <String, String>{
  for (final e in _unicodeToTex.entries) e.value: e.key,
  r'\phi': 'φ',
  r'\epsilon': 'ε',
  r'\leq': '≤',
  r'\geq': '≥',
  r'\neq': '≠',
  r'\simeq': '≈',
  r'\rightarrow': '→',
  r'\dots': '…',
};

const _functions = {'sin', 'cos', 'tan', 'cot', 'log', 'ln', 'exp'};
const _wrappers = {'sqrt', 'vec', 'hat', 'bar', 'abs'};

bool _isSpace(String c) => c == ' ' || c == '\t' || c == '\n' || c == '\r' || c == '‌' || c == ' ';
bool _isLetter(String c) => RegExp(r'[A-Za-z]').hasMatch(c);
bool _isDigit(String c) => RegExp(r'[0-9۰-۹٠-٩]').hasMatch(c);
bool _isPersian(String c) => RegExp(r'[؀-ۿ]').hasMatch(c) && !_isDigit(c);

String _asciiDigits(String s) => s.replaceAllMapped(RegExp(r'[۰-۹٠-٩]'), (m) {
      final u = m[0]!.codeUnitAt(0);
      return String.fromCharCode(u >= 0x06F0 ? u - 0x06F0 + 48 : u - 0x0660 + 48);
    });

/// One piece of a converted formula. A [run] can be a side of a fraction;
/// [inner] is set when the piece is exactly one bracket group.
class _Item {
  _Item(this.tex, {this.run = false, this.inner});
  final String tex;
  final bool run;
  final String? inner;
}

class _ToTex {
  _ToTex(this.s, this.preview);

  final String s;
  final bool preview;
  int i = 0;

  String get _slot => preview ? _slotTex : '';

  String run() => _join(_seq(null)).trim();

  String _join(List<_Item> items) => items.map((e) => e.tex).join(' ');

  bool _end(String? close) => i >= s.length || (close != null && s[i] == close);

  List<_Item> _seq(String? close) {
    final items = <_Item>[];
    var glued = false;
    while (!_end(close)) {
      final c = s[i];
      if (_isSpace(c)) {
        i++;
        glued = false;
        continue;
      }
      if (c == '/') {
        i++;
        _fraction(items);
        glued = false;
        continue;
      }
      if (')]}'.contains(c)) {
        // A stray closer: show it, don't loop.
        i++;
        items.add(_Item(c));
        glued = false;
        continue;
      }
      final a = _atom();
      if (a == null) continue;
      if (a.run && glued && items.isNotEmpty && items.last.run) {
        final last = items.removeLast();
        items.add(_Item('${last.tex} ${a.tex}', run: true));
      } else {
        items.add(a);
      }
      glued = a.run;
    }
    return items;
  }

  void _fraction(List<_Item> items) {
    String top;
    if (items.isNotEmpty && items.last.run) {
      final t = items.removeLast();
      top = t.inner ?? t.tex;
    } else {
      top = _slot;
    }
    while (i < s.length && _isSpace(s[i])) {
      i++;
    }
    final parts = <_Item>[];
    while (i < s.length && !_isSpace(s[i]) && !'/)]}'.contains(s[i])) {
      final save = i;
      final a = _atom();
      if (a == null || !a.run) {
        i = save;
        break;
      }
      parts.add(a);
    }
    final bottom = parts.isEmpty ? _slot : (parts.length == 1 && parts.first.inner != null ? parts.first.inner! : _join(parts));
    items.add(_Item(r'\frac{' '$top}{$bottom}', run: true));
  }

  /// One atom with its scripts, or null when nothing was consumed.
  _Item? _atom() {
    if (i >= s.length) return null;
    final c = s[i];
    if (c == '^' || c == '_') return _scripts(_Item('{}', run: true));
    final base = _base();
    if (base == null) return null;
    return base.run ? _scripts(base) : base;
  }

  _Item? _base() {
    final c = s[i];
    if (c == formulaSlot) {
      i++;
      return _Item(_slot, run: true);
    }
    if (c == r'$') {
      i++;
      return null;
    }
    if (_isDigit(c) || (c == '.' && i + 1 < s.length && _isDigit(s[i + 1]))) return _number();
    if (_isLetter(c)) return _word();
    if (_isPersian(c)) {
      final start = i;
      while (i < s.length && (_isPersian(s[i]) || s[i] == '‌')) {
        i++;
      }
      return _Item(r'\text{' '${s.substring(start, i)}}', run: true);
    }
    switch (c) {
      case '(':
      case '[':
        final close = c == '(' ? ')' : ']';
        i++;
        final inner = _join(_seq(close)).trim();
        if (i < s.length && s[i] == close) i++;
        final big = inner.contains(r'\frac');
        final open = big ? r'\left' '$c' : c;
        final shut = big ? r'\right' '$close' : close;
        return _Item('$open$inner$shut', run: true, inner: inner);
      case '{':
        i++;
        final inner = _join(_seq('}')).trim();
        if (i < s.length && s[i] == '}') i++;
        return _Item('{$inner}', run: true);
      case r'\':
        return _command();
      case '"':
        final end = s.indexOf('"', i + 1);
        final text = s.substring(i + 1, end < 0 ? s.length : end);
        i = end < 0 ? s.length : end + 1;
        return _Item(r'\mathrm{' '$text}', run: true);
      case '√':
        i++;
        final arg = _argument();
        return _Item(r'\sqrt{' '$arg}', run: true);
      case '°':
        i++;
        return _Item(r'^{\circ}');
    }
    final named = _unicodeToTex[c];
    if (named != null) {
      i++;
      // Letters can take scripts and join a run; signs cannot.
      final sign = '×÷±≤≥≠≈→·'.contains(c);
      return _Item('$named ', run: !sign);
    }
    return _operator();
  }

  _Item _number() {
    final start = i;
    while (i < s.length && _isDigit(s[i])) {
      i++;
    }
    if (i + 1 < s.length && (s[i] == '.' || s[i] == '٫') && _isDigit(s[i + 1])) {
      i++;
      while (i < s.length && _isDigit(s[i])) {
        i++;
      }
    }
    return _Item(_asciiDigits(s.substring(start, i)).replaceAll('٫', '.'), run: true);
  }

  /// A letter, or a name (Greek, sin, sqrt(…)) starting at a letter.
  _Item _word() {
    final m = RegExp(r'[A-Za-z]+').matchAsPrefix(s, i)!;
    final word = m[0]!;
    final next = i + word.length < s.length ? s[i + word.length] : '';
    if (_wrappers.contains(word) && (next == '(' || word == 'sqrt')) {
      i += word.length;
      final arg = _argument();
      return switch (word) {
        'sqrt' => _Item(r'\sqrt{' '$arg}', run: true),
        'vec' => _Item(r'\vec{' '$arg}', run: true),
        'hat' => _Item(r'\hat{' '$arg}', run: true),
        'bar' => _Item(r'\bar{' '$arg}', run: true),
        _ => _Item(r'\left|' '$arg' r'\right|', run: true),
      };
    }
    if (_functions.contains(word)) {
      i += word.length;
      return _Item('\\$word ', run: true);
    }
    final greek = _greekNames[word];
    if (greek != null) {
      i += word.length;
      return _Item('$greek ', run: true);
    }
    for (final e in _greekNames.entries) {
      if (_prefixOk(e.key) && word.startsWith(e.key)) {
        i += e.key.length;
        return _Item('${e.value} ', run: true);
      }
    }
    i++;
    return _Item(word[0], run: true);
  }

  /// The argument of sqrt, vec …: a bracket group's content, or the next atom.
  String _argument() {
    while (i < s.length && s[i] == ' ') {
      i++;
    }
    if (i < s.length && s[i] == '(') {
      i++;
      final inner = _join(_seq(')')).trim();
      if (i < s.length && s[i] == ')') i++;
      return inner;
    }
    if (i >= s.length) return _slot;
    final a = _base();
    return a?.tex ?? _slot;
  }

  _Item _command() {
    final m = RegExp(r'\\([A-Za-z]+|.)', dotAll: true).matchAsPrefix(s, i);
    if (m == null) {
      i++;
      return _Item('');
    }
    i += m[0]!.length;
    final name = m[1]!;
    final isWord = _isLetter(name[0]);
    // A command is a letter (\alpha, \vec) unless it is a spacing or escape.
    return _Item(isWord ? '${m[0]} ' : m[0]!, run: isWord);
  }

  _Item _operator() {
    final c = s[i];
    String two(String a) => s.startsWith(a, i) ? a : '';
    if (two('<=').isNotEmpty) return _op(2, r'\le ');
    if (two('>=').isNotEmpty) return _op(2, r'\ge ');
    if (two('!=').isNotEmpty) return _op(2, r'\ne ');
    if (two('~=').isNotEmpty) return _op(2, r'\approx ');
    if (two('->').isNotEmpty) return _op(2, r'\to ');
    if (two('+-').isNotEmpty) return _op(2, r'\pm ');
    switch (c) {
      case '*':
        return _op(1, r'\times ');
      case '~':
        return _op(1, r'\approx ');
      case '−':
      case '–':
        return _op(1, '-');
      case '%':
        return _op(1, r'\%');
      case '#':
      case '&':
        return _op(1, '\\$c');
    }
    return _op(1, c);
  }

  _Item _op(int n, String tex) {
    i += n;
    return _Item(tex);
  }

  _Item _scripts(_Item base) {
    String? sub, sup;
    while (i < s.length && (s[i] == '_' || s[i] == '^')) {
      final isSub = s[i] == '_';
      i++;
      final arg = _scriptArg(isSub);
      if (isSub) {
        sub = arg;
      } else {
        sup = arg;
      }
    }
    if (sub == null && sup == null) return base;
    final tex = StringBuffer(base.tex);
    if (sub != null) tex.write('_{$sub}');
    if (sup != null) tex.write('^{$sup}');
    return _Item(tex.toString(), run: true);
  }

  String _scriptArg(bool isSub) {
    var sign = '';
    if (i + 1 < s.length && (s[i] == '-' || s[i] == '−' || s[i] == '+') && (_isDigit(s[i + 1]) || _isLetter(s[i + 1]))) {
      sign = s[i] == '+' ? '+' : '-';
      i++;
    }
    if (i >= s.length) return _slot;
    final c = s[i];
    if (c == '(' || c == '{') {
      final close = c == '(' ? ')' : '}';
      i++;
      final inner = _join(_seq(close)).trim();
      if (i < s.length && s[i] == close) i++;
      return sign + (inner.isEmpty ? _slot : inner);
    }
    if (_isDigit(c)) {
      final start = i;
      while (i < s.length && _isDigit(s[i])) {
        i++;
      }
      return sign + _asciiDigits(s.substring(start, i));
    }
    if (c == formulaSlot) {
      i++;
      return sign + _slot;
    }
    if (_isLetter(c)) {
      final word = RegExp(r'[A-Za-z]+').matchAsPrefix(s, i)![0]!;
      final greek = _greekNames[word];
      if (greek != null) {
        i += word.length;
        return '$sign$greek ';
      }
      if (isSub && word.length >= 2) {
        i += word.length;
        return sign + r'\mathrm{' '$word}';
      }
      i++;
      return sign + c;
    }
    final named = _unicodeToTex[c];
    if (named != null) {
      i++;
      return '$sign$named ';
    }
    return sign.isEmpty ? _slot : sign;
  }
}

/// TeX → source, for the pieces the source can say.
class _FromTex {
  _FromTex(this.t);

  final String t;
  int i = 0;

  String run() => _seq(null).replaceAll(RegExp(r" {2,}"), " ").trim();

  static bool _simple(String x) => x.isNotEmpty && !RegExp(r'[\s()+\-=<>,*/]').hasMatch(x);

  String _paren(String x) => _simple(x) ? x : '($x)';

  String _seq(String? close) {
    final out = StringBuffer();
    while (i < t.length) {
      final c = t[i];
      if (close != null && c == close) break;
      if (c == '{') {
        i++;
        final inner = _seq('}');
        if (i < t.length) i++;
        out.write('{$inner}');
      } else if (c == '^' || c == '_') {
        i++;
        out.write('$c${_script(c == '_')}');
      } else if (c == r'\') {
        out.write(_command());
      } else if (c == r'$') {
        i++;
      } else if (c == ' ' || c == '\n') {
        // Spaces mean nothing in TeX math.
        i++;
      } else if ('=+-<>'.contains(c)) {
        // Spaced out so the source reads like a line of algebra. A sign at
        // the start (x^{-1}) stays glued to its number.
        i++;
        out.write(out.isEmpty ? c : ' $c ');
      } else {
        i++;
        out.write(c);
      }
    }
    return out.toString();
  }

  /// A `{…}` group's content, or the single token after it was asked for.
  String _group() {
    while (i < t.length && t[i] == ' ') {
      i++;
    }
    if (i < t.length && t[i] == '{') {
      i++;
      final inner = _seq('}');
      if (i < t.length) i++;
      return inner.trim();
    }
    if (i < t.length && t[i] == r'\') return _command().trim();
    if (i < t.length) return t[i++];
    return '';
  }

  /// The raw text of a `{…}` group (upright words keep their letters).
  String _raw() {
    while (i < t.length && t[i] == ' ') {
      i++;
    }
    if (i >= t.length || t[i] != '{') return i < t.length ? t[i++] : '';
    var depth = 0;
    final start = i + 1;
    while (i < t.length) {
      if (t[i] == '{') depth++;
      if (t[i] == '}') {
        depth--;
        if (depth == 0) break;
      }
      i++;
    }
    final text = t.substring(start, i.clamp(start, t.length));
    if (i < t.length) i++;
    return text;
  }

  String _script(bool isSub) {
    if (i < t.length && t[i] == '{') {
      final save = i;
      final mathrm = RegExp(r'\{\\(?:mathrm|text)\{([A-Za-z]+)\}\}').matchAsPrefix(t, i);
      if (isSub && mathrm != null) {
        i += mathrm[0]!.length;
        return mathrm[1]!;
      }
      i = save;
    }
    final g = _group();
    final single = RegExp(r'^[-+]?[A-Za-z0-9]$|^[-+]?[0-9]+$').hasMatch(g) || (g.length == 1 && _unicodeToTex.containsKey(g));
    final bareName = RegExp(r'^[-+]?[A-Za-z0-9Α-ωΔΘΩΣ]$').hasMatch(g);
    if (single || bareName || (!isSub && RegExp(r'^[-+]?[0-9]+$').hasMatch(g))) return g;
    return '($g)';
  }

  String _command() {
    final m = RegExp(r'\\([A-Za-z]+|.)', dotAll: true).matchAsPrefix(t, i);
    if (m == null) {
      i++;
      return '';
    }
    i += m[0]!.length;
    final full = m[0]!;
    final name = m[1]!;
    switch (name) {
      case 'frac':
      case 'tfrac':
      case 'dfrac':
        final a = _group();
        final b = _group();
        return ' ${_paren(a)} / ${_paren(b)} ';
      case 'sqrt':
        return 'sqrt(${_group()})';
      case 'vec':
      case 'hat':
      case 'bar':
        return '$name(${_group()})';
      case 'mathrm':
      case 'text':
      case 'textrm':
        return '"${_raw()}"';
      case 'left':
        return i < t.length ? t[i++].replaceAll('.', '') : '';
      case 'right':
        return i < t.length ? t[i++].replaceAll('.', '') : '';
      case 'textcolor':
        _raw();
        return _group();
    }
    final uni = _texToUnicode[full];
    if (uni != null) return uni;
    return _isLetter(name[0]) ? '$full ' : full;
  }
}
