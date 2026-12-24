// 동물 얼굴
(function () {
  'use strict';

  const { INK } = Face;
  const { TAU, both, path, oval, blobs, shape, spot, line, soft } = Brush;

  // 귀 끝이 (x, y)인 세모 귀. 안쪽에 작은 세모를 한 번 더 그린다.
  const pointy = (color, inner, x, y) => (g) => both((side) => {
    for (const [c, size] of [[color, 1], [inner, 0.6]]) {
      const corner = (px, py) => [side * (x * 0.72 + (px - x * 0.72) * size), -0.62 + (py + 0.62) * size];
      soft(g, c, 0.12 * size, corner(x * 1.06, -0.25), corner(x, y), corner(x * 0.2, -0.98));
    }
  });
  const round = (color, inner) => (g) => both((side) => {
    spot(g, color, side * 1.05, -0.86, 0.42);
    if (inner) spot(g, inner, side * 1.05, -0.86, 0.23);
  });
  const snout = (color) => (g) => spot(g, color, 0, 0, 0.1, 0.07);
  const beak = (color) => (g) => shape(g, color, [-0.17, -0.06], [0, -0.14, 0.17, -0.06], [0.08, 0.14, 0, 0.17], [-0.08, 0.14, -0.17, -0.06]);
  const make = (title, color, shade, more) => ({
    title, color, shade, wide: 1.3, mouthAt: 0.34, body: (g) => oval(g, 0, 0.04, 1.42, 1.08), nose: snout(INK), lips: 'cat', ...more,
  });

  Face.family('animal', '동물', '#1a1a1f', {
    cat: make('검은 고양이', '#4a4857', '#383644', {
      ink: '#f3eefc', eyeInk: '#ffe27a', glint: null, blush: '#d9788a',
      back: pointy('#4a4857', '#d9909c', 1.2, -1.66), nose: snout('#ff9fae'),
      cheek(g, side) {
        for (const y of [-0.07, 0.07]) line(g, '#b9b4c9', 0.03, [side * 0.16, y * 0.6], [side * 0.5, y * 1.8]);
      },
    }),
    dog: make('강아지', '#fbe3bf', '#eccb9b', {
      under(g, side) { if (side > 0) spot(g, '#d9a066', 0, -0.03, 0.34, 0.42); },
      front(g) { both((side) => spot(g, '#a8683c', side * 1.32, -0.32, 0.34, 0.78, side * -0.24)); },
    }),
    bear: make('곰', '#b98052', '#9f683d', {
      back: round('#b98052', '#e5b58a'),
      nose(g) {
        spot(g, '#ecc9a2', 0, 0.12, 0.4, 0.29);
        snout(INK)(g);
      },
    }),
    rabbit: make('토끼', '#fff7f3', '#ecd9d3', {
      eyes: 0.16, body: (g) => oval(g, 0, 0.18, 1.3, 0.94), nose: snout('#ff8fa0'),
      back(g) {
        both((side) => {
          spot(g, '#fff7f3', side * 0.55, -1.2, 0.27, 0.82, side * 0.13);
          spot(g, '#ffbcc6', side * 0.55, -1.16, 0.13, 0.6, side * 0.13);
        });
      },
    }),
    panda: make('판다', '#ffffff', '#dfe3ea', {
      eyeInk: '#fff', glint: null, tall: 0.14, thin: 0.11, back: round('#2b2a33'),
      under(g, side) { spot(g, '#2b2a33', 0, 0.03, 0.31, 0.4, side * 0.4); },
    }),
    fox: make('여우', '#f58d42', '#dc7228', {
      back: pointy('#f58d42', '#4a2a1c', 1.24, -1.78),
      body(g) {
        path(g, [-1.45, -0.3], [-1.3, -1.3, 1.3, -1.3, 1.45, -0.3], [1.5, 0.5, 0.6, 1.12, 0, 1.12], [-0.6, 1.12, -1.5, 0.5, -1.45, -0.3]);
      },
      skin(g) { both((side) => spot(g, '#fff4e6', side * 0.9, 0.75, 0.85, 0.62, side * -0.35)); },
    }),
    frog: make('개구리', '#8ed065', '#6fb347', {
      flat: true, gap: 0.78, eyes: -0.82, travel: [0.14, 0.12], mouthAt: 0.98, lips: 'smile', grin: 2.6, nose: null, blush: null,
      body(g) {
        blobs(g, [[-0.78, -0.82, 0.54], [0.78, -0.82, 0.54]]);
        g.moveTo(1.5, 0.2);
        g.ellipse(0, 0.2, 1.5, 0.92, 0, 0, TAU);
      },
      skin(g) { both((side) => spot(g, '#ffb09a', side * 1.02, 0.3, 0.2, 0.12)); },
    }),
    pig: make('돼지', '#ffb9c6', '#f39aac', {
      back: pointy('#f39aac', '#e57f95', 1.08, -1.36), blush: '#ff8fa3', lips: 'smile', mouthAt: 0.52,
      nose(g) {
        spot(g, '#f58ca2', 0, -0.15, 0.32, 0.23);
        both((side) => spot(g, '#b8506a', side * 0.11, -0.15, 0.05, 0.08));
      },
    }),
    penguin: make('펭귄', '#3f5270', '#2e3e58', {
      lips: 'none', nose: beak('#ffab3d'), body: (g) => oval(g, 0, -0.06, 1.34, 1.18),
      skin(g) {
        both((side) => spot(g, '#fff', side * 0.44, 0.02, 0.66, 0.72, side * -0.2));
        spot(g, '#fff', 0, 0.6, 1, 0.62);
      },
    }),
    chick: make('병아리', '#ffe06a', '#f4c63f', {
      lips: 'none', nose: beak('#ff9234'), body: (g) => oval(g, 0, -0.02, 1.28, 1.14),
      back(g) {
        for (const [x, turn] of [[-0.16, -0.5], [0.02, 0], [0.2, 0.5]]) spot(g, this.color, x, -1.24, 0.1, 0.26, turn);
        both((side) => spot(g, this.shade, side * 1.28, 0.32, 0.22, 0.4, side * -0.5));
      },
    }),
  });
})();
