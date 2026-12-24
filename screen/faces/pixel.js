// 픽셀: 옛날 게임처럼 네모 점으로만 그린다. 움직임도 한 칸씩 뚝뚝 끊어진다
(function () {
  'use strict';

  const { family } = CupFace.tools;
  const U = 0.178;

  // 왼쪽 절반(8칸)만 적으면 오른쪽은 거울처럼 채운다. 더 길게 적은 줄은 그대로 그린다. 글자는 colors의 색 이름이다.
  function paint(g, s) {
    const rows = this.half.length, top = 1.12 - rows * U;
    const put = (x, y, w, h, color) => { g.fillStyle = color; g.fillRect(x * U - 0.012, top + y * U - 0.012, w * U + 0.024, h * U + 0.024); };
    const hop = s.mood === 'alert' ? -1 : 0;
    this.half.forEach((row, y) => [...row].forEach((c, x) => {
      if (c === '.') return;
      const color = this.colors[c];
      put(x - 8, y + hop, 1, 1, color);
      if (row.length === 8) put(7 - x, y + hop, 1, 1, this.colors[c + '2'] ?? color);
    }));
    const dx = Math.round(s.x * (this.room ?? 2)), dy = Math.round(s.y) + hop + this.at, ink = this.ink ?? '#22172b', gap = this.apart ?? 3;
    const EYES = {
      calm: [[0, 0, 2, 3]], alert: [[0, -1, 2, 4]], squint: [[0, 1, 2, 1], [-0.5, 0, 3, 1]], blink: [[-0.5, 1, 3, 1]], sleepy: [[-0.5, 1, 3, 1]],
      happy: [[-1, 1, 1, 1], [0, 0, 2, 1], [2, 1, 1, 1]], angry: [[0, 1, 2, 2]],
    };
    for (const side of [-1, 1]) {
      const left = (side < 0 ? -gap - 1 : gap - 1) + dx;
      for (const [x, y, w, h] of EYES[s.mood]) put(left + x, dy + y, w, h, ink);
      if (s.mood === 'calm' || s.mood === 'alert') put(left, dy + (s.mood === 'alert' ? -1 : 0), 1, 1, this.glint ?? '#fff');
      if (s.mood === 'angry') { put(left + (side < 0 ? -1 : 1), dy - 1, 2, 1, ink); put(left + (side < 0 ? 1 : -1), dy, 2, 1, ink); }
      if (this.blush) put(left + (side < 0 ? -2 : 2), dy + 3, 2, 1, this.blush);
    }
    const MOUTHS = {
      calm: [[-2, 0, 1, 1], [-1, 1, 2, 1], [1, 0, 1, 1]], alert: [[-1, 0, 2, 2]], squint: [[-2, 1, 4, 1]], blink: [[-2, 0, 1, 1], [-1, 1, 2, 1], [1, 0, 1, 1]],
      sleepy: [[-1, 1, 2, 1]], happy: [[-2, 0, 4, 1], [-1, 1, 2, 1]], angry: [[-1, 0, 2, 1], [-2, 1, 1, 1], [1, 1, 1, 1]],
    };
    for (const [x, y, w, h] of MOUTHS[s.mood]) put(dx + x, dy + 4 + y, w, h, ink);
  }

  const make = (title, colors, half, more) => ({ title, colors, half, paint, still: true, at: 6, ...more });

  family('pixel', '픽셀', '#0d1020', {
    ghost: make('유령', { a: '#f2f0ff', a2: '#d9d4f5' }, ['.....aaa', '...aaaaa', '..aaaaaa', '..aaaaaa', '.aaaaaaa', '.aaaaaaa', '.aaaaaaa', '.aaaaaaa', '.aaaaaaa', '.aaaaaaa', '.aaaaaaa', '.aaaaaaa', '.aaaaaaa', '.aa.aaa.', '.a...a..'], { at: 5, blush: '#ffb3c7' }),
    slime: make('슬라임', { a: '#6be07f', b: '#46b85e', w: '#d8ffd9' }, ['.......a', '.......a', '......aa', '.....aaa', '....aaaa', '...awwaa', '..awwaaa', '..awaaaa', '.aaaaaaa', '.aaaaaaa', 'aaaaaaaa', 'aaaaaaaa', 'aaaaaaaa', '.bbbbbbb'], { at: 7 }),
    cat: make('고양이', { a: '#ffb45e', b: '#e08e36', p: '#ff9d9d' }, ['.aa.....', '.apa....', '.appa...', '.aaaaaaa', 'aaaaaabb', 'aaaaaaaa', 'aaaaaaaa', 'aaaaaaaa', 'bbaaaaaa', 'aaaaaaaa', 'bbaaaaaa', 'aaaaaaaa', '.aaaaaaa', '..aaaaaa']),
    robot: make('로봇', { a: '#a9b8cc', b: '#6f7f97', r: '#ff6464', d: '#1b2436' }, ['.......r', '.......b', '.......b', '..aaaaaa', '.aaaaaaa', '.adddddd', 'badddddd', 'badddddd', 'badddddd', 'badddddd', '.adddddd', '.aaaaaaa', '..aaaaaa', '...bbb..'], { at: 5, ink: '#6ff2ff', blush: null }),
    frog: make('개구리', { a: '#79cf5a', b: '#529e3b', c: '#e6f7c5' }, ['..aaaa..', '.aaaaaa.', '.aaaaaaa', '.aaaaaaa', 'aaaaaaaa', 'aaaaaaaa', 'aaaaaaaa', 'aaaaaaaa', 'aaaaaaaa', 'aaaccccc', '.aaccccc', '..aaaaaa', '.bbb....'], { at: 2, room: 1, apart: 4, blush: '#ff9f8a' }),
    mushroom: make('버섯', { r: '#f05252', w: '#fff3ec', s: '#ffe3bf', t: '#e8c394' }, ['....rrrr', '..rrrrww', '.rrwwrww', '.rrwwrrr', 'rrrrrrrr', 'rrrrrrrr', 'rrrrrrrr', '..ssssss', '..ssssss', '..ssssss', '..ssssss', '..ssssss', '..ssssss', '...ttttt'], { at: 7, room: 1, blush: '#ffa99a' }),
    alien: make('외계인', { a: '#b06cff', b: '#8544d6' }, ['..a.....', '...a....', '...aaaaa', '..aaaaaa', '.aaaaaaa', 'aaaaaaaa', 'aaaaaaaa', 'aaaaaaaa', 'aaaaaaaa', 'aaaaaaaa', 'a.aaaaaa', 'a.b....b', '...bb...'], { at: 4 }),
    chick: make('병아리', { a: '#ffe15c', b: '#f2b632', o: '#ff8b34' }, ['.......b', '......b.', '....aaaa', '...aaaaa', '..aaaaaa', '.aaaaaaa', '.aaaaaaa', '.aaaaaaa', 'baaaaaaa', 'bbaaaaaa', 'bbaaaaaa', '.aaaaaaa', '..aaaaaa', '....oo..'], { at: 5, blush: '#ffae6b' }),
    pumpkin: make('호박', { a: '#ff9436', b: '#dd6f1c', g: '#5fa84a' }, ['......gg', '......gg', '...aabaa', '..abaaba', '.abaaaba', 'abaaabaa', 'abaaabaa', 'abaaabaa', 'abaaabaa', 'abaaabaa', 'abaaabaa', '.abaaaba', '..abaaba', '...aabaa'], { blush: null, ink: '#3a1608', glint: '#ffe15c' }),
    cup: make('커피잔', { a: '#fff2dd', b: '#dcc3a0', c: '#7a4726', s: '#8f8a92' }, ['.....s....s.....', '......s....s....', '.....s....s.....', '................', '.aaaaaaa', '.acccccc', '.aaaaaaaaaaaaaabbb', '.aaaaaaaaaaaaaa..b', '.aaaaaaaaaaaaaa..b', '.aaaaaaaaaaaaaa..b', '.aaaaaaaaaaaaaabbb', '.aaaaaaa', '..aaaaaa', '...bbbbb'], { at: 7, left: 0.15, blush: '#ffab94' }),
  });
})();
