// 기계 친구들: 화면이나 창에 얼굴이 켜진 물건들
(function () {
  'use strict';

  const { both, rect, spot, box, line, ring, dome, tilted } = Brush;
  const DARK = '#17202b';

  // body: 몸의 네모, view: 얼굴이 켜지는 화면의 네모, led: 얼굴이 켜진 색
  // dark: 화면의 바탕색, deco: 몸과 화면 위에 더 그리는 것
  const make = (title, color, shade, body, view, led, more) => ({
    title, color, shade, ink: led, glow: led, dark: DARK,
    body: (g) => rect(g, ...body),
    view: (g) => rect(g, ...view),
    skin(g) {
      box(g, this.dark, ...view);
      this.deco?.(g);
    },
    flat: true, eyes: view[1] + view[3] * 0.42, gap: Math.min(0.46, view[2] * 0.22), size: Math.min(1, view[3] * 0.72),
    travel: [view[2] * 0.13, view[3] * 0.12], blush: null, tongue: null, glint: null, tall: 0.2, thin: 0.13, ...more,
  });

  Face.family('gadget', '기계 친구들', '#14161c', {
    tv: make('텔레비전', '#e8734a', '#c95732', [-1.55, -1, 3.1, 1.94, 0.3], [-1.3, -0.77, 1.98, 1.48, 0.28], '#fff3cf', {
      eyes: -0.18, gap: 0.42, aside: -0.31,
      back(g) {
        line(g, '#b9c0c8', 0.07, [-0.7, -1.75], [0, -1], [0.75, -1.85]);
        spot(g, '#e8edf2', -0.7, -1.75, 0.1);
        spot(g, '#e8edf2', 0.75, -1.85, 0.1);
        both((side) => line(g, '#7d3a20', 0.15, [side * 0.874, 0.85], [side * 0.95, 1.08]));
      },
      deco(g) {
        for (const y of [-0.5, -0.05]) spot(g, '#ffe2c4', 1.12, y, 0.17);
        for (const y of [0.28, 0.42, 0.56]) line(g, '#a8452a', 0.05, [0.95, y], [1.3, y]);
      },
    }),
    computer: make('옛날 컴퓨터', '#ece3d0', '#d2c5a9', [-1.2, -1.6, 2.4, 2.45, 0.2], [-0.95, -1.35, 1.9, 1.36, 0.16], '#8dffb0', {
      back(g) { box(g, this.shade, -1, 0.8, 2, 0.31, 0.1); },
      deco(g) {
        line(g, '#8f8369', 0.06, [0.2, 0.42], [0.9, 0.42]);
        spot(g, '#6fce7b', -0.82, 0.42, 0.06);
      },
    }),
    game: make('게임기', '#b9c3d6', '#96a2b9', [-1.05, -1.75, 2.1, 2.86, 0.24], [-0.82, -1.52, 1.64, 1.24, 0.12], '#243018', {
      dark: '#a9c26a', glow: null,
      deco(g) {
        box(g, '#39404f', -0.78, 0.2, 0.62, 0.2, 0.05);
        box(g, '#39404f', -0.57, -0.01, 0.2, 0.62, 0.05);
        spot(g, '#d84f74', 0.36, 0.4, 0.17);
        spot(g, '#d84f74', 0.74, 0.18, 0.17);
        for (const x of [-0.2, 0.12]) line(g, '#6d778c', 0.07, [x, 0.84], [x + 0.18, 0.8]);
      },
    }),
    phone: make('스마트폰', '#4c5566', '#363d4b', [-0.92, -1.85, 1.84, 2.96, 0.32], [-0.78, -1.7, 1.56, 2.66, 0.2], '#fff', {
      dark: '#3a62d8', glow: null, size: 0.95, eyes: -0.55, gap: 0.36,
      deco(g) {
        box(g, DARK, -0.24, -1.62, 0.48, 0.14, 0.07);
        line(g, 'rgba(255,255,255,.7)', 0.05, [-0.3, 0.82], [0.3, 0.82]);
      },
    }),
    camera: make('카메라', '#f3efe8', '#d6cfc2', [-1.55, -0.95, 3.1, 2.06, 0.26], [-0.86, -0.78, 1.72, 1.72, 0.86], '#bfe9ff', {
      eyes: -0.06, gap: 0.34, size: 0.95,
      back(g) {
        box(g, '#c9c1b2', -0.55, -1.3, 1.1, 0.5, 0.12);
        box(g, '#e2574c', -1.3, -1.12, 0.42, 0.3, 0.08);
      },
      deco(g) {
        box(g, '#c45a4d', -1.7, -0.95, 3.4, 0.24);
        ring(g, '#8c8577', 0.1, 0, 0.08, 0.92);
        spot(g, DARK, 0, 0.08, 0.86);
        spot(g, '#ffe9a8', 1.24, -0.42, 0.13);
      },
    }),
    robot: make('로봇', '#9fd0d8', '#79b0ba', [-1.35, -1.12, 2.7, 2.1, 0.4], [-1.06, -0.84, 2.12, 1.48, 0.34], '#7df6ff', {
      back(g) {
        line(g, this.shade, 0.1, [0, -1.1], [0, -1.6]);
        spot(g, '#ff7a6b', 0, -1.7, 0.16);
        for (const x of [-1.6, 1.3]) box(g, this.shade, x, -0.45, 0.3, 0.7, 0.1);
        box(g, this.shade, -0.4, 0.9, 0.8, 0.22, 0.05);
      },
    }),
    toaster: make('토스터', '#f2b8b5', '#db9692', [-1.45, -0.7, 2.9, 1.7, 0.42], [-1, -0.42, 2, 1.12, 0.3], '#ffe3a8', {
      size: 0.86,
      back(g) {
        for (const x of [-0.98, 0.1]) {
          box(g, '#c98745', x, -1.35, 0.88, 0.9, 0.2);
          box(g, '#ffe0ae', x + 0.09, -1.26, 0.7, 0.8, 0.14);
        }
        for (const x of [-1, 0.7]) box(g, '#5a4744', x, 0.9, 0.3, 0.21, 0.06);
        box(g, '#5a4744', 1.4, -0.3, 0.26, 0.2, 0.06);
      },
    }),
    radio: make('라디오', '#5fa58d', '#458672', [-1.65, -0.86, 3.3, 1.9, 0.3], [-0.72, -0.62, 1.44, 1.16, 0.2], '#ffd98a', {
      size: 0.84, gap: 0.33,
      back(g) {
        Brush.stroke(g, '#d9cfb6', 0.13, () => rect(g, -0.95, -1.4, 1.9, 0.8, 0.24));
        line(g, '#d0d5da', 0.06, [1.3, -0.86], [1.72, -1.8]);
      },
      deco(g) {
        both((side) => {
          spot(g, '#2f5d50', side * 1.2, 0, 0.36);
          spot(g, '#8fcab6', side * 1.2, 0, 0.13);
        });
        line(g, '#d9cfb6', 0.05, [-0.7, 0.8], [0.7, 0.8]);
        spot(g, '#ff7a6b', 0.25, 0.8, 0.08);
      },
    }),
    washer: make('세탁기', '#f4f7fb', '#d3dce8', [-1.28, -1.55, 2.56, 2.66, 0.22], [-0.9, -0.88, 1.8, 1.8, 0.9], '#fff', {
      dark: '#4d9fd6', glow: null, gap: 0.38, eyes: -0.1, blush: '#ff9fb0',
      deco(g) {
        line(g, this.shade, 0.05, [-1.4, -1.06], [1.4, -1.06]);
        spot(g, '#7fb2dc', 0.98, -1.3, 0.12);
        box(g, '#aebccd', -1.06, -1.4, 0.7, 0.2, 0.05);
        ring(g, '#b7c5d6', 0.12, 0, 0.02, 0.96);
        for (const [x, y, r] of [[-0.5, 0.55, 0.12], [-0.2, 0.7, 0.08], [0.45, 0.62, 0.1]]) spot(g, 'rgba(255,255,255,.55)', x, y, r);
      },
    }),
    clock: make('알람 시계', '#ff7d6e', '#de5b4d', [-1.2, -1.24, 2.4, 2.24, 1.1], [-0.96, -1.06, 1.92, 1.86, 0.93], Face.INK, {
      dark: '#fff8ea', glow: null, blush: '#ffab94', tongue: '#f2836f', glint: '#fff', gap: 0.4, eyes: -0.2,
      back(g) {
        both((side) => {
          tilted(g, side * 0.85, -1.22, side * 0.6, () => dome(g, '#ffd05c', 0, 0, 0.46, 0.4));
          line(g, '#a83f34', 0.16, [side * 0.62, 0.75], [side * 0.86, 1.05]);
        });
        line(g, '#a83f34', 0.1, [0, -1.2], [0, -1.55]);
      },
      deco(g) { for (const [x, y] of [[0, -0.94], [0.82, -0.13], [0, 0.68], [-0.82, -0.13]]) spot(g, '#d9b98f', x, y, 0.05); },
    }),
  });
})();
