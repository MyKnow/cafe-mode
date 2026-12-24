// 글자 표정: 글자만으로 만든 얼굴
(function () {
  'use strict';

  const { family } = CupFace.tools;
  const FONT = 'Menlo, Consolas, "DejaVu Sans Mono", monospace';

  // frame: [왼쪽, 오른쪽] 글자, eyes·mouths: 표정별로 바꿀 글자. 눈이 두 글자면 왼쪽·오른쪽이 다르다.
  const EYES = { calm: '•', alert: 'O', squint: '¬', blink: '-', sleepy: '-', happy: '^', angry: '><' };
  const MOUTHS = { calm: '‿', alert: 'o', squint: '_', blink: '‿', sleepy: '.', happy: '▽', angry: '~' };

  function write(g, text, x, y, size) {
    g.save();
    g.translate(x, y);
    g.scale(size / 100, size / 100);
    g.font = `700 100px ${FONT}`;
    g.fillText(text, 0, 0);
    g.restore();
  }

  function paint(g, s) {
    const eyes = { ...EYES, ...this.eyes }[s.mood], mouths = { ...MOUTHS, ...this.mouths }[s.mood];
    const dx = s.x * 0.17, dy = s.y * 0.16, gap = this.apart ?? 0.62, y = -0.3;
    g.textAlign = 'center';
    g.textBaseline = 'middle';
    g.fillStyle = this.color;
    if (this.turned) { g.translate(0, y); g.rotate(Math.PI / 2); g.translate(0, -y); }
    this.frame?.forEach(([text, x, up = 0, size = 1.7]) => write(g, text, x, y + up, size));
    // 두 눈의 글자가 다를 때는 왼쪽, 오른쪽에 하나씩 쓴다.
    const [left, right = left] = eyes;
    write(g, left, -gap + dx, y + dy, this.big ?? 1.1);
    write(g, right, gap + dx, y + dy, this.big ?? 1.1);
    write(g, mouths, dx * 1.1, y + dy + (this.drop ?? 0.12), this.lip ?? 1);
  }

  const make = (title, color, frame, more) => ({ title, color, frame, paint, ...more });
  const side = (left, right, x, up, size) => [[left, -x, up, size], [right, x, up, size]];

  family('text', '글자 표정', '#0c0f0d', {
    paren: make('괄호', '#f2f2f2', side('(', ')', 1.42)),
    bear: make('곰', '#ffcf9e', [...side('(', ')', 1.3), ...side('°', '°', 1.12, -0.72, 1.5)], { mouths: { calm: 'ᴥ', blink: 'ᴥ', sleepy: 'ᴥ', happy: 'ᴥ', squint: 'ᴥ', angry: 'ᴥ' } }),
    robot: make('로봇', '#7df0ff', side('[', ']', 1.4), { eyes: { calm: '■', alert: '□', squint: '▬', angry: '◣◢' }, mouths: { calm: '_', blink: '_', sleepy: '_', happy: '‿' }, big: 0.95 }),
    cat: make('고양이', '#ffd1e0', [...side('(', ')', 1.3), ...side('=', '=', 1.86, 0.06, 0.8)], { eyes: { calm: '°', blink: '-' }, mouths: { calm: 'ω', blink: 'ω', sleepy: 'ω', happy: 'ω', squint: 'ω' }, apart: 0.6, lip: 0.8 }),
    brace: make('중괄호', '#c9b8ff', side('{', '}', 1.55), { eyes: { calm: '◕', alert: '◉' }, big: 1 }),
    cheer: make('만세', '#ffe27a', [...side('(', ')', 1.16), ['\\', -1.84, -0.24, 1.1], ['/', 1.84, -0.24, 1.1]], { eyes: { calm: '^' }, mouths: { calm: 'o', blink: 'o', happy: 'O' }, apart: 0.55, lip: 0.7 }),
    side: make('옆으로 누움', '#f2f2f2', null, { turned: true, apart: 0, eyes: { calm: ' ', alert: ' ', squint: ' ', blink: ' ', sleepy: ' ', happy: ' ', angry: ' ' }, mouths: { calm: ':-)', alert: ':-O', squint: ':-|', blink: '|-)', sleepy: '|-o', happy: ':-D', angry: '>:(' }, lip: 1.45, drop: 0 }),
    shades: make('선글라스', '#9dffb0', [...side('(', ')', 1.4), ['▬', 0, -0.16, 0.7]], { eyes: { calm: '■', alert: '■', squint: '■', blink: '■', sleepy: '■', happy: '■', angry: '■' }, big: 1.15, apart: 0.58, drop: 0.5, mouths: { calm: '‿', happy: '▽' }, lip: 0.8 }),
    judge: make('못마땅', '#ffb09c', null, { eyes: { calm: 'ಠ', alert: 'ಠ', squint: 'ಠ', blink: '-', angry: 'ಠ' }, mouths: { calm: '_', blink: '_', happy: '‿' }, big: 1.5, apart: 0.9, lip: 1.3 }),
    stone: make('바둑알', '#ffffff', side('<', '>', 1.55, 0, 1.4), { eyes: { calm: '●', alert: '◎', squint: '◒', angry: '◣◢' }, mouths: { calm: 'ᴗ', blink: 'ᴗ' }, apart: 0.7 }),
  });
})();
