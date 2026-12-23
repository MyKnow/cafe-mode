// 커피잔 얼굴을 그린다. 위에서 내려다본 잔 받침이 흰자, 커피가 눈동자, 티스푼이 눈썹이다.
// 움직임은 screen.js가 정하고, 여기서는 받은 값대로 그리기만 한다.
// 배터리를 아끼려고 받침·잔·스푼은 크기가 바뀔 때만 한 번 그려 두고, 매번 그 그림을 옮겨 놓는다.
(function (global) {
  'use strict';

  const TAU = Math.PI * 2;
  const COBALT = '#2f4f9e';
  const lerp = (a, b, t) => a + (b - a) * t;
  const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
  const disc = (g, x, y, r) => { g.beginPath(); g.arc(x, y, r, 0, TAU); };

  function random(seed) {
    return () => {
      seed = (seed + 0x6d2b79f5) | 0;
      let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }

  // 가운데가 (0, 0)인 정사각형 그림을 한 장 만들어 두고, 부르면 그 자리에 찍는 함수를 돌려준다.
  function sprite(half, ratio, draw) {
    const c = document.createElement('canvas');
    c.width = c.height = Math.ceil(half * 2 * ratio);
    const g = c.getContext('2d');
    g.scale(c.width / (half * 2), c.height / (half * 2));
    g.translate(half, half);
    draw(g);
    return (to) => to.drawImage(c, -half, -half, half * 2, half * 2);
  }

  function saucer(g, R) {
    const plate = g.createRadialGradient(-R * 0.2, -R * 0.28, R * 0.05, 0, 0, R);
    plate.addColorStop(0, '#fffdf8');
    plate.addColorStop(0.62, '#f3ece0');
    plate.addColorStop(0.9, '#e0d5c4');
    plate.addColorStop(1, '#c2b49f');
    g.fillStyle = plate;
    disc(g, 0, 0, R);
    g.fill();
    g.strokeStyle = COBALT;
    g.lineWidth = R * 0.024;
    disc(g, 0, 0, R * 0.925);
    g.stroke();
    // 잔이 놓이는 얕은 홈
    g.lineWidth = R * 0.013;
    g.strokeStyle = 'rgba(104,82,58,.17)';
    disc(g, 0, 0, R * 0.68);
    g.stroke();
    g.strokeStyle = 'rgba(255,255,255,.7)';
    disc(g, 0, 0, R * 0.693);
    g.stroke();
  }

  // 커피 표면. 크레마 줄기가 홍채 결처럼 보인다.
  function coffee(g, r, seed) {
    const rand = random(seed);
    const base = g.createRadialGradient(0, 0, 0, 0, 0, r);
    base.addColorStop(0, '#26110a');
    base.addColorStop(0.42, '#432110');
    base.addColorStop(0.78, '#70401f');
    base.addColorStop(0.92, '#a96f39');
    base.addColorStop(1, '#d09a5c');
    g.fillStyle = base;
    disc(g, 0, 0, r);
    g.fill();
    g.lineCap = 'round';
    for (let i = 0; i < 110; i++) {
      const a = (i / 110) * TAU + (rand() - 0.5) * 0.06;
      const from = r * (0.44 + rand() * 0.1);
      const to = r * (0.7 + rand() * 0.22);
      const bend = a + (rand() - 0.5) * 0.14;
      const mid = (from + to) / 2;
      g.strokeStyle = `rgba(232,178,112,${(0.1 + rand() * 0.26).toFixed(3)})`;
      g.lineWidth = r * (0.008 + rand() * 0.02);
      g.beginPath();
      g.moveTo(Math.cos(a) * from, Math.sin(a) * from);
      g.quadraticCurveTo(Math.cos(bend) * mid, Math.sin(bend) * mid, Math.cos(a) * to, Math.sin(a) * to);
      g.stroke();
    }
  }

  // 손잡이는 두 잔 모두 바깥쪽 아래로 둔다.
  function cup(g, R, nose, seed) {
    const shadow = g.createRadialGradient(0, R * 0.07, R * 0.5, 0, R * 0.07, R * 0.74);
    shadow.addColorStop(0, 'rgba(48,32,18,.42)');
    shadow.addColorStop(1, 'rgba(48,32,18,0)');
    g.fillStyle = shadow;
    disc(g, 0, R * 0.07, R * 0.74);
    g.fill();

    g.save();
    g.rotate(nose > 0 ? Math.PI - 0.55 : 0.55);
    for (const [width, color] of [[0.15, 'rgba(70,50,32,.16)'], [0.122, 'rgba(70,50,32,.3)'], [0.1, '#eee6d9'], [0.03, 'rgba(255,255,255,.75)']]) {
      g.lineWidth = R * width;
      g.strokeStyle = color;
      g.beginPath();
      g.ellipse(R * 0.6, 0, R * 0.17, R * 0.115, 0, 0, TAU);
      g.stroke();
    }
    g.restore();

    const wall = g.createLinearGradient(-R * 0.4, -R * 0.45, R * 0.4, R * 0.45);
    wall.addColorStop(0, '#ffffff');
    wall.addColorStop(1, '#d8ccba');
    g.fillStyle = wall;
    disc(g, 0, 0, R * 0.56);
    g.fill();
    const inner = g.createLinearGradient(-R * 0.4, -R * 0.4, R * 0.4, R * 0.4);
    inner.addColorStop(0, '#b3a48f');
    inner.addColorStop(1, '#f4ede1');
    g.fillStyle = inner;
    disc(g, 0, 0, R * 0.5);
    g.fill();
    coffee(g, R * 0.455, seed);
  }

  function pupil(g, r) {
    const hole = g.createRadialGradient(0, 0, 0, 0, 0, r);
    hole.addColorStop(0, '#060302');
    hole.addColorStop(0.68, '#0b0503');
    hole.addColorStop(0.84, 'rgba(11,5,3,.95)');
    hole.addColorStop(1, 'rgba(11,5,3,0)');
    g.fillStyle = hole;
    disc(g, 0, 0, r);
    g.fill();
  }

  // 천장 조명이 커피에 비친 빛
  function glint(g, R) {
    g.fillStyle = 'rgba(255,252,244,.94)';
    g.beginPath();
    g.ellipse(-R * 0.165, -R * 0.175, R * 0.088, R * 0.06, -0.7, 0, TAU);
    g.fill();
    g.fillStyle = 'rgba(255,240,216,.34)';
    disc(g, R * 0.15, R * 0.17, R * 0.034);
    g.fill();
  }

  function spoon(g, R) {
    g.shadowColor = 'rgba(0,0,0,.6)';
    g.shadowBlur = R * 0.12;
    g.shadowOffsetY = R * 0.07;
    const steel = g.createLinearGradient(0, -R * 0.13, 0, R * 0.13);
    steel.addColorStop(0, '#f7f8f7');
    steel.addColorStop(0.45, '#bfc5c6');
    steel.addColorStop(1, '#7d8587');
    g.fillStyle = steel;
    g.beginPath();
    g.moveTo(-R * 0.8, -R * 0.052);
    g.quadraticCurveTo(-R * 0.88, 0, -R * 0.8, R * 0.052);
    g.lineTo(R * 0.34, R * 0.026);
    g.bezierCurveTo(R * 0.44, R * 0.05, R * 0.48, R * 0.132, R * 0.66, R * 0.132);
    g.bezierCurveTo(R * 0.88, R * 0.132, R * 0.9, -R * 0.132, R * 0.66, -R * 0.132);
    g.bezierCurveTo(R * 0.48, -R * 0.132, R * 0.44, -R * 0.05, R * 0.34, -R * 0.026);
    g.closePath();
    g.fill();
    g.shadowColor = 'transparent';
    g.fillStyle = 'rgba(70,76,78,.42)';
    g.beginPath();
    g.ellipse(R * 0.67, R * 0.004, R * 0.125, R * 0.086, 0, 0, TAU);
    g.fill();
    g.fillStyle = 'rgba(255,255,255,.72)';
    g.beginPath();
    g.ellipse(R * 0.63, -R * 0.045, R * 0.05, R * 0.017, 0.1, 0, TAU);
    g.fill();
  }

  // 눈이 열린 모양. 위아래 눈꺼풀을 따로 움직여 표정을 만든다. nose는 코가 있는 방향이다.
  function opening(face, open, nose) {
    const top = [], bottom = [], shut = [];
    // 양 끝으로 갈수록 촘촘하게 찍어야 둥근 가장자리가 각져 보이지 않는다.
    for (let i = 0; i <= 48; i++) {
      const t = -Math.cos((i / 48) * Math.PI);
      const arc = Math.sqrt(Math.max(0, 1 - t * t));
      const line = face.curve * (1 - t * t);
      const low = lerp(line, arc, face.bottom * open);
      const high = lerp(line, -arc, face.top * open) + face.tilt * t * nose * open * arc;
      top.push([t, clamp(high, -arc, low)]);
      bottom.push([t, low]);
      shut.push([t, line]);
    }
    return { top, bottom: bottom.reverse(), shut };
  }

  function trace(g, points, R, join) {
    points.forEach(([x, y], i) => (i || join ? g.lineTo(x * R, y * R) : g.moveTo(x * R, y * R)));
  }

  class CupFace {
    constructor(canvas) {
      this.canvas = canvas;
      this.g = canvas.getContext('2d');
    }

    // R은 눈 하나의 반지름(px). 캔버스는 얼굴이 들어갈 만큼만 잡아 그리는 양을 줄인다.
    resize(R, ratio) {
      this.R = R;
      this.w = R * 5.3;
      this.h = R * 3.7;
      this.ratio = ratio;
      this.canvas.width = Math.round(this.w * ratio);
      this.canvas.height = Math.round(this.h * ratio);
      this.canvas.style.width = `${this.w}px`;
      this.canvas.style.height = `${this.h}px`;
      this.saucer = sprite(R * 1.01, ratio, (g) => saucer(g, R));
      this.cups = [1, -1].map((nose, i) => sprite(R * 0.86, ratio, (g) => cup(g, R, nose, i ? 29 : 11)));
      this.pupil = sprite(R * 0.25, ratio, (g) => pupil(g, R * 0.242));
      this.glint = sprite(R * 0.28, ratio, (g) => glint(g, R));
      this.spoon = sprite(R * 1.05, ratio, (g) => spoon(g, R));
      this.drawn = null;
    }

    // 캔버스 안에서 두 눈 사이 가운데가 놓이는 높이
    get middle() { return this.R * 2.25; }

    draw(face, open, looks) {
      // 눈에 띄게 달라진 것이 없으면 다시 그리지 않는다. (1/4픽셀 기준)
      const fine = this.R * 4;
      const now = [...Object.values(face), open, ...looks.flatMap((l) => [l.x * 0.37, l.y * 0.35])].map((v) => Math.round(v * fine)).join();
      if (now === this.drawn) return;
      this.drawn = now;

      const { g, R, ratio } = this;
      g.setTransform(ratio, 0, 0, ratio, 0, 0);
      g.clearRect(0, 0, this.w, this.h);
      [-1, 1].forEach((side, i) => {
        g.save();
        g.translate(this.w / 2 + side * R * 1.24, this.middle);
        this.eye(-side, face, open, looks[i], this.cups[i]);
        g.translate(0, -R * (1.36 + 0.2 * face.brow));
        g.scale(side, 1);
        g.rotate(-face.browTilt);
        this.spoon(g);
        g.restore();
      });
    }

    eye(nose, face, open, look, cupSprite) {
      const { g, R } = this;
      const lids = opening(face, open, nose);
      const wide = Math.max(face.top, face.bottom) * open;
      if (wide > 0.03) {
        g.save();
        g.beginPath();
        trace(g, lids.top, R, false);
        trace(g, lids.bottom, R, true);
        g.closePath();
        g.clip();
        this.saucer(g);

        g.save();
        const reach = Math.min(1, Math.hypot(look.x, look.y));
        const angle = Math.atan2(look.y, look.x);
        g.translate(look.x * R * 0.37, look.y * R * 0.35);
        g.rotate(angle);
        g.scale(1 - 0.13 * reach * reach, 1);
        g.rotate(-angle);
        cupSprite(g);
        g.save();
        g.scale(face.pupil, face.pupil);
        this.pupil(g);
        g.restore();
        this.glint(g);
        g.restore();

        // 눈꺼풀이 드리우는 그늘
        g.strokeStyle = `rgba(38,24,14,${(0.34 * (1 - face.top * open) + 0.06).toFixed(3)})`;
        g.lineWidth = R * 0.16;
        g.beginPath();
        trace(g, lids.top, R, false);
        g.stroke();
        g.restore();
      }
      const line = clamp((0.2 - wide) / 0.16, 0, 1);
      if (line > 0) {
        g.globalAlpha = line;
        g.strokeStyle = '#efe6d8';
        g.lineWidth = R * 0.085;
        g.lineCap = g.lineJoin = 'round';
        g.beginPath();
        trace(g, lids.shut.map(([a, b]) => [a * 0.86, b]), R, false);
        g.stroke();
        g.globalAlpha = 1;
      }
    }
  }

  global.CupFace = CupFace;
})(window);
