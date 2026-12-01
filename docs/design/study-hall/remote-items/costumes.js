// Costume sets for Mochi. Each set = body colour + layers behind (back) and
// on top (over) + optional add-ons/mood. Mochi box: 200x200, eyes y=122,
// mouth y~138, arms near (44,156) and (156,156), bottom at y=200.
const coat = (c = '#FFFFFF', s = '#E3E8F0') => `<path d="M36 200 C34 176 40 158 50 150 L78 170 L96 200Z" fill="${c}"/><path d="M164 200 C166 176 160 158 150 150 L122 170 L104 200Z" fill="${c}"/>
  <path d="M50 150 L78 170 L70 176 L48 160Z M150 150 L122 170 L130 176 L152 160Z" fill="${s}"/>`;
const star = (x, y, r = 5, c = '#F5D24A') => `<path transform="translate(${x} ${y}) scale(${r / 9})" d="M0 -9 L2.6 -2.8 L9 -2.8 L3.8 1.2 L5.8 7.6 L0 3.8 L-5.8 7.6 L-3.8 1.2 L-9 -2.8 L-2.6 -2.8Z" fill="${c}"/>`;

const COSTUMES = [
  // ---------- dream jobs ----------
  { g: 'شغل رویایی', n: 'دکتر', d: 'روپوش سفید، گوشی پزشکی، آینه‌ی پیشونی', o: { phones: false, color: '#F5DCCB', wear: `<path d="M46 96 Q100 74 154 96" stroke="#3A4A6A" stroke-width="5" fill="none"/>`, wear: coat() + `<path d="M68 150 Q70 178 100 180 Q130 178 132 150" stroke="#3A4A6A" stroke-width="4" fill="none" stroke-linecap="round"/><circle cx="100" cy="182" r="7" fill="#B9BDC6" stroke="#3A4A6A" stroke-width="3"/>`, over: `<circle cx="100" cy="84" r="12" fill="#D9DEE6" stroke="#9AA2B0" stroke-width="3"/><circle cx="97" cy="81" r="3" fill="#fff"/>` } },
  { g: 'شغل رویایی', n: 'دانشمند', d: 'روپوش، عینک آزمایشگاه، لوله‌ی آزمایش', o: { phones: false, color: '#E6F0F7', wear: coat('#FFFFFF') + `<path d="M44 98 Q100 80 156 98" stroke="#3A4A6A" stroke-width="5" fill="none"/><circle cx="82" cy="96" r="12" fill="#9FD8F0" fill-opacity=".75" stroke="#3A4A6A" stroke-width="3.4"/><circle cx="118" cy="96" r="12" fill="#9FD8F0" fill-opacity=".75" stroke="#3A4A6A" stroke-width="3.4"/>`, over: `<g transform="translate(162 150) rotate(18)"><rect x="-7" y="-30" width="14" height="40" rx="7" fill="#fff" stroke="#9AA2B0" stroke-width="2.4"/><path d="M-5 -6 h10 v9 a5 5 0 0 1 -10 0Z" fill="#7BD88F"/><circle cx="0" cy="-12" r="2" fill="#7BD88F"/><circle cx="2" cy="-20" r="1.4" fill="#7BD88F"/></g>` } },
  { g: 'شغل رویایی', n: 'مهندس', d: 'کلاه ایمنی، جلیقه‌ی شب‌رنگ، نقشه', o: { phones: false, color: '#FFE3C8', wear: `<path d="M36 200 C34 178 40 160 52 152 L80 168 L86 200Z" fill="#F27A2A"/><path d="M164 200 C166 178 160 160 148 152 L120 168 L114 200Z" fill="#F27A2A"/><path d="M38 182 L84 186 M162 182 L116 186" stroke="#F4F4F4" stroke-width="6"/>`, over:
    `
    <path d="M50 96 C50 46 150 46 150 96Z" fill="#F5C02E"/><path d="M92 50 h16 v44 h-16Z" fill="#E8B21E"/><rect x="38" y="90" width="124" height="11" rx="5.5" fill="#E0A91C"/>
    <g transform="translate(40 168) rotate(-30)"><rect x="-6" y="-26" width="12" height="52" rx="6" fill="#5D8FD8"/><ellipse cx="0" cy="-26" rx="6" ry="3" fill="#9CC0F0"/></g>` } },
  { g: 'شغل رویایی', n: 'فضانورد', d: 'کلاه حبابی، لباس فضایی', o: { color: '#F6D7E6', phones: false, wear: `<path d="M34 200 C34 172 50 160 70 158 L130 158 C150 160 166 172 166 200Z" fill="#EEF1F6"/><rect x="82" y="172" width="36" height="20" rx="4" fill="#C9D2E0"/><circle cx="92" cy="182" r="3.4" fill="#F14922"/><circle cx="104" cy="182" r="3.4" fill="#4FB0E8"/><rect x="110" y="179" width="6" height="6" rx="1" fill="#7BD88F"/>`, over:
    `
    <ellipse cx="100" cy="160" rx="64" ry="10" fill="#C9D2E0"/><circle cx="100" cy="112" r="64" fill="#BFE6FF" fill-opacity=".22" stroke="#E8EEF6" stroke-width="6"/><path d="M58 84 Q70 62 92 56" stroke="#fff" stroke-width="5" fill="none" stroke-linecap="round" opacity=".8"/>` } },
  { g: 'شغل رویایی', n: 'کارآگاه', d: 'کلاه شکار، شنل کوتاه، ذره‌بین', o: { phones: false, color: '#FFF1D6', addons: ['moustache'], wear: `<path d="M20 148 Q100 176 180 148 L180 200 L20 200Z" fill="#8A6A48"/><path d="M20 178 Q100 198 180 178 M60 160 L56 200 M100 166 L100 200 M140 160 L144 200" stroke="#6E5236" stroke-width="2.4" fill="none"/><path d="M20 148 Q100 176 180 148 L180 160 Q100 190 20 160Z" fill="#7A5C3C"/><path d="M74 160 L100 172 L88 186Z M126 160 L100 172 L112 186Z" fill="#6E5236"/>`, over:
    `
    <path d="M52 94 C52 50 148 50 148 94Z" fill="#9C7A52"/><path d="M64 60 L136 60 M58 74 L142 74 M80 52 L76 94 M100 50 L100 94 M120 52 L124 94" stroke="#7A5C3C" stroke-width="2.2"/><path d="M40 92 Q52 104 70 96 L130 96 Q148 104 160 92 L150 88 L50 88Z" fill="#7A5C3C"/><circle cx="100" cy="50" r="5" fill="#6E5236"/>
    <g transform="translate(160 146)"><path d="M-8 18 L-20 40" stroke="#6E5236" stroke-width="7" stroke-linecap="round"/><circle r="17" fill="#CFEFFF" fill-opacity=".55" stroke="#B08A50" stroke-width="5"/><path d="M-8 -6 Q-4 -10 2 -10" stroke="#fff" stroke-width="3" fill="none" stroke-linecap="round"/></g>` } },
  { g: 'شغل رویایی', n: 'خلبان', d: 'کلاه چرمی، عینک خلبانی، شال سفید', o: { color: '#E6DDF7', phones: false, wear: `<path d="M44 160 Q100 184 156 160 L160 176 Q100 200 40 176Z" fill="#FFFFFF"/>`, over:
    `<path d="M48 104 C46 52 154 52 152 104 L152 128 Q146 134 140 128 L140 104 L60 104 L60 128 Q54 134 48 128Z" fill="#8A5A3A"/><path d="M60 104 L140 104" stroke="#6E4428" stroke-width="3"/>
    <path d="M52 90 Q100 76 148 90" stroke="#5A3A28" stroke-width="6" fill="none"/><circle cx="82" cy="86" r="11" fill="#7FC8E8" stroke="#C9A46A" stroke-width="4"/><circle cx="118" cy="86" r="11" fill="#7FC8E8" stroke="#C9A46A" stroke-width="4"/>
    <path d="M134 176 Q160 186 176 172 Q166 196 140 192Z" fill="#F0F2F6"/>` } },
  // ---------- occasions ----------
  { g: 'مناسبتی', n: 'یلدا', d: 'کلاه اناری، شال قرمز، کتاب حافظ', o: { phones: false, color: '#FFE3C8', over:
    `<path d="M46 160 Q100 184 154 160 L156 176 Q100 200 44 176Z" fill="#C8283B"/><path d="M60 170 l6 6 l6 -6 l6 6 l6 -6 M116 170 l6 6 l6 -6 l6 6 l6 -6" stroke="#F5D24A" stroke-width="2" fill="none"/>
    <circle cx="100" cy="66" r="34" fill="#C8283B"/><path d="M88 34 L92 26 L96 33 L100 24 L104 33 L108 26 L112 34Z" fill="#7A1F2B"/><ellipse cx="88" cy="56" rx="9" ry="5" fill="#fff" opacity=".35" transform="rotate(-30 88 56)"/>
    <g transform="translate(40 168) rotate(-12)"><rect x="-14" y="-18" width="28" height="34" rx="3" fill="#3A7A5A"/><rect x="-11" y="-15" width="22" height="28" rx="2" fill="none" stroke="#F5D24A" stroke-width="1.6"/><circle cx="0" cy="-1" r="4" fill="#F5D24A"/></g>` } },
  { g: 'مناسبتی', n: 'نوروز', d: 'سبزه روی سر با روبان، تُنگ ماهی', o: { phones: false, color: '#FFF1D6', over:
    `<path d="M66 82 Q70 70 76 82 Q80 60 86 80 Q90 54 96 78 Q100 50 104 78 Q110 54 114 80 Q120 60 124 82 Q130 70 134 82 Q100 96 66 82Z" fill="#6DBB4E"/><path d="M80 80 Q84 66 88 80 M108 78 Q112 64 116 80" stroke="#4E9A38" stroke-width="2" fill="none"/>
    <path d="M64 86 Q100 98 136 86 L134 94 Q100 106 66 94Z" fill="#E0394A"/><path d="M134 90 l14 -8 l-2 12 l12 6 l-14 2Z" fill="#E0394A"/>
    <g transform="translate(158 160)"><ellipse rx="19" ry="17" fill="#CFEFFF" fill-opacity=".7" stroke="#9FCDE8" stroke-width="2.4"/><path d="M-12 2 Q0 -6 12 2 Q0 14 -12 2Z" fill="#9FCDE8" opacity=".6"/><path d="M-6 -2 Q2 -8 8 -2 Q2 4 -6 -2Z M8 -2 l6 -4 l0 8Z" fill="#F28C28"/><circle cx="-2" cy="-3" r="1.2" fill="#2A2230"/></g>` } },
  { g: 'مناسبتی', n: 'شب امتحان', d: 'کلاه خواب، پیژامه‌ی راه‌راه، لیوان', o: { color: '#D6E8F7', mood: 'sleepy', phones: false, wear: `<path d="M34 200 C34 174 48 162 66 160 L134 160 C152 162 166 174 166 200Z" fill="#7C8FD8"/><path d="M40 176 L160 176 M36 190 L164 190" stroke="#AEBDF0" stroke-width="5"/>`, over:
    `
    <path d="M52 96 C54 60 92 50 120 60 Q150 70 168 112 Q156 102 146 100 Q150 98 148 96Z" fill="#4A5AA8"/><circle cx="170" cy="116" r="9" fill="#F3E6D3"/>${star(78, 76, 5)}${star(110, 66, 4)}${star(132, 84, 4)}<rect x="48" y="90" width="104" height="12" rx="6" fill="#3A4890"/>
    <g transform="translate(160 164)"><rect x="-13" y="-14" width="26" height="28" rx="5" fill="#fff"/><path d="M13 -6 q9 0 9 7 q0 7 -9 7" stroke="#fff" stroke-width="4" fill="none"/><rect x="-10" y="-11" width="20" height="6" rx="3" fill="#8A5A3A"/></g>` } },
  { g: 'مناسبتی', n: 'فارغ‌التحصیل', d: 'کلاه و ردا، طومار مدرک', o: { phones: false, color: '#D8F0D2', mood: 'happy', acc: 'cap', wear: `<path d="M34 200 C34 172 50 160 70 158 L130 158 C150 160 166 172 166 200Z" fill="#23263A"/><path d="M76 158 L100 186 L124 158" stroke="#E9B949" stroke-width="5" fill="none"/>`, over:
    `
    <g transform="translate(152 168) rotate(-28)"><rect x="-22" y="-7" width="44" height="14" rx="7" fill="#FFF8EC"/><rect x="-3" y="-8" width="6" height="16" fill="#D9364A"/></g>` } },
  // ---------- fun ----------
  { g: 'سرگرمی', n: 'جادوگر دانا', d: 'کلاه ستاره‌ای، ریش بلند سفید، عصا', o: { phones: false, color: '#E6DDF7', back:
    `<path d="M168 40 L160 200" stroke="#7A5232" stroke-width="7" stroke-linecap="round"/><circle cx="168" cy="36" r="10" fill="#8FE3FF"/><circle cx="168" cy="36" r="16" fill="#8FE3FF" opacity=".25"/>`, over:
    `<path d="M60 132 Q58 196 100 204 Q142 196 140 132 Q128 150 100 150 Q72 150 60 132Z" fill="#F4F4F4"/><path d="M100 150 Q96 176 100 200 M84 150 Q80 170 86 192 M116 150 Q120 170 114 192" stroke="#DADDE4" stroke-width="2.4" fill="none"/>
    <path d="M48 96 Q88 64 100 2 Q114 64 152 96Z" fill="#5B4AA8"/><ellipse cx="100" cy="94" rx="62" ry="10" fill="#4A3A90"/>${star(92, 60, 6)}${star(112, 36, 4)}${star(118, 76, 5)}` } },
  { g: 'سرگرمی', n: 'نینجای تمرکز', d: 'سربند قرمز، ماسک، فقط چشم‌ها', o: { phones: false, color: '#D6E8F7', mood: 'focus', wear: `<path d="M20 130 Q100 154 180 130 L180 172 Q100 194 20 172Z" fill="#2E2E40"/><path d="M20 96 Q100 82 180 96 L180 108 Q100 94 20 108Z" fill="#D9364A"/>`, over:
    `<path d="M142 98 Q170 90 184 104 Q166 100 150 106 Q172 112 178 128 Q160 114 142 108Z" fill="#D9364A"/><circle cx="100" cy="94" r="5" fill="#F5D24A"/>` } },
  { g: 'مناسبتی', n: 'تولد', d: 'کلاه بوقی، کیک با شمع', o: { color: '#F6D7E6', mood: 'happy', phones: false, over:
    `<path d="M74 82 L100 18 L126 82Z" fill="#7BC6E8"/><path d="M82 64 L118 64 M90 44 L110 44" stroke="#F5D24A" stroke-width="5"/><circle cx="100" cy="18" r="7" fill="#F14922"/>
    <g transform="translate(100 176)"><rect x="-26" y="-12" width="52" height="24" rx="6" fill="#FFF1D6"/><path d="M-26 -4 Q-20 2 -13 -4 Q-6 2 0 -4 Q6 2 13 -4 Q20 2 26 -4" stroke="#F0607A" stroke-width="4" fill="none"/><rect x="-2" y="-26" width="4" height="14" fill="#7BC6E8"/><path d="M0 -34 Q4 -29 0 -26 Q-4 -29 0 -34Z" fill="#F5A623"/></g>` } },
  { g: 'سرگرمی', n: 'شوالیه', d: 'کلاه‌خود با پر، سپر', o: { color: '#FFE3C8', phones: false, over:
    `<path d="M48 108 C46 50 154 50 152 108 L152 112 L48 112Z" fill="#AEB6C4"/><path d="M48 108 L152 108" stroke="#8A92A2" stroke-width="5"/><path d="M98 48 L102 48 L102 112 L98 112Z" fill="#8A92A2"/>
    <path d="M100 50 Q90 26 108 12 Q104 30 116 40 Q106 40 104 50Z" fill="#D9364A"/>
    <g transform="translate(46 168)"><path d="M-20 -22 L20 -22 L20 0 Q20 20 0 28 Q-20 20 -20 0Z" fill="#3D5BD9" stroke="#AEB6C4" stroke-width="4"/>${star(0, 0, 11)}</g>` } },
  { g: 'سرگرمی', n: 'هنرمند', d: 'کلاه بره، پالت رنگ، قلم‌مو', o: { color: '#E6F0F7', phones: false, wear: `<path d="M44 160 Q100 180 156 160 L156 172 Q100 192 44 172Z" fill="#2A2230"/>`, over:
    `<path d="M54 86 Q50 60 100 58 Q156 58 150 84 Q120 94 54 86Z" fill="#D9364A"/><path d="M98 58 l2 -10 l4 10Z" fill="#B82A3A"/>
    
    <g transform="translate(46 170) rotate(-14)"><path d="M-24 0 Q-24 -20 0 -20 Q24 -20 24 0 Q24 18 6 18 Q0 10 -8 16 Q-24 18 -24 0Z" fill="#E8C9A0"/><circle cx="-10" cy="-8" r="4" fill="#F14922"/><circle cx="2" cy="-12" r="4" fill="#3D8BE8"/><circle cx="12" cy="-4" r="4" fill="#5DBB4E"/><circle cx="8" cy="8" r="4" fill="#F5D24A"/></g>
    <path d="M160 176 L176 132" stroke="#8A5A3A" stroke-width="4" stroke-linecap="round"/><path d="M176 132 l3 -8 l-6 -1Z" fill="#3D8BE8"/>` } },
  { g: 'سرگرمی', n: 'فوتبالیست', d: 'پیراهن ورزشی، توپ', o: { color: '#FFF1D6', wear: `<path d="M34 200 C34 174 50 162 70 160 L130 160 C150 162 166 174 166 200Z" fill="#2E9E5B"/><path d="M84 160 L100 172 L116 160" stroke="#fff" stroke-width="4" fill="none"/><text x="100" y="194" text-anchor="middle" font-family="X" font-weight="1000" font-size="20" fill="#fff">۱۰</text>`, over:
    `
    <g transform="translate(158 176)"><circle r="16" fill="#fff" stroke="#2A2230" stroke-width="2"/><path d="M0 -6 L6 -2 L4 5 L-4 5 L-6 -2Z" fill="#2A2230"/><path d="M0 -6 V-16 M6 -2 L15 -5 M4 5 L9 13 M-4 5 L-9 13 M-6 -2 L-15 -5" stroke="#2A2230" stroke-width="1.6"/></g>` } },
];
