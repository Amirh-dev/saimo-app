import 'dart:math';

import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/own_notes.dart';

/// A backpack far bigger than anyone's: the server keeps at most 5000 cards.
const _words = [
  'شتاب', 'سرعت', 'متوسط', 'حرکت', 'جسم', 'نیرو', 'گویچه‌های', 'قرمز', 'سفید', 'خون', 'یاخته', 'پروتئین', 'غشا', 'انرژی', 'مولکول', 'اکسیژن', //
  'تنفس', 'میتوکندری', 'آنزیم', 'قلب', 'دریچهٔ', 'سرخرگ', 'مویرگ', 'تابع', 'مشتق', 'حد', 'معادله', 'بردار', 'زمان', 'مکان', 'می‌شود', 'است', //
  'که', 'در', 'از', 'به', 'را', 'با', 'هر', 'یک', 'بیشتر', 'کمتر', 'افزایش', 'کاهش', 'واکنش', 'تعادل', 'غلظت', 'اسید', 'باز', 'یون', 'الکترون', 'اتم',
];

final _r = Random(7);
String someText(int words) => [for (var i = 0; i < words; i++) _words[_r.nextInt(_words.length)]].join(' ');

List<ReviewItem> manyCards(int n, {int decks = 60}) => [
      for (var i = 0; i < n; i++)
        ReviewItem(id: 'c$i', noteId: 'deck${i % decks}', noteTitle: 'دستهٔ ${i % decks}', source: ReviewSource.card, front: '${someText(12)}؟', back: someText(18), level: 1, intervals: const []),
    ];

List<OwnNote> manyNotes(int n, {int blocks = 40}) => [
      for (var i = 0; i < n; i++)
        OwnNote(id: 'o$i', title: 'جزوهٔ $i ${someText(2)}', updatedAt: 't1', blocks: [
          for (var b = 0; b < blocks; b++) OwnBlock(id: 'b$b', type: b % 8 == 0 ? OwnBlockType.h2 : OwnBlockType.p, text: someText(b % 8 == 0 ? 3 : 25)),
        ]),
    ];
