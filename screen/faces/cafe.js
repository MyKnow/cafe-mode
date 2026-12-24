// 카페 친구들: 카페에서 볼 수 있는 것들
(function () {
  'use strict';

  const { family, fill, oval, line, vessel, drink, blobs, INK, TAU, BOTTOM } = CupFace.tools;

  function toast(g, inset) {
    const w = 1.3 - inset, top = -1.2 + inset, low = BOTTOM - inset;
    g.beginPath();
    g.moveTo(-w + 0.2, -0.42);
    g.bezierCurveTo(-w - 0.3, -0.55, -w - 0.2, top, -w + 0.45, top);
    g.lineTo(w - 0.45, top);
    g.bezierCurveTo(w + 0.2, top, w + 0.3, -0.55, w - 0.2, -0.42);
    g.lineTo(w - 0.12, low - 0.2);
    g.quadraticCurveTo(w - 0.12, low, w - 0.32, low);
    g.lineTo(-w + 0.32, low);
    g.quadraticCurveTo(-w + 0.12, low, -w + 0.12, low - 0.2);
    g.closePath();
  }

  family('cafe', '카페 친구들', '#1a110c', {
    mug: {
      title: '머그잔',
      color: '#fff3df', shade: '#f0dcc0', wide: 1.36, eyes: 0, from: -1.44, left: 0.2,
      body: (g) => vessel(g, -1.02, 1.36, 1.36, 0.8),
      back(g) {
        g.strokeStyle = this.shade;
        g.lineWidth = 0.25;
        oval(g, 1.39, -0.12, 0.44, 0.47);
        g.stroke();
      },
      front(g) { drink(g, -1.02, 1.36, this.color, '#8a5630'); },
    },
    cat: {
      title: '고양이 잔',
      color: '#ffc98a', shade: '#f0ac66', wide: 1.36, eyes: 0, from: -1.44, left: 0.12,
      body: (g) => vessel(g, -1.02, 1.36, 1.36, 0.8),
      back(g) {
        for (const side of [-1, 1]) {
          for (const [color, a, tip, b] of [[this.color, 1.36, [1.22, -1.74], 0.5], ['#ff9f8c', 1.2, [1.12, -1.52], 0.74]]) {
            g.strokeStyle = color;
            g.lineWidth = 0.1;
            fill(g, color, () => { g.beginPath(); g.moveTo(side * a, -1); g.lineTo(side * tip[0], tip[1]); g.lineTo(side * b, -1); g.closePath(); });
            g.stroke();
          }
        }
        // 손잡이 대신 꼬리
        g.strokeStyle = this.shade;
        g.lineWidth = 0.24;
        g.beginPath();
        g.moveTo(1.1, 0.72);
        g.bezierCurveTo(1.95, 0.8, 1.95, 0.1, 1.7, -0.08);
        g.bezierCurveTo(1.5, -0.24, 1.55, -0.5, 1.8, -0.5);
        g.stroke();
      },
      skin(g) {
        for (const y of [0.18, 0.44]) for (const side of [-1, 1]) line(g, this.shade, 0.1, [side * 1.4, y], [side * 1.2, y + 0.02]);
      },
      cheek(g, side) {
        for (const y of [-0.07, 0.07]) line(g, INK, 0.035, [side * 0.12, y * 0.6], [side * 0.42, y * 1.6]);
      },
      front(g) { drink(g, -1.02, 1.36, this.color, '#8a5630'); },
    },
    iced: {
      title: '아이스 라테',
      color: '#f6e4c9', shade: '#e6cda9', wide: 1.06, eyes: 0.22,
      body: (g) => vessel(g, -1.2, 1.2, 0.92, 0.34),
      back(g) { line(g, '#ff8f7a', 0.17, [0.3, -1.1], [0.52, -1.98]); },
      skin(g) {
        fill(g, '#b97f4e', () => {
          g.beginPath();
          g.moveTo(-1.4, -1.4);
          g.lineTo(-1.4, -0.32);
          g.bezierCurveTo(-0.7, -0.02, -0.5, -0.5, 0, -0.3);
          g.bezierCurveTo(0.5, -0.1, 0.8, -0.5, 1.4, -0.26);
          g.lineTo(1.4, -1.4);
          g.closePath();
        });
        for (const [x, y, turn] of [[-0.62, -0.78, 0.25], [0.02, -0.68, -0.3], [0.66, -0.8, 0.15]]) {
          g.save();
          g.translate(x, y);
          g.rotate(turn);
          fill(g, 'rgba(255,255,255,.55)', () => { g.beginPath(); g.roundRect(-0.23, -0.23, 0.46, 0.46, 0.1); });
          g.restore();
        }
      },
      front(g) {
        g.strokeStyle = '#fffaf0';
        g.lineWidth = 0.1;
        g.beginPath();
        g.moveTo(-1.22, -1.2);
        g.lineTo(1.22, -1.2);
        g.stroke();
      },
    },
    takeout: {
      title: '종이컵',
      color: '#fffaf0', shade: '#eadfce', wide: 1.02, eyes: 0.1, from: -1.62,
      body: (g) => vessel(g, -1.05, 1.16, 0.86, 0.2),
      skin(g) {
        fill(g, '#e3b27c', () => { g.beginPath(); g.rect(-1.4, -0.5, 2.8, 1.2); });
      },
      front(g) {
        fill(g, '#7a4a2c', () => { g.beginPath(); g.roundRect(-1, -1.44, 2, 0.4, 0.12); });
        fill(g, '#93603d', () => { g.beginPath(); g.roundRect(-1.26, -1.2, 2.52, 0.26, 0.12); });
      },
    },
    matcha: {
      title: '말차',
      color: '#c5dea4', shade: '#a6c67f', wide: 1.4, eyes: 0.02, from: -1.14,
      body(g) {
        g.beginPath();
        g.moveTo(-1.42, -0.74);
        g.bezierCurveTo(-1.42, 0.5, -0.9, 0.98, -0.5, 1);
        g.lineTo(-0.5, BOTTOM);
        g.lineTo(0.5, BOTTOM);
        g.lineTo(0.5, 1);
        g.bezierCurveTo(0.9, 0.98, 1.42, 0.5, 1.42, -0.74);
        g.closePath();
      },
      front(g) { drink(g, -0.74, 1.42, '#d6eaba', '#6d9c47'); },
    },
    bean: {
      title: '원두',
      color: '#c08552', shade: '#a56c3d', wide: 1.24, eyes: -0.06,
      body(g) { g.beginPath(); g.ellipse(0, -0.1, 1.38, 1.14, -0.5, 0, TAU); },
      skin(g) {
        g.strokeStyle = '#7d4b28';
        g.lineWidth = 0.1;
        g.beginPath();
        g.moveTo(0.86, -1.2);
        g.bezierCurveTo(0.42, -1.08, 0.62, -0.74, 0.2, -0.56);
        g.moveTo(-0.86, 1);
        g.bezierCurveTo(-0.5, 0.92, -0.62, 0.7, -0.32, 0.62);
        g.stroke();
      },
    },
    pudding: {
      title: '푸딩',
      color: '#ffdf8c', shade: '#f5c866', wide: 1.2, eyes: 0.24,
      body: (g) => vessel(g, -0.72, 0.98, 1.36, 0.3),
      skin(g) {
        fill(g, '#a65f2e', () => {
          g.beginPath();
          g.moveTo(-1.5, -1);
          g.lineTo(-1.5, -0.4);
          g.bezierCurveTo(-1, -0.2, -0.9, -0.1, -0.72, -0.16);
          g.bezierCurveTo(-0.5, -0.24, -0.4, -0.46, -0.1, -0.44);
          g.bezierCurveTo(0.2, -0.42, 0.3, -0.24, 0.5, -0.28);
          g.bezierCurveTo(0.8, -0.34, 0.9, -0.4, 1.5, -0.36);
          g.lineTo(1.5, -1);
          g.closePath();
        });
      },
      front(g) {
        fill(g, '#bb7340', () => oval(g, 0, -0.72, 0.98, 0.18));
        fill(g, '#fffaf0', () => oval(g, 0, -0.84, 0.46, 0.17));
        fill(g, '#fffaf0', () => oval(g, 0, -0.98, 0.32, 0.17));
        g.strokeStyle = '#7d4b28';
        g.lineWidth = 0.05;
        g.beginPath();
        g.moveTo(0, -1.3);
        g.quadraticCurveTo(0.04, -1.6, 0.26, -1.68);
        g.stroke();
        fill(g, '#ea5a5f', () => oval(g, 0, -1.22, 0.2, 0.2));
        fill(g, 'rgba(255,255,255,.75)', () => oval(g, -0.07, -1.29, 0.045, 0.045));
      },
    },
    toast: {
      title: '식빵',
      color: '#dd9f5c', shade: '#c98745', wide: 1.2, eyes: 0.1,
      body: (g) => toast(g, 0),
      skin(g) { fill(g, '#ffeccb', () => toast(g, 0.13)); },
      front(g) {
        g.save();
        g.translate(0.1, -1.24);
        g.rotate(-0.08);
        fill(g, '#f6c945', () => { g.beginPath(); g.roundRect(-0.36, -0.1, 0.72, 0.3, 0.09); });
        fill(g, '#ffe27a', () => { g.beginPath(); g.roundRect(-0.36, -0.16, 0.72, 0.24, 0.09); });
        g.restore();
      },
    },
    macaron: {
      title: '마카롱', color: '#f7b6c8', shade: '#e994ad', wide: 1.3, eyes: 0.22,
      body(g) { g.beginPath(); g.roundRect(-1.4, -0.95, 2.8, 2.07, 0.72); },
      skin(g) {
        fill(g, '#fff6ea', () => { g.beginPath(); g.rect(-1.5, -0.42, 3, 0.24); });
        fill(g, '#e994ad', () => blobs(g, [-1.3, -1.04, -0.78, -0.52, -0.26, 0, 0.26, 0.52, 0.78, 1.04, 1.3].flatMap((x) => [[x, -0.44, 0.09], [x + 0.1, -0.16, 0.09]])));
      },
    },
    teapot: {
      title: '찻주전자', color: '#a9cfe0', shade: '#86b4c9', wide: 1.15, eyes: 0.05,
      body: (g) => oval(g, 0, 0.1, 1.24, 1.02),
      back(g) {
        g.strokeStyle = this.shade;
        g.lineWidth = 0.22;
        oval(g, 1.3, 0, 0.44, 0.5);
        g.stroke();
        fill(g, this.color, () => { g.beginPath(); g.moveTo(-0.9, 0.55); g.quadraticCurveTo(-1.6, 0.4, -1.72, -0.5); g.lineTo(-2, -0.62); g.lineTo(-1.42, -0.72); g.quadraticCurveTo(-1.3, -0.2, -0.9, -0.2); g.closePath(); });
      },
      front(g) {
        fill(g, '#fffaf0', () => { g.beginPath(); g.ellipse(0, -0.8, 0.72, 0.2, 0, Math.PI, 0); g.closePath(); });
        fill(g, '#fffaf0', () => oval(g, 0, -1.08, 0.14, 0.14));
      },
    },
  });
})();
