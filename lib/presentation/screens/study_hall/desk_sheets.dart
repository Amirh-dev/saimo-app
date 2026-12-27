
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/feedback/feedback_repository.dart';
import 'package:simo_learn/features/study_hall/hall_sounds.dart';
import 'package:simo_learn/presentation/screens/study_hall/sound_panel.dart';
import 'package:simo_learn/presentation/screens/study_hall/suggest_sound_sheet.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/utils/colors.dart';

/// The sheets the things on the desk open (docs: design-previews/study-hall/desk.html).


Future<T?> _showSheet<T>(BuildContext context, Widget Function(BuildContext) body, {bool scroll = true}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .86),
        padding: EdgeInsets.fromLTRB(20, 12, 20, 18 + MediaQuery.paddingOf(context).bottom),
        decoration: const BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                  width: 44, height: 5, decoration: BoxDecoration(color: AppColors.gray2, borderRadius: BorderRadius.circular(100))),
            ),
            const SizedBox(height: 14),
            Flexible(child: scroll ? SingleChildScrollView(child: body(context)) : body(context)),
          ],
        ),
      ),
    ),
  );
}

Widget _title(String text) =>
    ReText(text, fontSize: 18, fontWeight: 1000, color: AppColors.black1, textAlign: TextAlign.right, overflow: TextOverflow.visible);

Widget _text(String text) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: ReText(text,
          fontSize: 12.5,
          fontWeight: 600,
          color: const Color(0xFF6B6B73),
          lineHeight: 1.9,
          maxLines: 6,
          overflow: TextOverflow.visible,
          textAlign: TextAlign.right),
    );

Widget deskButton(String label, {Key? key, required VoidCallback onTap, bool main = true}) => Padding(
      padding: EdgeInsets.only(top: main ? 16 : 8),
      child: SizedBox(
        height: 52,
        child: FilledButton(
          key: key,
          onPressed: onTap,
          style: FilledButton.styleFrom(
            backgroundColor: main ? AppColors.primary : AppColors.gray1,
            shape: const StadiumBorder(),
          ),
          child: ReText(label, fontSize: 15, fontWeight: 1000, color: main ? Colors.white : AppColors.black1),
        ),
      ),
    );

// ----------------------------------------------------------------- sounds

Future<void> showDeskSoundSheet(BuildContext context, HallSoundMixer mixer) {
  SoundSuggestionSender? send;
  try {
    send = feedbackSoundSender(FeedbackRepository(context.read<GraphQLRepository>()));
  } catch (_) {}
  return _showSheet<void>(
    context,
    scroll: false,
    (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _title('صداها'),
        _text('هر صدایی روشن باشه هدفون می‌ره روی سرت. بارون روی شیشه‌ی پنجره‌ات هم می‌باره.'),
        const SizedBox(height: 4),
        Flexible(
          child: SizedBox(
            height: 430,
            child: HallSoundPanel(
              mixer: mixer,
              padding: const EdgeInsets.fromLTRB(0, 4, 0, 12),
              onSuggest: send == null ? null : () => showSuggestSoundSheet(context, send!),
            ),
          ),
        ),
      ],
    ),
  );
}

// ------------------------------------------------------------------ break

/// True starts the five-minute break.
Future<bool?> showDeskBreakSheet(BuildContext context) => _showSheet<bool>(
      context,
      (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title('یه چای بخوریم؟'),
          _text('۵ دقیقه استراحت. تایمر درس متوقف می‌شه و پنجره‌ات کم‌نور می‌شه که بقیه بدونن داری استراحت می‌کنی.'),
          deskButton('شروع استراحت ۵ دقیقه‌ای', key: const ValueKey('desk-break-start'), onTap: () => Navigator.of(context).pop(true)),
          deskButton('نه، ادامه می‌دم', main: false, onTap: () => Navigator.of(context).pop(false)),
        ],
      ),
    );
