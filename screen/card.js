// QR이 그려진 종이 카드. 화면 가장자리를 따라 옮겨 다니고, 멈춰 있을 때 찍기 쉽다.
(function () {
  'use strict';

  const REST = 7;   // 한자리에 머무는 시간(초)

  class Card {
    constructor(el) {
      this.el = el;
      this.x = this.y = 0;   // 카드 가운데의 자리(px). 얼굴이 이곳을 쳐다본다.
      this.at = 0;           // 머물고 있거나 막 떠나온 자리의 번호
      this.next = null;      // 옮겨 가는 자리의 번호. 머물 때는 비어 있다.
      this.turn = 1;         // 자리를 도는 방향
      this.gone = 0;         // 다음 자리까지 간 정도(0~1)
      this.wait = 5;
    }

    // 화면 크기에 맞춰 자리를 잡는다. 아래 가운데는 잠금 해제 자리라 비워 둔다.
    place(width, height, middle, unit) {
      this.unit = unit;
      this.w = this.el.offsetWidth;
      this.h = this.el.offsetHeight;
      const left = 44 * unit + this.w / 2, right = width - left, top = 44 * unit + this.h / 2, bottom = height - top;
      this.stops = [[left, bottom], [left, middle], [left, top], [right, top], [right, middle], [right, bottom]];
      [this.x, this.y] = this.stops[this.at];
    }

    // now는 화면이 켜진 뒤 흐른 시간, dt는 지난번 뒤로 흐른 시간(초)
    move(now, dt) {
      if (this.next !== null) this.slide(dt);
      else if ((this.wait -= dt) <= 0) this.leave();
      const tilt = Math.sin(now * 0.55) * 2.4, bob = Math.sin(now * 0.9) * 5 * this.unit;
      this.el.style.transform = `translate(${this.x - this.w / 2}px, ${this.y - this.h / 2 + bob}px) rotate(${tilt}deg)`;
    }

    // 끝자리에 닿으면 되돌아간다.
    leave() {
      if (this.at === 0) this.turn = 1;
      if (this.at === this.stops.length - 1) this.turn = -1;
      this.next = this.at + this.turn;
      this.gone = 0;
    }

    slide(dt) {
      const [ax, ay] = this.stops[this.at], [bx, by] = this.stops[this.next];
      const time = Math.max(2.5, Math.hypot(bx - ax, by - ay) / (95 * this.unit));
      const p = this.gone = Math.min(1, this.gone + dt / time);
      const eased = p < 0.5 ? 2 * p * p : 1 - (2 - 2 * p) ** 2 / 2;
      this.x = ax + (bx - ax) * eased;
      this.y = ay + (by - ay) * eased;
      if (p === 1) {
        this.at = this.next;
        this.next = null;
        this.wait = REST;
      }
    }
  }

  window.Card = Card;
})();
