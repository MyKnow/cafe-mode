// 자리 비움 화면의 움직임. 앱은 window.cafe로 사람 위치와 상태만 알려 주면 된다.
// 주소 뒤에 ?preview를 붙이면 마우스를 사람으로 치고, ?manual을 붙이면 cafe.step()으로만 움직인다.
(function () {
  'use strict';

  const query = new URLSearchParams(location.search);
  const PREVIEW = query.has('preview');
  const MANUAL = query.has('manual');
  const DEFAULT_LINK = 'https://github.com/MyKnow/cafe-mode';

  // top/bottom: 눈꺼풀이 열린 정도, tilt: 화난 기울기, curve: 감았을 때 휘는 방향, brow: 스푼 높이
  const FACES = {
    calm: { top: 0.86, bottom: 0.97, tilt: 0, curve: 0.13, pupil: 1, brow: 0, browTilt: 0.03 },
    alert: { top: 1, bottom: 1, tilt: 0, curve: 0.13, pupil: 1.3, brow: 0.9, browTilt: -0.05 },
    squint: { top: 0.5, bottom: 0.62, tilt: 0.05, curve: 0.13, pupil: 0.88, brow: -0.9, browTilt: 0.08 },
    angry: { top: 0.72, bottom: 0.84, tilt: 0.42, curve: 0.13, pupil: 0.8, brow: -0.7, browTilt: 0.27 },
    sleepy: { top: 0.3, bottom: 0.94, tilt: -0.05, curve: 0.18, pupil: 1.05, brow: -0.5, browTilt: -0.1 },
    happy: { top: 0, bottom: 0, tilt: 0, curve: -0.46, pupil: 1, brow: 0.5, browTilt: -0.07 },
  };
  const NEAR = 0.36;          // 화면 높이의 이만큼을 머리가 차지하면 바로 앞에 온 것으로 본다
  const FORGET_AFTER = 1.3;   // 이 시간(초) 동안 안 보이면 지나간 것으로 본다
  const SLEEPY_AFTER = 40;
  const BORED_AFTER = 7;      // 한자리에 이만큼(초) 머문 사람은 옆자리 손님으로 보고 그만 쳐다본다

  const $ = (id) => document.getElementById(id);
  const face = new CupFace($('face'));
  const clamp = (v, a, b) => Math.min(b, Math.max(a, v));

  const s = {
    t: 0, mode: 'away', people: [], seenAt: -99, metAt: -99, target: null, quietSince: 0,
    look: { x: 0, y: 0, vx: 0, vy: 0 }, near: 0, face: { ...FACES.calm }, name: 'calm',
    blinkAt: 2.4, blink: 1, blinkT: 9, jitter: { x: 0, y: 0 }, jitterAt: 0, touchedAt: -99,
    lockAt: null, known: [], watching: false, message: '금방 돌아올게요', awaySeconds: null, startedAt: 0, link: DEFAULT_LINK, showCard: true,
    card: { leg: 0, forward: true, p: 0, x: 0, y: 0, moving: false, wait: 5 },
  };
  let W = 0, H = 0, unit = 1, eyesY = 0;

  function layout() {
    W = window.innerWidth;
    H = window.innerHeight;
    unit = Math.min(W / 1512, H / 982);
    document.documentElement.style.setProperty('--u', `${unit}px`);
    const R = 176 * unit;
    face.resize(R, Math.min(2, window.devicePixelRatio || 1));
    eyesY = H * 0.415;
    const c = $('face').style;
    c.left = `${W / 2 - face.w / 2}px`;
    c.top = `${eyesY - face.middle}px`;
    $('words').style.top = `${eyesY + R * 1.24}px`;
    s.card.stops = null;
  }

  // 카드는 가장자리를 따라 옮겨 다니고, 멈춰 있을 때 찍기 쉽다. 아래 가운데는 잠금 해제 자리라 비워 둔다.
  function stops() {
    const el = $('card');
    const w = el.offsetWidth, h = el.offsetHeight, m = 44 * unit;
    const left = m, right = W - w - m, top = m, mid = H * 0.415 - h / 2, low = H - h - m;
    return [[left, low], [left, mid], [left, top], [right, top], [right, mid], [right, low]]
      .map(([x, y]) => ({ x: x + w / 2, y: y + h / 2 }));
  }

  function moveCard(dt) {
    const c = s.card;
    if (!c.stops) { c.stops = stops(); c.x = c.stops[c.leg].x; c.y = c.stops[c.leg].y; }
    if (c.moving) {
      const a = c.stops[c.leg], b = c.stops[c.next];
      const time = Math.max(2.5, Math.hypot(b.x - a.x, b.y - a.y) / (95 * unit));
      c.p = Math.min(1, c.p + dt / time);
      const e = c.p < 0.5 ? 2 * c.p * c.p : 1 - (2 - 2 * c.p) ** 2 / 2;
      c.x = a.x + (b.x - a.x) * e;
      c.y = a.y + (b.y - a.y) * e;
      if (c.p === 1) { c.moving = false; c.leg = c.next; c.wait = 7; }
    } else if ((c.wait -= dt) <= 0) {
      if (c.leg === c.stops.length - 1) c.forward = false;
      if (c.leg === 0) c.forward = true;
      c.next = c.leg + (c.forward ? 1 : -1);
      c.p = 0;
      c.moving = true;
    }
    const el = $('card');
    const turn = Math.sin(s.t * 0.55) * 2.4, bob = Math.sin(s.t * 0.9) * 5 * unit;
    el.style.transform = `translate(${c.x - el.offsetWidth / 2}px, ${c.y - el.offsetHeight / 2 + bob}px) rotate(${turn}deg)`;
  }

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

  function choose() {
    if (s.mode === 'welcome') return 'happy';
    if (s.mode === 'touched') return 'angry';
    if (s.target) {
      if (s.target.size > NEAR) return 'squint';
      return s.t - s.metAt < 1.5 ? 'alert' : 'calm';
    }
    return s.t - s.quietSince > SLEEPY_AFTER ? 'sleepy' : 'calm';
  }

  function words() {
    const away = s.awaySeconds ?? s.t - s.startedAt;
    const min = Math.floor(away / 60);
    let status = min < 1 ? '방금 자리를 비웠어요' : min < 60 ? `자리 비운 지 ${min}분` : `자리 비운 지 ${Math.floor(min / 60)}시간 ${min % 60}분`;
    let message = s.message;
    if (s.mode === 'touched') {
      message = '주인만 열 수 있어요';
      if (s.lockAt !== null) status = `${Math.max(0, Math.ceil(s.lockAt - s.t))}초 뒤에 잠겨요`;
    }
    else if (s.mode === 'welcome') { message = '어서 오세요!'; status = '자리를 지키고 있었어요'; }
    else if (s.name === 'squint') status = '주인이 잠깐 비운 자리예요';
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
    if (s.showCard) moveCard(dt);

    // 사람이 있으면 사람을, 없으면 떠다니는 카드를 본다.
    let gx = 0, gy = 0, near = 0;
    if (s.target) {
      gx = (s.target.x - 0.5) * 2.3;
      gy = (s.target.y - 0.5) * 1.9;
      near = clamp(s.target.size / NEAR, 0, 1);
    } else if (s.showCard && s.name !== 'sleepy') {
      gx = (s.card.x - W / 2) / (W * 0.42);
      gy = (s.card.y - eyesY) / (H * 0.46);
    } else if (s.name === 'sleepy') { gy = 0.35; }
    if (s.t > s.jitterAt) {
      s.jitter = { x: (Math.random() - 0.5) * 0.07, y: (Math.random() - 0.5) * 0.05 };
      s.jitterAt = s.t + 0.5 + Math.random() * 1.1;
    }
    gx += s.jitter.x;
    gy += s.jitter.y;
    const far = Math.hypot(gx, gy);
    if (far > 1) { gx /= far; gy /= far; }
    const k = s.target ? 150 : 60, d = 2 * Math.sqrt(k) * 0.86, l = s.look;
    l.vx += (k * (gx - l.x) - d * l.vx) * dt;
    l.vy += (k * (gy - l.y) - d * l.vy) * dt;
    l.x += l.vx * dt;
    l.y += l.vy * dt;
    s.near += (near - s.near) * (1 - Math.exp(-6 * dt));

    s.name = choose();
    const rate = 1 - Math.exp(-(s.name === 'sleepy' ? 2.2 : 13) * dt);
    for (const key in s.face) s.face[key] += (FACES[s.name][key] - s.face[key]) * rate;

    if (s.t > s.blinkAt && s.mode !== 'touched' && s.name !== 'happy') {
      s.blinkT = 0;
      s.blinkAt = s.t + (Math.random() < 0.16 ? 0.34 : 2.2 + Math.random() * 3.6);
    }
    s.blinkT += dt * (s.name === 'sleepy' ? 0.45 : 1);
    const b = s.blinkT;
    s.blink = b < 0.08 ? 1 - b / 0.08 : b < 0.11 ? 0 : b < 0.24 ? (b - 0.11) / 0.13 : 1;

    // 가까이 온 사람을 볼 때는 두 눈이 조금 모인다.
    const cross = 0.13 * s.near;
    face.draw(s.face, s.blink, [
      { x: clamp(l.x + cross, -1, 1), y: clamp(l.y, -1, 1) },
      { x: clamp(l.x - cross, -1, 1), y: clamp(l.y, -1, 1) },
    ]);
    words();
  }

  function drawCard() {
    $('card').hidden = !s.showCard;
    $('qr').innerHTML = CafeQR.svg(s.link, '#23150d');
    s.card.stops = null;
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
    setAway(seconds) { s.awaySeconds = seconds; },
    setMessage(text) { s.message = text; },
    setLink(link) { s.link = link; drawCard(); },
    setCard(on) { s.showCard = on; drawCard(); },
    setHint(on) { $('hint').hidden = !on; },
    // 카메라가 켜져 있을 때만 안내를 보여 준다.
    setWatching(on) { s.watching = on; $('notice').hidden = !on; },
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

  window.addEventListener('resize', layout);
  $('face').addEventListener('contextrestored', layout);
  layout();
  drawCard();
  step(0);

  if (PREVIEW) {
    $('hint').hidden = false;
    let mouse = null;
    addEventListener('mousemove', (e) => { mouse = { x: e.clientX / W, y: e.clientY / H }; });
    document.addEventListener('mouseleave', () => { mouse = null; });
    addEventListener('mousedown', () => window.cafe.touched());
    // 만드는 사람이 쓰는 글쇠: N은 가까이 옴, O는 주인이 돌아옴
    addEventListener('keydown', (e) => {
      if (e.key === 'o' || e.key === 'O' || e.key === 'ㅐ') { window.cafe.welcome(); setTimeout(() => window.cafe.reset(), 2200); }
      if (e.key === 'n' || e.key === 'N' || e.key === 'ㅜ') s.previewNear = !s.previewNear;
    });
    setInterval(() => { window.cafe.setPeople(mouse ? [{ ...mouse, size: s.previewNear ? 0.5 : 0.15 }] : []); }, 100);
  }

  if (!MANUAL) {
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
