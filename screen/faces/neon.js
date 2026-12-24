// 네온사인: 빛나는 유리관으로 그린 카페 간판
(function () {
  'use strict';

  const { family, poly, star, heart, TAU } = CupFace.tools;

  // 바깥은 번지는 색, 가운데는 하얗게 탄 선
  function tube(g, s, color, path) {
    s.shine(color, 0.2);
    g.strokeStyle = color;
    g.lineWidth = 0.1;
    path(g);
    g.stroke();
    s.shine('transparent', 0);
    g.strokeStyle = 'rgba(255,255,255,.75)';
    g.lineWidth = 0.03;
    g.stroke();
  }
  // [시작점, 다음 점…]. 여섯 개짜리는 곡선, 두 개짜리는 직선이다.
  const trace = (...steps) => (g) => {
    g.beginPath();
    steps.forEach((p, i) => (!i ? g.moveTo(...p) : p.length === 6 ? g.bezierCurveTo(...p) : g.lineTo(...p)));
  };
  const round = (x, y, rx, ry, from = 0, to = TAU) => (g) => { g.beginPath(); g.ellipse(x, y, rx, ry, 0, from, to); };
  const make = (title, ink, tubes, more) => ({
    title, ink, glow: ink, flat: true, gap: 0.46, travel: [0.24, 0.16], size: 1.1, blush: null, tongue: null, glint: null, tall: 0.15, thin: 0.11, eyes: -0.1,
    back(g, s) { for (const [color, path] of tubes) tube(g, s, color, path); }, ...more,
  });
  const PINK = '#ff5fa2', BLUE = '#4fd2ff', YELLOW = '#ffd84a', GREEN = '#5dff9b', VIOLET = '#b78bff', ORANGE = '#ff9447', WHITE = '#f4f7ff';

  family('neon', '네온사인', '#0b0713', {
    cup: make('커피잔', YELLOW, [
      [ORANGE, trace([-1.2, -0.85], [1.2, -0.85], [1.2, 0.35], [1.2, 0.85, 0.85, 1.1, 0.4, 1.1], [-0.4, 1.1], [-0.85, 1.1, -1.2, 0.85, -1.2, 0.35], [-1.2, -0.85])],
      [ORANGE, trace([1.24, -0.5], [2, -0.6, 2, 0.5, 1.24, 0.42])],
      ...[-0.45, 0, 0.45].map((x) => [BLUE, trace([x, -1.15], [x - 0.2, -1.35, x + 0.2, -1.55, x, -1.78])]),
    ], { left: 0.25, eyes: 0 }),
    cat: make('고양이', WHITE, [
      [PINK, trace([-1.25, -0.4], [-1.18, -1.6], [-0.55, -1.02], [-0.2, -1.12, 0.2, -1.12, 0.55, -1.02], [1.18, -1.6], [1.25, -0.4], [1.6, 0.6, 0.7, 1.08, 0, 1.08], [-0.7, 1.08, -1.6, 0.6, -1.25, -0.4])],
      ...[-1, 1].flatMap((side) => [0.24, 0.5].map((y) => [BLUE, trace([side * 1.1, y], [side * 1.85, y + (y - 0.37) * 0.7])])),
    ], { lips: 'cat', mouthAt: 0.3 }),
    heart: make('하트', WHITE, [[PINK, (g) => heart(g, 0, -0.18, 1.32)]], { eyes: -0.42 }),
    bolt: make('번개', WHITE, [[YELLOW, trace([0.5, -1.9], [-1.1, -0.05], [-0.3, 0], [-0.6, 1.12], [1.15, -0.72], [0.34, -0.72], [0.5, -1.9])]], { eyes: -0.42, gap: 0.32, size: 0.85, mouthAt: 0.26, travel: [0.12, 0.1] }),
    cactus: make('선인장', WHITE, [
      [GREEN, trace([-0.66, 0.5], [-0.66, -0.9], [-0.66, -1.9, 0.66, -1.9, 0.66, -0.9], [0.66, 0.5])],
      [GREEN, trace([-0.72, 0.1], [-1.5, 0.1, -1.5, -0.1, -1.5, -0.7])],
      [GREEN, trace([0.72, -0.2], [1.5, -0.2, 1.5, -0.4, 1.5, -1])],
      [ORANGE, trace([-0.95, 0.52], [0.95, 0.52], [0.7, 1.12], [-0.7, 1.12], [-0.95, 0.52])],
      [PINK, round(0.1, -1.82, 0.13, 0.13)],
    ], { eyes: -0.72, gap: 0.32, travel: [0.12, 0.2] }),
    ghost: make('유령', WHITE, [[VIOLET, trace([-1.12, 1.05], [-1.12, -0.5], [-1.12, -2.05, 1.12, -2.05, 1.12, -0.5], [1.12, 1.05], [0.95, 0.7, 0.75, 0.7, 0.56, 1.05], [0.37, 0.7, 0.19, 0.7, 0, 1.05], [-0.19, 0.7, -0.37, 0.7, -0.56, 1.05], [-0.75, 0.7, -0.95, 0.7, -1.12, 1.05])]], { eyes: -0.55 }),
    saturn: make('토성', WHITE, [
      [ORANGE, round(0, -0.3, 1.1, 1.1)],
      [BLUE, (g) => { g.beginPath(); g.ellipse(0, -0.2, 1.95, 0.48, -0.2, -0.12, Math.PI + 0.12); }],
    ], { eyes: -0.68, gap: 0.4, travel: [0.2, 0.14], mouthAt: 0.3 }),
    cone: make('아이스크림', WHITE, [
      [PINK, trace([-1.05, 0], [-1.35, -0.3, -1.05, -0.7, -0.95, -0.75], [-0.9, -2, 0.9, -2, 0.95, -0.75], [1.05, -0.7, 1.35, -0.3, 1.05, 0], [-1.05, 0])],
      [YELLOW, trace([-0.82, 0.08], [0, 1.15], [0.82, 0.08])],
      [YELLOW, trace([-0.42, 0.1], [0.24, 0.8])],
      [YELLOW, trace([0.42, 0.1], [-0.24, 0.8])],
    ], { eyes: -0.82, gap: 0.4, travel: [0.18, 0.14] }),
    crown: make('왕관', WHITE, [
      [YELLOW, trace([-1.2, 0.9], [-1.5, -0.9], [-0.7, -0.45], [0, -1.5], [0.7, -0.45], [1.5, -0.9], [1.2, 0.9], [-1.2, 0.9])],
      ...[[-1.55, -1.12], [0, -1.75], [1.55, -1.12]].map(([x, y]) => [PINK, round(x, y, 0.13, 0.13)]),
    ], { eyes: 0.08 }),
    star: make('별', WHITE, [[BLUE, (g) => poly(g, star(5, 1.8, 1.02, -0.22), 0.16)]], { eyes: -0.32, gap: 0.42, travel: [0.16, 0.12] }),
  });
})();
