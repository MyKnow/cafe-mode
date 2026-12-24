// 칠판 낙서: 분필로 삐뚤빼뚤 그린 선
(function () {
  'use strict';

  const { TAU, both } = Brush, { BOTTOM } = Face;
  const WHITE = '#f4f1e8', PINK = '#ffb3c1', YELLOW = '#ffe28a', BLUE = '#a8d8ff', GREEN = '#b7e4a0', ORANGE = '#ffb56b';

  // 자리마다 늘 같은 만큼 흔들려서, 다시 그려도 떨리지 않는다.
  function shake(i, salt) {
    const v = Math.sin(i * 127.1 + salt * 311.7) * 43758.5453;
    return v - Math.floor(v) - 0.5;
  }

  // 두 번 겹쳐 그은 선. curved면 점 사이를 둥글게 잇는다.
  function sketch(g, points, color = WHITE, { closed = false, curved = false, width = 0.06 } = {}) {
    const middle = (a, b) => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2];
    for (const [pass, alpha] of [[1, 0.95], [2, 0.4]]) {
      const p = points.map(([x, y], i) => [x + shake(i, pass + x) * 0.06, y + shake(i, pass + 9 + y) * 0.06]);
      if (closed) p.push(p[0]);
      let steps = p;
      if (curved) {
        if (closed) p.push(p[1]);
        const last = p.length - 2;
        steps = [closed ? middle(p[0], p[1]) : p[0]];
        for (let i = 1; i <= last; i++) steps.push([...p[i], ...(i === last && !closed ? p[i + 1] : middle(p[i], p[i + 1]))]);
      }
      g.globalAlpha = alpha;
      Brush.line(g, color, width, ...steps);
    }
    g.globalAlpha = 1;
  }
  const LOOP = { closed: true, curved: true };

  // 타원 위의 점 n개. from과 to를 주면 그 사이만 돈다.
  const round = (x, y, rx, ry, n = 12, from = 0, to = TAU) => Array.from({ length: n }, (_, i) => {
    const a = from + ((to - from) * i) / (to - from === TAU ? n : n - 1);
    return [x + Math.cos(a) * rx, y + Math.sin(a) * ry];
  });
  const make = (title, back, more) => ({
    title, back, flat: true, gap: 0.42, travel: [0.24, 0.16], size: 1.1,
    ink: WHITE, blush: PINK, glint: null, tongue: null, tall: 0.13, thin: 0.1, pen: 0.85, ...more,
  });

  Face.family('chalk', '칠판 낙서', '#1f2f29', {
    sun: make('해', (g) => {
      sketch(g, round(0, -0.25, 0.98, 0.98), YELLOW, LOOP);
      for (const [x, y] of round(0, 0, 1, 1, 11)) sketch(g, [[x * 1.2, -0.25 + y * 1.2], [x * 1.52, -0.25 + y * 1.52]], YELLOW);
    }, { eyes: -0.36 }),
    cloud: make('비구름', (g) => {
      sketch(g, [[-1.5, 0.3], [-1.7, -0.3], [-1.15, -0.66], [-0.75, -1.25], [0.1, -1.4], [0.7, -0.95], [1.35, -0.8], [1.72, -0.1], [1.4, 0.36], [0.4, 0.42], [-0.6, 0.42]], WHITE, LOOP);
      for (const [x, y] of [[-1, 0.68], [-0.3, 0.84], [0.4, 0.68], [1.05, 0.84]]) sketch(g, [[x, y], [x - 0.09, y + 0.26]], BLUE);
    }, { eyes: -0.48 }),
    house: make('집', (g) => {
      sketch(g, [[-1.05, -0.4], [-1.05, BOTTOM], [1.05, BOTTOM], [1.05, -0.4]]);
      sketch(g, [[-1.4, -0.36], [0, -1.6], [1.4, -0.36]], PINK, { closed: true });
      sketch(g, [[0.66, -1.04], [0.66, -1.62], [0.98, -1.62], [0.98, -0.76]]);
      sketch(g, [[0.82, -1.76], [0.98, -1.9], [0.8, -2]], WHITE, { curved: true });
    }, { eyes: 0.14 }),
    tree: make('나무', (g) => {
      sketch(g, [[-0.85, 0.3], [-1.35, 0], [-1.3, -0.6], [-0.9, -0.95], [-0.55, -1.5], [0.2, -1.62], [0.75, -1.2], [1.2, -0.8], [1.34, -0.1], [0.9, 0.32], [0, 0.4]], GREEN, LOOP);
      both((side) => sketch(g, [[side * 0.24, 0.42], [side * 0.3, BOTTOM]]));
      sketch(g, [[-0.9, BOTTOM], [0.9, BOTTOM]]);
    }, { eyes: -0.62 }),
    flower: make('꽃', (g) => {
      const petals = Array.from({ length: 32 }, (_, i) => {
        const a = (i / 32) * TAU, r = i % 4 < 2 ? 1.36 : 0.92;
        return [Math.cos(a) * r, -0.6 + Math.sin(a) * r];
      });
      sketch(g, petals, PINK, LOOP);
      sketch(g, round(0, -0.6, 0.74, 0.74), YELLOW, LOOP);
      sketch(g, [[0, 0.52], [0.05, 0.8], [0, BOTTOM]], GREEN, { curved: true });
      sketch(g, [[0.02, 0.98], [0.3, 0.66], [0.6, 0.72], [0.36, 0.94]], GREEN, LOOP);
    }, { eyes: -0.68, size: 0.92, gap: 0.32, travel: [0.18, 0.12], blush: null }),
    snowman: make('눈사람', (g) => {
      sketch(g, round(0, -0.5, 0.88, 0.8), WHITE, LOOP);
      sketch(g, round(0, 0.72, 1.12, 0.9, 12, -0.76, Math.PI + 0.76).map(([x, y]) => [x, Math.min(y, BOTTOM)]), WHITE, { curved: true });
      sketch(g, [[-0.86, -1.18], [0.86, -1.18]], PINK);
      sketch(g, [[-0.5, -1.2], [-0.46, -1.78], [0.46, -1.78], [0.5, -1.2]], PINK);
      both((side) => sketch(g, [[side * 1.02, 0.5], [side * 1.62, 0.1], [side * 1.74, 0.22]]));
      for (const y of [0.62, 0.88]) sketch(g, round(0, y, 0.05, 0.05, 6), WHITE, LOOP);
    }, {
      eyes: -0.62, gap: 0.34, travel: [0.2, 0.13], mouthAt: 0.36, blush: null,
      nose(g) { sketch(g, [[0, -0.1], [0.3, -0.02], [0, 0.04]], ORANGE, { closed: true, width: 0.05 }); },
    }),
    pencil: make('연필', (g) => {
      sketch(g, [[-0.72, -1.2], [-0.72, 0.45], [0, BOTTOM + 0.02], [0.72, 0.45], [0.72, -1.2]], YELLOW);
      sketch(g, [[-0.72, 0.45], [-0.3, 0.58], [0, 0.45], [0.3, 0.58], [0.72, 0.45]], YELLOW);
      sketch(g, [[-0.72, -1.2], [-0.72, -1.72], [0.72, -1.72], [0.72, -1.2]], PINK, { closed: true });
      sketch(g, [[-0.2, 0.92], [0.2, 0.92]]);
    }, { eyes: -0.5, gap: 0.32, travel: [0.13, 0.2], blush: null }),
    mushroom: make('버섯', (g) => {
      sketch(g, [[-1.5, 0], [-1.4, -0.9], [-0.7, -1.6], [0, -1.72], [0.7, -1.6], [1.4, -0.9], [1.5, 0], [0.7, 0.06], [-0.7, 0.06]], PINK, LOOP);
      for (const [x, y, r] of [[-0.75, -0.75, 0.2], [0.1, -1.15, 0.24], [0.85, -0.62, 0.18]]) sketch(g, round(x, y, r, r, 8), WHITE, LOOP);
      sketch(g, [[-0.76, 0.06], [-0.84, 0.6], [-0.8, BOTTOM], [0, BOTTOM + 0.02], [0.8, BOTTOM], [0.84, 0.6], [0.76, 0.06]], WHITE, { curved: true });
    }, { eyes: 0.44, gap: 0.36, travel: [0.18, 0.1], blush: null }),
    rocket: make('로켓', (g) => {
      sketch(g, [[0, -1.95], [0.72, -1.1], [0.8, 0], [0.62, 0.62], [-0.62, 0.62], [-0.8, 0], [-0.72, -1.1]], WHITE, LOOP);
      both((side) => sketch(g, [[side * 0.74, 0], [side * 1.24, 0.5], [side * 1.16, 0.86], [side * 0.6, 0.52]], BLUE));
      sketch(g, [[-0.34, 0.66], [-0.3, 0.98], [-0.12, 0.82], [0, 1.18], [0.14, 0.82], [0.3, 0.98], [0.34, 0.66]], ORANGE);
    }, { eyes: -0.5, gap: 0.34, travel: [0.15, 0.16], blush: null }),
    potato: make('감자', (g) => {
      sketch(g, [[-0.5, -1.3], [0.4, -1.38], [1.02, -0.85], [1.16, 0], [0.8, 0.62], [0, 0.78], [-0.85, 0.66], [-1.2, 0], [-1.06, -0.8]], WHITE, LOOP);
      // 졸라맨 팔다리
      both((side) => {
        sketch(g, [[side * 1.14, -0.02], [side * 1.44, 0.2], [side * 1.6, -0.04]], WHITE, { curved: true });
        sketch(g, [[side * 0.32, 0.76], [side * 0.34, BOTTOM], [side * 0.52, BOTTOM]]);
      });
      sketch(g, [[-0.1, -1.38], [-0.2, -1.62]]);
      sketch(g, [[0.04, -1.38], [0.1, -1.68]]);
    }, { eyes: -0.4 }),
  });
})();
