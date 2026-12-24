// 자리 비움 화면의 움직임. 앱은 window.cafe로 사람 위치와 상태만 알려 주면 된다.
// 주소 뒤에 ?preview를 붙이면 마우스를 사람으로 치고, ?manual을 붙이면 cafe.step()으로만 움직인다. 지금 상태는 cafe.state에서 볼 수 있다.
(function () {
  'use strict';

  const LINK = 'https://github.com/MyKnow/cafe-mode';   // QR에 담는 주소
  const NEAR = 0.36;          // 화면 높이의 이만큼을 머리가 차지하면 바로 앞에 온 것으로 본다
  const FORGET_AFTER = 1.3;   // 이 시간(초) 동안 안 보이면 지나간 것으로 본다
  const SLEEPY_AFTER = 40;
  const BORED_AFTER = 7;      // 한자리에 이만큼(초) 머문 사람은 옆자리 손님으로 보고 그만 쳐다본다

  const $ = (id) => document.getElementById(id);
  const clamp = (v, low, high) => Math.min(high, Math.max(low, v));
  const face = new Face($('face')), card = new Card($('card'));

  // 시각은 모두 화면이 켜진 뒤 흐른 시간 t(초)로 적는다.
  const s = {
    // mode는 away(비움), touched(누가 건드림), welcome(주인이 돌아옴)
    t: 0, mode: 'away', message: '금방 돌아올게요', startedAt: 0, touchedAt: -99, lockAt: null,
    // 보고 있는 사람. known은 어느 자리에 언제부터 사람이 있었는지 적어 둔 것이다.
    target: null, seenAt: -99, metAt: -99, quietSince: 0, known: [],
    // 눈이 보는 곳과 그 속도, 앞사람이 가까운 정도, 눈의 흔들림
    look: { x: 0, y: 0, vx: 0, vy: 0 }, near: 0, jitter: { x: 0, y: 0 }, jitterAt: 0,
    // 표정의 이름과 지금 모습, 눈 깜박임
    mood: 'calm', face: { ...Face.moods.calm }, blinkAt: 2.4, blinkT: 9,
  };
  let W = 0, H = 0, eyesY = 0;

  function layout() {
    W = window.innerWidth;
    H = window.innerHeight;
    eyesY = H * 0.41;
    const unit = Math.min(W / 1512, H / 982), R = 160 * unit;
    document.documentElement.style.setProperty('--u', `${unit}px`);
    face.resize(R, Math.min(2, window.devicePixelRatio || 1));
    $('face').style.left = `${W / 2 - face.w / 2}px`;
    $('face').style.top = `${eyesY - face.middle}px`;
    $('words').style.top = `${eyesY + R * 1.42}px`;
    card.place(W, H, eyesY, unit);
  }

  // ── 누구를 볼까 ──

  // 한자리에 계속 있는 사람인지 기억한다. 자리를 옮기거나 바로 앞으로 오면 다시 쳐다본다.
  function interesting(p) {
    let k = s.known.find((o) => Math.hypot(p.x - o.x, p.y - o.y) < 0.12);
    if (!k) { k = { x: p.x, y: p.y, since: s.t }; s.known.push(k); }
    k.last = s.t;
    return p.size > NEAR || s.t - k.since < BORED_AFTER;
  }

  // 가장 가까운 사람을 본다. 보던 사람이 있으면 웬만해서는 눈을 돌리지 않는다.
  function pick(people) {
    s.known = s.known.filter((k) => s.t - k.last < 4);
    let best = null, score = -1;
    for (const p of people.filter(interesting)) {
      let v = p.size;
      if (s.target && Math.hypot(p.x - s.target.x, p.y - s.target.y) < 0.18) v *= 1.35;
      if (v > score) { score = v; best = p; }
    }
    return best;
  }

  // 사람이 있으면 사람을, 없으면 떠다니는 카드를 본다. 졸 때는 고개를 떨군다.
  function aim() {
    if (s.target) return [(s.target.x - 0.5) * 2.3, (s.target.y - 0.5) * 1.9];
    if (s.mood === 'sleepy') return [0, 0.35];
    return [(card.x - W / 2) / (W * 0.42), (card.y - eyesY) / (H * 0.46)];
  }

  // ── 얼굴을 움직인다 ──

  // 눈은 용수철에 매달린 것처럼 따라가고, 가만히 볼 때도 조금씩 흔들린다.
  function moveEyes(dt) {
    if (s.t > s.jitterAt) {
      s.jitter = { x: (Math.random() - 0.5) * 0.07, y: (Math.random() - 0.5) * 0.05 };
      s.jitterAt = s.t + 0.5 + Math.random() * 1.1;
    }
    const [aimX, aimY] = aim(), x = aimX + s.jitter.x, y = aimY + s.jitter.y, far = Math.max(1, Math.hypot(x, y));
    const pull = s.target ? 150 : 60, drag = 2 * Math.sqrt(pull) * 0.86, l = s.look;
    l.vx += (pull * (x / far - l.x) - drag * l.vx) * dt;
    l.vy += (pull * (y / far - l.y) - drag * l.vy) * dt;
    l.x += l.vx * dt;
    l.y += l.vy * dt;
    const near = s.target ? clamp(s.target.size / NEAR, 0, 1) : 0;
    s.near += (near - s.near) * (1 - Math.exp(-6 * dt));
  }

  function choose() {
    if (s.mode === 'welcome') return 'happy';
    if (s.mode === 'touched') return 'angry';
    if (!s.target) return s.t - s.quietSince > SLEEPY_AFTER ? 'sleepy' : 'calm';
    if (s.target.size > NEAR) return 'squint';
    return s.t - s.metAt < 1.5 ? 'alert' : 'calm';
  }

  function changeMood(dt) {
    s.mood = choose();
    const rate = 1 - Math.exp(-(s.mood === 'sleepy' ? 2.2 : 13) * dt);
    for (const key in s.face) s.face[key] += (Face.moods[s.mood][key] - s.face[key]) * rate;
  }

  // 눈을 뜬 정도(0~1)를 돌려준다. 가끔은 곧바로 한 번 더 깜박인다.
  function blink(dt) {
    if (s.t > s.blinkAt && s.mode !== 'touched' && s.mood !== 'happy') {
      s.blinkT = 0;
      s.blinkAt = s.t + (Math.random() < 0.16 ? 0.34 : 2.2 + Math.random() * 3.6);
    }
    s.blinkT += dt * (s.mood === 'sleepy' ? 0.45 : 1);
    if (s.blinkT < 0.08) return 1 - s.blinkT / 0.08;
    return clamp((s.blinkT - 0.11) / 0.13, 0, 1);
  }

  // ── 글 ──

  function sinceAway() {
    const minutes = Math.floor((s.t - s.startedAt) / 60);
    if (minutes < 1) return '방금 자리를 비웠어요';
    if (minutes < 60) return `자리 비운 지 ${minutes}분`;
    return `자리 비운 지 ${Math.floor(minutes / 60)}시간 ${minutes % 60}분`;
  }

  // 큰 글과 작은 글
  function words() {
    if (s.mode === 'welcome') return ['어서 오세요!', '자리를 지키고 있었어요'];
    if (s.mode === 'touched') {
      return ['주인만 열 수 있어요', s.lockAt === null ? sinceAway() : `${Math.max(0, Math.ceil(s.lockAt - s.t))}초 뒤에 잠겨요`];
    }
    return [s.message, s.mood === 'squint' ? '주인이 잠깐 비운 자리예요' : sinceAway()];
  }

  function write() {
    const [message, status] = words();
    if ($('message').textContent !== message) {
      $('message').textContent = message;
      $('message').style.setProperty('--fit', Math.min(1, 22 / message.length));
    }
    if ($('status').textContent !== status) $('status').textContent = status;
  }

  function step(dt) {
    dt = clamp(dt, 0, 0.05);
    s.t += dt;
    if (s.target && s.t - s.seenAt > FORGET_AFTER) { s.target = null; s.quietSince = s.t; }
    if (s.mode === 'touched' && s.lockAt === null && s.t - s.touchedAt > 6) s.mode = 'away';
    card.move(s.t, dt);
    moveEyes(dt);
    changeMood(dt);
    // 가까이 온 사람을 볼 때는 두 눈이 조금 모인다.
    const cross = 0.13 * s.near, y = clamp(s.look.y, -1, 1);
    face.draw(s.face, blink(dt), [cross, -cross].map((turn) => ({ x: clamp(s.look.x + turn, -1, 1), y })));
    write();
  }

  window.cafe = {
    // people: [{x, y, size}]. x·y는 화면 왼쪽 위가 0, 오른쪽 아래가 1. size는 머리 높이 비율이다.
    setPeople(people) {
      const p = pick(people);
      if (!p) return;
      if (!s.target) s.metAt = s.t;
      s.target = p;
      s.seenAt = s.t;
    },
    setMessage(text) { s.message = text; },
    // 이름은 faces 폴더에 있다. 예: cafe/mug, dot/bean
    setCharacter(name) {
      face.wear(name);
      document.body.style.background = face.character.paper;
    },
    setHint(on) { $('hint').hidden = !on; },
    // 카메라가 켜져 있을 때만 안내를 보여 준다.
    setWatching(on) { $('notice').hidden = !on; },
    // lockIn: 이만큼(초) 뒤에 노트북이 잠긴다고 알려 준다. 비워 두면 잠깐 화만 낸다.
    touched(lockIn) {
      if (s.mode === 'welcome') return;
      s.mode = 'touched';
      s.touchedAt = s.t;
      s.lockAt = lockIn === undefined ? null : s.t + lockIn;
    },
    welcome() { s.mode = 'welcome'; },
    reset() { s.mode = 'away'; s.target = s.lockAt = null; s.known = []; s.startedAt = s.quietSince = s.t; },
    step,
    state: s,
  };

  $('qr').innerHTML = CafeQR.svg(LINK, '#23150d');
  layout();
  cafe.setCharacter();
  step(0);
  addEventListener('resize', layout);
  $('face').addEventListener('contextrestored', layout);

  const query = new URLSearchParams(location.search);

  if (query.has('preview')) {
    cafe.setHint(true);
    let mouse = null, near = false;
    addEventListener('mousemove', (e) => { mouse = { x: e.clientX / W, y: e.clientY / H }; });
    document.addEventListener('mouseleave', () => { mouse = null; });
    addEventListener('mousedown', () => cafe.touched());
    // 만드는 사람이 쓰는 글쇠: N은 가까이 옴, O는 주인이 돌아옴
    addEventListener('keydown', (e) => {
      if (['o', 'O', 'ㅐ'].includes(e.key)) { cafe.welcome(); setTimeout(cafe.reset, 2200); }
      if (['n', 'N', 'ㅜ'].includes(e.key)) near = !near;
    });
    setInterval(() => cafe.setPeople(mouse ? [{ ...mouse, size: near ? 0.5 : 0.15 }] : []), 100);
  }

  if (!query.has('manual')) {
    let last = performance.now();
    // 볼 사람이 없으면 1초에 30번만 그려 배터리를 아낀다.
    const loop = (now) => {
      requestAnimationFrame(loop);
      const busy = s.target || s.mode !== 'away';
      if (now - last < (busy ? 12 : 30)) return;
      step((now - last) / 1000);
      last = now;
    };
    requestAnimationFrame(loop);
  }
})();
