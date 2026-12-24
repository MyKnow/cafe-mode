// 자리 비움 화면의 얼굴을 그린다. 움직임은 screen.js가 정하고, 여기서는 받은 값대로 그리기만 한다.
// 생김새는 faces 폴더에 계열별로 있고, 모두 여기 있는 눈·입·몸 그리는 법을 나눠 쓴다. 길이는 모두 R의 배수다.
//
// 생김새 하나에 적을 수 있는 것 (모두 없어도 된다)
//   body: 몸의 테두리, color·shade: 몸과 그늘, back·skin·front: 몸의 뒤, 몸 위의 무늬, 몸의 앞
//   under·cheek·nose: 눈 밑, 볼 옆, 코에 더 그리는 것. 얼굴과 같이 움직인다.
//   wide: 얼굴이 놓이는 둥근 옆면의 반너비. flat이면 옆면 대신 travel만큼 평평하게 움직인다.
//   eyes: 눈 높이, gap: 눈 사이, size: 얼굴 크기, mouthAt: 눈에서 입까지, left: 전체를 왼쪽으로, aside: 얼굴만 옆으로 옮기는 정도
//   ink·eyeInk·blush·tongue·glint: 색. null이면 그리지 않는다. shape: 눈 모양, lips: 입 모양, brows: 눈썹
//   view: 얼굴이 이 밖으로 나가지 않게 자르는 테두리, glow: 얼굴이 빛나는 색
//   from: 김이 나는 높이, paint: 위의 것 대신 전부 직접 그리는 함수
(function (global) {
  'use strict';

  const TAU = Math.PI * 2;
  const INK = '#3a2117', BOTTOM = 1.12;
  const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
  const PLAIN = {
    wide: 1.2, eyes: 0, left: 0, size: 1, gap: 0.37, mouthAt: 0.24, travel: [0.5, 0.24],
    ink: INK, blush: '#ffab94', tongue: '#f2836f', glint: '#fff', shape: 'oval', lips: 'smile', tall: 0.25, thin: 0.18, pen: 1,
  };

  function oval(g, x, y, rx, ry) {
    g.beginPath();
    g.ellipse(x, y, Math.max(0, rx), Math.max(0, ry), 0, 0, TAU);
  }

  // 동그라미 여러 개를 한 덩어리로 잇는다.
  function blobs(g, list) {
    g.beginPath();
    for (const [x, y, r] of list) { g.moveTo(x + r, y); g.arc(x, y, r, 0, TAU); }
  }

  // 모서리가 둥근 다각형
  function poly(g, points, round) {
    const n = points.length, at = (i) => points[(i + n) % n];
    const mid = (a, b) => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2];
    g.beginPath();
    g.moveTo(...mid(at(-1), at(0)));
    points.forEach((p, i) => g.arcTo(...p, ...mid(p, at(i + 1)), round));
    g.closePath();
  }

  function star(points, outer, inner, y) {
    return Array.from({ length: points * 2 }, (_, i) => {
      const a = (i / points) * Math.PI - Math.PI / 2, r = i % 2 ? inner : outer;
      return [Math.cos(a) * r, y + Math.sin(a) * r];
    });
  }

  function heart(g, x, y, r) {
    g.beginPath();
    g.moveTo(x, y + r);
    g.bezierCurveTo(x - r * 1.7, y - r * 0.05, x - r * 1.05, y - r * 1.35, x, y - r * 0.48);
    g.bezierCurveTo(x + r * 1.05, y - r * 1.35, x + r * 1.7, y - r * 0.05, x, y + r);
    g.closePath();
  }

  // 위가 at 높이에서 top만큼, 아래가 BOTTOM에서 bottom만큼 벌어진 그릇. round는 아래 모서리가 둥근 정도다.
  function vessel(g, at, top, bottom, round) {
    const low = BOTTOM - round, side = bottom + (top - bottom) * (round / (BOTTOM - at));
    g.beginPath();
    g.moveTo(-top, at);
    g.lineTo(-side, low);
    g.bezierCurveTo(-bottom, BOTTOM - round * 0.35, -bottom + round * 0.4, BOTTOM, -bottom + round, BOTTOM);
    g.lineTo(bottom - round, BOTTOM);
    g.bezierCurveTo(bottom - round * 0.4, BOTTOM, bottom, BOTTOM - round * 0.35, side, low);
    g.lineTo(top, at);
    g.closePath();
  }

  function fill(g, color, draw) {
    g.fillStyle = color;
    draw();
    g.fill();
  }

  function line(g, color, width, ...points) {
    g.strokeStyle = color;
    g.lineWidth = width;
    g.beginPath();
    points.forEach(([x, y], i) => (i ? g.lineTo(x, y) : g.moveTo(x, y)));
    g.stroke();
  }

  // 위에서 살짝 내려다본 음료 표면
  function drink(g, y, wide, rim, color) {
    fill(g, rim, () => oval(g, 0, y, wide, wide * 0.184));
    fill(g, color, () => oval(g, 0, y + 0.015, wide - 0.13, wide * 0.114));
  }

  // 김은 보는 쪽 반대로 살짝 눕는다.
  function steam(g, from, face, x) {
    g.strokeStyle = 'rgba(255,243,223,.5)';
    g.lineWidth = 0.1;
    for (const [at, size] of [[-0.34, 0.8], [0.06, 1], [0.46, 0.72]]) {
      const h = 0.5 * size * face.steam, lean = -x * 0.14;
      g.beginPath();
      g.moveTo(at, from);
      g.bezierCurveTo(at - 0.17, from - h * 0.4, at + 0.17 + lean, from - h * 0.6, at + lean, from - h);
      g.stroke();
    }
  }

  // 감은 눈은 어떤 모양이든 같은 곡선이다.
  function shutEye(g, face, width) {
    g.lineWidth = 0.09 * width;
    g.beginPath();
    g.moveTo(-0.2, 0);
    g.quadraticCurveTo(0, face.curve, 0.2, 0);
    g.stroke();
  }

  // 눈꺼풀 아래만 남긴다. 코 쪽이 내려오면 화난 눈이 된다.
  function lids(g, face, ry, nose, reach = 1) {
    const lid = -ry + face.lid * 2 * ry;
    if (face.lid < 0.01 && Math.abs(face.tilt) < 0.01) return;
    g.beginPath();
    g.moveTo(-reach, lid - face.tilt * nose * reach);
    g.lineTo(reach, lid + face.tilt * nose * reach);
    g.lineTo(reach, reach * 2);
    g.lineTo(-reach, reach * 2);
    g.closePath();
    g.clip();
  }

  function eye(g, face, open, nose, c) {
    const rx = c.thin * face.eye, ry = c.tall * face.eye * face.open * open, ink = c.eyeInk ?? c.ink;
    g.strokeStyle = g.fillStyle = ink;
    if (c.brows) {
      const y = -c.tall - 0.17 - (face.eye - 1) * 0.6 + face.lid * 0.12, turn = face.tilt * nose * 0.22;
      line(g, ink, 0.08 * c.pen, [-0.2, y - turn], [0.2, y + turn]);
    }
    if (ry < 0.05) return shutEye(g, face, c.pen);
    if (c.shape === 'lash') for (const [x, y] of [[0.14, -0.2], [0.24, -0.1]]) line(g, ink, 0.05, [-nose * (rx * 0.7), -ry * 0.55], [-nose * (rx + x), -ry + y + 0.1]);
    g.save();
    lids(g, face, ry, nose);
    g.fillStyle = ink;
    if (c.shape === 'square') { g.beginPath(); g.roundRect(-rx, -ry, rx * 2, ry * 2, Math.min(rx, ry) * 0.35); }
    else if (c.shape === 'heart') heart(g, 0, 0, Math.min(rx, ry) * 1.25);
    else if (c.shape === 'star') poly(g, star(5, Math.min(rx, ry) * 1.4, Math.min(rx, ry) * 0.7, 0), 0.02);
    else oval(g, 0, 0, rx, ry);
    if (c.shape === 'ring') { g.lineWidth = 0.075 * c.pen; g.stroke(); } else g.fill();
    if (c.glint && c.shape !== 'ring') fill(g, c.glint, () => oval(g, -rx * 0.3, -ry * 0.4 + face.lid * ry * 0.7, rx * 0.34, Math.min(rx, ry) * 0.34));
    g.restore();
  }

  function mouth(g, face, c) {
    if (c.lips === 'none') return;
    const w = face.mouth * (c.grin ?? 1);
    const low = (face.smile + face.gape) * 1.33, high = (face.smile - face.gape * face.round) * 1.33;
    const lips = new Path2D(), isOpen = face.gape > 0.02;
    g.strokeStyle = g.fillStyle = c.ink;
    g.lineWidth = 0.075 * c.pen;
    if (c.lips === 'cat' && !face.round) {
      const deep = face.smile < 0 ? face.smile : 0.1;
      lips.moveTo(-w * 1.3, 0);
      lips.bezierCurveTo(-w * 1.2, deep * 1.33, -w * 0.1, deep * 1.33, 0, 0);
      lips.bezierCurveTo(w * 0.1, deep * 1.33, w * 1.2, deep * 1.33, w * 1.3, 0);
      if (face.gape > 0.1) { lips.moveTo(-w * 0.5, 0.08); lips.bezierCurveTo(-w * 0.5, 0.3, w * 0.5, 0.3, w * 0.5, 0.08); }
      return g.stroke(lips);
    }
    lips.moveTo(-w, 0);
    lips.bezierCurveTo(-w, high, w, high, w, 0);
    if (isOpen) {
      lips.bezierCurveTo(w, low, -w, low, -w, 0);
      lips.closePath();
      g.fill(lips);
      if (c.tongue) {
        g.save();
        g.clip(lips);
        fill(g, c.tongue, () => oval(g, 0, face.smile + face.gape * 1.1, w * 0.7, face.gape * 0.5));
        g.restore();
      }
    }
    g.stroke(lips);
    if (c.lips === 'teeth' && !face.round && face.smile > 0) {
      fill(g, isOpen ? c.teeth : c.ink, () => { g.beginPath(); g.roundRect(-0.085, high * 0.6, 0.075, 0.1, 0.02); g.roundRect(0.01, high * 0.6, 0.075, 0.1, 0.02); });
    }
  }

  // 표정
  // eye: 눈 크기, open: 뜬 정도, lid·tilt: 눈꺼풀이 내려온 정도와 기울기, curve: 감은 눈이 휘는 방향
  // mouth: 입 너비, smile: 입꼬리, gape·round: 벌린 정도와 둥근 정도, stretch: 몸이 늘어나는 정도
  const CALM = { eye: 1, open: 1, lid: 0, tilt: 0, curve: 0.1, mouth: 0.13, smile: 0.09, gape: 0, round: 0, blush: 0.75, steam: 1, stretch: 0 };
  const MOODS = {
    calm: CALM,
    alert: { ...CALM, eye: 1.2, mouth: 0.065, smile: 0, gape: 0.08, round: 1, stretch: 0.05 },
    squint: { ...CALM, lid: 0.42, mouth: 0.11, smile: 0, stretch: -0.02 },
    angry: { ...CALM, eye: 1.05, lid: 0.3, tilt: 0.5, mouth: 0.14, smile: -0.09, blush: 1, steam: 1.35, stretch: -0.03 },
    sleepy: { ...CALM, open: 0, curve: 0.13, mouth: 0.045, smile: 0, gape: 0.04, round: 1, steam: 0.7, stretch: -0.03 },
    happy: { ...CALM, open: 0, curve: -0.3, mouth: 0.18, smile: 0.02, gape: 0.21, blush: 1, stretch: 0.03 },
  };

  // 숫자로 섞인 표정을 이름 하나로 되돌린다. 글자나 네모 점처럼 중간 모양이 없는 것이 쓴다.
  function moodOf(face, open) {
    if (face.open < 0.5) return face.curve < 0 ? 'happy' : 'sleepy';
    if (open < 0.4) return 'blink';
    if (face.tilt > 0.25) return 'angry';
    if (face.lid > 0.2) return 'squint';
    return face.round > 0.5 ? 'alert' : 'calm';
  }

  const families = [], designs = {};

  function family(id, title, paper, items) {
    families.push({ id, title, paper, items: Object.entries(items).map(([name, item]) => ({ id: `${id}/${name}`, title: item.title })) });
    for (const [name, item] of Object.entries(items)) designs[`${id}/${name}`] = { ...PLAIN, paper, ...item };
  }

  class CupFace {
    constructor(canvas) {
      this.canvas = canvas;
      // WebKit은 그래픽 장치로 그리면 둥근 선 끝을 각지게 자른다. 이렇게 열면 CPU로 그려서 제대로 나온다.
      this.g = canvas.getContext('2d', { willReadFrequently: true });
      this.wear('dot/dot');
    }

    // 모르는 이름이면 첫 번째 것을 쓴다.
    wear(name) {
      this.design = Object.hasOwn(designs, name) ? designs[name] : Object.values(designs)[0];
      this.drawn = null;
    }

    // R은 몸 너비의 약 1/3(px). 캔버스는 몸이 들어갈 만큼만 잡아 그리는 양을 줄인다.
    resize(R, ratio) {
      this.R = R;
      this.w = R * 4.6;
      this.h = R * 3.5;
      this.ratio = ratio;
      this.canvas.width = Math.round(this.w * ratio);
      this.canvas.height = Math.round(this.h * ratio);
      this.canvas.style.width = `${this.w}px`;
      this.canvas.style.height = `${this.h}px`;
      this.drawn = null;
    }

    // 캔버스 안에서 눈이 놓이는 높이
    get middle() { return this.R * 2.2; }

    draw(face, open, looks) {
      // 눈에 띄게 달라진 것이 없으면 다시 그리지 않는다. (1/4픽셀 기준)
      const fine = this.R * 4;
      const now = [...Object.values(face), open, ...looks.flatMap((l) => [l.x * 0.7, l.y * 0.24])].map((v) => Math.round(v * fine)).join();
      if (now === this.drawn) return;
      this.drawn = now;

      const { g, R, ratio, design: c } = this;
      const x = (looks[0].x + looks[1].x) / 2, y = looks[0].y;
      const s = { face, open, looks, x, y, mood: moodOf(face, open), shine: (color, size) => { g.shadowColor = color; g.shadowBlur = size * R * ratio; } };
      g.setTransform(ratio, 0, 0, ratio, 0, 0);
      g.clearRect(0, 0, this.w, this.h);
      g.lineCap = g.lineJoin = 'round';
      g.save();
      // 손잡이까지 합쳐서 가운데로 보이게 조금 왼쪽에 놓는다.
      g.translate(this.w / 2 - R * c.left, this.middle);
      g.scale(R, R);
      if (c.body) fill(g, 'rgba(0,0,0,.28)', () => oval(g, 0, BOTTOM, c.wide * 0.82, 0.1));

      // 바닥을 붙인 채 보는 쪽으로 조금 기울고, 놀라면 늘어난다.
      if (!c.still) {
        g.translate(0, BOTTOM);
        g.rotate(x * 0.045);
        g.scale(1 - face.stretch * 0.5, 1 + face.stretch);
        g.translate(0, -BOTTOM);
      }
      if (c.paint) c.paint(g, s);
      else {
        if (c.from) steam(g, c.from, face, x);
        c.back?.(g, s);
        g.save();
        if (c.body) {
          fill(g, c.shade, () => c.body(g));
          g.clip();
          g.save();
          g.translate(-0.1, -0.1);
          fill(g, c.color, () => c.body(g));
          g.restore();
        }
        c.skin?.(g, s);
        if (c.view) { c.view(g); g.clip(); }
        if (c.glow) s.shine(c.glow, 0.16);
        this.features(s);
        g.restore();
        c.front?.(g, s);
      }
      g.restore();
    }

    features({ face, open, looks, x, y }) {
      const { g, design: c } = this;
      // 둥근 옆면에 그린 것처럼, 가장자리로 갈수록 좁아진다.
      const put = (at, look, height, draw) => {
        const turn = at + look.x * 0.52;
        g.save();
        if (c.flat) g.translate((c.aside ?? 0) + at + look.x * c.travel[0], c.eyes + height * c.size + look.y * c.travel[1]);
        else {
          g.translate(c.wide * Math.sin(turn), c.eyes + height * c.size + look.y * c.travel[1]);
          g.scale(Math.max(0.15, Math.cos(turn)), 1);
        }
        g.scale(c.size, c.size);
        draw();
        g.restore();
      };
      const near = c.flat ? 1 : 1.36 / c.wide;
      const eyeAt = c.gap * near, cheekAt = c.flat ? c.gap + 0.36 * c.size : 0.7 * near ** 0.5;
      [-1, 1].forEach((side, i) => {
        put(side * cheekAt, looks[i], 0.3, () => {
          if (c.blush) {
            g.globalAlpha = clamp(face.blush, 0, 1);
            fill(g, c.blush, () => oval(g, 0, 0, 0.19, 0.115));
            g.globalAlpha = 1;
          }
          c.cheek?.(g, side);
        });
        if (c.under) put(side * eyeAt, looks[i], 0, () => c.under(g, side));
      });
      if (c.nose) put(0, { x, y }, c.mouthAt - 0.12, () => c.nose(g));
      [-1, 1].forEach((side, i) => put(side * eyeAt, looks[i], 0, () => eye(g, face, open, -side, c)));
      put(0, { x, y }, c.mouthAt, () => mouth(g, face, c));
    }
  }

  CupFace.families = families;
  CupFace.moods = MOODS;
  CupFace.tools = { family, fill, oval, line, blobs, poly, star, heart, vessel, drink, lids, shutEye, clamp, TAU, INK, BOTTOM };
  global.CupFace = CupFace;
})(window);
