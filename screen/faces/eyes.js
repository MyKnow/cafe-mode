// 눈만: 어둠 속에서 커다란 눈만 쳐다본다
(function () {
  'use strict';

  const { family, fill, oval, line, lids } = CupFace.tools;

  // balls: [x, y, 너비, 높이, 눈동자 크기]. iris는 눈동자 테두리 색, slit이면 세로로 긴 눈동자
  function paint(g, s) {
    const { face } = s;
    this.back?.(g, s);
    this.balls.forEach(([x, y, rx, ry, size], i) => {
      const nose = x < -0.05 ? 1 : x > 0.05 ? -1 : 0, look = s.looks[x < 0 ? 0 : 1];
      const high = ry * face.open * s.open;
      g.save();
      g.translate(x, y);
      if (high < 0.07) {
        const k = Math.max(0.5, rx / 0.24);
        g.strokeStyle = this.color;
        g.lineWidth = Math.min(0.13, 0.05 * k);
        g.beginPath();
        g.moveTo(-rx * 0.8, 0);
        g.quadraticCurveTo(0, face.curve * k, rx * 0.8, 0);
        g.stroke();
        return g.restore();
      }
      const wide = 1 + (face.eye - 1) * 0.5;
      g.scale(wide, wide);
      g.save();
      lids(g, face, high, nose, Math.max(rx, ry) + 0.1);
      const shape = () => { g.beginPath(); if (this.half) { g.ellipse(0, -high * 0.4, rx, high * 1.4, 0, 0, Math.PI); g.closePath(); } else g.ellipse(0, 0, rx, high, 0, 0, Math.PI * 2); };
      fill(g, this.colors?.[i] ?? this.color, shape);
      g.clip();
      // 눈동자가 흰자 밖으로 나가지 않게, 대각선으로 볼 때는 조금 덜 움직인다.
      const far = Math.max(1, Math.hypot(look.x, look.y)), room = this.slit ? 0.55 : 1.02;
      const px = (look.x / far) * (rx - size * room), py = this.half ? ry * (0.2 + 0.12 * look.y) : (look.y / far) * Math.max(0.05, ry - size * room);
      if (this.iris) fill(g, this.iris, () => oval(g, px, py, size, size));
      const hole = this.iris ? size * 0.62 : size;
      fill(g, this.hole ?? '#17110d', () => oval(g, px, py, this.slit ? size * 0.28 * face.eye : hole, this.slit ? size * 1.15 : hole));
      fill(g, '#fff', () => oval(g, px - size * 0.32, py - size * 0.36, size * 0.24, size * 0.24));
      g.restore();
      this.over?.(g, s, rx, high, nose);
      g.restore();
    });
  }

  const make = (title, balls, more) => ({ title, balls, paint, color: '#fffaf0', still: true, ...more });

  family('eyes', '눈만', '#0a0a0c', {
    big: make('왕눈이', [[-0.88, -0.3, 0.78, 0.86, 0.36], [0.88, -0.3, 0.78, 0.86, 0.36]]),
    one: make('외눈이', [[0, -0.35, 1.3, 1.22, 0.56]], { iris: '#59b3a6' }),
    three: make('세눈이', [[-1.08, 0.12, 0.62, 0.66, 0.28], [0, -0.85, 0.62, 0.66, 0.28], [1.08, 0.12, 0.62, 0.66, 0.28]], { color: '#f1ffd9', iris: '#7cc242' }),
    half: make('반달눈', [[-0.95, -0.4, 0.82, 0.62, 0.34], [0.95, -0.4, 0.82, 0.62, 0.34]], { half: true }),
    cat: make('고양이 눈', [[-0.95, -0.3, 0.8, 0.66, 0.5], [0.95, -0.3, 0.8, 0.66, 0.5]], { color: '#ffd84d', slit: true }),
    frog: make('개구리 눈', [[-0.95, -0.3, 0.66, 0.66, 0.34], [0.95, -0.3, 0.66, 0.66, 0.34]], {
      back(g) {
        for (const x of [-0.95, 0.95]) fill(g, '#5fae57', () => oval(g, x, -0.34, 0.88, 0.88));
        fill(g, '#5fae57', () => { g.beginPath(); g.roundRect(-1.83, -0.2, 3.66, 1.3, 0.6); });
        line(g, '#2f6b33', 0.07, [-1, 0.72], [1, 0.72]);
      },
    }),
    tall: make('길쭉눈', [[-0.44, -0.35, 0.42, 1.05, 0.24], [0.44, -0.35, 0.42, 1.05, 0.24]]),
    odd: make('짝눈', [[-0.78, -0.35, 0.98, 0.98, 0.4], [0.98, -0.1, 0.56, 0.56, 0.24]]),
    crowd: make('여덟 눈', [[-1.5, -0.2, 0.32, 0.32, 0.15], [-0.86, -0.95, 0.4, 0.42, 0.19], [-0.6, 0.02, 0.5, 0.52, 0.24], [-1.02, 0.72, 0.26, 0.26, 0.12], [0.1, -1.2, 0.26, 0.26, 0.12], [0.62, -0.42, 0.56, 0.58, 0.26], [0.45, 0.62, 0.34, 0.34, 0.16], [1.42, 0.3, 0.36, 0.38, 0.17]], { color: '#fff' }),
    owl: make('부엉이 눈', [[-0.88, -0.3, 0.84, 0.84, 0.42], [0.88, -0.3, 0.84, 0.84, 0.42]], {
      color: '#ff9d3c', hole: '#1a120c',
      back(g) {
        for (const x of [-0.88, 0.88]) fill(g, '#5b4634', () => oval(g, x, -0.3, 1.02, 1.02));
        fill(g, '#ffcf6b', () => { g.beginPath(); g.moveTo(-0.2, 0.3); g.lineTo(0.2, 0.3); g.lineTo(0, 0.86); g.closePath(); });
      },
    }),
  });
})();
