// The manga reader's view geometry: pure functions, no DOM.
//
// The spread is laid out fitted whole and centred in the viewport (the
// layout); a view shows it at `zoom`, moved by (`x`, `y`): a layout point p
// is on screen at p * zoom + (x, y), all in CSS px. Zoom 1 is the spread
// fitted whole. `box` is the row of pages in the layout: the part that must
// never leave blank space on screen.

/** The zoom-out limit: the spread fitted whole. */
export const MIN_ZOOM = 1;

/** The zoom-in limit, in every orientation. */
export const MAX_ZOOM = 5;

function clampZoom(zoom) {
  return Math.min(MAX_ZOOM, Math.max(MIN_ZOOM, zoom));
}

/** The translation on one axis: centred if the scaled row fits the screen,
 * else kept from showing blank space beyond either edge. */
function clampAxis(translation, start, size, zoom, screen) {
  const scaled = size * zoom;
  if (scaled <= screen) {
    return (screen - scaled) / 2 - start * zoom;
  }
  return Math.min(0 - start * zoom, Math.max(screen - (start + size) * zoom, translation));
}

/** [view] with its zoom within the limits and its row on screen. */
export function clampView(view, box, viewport) {
  const zoom = clampZoom(view.zoom);
  return {
    zoom,
    x: clampAxis(view.x, box.left, box.width, zoom, viewport.width),
    y: clampAxis(view.y, box.top, box.height, zoom, viewport.height),
  };
}

/** The view a spread opens at: fitted whole, or at the row's width with its
 * top at the top of the screen when [fitWidth]. */
export function defaultView(box, viewport, fitWidth) {
  if (!fitWidth) {
    return clampView({ zoom: 1, x: 0, y: 0 }, box, viewport);
  }
  const zoom = clampZoom(viewport.width / box.width);
  return clampView(
    { zoom, x: 0 - box.left * zoom, y: 0 - box.top * zoom },
    box,
    viewport
  );
}

/** [view] at [zoom], the layout point under the screen point ([px], [py])
 * staying under it as far as the bounds allow. */
export function zoomAround(view, zoom, px, py, box, viewport) {
  const target = clampZoom(zoom);
  const ratio = target / view.zoom;
  return clampView(
    { zoom: target, x: px - (px - view.x) * ratio, y: py - (py - view.y) * ratio },
    box,
    viewport
  );
}

/** [view] moved by ([dx], [dy]) as far as the bounds allow. */
export function panBy(view, dx, dy, box, viewport) {
  return clampView({ zoom: view.zoom, x: view.x + dx, y: view.y + dy }, box, viewport);
}

/** Whether the row's left and right edges are on screen. */
export function edgesOnScreen(view, box, viewport) {
  return {
    left: box.left * view.zoom + view.x >= -0.5,
    right: (box.left + box.width) * view.zoom + view.x <= viewport.width + 0.5,
  };
}

/** Whether [view] is at the zoom of the default view [def]. */
export function isDefaultZoom(view, def) {
  return Math.abs(view.zoom - def.zoom) < 0.01;
}

/** Where a double-tap at ([px], [py]) goes: in from the default zoom,
 * back to the default view from any other. */
export function doubleTapView(view, def, px, py, box, viewport) {
  if (!isDefaultZoom(view, def)) {
    return def;
  }
  return zoomAround(view, Math.min(MAX_ZOOM, 2.5 * def.zoom), px, py, box, viewport);
}

/** One frame of a fling: [view] moved along ([vx], [vy]) px/ms for [dt] ms
 * as far as the bounds allow, and the velocity left. An edge stops its
 * axis; a frame timed before the release (a negative [dt]) does nothing. */
export function flingStep(view, vx, vy, dt, box, viewport) {
  const time = Math.min(Math.max(dt, 0), 50);
  if (time === 0) {
    return { view, vx, vy };
  }
  const moved = panBy(view, vx * time, vy * time, box, viewport);
  const decay = Math.pow(0.995, time);
  return {
    view: moved,
    vx: moved.x === view.x ? 0 : vx * decay,
    vy: moved.y === view.y ? 0 : vy * decay,
  };
}

/** The view [progress] of the way from [from] to [to], easing out; before
 * the start it is [from], past the end [to]. */
export function easeView(from, to, progress) {
  if (progress <= 0) {
    return { ...from };
  }
  if (progress >= 1) {
    return { ...to };
  }
  const eased = 1 - Math.pow(1 - progress, 3);
  const along = (a, b) => a + (b - a) * eased;
  return { zoom: along(from.zoom, to.zoom), x: along(from.x, to.x), y: along(from.y, to.y) };
}
