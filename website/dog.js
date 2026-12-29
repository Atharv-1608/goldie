// Goldie's behaviour, ported from DogBrain.swift in the Mac app, plus drawing from one picture sheet.
class Dog {
  constructor(scale, low, high) {
    this.scale(scale); this.low = low; this.high = high;
    this.x = (low + high) / 2; this.right = true;
    this.elapsed = 0; this.sleepAfter = Infinity; this.held = false; this.napping = false; this.target = null;
    this.sit(1.2);
  }
  /** The artwork is 1120 wide; one loop of the walk covers 621 and the sitting dog is 89 ahead of the middle. */
  scale(s) { this.stride = 621 * s; this.front = 89 * s; }
  get pose() { return { walk: 'walk', down: 'sit', sit: 'sit', up: 'sit', step: 'start', turn: 'turn', lie: 'lie', sleep: 'lie', wake: 'lie' }[this.act]; }
  get frontX() { return this.x + (this.right ? 1 : -1) * this.front; }
  get still() { return this.act === 'sleep'; }
  between(a, b) { return a + (b - a) * Math.random(); }
  set(act, place = 0) { this.act = act; this.place = place; }
  move(d) { this.x = Math.min(this.high, Math.max(this.low, this.x + (this.right ? d : -d))); }
  sit(time) { this.set('sit', 73); this.dir = 1; this.elapsed = 0; this.time = time; }

  nap() { if (this.act === 'lie' || this.act === 'sleep') return; this.napping = true; this.target = null; this.rest(); }
  wake() { this.napping = false; if (this.act === 'lie' || this.act === 'sleep') this.act = 'wake'; }
  hold() { this.held = true; this.wake(); this.rest(); }
  release() { this.held = false; this.elapsed = 0; this.time = .6; }
  goTo(x) { this.target = Math.min(this.high, Math.max(this.low, x)); this.wake(); this.rest(); if (this.act === 'sit') { this.elapsed = 0; this.time = .5; } }
  rest() {
    if (this.act === 'walk') this.left = Math.min(this.left, 39 - this.place);
    else if (this.act === 'up') { this.turns = false; this.place = Math.min(73, this.place); this.act = 'down'; }
  }
  update(dt) {
    this.elapsed += dt;
    const n = dt * 34.5;
    switch (this.act) {
      case 'walk': {
        const s = Math.min(this.left, n * Math.min(1, .6 + .05 * Math.min(this.gone, this.left)));
        this.gone += s; this.left -= s; this.place = (this.place + s) % 39; this.move(s * this.stride / 39);
        if (this.left < .01) this.set('down');
        break;
      }
      case 'down': {
        const s = Math.min(n, 73 - this.place), far = p => p < 4 ? (p - 4) * .012 : 75 / 621 * (1 - (1 - Math.min(1, (p - 4) / 23)) ** 2);
        this.move((far(this.place + s) - far(this.place)) * this.stride); this.place += s;
        if (this.place >= 72.99) { this.sit(this.between(4, 9)); this.arrived?.(); }
        break;
      }
      case 'sit':
        if (this.napping && !this.held) { this.place -= dt * 26; if (this.place <= 73) { this.napping = false; this.set('lie'); } break; }
        this.place += dt * 10 * this.dir;
        if (this.place >= 88) { this.place = 88; this.dir = -1; } else if (this.place <= 73) { this.place = 73; this.dir = 1; }
        if (!this.held && this.elapsed >= this.time) this.leave();
        break;
      case 'lie': this.place = Math.min(88, this.place + dt * 26); if (this.place === 88) this.act = 'sleep'; break;
      case 'wake': this.place -= n; if (this.place <= 0) this.sit(1.2); break;
      case 'up':
        if (this.turns) { this.place = Math.max(73, this.place - n); if (this.place === 73) { this.turns = false; this.set('turn'); } break; }
        this.place -= n * (this.place > 47 ? 2.2 : 1.5);
        if (this.place <= 15) this.set('step');
        break;
      case 'step': {
        const next = Math.min(6, this.place + n);
        this.move((next * next - this.place * this.place) / 36 * .045 * this.stride); this.place = next;
        if (next === 6) {
          const most = Math.max(1, this.loops(this.right));
          this.set('walk', 3); this.gone = 0; this.left = Math.min(most, this.plan || 2 + Math.floor(Math.random() * 5)) * 39 - 3; this.plan = 0;
          if (this.held || this.napping) this.rest();
        }
        break;
      }
      case 'turn':
        this.place += n;
        if (this.place >= 8) { this.x = Math.min(this.high, Math.max(this.low, this.turned)); this.right = !this.right; if (this.held || this.napping) this.sit(4); else this.set('up', 73); }
    }
  }
  get turned() { return this.x + (this.right ? 2 : -2) * this.front; }
  loops(right) {
    const from = right === this.right ? this.x : this.turned;
    if (from < this.low || from > this.high) return 0;
    return Math.max(0, Math.floor(((right ? this.high - from : from - this.low) - 2 * this.front - .2 * this.stride) / this.stride));
  }
  leave() {
    const r = this.loops(true), l = this.loops(false);
    let right = Math.random() * (r + l) < r;
    if (this.target !== null) {
      const gap = this.target - this.frontX; this.target = null; right = gap > 0;
      this.plan = Math.round((Math.abs(gap) - .15 * this.stride) / this.stride);
      if (this.plan < 1 || !(right ? r : l)) { this.plan = 0; this.sit(6); this.arrived?.(); return; }
    } else if (!(r + l)) return this.sit(5);
    this.turns = right !== this.right; this.act = 'up';
  }
}

/** Draws the dog with the middle of its picture at x and its paws at y. k is canvas pixels per picture pixel. */
function drawDog(c, dog, set, sheet, x, y, k) {
  const list = set.at[dog.pose], step = set.step[dog.pose], i = Math.max(0, Math.min(list.length - 1, Math.floor(dog.place / step)));
  const [sx, sy, w, h, ox, oy] = list[i], nudge = dog.act === 'walk' ? (i * step - dog.place) / 39 * dog.stride : 0;
  const lying = dog.pose === 'lie' ? dog.place / 88 : 0, facing = dog.act === 'sit' || dog.act === 'turn' || (dog.pose === 'sit' && dog.place > 30);
  c.save();
  c.translate(x, y);
  if (!dog.right) c.scale(-1, 1);
  const W = set.w * k;
  const at = facing ? W * .08 : W * .05 * lying, wide = W * (facing ? .2 : .33 + .06 * lying);
  const g = c.createRadialGradient(0, 0, wide * .2, 0, 0, wide * 1.1); g.addColorStop(0, '#0b2a1066'); g.addColorStop(1, '#0b2a1000');
  c.save(); c.translate(at, -W * .008); c.scale(1, W * .034 / wide); c.fillStyle = g; c.beginPath(); c.arc(0, 0, wide * 1.1, 0, 7); c.fill(); c.restore();
  const px = nudge + (ox - set.w / 2) * k, py = (oy - set.h * .977) * k;
  c.drawImage(sheet, sx, sy, w, h, px, py, w * k, h * k);
  c.restore();
}

/** Calls frame(dt) while the element is on screen and frame returns true. Returns a function that starts it again. */
function play(el, rate, frame) {
  let seen = false, id = 0, last = 0;
  const calm = matchMedia('(prefers-reduced-motion:reduce)');
  const tick = now => {
    id = 0;
    if (!seen || document.hidden) return;
    const dt = (now - last) / 1000;
    if (dt < 1 / rate - .004) { id = requestAnimationFrame(tick); return; }
    last = now;
    if (frame(calm.matches ? 0 : Math.min(dt, .1)) && !calm.matches) id = requestAnimationFrame(tick);
  };
  const go = () => { if (!id && seen && !document.hidden) { last = performance.now() - 1000 / rate; id = requestAnimationFrame(tick); } };
  new IntersectionObserver(e => { seen = e[e.length - 1].isIntersecting; go(); }).observe(el);
  document.addEventListener('visibilitychange', go);
  calm.addEventListener('change', go);
  return go;
}
