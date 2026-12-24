// 도형 친구들: 선명한 색의 단순한 도형에 다리만 달았다
(function () {
  'use strict';

  const { family, fill, oval, line, blobs, poly, star, TAU, BOTTOM } = CupFace.tools;

  function legs(g) {
    const at = this.stand ?? 0.42;
    for (const side of [-1, 1]) line(g, this.shade, 0.15, [side * at, 0.6], [side * at, BOTTOM - 0.07], [side * (at + 0.17), BOTTOM - 0.07]);
  }
  const make = (title, color, shade, body, more) => ({ title, color, shade, body, back: legs, eyes: -0.3, ...more });
  const ring = (n, r, size, y) => Array.from({ length: n }, (_, i) => [Math.cos((i / n) * TAU - Math.PI / 2) * r, y + Math.sin((i / n) * TAU - Math.PI / 2) * r, size]);

  family('shape', '도형 친구들', '#15151b', {
    circle: make('동그라미', '#ffd24d', '#eeb22c', (g) => oval(g, 0, -0.28, 1.2, 1.16)),
    square: make('네모', '#62b0f0', '#418fd2', (g) => poly(g, [[-1.12, -1.32], [1.12, -1.32], [1.12, 0.86], [-1.12, 0.86]], 0.3)),
    triangle: make('세모', '#ff8069', '#e4614b', (g) => poly(g, [[0, -1.85], [1.52, 0.86], [-1.52, 0.86]], 0.34), { wide: 0.95, eyes: 0.05, stand: 0.6 }),
    star: make('별', '#ffbd4a', '#ec9d22', (g) => poly(g, star(5, 1.62, 0.95, -0.24), 0.22), { wide: 0.88, eyes: -0.32, stand: 0.62 }),
    hexagon: make('육각형', '#ad8ff0', '#8d6cd6', (g) => poly(g, ring(6, 1.36, 0, -0.26).map(([x, y]) => [x, y]), 0.24)),
    flower: make('꽃', '#ff9cc4', '#e87aa7', (g) => blobs(g, [...ring(7, 0.84, 0.5, -0.3), [0, -0.3, 0.85]]), {
      wide: 0.76, eyes: -0.38, size: 0.86, blush: '#ff9d6e', skin: (g) => fill(g, '#ffe58f', () => oval(g, 0, -0.3, 0.8, 0.8)),
    }),
    cloud: make('구름', '#eef5fd', '#c9daee', (g) => blobs(g, [[-0.95, 0.12, 0.6], [-0.45, -0.55, 0.72], [0.42, -0.62, 0.8], [1, 0.08, 0.64], [0, 0.12, 0.7], [-0.5, 0.2, 0.62], [0.5, 0.2, 0.62]]), { eyes: -0.2 }),
    drop: make('물방울', '#66cbe6', '#41aac9', (g) => {
      g.beginPath();
      g.moveTo(0, -1.85);
      g.bezierCurveTo(0.35, -1.2, 1.14, -0.75, 1.14, -0.2);
      g.bezierCurveTo(1.14, 1.2, -1.14, 1.2, -1.14, -0.2);
      g.bezierCurveTo(-1.14, -0.75, -0.35, -1.2, 0, -1.85);
      g.closePath();
    }, { wide: 1.05, eyes: -0.15 }),
    dome: make('반달', '#7fd08c', '#5cb06b', (g) => {
      g.beginPath();
      g.moveTo(-1.4, 0.62);
      g.bezierCurveTo(-1.4, -1.5, 1.4, -1.5, 1.4, 0.62);
      g.quadraticCurveTo(1.4, 0.84, 1.16, 0.84);
      g.lineTo(-1.16, 0.84);
      g.quadraticCurveTo(-1.4, 0.84, -1.4, 0.62);
      g.closePath();
    }, { eyes: -0.1, stand: 0.7 }),
    pebble: make('조약돌', '#b9c3cb', '#95a2ac', (g) => { g.beginPath(); g.ellipse(0, -0.05, 1.5, 0.92, -0.08, 0, TAU); }, { eyes: -0.14, stand: 0.6 }),
  });
})();
