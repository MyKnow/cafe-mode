// 눈만: 어둠 속에서 커다란 눈만 쳐다본다
(function () {
  'use strict';

  const { both, oval, fill, shape, spot, box, line } = Brush;

  // 감은 눈. 큰 눈일수록 선이 굵고 많이 휜다.
  function shut(g, face, color, rx) {
    const size = Math.max(0.5, rx / 0.24);
    line(g, color, Math.min(0.13, 0.05 * size), [-rx * 0.8, 0], [0, face.curve * size, rx * 0.8, 0]);
  }

  // 흰자. half면 위가 반듯하게 잘린다.
  function white(g, rx, high, half) {
    if (!half) return oval(g, 0, 0, rx, high);
    g.beginPath();
    g.ellipse(0, -high * 0.4, rx, high * 1.4, 0, 0, Math.PI);
  }

  function pupil(g, c, face, look, rx, ry, size) {
    // 눈동자가 흰자 밖으로 나가지 않게, 대각선으로 볼 때는 조금 덜 움직인다.
    const far = Math.max(1, Math.hypot(look.x, look.y)), room = size * (c.slit ? 0.55 : 1.02);
    const x = (look.x / far) * (rx - room);
    const y = c.half ? ry * (0.2 + 0.12 * look.y) : (look.y / far) * Math.max(0.05, ry - room);
    if (c.iris) spot(g, c.iris, x, y, size);
    if (c.slit) spot(g, c.hole, x, y, size * 0.28 * face.eye, size * 1.15);
    else spot(g, c.hole, x, y, c.iris ? size * 0.62 : size);
    spot(g, '#fff', x - size * 0.32, y - size * 0.36, size * 0.24);
  }

  function paint(g, { face, open, looks }) {
    this.back?.(g);
    for (const [x, y, rx, ry, size] of this.balls) {
      const high = ry * face.open * open;
      g.save();
      g.translate(x, y);
      if (high < 0.07) shut(g, face, this.color, rx);
      else {
        const wide = 1 + (face.eye - 1) * 0.5;
        g.scale(wide, wide);
        Face.lids(g, face, high, -Math.sign(x), Math.max(rx, ry) + 0.1);
        fill(g, this.color, () => white(g, rx, high, this.half));
        g.clip();
        pupil(g, this, face, looks[x < 0 ? 0 : 1], rx, ry, size);
      }
      g.restore();
    }
  }

  // balls: [x, y, 반너비, 반높이, 눈동자의 반지름]. color는 흰자, hole은 눈동자, iris는 눈동자 테두리의 색이다. slit이면 눈동자가 세로로 길다.
  const make = (title, balls, more) => ({ title, balls, paint, color: '#fffaf0', hole: '#17110d', still: true, ...more });
  const pair = (x, ...ball) => [[-x, ...ball], [x, ...ball]];

  Face.family('eyes', '눈만', '#0a0a0c', {
    big: make('왕눈이', pair(0.88, -0.3, 0.78, 0.86, 0.36)),
    one: make('외눈이', [[0, -0.35, 1.3, 1.22, 0.56]], { iris: '#59b3a6' }),
    three: make('세눈이', [...pair(1.08, 0.12, 0.62, 0.66, 0.28), [0, -0.85, 0.62, 0.66, 0.28]], { color: '#f1ffd9', iris: '#7cc242' }),
    half: make('반달눈', pair(0.95, -0.4, 0.82, 0.62, 0.34), { half: true }),
    cat: make('고양이 눈', pair(0.95, -0.3, 0.8, 0.66, 0.5), { color: '#ffd84d', slit: true }),
    frog: make('개구리 눈', pair(0.95, -0.3, 0.66, 0.66, 0.34), {
      back(g) {
        both((side) => spot(g, '#5fae57', side * 0.95, -0.34, 0.88));
        box(g, '#5fae57', -1.83, -0.2, 3.66, 1.3, 0.6);
        line(g, '#2f6b33', 0.07, [-1, 0.72], [1, 0.72]);
      },
    }),
    tall: make('길쭉눈', pair(0.44, -0.35, 0.42, 1.05, 0.24)),
    odd: make('짝눈', [[-0.78, -0.35, 0.98, 0.98, 0.4], [0.98, -0.1, 0.56, 0.56, 0.24]]),
    crowd: make('여덟 눈', [
      [-1.5, -0.2, 0.32, 0.32, 0.15], [-0.86, -0.95, 0.4, 0.42, 0.19], [-0.6, 0.02, 0.5, 0.52, 0.24], [-1.02, 0.72, 0.26, 0.26, 0.12],
      [0.1, -1.2, 0.26, 0.26, 0.12], [0.62, -0.42, 0.56, 0.58, 0.26], [0.45, 0.62, 0.34, 0.34, 0.16], [1.42, 0.3, 0.36, 0.38, 0.17],
    ], { color: '#fff' }),
    owl: make('부엉이 눈', pair(0.88, -0.3, 0.84, 0.84, 0.42), {
      color: '#ff9d3c', hole: '#1a120c',
      back(g) {
        both((side) => spot(g, '#5b4634', side * 0.88, -0.3, 1.02));
        shape(g, '#ffcf6b', [-0.2, 0.3], [0.2, 0.3], [0, 0.86]);
      },
    }),
  });
})();
