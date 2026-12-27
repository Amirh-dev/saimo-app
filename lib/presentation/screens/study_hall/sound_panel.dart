import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:simo_learn/features/study_hall/hall_sounds.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/utils/colors.dart';

/// The «صدا» tab of the study hall window (design A in
/// docs/design/study-hall/sound-designs.html): every sound in a row with a
/// volume slider and a switch, grouped into nature, places and work rhythm.
class HallSoundPanel extends StatelessWidget {
  const HallSoundPanel({super.key, required this.mixer, this.padding, this.onSuggest});

  final HallSoundMixer mixer;
  final EdgeInsetsGeometry? padding;

  /// Shows the small «suggest a sound» row at the end when set.
  final VoidCallback? onSuggest;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: ListenableBuilder(
        listenable: mixer,
        // The rows are made inside the builder: rows made outside would be
        // the same widget objects each time, so Flutter would skip them and
        // the switches and sliders would not move.
        builder: (context, _) => ListView(
          padding: padding ?? const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: _rows(),
        ),
      ),
    );
  }

  List<Widget> _rows() {
    final rows = <Widget>[];
    HallSoundGroup? group;
    for (final s in hallSounds) {
      if (s.group != group) {
        group = s.group;
        rows.add(_GroupLabel(group.label, first: rows.isEmpty));
      }
      rows.add(_SoundRow(sound: s, mixer: mixer));
    }
    if (onSuggest != null) rows.add(_SuggestRow(onTap: onSuggest!));
    return rows;
  }
}

class _SuggestRow extends StatelessWidget {
  const _SuggestRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Center(
          child: Material(
            color: AppColors.gray1,
            shape: const StadiumBorder(),
            child: InkWell(
              key: const ValueKey('hall-sound-suggest'),
              customBorder: const StadiumBorder(),
              onTap: onTap,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_rounded, size: 17, color: ThemeColor(0xFF6B6B73, 0xFFA5ACCB)),
                    SizedBox(width: 6),
                    ReText(
                      'صدایی که می‌خوای نیست؟ پیشنهاد بده',
                      fontSize: 12.5,
                      fontWeight: 800,
                      color: ThemeColor(0xFF6B6B73, 0xFFA5ACCB),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text, {required this.first});

  final String text;
  final bool first;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(2, first ? 6 : 14, 2, 4),
        child: ReText(
          text,
          fontSize: 11.5,
          fontWeight: 900,
          color: AppColors.gray,
          textAlign: TextAlign.right,
        ),
      );
}

class _SoundRow extends StatelessWidget {
  const _SoundRow({required this.sound, required this.mixer});

  final HallSound sound;
  final HallSoundMixer mixer;

  @override
  Widget build(BuildContext context) {
    final on = mixer.isOn(sound);
    return Semantics(
      toggled: on,
      label: sound.name,
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            GestureDetector(
              onTap: () => mixer.toggle(sound),
              behavior: HitTestBehavior.opaque,
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: on ? AppColors.inverse : AppColors.gray1,
                    ),
                    alignment: Alignment.center,
                    child: SvgPicture.string(
                      _icons[sound.id]!,
                      width: 19,
                      height: 19,
                      colorFilter: ColorFilter.mode(
                        on ? Colors.white : const ThemeColor(0xFF6B6B73, 0xFFA5ACCB),
                        BlendMode.srcIn,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 84,
                    child: ReText(
                      sound.name,
                      fontSize: 13,
                      fontWeight: 900,
                      color: AppColors.black1,
                      textAlign: TextAlign.right,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: on ? 1 : .4,
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 6,
                    activeTrackColor: AppColors.black1,
                    inactiveTrackColor: AppColors.gray2,
                    thumbColor: Colors.white,
                    overlayColor: AppColors.black1.withAlpha(20),
                    thumbShape: const _SoftThumb(),
                    trackShape: const RoundedRectSliderTrackShape(),
                  ),
                  child: Slider(
                    key: ValueKey('hall-sound-slider-${sound.id}'),
                    value: mixer.volumeOf(sound),
                    onChanged: (v) => mixer.setVolume(sound, v),
                    onChangeEnd: (_) => mixer.commit(),
                  ),
                ),
              ),
            ),
            GestureDetector(
              key: ValueKey('hall-sound-switch-${sound.id}'),
              onTap: () => mixer.toggle(sound),
              child: _Switch(value: on),
            ),
          ],
        ),
      ),
    );
  }
}

/// A white knob with a soft shadow (Material's elevation draws a hard ring).
class _SoftThumb extends SliderComponentShape {
  const _SoftThumb();

  static const double _r = 9;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size.fromRadius(_r);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final canvas = context.canvas;
    canvas.drawCircle(
      center + const Offset(0, 1.5),
      _r,
      Paint()
        ..color = const Color(0x3323232B)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawCircle(center, _r, Paint()..color = Colors.white);
  }
}

/// Same switch as the goal form: orange when on.
class _Switch extends StatelessWidget {
  const _Switch({required this.value});

  final bool value;

  @override
  Widget build(BuildContext context) {
    return Transform.flip(
      flipX: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        width: 40,
        height: 24,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: value ? AppColors.primary : AppColors.gray2,
          borderRadius: BorderRadius.circular(100),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 18,
            height: 18,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 4, offset: Offset(0, 1))],
            ),
          ),
        ),
      ),
    );
  }
}

String _svg(String body) =>
    '<svg viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="1.8" '
    'stroke-linecap="round" stroke-linejoin="round">$body</svg>';

final _icons = <String, String>{
  'piano': _svg('<rect x="3" y="5" width="18" height="14" rx="2.5"/><path d="M9 12.5V19M15 12.5V19M7.5 5v7.5h3V5M13.5 5v7.5h3V5"/>'),
  'gentle_music': _svg('<circle cx="7" cy="17.5" r="2.5"/><circle cx="17" cy="15.5" r="2.5"/><path d="M9.5 17.5V6l10-2v11.5M9.5 9.5l10-2"/>'),
  'focus_music': _svg('<path d="M4 15v-2.5a8 8 0 0 1 16 0V15"/><rect x="3" y="14" width="4" height="6" rx="2"/><rect x="17" y="14" width="4" height="6" rx="2"/>'),
  'yoga_music': _svg('<circle cx="12" cy="5" r="2.3"/><path d="M12 9.5c-2.5 0-3.5 1.5-4 3.5L5 16M12 9.5c2.5 0 3.5 1.5 4 3.5l3 3M9.5 12.5V16M14.5 12.5V16M4 20q8-6.5 16 0z"/>'),
  'hair_dryer': _svg('<path d="M9 4.5h5a5 5 0 0 1 0 10H9L4.5 12.5v-6z"/><circle cx="14" cy="9.5" r="1.6"/><path d="M11 14.5l1 6h3.5l-.7-6M1.8 7.5v4"/>'),
  'leaves': _svg('<path d="M5 19C4 10 9 4 20 4c0 11-6 16-15 15z"/><path d="M3.5 20.5L14 10M9.5 14.5V10M9.5 14.5H14"/>'),
  'quiet_library': _svg('<path d="M12 7q-3.5-2.5-9-2v13q5.5-.5 9 2 3.5-2.5 9-2V5q-5.5-.5-9 2zM12 7v13"/>'),
  'classroom': _svg('<rect x="3" y="4" width="18" height="12" rx="2"/><path d="M7 8.5h6M7 11.5h3.5M8 16l-2 4.5M16 16l2 4.5"/>'),
  'baby': _svg('<circle cx="12" cy="12.5" r="8.5"/><path d="M12 4q-1.5 2.5.8 3.5M7.5 11.5l2.5-.8M16.5 11.5l-2.5-.8"/><ellipse cx="12" cy="16" rx="2.2" ry="1.8"/>'),
  'writing': _svg('<path d="M4 20l1-4.5L16 4.5l3.5 3.5L8.5 19zM13.5 7l3.5 3.5M13 20h7"/>'),
  'rain': _svg('<path d="M7 14a4 4 0 0 1 .5-8A5 5 0 0 1 17 7a3.5 3.5 0 0 1 0 7z"/><path d="M9 17l-1 2.5M13 17l-1 2.5M17 17l-1 2.5"/>'),
  'thunder': _svg('<path d="M7 13a4 4 0 0 1 .5-8A5 5 0 0 1 17 6a3.5 3.5 0 0 1 0 7"/><path d="M12 11l-2.5 5h4L11 21"/>'),
  'sea': _svg('<path d="M3 9q2.25-3 4.5 0t4.5 0 4.5 0 4.5 0M3 14q2.25-3 4.5 0t4.5 0 4.5 0 4.5 0M3 19q2.25-3 4.5 0t4.5 0 4.5 0 4.5 0"/>'),
  'river': _svg('<path d="M12 3c3 4 6 7 6 11a6 6 0 0 1-12 0c0-4 3-7 6-11z"/><path d="M9 14a3 3 0 0 0 3 3"/>'),
  'forest_day': _svg('<path d="M12 3l5 7h-3l4 6H6l4-6H7z"/><path d="M12 16v5"/>'),
  'forest_night': _svg('<path d="M9 4l4 6h-2.5l3.5 5H4l3.5-5H5z"/><path d="M9 15v5"/><path d="M19 3a3 3 0 1 0 2 5 4 4 0 0 1-2-5z"/>'),
  'wind': _svg('<path d="M3 8h11a3 3 0 1 0-3-3M3 12h15a3 3 0 1 1-3 3M3 16h7"/>'),
  'cat': _svg('<path d="M4.5 10L5 3.5l4.5 3.3Q12 6.2 14.5 6.8L19 3.5l.5 6.5Q21 13 19.5 16 17 20 12 20t-7.5-4Q3 13 4.5 10z"/><path d="M9.3 12.2v.6M14.7 12.2v.6M11.2 15h1.6L12 16zM2.5 14.5l3.5.5M2.5 17.5l3.5-1M21.5 14.5l-3.5.5M21.5 17.5l-3.5-1"/>'),
  'meow': _svg('<path d="M3 11.5L3.4 6l3.6 2.6Q9 8 11 8.6L14.6 6l.4 5.5Q16.2 14 15 16.5 13 20 9 20t-6-3.5Q1.8 14 3 11.5z"/><path d="M6.8 13.2v.5M11.2 13.2v.5M8.2 16.2Q9 17.2 9.8 16.2"/><path d="M18.5 9q1.5 2 0 4M20.5 7q3 4 0 8"/>'),
  'fireplace': _svg('<path d="M12 3c1 4 6 6 6 11a6 6 0 0 1-12 0c0-3 2-4 2-6 1 1 2 2 3 2 0-3-1-4 1-7z"/>'),
  'library': _svg('<path d="M4 19V5M8 19V5M12 19l3-14 4 1-3 14z"/><path d="M3 19h18"/>'),
  'cafe': _svg('<path d="M5 9h11v5a5 5 0 0 1-5 5h-1a5 5 0 0 1-5-5z"/><path d="M16 11h1.5a2.5 2.5 0 0 1 0 5H16M9 3q-1 2 0 4M12 3q-1 2 0 4"/>'),
  'park': _svg('<circle cx="16.5" cy="8" r="4.5"/><path d="M16.5 12.5V20M3 12h8.5M3 15.5h8.5M4.5 15.5V20M10 15.5V20M2 20h20"/>'),
  'keyboard': _svg('<rect x="2.5" y="6" width="19" height="12" rx="3"/><path d="M6 10h.5M9.5 10h.5M13 10h.5M16.5 10h.5M7 14h10"/>'),
  'clock': _svg('<circle cx="12" cy="12" r="8.5"/><path d="M12 7.5V12l3 2"/>'),
};
