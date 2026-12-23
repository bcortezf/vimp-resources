// Run from the repository root with node tests/trainer-pad.js.
// Feed the Lua controller messages into the actual trainer page.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

class Element {
  constructor() { this.children = []; }
  set innerHTML(value) { this.html = value; this.children = []; }
  get innerHTML() { return this.html; }
  appendChild(el) { this.children.push(el); }
  addEventListener() {}
  scrollIntoView() {}
  querySelector() { return null; }
}
const listeners = {}, nodes = {}, calls = [];
let now = 1000;
const context = {
  performance: { now: () => now },
  document: {
    getElementById(id) { return nodes[id] ??= new Element(); },
    createElement() { return new Element(); }
  },
  window: { addEventListener(name, cb) { listeners[name] = cb; } },
  fetch(url, request) {
    calls.push([url.split('/').pop(), JSON.parse(request.body)]);
    return Promise.resolve({ text: () => '{}' });
  }
};
vm.runInNewContext(fs.readFileSync('resources/vimp-trainer/html/app.js', 'utf8'), context);
const send = data => listeners.message({ data });
const pad = (key, up = false) => send({ type: 'pad', key, up });
const state = {
  locale: 'en', rights: { player: true }, opts: { noclip: false, padCombo: 1 },
  gamepad: true, padCombos: ['RB + D-pad down']
};
send({ type: 'open', state });
assert.match(nodes.keys.innerHTML, /RB \+ D-pad down/);
pad('Enter');
assert.match(nodes.crumbs.innerHTML, /Player/);
pad('ArrowDown');
pad('ArrowDown');
assert.match(nodes.detail.innerHTML, /L3/);
pad('Enter');
pad('Enter', true);
assert.deepEqual(calls, [['action', { id: 'noclip', value: true }]]);
pad('Backspace');
pad('Backspace', true);
assert.equal(nodes.menu.hidden, false);
pad('Backspace');
assert.equal(nodes.menu.hidden, false);
pad('Backspace', true);
assert.equal(nodes.menu.hidden, true);
pad('Enter');
assert.deepEqual(calls.slice(1), [['close', {}]]);
send({ type: 'open', state });
function pressF1(repeat) {
  const e = { key: 'F1', repeat, preventDefault() {} };
  listeners.keydown(e);
  listeners.keyup(e);
}
pressF1(false);
assert.equal(nodes.menu.hidden, false);
now += 500;
pressF1(true);
assert.equal(nodes.menu.hidden, false);
pressF1(false);
assert.equal(nodes.menu.hidden, true);
console.log('PASS: controller menu, English hints, noclip selection, back and close on release');
