// Mochi: a soft bean with a face. No gender by default; optional add-ons
// (moustache, beard, lashes, bow, hair tuft, glasses) let people push it
// either way. Drawn in a 200x200 box, bottom centre at (100, 200).
function mochi({ color = '#F6D7E6', mood = 'normal', phones = true, addons = [], acc = '', back = '', over = '', wear = '' } = {}) {
  const INK = '#2A2230';
  const shade = mixC(color, '#000000', .07), rim = mixC(color, '#7A4A5A', .18);
  const has = a => addons.includes(a);
  let g = back;
  // body + a soft shadow side and a shine
  g += `<path d="M38 200 C30 128 60 66 100 66 C140 66 170 128 162 200Z" fill="${color}"/>`;
  g += `<path d="M162 200 C170 128 140 66 100 66 C132 80 150 130 146 200Z" fill="${shade}"/>`;
  g += `<ellipse cx="78" cy="90" rx="13" ry="6.5" fill="#fff" opacity=".55" transform="rotate(-28 78 90)"/>`;
  if (wear) { const id = 'mb' + (mochi.n = (mochi.n || 0) + 1); g += `<clipPath id="${id}"><path d="M38 200 C30 128 60 66 100 66 C140 66 170 128 162 200Z"/></clipPath><g clip-path="url(#${id})">${wear}</g>`; }
  // little arms resting forward
  g += `<path d="M50 178 Q38 170 44 156" stroke="${rim}" stroke-width="13" stroke-linecap="round" fill="none"/><path d="M50 178 Q38 170 44 156" stroke="${color}" stroke-width="10" stroke-linecap="round" fill="none"/>`;
  g += `<path d="M150 178 Q162 170 156 156" stroke="${rim}" stroke-width="13" stroke-linecap="round" fill="none"/><path d="M150 178 Q162 170 156 156" stroke="${color}" stroke-width="10" stroke-linecap="round" fill="none"/>`;
  if (has('tuft')) g += `<path d="M100 68 Q94 52 104 44 Q100 54 108 58 Q104 62 104 68Z" fill="#3A2A2E"/>`;
  // eyes
  const ey = 122, gap = 19;
  for (const s of [-1, 1]) {
    const x = 100 + s * gap;
    if (mood === 'happy') g += `<path d="M${x - 7} ${ey + 2} Q${x} ${ey - 7} ${x + 7} ${ey + 2}" stroke="${INK}" stroke-width="3.6" fill="none" stroke-linecap="round"/>`;
    else if (mood === 'sleepy') g += `<path d="M${x - 7} ${ey} Q${x} ${ey + 5} ${x + 7} ${ey}" stroke="${INK}" stroke-width="3.6" fill="none" stroke-linecap="round"/>`;
    else if (mood === 'focus') g += `<ellipse cx="${x}" cy="${ey + 1}" rx="6.4" ry="4.6" fill="${INK}"/><path d="M${x - 9} ${ey - 9} L${x + 8} ${ey - 9 + s * -2}" stroke="${INK}" stroke-width="3" stroke-linecap="round" transform="scale(1 1)"/>`;
    else g += `<circle cx="${x}" cy="${ey}" r="6.6" fill="${INK}"/><circle cx="${x - 2.2}" cy="${ey - 2.4}" r="2.2" fill="#fff"/>`;
    if (has('lashes') && mood !== 'happy') g += `<path d="M${x + s * 5} ${ey - 5} l${s * 4} -4 M${x + s * 7} ${ey - 2} l${s * 5} -2" stroke="${INK}" stroke-width="2.2" stroke-linecap="round"/>`;
  }
  g += `<ellipse cx="${100 - gap - 12}" cy="${ey + 13}" rx="8" ry="4.8" fill="#FF8E8E" opacity=".45"/><ellipse cx="${100 + gap + 12}" cy="${ey + 13}" rx="8" ry="4.8" fill="#FF8E8E" opacity=".45"/>`;
  if (has('glasses')) g += `<g fill="none" stroke="${INK}" stroke-width="2.6"><circle cx="${100 - gap}" cy="${ey}" r="11"/><circle cx="${100 + gap}" cy="${ey}" r="11"/><path d="M${100 - gap + 11} ${ey} Q100 ${ey - 4} ${100 + gap - 11} ${ey}"/></g>`;
  if (has('beard')) g += `<path d="M62 128 Q62 172 100 174 Q138 172 138 128 Q130 146 114 144 Q100 149 86 144 Q70 146 62 128Z" fill="#4A3328"/><path d="M90 146 Q100 151 110 146" stroke="#3A2620" stroke-width="2" fill="none" opacity=".6"/>`;
  // mouth
  g += {
    normal: `<path d="M93 136 Q100 143 107 136" stroke="${INK}" stroke-width="3.2" fill="none" stroke-linecap="round"/>`,
    focus: `<path d="M95 138 L105 138" stroke="${INK}" stroke-width="3.2" stroke-linecap="round"/>`,
    happy: `<path d="M90 134 Q100 134 110 134 Q108 146 100 146 Q92 146 90 134Z" fill="${INK}"/><path d="M94 142 Q100 139 106 142 Q100 146 94 142Z" fill="#FF8E8E"/>`,
    sleepy: `<ellipse cx="100" cy="139" rx="3.6" ry="4.4" fill="${INK}"/>`,
  }[mood];
  if (has('moustache')) g += `<path d="M100 134 Q92 128 84 131 Q80 133 82 137 Q90 134 100 137 Q110 134 118 137 Q120 133 116 131 Q108 128 100 134Z" fill="#3A2A2E"/>`;
  if (has('bow')) g += `<g transform="translate(132 78) rotate(18)"><path d="M0 0 L-16 -10 L-16 10Z M0 0 L16 -10 L16 10Z" fill="#F0607A"/><circle r="5" fill="#D94A64"/></g>`;
  if (has('stern')) g += `<path d="M72 108 L92 112 M128 108 L108 112" stroke="${INK}" stroke-width="4" stroke-linecap="round"/>`;
  g += over;
  if (phones) g += `<path d="M42 118 Q42 62 100 62 Q158 62 158 118" stroke="#3A3550" stroke-width="7" fill="none" stroke-linecap="round"/>
    <rect x="34" y="104" width="16" height="32" rx="7.5" fill="#3A3550"/><rect x="150" y="104" width="16" height="32" rx="7.5" fill="#3A3550"/>
    <rect x="37" y="110" width="6" height="20" rx="3" fill="#F14922"/><rect x="157" y="110" width="6" height="20" rx="3" fill="#F14922"/>`;
  const A = {
    beanie: `<path d="M56 92 C56 44 144 44 144 92Z" fill="#D9654B"/><rect x="52" y="82" width="96" height="16" rx="8" fill="#B84E38"/><circle cx="100" cy="48" r="10" fill="#F3E6D3"/>`,
    cap: `<path d="M70 80 v14 Q100 104 130 94 v-14" fill="#2A2D3E"/><path d="M46 78 L100 58 L154 78 L100 98Z" fill="#23263A"/><path d="M100 78 L140 86 L140 110" stroke="#E9B949" stroke-width="3" fill="none"/><circle cx="140" cy="112" r="4.6" fill="#E9B949"/>`,
    scarf: `<path d="M50 160 Q100 184 150 160 L152 176 Q100 200 48 176Z" fill="#C94B4B"/><path d="M118 180 L124 200 L136 200 L130 176Z" fill="#B23F3F"/>`,
  };
  if (acc && A[acc]) g += A[acc];
  if (mood === 'sleepy') g += `<text x="150" y="70" font-family="X" font-weight="1000" font-size="20" fill="#7C83B5">z</text>`;
  return g;
}
function mixC(a, b, t) {
  const p = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16));
  const x = p(a), y = p(b);
  return '#' + x.map((v, i) => Math.round(v + (y[i] - v) * t).toString(16).padStart(2, '0')).join('');
}
function mochiSvg(opts) { return `<svg viewBox="0 0 200 200" xmlns="http://www.w3.org/2000/svg">${mochi(opts)}</svg>`; }
