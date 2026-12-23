// QR 코드 생성기. 바이트 모드, 오류 복구 수준 M, 버전 1~6(최대 106바이트)만 다룬다.
// 외부 라이브러리 없이 맥과 윈도우에서 같이 쓰려고 직접 만들었다.
(function (global) {
  'use strict';

  const SPEC = {
    1: { ec: 10, blocks: [16], align: [] },
    2: { ec: 16, blocks: [28], align: [6, 18] },
    3: { ec: 26, blocks: [44], align: [6, 22] },
    4: { ec: 18, blocks: [32, 32], align: [6, 26] },
    5: { ec: 24, blocks: [43, 43], align: [6, 30] },
    6: { ec: 16, blocks: [27, 27, 27, 27], align: [6, 34] },
  };

  // 리드-솔로몬 오류 정정에 쓰는 GF(256) 표
  const EXP = new Uint8Array(512);
  const LOG = new Uint8Array(256);
  for (let i = 0, x = 1; i < 255; i++) {
    EXP[i] = x;
    LOG[x] = i;
    x <<= 1;
    if (x & 256) x ^= 0x11d;
  }
  for (let i = 255; i < 512; i++) EXP[i] = EXP[i - 255];
  const mul = (a, b) => (a && b ? EXP[LOG[a] + LOG[b]] : 0);

  function generator(n) {
    let g = [1];
    for (let i = 0; i < n; i++) {
      const next = new Array(g.length + 1).fill(0);
      g.forEach((c, j) => {
        next[j] ^= c;
        next[j + 1] ^= mul(c, EXP[i]);
      });
      g = next;
    }
    return g;
  }

  function errorWords(data, n) {
    const g = generator(n);
    const r = data.concat(new Array(n).fill(0));
    for (let i = 0; i < data.length; i++) {
      const f = r[i];
      if (f) g.forEach((c, j) => { r[i + j] ^= mul(c, f); });
    }
    return r.slice(data.length);
  }

  function codewords(bytes, spec) {
    const capacity = spec.blocks.reduce((a, b) => a + b, 0);
    const bits = [];
    const put = (v, n) => { for (let i = n - 1; i >= 0; i--) bits.push((v >> i) & 1); };
    put(4, 4);
    put(bytes.length, 8);
    bytes.forEach((b) => put(b, 8));
    put(0, Math.min(4, capacity * 8 - bits.length));
    while (bits.length % 8) bits.push(0);

    const data = [];
    for (let i = 0; i < bits.length; i += 8) data.push(parseInt(bits.slice(i, i + 8).join(''), 2));
    for (let pad = 0xec; data.length < capacity; pad ^= 0xec ^ 0x11) data.push(pad);

    let at = 0;
    const blocks = spec.blocks.map((n) => {
      const d = data.slice(at, at + n);
      at += n;
      return { d, e: errorWords(d, spec.ec) };
    });
    const out = [];
    for (let i = 0; i < Math.max(...spec.blocks); i++) blocks.forEach((b) => { if (i < b.d.length) out.push(b.d[i]); });
    for (let i = 0; i < spec.ec; i++) blocks.forEach((b) => out.push(b.e[i]));
    return out;
  }

  const MASKS = [
    (x, y) => (x + y) % 2 === 0,
    (x, y) => y % 2 === 0,
    (x) => x % 3 === 0,
    (x, y) => (x + y) % 3 === 0,
    (x, y) => (Math.floor(x / 3) + Math.floor(y / 2)) % 2 === 0,
    (x, y) => ((x * y) % 2) + ((x * y) % 3) === 0,
    (x, y) => (((x * y) % 2) + ((x * y) % 3)) % 2 === 0,
    (x, y) => (((x + y) % 2) + ((x * y) % 3)) % 2 === 0,
  ];

  function build(version, words, mask) {
    const n = 17 + 4 * version;
    const dark = Array.from({ length: n }, () => new Array(n).fill(false));
    const fixed = Array.from({ length: n }, () => new Array(n).fill(false));
    const set = (x, y, v) => { dark[y][x] = !!v; fixed[y][x] = true; };

    for (let i = 0; i < n; i++) { set(6, i, i % 2 === 0); set(i, 6, i % 2 === 0); }
    for (const [cx, cy] of [[3, 3], [n - 4, 3], [3, n - 4]]) {
      for (let dy = -4; dy <= 4; dy++) for (let dx = -4; dx <= 4; dx++) {
        const x = cx + dx, y = cy + dy, d = Math.max(Math.abs(dx), Math.abs(dy));
        if (x >= 0 && x < n && y >= 0 && y < n) set(x, y, d !== 2 && d !== 4);
      }
    }
    const last = SPEC[version].align.length - 1;
    SPEC[version].align.forEach((cx, i) => SPEC[version].align.forEach((cy, j) => {
      if ((i === 0 && j === 0) || (i === 0 && j === last) || (i === last && j === 0)) return;
      for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) {
        set(cx + dx, cy + dy, Math.max(Math.abs(dx), Math.abs(dy)) !== 1);
      }
    }));

    // 형식 정보: 수준 M은 00이라서 마스크 번호만 들어간다.
    let rem = mask;
    for (let i = 0; i < 10; i++) rem = (rem << 1) ^ ((rem >> 9) * 0x537);
    const format = ((mask << 10) | rem) ^ 0x5412;
    const bit = (i) => (format >> i) & 1;
    for (let i = 0; i <= 5; i++) set(8, i, bit(i));
    set(8, 7, bit(6)); set(8, 8, bit(7)); set(7, 8, bit(8));
    for (let i = 9; i < 15; i++) set(14 - i, 8, bit(i));
    for (let i = 0; i < 8; i++) set(n - 1 - i, 8, bit(i));
    for (let i = 8; i < 15; i++) set(8, n - 15 + i, bit(i));
    set(8, n - 8, true);

    let i = 0;
    for (let right = n - 1; right >= 1; right -= 2) {
      if (right === 6) right = 5;
      for (let v = 0; v < n; v++) for (let j = 0; j < 2; j++) {
        const x = right - j;
        const y = ((right + 1) & 2) === 0 ? n - 1 - v : v;
        if (fixed[y][x]) continue;
        const on = i < words.length * 8 ? (words[i >> 3] >> (7 - (i & 7))) & 1 : 0;
        i++;
        dark[y][x] = !!on !== MASKS[mask](x, y);
      }
    }
    return dark;
  }

  // 카메라가 읽기 쉬운 무늬일수록 점수가 낮다.
  function penalty(m) {
    const n = m.length;
    let score = 0, on = 0;
    const lines = [];
    for (let i = 0; i < n; i++) { lines.push(m[i]); lines.push(m.map((row) => row[i])); }
    for (const line of lines) {
      let run = 1;
      for (let i = 1; i <= n; i++) {
        if (i < n && line[i] === line[i - 1]) { run++; continue; }
        if (run >= 5) score += run - 2;
        run = 1;
      }
      const s = line.map((d) => (d ? '1' : '0')).join('');
      for (let i = 0; i + 11 <= n; i++) {
        const part = s.slice(i, i + 11);
        if (part === '10111010000' || part === '00001011101') score += 40;
      }
    }
    for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
      if (m[y][x]) on++;
      if (x && y && m[y][x] === m[y][x - 1] && m[y][x] === m[y - 1][x] && m[y][x] === m[y - 1][x - 1]) score += 3;
    }
    return score + Math.floor(Math.abs(on / (n * n) - 0.5) * 20) * 10;
  }

  function encode(text) {
    const bytes = Array.from(new TextEncoder().encode(text));
    const version = Object.keys(SPEC).map(Number)
      .find((v) => bytes.length + 2 <= SPEC[v].blocks.reduce((a, b) => a + b, 0));
    if (!version) throw new Error('QR에 담기에는 글이 너무 깁니다.');
    const words = codewords(bytes, SPEC[version]);
    let best = null;
    for (let mask = 0; mask < 8; mask++) {
      const m = build(version, words, mask);
      const p = penalty(m);
      if (!best || p < best.p) best = { m, p };
    }
    return best.m;
  }

  // 여백 없이 꽉 찬 SVG를 돌려준다. 여백은 카드 쪽에서 준다.
  function svg(text, color) {
    const m = encode(text);
    let d = '';
    m.forEach((row, y) => {
      for (let x = 0; x < row.length; x++) {
        if (!row[x]) continue;
        let w = 1;
        while (row[x + w]) w++;
        d += `M${x} ${y}h${w}v1h-${w}z`;
        x += w;
      }
    });
    return `<svg viewBox="0 0 ${m.length} ${m.length}" shape-rendering="crispEdges" role="img" aria-label="QR 코드"><path fill="${color}" d="${d}"/></svg>`;
  }

  global.CafeQR = { encode, svg };
})(typeof window === 'undefined' ? globalThis : window);
