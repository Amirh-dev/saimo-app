// The first wardrobe batch, a copy of simo-backend's
// internal/service/hall_wardrobe.json. The server's list replaces it once
// fetched; this one draws Mochi offline and against an older backend.
// Regenerate by copying that file; do not edit by hand.

const hallWardrobeFirstBatch = r'''
[
  {
    "slot": "hair",
    "id": "none",
    "name": "بی‌مو",
    "hours": 0
  },
  {
    "slot": "hair",
    "id": "tuft",
    "name": "یه تار",
    "hours": 0,
    "top": "<path d=\"M100 68 Q94 52 104 44 Q100 54 108 58 Q104 62 104 68Z\" fill=\"#3A2A2E\"/>"
  },
  {
    "slot": "hair",
    "id": "quiff",
    "name": "کاکل",
    "hours": 0,
    "top": "<path d=\"M58 98 C58 72 78 62 102 62 C126 62 142 74 142 98 Q132 84 116 86 Q126 70 110 62 Q116 80 98 84 Q74 82 58 98Z\" fill=\"#3A2A2E\"/><path d=\"M104 66 Q114 70 112 80\" stroke=\"#5A4448\" stroke-width=\"2.4\" fill=\"none\" stroke-linecap=\"round\"/>"
  },
  {
    "slot": "hair",
    "id": "bangs",
    "name": "چتری",
    "hours": 0,
    "top": "<path d=\"M50 104 C52 74 72 62 100 62 C128 62 148 74 150 104 Q140 92 124 95 Q112 86 100 92 Q88 86 76 95 Q60 92 50 104Z\" fill=\"#3A2A2E\"/><path d=\"M70 72 Q84 66 98 68\" stroke=\"#5A4448\" stroke-width=\"3\" fill=\"none\" stroke-linecap=\"round\"/>"
  },
  {
    "slot": "hair",
    "id": "curly",
    "name": "فرفری",
    "hours": 10,
    "top": "<path d=\"M50 104 C52 74 72 62 100 62 C128 62 148 74 150 104 Q140 92 124 95 Q112 86 100 92 Q88 86 76 95 Q60 92 50 104Z\" fill=\"#3A2A2E\"/><circle cx=\"56\" cy=\"92\" r=\"10\" fill=\"#3A2A2E\"/><circle cx=\"62\" cy=\"78\" r=\"10\" fill=\"#3A2A2E\"/><circle cx=\"74\" cy=\"68\" r=\"10\" fill=\"#3A2A2E\"/><circle cx=\"88\" cy=\"62\" r=\"10\" fill=\"#3A2A2E\"/><circle cx=\"102\" cy=\"60\" r=\"10\" fill=\"#3A2A2E\"/><circle cx=\"116\" cy=\"62\" r=\"10\" fill=\"#3A2A2E\"/><circle cx=\"130\" cy=\"68\" r=\"10\" fill=\"#3A2A2E\"/><circle cx=\"140\" cy=\"78\" r=\"10\" fill=\"#3A2A2E\"/><circle cx=\"146\" cy=\"92\" r=\"10\" fill=\"#3A2A2E\"/><path d=\"M82 66 q4 -4 8 0 M110 64 q4 -4 8 0\" stroke=\"#5A4448\" stroke-width=\"2\" fill=\"none\"/>"
  },
  {
    "slot": "hair",
    "id": "bun",
    "name": "گوجه‌ای",
    "hours": 20,
    "top": "<circle cx=\"100\" cy=\"50\" r=\"15\" fill=\"#3A2A2E\"/><path d=\"M90 46 q6 -6 12 -2\" stroke=\"#5A4448\" stroke-width=\"2.4\" fill=\"none\"/><path d=\"M50 104 C52 74 72 62 100 62 C128 62 148 74 150 104 Q140 92 124 95 Q112 86 100 92 Q88 86 76 95 Q60 92 50 104Z\" fill=\"#3A2A2E\"/>"
  },
  {
    "slot": "hair",
    "id": "long",
    "name": "بلند",
    "hours": 35,
    "top": "<path d=\"M52 98 Q38 134 42 172 L60 170 Q54 134 62 104Z M148 98 Q162 134 158 172 L140 170 Q146 134 138 104Z\" fill=\"#3A2A2E\"/><path d=\"M50 104 C52 74 72 62 100 62 C128 62 148 74 150 104 Q140 92 124 95 Q112 86 100 92 Q88 86 76 95 Q60 92 50 104Z\" fill=\"#3A2A2E\"/>"
  },
  {
    "slot": "outfit",
    "id": "tee",
    "name": "تی‌شرت",
    "hours": 0,
    "wear": "<path d=\"M34 200 C34 174 50 162 70 160 L130 160 C150 162 166 174 166 200Z\" fill=\"#5D8FD8\"/><path d=\"M84 160 Q100 172 116 160\" stroke=\"#3F6DB5\" stroke-width=\"4\" fill=\"none\"/>"
  },
  {
    "slot": "outfit",
    "id": "hoodie",
    "name": "هودی",
    "hours": 0,
    "wear": "<path d=\"M34 200 C34 174 50 162 70 160 L130 160 C150 162 166 174 166 200Z\" fill=\"#8A7CC8\"/><path d=\"M74 160 Q100 180 126 160\" stroke=\"#6F61AE\" stroke-width=\"7\" fill=\"none\"/><path d=\"M92 172 v16 M108 172 v16\" stroke=\"#F3F0FA\" stroke-width=\"3\" stroke-linecap=\"round\"/><path d=\"M80 190 h40 v10 h-40Z\" fill=\"#7A6CBA\"/>"
  },
  {
    "slot": "outfit",
    "id": "sweater",
    "name": "ژاکت",
    "hours": 0,
    "wear": "<path d=\"M34 200 C34 174 50 162 70 160 L130 160 C150 162 166 174 166 200Z\" fill=\"#E9B949\"/><path d=\"M40 178 H160 M36 192 H164\" stroke=\"#D49F2E\" stroke-width=\"4\"/><path d=\"M80 160 Q100 168 120 160 L120 166 Q100 174 80 166Z\" fill=\"#D49F2E\"/>"
  },
  {
    "slot": "outfit",
    "id": "doctor",
    "name": "دکتر",
    "hours": 70,
    "wear": "<path d=\"M36 200 C34 176 40 158 50 150 L78 170 L96 200Z\" fill=\"#FFFFFF\"/><path d=\"M164 200 C166 176 160 158 150 150 L122 170 L104 200Z\" fill=\"#FFFFFF\"/><path d=\"M50 150 L78 170 L70 176 L48 160Z M150 150 L122 170 L130 176 L152 160Z\" fill=\"#E3E8F0\"/><path d=\"M68 150 Q70 178 100 180 Q130 178 132 150\" stroke=\"#3A4A6A\" stroke-width=\"4\" fill=\"none\" stroke-linecap=\"round\"/><circle cx=\"100\" cy=\"182\" r=\"7\" fill=\"#B9BDC6\" stroke=\"#3A4A6A\" stroke-width=\"3\"/>",
    "top": "<circle cx=\"100\" cy=\"84\" r=\"12\" fill=\"#D9DEE6\" stroke=\"#9AA2B0\" stroke-width=\"3\"/><circle cx=\"97\" cy=\"81\" r=\"3\" fill=\"#FFFFFF\"/>"
  },
  {
    "slot": "outfit",
    "id": "engineer",
    "name": "مهندس",
    "hours": 70,
    "wear": "<path d=\"M34 200 C34 174 50 162 70 160 L130 160 C150 162 166 174 166 200Z\" fill=\"#6F9BD6\"/><path d=\"M80 159 L100 172 L90 184Z M120 159 L100 172 L110 184Z\" fill=\"#F4F8FD\" stroke=\"#C9D8EA\" stroke-width=\"1.6\" stroke-linejoin=\"round\"/><rect x=\"116\" y=\"178\" width=\"18\" height=\"16\" rx=\"2\" fill=\"#5C88C4\"/><rect x=\"119\" y=\"170\" width=\"3\" height=\"11\" rx=\"1.5\" fill=\"#E0505F\"/><rect x=\"124\" y=\"171\" width=\"3\" height=\"10\" rx=\"1.5\" fill=\"#2F4A7A\"/><path d=\"M82 161 Q100 186 118 161\" stroke=\"#23305A\" stroke-width=\"3\" fill=\"none\"/><rect x=\"91\" y=\"182\" width=\"18\" height=\"15\" rx=\"2.5\" fill=\"#FFFFFF\" stroke=\"#C9D3E0\" stroke-width=\"1.2\"/><rect x=\"91\" y=\"182\" width=\"18\" height=\"4.5\" rx=\"2\" fill=\"#23305A\"/><circle cx=\"96\" cy=\"191\" r=\"2.4\" fill=\"#C9D3E0\"/><path d=\"M101 190 h6 M101 193 h4\" stroke=\"#C9D3E0\" stroke-width=\"1.4\"/>",
    "top": "<g transform=\"translate(54 168) rotate(-38)\"><rect x=\"-7\" y=\"-25\" width=\"14\" height=\"50\" rx=\"3\" fill=\"#2F5FA8\"/><path d=\"M-7 -10 h14 M-7 8 h14\" stroke=\"#9CC0F0\" stroke-width=\"1.4\"/><ellipse cy=\"-25\" rx=\"7\" ry=\"3\" fill=\"#9CC0F0\"/><ellipse cy=\"-25\" rx=\"2.6\" ry=\"1.2\" fill=\"#2F5FA8\"/></g>"
  },
  {
    "slot": "outfit",
    "id": "lawyer",
    "name": "وکیل",
    "hours": 70,
    "wear": "<path d=\"M34 200 C34 172 50 160 70 158 L130 158 C150 160 166 172 166 200Z\" fill=\"#262A3B\"/><path d=\"M82 158 L100 196 L118 158Z\" fill=\"#FFFFFF\"/><path d=\"M70 158 L92 196 L84 200 L64 166Z M130 158 L108 196 L116 200 L136 166Z\" fill=\"#1A1D2B\"/><path d=\"M96 166 L104 166 L106 190 L100 198 L94 190Z\" fill=\"#9E2F3C\"/>",
    "top": "<g transform=\"translate(152 160) scale(.62)\"><path d=\"M0 -26 V12 M-14 12 H14\" stroke=\"#C9A14A\" stroke-width=\"3.4\" stroke-linecap=\"round\"/><path d=\"M-20 -20 H20\" stroke=\"#C9A14A\" stroke-width=\"3\" stroke-linecap=\"round\"/><circle cy=\"-27\" r=\"3.4\" fill=\"#C9A14A\"/><path d=\"M-20 -20 L-27 -4 M-20 -20 L-13 -4 M20 -20 L13 -4 M20 -20 L27 -4\" stroke=\"#C9A14A\" stroke-width=\"1.6\"/><path d=\"M-29 -4 Q-20 6 -11 -4Z M11 -4 Q20 6 29 -4Z\" fill=\"#E2BE62\"/></g>"
  },
  {
    "slot": "outfit",
    "id": "poet",
    "name": "شاعر",
    "hours": 70,
    "wear": "<path d=\"M30 200 C30 170 46 156 64 152 Q100 172 136 152 C154 156 170 170 170 200Z\" fill=\"#7A5C8E\"/><path d=\"M64 152 Q100 172 136 152 L128 200 L72 200Z\" fill=\"#E8DCC2\"/><circle cx=\"72\" cy=\"164.0\" r=\"1.6\" fill=\"#C9A14A\"/><circle cx=\"79\" cy=\"167.1\" r=\"1.6\" fill=\"#C9A14A\"/><circle cx=\"86\" cy=\"169.3\" r=\"1.6\" fill=\"#C9A14A\"/><circle cx=\"93\" cy=\"170.6\" r=\"1.6\" fill=\"#C9A14A\"/><circle cx=\"100\" cy=\"171.0\" r=\"1.6\" fill=\"#C9A14A\"/><circle cx=\"107\" cy=\"170.6\" r=\"1.6\" fill=\"#C9A14A\"/><circle cx=\"114\" cy=\"169.3\" r=\"1.6\" fill=\"#C9A14A\"/><circle cx=\"121\" cy=\"167.1\" r=\"1.6\" fill=\"#C9A14A\"/><circle cx=\"128\" cy=\"164.0\" r=\"1.6\" fill=\"#C9A14A\"/>",
    "top": "<path d=\"M64 84 C64 60 136 60 136 84 Q100 92 64 84Z\" fill=\"#6A4A3A\"/><path d=\"M64 84 Q100 92 136 84 L136 90 Q100 98 64 90Z\" fill=\"#54382C\"/><g transform=\"translate(150 164) rotate(24) scale(.85)\"><path d=\"M0 18 C-12 -4 -6 -30 6 -44 C10 -26 8 -2 0 18Z\" fill=\"#FFFFFF\" stroke=\"#D6CFC2\" stroke-width=\"1.6\"/><path d=\"M0 18 L4 -36\" stroke=\"#C9BFAE\" stroke-width=\"1.4\"/><path d=\"M0 18 L-2 26\" stroke=\"#2A2230\" stroke-width=\"2.4\" stroke-linecap=\"round\"/></g><g transform=\"translate(50 174) rotate(-10)\"><rect x=\"-14\" y=\"-12\" width=\"28\" height=\"22\" rx=\"3\" fill=\"#2F5D50\"/><path d=\"M0 -12 V10\" stroke=\"#C9A14A\" stroke-width=\"1.6\"/><path d=\"M-10 -4 h6 M4 -4 h6\" stroke=\"#C9A14A\" stroke-width=\"1.4\"/></g>"
  },
  {
    "slot": "acc",
    "id": "none",
    "name": "هیچی",
    "hours": 0
  },
  {
    "slot": "acc",
    "id": "phones",
    "name": "هدفون",
    "hours": 0,
    "top": "<path d=\"M42 118 Q42 62 100 62 Q158 62 158 118\" stroke=\"#3A3550\" stroke-width=\"7\" fill=\"none\" stroke-linecap=\"round\"/><rect x=\"34\" y=\"104\" width=\"16\" height=\"32\" rx=\"7.5\" fill=\"#3A3550\"/><rect x=\"150\" y=\"104\" width=\"16\" height=\"32\" rx=\"7.5\" fill=\"#3A3550\"/><rect x=\"37\" y=\"110\" width=\"6\" height=\"20\" rx=\"3\" fill=\"#F14922\"/><rect x=\"157\" y=\"110\" width=\"6\" height=\"20\" rx=\"3\" fill=\"#F14922\"/>",
    "phones": true
  },
  {
    "slot": "acc",
    "id": "glasses",
    "name": "عینک",
    "hours": 0,
    "face": "<g fill=\"none\" stroke=\"#2A2230\" stroke-width=\"2.6\"><circle cx=\"81\" cy=\"122\" r=\"11\"/><circle cx=\"119\" cy=\"122\" r=\"11\"/><path d=\"M92 122 Q100 118 108 122\"/></g>"
  },
  {
    "slot": "acc",
    "id": "bow",
    "name": "پاپیون",
    "hours": 0,
    "top": "<g transform=\"translate(132 78) rotate(18)\"><path d=\"M0 0 L-16 -10 L-16 10Z M0 0 L16 -10 L16 10Z\" fill=\"#F0607A\"/><circle r=\"5\" fill=\"#D94A64\"/></g>"
  },
  {
    "slot": "acc",
    "id": "beanie",
    "name": "کلاه بافتنی",
    "hours": 5,
    "top": "<path d=\"M56 92 C56 44 144 44 144 92Z\" fill=\"#D9654B\"/><rect x=\"52\" y=\"82\" width=\"96\" height=\"16\" rx=\"8\" fill=\"#B84E38\"/><circle cx=\"100\" cy=\"48\" r=\"10\" fill=\"#F3E6D3\"/>"
  },
  {
    "slot": "acc",
    "id": "scarf",
    "name": "شال‌گردن",
    "hours": 15,
    "top": "<path d=\"M50 160 Q100 184 150 160 L152 176 Q100 200 48 176Z\" fill=\"#C94B4B\"/><path d=\"M118 180 L124 200 L136 200 L130 176Z\" fill=\"#B23F3F\"/>"
  },
  {
    "slot": "acc",
    "id": "shades",
    "name": "عینک آفتابی",
    "hours": 30,
    "top": "<path d=\"M70 114 h22 q2 0 2 3 q-2 13 -13 13 q-11 0 -13 -13 q0 -3 2 -3Z M108 114 h22 q2 0 2 3 q-2 13 -13 13 q-11 0 -13 -13 q0 -3 2 -3Z\" fill=\"#23232B\"/><path d=\"M94 118 Q100 114 106 118\" stroke=\"#23232B\" stroke-width=\"3\" fill=\"none\"/><path d=\"M74 118 l8 0\" stroke=\"#FFFFFF\" stroke-width=\"2\" opacity=\".6\" stroke-linecap=\"round\"/>"
  },
  {
    "slot": "acc",
    "id": "goldphones",
    "name": "هدفون طلایی",
    "hours": 50,
    "top": "<path d=\"M42 118 Q42 62 100 62 Q158 62 158 118\" stroke=\"#D9A82E\" stroke-width=\"7\" fill=\"none\" stroke-linecap=\"round\"/><rect x=\"34\" y=\"104\" width=\"16\" height=\"32\" rx=\"7.5\" fill=\"#E9B949\"/><rect x=\"150\" y=\"104\" width=\"16\" height=\"32\" rx=\"7.5\" fill=\"#E9B949\"/><rect x=\"38\" y=\"110\" width=\"5\" height=\"20\" rx=\"2.5\" fill=\"#FFF4C9\"/><rect x=\"157\" y=\"110\" width=\"5\" height=\"20\" rx=\"2.5\" fill=\"#FFF4C9\"/>",
    "phones": true
  },
  {
    "slot": "tattoo",
    "id": "none",
    "name": "هیچی",
    "hours": 0
  },
  {
    "slot": "tattoo",
    "id": "heart",
    "name": "قلب",
    "hours": 0,
    "top": "<g transform=\"translate(138 152) scale(1.5)\"><path d=\"M0 5 C-8 -1 -6 -7 -2.5 -7 C-1 -7 0 -6 0 -5 C0 -6 1 -7 2.5 -7 C6 -7 8 -1 0 5Z\" fill=\"#E0505F\"/></g>"
  },
  {
    "slot": "tattoo",
    "id": "star",
    "name": "ستاره",
    "hours": 0,
    "top": "<g transform=\"translate(138 152) scale(1.5)\"><path transform=\"translate(0.0 0.0) scale(0.667)\" d=\"M0 -9 L2.6 -2.8 L9 -2.8 L3.8 1.2 L5.8 7.6 L0 3.8 L-5.8 7.6 L-3.8 1.2 L-9 -2.8 L-2.6 -2.8Z\" fill=\"#4A5AA8\"/></g>"
  },
  {
    "slot": "tattoo",
    "id": "bolt",
    "name": "رعد",
    "hours": 10,
    "top": "<g transform=\"translate(138 152) scale(1.5)\"><path d=\"M2 -8 L-5 1 L0 1 L-2 8 L5 -1 L0 -1Z\" fill=\"#E9A92E\"/></g>"
  },
  {
    "slot": "tattoo",
    "id": "flower",
    "name": "گل",
    "hours": 25,
    "top": "<g transform=\"translate(138 152) scale(1.5)\"><ellipse rx=\"2.6\" ry=\"4\" transform=\"rotate(0) translate(0 -4)\" fill=\"#F08AA8\"/><ellipse rx=\"2.6\" ry=\"4\" transform=\"rotate(72) translate(0 -4)\" fill=\"#F08AA8\"/><ellipse rx=\"2.6\" ry=\"4\" transform=\"rotate(144) translate(0 -4)\" fill=\"#F08AA8\"/><ellipse rx=\"2.6\" ry=\"4\" transform=\"rotate(216) translate(0 -4)\" fill=\"#F08AA8\"/><ellipse rx=\"2.6\" ry=\"4\" transform=\"rotate(288) translate(0 -4)\" fill=\"#F08AA8\"/><circle r=\"2.2\" fill=\"#F5D24A\"/></g>"
  },
  {
    "slot": "tattoo",
    "id": "moon",
    "name": "ماه",
    "hours": 45,
    "top": "<g transform=\"translate(138 152) scale(1.5)\"><path d=\"M3 -7 A7.5 7.5 0 1 0 3 7 A6 6 0 1 1 3 -7Z\" fill=\"#6A78C8\"/></g>"
  }
]
''';
