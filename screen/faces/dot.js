// 점 얼굴: 검은 화면에 하얀 눈과 입만 떠 있다
(function () {
  'use strict';

  const { family } = CupFace.tools;
  const make = (title, more) => ({
    title, flat: true, size: 1.7, gap: 0.78, eyes: -0.35, mouthAt: 0.36, travel: [0.8, 0.5],
    ink: '#fff', blush: null, tongue: null, glint: null, tall: 0.18, thin: 0.18, ...more,
  });

  family('dot', '점 얼굴', '#000', {
    dot: make('점', {}),
    wide: make('멍한 점', { gap: 1.2, tall: 0.13, thin: 0.13, mouthAt: 0.14, grin: 0.8 }),
    bean: make('콩눈', { tall: 0.34, thin: 0.17, gap: 0.62 }),
    cat: make('고양이 입', { lips: 'cat', mouthAt: 0.2, tall: 0.16, thin: 0.16 }),
    blush: make('발그레', { blush: '#ff8fa3', tall: 0.2, gap: 0.7 }),
    brow: make('눈썹', { brows: true, tall: 0.15, thin: 0.15 }),
    square: make('네모', { shape: 'square', tall: 0.19, thin: 0.19 }),
    ring: make('동그란 눈', { shape: 'ring', tall: 0.25, thin: 0.25, gap: 0.68 }),
    lash: make('속눈썹', { shape: 'lash', tall: 0.22, thin: 0.17, gap: 0.72 }),
    tooth: make('앞니', { lips: 'teeth', grin: 1.7, teeth: '#000', mouthAt: 0.3 }),
  });
})();
