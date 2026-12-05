// The manga reader's gesture recogniser: pointer events in, intents out. No
// DOM: the reader feeds it events ({ id, x, y, t }, CSS px and ms) and
// tells it where text and the tap zones are; timers come from `schedule`,
// so that tests can run a fake clock.
//
// Taps on text and in the tap zones act at once. Only the middle half waits
// for a second tap, which makes a double-tap, or, held and dragged, a
// continuous zoom. A touch that moves is a pan; two fingers are a pinch. A
// touch that stops the page moving (onDown returns true) is no tap.

/** How far a touch may move and still be a tap. */
export const SLOP = 10;

/** How long a middle tap waits for a second one. */
export const DOUBLE_TAP_MS = 250;

/** How long a touch may be held and still be a tap: Android's long-press
 * timeout, after which the WebView starts a native selection. */
export const LONG_PRESS_MS = 400;

/** How far the second tap of a double-tap may land from the first. */
export const DOUBLE_TAP_DISTANCE = 40;

/** The time over which a pan's release velocity is measured. */
const VELOCITY_MS = 100;

/** Drag distance making a drag-zoom zoom by e. */
const DRAG_ZOOM_SCALE = 200;

function distance(a, b) {
  return Math.hypot(a.x - b.x, a.y - b.y);
}

/**
 * Create a recogniser. `options`: `zoneOf(x)` gives 'next', 'prev' or
 * 'middle'; `isText(x, y)` whether text is there; `schedule(fn, ms)` runs
 * `fn` later and returns its cancel function; and the callbacks, each
 * optional: `onDown()`, returning true when the touch stopped the page
 * moving, `onTap({ x, y })`, `onDoubleTap({ x, y })`,
 * `onPan({ dx, dy })`, `onPanEnd({ dx, dy, vx, vy })`,
 * `onPinch({ scale, cx, cy, dcx, dcy })`, `onPinchEnd()`,
 * `onDragZoom({ factor, x, y })`, `onDragZoomEnd()`.
 */
export function createGestureRecogniser(options) {
  const { zoneOf, isText, schedule } = options;
  const emit = (name, arg) => options[name]?.(arg);

  // Fingers down, by pointer id.
  const pointers = new Map();
  // idle, down, pan, pinch, secondDown or dragZoom.
  let mode = 'idle';
  // The first finger's down, and its last point that was acted on.
  let start;
  let last;
  // A pan's recent points, for its release velocity.
  let samples = [];
  // A middle tap waiting for a second one: its point, release time and
  // timer's cancel function.
  let pending;
  // The first tap of a double-tap: where a double-tap or drag-zoom acts.
  let focal;
  // Whether the first finger stopped the page moving, which no tap does.
  let stoppedMotion = false;
  // The two pinching fingers' distance and midpoint, last time.
  let pinchLast;

  function fingers() {
    return [...pointers.values()].slice(0, 2);
  }

  function measurePinch() {
    const [a, b] = fingers();
    return { distance: distance(a, b), cx: (a.x + b.x) / 2, cy: (a.y + b.y) / 2 };
  }

  function firePending() {
    if (!pending) {
      return;
    }
    const { x, y, cancel } = pending;
    pending = undefined;
    cancel();
    emit('onTap', { x, y });
  }

  function isSecondTap(e) {
    return (
      pending &&
      e.t - pending.t < DOUBLE_TAP_MS &&
      distance(e, pending) <= DOUBLE_TAP_DISTANCE &&
      zoneOf(e.x) === 'middle' &&
      !isText(e.x, e.y)
    );
  }

  /** End the gesture under way without anything a release would do. */
  function abandon() {
    if (mode === 'pan') {
      emit('onPanEnd', { dx: 0, dy: 0, vx: 0, vy: 0 });
    } else if (mode === 'pinch') {
      emit('onPinchEnd');
    } else if (mode === 'dragZoom') {
      emit('onDragZoomEnd');
    }
    mode = 'idle';
  }

  /** `e.primary`: no other finger is down, whatever the recogniser holds. */
  function down(e) {
    if (e.primary && pointers.size > 0) {
      // Releases that never arrived.
      pointers.clear();
      abandon();
    }
    if (pointers.size === 0) {
      if (isSecondTap(e)) {
        pending.cancel();
        focal = { x: pending.x, y: pending.y };
        pending = undefined;
        mode = 'secondDown';
      } else {
        firePending();
        mode = 'down';
      }
      pointers.set(e.id, e);
      start = e;
      last = e;
      samples = [e];
      stoppedMotion = emit('onDown') === true;
      return;
    }

    pointers.set(e.id, e);
    if (pointers.size === 2) {
      if (mode === 'dragZoom') {
        emit('onDragZoomEnd');
      }
      mode = 'pinch';
      pinchLast = measurePinch();
    }
  }

  function move(e) {
    if (!pointers.has(e.id)) {
      return;
    }
    pointers.set(e.id, e);

    switch (mode) {
      case 'down':
        if (distance(e, start) <= SLOP) {
          return;
        }
        mode = 'pan';
      // Falls through: the pan starts from the down.
      case 'pan':
        emit('onPan', { dx: e.x - last.x, dy: e.y - last.y });
        last = e;
        samples.push(e);
        samples = samples.filter((sample) => e.t - sample.t <= VELOCITY_MS);
        return;
      case 'secondDown':
        if (distance(e, start) <= SLOP) {
          return;
        }
        mode = 'dragZoom';
      // Falls through: the zoom starts from the down.
      case 'dragZoom':
        emit('onDragZoom', {
          factor: Math.exp((e.y - last.y) / DRAG_ZOOM_SCALE),
          x: focal.x,
          y: focal.y,
        });
        last = e;
        return;
      case 'pinch': {
        if (pointers.size < 2) {
          return;
        }
        const now = measurePinch();
        emit('onPinch', {
          scale: now.distance / pinchLast.distance,
          cx: now.cx,
          cy: now.cy,
          dcx: now.cx - pinchLast.cx,
          dcy: now.cy - pinchLast.cy,
        });
        pinchLast = now;
        return;
      }
    }
  }

  function up(e) {
    if (!pointers.has(e.id)) {
      return;
    }
    pointers.delete(e.id);

    if (mode === 'pinch') {
      if (pointers.size === 0) {
        emit('onPinchEnd');
        mode = 'idle';
      }
      return;
    }

    const held = e.t - start.t;
    const ended = mode;
    mode = 'idle';
    switch (ended) {
      case 'down':
        if (held >= LONG_PRESS_MS || stoppedMotion) {
          return;
        }
        if (isText(e.x, e.y) || zoneOf(e.x) !== 'middle') {
          emit('onTap', { x: e.x, y: e.y });
          return;
        }
        pending = {
          x: e.x,
          y: e.y,
          t: e.t,
          cancel: schedule(() => {
            const { x, y } = pending;
            pending = undefined;
            emit('onTap', { x, y });
          }, DOUBLE_TAP_MS),
        };
        return;
      case 'pan': {
        samples.push(e);
        samples = samples.filter((sample) => e.t - sample.t <= VELOCITY_MS);
        const first = samples[0];
        const dt = e.t - first.t;
        emit('onPanEnd', {
          dx: e.x - start.x,
          dy: e.y - start.y,
          vx: dt > 0 ? (e.x - first.x) / dt : 0,
          vy: dt > 0 ? (e.y - first.y) / dt : 0,
        });
        return;
      }
      case 'secondDown':
        if (held < LONG_PRESS_MS) {
          emit('onDoubleTap', focal);
        }
        return;
      case 'dragZoom':
        emit('onDragZoomEnd');
        return;
    }
  }

  function cancel(e) {
    if (!pointers.has(e.id)) {
      return;
    }
    pointers.delete(e.id);
    if (pointers.size === 0) {
      abandon();
    }
  }

  return { down, move, up, cancel };
}
