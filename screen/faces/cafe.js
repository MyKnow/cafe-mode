// 카페 친구들: 카페에서 볼 수 있는 것들
(function () {
  'use strict';

  const { INK, BOTTOM } = Face;
  const { both, path, oval, rect, blobs, fill, shape, spot, box, line, ring, soft, dome, tilted } = Brush;
  const CREAM = '#fffaf0', COFFEE = '#8a5630', BROWN = '#7d4b28';

  // 위가 top 높이에서 wide만큼, 아래가 바닥에서 narrow만큼 벌어진 그릇. round는 아래 모서리가 둥근 정도다.
  function vessel(g, top, wide, narrow, round) {
    const low = BOTTOM - round, side = narrow + (wide - narrow) * (round / (BOTTOM - top));
    path(g, [-wide, top], [-side, low],
      [-narrow, BOTTOM - round * 0.35, -narrow + round * 0.4, BOTTOM, -narrow + round, BOTTOM],
      [narrow - round, BOTTOM],
      [narrow - round * 0.4, BOTTOM, narrow, BOTTOM - round * 0.35, side, low], [wide, top]);
  }

  // 위에서 살짝 내려다본 음료 표면
  function drink(g, y, wide, rim, color) {
    spot(g, rim, 0, y, wide, wide * 0.184);
    spot(g, color, 0, y + 0.015, wide - 0.13, wide * 0.114);
  }

  // 김은 보는 쪽 반대로 살짝 눕는다.
  function steam(g, s, from) {
    for (const [at, size] of [[-0.34, 0.8], [0.06, 1], [0.46, 0.72]]) {
      const high = 0.5 * size * s.face.steam, lean = -s.x * 0.14;
      line(g, 'rgba(255,243,223,.5)', 0.1, [at, from], [at - 0.17, from - high * 0.4, at + 0.17 + lean, from - high * 0.6, at + lean, from - high]);
    }
  }

  function bread(g, inset) {
    const wide = 1.3 - inset, top = -1.2 + inset, low = BOTTOM - inset;
    path(g, [-wide + 0.2, -0.42],
      [-wide - 0.3, -0.55, -wide - 0.2, top, -wide + 0.45, top], [wide - 0.45, top],
      [wide + 0.2, top, wide + 0.3, -0.55, wide - 0.2, -0.42], [wide - 0.12, low - 0.2],
      [wide - 0.12, low, wide - 0.32, low], [-wide + 0.32, low],
      [-wide + 0.12, low, -wide + 0.12, low - 0.2]);
  }

  // 머그잔과 고양이 잔은 같은 잔이다.
  const cup = {
    wide: 1.36,
    body: (g) => vessel(g, -1.02, 1.36, 1.36, 0.8),
    front(g) { drink(g, -1.02, 1.36, this.color, COFFEE); },
  };

  Face.family('cafe', '카페 친구들', '#1a110c', {
    mug: {
      title: '머그잔', color: '#fff3df', shade: '#f0dcc0', left: 0.2, ...cup,
      back(g, s) {
        steam(g, s, -1.44);
        ring(g, this.shade, 0.25, 1.39, -0.12, 0.44, 0.47);
      },
    },
    cat: {
      title: '고양이 잔', color: '#ffc98a', shade: '#f0ac66', left: 0.12, ...cup,
      back(g, s) {
        steam(g, s, -1.44);
        both((side) => {
          soft(g, this.color, 0.1, [side * 1.36, -1], [side * 1.22, -1.74], [side * 0.5, -1]);
          soft(g, '#ff9f8c', 0.1, [side * 1.2, -1], [side * 1.12, -1.52], [side * 0.74, -1]);
        });
        // 손잡이 대신 꼬리
        line(g, this.shade, 0.24, [1.1, 0.72], [1.95, 0.8, 1.95, 0.1, 1.7, -0.08], [1.5, -0.24, 1.55, -0.5, 1.8, -0.5]);
      },
      skin(g) {
        for (const y of [0.18, 0.44]) both((side) => line(g, this.shade, 0.1, [side * 1.4, y], [side * 1.2, y + 0.02]));
      },
      cheek(g, side) {
        for (const y of [-0.07, 0.07]) line(g, INK, 0.035, [side * 0.12, y * 0.6], [side * 0.42, y * 1.6]);
      },
    },
    iced: {
      title: '아이스 라테', color: '#f6e4c9', shade: '#e6cda9', wide: 1.06, eyes: 0.22,
      body: (g) => vessel(g, -1.2, 1.2, 0.92, 0.34),
      back(g) { line(g, '#ff8f7a', 0.17, [0.3, -1.1], [0.52, -1.98]); },
      skin(g) {
        shape(g, '#b97f4e', [-1.4, -1.4], [-1.4, -0.32], [-0.7, -0.02, -0.5, -0.5, 0, -0.3], [0.5, -0.1, 0.8, -0.5, 1.4, -0.26], [1.4, -1.4]);
        for (const [x, y, turn] of [[-0.62, -0.78, 0.25], [0.02, -0.68, -0.3], [0.66, -0.8, 0.15]]) {
          tilted(g, x, y, turn, () => box(g, 'rgba(255,255,255,.55)', -0.23, -0.23, 0.46, 0.46, 0.1));
        }
      },
      front(g) { line(g, CREAM, 0.1, [-1.22, -1.2], [1.22, -1.2]); },
    },
    takeout: {
      title: '종이컵', color: CREAM, shade: '#eadfce', wide: 1.02, eyes: 0.1,
      body: (g) => vessel(g, -1.05, 1.16, 0.86, 0.2),
      back(g, s) { steam(g, s, -1.62); },
      skin(g) { box(g, '#e3b27c', -1.4, -0.5, 2.8, 1.2); },
      front(g) {
        box(g, '#7a4a2c', -1, -1.44, 2, 0.4, 0.12);
        box(g, '#93603d', -1.26, -1.2, 2.52, 0.26, 0.12);
      },
    },
    matcha: {
      title: '말차', color: '#c5dea4', shade: '#a6c67f', wide: 1.4, eyes: 0.02,
      body(g) {
        path(g, [-1.42, -0.74], [-1.42, 0.5, -0.9, 0.98, -0.5, 1], [-0.5, BOTTOM], [0.5, BOTTOM], [0.5, 1], [0.9, 0.98, 1.42, 0.5, 1.42, -0.74]);
      },
      back(g, s) { steam(g, s, -1.14); },
      front(g) { drink(g, -0.74, 1.42, '#d6eaba', '#6d9c47'); },
    },
    bean: {
      title: '원두', color: '#c08552', shade: '#a56c3d', wide: 1.24, eyes: -0.06,
      body: (g) => oval(g, 0, -0.1, 1.38, 1.14, -0.5),
      skin(g) {
        line(g, BROWN, 0.1, [0.86, -1.2], [0.42, -1.08, 0.62, -0.74, 0.2, -0.56]);
        line(g, BROWN, 0.1, [-0.86, 1], [-0.5, 0.92, -0.62, 0.7, -0.32, 0.62]);
      },
    },
    pudding: {
      title: '푸딩', color: '#ffdf8c', shade: '#f5c866', eyes: 0.24,
      body: (g) => vessel(g, -0.72, 0.98, 1.36, 0.3),
      skin(g) {
        shape(g, '#a65f2e', [-1.5, -1], [-1.5, -0.4],
          [-1, -0.2, -0.9, -0.1, -0.72, -0.16], [-0.5, -0.24, -0.4, -0.46, -0.1, -0.44],
          [0.2, -0.42, 0.3, -0.24, 0.5, -0.28], [0.8, -0.34, 0.9, -0.4, 1.5, -0.36], [1.5, -1]);
      },
      front(g) {
        spot(g, '#bb7340', 0, -0.72, 0.98, 0.18);
        spot(g, CREAM, 0, -0.84, 0.46, 0.17);
        spot(g, CREAM, 0, -0.98, 0.32, 0.17);
        line(g, BROWN, 0.05, [0, -1.3], [0.04, -1.6, 0.26, -1.68]);
        spot(g, '#ea5a5f', 0, -1.22, 0.2);
        spot(g, 'rgba(255,255,255,.75)', -0.07, -1.29, 0.045);
      },
    },
    toast: {
      title: '식빵', color: '#dd9f5c', shade: '#c98745', eyes: 0.1,
      body: (g) => bread(g, 0),
      skin(g) { fill(g, '#ffeccb', () => bread(g, 0.13)); },
      front(g) {
        tilted(g, 0.1, -1.24, -0.08, () => {
          box(g, '#f6c945', -0.36, -0.1, 0.72, 0.3, 0.09);
          box(g, '#ffe27a', -0.36, -0.16, 0.72, 0.24, 0.09);
        });
      },
    },
    macaron: {
      title: '마카롱', color: '#f7b6c8', shade: '#e994ad', wide: 1.3, eyes: 0.22,
      body: (g) => rect(g, -1.4, -0.95, 2.8, 2.07, 0.72),
      skin(g) {
        box(g, '#fff6ea', -1.5, -0.42, 3, 0.24);
        const frill = [-1.3, -1.04, -0.78, -0.52, -0.26, 0, 0.26, 0.52, 0.78, 1.04, 1.3];
        fill(g, this.shade, () => blobs(g, frill.flatMap((x) => [[x, -0.44, 0.09], [x + 0.1, -0.16, 0.09]])));
      },
    },
    teapot: {
      title: '찻주전자', color: '#a9cfe0', shade: '#86b4c9', wide: 1.15, eyes: 0.05,
      body: (g) => oval(g, 0, 0.1, 1.24, 1.02),
      back(g) {
        ring(g, this.shade, 0.22, 1.3, 0, 0.44, 0.5);
        shape(g, this.color, [-0.9, 0.55], [-1.6, 0.4, -1.72, -0.5], [-2, -0.62], [-1.42, -0.72], [-1.3, -0.2, -0.9, -0.2]);
      },
      front(g) {
        dome(g, CREAM, 0, -0.8, 0.72, 0.2);
        spot(g, CREAM, 0, -1.08, 0.14);
      },
    },
  });
})();
