// 자리 비움 화면의 얼굴. 움직임은 screen.js가 정하고, 여기서는 받은 값대로 그리기만 한다.
// 생김새는 faces 폴더에 디자인별로 있고, 디자인마다 Face.family로 등록한다.
//
// 생김새 하나에 적을 수 있는 것. title은 꼭 있어야 한다. 적지 않은 것은 PLAIN의 값을 쓰거나 그리지 않는다.
//   body(g): 몸의 테두리. 있으면 color·shade(몸과 그늘의 색)도 꼭 적는다.
//   back·skin·front(g, s): 몸의 뒤, 몸 위의 무늬, 몸의 앞. s는 draw()에 적어 두었다.
//   under·cheek(g, side), nose(g): 눈 뒤, 볼, 코에 더 그리는 것. 얼굴과 같이 움직인다. side는 왼쪽이 -1, 오른쪽이 1
//   wide: 얼굴이 놓이는 둥근 옆면의 반너비. 바닥 그림자의 너비도 여기에 맞춘다.
//   flat: 둥근 옆면 대신 평평하게 움직인다. travel: 움직이는 정도 [옆, 위아래]. 옆은 flat일 때만 쓴다.
//   eyes: 눈 높이, gap: 가운데에서 눈까지, size: 얼굴 크기, mouthAt: 눈에서 입까지
//   left: 전체를 왼쪽으로 옮기는 정도, aside: flat일 때 얼굴만 옆으로 옮기는 정도
//   shape: 눈 모양(oval, square, ring, lash), tall·thin: 눈의 반높이와 반너비, brows: 눈썹, eyeInk: 눈만 다른 색
//   lips: 입 모양(smile, cat, teeth, none), grin: 입 너비의 배수, pen: 눈과 입 선 굵기의 배수
//   ink·blush·tongue·glint: 선, 볼, 혀, 눈빛의 색. 볼과 혀와 눈빛은 null이면 그리지 않는다.
//   teeth: 벌린 입에 보이는 앞니의 색. lips가 teeth이면 꼭 적는다.
//   view(g): 얼굴이 이 밖으로 나가지 않게 자르는 테두리, glow: 얼굴이 빛나는 색
//   still: 보는 쪽으로 기울거나 늘어나지 않는다.
//   paint(g, s): 위의 차례대로 그리지 않고 전부 직접 그리는 함수. 이때도 left와 still은 그대로 쓰인다.
(function () {
  'use strict';

  const { both, path, rect, fill, stroke, spot, line } = Brush;
  const INK = '#3a2117', BOTTOM = 1.12;   // 먹색, 몸이 닿는 바닥의 높이
  const PLAIN = {
    wide: 1.2, eyes: 0, size: 1, gap: 0.37, mouthAt: 0.24, travel: [0.5, 0.24], left: 0, aside: 0,
    ink: INK, blush: '#ffab94', tongue: '#f2836f', glint: '#fff', shape: 'oval', lips: 'smile', tall: 0.25, thin: 0.18, pen: 1, grin: 1,
  };

  // 표정
  // eye: 눈 크기, open: 뜬 정도, lid·tilt: 눈꺼풀이 내려온 정도와 기울기, curve: 감은 눈이 휘는 방향
  // mouth: 입 너비, smile: 입꼬리, gape·round: 벌린 정도와 둥근 정도
  // blush: 볼 색의 진하기, steam: 김의 높이, stretch: 몸이 늘어나는 정도
  // 화면에서는 값이 서서히 섞여 여기 적은 숫자에 딱 닿지 않는다. 모양을 가르는 경계는 이 숫자들과 떨어뜨려 둔다.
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

  // 눈꺼풀 아래만 남긴다. 코 쪽이 내려오면 화난 눈이 된다.
  // 다 뜬 눈까지 자르면 맨 윗줄이 흐려지고, 눈꺼풀이 보일 만큼 남았을 때 그만두면 눈이 튄다.
  function lids(g, face, ry, nose, reach = 1) {
    if (face.lid < 0.001 && Math.abs(face.tilt) < 0.001) return;
    const lid = -ry + face.lid * 2 * ry, turn = face.tilt * nose * reach;
    path(g, [-reach, lid - turn], [reach, lid + turn], [reach, reach * 2], [-reach, reach * 2]);
    g.closePath();
    g.clip();
  }

  // 눈꺼풀 아래로 보이는 둥근 눈의 테두리. 둥근 선은 눈꺼풀과 만나는 두 곳 사이만 긋고, 눈꺼풀의 곧은 선으로 닫는다.
  // lids로 가리면 눈 밖으로 번진 선과 빛까지 잘려서, 눈을 다 뜨는 순간 잘렸던 것이 한꺼번에 나타난다.
  function underLid(g, face, rx, ry, nose) {
    const lean = Math.atan(face.tilt * nose * rx / ry), from = Math.asin(Math.max(-1, (face.lid * 2 - 1) * Math.cos(lean)));
    g.beginPath();
    g.ellipse(0, 0, rx, ry, 0, lean + from, lean + Math.PI - from);
    g.closePath();
  }

  function eye(g, face, open, nose, c) {
    const rx = c.thin * face.eye, ry = c.tall * face.eye * face.open * open, ink = c.eyeInk ?? c.ink;
    if (c.brows) {
      const y = -c.tall - 0.17 - (face.eye - 1) * 0.6 + face.lid * 0.12, turn = face.tilt * nose * 0.22;
      line(g, ink, 0.08 * c.pen, [-0.2, y - turn], [0.2, y + turn]);
    }
    // 감은 눈은 어떤 모양이든 같은 곡선이다.
    if (ry < 0.05) return line(g, ink, 0.09 * c.pen, [-0.2, 0], [0, face.curve, 0.2, 0]);
    if (c.shape === 'lash') {
      for (const [x, y] of [[0.14, -0.2], [0.24, -0.1]]) line(g, ink, 0.05, [-nose * (rx * 0.7), -ry * 0.55], [-nose * (rx + x), -ry + y + 0.1]);
    }
    const outline = () => underLid(g, face, rx, ry, nose);
    if (c.shape === 'ring') return stroke(g, ink, 0.075 * c.pen, outline);
    g.save();
    if (c.shape === 'square') {
      lids(g, face, ry, nose);
      fill(g, ink, () => rect(g, -rx, -ry, rx * 2, ry * 2, Math.min(rx, ry) * 0.35));
    } else fill(g, ink, outline);
    if (c.glint) {
      g.clip();
      spot(g, c.glint, -rx * 0.3, -ry * 0.4 + face.lid * ry * 0.7, rx * 0.34, Math.min(rx, ry) * 0.34);
    }
    g.restore();
  }

  function catLips(g, face, width) {
    const deep = (face.smile < -0.02 ? face.smile : 0.1) * 1.33;
    path(g, [-width * 1.3, 0], [-width * 1.2, deep, -width * 0.1, deep, 0, 0], [width * 0.1, deep, width * 1.2, deep, width * 1.3, 0]);
    if (face.gape > 0.1) { g.moveTo(-width * 0.5, 0.08); g.bezierCurveTo(-width * 0.5, 0.3, width * 0.5, 0.3, width * 0.5, 0.08); }
  }

  // 한쪽 입꼬리에서 다른 쪽까지 잇는 입술. deep이 양수이면 아래로 휜다.
  // 굽은 선 하나로 그으면, 거의 곧을 때 WebKit이 양 끝을 가시처럼 길게 그린다. 그래서 짧은 직선으로 나눠 긋는다.
  function lip(g, from, to, deep) {
    for (let i = 1; i <= 32; i++) {
      const t = i / 32;
      g.lineTo(from + (to - from) * t * t * (3 - 2 * t), deep * 3 * t * (1 - t));
    }
  }

  function mouth(g, face, c) {
    if (c.lips === 'none') return;
    const width = face.mouth * c.grin, pen = 0.075 * c.pen, isOpen = face.gape > 0.02, isRound = face.round > 0.5;
    if (c.lips === 'cat' && !isRound) return stroke(g, c.ink, pen, () => catLips(g, face, width));

    const high = (face.smile - face.gape * face.round) * 1.33, low = (face.smile + face.gape) * 1.33;
    const lips = () => {
      path(g, [-width, 0]);
      lip(g, -width, width, high);
      if (isOpen) { lip(g, width, -width, low); g.closePath(); }
    };
    if (isOpen) {
      fill(g, c.ink, lips);
      if (c.tongue) {
        g.save();
        g.clip();
        spot(g, c.tongue, 0, face.smile + face.gape * 1.1, width * 0.7, face.gape * 0.5);
        g.restore();
      }
    }
    stroke(g, c.ink, pen, lips);
    if (c.lips === 'teeth' && !isRound && face.smile > -0.02) {
      fill(g, face.gape > 0.1 ? c.teeth : c.ink, () => {
        g.beginPath();
        for (const x of [-0.085, 0.01]) g.roundRect(x, high * 0.6, 0.075, 0.1, 0.02);
      });
    }
  }

  const families = [], characters = new Map();

  class Face {
    // 디자인 하나를 등록한다. paper는 화면의 바탕색이다.
    static family(id, title, paper, items) {
      const entries = Object.entries(items);
      families.push({ id, title, paper, items: entries.map(([name, item]) => ({ id: `${id}/${name}`, title: item.title })) });
      for (const [name, item] of entries) characters.set(`${id}/${name}`, { ...PLAIN, paper, ...item });
    }

    constructor(canvas) {
      this.canvas = canvas;
      // WebKit은 그래픽 장치로 그리면 둥근 선 끝을 각지게 자른다. 이렇게 열면 CPU로 그려서 제대로 나온다(macOS 15부터).
      this.g = canvas.getContext('2d', { willReadFrequently: true });
      this.wear();
    }

    // 이름이 없거나 모르는 이름이면 첫 번째 것을 쓴다.
    wear(name) {
      this.character = characters.get(name) ?? characters.values().next().value;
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

    // face는 표정, open은 깜박임(1이면 뜬 것), looks는 왼쪽 눈과 오른쪽 눈이 보는 곳
    draw(face, open, looks) {
      // 눈에 띄게 달라진 것이 없으면 다시 그리지 않는다. (1/4픽셀 기준)
      const fine = this.R * 4;
      const now = [...Object.values(face), open, ...looks.flatMap((l) => [l.x * 0.7, l.y * 0.24])].map((v) => Math.round(v * fine)).join();
      if (now === this.drawn) return;
      this.drawn = now;

      const { g, R, ratio, character: c } = this;
      const x = (looks[0].x + looks[1].x) / 2, y = looks[0].y;
      // 생김새의 함수에 넘기는 것. x·y는 두 눈이 보는 곳의 가운데이고, shine은 그다음에 그리는 것을 빛나게 한다.
      const s = {
        face, open, looks, x, y, mood: moodOf(face, open),
        shine: (color, size) => { g.shadowColor = color; g.shadowBlur = size * R * ratio; },
      };
      g.setTransform(ratio, 0, 0, ratio, 0, 0);
      g.clearRect(0, 0, this.w, this.h);
      g.lineCap = g.lineJoin = 'round';
      g.save();
      g.translate(this.w / 2 - R * c.left, this.middle);
      g.scale(R, R);
      if (c.body) spot(g, 'rgba(0,0,0,.28)', 0, BOTTOM, c.wide * 0.82, 0.1);
      // 바닥을 붙인 채 보는 쪽으로 조금 기울고, 놀라면 늘어난다.
      if (!c.still) {
        g.translate(0, BOTTOM);
        g.rotate(x * 0.045);
        g.scale(1 - face.stretch * 0.5, 1 + face.stretch);
        g.translate(0, -BOTTOM);
      }
      if (c.paint) c.paint(g, s); else this.paint(s);
      g.restore();
    }

    // 뒤에서 앞으로 차례로 그린다.
    paint(s) {
      const { g, character: c } = this;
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

    features({ face, open, looks, x, y }) {
      const { g, character: c } = this;
      const put = (at, look, height, draw) => {
        const turn = at + look.x * 0.52, level = c.eyes + height * c.size + look.y * c.travel[1];
        g.save();
        if (c.flat) g.translate(c.aside + at + look.x * c.travel[0], level);
        else {
          // 둥근 옆면에 그린 것처럼, 가장자리로 갈수록 좁아진다.
          g.translate(c.wide * Math.sin(turn), level);
          g.scale(Math.max(0.15, Math.cos(turn)), 1);
        }
        g.scale(c.size, c.size);
        draw();
        g.restore();
      };
      // gap은 반너비가 1.36인 몸에 맞춘 값이다. 몸이 좁으면 그만큼 각도를 넓혀야 눈 사이가 비슷하게 보인다.
      const spread = c.flat ? 1 : 1.36 / c.wide;
      const eyeAt = c.gap * spread, cheekAt = c.flat ? c.gap + 0.36 * c.size : 0.7 * spread ** 0.5;
      const lookOf = (side) => looks[side < 0 ? 0 : 1];
      both((side) => {
        put(side * cheekAt, lookOf(side), 0.3, () => {
          if (c.blush) {
            g.globalAlpha = face.blush;
            spot(g, c.blush, 0, 0, 0.19, 0.115);
            g.globalAlpha = 1;
          }
          c.cheek?.(g, side);
        });
        if (c.under) put(side * eyeAt, lookOf(side), 0, () => c.under(g, side));
      });
      if (c.nose) put(0, { x, y }, c.mouthAt - 0.12, () => c.nose(g));
      both((side) => put(side * eyeAt, lookOf(side), 0, () => eye(g, face, open, -side, c)));
      put(0, { x, y }, c.mouthAt, () => mouth(g, face, c));
    }
  }

  Object.assign(Face, { families, moods: MOODS, lids, INK, BOTTOM });
  window.Face = Face;
})();
