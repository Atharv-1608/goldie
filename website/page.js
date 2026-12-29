{
const $ = id => document.getElementById(id);
const picture = src => new Promise(done => { const i = new Image(); i.onload = () => done(i); i.src = src; });
const dogPictures = picture('art/goldie.webp');

/** Goldie in a meadow. The small canvas around the dog moves with it, so little is drawn. */
function meadow(cv, dog, width, start) {
  const box = cv.parentElement, c = cv.getContext('2d'), dpr = Math.min(2, devicePixelRatio || 1);
  let sheet, first, w = 0;
  const fit = () => {
    const W = box.clientWidth; w = width(W); dog.scale(w / 1120);
    cv.width = w * 1.1 * dpr; cv.height = w * .66 * dpr; cv.style.width = w * 1.1 + 'px'; cv.style.height = w * .66 + 'px';
    dog.low = w * .4; dog.high = Math.max(dog.low + 1, W - w * .4);
    if (start) { dog.x = W * start(W); start = null; }
    dog.move(0); go();
  };
  const go = play(cv, 34.5, dt => {
    if (!sheet && !first) return false;
    if (sheet) dog.update(dt);
    c.setTransform(dpr, 0, 0, dpr, 0, 0); c.clearRect(0, 0, w * 1.1, w * .66);
    drawDog(c, dog, sheet ? FRAMES : { ...FRAMES, at: { sit: [[0, 0, FRAMES.w, FRAMES.h, 0, 0]] } }, sheet || first, w * .55, w * .645, w / FRAMES.w);
    cv.style.transform = `translateX(${dog.x - w * .55}px)`;
    return !!sheet && !dog.still;
  });
  if (dog.act === 'sit') picture('art/first.webp').then(i => { first = i; go(); });
  dogPictures.then(i => { sheet = i; go(); });
  const size = new ResizeObserver(fit); size.observe(box);
  const calm = () => matchMedia('(prefers-reduced-motion:reduce)').matches;
  return {
    go,
    hit: (x, y) => { const up = box.clientHeight - parseFloat(getComputedStyle(cv).bottom) - y; return Math.abs(x - dog.frontX) < w * (dog.pose === 'lie' || dog.act === 'walk' ? .36 : .17) && up > -10 && up < w * (dog.still ? .27 : .6); },
    hearts() {
      for (let i = 0; i < 3; i++) {
        const h = document.createElement('img'); h.className = 'heart'; h.alt = ''; h.src = "data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 22'%3E%3Cpath fill='%23ff5a5f' d='M12 21C5 15.5 1 11.8 1 7.2 1 3.7 3.7 1 7 1c2 0 3.9 1 5 2.6C13.1 2 15 1 17 1c3.3 0 6 2.7 6 6.2 0 4.6-4 8.3-11 13.800z'/%3E%3C/svg%3E";
        h.style.left = dog.frontX + (i - 1) * w * .07 + 'px'; h.style.bottom = parseFloat(getComputedStyle(cv).bottom) + w * (dog.pose === 'lie' ? .25 : .55) + 'px'; box.append(h);
        h.animate([{ opacity: 0, transform: 'translateY(12px) scale(.5)' }, { opacity: 1, offset: .25 }, { opacity: 0, transform: `translateY(-70px)` }], { duration: calm() ? 1 : 1400, delay: i * 130, fill: 'both' }).onfinish = () => h.remove();
      }
    },
    throwTo(x, y) {
      box.querySelector('.ball')?.remove();
      const b = document.createElement('img'), side = x > dog.x ? -1 : 1; b.className = 'ball'; b.alt = '';
      b.src = "data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 40 40'%3E%3Cdefs%3E%3CradialGradient id='g' cx='.35' cy='.3'%3E%3Cstop stop-color='%23f1fb86'/%3E%3Cstop offset='1' stop-color='%23b5d62a'/%3E%3C/radialGradient%3E%3C/defs%3E%3Ccircle cx='20' cy='20' r='19' fill='url(%23g)'/%3E%3Cpath d='M6 7c9 7 9 19 0 26M34 7c-9 7-9 19 0 26' fill='none' stroke='%23fff' stroke-width='3'/%3E%3C/svg%3E";
      b.style.left = x + 'px'; b.style.top = y + 'px'; box.append(b);
      const at = (dx, dy, turn, offset, easing) => ({ transform: `translate(${side * dx}px,${-dy}px) rotate(${side * turn}deg)`, offset, easing });
      b.animate([at(230, 210, 520, 0, 'cubic-bezier(.5,0,.9,.5)'), at(130, 0, 330, .34, 'cubic-bezier(.1,.6,.5,1)'), at(85, 70, 220, .5, 'cubic-bezier(.5,0,.9,.5)'), at(45, 0, 120, .67, 'cubic-bezier(.1,.6,.5,1)'), at(27, 18, 70, .77, 'cubic-bezier(.5,0,.9,.5)'), at(12, 0, 30, .87, 'ease-out'), at(0, 0, 0, 1)], { duration: calm() ? 1 : 1700 });
      dog.goTo(x); this.go();
    },
  };
}

// The first screen: click the grass for a ball, click Goldie for a hello.
{
  const dog = new Dog(.4, 0, 900), box = $('top');
  const m = meadow($('field'), dog, W => Math.max(300, Math.min(500, W * .34)), W => W > 820 ? .56 : .3); let last = performance.now();
  box.addEventListener('click', e => {
    if (e.target.closest('a,button')) return;
    const r = box.getBoundingClientRect(), x = e.clientX - r.left, y = e.clientY - r.top; last = performance.now();
    if (m.hit(x, y)) { m.hearts(); dog.target = null; dog.wake(); dog.rest(); if (dog.act === 'sit') { dog.elapsed = 0; dog.time = 5; } m.go(); }
    else if (y > r.height - $('field').offsetHeight * .8) (document.querySelector('.tip')?.remove(), m.throwTo(x, Math.min(r.height - 26, Math.max(r.height - $('field').offsetHeight * .42, y))));
  });
  // A nap after a quiet minute, and up again when the pointer moves.
  setInterval(() => { if (performance.now() - last > 60000 && !dog.napping && dog.pose !== 'lie') dog.nap(); }, 5000);
  for (const t of ['pointermove', 'scroll']) addEventListener(t, () => { last = performance.now(); if (dog.still) { dog.wake(); m.go(); } }, { passive: true });
}

// Asleep at the bottom of the page. Nothing is drawn unless someone wakes Goldie.
{
  const dog = new Dog(.4, 0, 900); dog.set('sleep', 88); dog.low = 0;
  const m = meadow($('bed'), dog, W => Math.max(300, Math.min(520, W * .36)), W => W > 820 ? .56 : .5);
  const box = $('bed').parentElement; box.addEventListener('click', e => { const r = box.getBoundingClientRect(); if (e.target.closest('a') || !dog.still || !m.hit(e.clientX - r.left, e.clientY - r.top)) return; m.hearts(); dog.wake(); m.go(); setTimeout(() => { dog.nap(); m.go(); }, 3500); });
}

// After the download click, say what to do next.
{
  const next = $('next');
  $('mac-only').hidden = /Mac/.test(navigator.platform) && !navigator.maxTouchPoints;
  for (const b of document.querySelectorAll('[data-get]')) b.addEventListener('click', () => setTimeout(() => next.showModal(), 350));
  $('close').addEventListener('click', () => next.close());
  $('show').addEventListener('click', () => next.close());
  next.addEventListener('click', e => { if (e.target === next) next.close(); });
}

// The app's Done button changes its words under the pointer.
for (const b of document.querySelectorAll('.dark')) {
  const t = b.querySelector('span'), words = t.textContent;
  for (const [on, off] of [['pointerenter', 'pointerleave'], ['focus', 'blur']]) {
    b.addEventListener(on, e => { if (e.pointerType !== 'touch') t.textContent = b.dataset.hover; });
    b.addEventListener(off, () => { t.textContent = words; });
  }
}
// The pretend Mac, with the dog and the reminders as they are in the app.
{
  const mac = $('mac'), cv = $('real'), c = cv.getContext('2d'), pop = $('pop'), dpr = Math.min(2, devicePixelRatio || 1);
  const dog = new Dog(.24, 0, 900); let scale = .24, sheet, asked = false, next = 'water', placed = false;
  const fit = () => {
    const w = 1120 * scale, W = mac.clientWidth; dog.scale(scale);
    cv.width = w * 1.1 * dpr; cv.height = w * .66 * dpr; cv.style.width = w * 1.1 + 'px'; cv.style.height = w * .66 + 'px';
    dog.low = w * .36; dog.high = Math.max(dog.low + 1, W - w * .36);
    if (!placed && W) { placed = true; dog.x = W * (W > 800 ? .5 : .42); }
    dog.move(0); place(); go();
  };
  const place = () => {
    if (pop.hidden) return;
    const W = mac.clientWidth, w = pop.offsetWidth, x = Math.max(6, Math.min(W - w - 6, dog.frontX - w / 2));
    pop.style.transform = `translate(${x}px,${-(parseFloat(getComputedStyle(cv).bottom) + 1120 * scale * .575 + 12)}px)`;
    pop.style.setProperty('--tail', Math.max(26, Math.min(w - 26, dog.frontX - x)) + 'px');
  };
  const go = play(mac, 34.5, dt => {
    if (!sheet || mac.classList.contains('off')) return false;
    dog.update(dt);
    const w = 1120 * scale; c.setTransform(dpr, 0, 0, dpr, 0, 0); c.clearRect(0, 0, w * 1.1, w * .66);
    drawDog(c, dog, FRAMES, sheet, w * .55, w * .645, w / FRAMES.w);
    cv.style.transform = `translateX(${dog.x - w * .55}px)`;
    if (dog.held && dog.act === 'sit' && asked && pop.hidden) { pop.hidden = false; place(); }
    $('nap').textContent = dog.napping || dog.pose === 'lie' && dog.act !== 'wake' ? 'Wake Up' : 'Take a Nap';
    return !dog.still;
  });
  const remind = () => {
    if (asked) return;
    const water = next === 'water'; asked = true; next = water ? 'break' : 'water';
    $('popT').textContent = water ? 'Water time!' : 'Break time!'; $('popD').textContent = water ? 'Take a few sips.' : 'Stand up and stretch.';
    $('done').dataset.hover = water ? 'I drank!' : 'I did it!';
    const p = $('prop'); p.src = `art/popup-${water ? 'glass' : 'bone'}.png`; p.width = water ? 30 : 42; p.height = water ? 33 : 27;
    mac.classList.add('reminding'); $('remind').disabled = $('nap').disabled = true; dog.hold(); go();
  };
  const finish = () => { asked = false; pop.hidden = true; $('done').classList.remove('fall'); $('done').querySelector('span').textContent = 'Done'; mac.classList.remove('reminding'); $('remind').disabled = $('nap').disabled = false; dog.release(); go(); };
  $('done').addEventListener('click', () => { if ($('done').classList.contains('fall')) return; $('done').classList.add('fall'); setTimeout(finish, 620); });
  $('remind').addEventListener('click', remind);
  $('nap').addEventListener('click', () => { dog.napping || dog.pose === 'lie' && dog.act !== 'wake' ? dog.wake() : dog.nap(); go(); });
  const open = v => { $('menu').hidden = !v; $('paw').setAttribute('aria-expanded', v); };
  $('paw').addEventListener('click', () => open($('menu').hidden));
  mac.addEventListener('keydown', e => { if (e.key === 'Escape' && !$('menu').hidden) { open(false); $('paw').focus(); } });
  $('on').addEventListener('change', e => { const on = e.target.checked; if (!on && asked) finish(); mac.classList.toggle('off', !on); $('nap').disabled = $('remind').disabled = !on; go(); });
  for (const b of mac.querySelectorAll('[data-size]')) b.addEventListener('click', () => { scale = +b.dataset.size; mac.querySelectorAll('[data-size]').forEach(o => o.setAttribute('aria-pressed', o === b)); fit(); });
  const clock = () => { $('clock').textContent = new Date().toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' }); }; clock(); setInterval(clock, 20000);
  // Stepped corners, like in the app.
  const s = [[0, 10], [2, 10], [2, 6], [4, 6], [4, 4], [6, 4], [6, 2], [10, 2], [10, 0]], far = v => `calc(100% - ${v}px)`;
  pop.querySelector('.scene').style.clipPath = `polygon(${[...s.map(([x, y]) => `${x}px ${y}px`), ...[...s].reverse().map(([x, y]) => `${far(x)} ${y}px`), ...s.map(([x, y]) => `${far(x)} ${far(y)}`), ...[...s].reverse().map(([x, y]) => `${x}px ${far(y)}`)].join()})`;
  const size = new ResizeObserver(fit); size.observe(mac);
  if (innerWidth > 820) open(true);
  new IntersectionObserver((e, me) => { if (e.some(x => x.isIntersecting)) { me.disconnect(); dogPictures.then(i => { sheet = i; remind(); go(); }); } }, { rootMargin: '300px' }).observe(mac);
}
}
