// 픽셀: 옛날 게임처럼 네모 점으로만 그린다. 움직임도 한 칸씩 뚝뚝 끊어진다
(function () {
  'use strict';

  const { both } = Brush;
  const DOT = 0.178;   // 점 하나의 크기

  // 표정마다 칠할 네모 [x, y, 너비, 높이]. 단위는 점이다.
  const SHUT = [[-0.5, 1, 3, 1]], SMILE = [[-2, 0, 1, 1], [-1, 1, 2, 1], [1, 0, 1, 1]];
  const EYES = {
    calm: [[0, 0, 2, 3]], alert: [[0, -1, 2, 4]], squint: [[0, 1, 2, 1], [-0.5, 0, 3, 1]], blink: SHUT, sleepy: SHUT,
    happy: [[-1, 1, 1, 1], [0, 0, 2, 1], [2, 1, 1, 1]], angry: [[0, 1, 2, 2]],
  };
  const MOUTHS = {
    calm: SMILE, alert: [[-1, 0, 2, 2]], squint: [[-2, 1, 4, 1]], blink: SMILE, sleepy: [[-1, 1, 2, 1]],
    happy: [[-2, 0, 4, 1], [-1, 1, 2, 1]], angry: [[-1, 0, 2, 1], [-2, 1, 1, 1], [1, 1, 1, 1]],
  };

  function paint(g, { mood, x, y }) {
    const top = Face.BOTTOM - this.rows.length * DOT;
    // 점 사이가 벌어져 보이지 않게 조금 크게 칠한다.
    const put = (px, py, w, h, color) => {
      g.fillStyle = color;
      g.fillRect(px * DOT - 0.012, top + py * DOT - 0.012, w * DOT + 0.024, h * DOT + 0.024);
    };
    const hop = mood === 'alert' ? -1 : 0;
    this.rows.forEach((row, py) => [...row].forEach((c, px) => {
      if (c === '.') return;
      put(px - 8, py + hop, 1, 1, this.colors[c]);
      if (row.length === 8) put(7 - px, py + hop, 1, 1, this.colors[`${c}2`] ?? this.colors[c]);
    }));

    const dx = Math.round(x * this.room), dy = Math.round(y) + hop + this.at;
    both((side) => {
      const left = dx + side * this.gap - 1;
      for (const [ex, ey, w, h] of EYES[mood]) put(left + ex, dy + ey, w, h, this.ink);
      if (mood === 'calm') put(left, dy, 1, 1, this.glint);
      if (mood === 'alert') put(left, dy - 1, 1, 1, this.glint);
      if (mood === 'angry') {
        put(left + side, dy - 1, 2, 1, this.ink);
        put(left - side, dy, 2, 1, this.ink);
      }
      if (this.blush) put(left + side * 2, dy + 3, 2, 1, this.blush);
    });
    for (const [mx, my, w, h] of MOUTHS[mood]) put(dx + mx, dy + 4 + my, w, h, this.ink);
  }

  // colors: 그림에 쓴 글자의 색. 이름 뒤에 2를 붙이면 거울처럼 채운 오른쪽만 그 색이 된다.
  // art: 왼쪽 절반(8칸)만 적으면 오른쪽은 거울처럼 채운다. 더 길게 적은 줄은 그대로 그린다.
  // at: 눈의 줄, gap: 가운데에서 눈까지, room: 얼굴이 옆으로 움직이는 칸 수
  const make = (title, colors, art, more) => ({
    title, colors, rows: art.trim().split(/\s+/), paint, still: true,
    at: 6, gap: 3, room: 2, ...more,
  });

  Face.family('pixel', '픽셀', '#0d1020', {
    ghost: make('유령', { a: '#f2f0ff', a2: '#d9d4f5' }, `
      .....aaa
      ...aaaaa
      ..aaaaaa
      ..aaaaaa
      .aaaaaaa
      .aaaaaaa
      .aaaaaaa
      .aaaaaaa
      .aaaaaaa
      .aaaaaaa
      .aaaaaaa
      .aaaaaaa
      .aaaaaaa
      .aa.aaa.
      .a...a..`, { at: 5, blush: '#ffb3c7' }),
    slime: make('슬라임', { a: '#6be07f', b: '#46b85e', w: '#d8ffd9' }, `
      .......a
      .......a
      ......aa
      .....aaa
      ....aaaa
      ...awwaa
      ..awwaaa
      ..awaaaa
      .aaaaaaa
      .aaaaaaa
      aaaaaaaa
      aaaaaaaa
      aaaaaaaa
      .bbbbbbb`, { at: 7 }),
    cat: make('고양이', { a: '#ffb45e', b: '#e08e36', p: '#ff9d9d' }, `
      .aa.....
      .apa....
      .appa...
      .aaaaaaa
      aaaaaabb
      aaaaaaaa
      aaaaaaaa
      aaaaaaaa
      bbaaaaaa
      aaaaaaaa
      bbaaaaaa
      aaaaaaaa
      .aaaaaaa
      ..aaaaaa`),
    robot: make('로봇', { a: '#a9b8cc', b: '#6f7f97', r: '#ff6464', d: '#1b2436' }, `
      .......r
      .......b
      .......b
      ..aaaaaa
      .aaaaaaa
      .adddddd
      badddddd
      badddddd
      badddddd
      badddddd
      .adddddd
      .aaaaaaa
      ..aaaaaa
      ...bbb..`, { at: 5, ink: '#6ff2ff', blush: null }),
    frog: make('개구리', { a: '#79cf5a', b: '#529e3b', c: '#e6f7c5' }, `
      ..aaaa..
      .aaaaaa.
      .aaaaaaa
      .aaaaaaa
      aaaaaaaa
      aaaaaaaa
      aaaaaaaa
      aaaaaaaa
      aaaaaaaa
      aaaccccc
      .aaccccc
      ..aaaaaa
      .bbb....`, { at: 2, gap: 4, room: 1, blush: '#ff9f8a' }),
    mushroom: make('버섯', { r: '#f05252', w: '#fff3ec', s: '#ffe3bf', t: '#e8c394' }, `
      ....rrrr
      ..rrrrww
      .rrwwrww
      .rrwwrrr
      rrrrrrrr
      rrrrrrrr
      rrrrrrrr
      ..ssssss
      ..ssssss
      ..ssssss
      ..ssssss
      ..ssssss
      ..ssssss
      ...ttttt`, { at: 7, room: 1, blush: '#ffa99a' }),
    alien: make('외계인', { a: '#b06cff', b: '#8544d6' }, `
      ..a.....
      ...a....
      ...aaaaa
      ..aaaaaa
      .aaaaaaa
      aaaaaaaa
      aaaaaaaa
      aaaaaaaa
      aaaaaaaa
      aaaaaaaa
      a.aaaaaa
      a.b....b
      ...bb...`, { at: 4 }),
    chick: make('병아리', { a: '#ffe15c', b: '#f2b632', o: '#ff8b34' }, `
      .......b
      ......b.
      ....aaaa
      ...aaaaa
      ..aaaaaa
      .aaaaaaa
      .aaaaaaa
      .aaaaaaa
      baaaaaaa
      bbaaaaaa
      bbaaaaaa
      .aaaaaaa
      ..aaaaaa
      ....oo..`, { at: 5, blush: '#ffae6b' }),
    pumpkin: make('호박', { a: '#ff9436', b: '#dd6f1c', g: '#5fa84a' }, `
      ......gg
      ......gg
      ...aabaa
      ..abaaba
      .abaaaba
      abaaabaa
      abaaabaa
      abaaabaa
      abaaabaa
      abaaabaa
      abaaabaa
      .abaaaba
      ..abaaba
      ...aabaa`, { ink: '#3a1608', glint: '#ffe15c', blush: null }),
    cup: make('커피잔', { a: '#fff2dd', b: '#dcc3a0', c: '#7a4726', s: '#8f8a92' }, `
      .....s....s.....
      ......s....s....
      .....s....s.....
      ................
      .aaaaaaa
      .acccccc
      .aaaaaaaaaaaaaabbb
      .aaaaaaaaaaaaaa..b
      .aaaaaaaaaaaaaa..b
      .aaaaaaaaaaaaaa..b
      .aaaaaaaaaaaaaabbb
      .aaaaaaa
      ..aaaaaa
      ...bbbbb`, { at: 7, left: 0.15 }),
  });
})();
