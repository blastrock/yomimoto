// The manga reader page. It shows one volume, served at ../volume/
// (volume.mokuro and images/<img_path>), and talks to the app through the
// `mokuroHost` JavaScript handler (events) and `window.mokuroHost`
// (commands). See MokuroBridge in the app. It stores nothing: the app
// says which page to open and is told about every page change.
//
// Outside the app, `?debug=1` logs events to the console instead; commands
// can be called as `await mokuroHost.<command>({...})`.

import {
  createCanvasMeasurer,
  layoutLines,
  lineTransform,
  processLine,
} from './mokuro-layout.js';
import {
  clampView,
  defaultView,
  doubleTapView,
  easeView,
  edgesOnScreen,
  flingStep,
  panBy,
  zoomAround,
} from './view.js';
import { createGestureRecogniser } from './gestures.js';

/** Must equal MokuroBridge.protocolVersion in the app. */
export const PROTOCOL_VERSION = 5;

const params = new URLSearchParams(location.search);
const debug = params.get('debug') === '1';

document.documentElement.dataset.theme =
  params.get('theme') === 'dark' ? 'dark' : 'light';

// ---------------------------------------------------------------------------
// Talking to the app

let platformReady;

function whenPlatformReady() {
  platformReady ??= new Promise((resolve) => {
    if (window.flutter_inappwebview?._platformReady) {
      resolve();
      return;
    }
    window.addEventListener('flutterInAppWebViewPlatformReady', () => resolve(), {
      once: true,
    });
  });
  return platformReady;
}

async function send(message) {
  if (!window.flutter_inappwebview) {
    if (debug) {
      console.log('mokuroHost', JSON.stringify(message));
    }
    return;
  }
  await whenPlatformReady();
  try {
    await window.flutter_inappwebview.callHandler('mokuroHost', message);
  } catch (error) {
    console.error('mokuroHost: failed to send', message.type, error);
  }
}

// ---------------------------------------------------------------------------
// Text

/** The overlay's font, as reader.css sets it. */
const FONT = "'Noto Sans JP', 'Noto Sans CJK JP', sans-serif";

let measurer;

/** Text advance in em, for mokuro-reader's line layout. */
function measure(text) {
  measurer ??= createCanvasMeasurer(FONT);
  return measurer(text);
}

/** The rendered lines of a block and where each starts in their join. */
function blockText(block) {
  const lines = (block.lines ?? []).map(processLine);
  const starts = [];
  let length = 0;
  for (const line of lines) {
    starts.push(length);
    length += line.length;
  }
  return { lines, starts, text: lines.join('') };
}

// ---------------------------------------------------------------------------
// Volume and spreads

let volume;
let spreads = [];
let current = 0;
// The page the reader is on, which a spread does not tell: the page opened
// or gone to, or the first page of the spread turned to. Rotating the
// device re-pairs the pages around it.
let anchor = 0;
// Pages marked as pairs, by their first page: each is shown with the next
// one. Forgotten with the volume.
let pairs = new Set();
let shownPages = [];
// The shown spread's pages, as one key: a change is a turn the app is told
// about.
let shownKey = '';
// The shown spread's row at zoom 1 and whether it opens at its width: what
// its view is bounded by.
let shownLayout;
let shownBlock;
// Whether a render is under way, and whether another was asked for
// meanwhile.
let rendering = false;
let renderAgain = false;

function isLandscape() {
  return matchMedia('(orientation: landscape)').matches;
}

/** One page per spread, but a page marked in [marks] with the next one. */
function pairPages(count, marks) {
  const result = [];
  for (let i = 0; i < count; i++) {
    if (marks.has(i) && i + 1 < count) {
      result.push([i, i + 1]);
      i++;
    } else {
      result.push([i]);
    }
  }
  return result;
}

function spreadOf(page) {
  const index = spreads.findIndex((spread) => spread.includes(page));
  return index === -1 ? 0 : index;
}

function imageUrl(imgPath) {
  return '../volume/images/' + imgPath.split('/').map(encodeURIComponent).join('/');
}

function buildPage(index) {
  const data = volume.pages[index];
  const page = document.createElement('div');
  page.className = 'page';
  page.style.width = `${data.img_width}px`;
  page.style.height = `${data.img_height}px`;

  const img = document.createElement('img');
  img.alt = '';
  img.decoding = 'async';
  img.addEventListener('error', () => (img.style.visibility = 'hidden'));
  img.src = imageUrl(data.img_path);
  page.append(img);

  for (const block of data.blocks ?? []) {
    page.append(buildBlock(block, index));
  }
  return page;
}

function buildBlock(block, pageIndex) {
  const [x1, y1, x2, y2] = block.box;
  const element = document.createElement('div');
  element.className = 'block';
  element.style.left = `${x1}px`;
  element.style.top = `${y1}px`;
  element.style.width = `${x2 - x1}px`;
  element.style.height = `${y2 - y1}px`;
  element.style.fontSize = `${block.font_size}px`;
  element.style.writingMode = block.vertical ? 'vertical-rl' : 'horizontal-tb';

  const { lines, starts, text } = blockText(block);
  // Each line on its printed line, as mokuro-reader lays it out; null when
  // the block has no usable line quads, which keeps the block-level layout.
  const layouts = block.lines_coords ? layoutLines(block, lines, measure) : null;
  if (layouts) {
    element.classList.add('perLine');
  }

  const paragraph = document.createElement('p');
  lines.forEach((line, i) => {
    const span = document.createElement('span');
    span.className = 'line';
    span.dataset.start = String(starts[i]);
    span.textContent = line;
    if (layouts) {
      placeLine(span, layouts[i]);
    }
    paragraph.append(span);
  });
  element.append(paragraph);

  element.mokuro = { page: pageIndex, text };
  return element;
}

/** Give [span] its size and spacing from [layout]; where it goes is set by
 * positionLines once it is laid out. A hidden line (a duplicate the OCR
 * captured twice) keeps its text, so that offsets in the block's text do not
 * shift, but takes no room. */
function placeLine(span, layout) {
  span.classList.add('positionedLine');
  if (layout.hidden) {
    span.style.display = 'none';
    return;
  }
  span.style.fontSize = `${layout.fontSize}px`;
  if (layout.letterSpacing) {
    span.style.letterSpacing = `${layout.letterSpacing}px`;
  }
  if (layout.wrap) {
    span.classList.add('wrappedLine');
    span.style.width = `${layout.width}px`;
    span.style.height = `${layout.height}px`;
  }
  span.dataset.targetLeft = String(layout.left);
  span.dataset.targetTop = String(layout.top);
  span.dataset.inset = String(layout.inset || 0);
  span.dataset.rotation = String(layout.rotation || 0);
  span.dataset.boxWidth = String(layout.width);
  span.dataset.boxHeight = String(layout.height);
}

/** Move every positioned line of [container] onto its quad: mokuro-reader's
 * positionPerLine. Offsets are layout values in image px, untouched by the
 * page's scale and by a transform already set, so this can run again. All
 * lines are measured before any is moved. */
function positionLines(container) {
  const spans = [...container.querySelectorAll('.positionedLine')].filter(
    (span) => span.style.display !== 'none'
  );
  const naturals = spans.map((span) => ({
    left: span.offsetLeft,
    top: span.offsetTop,
    width: span.offsetWidth,
    height: span.offsetHeight,
  }));
  spans.forEach((span, i) => {
    const data = span.dataset;
    const rotation = Number(data.rotation) || 0;
    const { transform, origin } = lineTransform({
      natural: naturals[i],
      target: { left: Number(data.targetLeft), top: Number(data.targetTop) },
      box: rotation
        ? { width: Number(data.boxWidth), height: Number(data.boxHeight) }
        : undefined,
      inset: Number(data.inset) || 0,
      rotation,
      vertical: span.closest('.block').style.writingMode === 'vertical-rl',
    });
    span.style.transform = transform;
    span.style.transformOrigin = origin;
  });
}

/**
 * Lay the current spread out, fitted to the viewport, off the page. `decoded`
 * settles once its images are decoded, or have failed to. `box` is the row
 * at zoom 1, in layout px; `fitWidth`, whether it opens at its width rather
 * than fitted whole: a single page in landscape.
 */
function buildSpread() {
  const pages = spreads[current];
  const height = Math.max(...pages.map((i) => volume.pages[i].img_height));
  const widths = pages.map(
    (i) => (volume.pages[i].img_width * height) / volume.pages[i].img_height
  );
  const totalWidth = widths.reduce((a, b) => a + b, 0);
  const viewportWidth = document.documentElement.clientWidth;
  const viewportHeight = document.documentElement.clientHeight;
  const fit = Math.min(viewportWidth / totalWidth, viewportHeight / height);
  const box = {
    left: (viewportWidth - totalWidth * fit) / 2,
    top: (viewportHeight - height * fit) / 2,
    width: totalWidth * fit,
    height: height * fit,
  };
  const fitWidth = pages.length === 1 && isLandscape();

  const slots = pages.map((index) => {
    const data = volume.pages[index];
    const scale = (fit * height) / data.img_height;
    const slot = document.createElement('div');
    slot.className = 'slot';
    slot.style.width = `${data.img_width * scale}px`;
    slot.style.height = `${data.img_height * scale}px`;
    const page = buildPage(index);
    page.style.transform = `scale(${scale})`;
    slot.append(page);
    return slot;
  });
  const decoded = Promise.allSettled(
    slots.map((slot) => slot.querySelector('img').decode())
  );
  return { pages, slots, decoded, box, fitWidth };
}

function spreadKey(spread) {
  return spread.pages.join();
}

/**
 * Show the current spread. Different pages than the ones shown wait for
 * the app's reply to `turn` first, so that
 * an e-ink panel can be readied for it: its images are decoded before, so
 * the frame drawn after the reply is the whole spread. A render asked for
 * meanwhile is folded into this one, without a second `turn`.
 */
async function render() {
  if (rendering) {
    renderAgain = true;
    return;
  }
  rendering = true;
  try {
    let turned = false;
    let spread;
    do {
      renderAgain = false;
      spread = buildSpread();
      await spread.decoded;
      const isTurn = spreadKey(spread) !== shownKey;
      if (isTurn && !turned && !renderAgain) {
        turned = true;
        await send({ type: 'turn' });
      }
    } while (renderAgain);
    showSlots(spread);
  } finally {
    rendering = false;
  }
}

function showSlots(spread) {
  const { pages, slots, box, fitWidth } = spread;
  const container = document.getElementById('spread');
  hideBlock();
  stopMotion();
  container.replaceChildren(...slots);
  const key = spreadKey(spread);
  shownLayout = { key, box, fitWidth };
  // Its own view, bounded anew: the layout may have changed since.
  setView(currentView());

  requestAnimationFrame(() => positionLines(container));
  document.fonts.ready.then(() => positionLines(container));

  preload(current + 1);
  preload(current - 1);

  if (key !== shownKey) {
    shownKey = key;
    shownPages = pages;
    // Once painted, so that the app can uncover the screen.
    requestAnimationFrame(() =>
      requestAnimationFrame(() =>
        send({ type: 'page', pages, count: volume.pages.length })
      )
    );
  }
}

function preload(spreadIndex) {
  for (const index of spreads[spreadIndex] ?? []) {
    new Image().src = imageUrl(volume.pages[index].img_path);
  }
}

function showSpread(index, page) {
  const clamped = Math.max(0, Math.min(spreads.length - 1, index));
  anchor = page ?? spreads[clamped][0];
  if (clamped === current && shownPages.length > 0) {
    return;
  }
  current = clamped;
  render();
}

function relayout() {
  spreads = pairPages(volume.pages.length, pairs);
  current = spreadOf(anchor);
  render();
}

/** A new orientation forgets every view; other resizes keep them. */
function onResize() {
  const landscape = isLandscape();
  if (landscape !== layoutLandscape) {
    layoutLandscape = landscape;
    views.clear();
  }
  relayout();
}

// ---------------------------------------------------------------------------
// Views

// Each spread's view, by spread key, for the open volume: the only record
// of its zoom and position. Showing a spread draws it from here, and every
// gesture writes here.
const views = new Map();
// The orientation the views were made for.
let layoutLandscape = false;
// The running momentum or animation's frame request.
let motion;
// How fast the spread is moving, in px/ms: Infinity while animating.
let motionSpeed = 0;

/** Below this speed, in px/ms, a fling no longer visibly moves: a touch
 * then is a tap again. */
const VISIBLE_SPEED = 0.1;

function viewport() {
  return {
    width: document.documentElement.clientWidth,
    height: document.documentElement.clientHeight,
  };
}

function shownDefault() {
  return defaultView(shownLayout.box, viewport(), shownLayout.fitWidth);
}

/** The shown spread's view: its own, or its default if it has none. */
function currentView() {
  return views.get(shownLayout.key) ?? shownDefault();
}

/** Bound [view], make it the shown spread's and draw it. */
function setView(view) {
  if (!shownLayout) {
    return;
  }
  const bounded = clampView(view, shownLayout.box, viewport());
  views.set(shownLayout.key, bounded);
  document.getElementById('spread').style.transform =
    `translate(${bounded.x}px, ${bounded.y}px) scale(${bounded.zoom})`;
}

/** While the spread moves it is drawn as one image, sharp again at rest. */
function setMoving(moving) {
  document.getElementById('spread').classList.toggle('moving', moving);
}

function stopMotion() {
  if (motion !== undefined) {
    cancelAnimationFrame(motion);
    motion = undefined;
  }
  motionSpeed = 0;
  setMoving(false);
}

function endMotion() {
  motion = undefined;
  motionSpeed = 0;
  setMoving(false);
}

/** Carry a released pan on at ([vx], [vy]) px/ms, slowing down, until it
 * is slow or stopped by the edges. */
function fling(vx, vy) {
  stopMotion();
  if (Math.hypot(vx, vy) < VISIBLE_SPEED) {
    return;
  }
  setMoving(true);
  motionSpeed = Math.hypot(vx, vy);
  let last = performance.now();
  const step = (now) => {
    const next = flingStep(currentView(), vx, vy, now - last, shownLayout.box, viewport());
    last = Math.max(last, now);
    setView(next.view);
    ({ vx, vy } = next);
    motionSpeed = Math.hypot(vx, vy);
    if (motionSpeed < 0.02) {
      endMotion();
      return;
    }
    motion = requestAnimationFrame(step);
  };
  motion = requestAnimationFrame(step);
}

/** Move to [target] over [duration] ms, easing out. */
function animateTo(target, duration = 200) {
  stopMotion();
  setMoving(true);
  motionSpeed = Infinity;
  const from = currentView();
  const begin = performance.now();
  const step = (now) => {
    const progress = (now - begin) / duration;
    setView(easeView(from, target, progress));
    if (progress >= 1) {
      endMotion();
      return;
    }
    motion = requestAnimationFrame(step);
  };
  motion = requestAnimationFrame(step);
}

// ---------------------------------------------------------------------------
// The overlay

function showBlock(block) {
  if (shownBlock === block) {
    return;
  }
  hideBlock();
  shownBlock = block;
  block.classList.add('shown');
}

function hideBlock() {
  clearHighlight();
  shownBlock?.classList.remove('shown');
  shownBlock = undefined;
}

/** Name of the looked-up word's highlight, coloured by reader.css. */
const HIGHLIGHT_NAME = 'mokuro-host-lookup';

/** A WebView older than 105 has no `CSS.highlights` and shows none. */
function clearHighlight() {
  CSS.highlights?.delete(HIGHLIGHT_NAME);
}

/** The text node and offset of the character under (x, y), if any. */
function caretFromPoint(x, y) {
  const range = document.caretRangeFromPoint(x, y);
  if (!range || range.startContainer.nodeType !== Node.TEXT_NODE) {
    return undefined;
  }
  const node = range.startContainer;
  let offset = range.startOffset;
  // The caret lands *after* a character when its second half is tapped.
  if (offset > 0) {
    const previous = new Range();
    previous.setStart(node, offset - 1);
    previous.setEnd(node, offset);
    const box = previous.getBoundingClientRect();
    if (box.left <= x && box.right >= x && box.top <= y && box.bottom >= y) {
      offset -= 1;
    }
  }
  return { node, offset };
}

/** Where [offset] of a block's joined text is in its line spans. */
function locate(block, offset, isEnd) {
  const spans = [...block.querySelectorAll('.line')];
  for (const span of spans) {
    const start = Number(span.dataset.start);
    const node = span.firstChild;
    const length = node?.data.length ?? 0;
    if (node && (isEnd ? offset <= start + length : offset < start + length)) {
      return { node, offset: offset - start };
    }
  }
  return undefined;
}

// ---------------------------------------------------------------------------
// Input

/** The text under (x, y): its block and the offset of the character in the
 * block's text, if a character of a block is there. */
function textAt(x, y) {
  const element = document.elementFromPoint(x, y);
  const block = element?.closest('.block');
  if (!block) {
    return undefined;
  }
  const caret = caretFromPoint(x, y);
  const line = caret?.node.parentElement?.closest('.line');
  if (!line || !block.contains(line)) {
    return undefined;
  }
  const offset = Number(line.dataset.start) + caret.offset;
  return offset < block.mokuro.text.length ? { block, offset } : undefined;
}

/** The tap zones: the outer quarters of the screen, not the zoomed page. */
function zoneOf(x) {
  const width = document.documentElement.clientWidth;
  if (x < width * 0.25) {
    return 'next';
  }
  return x > width * 0.75 ? 'prev' : 'middle';
}

function onTap({ x, y }) {
  const point = { x: Math.round(x), y: Math.round(y) };
  const hit = textAt(x, y);
  if (hit) {
    window.getSelection()?.removeAllRanges();
    showBlock(hit.block);
    send({
      type: 'tap',
      text: hit.block.mokuro.text,
      offset: hit.offset,
      page: hit.block.mokuro.page,
      ...point,
    });
    return;
  }

  if (shownBlock) {
    hideBlock();
    window.getSelection()?.removeAllRanges();
    send({ type: 'tap', text: '', offset: -1, page: -1, ...point });
    return;
  }

  switch (zoneOf(x)) {
    case 'next':
      nextPage();
      break;
    case 'prev':
      prevPage();
      break;
    default:
      send({ type: 'menu' });
  }
}

// Which edges of the row were on screen when the finger went down: a swipe
// turns the page only away from an edge that was already reached.
let edgesAtDown = { left: true, right: true };

/** Stop the spread; true if it was visibly moving, which makes this touch
 * no tap. */
function onDown() {
  const stopped = motionSpeed > VISIBLE_SPEED;
  stopMotion();
  if (shownLayout) {
    edgesAtDown = edgesOnScreen(currentView(), shownLayout.box, viewport());
  }
  return stopped;
}

function onPan({ dx, dy }) {
  if (!shownLayout) {
    return;
  }
  setMoving(true);
  setView(panBy(currentView(), dx, dy, shownLayout.box, viewport()));
}

function onPanEnd({ dx, dy, vx, vy }) {
  setMoving(false);
  if (Math.abs(dx) > 50 && Math.abs(dx) > 2 * Math.abs(dy)) {
    // Right to left: the next page is on the left, brought in by a swipe
    // towards the right.
    if (dx > 0 && edgesAtDown.left) {
      nextPage();
      return;
    }
    if (dx < 0 && edgesAtDown.right) {
      prevPage();
      return;
    }
  }
  if (shownLayout) {
    fling(vx, vy);
  }
}

function onPinch({ scale, cx, cy, dcx, dcy }) {
  if (!shownLayout) {
    return;
  }
  setMoving(true);
  const view = currentView();
  const box = shownLayout.box;
  // Around where the fingers were, then along with them.
  const zoomed = zoomAround(view, view.zoom * scale, cx - dcx, cy - dcy, box, viewport());
  setView(panBy(zoomed, dcx, dcy, box, viewport()));
}

function onDoubleTap({ x, y }) {
  if (!shownLayout) {
    return;
  }
  animateTo(
    doubleTapView(currentView(), shownDefault(), x, y, shownLayout.box, viewport())
  );
}

function onDragZoom({ factor, x, y }) {
  if (!shownLayout) {
    return;
  }
  setMoving(true);
  const view = currentView();
  setView(zoomAround(view, view.zoom * factor, x, y, shownLayout.box, viewport()));
}

const recogniser = createGestureRecogniser({
  zoneOf,
  isText: (x, y) => textAt(x, y) !== undefined,
  schedule: (fn, ms) => {
    const timer = setTimeout(fn, ms);
    return () => clearTimeout(timer);
  },
  onDown,
  onTap,
  onDoubleTap,
  onPan,
  onPanEnd,
  onPinch,
  onPinchEnd: () => setMoving(false),
  onDragZoom,
  onDragZoomEnd: () => setMoving(false),
});

function pointerOf(event) {
  return {
    id: event.pointerId,
    x: event.clientX,
    y: event.clientY,
    t: event.timeStamp,
    primary: event.isPrimary,
  };
}

function onSelectionChange() {
  const selection = window.getSelection();
  if (!selection || selection.isCollapsed || !selection.anchorNode) {
    return;
  }
  const anchor =
    selection.anchorNode instanceof Element
      ? selection.anchorNode
      : selection.anchorNode.parentElement;
  const block = anchor?.closest('.block');
  if (block) {
    showBlock(block);
  }
}

// ---------------------------------------------------------------------------
// Commands

async function nextPage() {
  // Past the last spread, the app closes the volume: the spread shown, not
  // one a turn is still on its way to.
  const last = spreads.length - 1;
  if (current === last && spreadOf(shownPages[0]) === last) {
    send({ type: 'end' });
    return;
  }
  showSpread(current + 1);
}

async function prevPage() {
  showSpread(current - 1);
}

async function goToPage({ page }) {
  showSpread(spreadOf(Number(page)), Number(page));
}

/**
 * Show the current page with the next one, or, on a pair, alone again. A
 * new pair drops the one it overlaps: the next page's.
 */
async function togglePair() {
  const page = spreads[current][0];
  if (spreads[current].length === 2) {
    pairs.delete(page);
  } else if (page + 1 < volume.pages.length) {
    pairs.delete(page + 1);
    pairs.add(page);
  } else {
    return;
  }
  anchor = page;
  relayout();
}

/** Highlight part of the shown block's text. It is not selected: Android keeps
 * the taps made inside a selection for itself. */
async function highlight({ start, length }) {
  if (!shownBlock) {
    return;
  }
  const from = locate(shownBlock, Number(start), false);
  const to = locate(shownBlock, Number(start) + Number(length), true);
  if (!from || !to) {
    return;
  }
  const range = new Range();
  range.setStart(from.node, from.offset);
  range.setEnd(to.node, to.offset);
  CSS.highlights?.set(HIGHLIGHT_NAME, new Highlight(range));
}

async function clearSelection() {
  clearHighlight();
  window.getSelection()?.removeAllRanges();
}

async function clearOverlay() {
  window.getSelection()?.removeAllRanges();
  hideBlock();
}

async function getSelectedText() {
  return (window.getSelection()?.toString() ?? '').replace(/\n/g, '').trim();
}

window.mokuroHost = {
  nextPage,
  prevPage,
  goToPage,
  togglePair,
  highlight,
  clearSelection,
  clearOverlay,
  getSelectedText,
};

// ---------------------------------------------------------------------------
// Start

async function start() {
  const response = await fetch('../volume/volume.mokuro');
  volume = await response.json();
  send({ type: 'ready', protocolVersion: PROTOCOL_VERSION });

  spreads = pairPages(volume.pages.length, pairs);
  const page = Math.max(0, Math.min(volume.pages.length - 1, Number(params.get('page')) || 0));
  current = spreadOf(page);
  anchor = page;
  render();

  layoutLandscape = isLandscape();
  document.addEventListener('pointerdown', (e) => recogniser.down(pointerOf(e)));
  document.addEventListener('pointermove', (e) => recogniser.move(pointerOf(e)));
  document.addEventListener('pointerup', (e) => recogniser.up(pointerOf(e)));
  document.addEventListener('pointercancel', (e) => recogniser.cancel(pointerOf(e)));
  document.addEventListener('selectionchange', onSelectionChange);
  window.addEventListener('resize', onResize);
}

start().catch((error) => console.error('mokuro reader:', error));
