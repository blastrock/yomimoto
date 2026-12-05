import { test } from 'node:test';
import assert from 'node:assert/strict';

import { createGestureRecogniser } from '../../assets/manga-reader/gestures.js';

/** A recogniser on a 1000 px wide screen, text in (600–700, 100–200), with
 * a fake clock: `advance` moves it on and fires the timers due. */
function setup({ onDown } = {}) {
  let now = 0;
  const timers = [];
  const calls = [];
  const record = (name) => (arg) => calls.push([name, arg]);
  const recogniser = createGestureRecogniser({
    zoneOf: (x) => (x < 250 ? 'next' : x > 750 ? 'prev' : 'middle'),
    isText: (x, y) => x >= 600 && x <= 700 && y >= 100 && y <= 200,
    schedule: (fn, ms) => {
      const timer = { fn, at: now + ms, live: true };
      timers.push(timer);
      return () => (timer.live = false);
    },
    onDown: (arg) => {
      record('down')(arg);
      return onDown?.();
    },
    onTap: record('tap'),
    onDoubleTap: record('doubleTap'),
    onPan: record('pan'),
    onPanEnd: record('panEnd'),
    onPinch: record('pinch'),
    onPinchEnd: record('pinchEnd'),
    onDragZoom: record('dragZoom'),
    onDragZoomEnd: record('dragZoomEnd'),
  });
  const advance = (ms) => {
    now += ms;
    for (const timer of timers) {
      if (timer.live && timer.at <= now) {
        timer.live = false;
        timer.fn();
      }
    }
  };
  const at = (id, x, y) => ({ id, x, y, t: now });
  const down = (id, x, y) => recogniser.down(at(id, x, y));
  const move = (id, x, y) => recogniser.move(at(id, x, y));
  const up = (id, x, y) => recogniser.up(at(id, x, y));
  const tap = (x, y) => {
    down(1, x, y);
    advance(50);
    up(1, x, y);
  };
  // Every call but onDown, which only readies the consumer.
  const named = (...names) =>
    calls.filter(([name]) => name !== 'down' && (names.length === 0 || names.includes(name)));
  return { recogniser, advance, at, down, move, up, tap, named };
}

test('tap on text fires at once', () => {
  const g = setup();
  g.tap(650, 150);
  assert.deepEqual(g.named(), [['tap', { x: 650, y: 150 }]]);
});

test('tap in a zone fires at once', () => {
  const g = setup();
  g.tap(100, 300);
  assert.deepEqual(g.named(), [['tap', { x: 100, y: 300 }]]);
  g.advance(50);
  g.tap(100, 300);
  assert.deepEqual(g.named(), [
    ['tap', { x: 100, y: 300 }],
    ['tap', { x: 100, y: 300 }],
  ]);
});

test('tap in the middle waits', () => {
  const g = setup();
  g.tap(500, 300);
  g.advance(200);
  assert.deepEqual(g.named(), []);
  g.advance(50);
  assert.deepEqual(g.named(), [['tap', { x: 500, y: 300 }]]);
});

test('double tap in the middle', () => {
  const g = setup();
  g.tap(500, 300);
  g.advance(100);
  g.tap(510, 305);
  g.advance(500);
  assert.deepEqual(g.named(), [['doubleTap', { x: 500, y: 300 }]]);
});

test('second tap in a zone is a zone tap', () => {
  const g = setup();
  g.tap(500, 300);
  g.advance(100);
  g.tap(100, 300);
  g.advance(500);
  assert.deepEqual(g.named(), [
    ['tap', { x: 500, y: 300 }],
    ['tap', { x: 100, y: 300 }],
  ]);
});

test('second tap on text is a text tap', () => {
  const g = setup();
  g.tap(590, 215);
  g.advance(100);
  g.tap(600, 200);
  g.advance(500);
  assert.deepEqual(g.named(), [
    ['tap', { x: 590, y: 215 }],
    ['tap', { x: 600, y: 200 }],
  ]);
});

test('pan never taps', () => {
  const g = setup();
  g.down(1, 300, 300);
  g.advance(16);
  g.move(1, 400, 200);
  g.advance(16);
  g.move(1, 650, 150);
  g.up(1, 650, 150);
  g.advance(500);
  assert.deepEqual(g.named('tap', 'doubleTap'), []);
  assert.deepEqual(
    g.named('pan').map(([, pan]) => pan),
    [
      { dx: 100, dy: -100 },
      { dx: 250, dy: -50 },
    ]
  );
  assert.equal(g.named('panEnd').length, 1);
});

test('pan end reports totals and velocity', () => {
  const g = setup();
  g.down(1, 300, 300);
  for (const x of [320, 340, 360]) {
    g.advance(10);
    g.move(1, x, 300);
  }
  g.up(1, 360, 300);
  const [[, end]] = g.named('panEnd');
  assert.equal(end.dx, 60);
  assert.equal(end.dy, 0);
  assert.ok(Math.abs(end.vx - 2) < 1e-9, `vx ${end.vx}`);
  assert.equal(end.vy, 0);
});

test('long press is not a tap', () => {
  const g = setup();
  g.down(1, 500, 300);
  g.advance(600);
  g.up(1, 500, 300);
  g.advance(500);
  assert.deepEqual(g.named(), []);
});

test('pinch reports scale and midpoint', () => {
  const g = setup();
  g.down(1, 400, 300);
  g.down(2, 500, 300);
  g.move(2, 550, 300);
  g.move(2, 600, 300);
  const pinches = g.named('pinch').map(([, pinch]) => pinch);
  const scale = pinches.reduce((product, pinch) => product * pinch.scale, 1);
  assert.ok(Math.abs(scale - 2) < 1e-9, `scale ${scale}`);
  assert.deepEqual(pinches.at(-1).cx, 500);
  assert.deepEqual(pinches.at(-1).cy, 300);
  assert.equal(
    pinches.reduce((sum, pinch) => sum + pinch.dcx, 0),
    50
  );
});

test('pinch then lift one finger is nothing', () => {
  const g = setup();
  g.down(1, 400, 300);
  g.down(2, 500, 300);
  g.move(2, 600, 300);
  g.up(2, 600, 300);
  assert.deepEqual(g.named('pinchEnd'), []);
  g.move(1, 200, 300);
  g.up(1, 200, 300);
  g.advance(500);
  assert.deepEqual(g.named('pan', 'panEnd', 'tap', 'doubleTap'), []);
  assert.equal(g.named('pinchEnd').length, 1);
});

test('double tap and drag zooms', () => {
  const g = setup();
  g.tap(500, 300);
  g.advance(100);
  g.down(1, 500, 300);
  for (const y of [350, 400, 450, 500]) {
    g.advance(16);
    g.move(1, 500, y);
  }
  g.up(1, 500, 500);
  g.advance(500);
  const zooms = g.named('dragZoom').map(([, zoom]) => zoom);
  const factor = zooms.reduce((product, zoom) => product * zoom.factor, 1);
  assert.ok(Math.abs(factor - Math.E) < 1e-9, `factor ${factor}`);
  assert.deepEqual(
    zooms.map(({ x, y }) => [x, y]),
    zooms.map(() => [500, 300])
  );
  assert.equal(g.named('dragZoomEnd').length, 1);
  assert.deepEqual(g.named('tap', 'doubleTap'), []);
});

test('cancel fires nothing', () => {
  const g = setup();
  g.down(1, 500, 300);
  g.recogniser.cancel(g.at(1, 500, 300));
  g.advance(500);
  assert.deepEqual(g.named(), []);
});

test('a touch that stops motion is no tap', () => {
  const g = setup({ onDown: () => true });
  g.tap(100, 300);
  g.tap(650, 150);
  g.tap(500, 300);
  g.advance(500);
  assert.deepEqual(g.named(), []);
});

test('a touch that stops motion still pans', () => {
  const g = setup({ onDown: () => true });
  g.down(1, 300, 300);
  g.move(1, 400, 300);
  g.up(1, 400, 300);
  assert.equal(g.named('pan').length, 1);
  assert.equal(g.named('panEnd').length, 1);
});

test('a primary down forgets fingers whose release was lost', () => {
  const g = setup();
  g.down(1, 500, 300);
  // Finger 1's release never arrives.
  g.recogniser.down({ ...g.at(2, 100, 300), primary: true });
  g.advance(50);
  g.up(2, 100, 300);
  assert.deepEqual(g.named('tap'), [['tap', { x: 100, y: 300 }]]);
  assert.deepEqual(g.named('pinch', 'pinchEnd'), []);
});

test('a press as long as Android\'s long press is not a tap', () => {
  const g = setup();
  g.down(1, 650, 150);
  g.advance(420);
  g.up(1, 650, 150);
  g.advance(500);
  assert.deepEqual(g.named(), []);
});
