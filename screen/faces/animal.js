// 동물 얼굴
(function () {
  'use strict';

  const { family, fill, oval, line, blobs, INK } = CupFace.tools;

  const both = (draw) => [-1, 1].forEach(draw);
  const tilted = (g, color, x, y, rx, ry, turn) => fill(g, color, () => { g.beginPath(); g.ellipse(x, y, rx, ry, turn, 0, Math.PI * 2); });
  // 귀 끝이 (x, y)인 세모 귀
  function pointy(g, color, inner, x, y) {
    both((side) => {
      for (const [c, k] of [[color, 1], [inner, 0.6]]) {
        const cx = x * 0.72, cy = -0.62;
        const at = (px, py) => [side * (cx + (px - cx) * k), cy + (py - cy) * k];
        fill(g, c, () => { g.beginPath(); g.moveTo(...at(x * 1.06, -0.25)); g.lineTo(...at(x, y)); g.lineTo(...at(x * 0.2, -0.98)); g.closePath(); });
        g.strokeStyle = c;
        g.lineWidth = 0.12 * k;
        g.stroke();
      }
    });
  }
  const snout = (g, color, y = 0) => fill(g, color, () => oval(g, 0, y, 0.1, 0.07));
  const beak = (g, color) => fill(g, color, () => { g.beginPath(); g.moveTo(-0.17, -0.06); g.quadraticCurveTo(0, -0.14, 0.17, -0.06); g.quadraticCurveTo(0.08, 0.14, 0, 0.17); g.quadraticCurveTo(-0.08, 0.14, -0.17, -0.06); });
  const make = (title, color, shade, more) => ({ title, color, shade, wide: 1.3, eyes: 0, mouthAt: 0.34, body: (g) => oval(g, 0, 0.04, 1.42, 1.08), nose: (g) => snout(g, INK), lips: 'cat', ...more });

  family('animal', '동물', '#1a1a1f', {
    cat: make('검은 고양이', '#4a4857', '#383644', {
      ink: '#f3eefc', eyeInk: '#ffe27a', glint: null, blush: '#d9788a', back: (g) => pointy(g, '#4a4857', '#d9909c', 1.2, -1.66), nose: (g) => snout(g, '#ff9fae'),
      cheek(g, side) { for (const y of [-0.07, 0.07]) line(g, '#b9b4c9', 0.03, [side * 0.16, y * 0.6], [side * 0.5, y * 1.8]); },
    }),
    dog: make('강아지', '#fbe3bf', '#eccb9b', {
      front(g) { both((side) => tilted(g, '#a8683c', side * 1.32, -0.32, 0.34, 0.78, side * -0.24)); },
      under(g, side) { if (side > 0) fill(g, '#d9a066', () => oval(g, 0, -0.03, 0.34, 0.42)); },
    }),
    bear: make('곰', '#b98052', '#9f683d', {
      back(g) { both((side) => { fill(g, '#b98052', () => oval(g, side * 1.05, -0.86, 0.42, 0.42)); fill(g, '#e5b58a', () => oval(g, side * 1.05, -0.86, 0.23, 0.23)); }); },
      nose(g) { fill(g, '#ecc9a2', () => oval(g, 0, 0.12, 0.4, 0.29)); snout(g, INK); },
    }),
    rabbit: make('토끼', '#fff7f3', '#ecd9d3', {
      eyes: 0.16, body: (g) => oval(g, 0, 0.18, 1.3, 0.94), nose: (g) => snout(g, '#ff8fa0'),
      back(g) { both((side) => { tilted(g, '#fff7f3', side * 0.55, -1.2, 0.27, 0.82, side * 0.13); tilted(g, '#ffbcc6', side * 0.55, -1.16, 0.13, 0.6, side * 0.13); }); },
    }),
    panda: make('판다', '#ffffff', '#dfe3ea', {
      eyeInk: '#fff', glint: null, tall: 0.14, thin: 0.11,
      back(g) { both((side) => fill(g, '#2b2a33', () => oval(g, side * 1.05, -0.86, 0.42, 0.42))); },
      under(g, side) { tilted(g, '#2b2a33', 0, 0.03, 0.31, 0.4, side * 0.4); },
    }),
    fox: make('여우', '#f58d42', '#dc7228', {
      back: (g) => pointy(g, '#f58d42', '#4a2a1c', 1.24, -1.78),
      body(g) { g.beginPath(); g.moveTo(-1.45, -0.3); g.bezierCurveTo(-1.3, -1.3, 1.3, -1.3, 1.45, -0.3); g.bezierCurveTo(1.5, 0.5, 0.6, 1.12, 0, 1.12); g.bezierCurveTo(-0.6, 1.12, -1.5, 0.5, -1.45, -0.3); g.closePath(); },
      skin(g) { both((side) => tilted(g, '#fff4e6', side * 0.9, 0.75, 0.85, 0.62, side * -0.35)); },
    }),
    frog: make('개구리', '#8ed065', '#6fb347', {
      flat: true, gap: 0.78, eyes: -0.82, travel: [0.14, 0.12], mouthAt: 0.98, lips: 'smile', grin: 2.6, nose: null, blush: null,
      body(g) { blobs(g, [[-0.78, -0.82, 0.54], [0.78, -0.82, 0.54]]); g.moveTo(1.5, 0.2); g.ellipse(0, 0.2, 1.5, 0.92, 0, 0, Math.PI * 2); },
      skin(g) { both((side) => fill(g, '#ffb09a', () => oval(g, side * 1.02, 0.3, 0.2, 0.12))); },
    }),
    pig: make('돼지', '#ffb9c6', '#f39aac', {
      back: (g) => pointy(g, '#f39aac', '#e57f95', 1.08, -1.36), blush: '#ff8fa3', lips: 'smile', mouthAt: 0.52,
      nose(g) { fill(g, '#f58ca2', () => oval(g, 0, -0.15, 0.32, 0.23)); both((side) => fill(g, '#b8506a', () => oval(g, side * 0.11, -0.15, 0.05, 0.08))); },
    }),
    penguin: make('펭귄', '#3f5270', '#2e3e58', {
      lips: 'none', nose: (g) => beak(g, '#ffab3d'), body: (g) => oval(g, 0, -0.06, 1.34, 1.18),
      skin(g) { both((side) => tilted(g, '#fff', side * 0.44, 0.02, 0.66, 0.72, side * -0.2)); fill(g, '#fff', () => oval(g, 0, 0.6, 1, 0.62)); },
    }),
    chick: make('병아리', '#ffe06a', '#f4c63f', {
      lips: 'none', nose: (g) => beak(g, '#ff9234'), body: (g) => oval(g, 0, -0.02, 1.28, 1.14),
      back(g) { for (const [x, turn] of [[-0.16, -0.5], [0.02, 0], [0.2, 0.5]]) tilted(g, '#ffe06a', x, -1.24, 0.1, 0.26, turn); both((side) => tilted(g, '#f4c63f', side * 1.28, 0.32, 0.22, 0.4, side * -0.5)); },
    }),
  });
})();
