import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:simo_learn/features/notes/formula_source.dart';
import 'package:simo_learn/presentation/screens/goals/goal_widgets.dart' show Pressable;
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
import 'package:simo_learn/presentation/widgets/math_text.dart';
import 'package:simo_learn/presentation/widgets/re_button.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';

/// What the formula sheet hands back: a TeX formula, or `null` to remove the
/// formula that was being edited. Closing the sheet returns nothing at all.
class FormulaEdit {
  const FormulaEdit(this.tex);
  final String? tex;
}

/// The formula sheet: a live preview of the formula, the line it is written
/// on, and two keyboards over the same line (structure keys, or the phone's
/// own keyboard with a row of helpers). [tex] opens an existing formula.
Future<FormulaEdit?> showFormulaSheet(BuildContext context, {String tex = ''}) => showModalBottomSheet<FormulaEdit>(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom), child: FormulaSheet(tex: tex)),
      ),
    );

class FormulaSheet extends StatefulWidget {
  const FormulaSheet({super.key, this.tex = ''});

  final String tex;

  @override
  State<FormulaSheet> createState() => _FormulaSheetState();
}

class _FormulaSheetState extends State<FormulaSheet> {
  late final _c = TextEditingController(text: FormulaSource.fromTex(widget.tex).trim());
  final _f = FocusNode();

  /// The structure keyboard (true) or the phone's keyboard (false).
  bool _keys = true;

  /// The last preview that parsed, kept while the formula is half typed.
  String _good = '';

  bool get _editing => widget.tex.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _c.selection = TextSelection.collapsed(offset: _c.text.length);
    WidgetsBinding.instance.addPostFrameCallback((_) => _f.requestFocus());
  }

  @override
  void dispose() {
    _c.dispose();
    _f.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ editing

  TextSelection get _sel => _c.selection.isValid ? _c.selection : TextSelection.collapsed(offset: _c.text.length);

  bool get _onSlot => !_sel.isCollapsed && _sel.textInside(_c.text) == formulaSlot;

  /// True when a letter, number or closing bracket sits right before the caret:
  /// the thing a fraction, power or subscript belongs to.
  bool get _termBefore {
    final s = _sel;
    if (!s.isCollapsed || s.start == 0) return false;
    return RegExp(r'[A-Za-z0-9)\]}.▢Α-ωΔΘΩΣΦ]').hasMatch(_c.text[s.start - 1]);
  }

  void _act(void Function() f) {
    f();
    if (!_f.hasFocus) _f.requestFocus();
  }

  /// Replaces the selection with [s]; with [slot] the empty slot at that
  /// offset of [s] ends up selected, ready to be typed over.
  void _put(String s, {int? slot}) {
    final sel = _sel;
    final text = _c.text.replaceRange(sel.start, sel.end, s);
    _c.value = TextEditingValue(
      text: text,
      selection: slot == null
          ? TextSelection.collapsed(offset: sel.start + s.length)
          : TextSelection(baseOffset: sel.start + slot, extentOffset: sel.start + slot + 1),
    );
  }

  /// A selected piece of the formula (not an empty slot), or null.
  String? get _picked => _sel.isCollapsed || _onSlot ? null : _sel.textInside(_c.text);

  void _fraction() => _act(() {
        final p = _picked;
        if (p != null) return _put('$p/$formulaSlot', slot: p.length + 1);
        if (_termBefore) return _put('/$formulaSlot', slot: 1);
        _put('$formulaSlot/$formulaSlot', slot: 0);
      });

  void _script(String mark) => _act(() {
        final p = _picked;
        if (p != null) return _put('$p$mark$formulaSlot', slot: p.length + 1);
        if (_termBefore) return _put('$mark$formulaSlot', slot: 1);
        _put('$formulaSlot$mark$formulaSlot', slot: 0);
      });

  void _wrap(String name) => _act(() {
        final p = _picked;
        if (p != null) return _put('$name($p)');
        _put('$name($formulaSlot)', slot: name.length + 1);
      });

  void _type(String s) => _act(() => _put(s));

  void _pair() => _act(() => _put('($formulaSlot)', slot: 1));

  void _back() => _act(() {
        final s = _sel;
        final t = _c.text;
        if (!s.isCollapsed) return _put('');
        if (s.start == 0) return;
        // sqrt(▢) goes away whole: its name and brackets.
        for (final name in ['sqrt', 'vec', 'hat', 'bar', 'abs']) {
          final before = t.substring(0, s.start);
          if (before.endsWith('$name(') && t.startsWith(')', s.start)) {
            _c.value = TextEditingValue(
              text: t.replaceRange(s.start - name.length - 1, s.start + 1, ''),
              selection: TextSelection.collapsed(offset: s.start - name.length - 1),
            );
            return;
          }
        }
        _c.value = TextEditingValue(text: t.replaceRange(s.start - 1, s.start, ''), selection: TextSelection.collapsed(offset: s.start - 1));
      });

  /// One step left or right; an empty slot in the way gets selected.
  void _move(int dir) => _act(() {
        final s = _sel;
        final t = _c.text;
        if (dir < 0) {
          final at = s.start;
          if (at <= 0) return;
          _c.selection = t[at - 1] == formulaSlot ? TextSelection(baseOffset: at - 1, extentOffset: at) : TextSelection.collapsed(offset: at - 1);
        } else {
          final at = s.end;
          if (at >= t.length) return;
          _c.selection = t[at] == formulaSlot ? TextSelection(baseOffset: at, extentOffset: at + 1) : TextSelection.collapsed(offset: at + 1);
        }
      });

  /// The Greek name just typed before the caret, as the letter it stands for.
  ({String name, String symbol})? get _greekWord {
    final s = _sel;
    if (!s.isCollapsed) return null;
    final m = RegExp(r'[A-Za-z]+$').firstMatch(_c.text.substring(0, s.start));
    if (m == null) return null;
    final symbol = FormulaSource.symbolFor(m[0]!);
    return symbol == null ? null : (name: m[0]!, symbol: symbol);
  }

  void _useGreek(({String name, String symbol}) g) => _act(() {
        final s = _sel;
        final from = s.start - g.name.length;
        _c.value = TextEditingValue(text: _c.text.replaceRange(from, s.start, g.symbol), selection: TextSelection.collapsed(offset: from + g.symbol.length));
      });

  void _mode(bool keys) {
    setState(() => _keys = keys);
    if (keys) {
      _f.requestFocus();
      SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    } else {
      _f.unfocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _f.requestFocus();
        SystemChannels.textInput.invokeMethod<void>('TextInput.show');
      });
    }
  }

  void _done() {
    final src = _c.text.trim();
    if (src.isEmpty) return;
    if (FormulaSource.hasSlot(src)) {
      showReToast(context, 'یه خونهٔ خالی مونده. پرش کن یا پاکش کن.', ReToastType.error);
      return;
    }
    final tex = FormulaSource.toTex(src).trim();
    if (parseMath(tex) == null) {
      showReToast(context, 'فرمول هنوز کامل نیست. پرانتزها رو نگاه کن.', ReToastType.error);
      return;
    }
    Navigator.of(context).pop(FormulaEdit(tex));
  }

  // ------------------------------------------------------------ views

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(
            child: Container(
                width: 40,
                height: 5,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(color: AppColors.gray2, borderRadius: BorderRadius.circular(9))),
          ),
          ListenableBuilder(listenable: _c, builder: (context, _) => _preview()),
          const SizedBox(height: 10),
          _source(),
          const SizedBox(height: 10),
          _switch(),
          const SizedBox(height: 8),
          if (_keys) _keyboard() else _helpers(),
          const SizedBox(height: 10),
          Row(children: [
            if (_editing)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Pressable(
                  onTap: () => Navigator.of(context).pop(const FormulaEdit(null)),
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(100)),
                    child: const NText('پاک', size: 13.5, weight: 900, color: ThemeColor(0xFFD64545, 0xFFE58A8A), maxLines: 1),
                  ),
                ),
              ),
            Expanded(
              child: ListenableBuilder(
                listenable: _c,
                builder: (context, _) => ReButton(text: _editing ? 'ذخیره' : 'بذارش تو جزوه', onPressed: _c.text.trim().isEmpty ? null : _done),
              ),
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _preview() {
    final src = _c.text;
    Widget body;
    var dim = false;
    if (src.trim().isEmpty) {
      body = const NText('فرمولت اینجا دیده می‌شه', size: 13.5, weight: 700, color: Kit.yellowInk, maxLines: 1);
    } else {
      final tex = FormulaSource.toTex(src, previewSlots: true);
      var ast = parseMath(tex);
      if (ast != null) {
        _good = tex;
      } else {
        dim = true;
        ast = _good.isEmpty ? null : parseMath(_good);
      }
      body = ast == null
          ? const NText('هنوز کامل نیست', size: 13.5, weight: 700, color: Kit.yellowInk, maxLines: 1)
          : Directionality(
              textDirection: TextDirection.ltr,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Math(ast: ast, mathStyle: MathStyle.display, textStyle: const TextStyle(fontSize: 28, color: AppColors.black1), textScaleFactor: 1),
              ),
            );
    }
    return Container(
      constraints: const BoxConstraints(minHeight: 96),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: Kit.yellow, borderRadius: BorderRadius.circular(20)),
      child: Stack(alignment: Alignment.center, children: [
        Positioned(
          top: -2,
          right: 0,
          child: NText(dim && src.trim().isNotEmpty ? 'هنوز کامل نیست' : 'پیش‌نمایش زنده', size: 10.5, weight: 800, color: Kit.yellowInk, maxLines: 1),
        ),
        Padding(padding: const EdgeInsets.only(top: 14), child: Opacity(opacity: dim ? 0.5 : 1, child: body)),
      ]),
    );
  }

  Widget _source() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(16)),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: TextField(
          controller: _c,
          focusNode: _f,
          // The structure keys write here, so no phone keyboard comes up.
          readOnly: _keys,
          showCursor: true,
          maxLines: null,
          minLines: 1,
          autocorrect: false,
          enableSuggestions: false,
          smartDashesType: SmartDashesType.disabled,
          smartQuotesType: SmartQuotesType.disabled,
          keyboardType: TextInputType.text,
          textAlign: TextAlign.left,
          cursorColor: AppColors.primary,
          style: Kit.style(size: 16.5, weight: 700, height: 1.5),
          decoration: InputDecoration(
            isDense: true,
            isCollapsed: true,
            border: InputBorder.none,
            hintText: 'v_av = dx / dt',
            hintStyle: Kit.style(size: 16.5, weight: 600, color: Kit.ghost, height: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _switch() {
    Widget tab(String label, bool on, VoidCallback tap, Key key) => Expanded(
          child: Pressable(
            key: key,
            onTap: tap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: on ? AppColors.inverse : Colors.transparent, borderRadius: BorderRadius.circular(100)),
              child: NText(label, size: 13, weight: 900, color: on ? Colors.white : AppColors.black1, maxLines: 1),
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(100)),
      child: Row(children: [
        tab('فرمول', _keys, () => _mode(true), const ValueKey('formula-keys')),
        tab('حروف', !_keys, () => _mode(false), const ValueKey('formula-letters')),
      ]),
    );
  }

  // ------------------------------------------------------------ keyboards

  Widget _keyboard() {
    Widget tex(String t, {double size = 17}) => Directionality(
          textDirection: TextDirection.ltr,
          child: Math.tex(t, textStyle: TextStyle(fontSize: size, color: AppColors.black1), onErrorFallback: (_) => Text(t)),
        );
    Widget txt(String t) => NText(t, size: 16, weight: 800, maxLines: 1);
    Widget row(List<Widget> keys) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [
            for (var i = 0; i < keys.length; i++) ...[if (i > 0) const SizedBox(width: 6), Expanded(child: keys[i])],
          ]),
        );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(children: [
        row([
          _Key(label: 'کسر', white: true, onTap: _fraction, child: tex(r'\tfrac{a}{b}')),
          _Key(label: 'ریشه', white: true, onTap: () => _wrap('sqrt'), child: tex(r'\sqrt{x}')),
          _Key(label: 'توان', white: true, onTap: () => _script('^'), child: tex(r'x^{n}')),
          _Key(label: 'اندیس', white: true, onTap: () => _script('_'), child: tex(r'x_{n}')),
          _Key(label: 'بردار', white: true, onTap: () => _wrap('vec'), child: tex(r'\vec{v}')),
        ]),
        row([
          for (final g in ['Δ', 'θ', 'ω', 'π', 'μ']) _Key(onTap: () => _type(g), child: tex(_unicodeTex[g]!)),
        ]),
        row([
          for (final d in ['7', '8', '9']) _Key(onTap: () => _type(d), child: txt(d)),
          _Key(onTap: () => _type('×'), child: tex(r'\times')),
          _Key(dark: true, label: 'پاک', onTap: _back, child: const Icon(Icons.backspace_outlined, size: 20, color: Colors.white)),
        ]),
        row([
          for (final d in ['4', '5', '6']) _Key(onTap: () => _type(d), child: txt(d)),
          _Key(onTap: () => _type('-'), child: txt('−')),
          _Key(onTap: () => _type('+'), child: txt('+')),
        ]),
        row([
          for (final d in ['1', '2', '3', '0']) _Key(onTap: () => _type(d), child: txt(d)),
          _Key(onTap: () => _type('.'), child: txt('.')),
        ]),
        Row(children: [
          Expanded(child: _Key(onTap: _pair, child: txt('( )'))),
          const SizedBox(width: 6),
          Expanded(child: _Key(onTap: () => _type('='), child: txt('='))),
          const SizedBox(width: 6),
          Expanded(child: _Key(label: 'قبلی', onTap: () => _move(-1), child: const Icon(Icons.chevron_left_rounded, size: 24, color: AppColors.black1))),
          const SizedBox(width: 6),
          Expanded(child: _Key(label: 'بعدی', onTap: () => _move(1), child: const Icon(Icons.chevron_right_rounded, size: 24, color: AppColors.black1))),
        ]),
      ]),
    );
  }

  /// With the phone's keyboard: smart chips and a row of the signs it lacks.
  /// A symbol drawn in the math font: IRANSans has no Greek.
  Widget _glyph(String symbol, double size) => Directionality(
        textDirection: TextDirection.ltr,
        child: Math.tex(FormulaSource.texOfSymbol(symbol) ?? symbol, textStyle: TextStyle(fontSize: size, color: AppColors.black1)),
      );

  Widget _helpers() {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final g = _greekWord;
        Widget sign(Object label, VoidCallback tap) => Expanded(
              child: Pressable(
                onTap: tap,
                child: Container(
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(12)),
                  child: label is Widget ? label : NText(label as String, size: 16, weight: 800, maxLines: 1),
                ),
              ),
            );
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: 34,
            child: g == null
                ? const Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: NText('«/» کسر  ·  «^» توان  ·  «_» اندیس  ·  «sqrt» ریشه  ·  «vec» بردار', size: 11.5, weight: 800, color: AppColors.gray, maxLines: 1),
                  )
                : Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Pressable(
                      onTap: () => _useGreek(g),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                            color: AppColors.whiteSec,
                            borderRadius: BorderRadius.circular(100),
                            boxShadow: const [BoxShadow(color: Color(0x1F28285A), blurRadius: 8, offset: Offset(0, 2))]),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          _glyph(g.symbol, 19),
                          const SizedBox(width: 8),
                          NText(g.name, size: 12, weight: 800, color: AppColors.gray, maxLines: 1),
                        ]),
                      ),
                    ),
                  ),
          ),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(children: [
              sign('/', _fraction),
              const SizedBox(width: 5),
              sign('^', () => _script('^')),
              const SizedBox(width: 5),
              sign('_', () => _script('_')),
              const SizedBox(width: 5),
              sign('√', () => _wrap('sqrt')),
              const SizedBox(width: 5),
              sign(_glyph('Δ', 17), () => _type('Δ')),
              const SizedBox(width: 5),
              sign(_glyph('π', 17), () => _type('π')),
              const SizedBox(width: 5),
              sign('( )', _pair),
            ]),
          ),
        ]);
      },
    );
  }
}

const _unicodeTex = {'Δ': r'\Delta', 'θ': r'\theta', 'ω': r'\omega', 'π': r'\pi', 'μ': r'\mu'};

class _Key extends StatelessWidget {
  const _Key({required this.child, required this.onTap, this.white = false, this.dark = false, this.label});

  final Widget child;
  final VoidCallback onTap;
  final bool white;
  final bool dark;

  /// Read out for keys drawn as a picture.
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: label != null,
      child: Pressable(
        onTap: onTap,
        child: Container(
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: dark ? AppColors.inverse : (white ? AppColors.whiteSec : AppColors.gray1),
            borderRadius: BorderRadius.circular(13),
            boxShadow: white ? const [BoxShadow(color: Color(0x1A28285A), blurRadius: 6, offset: Offset(0, 1))] : null,
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Writes a formula into [field]: opens the sheet on the formula at the caret
/// (or the first one, with [preferFirst]), else on an empty one, and puts the
/// result back in the text.
Future<void> editFormulaIn(BuildContext context, KitTextController field, {bool preferFirst = false}) async {
  final range = field.formulaAt() ?? (preferFirst ? field.formulaAt(field.text.indexOf(r'$') + 1) : null);
  final result = await showFormulaSheet(context, tex: range == null ? '' : field.texAt(range));
  if (result == null) return;
  final tex = result.tex;
  if (tex == null) {
    if (range != null) field.removeFormula(range);
  } else {
    field.putFormula(tex, replace: range);
  }
}
