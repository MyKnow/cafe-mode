// 그리는 도구. 얼굴들이 나눠 쓴다. g는 캔버스이고, 길이는 모두 R(몸 너비의 약 1/3)의 배수다.
(function () {
  'use strict';

  const TAU = Math.PI * 2;
  const both = (draw) => [-1, 1].forEach((side) => draw(side));

  // ── 모양만 잡는다. 칠하거나 긋는 것은 부른 쪽에서 한다. ──

  // 첫 점에서 시작해 차례로 잇는다. [x, y]는 곧은 선이고, 앞에 조절점이 하나나 둘 붙으면 굽은 선이다.
  function path(g, start, ...steps) {
    g.beginPath();
    g.moveTo(...start);
    for (const step of steps) {
      if (step.length === 2) g.lineTo(...step);
      else if (step.length === 4) g.quadraticCurveTo(...step);
      else g.bezierCurveTo(...step);
    }
  }

  function oval(g, x, y, rx, ry = rx, turn = 0) {
    g.beginPath();
    g.ellipse(x, y, Math.max(0, rx), Math.max(0, ry), turn, 0, TAU);
  }

  function rect(g, x, y, w, h, round = 0) {
    g.beginPath();
    g.roundRect(x, y, w, h, round);
  }

  // 동그라미 여러 개를 한 덩어리로 잇는다.
  function blobs(g, list) {
    g.beginPath();
    for (const [x, y, r] of list) { g.moveTo(x + r, y); g.arc(x, y, r, 0, TAU); }
  }

  // 모서리가 둥근 다각형
  function poly(g, points, round) {
    const n = points.length, at = (i) => points[(i + n) % n];
    const middle = (a, b) => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2];
    g.beginPath();
    g.moveTo(...middle(at(-1), at(0)));
    points.forEach((p, i) => g.arcTo(...p, ...middle(p, at(i + 1)), round));
    g.closePath();
  }

  // 뿔이 n개인 별. 가운데가 (0, y)이고, poly에 넣을 점을 돌려준다.
  function star(n, outer, inner, y) {
    return Array.from({ length: n * 2 }, (_, i) => {
      const a = (i / n) * Math.PI - Math.PI / 2, r = i % 2 ? inner : outer;
      return [Math.cos(a) * r, y + Math.sin(a) * r];
    });
  }

  // ── 색까지 받아 바로 칠하거나 긋는다. ──

  function fill(g, color, draw) {
    g.fillStyle = color;
    draw();
    g.fill();
  }

  function stroke(g, color, width, draw) {
    g.strokeStyle = color;
    g.lineWidth = width;
    draw();
    g.stroke();
  }

  const shape = (g, color, ...steps) => fill(g, color, () => path(g, ...steps));
  const spot = (g, color, ...place) => fill(g, color, () => oval(g, ...place));
  const box = (g, color, ...place) => fill(g, color, () => rect(g, ...place));
  const line = (g, color, width, ...steps) => stroke(g, color, width, () => path(g, ...steps));
  const ring = (g, color, width, ...place) => stroke(g, color, width, () => oval(g, ...place));

  // 같은 색 테두리를 둘러 모서리를 둥글린 도형
  function soft(g, color, width, ...points) {
    shape(g, color, ...points);
    g.closePath();
    stroke(g, color, width, () => {});
  }

  // 동그라미의 위쪽 절반
  const dome = (g, color, x, y, rx, ry) => fill(g, color, () => { g.beginPath(); g.ellipse(x, y, rx, ry, 0, Math.PI, 0); });

  // (x, y)로 옮기고 기울여서 그린다.
  function tilted(g, x, y, turn, draw) {
    g.save();
    g.translate(x, y);
    g.rotate(turn);
    draw();
    g.restore();
  }

  window.Brush = { TAU, both, path, oval, rect, blobs, poly, star, fill, stroke, shape, spot, box, line, ring, soft, dome, tilted };
})();
