// 글자 표정: 글자만으로 만든 얼굴
(function () {
  'use strict';

  // ‿는 Menlo에 없다. Courier를 적어 두지 않으면 실제 화면과 설정 창의 작은 그림에 서로 다른 글꼴로 나온다.
  const FONT = 'Menlo, Consolas, "DejaVu Sans Mono", Courier, monospace';

  // 표정별 글자. 눈이 두 글자면 왼쪽, 오른쪽에 하나씩 쓴다.
  const EYES = { calm: '•', alert: 'O', squint: '¬', blink: '-', sleepy: '-', happy: '^', angry: '><' };
  const MOUTHS = { calm: '‿', alert: 'o', squint: '_', blink: '‿', sleepy: '.', happy: '▽', angry: '~' };
  const always = (text) => Object.fromEntries(Object.keys(EYES).map((mood) => [mood, text]));

  // 글자를 (x, y)에 가운데로 맞춰 쓴다. macOS 26은 ಠ에 textAlign을 적용하지 않아서 폭을 재어 맞춘다.
  function write(g, text, x, y, size) {
    g.save();
    g.translate(x, y);
    g.scale(size / 100, size / 100);
    g.font = `700 100px ${FONT}`;
    g.fillText(text, -g.measureText(text).width / 2, 0);
    g.restore();
  }

  function paint(g, s) {
    const dx = s.x * 0.17, dy = s.y * 0.16, y = -0.3;
    const [left, right = left] = this.eyes[s.mood];
    g.textBaseline = 'middle';
    g.fillStyle = this.color;
    if (this.turned) { g.translate(0, y); g.rotate(Math.PI / 2); g.translate(0, -y); }
    for (const [text, x, down = 0, size = 1.7] of this.frame) write(g, text, x, y + down, size);
    write(g, left, dx - this.gap, y + dy, this.big);
    write(g, right, dx + this.gap, y + dy, this.big);
    write(g, this.mouths[s.mood], dx * 1.1, y + dy + this.drop, this.lip);
  }

  // frame: 얼굴을 둘러싼 글자 [글자, x, 아래로 내리는 정도, 크기]. eyes·mouths에는 다르게 쓸 표정만 적는다.
  // gap: 가운데에서 눈까지, big: 눈 크기, lip: 입 크기, drop: 눈에서 입까지, turned: 옆으로 눕힌다
  const make = (title, color, frame, { eyes, mouths, ...more } = {}) => ({
    title, color, frame, paint, eyes: { ...EYES, ...eyes }, mouths: { ...MOUTHS, ...mouths },
    gap: 0.62, big: 1.1, lip: 1, drop: 0.12, ...more,
  });
  const pair = (left, right, x, ...rest) => [[left, -x, ...rest], [right, x, ...rest]];

  Face.family('text', '글자 표정', '#0c0f0d', {
    paren: make('괄호', '#f2f2f2', pair('(', ')', 1.42)),
    bear: make('곰', '#ffcf9e', [...pair('(', ')', 1.3), ...pair('°', '°', 1.12, -0.72, 1.5)], {
      mouths: { ...always('ᴥ'), alert: 'o' },
    }),
    robot: make('로봇', '#7df0ff', pair('[', ']', 1.4), {
      eyes: { calm: '■', alert: '□', squint: '▬', angry: '◣◢' },
      mouths: { calm: '_', blink: '_', sleepy: '_', happy: '‿' },
      big: 0.95,
    }),
    cat: make('고양이', '#ffd1e0', [...pair('(', ')', 1.3), ...pair('=', '=', 1.86, 0.06, 0.8)], {
      eyes: { calm: '°' },
      mouths: { calm: 'ω', blink: 'ω', sleepy: 'ω', happy: 'ω', squint: 'ω' },
      gap: 0.6, lip: 0.8,
    }),
    brace: make('중괄호', '#c9b8ff', pair('{', '}', 1.55), { eyes: { calm: '◕', alert: '◉' }, big: 1 }),
    cheer: make('만세', '#ffe27a', [...pair('(', ')', 1.16), ...pair('\\', '/', 1.84, -0.24, 1.1)], {
      eyes: { calm: '^' }, mouths: { calm: 'o', blink: 'o', happy: 'O' }, gap: 0.55, lip: 0.7,
    }),
    // 눈과 입을 한 줄로 쓰고 눕힌다.
    side: make('옆으로 누움', '#f2f2f2', [], {
      eyes: always(' '),
      mouths: { calm: ':-)', alert: ':-O', squint: ':-|', blink: '|-)', sleepy: '|-o', happy: ':-D', angry: '>:(' },
      turned: true, gap: 0, lip: 1.45, drop: 0,
    }),
    shades: make('선글라스', '#9dffb0', [...pair('(', ')', 1.4), ['▬', 0, -0.16, 0.7]], {
      eyes: always('■'), gap: 0.58, big: 1.15, lip: 0.8, drop: 0.5,
    }),
    judge: make('못마땅', '#ffb09c', [], {
      eyes: { calm: 'ಠ', alert: 'ಠ', squint: 'ಠ', angry: 'ಠ' },
      mouths: { calm: '_', blink: '_', happy: '‿' },
      gap: 0.9, big: 1.5, lip: 1.3,
    }),
    stone: make('바둑알', '#ffffff', pair('<', '>', 1.55, 0, 1.4), {
      eyes: { calm: '●', alert: '◎', squint: '◒', angry: '◣◢' }, mouths: { calm: 'ᴗ', blink: 'ᴗ' }, gap: 0.7,
    }),
  });
})();
