import { test } from 'node:test';
import assert from 'node:assert/strict';

import {
  clampView,
  defaultView,
  doubleTapView,
  edgesOnScreen,
  panBy,
  zoomAround,
} from '../../assets/manga-reader/view.js';

// A portrait page fitted whole in a landscape viewport.
const vp = { width: 1000, height: 600 };
const box = { left: 290, top: 0, width: 420, height: 600 };

function close(actual, expected) {
  assert.ok(
    Math.abs(actual - expected) < 1e-9,
    `expected ${expected}, got ${actual}`
  );
}

test('clampView centres an axis that fits', () => {
  assert.deepEqual(clampView({ zoom: 1, x: 37, y: -20 }, box, vp), {
    zoom: 1,
    x: 0,
    y: 0,
  });
});

test('clampView keeps blank space off screen', () => {
  assert.equal(clampView({ zoom: 4, x: 0, y: 0 }, box, vp).x, -1160);
  assert.equal(clampView({ zoom: 4, x: -5000, y: 0 }, box, vp).x, -1840);
  assert.equal(clampView({ zoom: 4, x: -1500, y: 100 }, box, vp).y, 0);
  assert.equal(clampView({ zoom: 4, x: -1500, y: -9000 }, box, vp).y, -1800);
});

test('clampView limits zoom', () => {
  assert.equal(clampView({ zoom: 0.5, x: 0, y: 0 }, box, vp).zoom, 1);
  assert.equal(clampView({ zoom: 9, x: 0, y: 0 }, box, vp).zoom, 5);
});

test('defaultView fits whole', () => {
  assert.deepEqual(defaultView(box, vp, false), { zoom: 1, x: 0, y: 0 });
});

test('defaultView fits width at the top', () => {
  const view = defaultView(box, vp, true);
  close(view.zoom, 1000 / 420);
  close(view.x, -290 * view.zoom);
  close(view.y, 0);
});

test('defaultView caps the width zoom', () => {
  const narrow = { left: 450, top: 0, width: 100, height: 600 };
  assert.equal(defaultView(narrow, vp, true).zoom, 5);
});

test('zoomAround keeps the point under the finger', () => {
  const view = zoomAround({ zoom: 1, x: 0, y: 0 }, 2, 500, 300, box, vp);
  assert.deepEqual(view, { zoom: 2, x: -500, y: -300 });
  // The layout point (500, 300) is still on screen at (500, 300).
  assert.equal(500 * view.zoom + view.x, 500);
  assert.equal(300 * view.zoom + view.y, 300);
});

test('zoomAround clamps', () => {
  const view = zoomAround({ zoom: 1, x: 0, y: 0 }, 4, 0, 0, box, vp);
  assert.equal(view.x, -1160);
  assert.equal(view.y, 0);
});

test('edgesOnScreen', () => {
  assert.deepEqual(edgesOnScreen({ zoom: 1, x: 0, y: 0 }, box, vp), {
    left: true,
    right: true,
  });
  assert.deepEqual(edgesOnScreen({ zoom: 4, x: -1160, y: 0 }, box, vp), {
    left: true,
    right: false,
  });
  assert.deepEqual(edgesOnScreen({ zoom: 4, x: -1840, y: 0 }, box, vp), {
    left: false,
    right: true,
  });
  assert.deepEqual(edgesOnScreen({ zoom: 4, x: -1500, y: 0 }, box, vp), {
    left: false,
    right: false,
  });
});

test('doubleTapView zooms in from the default', () => {
  const def = { zoom: 1, x: 0, y: 0 };
  assert.equal(doubleTapView(def, def, 500, 300, box, vp).zoom, 2.5);
});

test('doubleTapView caps at 5', () => {
  const def = defaultView(box, vp, true);
  assert.equal(doubleTapView(def, def, 500, 300, box, vp).zoom, 5);
});

test('doubleTapView goes back from any other zoom', () => {
  const def = { zoom: 1, x: 0, y: 0 };
  const view = { zoom: 3, x: -1000, y: -600 };
  assert.deepEqual(doubleTapView(view, def, 500, 300, box, vp), def);
});

test('panBy stops at the edges', () => {
  const view = panBy({ zoom: 4, x: -1160, y: 0 }, 300, 0, box, vp);
  assert.equal(view.x, -1160);
});
