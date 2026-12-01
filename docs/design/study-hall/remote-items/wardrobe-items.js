// v1 wardrobe for Mochi: four tabs, a few free items each, the rest locked
// behind TOTAL study hours (try-on allowed, saving is not).
// Every item returns mochi() options to merge; `h` = hours needed (0 = free).
const HAIR_C = '#3A2A2E';
const cap = c => `<path d="M50 104 C52 74 72 62 100 62 C128 62 148 74 150 104 Q140 92 124 95 Q112 86 100 92 Q88 86 76 95 Q60 92 50 104Z" fill="${c}"/>`;
const HAIR = {
  none: '',
  tuft: `<path d="M100 68 Q94 52 104 44 Q100 54 108 58 Q104 62 104 68Z" fill="${HAIR_C}"/>`,
  quiff: `<path d="M58 98 C58 72 78 62 102 62 C126 62 142 74 142 98 Q132 84 116 86 Q126 70 110 62 Q116 80 98 84 Q74 82 58 98Z" fill="${HAIR_C}"/><path d="M104 66 Q114 70 112 80" stroke="#5A4448" stroke-width="2.4" fill="none" stroke-linecap="round"/>`,
  bangs: cap(HAIR_C) + `<path d="M70 72 Q84 66 98 68" stroke="#5A4448" stroke-width="3" fill="none" stroke-linecap="round"/>`,
  curly: cap(HAIR_C) + [[56, 92], [62, 78], [74, 68], [88, 62], [102, 60], [116, 62], [130, 68], [140, 78], [146, 92]].map(([x, y]) => `<circle cx="${x}" cy="${y}" r="10" fill="${HAIR_C}"/>`).join('') + `<path d="M82 66 q4 -4 8 0 M110 64 q4 -4 8 0" stroke="#5A4448" stroke-width="2" fill="none"/>`,
  bun: `<circle cx="100" cy="50" r="15" fill="${HAIR_C}"/><path d="M90 46 q6 -6 12 -2" stroke="#5A4448" stroke-width="2.4" fill="none"/>` + cap(HAIR_C),
  long: `<path d="M52 98 Q38 134 42 172 L60 170 Q54 134 62 104Z M148 98 Q162 134 158 172 L140 170 Q146 134 138 104Z" fill="${HAIR_C}"/>` + cap(HAIR_C),
};
const body = c => `<path d="M34 200 C34 174 50 162 70 160 L130 160 C150 162 166 174 166 200Z" fill="${c}"/>`;
const costume = n => { const c = COSTUMES.find(x => x.n === n).o; return { wear: c.wear || '', over: c.over || '', back: c.back || '' }; };
const OUTFIT = {
  none: {},
  tee: { wear: body('#5D8FD8') + `<path d="M84 160 Q100 172 116 160" stroke="#3F6DB5" stroke-width="4" fill="none"/>` },
  hoodie: { wear: body('#8A7CC8') + `<path d="M74 160 Q100 180 126 160" stroke="#6F61AE" stroke-width="7" fill="none"/><path d="M92 172 v16 M108 172 v16" stroke="#F3F0FA" stroke-width="3" stroke-linecap="round"/><path d="M80 190 h40 v10 h-40Z" fill="#7A6CBA"/>` },
  sweater: { wear: body('#E9B949') + `<path d="M40 178 H160 M36 192 H164" stroke="#D49F2E" stroke-width="4"/><path d="M80 160 Q100 168 120 160 L120 166 Q100 174 80 166Z" fill="#D49F2E"/>` },
  doctor: costume('دکتر'),
  engineer: costume('مهندس'),
  lawyer: {
    wear: `<path d="M34 200 C34 172 50 160 70 158 L130 158 C150 160 166 172 166 200Z" fill="#262A3B"/><path d="M82 158 L100 196 L118 158Z" fill="#FFFFFF"/><path d="M70 158 L92 196 L84 200 L64 166Z M130 158 L108 196 L116 200 L136 166Z" fill="#1A1D2B"/><path d="M96 166 L104 166 L106 190 L100 198 L94 190Z" fill="#9E2F3C"/>`,
    over: `<g transform="translate(160 150)"><path d="M0 -26 V12 M-14 12 H14" stroke="#C9A14A" stroke-width="3.4" stroke-linecap="round"/><path d="M-20 -20 H20" stroke="#C9A14A" stroke-width="3" stroke-linecap="round"/><circle cy="-27" r="3.4" fill="#C9A14A"/><path d="M-20 -20 L-27 -4 M-20 -20 L-13 -4 M20 -20 L13 -4 M20 -20 L27 -4" stroke="#C9A14A" stroke-width="1.6"/><path d="M-29 -4 Q-20 6 -11 -4Z M11 -4 Q20 6 29 -4Z" fill="#E2BE62"/></g>`,
  },
  poet: {
    wear: `<path d="M30 200 C30 170 46 156 64 152 Q100 172 136 152 C154 156 170 170 170 200Z" fill="#7A5C8E"/><path d="M64 152 Q100 172 136 152 L128 200 L72 200Z" fill="#E8DCC2"/><path d="M68 160 Q100 178 132 160" stroke="#C9A14A" stroke-width="3" fill="none" stroke-dasharray="4 4"/>`,
    over: `<path d="M64 84 C64 60 136 60 136 84 Q100 92 64 84Z" fill="#6A4A3A"/><path d="M64 84 Q100 92 136 84 L136 90 Q100 98 64 90Z" fill="#54382C"/>
      <g transform="translate(160 160) rotate(24)"><path d="M0 18 C-12 -4 -6 -30 6 -44 C10 -26 8 -2 0 18Z" fill="#FFFFFF" stroke="#D6CFC2" stroke-width="1.6"/><path d="M0 18 L4 -36" stroke="#C9BFAE" stroke-width="1.4"/><path d="M0 18 L-2 26" stroke="#2A2230" stroke-width="2.4" stroke-linecap="round"/></g>
      <g transform="translate(40 172) rotate(-10)"><rect x="-14" y="-12" width="28" height="22" rx="3" fill="#2F5D50"/><path d="M0 -12 V10" stroke="#C9A14A" stroke-width="1.6"/><path d="M-10 -4 h6 M4 -4 h6" stroke="#C9A14A" stroke-width="1.4"/></g>`,
  },
};
const ACC = {
  none: { phones: false },
  phones: { phones: true },
  glasses: { addons: ['glasses'] },
  bow: { addons: ['bow'] },
  beanie: { acc: 'beanie' },
  scarf: { acc: 'scarf' },
  shades: { over: `<g><path d="M70 114 h22 q2 0 2 3 q-2 13 -13 13 q-11 0 -13 -13 q0 -3 2 -3Z M108 114 h22 q2 0 2 3 q-2 13 -13 13 q-11 0 -13 -13 q0 -3 2 -3Z" fill="#23232B"/><path d="M94 118 Q100 114 106 118" stroke="#23232B" stroke-width="3" fill="none"/><path d="M74 118 l8 0" stroke="#fff" stroke-width="2" opacity=".6" stroke-linecap="round"/></g>` },
  goldphones: { over: `<path d="M42 118 Q42 62 100 62 Q158 62 158 118" stroke="#D9A82E" stroke-width="7" fill="none" stroke-linecap="round"/><rect x="34" y="104" width="16" height="32" rx="7.5" fill="#E9B949"/><rect x="150" y="104" width="16" height="32" rx="7.5" fill="#E9B949"/><rect x="38" y="110" width="5" height="20" rx="2.5" fill="#FFF4C9"/><rect x="157" y="110" width="5" height="20" rx="2.5" fill="#FFF4C9"/>` },
};
const tat = s => `<g transform="translate(138 152) scale(1.5)">${s}</g>`;
const TATTOO = {
  none: '',
  heart: tat(`<path d="M0 5 C-8 -1 -6 -7 -2.5 -7 C-1 -7 0 -6 0 -5 C0 -6 1 -7 2.5 -7 C6 -7 8 -1 0 5Z" fill="#E0505F"/>`),
  star: tat(star(0, 0, 6, '#4A5AA8')),
  bolt: tat(`<path d="M2 -8 L-5 1 L0 1 L-2 8 L5 -1 L0 -1Z" fill="#E9A92E"/>`),
  flower: tat([0, 72, 144, 216, 288].map(a => `<ellipse rx="2.6" ry="4" transform="rotate(${a}) translate(0 -4)" fill="#F08AA8"/>`).join('') + `<circle r="2.2" fill="#F5D24A"/>`),
  moon: tat(`<path d="M3 -7 A7.5 7.5 0 1 0 3 7 A6 6 0 1 1 3 -7Z" fill="#6A78C8"/>`),
};
// tab -> [key, label, hours]
const WARDROBE = {
  'مو': [['none', 'بی‌مو', 0], ['tuft', 'یه تار', 0], ['quiff', 'کاکل', 0], ['bangs', 'چتری', 0], ['curly', 'فرفری', 10], ['bun', 'گوجه‌ای', 20], ['long', 'بلند', 35]],
  'لباس': [['tee', 'تی‌شرت', 0], ['hoodie', 'هودی', 0], ['sweater', 'ژاکت', 0], ['doctor', 'دکتر', 70], ['engineer', 'مهندس', 70], ['lawyer', 'وکیل', 70], ['poet', 'شاعر', 70]],
  'اکسسوری': [['phones', 'هدفون', 0], ['glasses', 'عینک', 0], ['bow', 'پاپیون', 0], ['beanie', 'کلاه بافتنی', 5], ['scarf', 'شال‌گردن', 15], ['shades', 'عینک آفتابی', 30], ['goldphones', 'هدفون طلایی', 50]],
  'تتو': [['heart', 'قلب', 0], ['star', 'ستاره', 0], ['bolt', 'رعد', 10], ['flower', 'گل', 25], ['moon', 'ماه', 45]],
};
// Compose a look {color, hair, outfit, acc, tattoo, face:[...], mood}
function lookOpts(l) {
  const o = OUTFIT[l.outfit || 'none'], a = ACC[l.acc || 'none'];
  const addons = [...(l.face || []), ...(a.addons || []), ...(o.addons || [])];
  return {
    color: l.color || '#F6D7E6', mood: l.mood || 'normal', addons,
    phones: !!a.phones, acc: a.acc || '',
    back: (o.back || ''), wear: (o.wear || ''),
    over: (HAIR[l.hair || 'none'] || '') + (o.over || '') + (a.over || '') + (TATTOO[l.tattoo || 'none'] || ''),
  };
}

// Engineer v2: office/site engineer, not a builder. Three options.
const ENG_SHIRT = body('#6F9BD6') + `<path d="M80 159 L100 172 L90 184Z M120 159 L100 172 L110 184Z" fill="#F4F8FD" stroke="#C9D8EA" stroke-width="1.6" stroke-linejoin="round"/>
  <rect x="116" y="178" width="18" height="16" rx="2" fill="#5C88C4"/><rect x="119" y="170" width="3" height="11" rx="1.5" fill="#E0505F"/><rect x="124" y="171" width="3" height="10" rx="1.5" fill="#2F4A7A"/>`;
const ENG_BADGE = `<path d="M82 161 Q100 186 118 161" stroke="#23305A" stroke-width="3" fill="none"/><rect x="91" y="182" width="18" height="15" rx="2.5" fill="#fff" stroke="#C9D3E0" stroke-width="1.2"/><rect x="91" y="182" width="18" height="4.5" rx="2" fill="#23305A"/><circle cx="96" cy="191" r="2.4" fill="#C9D3E0"/><path d="M101 190 h6 M101 193 h4" stroke="#C9D3E0" stroke-width="1.4"/>`;
const ENG_ROLL = `<g transform="translate(42 166) rotate(-38)"><rect x="-7" y="-30" width="14" height="60" rx="3" fill="#2F5FA8"/><path d="M-7 -14 h14 M-7 6 h14" stroke="#9CC0F0" stroke-width="1.4"/><ellipse cy="-30" rx="7" ry="3" fill="#9CC0F0"/><ellipse cy="-30" rx="2.6" ry="1.2" fill="#3D7CC9"/></g>`;
const ENG = {
  A: { n: 'پیراهن، کارت، نقشه‌ی لوله‌شده', o: { wear: ENG_SHIRT + ENG_BADGE, over: ENG_ROLL } },
  B: { n: 'همون + کلاه ایمنی سفید', o: { wear: ENG_SHIRT + ENG_BADGE, over: ENG_ROLL + `<path d="M58 92 C58 54 142 54 142 92Z" fill="#FAFBFD"/><path d="M93 58 h14 v34 h-14Z" fill="#E8ECF2"/><rect x="50" y="88" width="100" height="9" rx="4.5" fill="#E3E8F0"/><rect x="66" y="74" width="16" height="7" rx="2" fill="#3A6FD8"/>` } },
  C: { n: 'عینک، پیراهن، لپ‌تاپ', o: { addons: ['glasses'], wear: ENG_SHIRT, over: `<g transform="translate(100 186)"><path d="M-30 -22 h60 v26 h-60Z" fill="#AEB7C6"/><path d="M-26 -18 h52 v20 h-52Z" fill="#2C3550"/><path d="M-20 -12 h18 M-20 -7 h26 M-20 -2 h12" stroke="#7BD88F" stroke-width="2" stroke-linecap="round"/><path d="M-38 4 h76 l-6 8 h-64Z" fill="#C9D1DD"/></g>` } },
};
OUTFIT.engineer = ENG.A.o;
