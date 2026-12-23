// vimp-trainer's menu. The client script (client.lua) sends `open`, `close`, `state` and `toast` messages;
// every choice goes back to its 'action' callback, whose answer brings the new state.
'use strict';

const $ = (id) => document.getElementById(id);
const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'vimp-trainer';
const arr = (x) => (Array.isArray(x) ? x : []);
const pad = (n) => String(n).padStart(2, '0');
const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[c]);

let S = null;                       // the state client.lua sent
let D = {
  vehicles: [], looks: [], weapons: [], regions: [], categories: [], locations: [],
  scenarios: { groups: [], list: [] }, weathers: [],
};
const I18N = {
  en: {
    flight: 'Close the menu to fly. Move with <b>WASD</b> or the left stick. Look with the mouse or right stick. Rise / descend with Space / Ctrl or A / B. Hold Shift or press and hold the left stick (L3) for boost.',
    main: 'Main', player: 'Player', vehicles: 'Vehicles', teleport: 'Teleport', weapons: 'Weapons', world: 'World',
    misc: 'Misc', settings: 'Settings', anims: 'Animations', driving: 'Driving', weatherAll: 'All weather', heal: 'Heal', god: 'God mode',
    noclip: 'Noclip', jumpStrength: 'Jump strength', driveWp: 'Drive to waypoint', driveWander: 'Cruise (wander)',
    driveStop: 'Stop auto-drive', scenarioStop: 'Stop animation', moreWeather: 'More weather types',
    admins: 'admins', keysMove: 'move', keysSelect: 'select', keysChange: 'change', keysBack: 'back', keysClose: 'close',
  },
  es: {
    flight: 'Cierra el menú para volar. Muévete con <b>WASD</b> o el stick izquierdo. Mira con el ratón o el stick derecho. Sube y baja con Espacio / Ctrl o A / B. Mantén pulsado Mayús o el stick izquierdo (L3) para acelerar.',
    main: 'Principal', player: 'Jugador', vehicles: 'Vehículos', teleport: 'Teletransporte', weapons: 'Armas',
    world: 'Mundo', misc: 'Varios', settings: 'Ajustes', anims: 'Animaciones', driving: 'Conducción', weatherAll: 'Todo el clima',
    heal: 'Curar', god: 'Modo dios', noclip: 'Noclip', jumpStrength: 'Fuerza de salto', driveWp: 'Conducir al waypoint',
    driveWander: 'Paseo automático', driveStop: 'Parar auto-conducción', scenarioStop: 'Parar animación',
    moreWeather: 'Más tipos de clima', admins: 'admins', keysMove: 'mover', keysSelect: 'elegir', keysChange: 'cambiar',
    keysBack: 'atrás', keysClose: 'cerrar',
  },
};
const t = (k) => ((S && I18N[S.locale]) || I18N.en)[k] || I18N.en[k] || k;
const title = (s) => String(s).replace(/(^|[\s-])([a-z])/g, (m, a, b) => a + b.toUpperCase());
const MAX_FOUND = 80;
let stack = [{ page: 'main', sel: 0 }];
let editing = false;                // a text field is open in the selected row
const pick = { hour: 12, minute: 0, wanted: 0, rain: null, wind: null }; // what the choice rows are about to set
let rows = [];

function post(name, body) {
  return fetch(`https://${RES}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body || {}) })
    .then((r) => r.text())
    .then((t) => { try { return JSON.parse(t); } catch (e) { return {}; } });
}

function act(id, value) {
  return post('action', { id, value }).then((r) => {
    if (r.state) S = r.state;
    if (r.text) toast(r.text, r.ok === false ? 'error' : 'info');
    render();
  });
}

function toast(text, kind) {
  const box = $('toasts');
  const t = document.createElement('div');
  t.className = 'toast ' + (kind || 'info');
  t.textContent = text;
  box.appendChild(t);
  while (box.children.length > 3) box.firstChild.remove();
  setTimeout(() => { t.classList.add('leaving'); setTimeout(() => t.remove(), 300); }, 3600);
}

// ---- pages ----------------------------------------------------------------------------------------
const link = (label, to, hint, detail) => ({ type: 'link', label, to, hint, detail });
const action = (label, run, hint, detail) => ({ type: 'action', label, run, hint, detail });
const toggle = (label, get, set, detail) => ({ type: 'toggle', label, get, set, detail });
const head = (label) => ({ type: 'head', label });
const input = (label, placeholder, submit, detail) => ({ type: 'input', label, placeholder, submit, detail });
const choice = (label, values, get, change, run, detail) => ({ type: 'choice', label, values, get, change, run, detail });

function worldLine() {
  const w = S.world;
  if (!w) return 'The server has not set the world: each game keeps its own clock and weather.';
  const weather = w.weather ? (S.weathers[arr(S.weatherIds).indexOf(w.weather)] || w.weather) : "the game's own";
  return `Now <b>${pad(w.hour)}:${pad(w.minute)}</b>, ${w.frozen ? 'frozen' : 'running'}, weather <b>${esc(weather)}</b>.`;
}

const PAGES = {
  main: () => {
    const r = [
      link(t('player'), 'player', '', 'Health, god mode, noclip, movement, wanted level.'),
      link(t('vehicles'), 'vehicles', '', 'Make a vehicle and drive it; everyone sees it.'),
      link(t('teleport'), 'teleport', '', 'Waypoint, players, places, coordinates.'),
      link(t('weapons'), 'weapons', '', 'Weapon sets and ammo.'),
      link(t('world'), 'world', S.rights.world ? '' : t('admins'), 'Time, weather, rain and wind for the whole server.'),
    ];
    if (arr(D.scenarios.list).length) {
      r.push(link(t('anims'), 'anims', String(D.scenarios.list.length), 'In-place scenarios (Kerosene catalog). Get out of a vehicle first.'));
    }
    r.push(link(t('misc'), 'misc', '', 'Position and speed on screen, radio, camera.'));
    r.push(link(t('settings'), 'settings', '', 'The key and the controller chord that open the menu.'));
    return { title: t('main'), rows: r };
  },

  player: () => ({ title: t('player'), rows: [
    action(t('heal'), () => act('heal'), '', 'Full health and vitals.'),
    toggle('God mode', () => S.opts.god, (v) => act('god', v), 'Nothing hurts you.'),
    toggle(t('noclip'), () => S.opts.noclip, (v) => act('noclip', v), t('flight')),
    head('Movement'),
    toggle('Fast run', () => S.opts.fastRun, (v) => act('fastRun', v)),
    choice('Run speed', arr(S.runRates).map((x) => 'x' + x), () => S.opts.runRate - 1,
      (d) => { const n = arr(S.runRates).length; act('runRate', ((S.opts.runRate - 1 + d + n) % n) + 1); }, () => act('fastRun', !S.opts.fastRun), '<b>← →</b> choose; <b>Enter</b> turns fast run on or off.'),
    toggle('Unlimited stamina', () => S.opts.stamina, (v) => act('stamina', v)),
    toggle('Super jump', () => S.opts.superJump, (v) => act('superJump', v), 'A normal jump throws you up and forward.'),
    choice(t('jumpStrength'), arr(S.jumpProfiles), () => (S.opts.jumpProfile || 2) - 1,
      (d) => { const n = arr(S.jumpProfiles).length; act('jumpProfile', ((S.opts.jumpProfile - 1 + d + n) % n) + 1); }, () => {},
      'Super jump and vehicle jump use this strength. <b>← →</b> to change.'),
    action('Launch up', () => act('launch'), '', 'Straight up, about 30 m. Turn god mode on first.'),
    toggle('No ragdoll', () => S.opts.noRagdoll, (v) => act('noRagdoll', v), 'Hits and falls do not knock you down.'),
    head('Wanted level'),
    action('Clear wanted level', () => act('wanted')),
    toggle('Never wanted', () => S.opts.neverWanted, (v) => act('neverWanted', v)),
    toggle('Police ignore you', () => S.opts.policeIgnore, (v) => act('policeIgnore', v)),
    choice('Set wanted level', ['0', '1', '2', '3', '4', '5'], () => pick.wanted, (d) => { pick.wanted = (pick.wanted + d + 6) % 6; }, () => act('setWanted', pick.wanted), '<b>← →</b> choose, <b>Enter</b> sets it.'),
  ] }),

  vehicles: () => {
    const r = [head('Make one')];
    r.push(input('Search', 'Part of a name', (t) => { if (t.trim()) { stack.push({ page: 'vehq:' + t.trim().toLowerCase(), sel: 0 }); render(); } }, 'Looks in every class.'));
    arr(D.vehicles).forEach((c, i) => r.push(link(c.name, 'cat:' + i, String(arr(c.models).length))));
    r.push(input('By model key', '0xAB8A9425D879B1C4', (t) => act('spawnKey', t), 'GTA VI names models by 64-bit keys. Your last trainer vehicle goes when you make another.'));
    r.push(head('This vehicle'));
    r.push(action('Repair', () => act('repair'), '', 'Engine, body, tyres and dirt.'));
    r.push(action('Put back on its wheels', () => act('flip')));
    r.push(toggle('Vehicle god mode', () => S.opts.vehGod, (v) => act('vehGod', v)));
    r.push(toggle('Auto repair', () => S.opts.vehAutoRepair, (v) => act('vehAutoRepair', v), 'Repairs the vehicle you are in twice a second.'));
    r.push(toggle('Seatbelt', () => S.opts.seatbelt, (v) => act('seatbelt', v), 'You never fall off a bike or fly through the windscreen.'));
    r.push(link('Driving', 'driving', '', 'Engine power, boost, stop, jump.'));
    r.push(link('Doors, lights and engine', 'carparts', '', 'The others see doors and lights too.'));
    if (arr(D.looks).length) r.push(link('Looks', 'looks', '', 'Paint, window tint, neon, wheels and rims.'));
    r.push(action('Delete the trainer vehicle', () => act('deleteCar')));
    if (S.vehicleModel) r.push(action("This vehicle's model", () => toast(S.vehicleModel), '', `Model key <code>${esc(S.vehicleModel)}</code>: add it to <b>config.lua</b> to list it.`));
    return { title: 'Vehicles', rows: r };
  },

  teleport: () => {
    const r = [action('To the waypoint', () => act('waypoint'), '', 'Set a waypoint on the map first.')];
    r.push(link('Locations', 'locs', String(arr(D.locations).length), 'Named places all over Leonida.'));
    r.push(link('To a player', 'players', S.rights.goTo ? String(arr(S.players).length) : 'off', 'Stand beside another player.'));
    r.push(action('Back', () => act('undo'), S.canUndo ? '' : 'none', 'Where you were before the last teleport.'));
    r.push(action('Into the nearest vehicle', () => act('nearestCar'), '', 'Within 50 m: the wheel when it is free, else a free seat.'));
    r.push(head('Step'));
    r.push(action('Forward 5 m', () => act('step', { fwd: 5, up: 0 }), '', 'Through a door or a wall.'));
    r.push(action('Up 5 m', () => act('step', { fwd: 0, up: 5 })));
    r.push(action('Down 5 m', () => act('step', { fwd: 0, up: -5 })));
    if (arr(S.places).length) r.push(head('Places'));
    arr(S.places).forEach((p, i) => r.push(action(p.name, () => act('place', i + 1))));
    r.push(head('My places'));
    arr(S.myPlaces).forEach((p, i) => r.push(Object.assign(action(p.name, () => act('myPlace', i + 1), '',
      `${p.x.toFixed(1)}, ${p.y.toFixed(1)}, ${p.z.toFixed(1)} · <b>Delete</b> forgets it.`), { forget: () => act('forgetPlace', i + 1) })));
    r.push(input('Save this position', 'Name', (t) => act('savePlace', t), 'Kept on this PC, for every server.'));
    r.push(input('Go to coordinates', 'x, y, z', (t) => act('coords', t), 'Leave z out to land on the ground.'));
    return { title: 'Teleport', rows: r };
  },

  weapons: () => ({ title: 'Weapons', rows: [
    ...(arr(D.weapons).length ? [head('One by one')] : []),
    ...arr(D.weapons).map((c, i) => link(c.name, 'wcat:' + i, String(arr(c.weapons).length))),
    head('Weapon sets'),
    ...arr(S.loadouts).map((n, i) => action(n, () => act('loadout', i + 1), 'give')),
    head('Ammo'),
    action('Refill this weapon', () => act('ammo')),
    toggle('Infinite ammo', () => S.opts.infAmmo, (v) => act('infAmmo', v), 'No reloading either.'),
  ] }),

  world: () => {
    if (!S.rights.world) {
      return { title: 'World', rows: [action('Locked on this server', () => {}, '', 'Time and weather are for everyone, so they need <code>vimp.trainer.world</code>. ' + worldLine())] };
    }
    const w = S.world || {};
    const setPick = () => act('time', { hour: pick.hour, minute: pick.minute });
    const hours = [...Array(24).keys()];
    const minutes = [0, 15, 30, 45];
    const r = [
      head('Time'),
      choice('Hour', hours.map(pad), () => pick.hour, (d) => { pick.hour = (pick.hour + d + 24) % 24; }, setPick, '<b>← →</b> choose, <b>Enter</b> sets it for everyone. ' + worldLine()),
      choice('Minute', minutes.map(pad), () => minutes.indexOf(pick.minute), (d) => { pick.minute = minutes[(minutes.indexOf(pick.minute) + d + 4) % 4]; }, setPick, '<b>Enter</b> sets the time for everyone.'),
      action('Morning', () => act('time', { hour: 7, minute: 0 }), '07:00'),
      action('Noon', () => act('time', { hour: 12, minute: 0 }), '12:00'),
      action('Sunset', () => act('time', { hour: 19, minute: 30 }), '19:30'),
      action('Midnight', () => act('time', { hour: 0, minute: 0 }), '00:00'),
      toggle('Freeze time', () => !!w.frozen, (v) => act('freeze', v), worldLine()),
      head('Weather'),
    ];
    arr(S.weathers).forEach((n, i) => r.push(action(n, () => act('weather', i + 1), w.weather && arr(S.weatherIds)[i] === w.weather ? 'now' : '', worldLine())));
    if (arr(S.weatherExt).length > arr(S.weathers).length) {
      r.push(link(t('moreWeather'), 'weatherAll', String(arr(S.weatherExt).length), 'Full list from Kerosene (46 types in this build).'));
    }
    r.push(action("The game's own weather", () => act('weatherReset'), w.weather ? '' : 'now'));
    const level = (list, now) => { const i = arr(list).findIndex((x) => (x.value === false ? now == null : x.value === now)); return i < 0 ? 0 : i; };
    r.push(head('Rain and wind'));
    r.push(choice('Rain', arr(S.rains).map((x) => x.name), () => pick.rain ?? level(S.rains, w.rain),
      (d) => { const n = arr(S.rains).length; pick.rain = ((pick.rain ?? level(S.rains, w.rain)) + d + n) % n; }, () => act('rain', (pick.rain ?? level(S.rains, w.rain)) + 1), '<b>← →</b> choose, <b>Enter</b> sets it for everyone.'));
    r.push(choice('Wind', arr(S.winds).map((x) => x.name), () => pick.wind ?? level(S.winds, w.wind),
      (d) => { const n = arr(S.winds).length; pick.wind = ((pick.wind ?? level(S.winds, w.wind)) + d + n) % n; }, () => act('wind', (pick.wind ?? level(S.winds, w.wind)) + 1), '<b>← →</b> choose, <b>Enter</b> sets it for everyone.'));
    return { title: 'World', rows: r };
  },

  driving: () => ({ title: t('driving'), rows: [
    choice('Engine power', arr(S.powers).map((x) => 'x' + x), () => S.opts.power - 1,
      (d) => { const n = arr(S.powers).length; act('power', ((S.opts.power - 1 + d + n) % n) + 1); }, () => {}, '<b>← →</b> change it. It stays for every vehicle you drive.'),
    action(t('driveWp'), () => act('driveWp'), '', 'Uses <code>TaskVehicleDriveToCoord</code> toward the map waypoint. You stay in the seat.'),
    action(t('driveWander'), () => act('driveWander'), '', 'The game picks a route; good for a quick ride.'),
    action(t('driveStop'), () => act('driveStop'), S.driveActive ? 'on' : '', 'Clears driving tasks on your ped.'),
    head('Shortcuts'),
    action('Speed boost', () => act('car', 'boost'), '+54 km/h'),
    action('Stop', () => act('car', 'stop'), '', 'Stops dead.'),
    action('Jump', () => act('car', 'jump')),
    action('Fix tyres', () => act('car', 'tyres')),
  ] }),

  anims: () => {
    const r = [
      input('Search', 'Part of a name', (text) => {
        if (text.trim()) { stack.push({ page: 'scenq:' + text.trim().toLowerCase(), sel: 0 }); render(); }
      }, 'Names from Kerosene\'s scenario list.'),
      action(t('scenarioStop'), () => act('scenarioStop')),
      head('Groups'),
    ];
    arr(D.scenarios.groups).forEach((n, i) => {
      const c = D.scenarios.list.filter((x) => x.group === i + 1).length;
      if (c) r.push(link(n, 'sceng:' + (i + 1), String(c)));
    });
    if (!arr(D.scenarios.list).length) r.push(action('No animations loaded', () => {}));
    return { title: t('anims'), rows: r };
  },

  weatherAll: () => {
    if (!S.rights.world) {
      return { title: t('weatherAll'), rows: [action('Locked on this server', () => {}, '', worldLine())] };
    }
    const w = S.world || {};
    const r = [
      input('Search', 'Weather name', (text) => {
        if (text.trim()) { stack.push({ page: 'weatherq:' + text.trim().toLowerCase(), sel: 0 }); render(); }
      }, String(arr(S.weatherExt).length) + ' types from Kerosene weather list.'),
    ];
    arr(S.weatherExt).forEach((n, i) => r.push(action(n, () => act('weatherExt', i + 1),
      w.weather && arr(S.weatherExtIds)[i] === w.weather ? 'now' : '', worldLine())));
    return { title: t('weatherAll'), rows: r };
  },

  carparts: () => ({ title: 'Doors, lights and engine', rows: [
    action('Open all doors', () => act('car', 'doorsOpen')),
    action('Close all doors', () => act('car', 'doorsShut')),
    action('Lock doors', () => act('car', 'lock')),
    action('Unlock doors', () => act('car', 'unlock')),
    action('Lights on', () => act('car', 'lightsOn')),
    action('Lights as the game sets them', () => act('car', 'lightsAuto')),
    action('Engine on', () => act('car', 'engineOn')),
    action('Engine off', () => act('car', 'engineOff')),
  ] }),

  players: () => {
    if (!S.rights.goTo) return { title: 'Players', rows: [action('Off on this server', () => {}, '', 'The server set <code>vimp_trainer_goto 0</code>; with <code>vimp.trainer.goto</code> you still can.')] };
    const r = arr(S.players).map((p) => action(p.name, () => act('gotoPlayer', p.id), '#' + p.id, 'They are told you came.'));
    if (!r.length) r.push(action('Nobody else is here', () => {}));
    r.push(action('Refresh the list', () => act('refreshPlayers')));
    return { title: 'Players', rows: r };
  },

  looks: () => ({ title: 'Looks', rows: arr(D.looks).map((s, i) => link(s.name, 'look:' + i, String(arr(s.options).length),
    'A new one replaces the last. The game cannot take one off again. Whether the others see it is not checked yet.')) }),

  locs: () => {
    const r = [
      input('Search', 'Part of a name', (t) => { if (t.trim()) { stack.push({ page: 'locq:' + t.trim().toLowerCase(), sel: 0 }); render(); } }, 'Names and districts.'),
      link('Nearest to you', 'locnear', '', 'The 25 closest places.'),
      head('Regions'),
    ];
    arr(D.regions).forEach((n, i) => r.push(link(n, 'locr:' + (i + 1), String(D.locations.filter((p) => p[4] === i + 1).length))));
    return { title: 'Locations', rows: r };
  },

  settings: () => {
    const next = (cur, n, d) => (((cur + d) % n) + n) % n;  // a 0-based index, wrapping
    const keys = arr(S.openKeys);
    const r = [choice('Menu key', keys, () => S.opts.openKey - 1, (d) => act('openKey', next(S.opts.openKey - 1, keys.length, d) + 1),
      () => {}, '<b>← →</b> choose the keyboard key that opens and closes the menu.')];
    if (S.gamepad) {
      const combos = ['Off'].concat(arr(S.padCombos));
      r.push(choice('Controller chord', combos, () => S.opts.padCombo, (d) => act('padCombo', next(S.opts.padCombo, combos.length, d)),
        () => {}, 'Hold the first button, then press the second (LB + RB: either order). <b>Off</b>: the controller still drives the menu once the key opened it.'));
    }
    return { title: t('settings'), rows: r };
  },

  misc: () => ({ title: 'Misc', rows: [
    toggle('Show position', () => S.opts.showCoords, (v) => act('hud', { what: 'showCoords', on: v }), 'x, y, z at the bottom right, also with the menu closed.'),
    toggle('Speedometer', () => S.opts.showSpeed, (v) => act('hud', { what: 'showSpeed', on: v }), 'km/h at the bottom right.'),
    action('Next radio track', () => act('radioNext')),
    action('Stop camera shake', () => act('camShake')),
    action('Clear screen effects', () => act('screenFx')),
  ] }),
};

// A place's row. Positions are community-placed: the detail says what is known about it.
function placeRow(i) {
  const p = D.locations[i];
  const flags = p[7] ? ` · ${esc(p[7].replace(/,/g, ', '))}` : '';
  return action(p[0], () => act('location', i + 1), '', `${esc(p[6])} · ${esc(D.categories[p[5] - 1] || '')}${flags}. You land on the ground there.`);
}
const vehRow = (m, i, j) => action(title(m.name), () => act('spawn', { cat: i + 1, i: j + 1 }), '', `Model <code>${esc(m.name)}</code>, key <code>${esc(m.key)}</code>.`);
const none = (rows, text) => (rows.length ? rows : [action(text, () => {})]);

function pageOf(name) {
  const [kind, a, b] = name.split(':');
  const rest = name.slice(kind.length + 1);
  if (kind === 'cat') {
    const i = Number(a);
    const c = arr(D.vehicles)[i] || { name: '?', models: [] };
    return { title: c.name, rows: arr(c.models).map((m, j) => vehRow(m, i, j)) };
  }
  if (kind === 'vehq') {
    const r = [];
    arr(D.vehicles).forEach((c, i) => arr(c.models).forEach((m, j) => { if (r.length < MAX_FOUND && m.name.toLowerCase().includes(rest)) r.push(vehRow(m, i, j)); }));
    return { title: `"${rest}"`, rows: none(r, 'No vehicle by that name') };
  }
  if (kind === 'wcat') {
    const c = arr(D.weapons)[Number(a)] || { name: '?', weapons: [] };
    const rows = arr(c.weapons).map((n, k) => action(n, () => act('weapon', { cat: Number(a) + 1, i: k + 1 }), 'give', 'It goes to your weapon wheel with ammo.'));
    rows.push(action('All of these', () => act('weapon', { cat: Number(a) + 1 }), String(rows.length)));
    return { title: c.name, rows };
  }
  if (kind === 'look') {
    const s = arr(D.looks)[Number(a)] || { name: '?', options: [] };
    return { title: s.name, rows: arr(s.options).map((n, k) => action(n, () => act('look', { slot: Number(a) + 1, option: k + 1 }))) };
  }
  if (kind === 'locq') {
    const r = [];
    D.locations.forEach((p, i) => { if (r.length < MAX_FOUND && (p[0].toLowerCase().includes(rest) || p[6].toLowerCase().includes(rest))) r.push(placeRow(i)); });
    return { title: `"${rest}"`, rows: none(r, 'No place by that name') };
  }
  if (kind === 'locnear') {
    const at = S.pos || { x: 0, y: 0 };
    const d = D.locations.map((p, i) => [Math.hypot(p[1] - at.x, p[2] - at.y), i]).sort((x, y) => x[0] - y[0]).slice(0, 25);
    return { title: 'Nearest', rows: none(d.map(([m, i]) => Object.assign(placeRow(i), { hint: m < 1000 ? Math.round(m) + ' m' : (m / 1000).toFixed(1) + ' km' })), 'No places') };
  }
  if (kind === 'sceng') {
    const g = Number(a);
    const rows = [];
    D.scenarios.list.forEach((x, i) => {
      if (x.group === g) rows.push(action(x.name, () => act('scenario', { i: i + 1 })));
    });
    return { title: D.scenarios.groups[g - 1] || '?', rows: none(rows, 'No animations') };
  }
  if (kind === 'scenq') {
    const r = [];
    D.scenarios.list.forEach((x, i) => {
      if (r.length < MAX_FOUND && x.name.toLowerCase().includes(rest)) {
        r.push(action(x.name, () => act('scenario', { i: i + 1 })));
      }
    });
    return { title: `"${rest}"`, rows: none(r, 'No animation by that name') };
  }
  if (kind === 'weatherq') {
    const r = [];
    arr(S.weatherExt).forEach((n, i) => {
      if (r.length < MAX_FOUND && n.toLowerCase().includes(rest)) {
        r.push(action(n, () => act('weatherExt', i + 1), '', worldLine()));
      }
    });
    return { title: `"${rest}"`, rows: none(r, 'No weather by that name') };
  }
  if (kind === 'locr') {
    const r = Number(a);
    if (b) {
      const rows = [];
      D.locations.forEach((p, i) => { if (p[4] === r && p[5] === Number(b)) rows.push(placeRow(i)); });
      return { title: D.categories[Number(b) - 1] || '?', rows: none(rows, 'No places') };
    }
    const rows = [];
    arr(D.categories).forEach((n, c) => {
      const count = D.locations.filter((p) => p[4] === r && p[5] === c + 1).length;
      if (count) rows.push(link(n, `locr:${r}:${c + 1}`, String(count)));
    });
    return { title: D.regions[r - 1] || '?', rows: none(rows, 'No places') };
  }
  return (PAGES[name] || PAGES.main)();
}

const selectable = (r) => r && r.type !== 'head';

// ---- drawing --------------------------------------------------------------------------------------
function render() {
  if (!S || $('menu').hidden) return;
  const top = stack[stack.length - 1];
  const page = pageOf(top.page);
  rows = page.rows;
  if (!selectable(rows[top.sel])) top.sel = rows.findIndex(selectable);
  if (top.sel >= rows.length) top.sel = Math.max(0, rows.length - 1);

  $('crumbs').innerHTML = stack.map((s) => `<span>${esc(pageOf(s.page).title)}</span>`).join('');
  const list = $('items');
  list.innerHTML = '';
  rows.forEach((r, i) => {
    const li = document.createElement('li');
    li.className = 'item' + (r.type === 'head' ? ' head-row' : '') + (i === top.sel ? ' sel' : '');
    if (r.type === 'head') {
      li.textContent = r.label;
    } else if (r.type === 'input' && editing && i === top.sel) {
      li.innerHTML = `<input class="field" placeholder="${esc(r.placeholder || '')}" spellcheck="false">`;
    } else {
      let right = '';
      if (r.type === 'link') right = (r.hint ? `<span class="hint">${esc(r.hint)}</span>` : '') + '<i class="go"></i>';
      else if (r.type === 'toggle') right = `<span class="tog${r.get() ? ' on' : ''}">${r.get() ? 'ON' : 'OFF'}</span>`;
      else if (r.type === 'choice') right = `<span class="choice"><span class="arr" data-d="-1">◀</span>${esc(r.values[r.get()] ?? '')}<span class="arr" data-d="1">▶</span></span>`;
      else if (r.type === 'input') right = '<span class="hint">type</span>';
      else if (r.hint) right = `<span class="hint">${esc(r.hint)}</span>`;
      li.innerHTML = `<span class="label">${esc(r.label)}</span>${right}`;
    }
    li.addEventListener('mousemove', () => { if (selectable(r) && top.sel !== i && !editing) { top.sel = i; render(); } });
    li.addEventListener('click', (e) => {
      if (!selectable(r) || editing) return;
      top.sel = i;
      const d = e.target.dataset && e.target.dataset.d;
      if (d && r.type === 'choice') { r.change(Number(d)); render(); } else activate();
    });
    list.appendChild(li);
  });
  const sel = list.children[top.sel];
  if (sel) sel.scrollIntoView({ block: 'nearest' });
  const r = rows[top.sel];
  $('detail').innerHTML = (r && r.detail) || '&nbsp;';
  $('keys').innerHTML = `<span><kbd>↑↓</kbd>${t('keysMove')}</span><span><kbd>Enter</kbd>${t('keysSelect')}</span>` +
    `<span><kbd>←→</kbd>${t('keysChange')}</span><span><kbd>Backspace</kbd>${t('keysBack')}</span>` +
    `<span><kbd>${esc(S.key || 'F1')}</kbd>${t('keysClose')}</span>` +
    (S.gamepad ? `<span><kbd>D-pad / LS</kbd>${t('keysMove')}</span><span><kbd>A</kbd>${t('keysSelect')}</span><span><kbd>B</kbd>${t('keysBack')}</span>` +
      (S.opts.padCombo > 0 ? `<span><kbd>${esc(arr(S.padCombos)[S.opts.padCombo - 1])}</kbd>${t('keysClose')}</span>` : '') : '');
  const f = list.querySelector('.field');
  if (f) {
    f.focus();
    f.addEventListener('keydown', (e) => {
      if (e.key === 'Enter') { e.preventDefault(); e.stopPropagation(); const t = f.value; editing = false; render(); r.submit(t); }
      else if (e.key === 'Escape') { e.preventDefault(); e.stopPropagation(); editing = false; render(); }
      else e.stopPropagation();
    });
  }
}

function move(d) {
  const top = stack[stack.length - 1];
  if (!rows.some(selectable)) return;
  let i = top.sel;
  do { i = (i + d + rows.length) % rows.length; } while (!selectable(rows[i]));
  top.sel = i;
  render();
}

function activate() {
  const r = rows[stack[stack.length - 1].sel];
  if (!r) return;
  if (r.type === 'link') { stack.push({ page: r.to, sel: 0 }); render(); }
  else if (r.type === 'action') r.run();
  else if (r.type === 'toggle') r.set(!r.get());
  else if (r.type === 'choice') r.run();
  else if (r.type === 'input') { editing = true; render(); }
}

// Keys that close the menu do it when let go: closing on the press gives the game back the keyboard with the key
// still down, and the game takes the release (Esc opened its pause menu).
let closeOnUp = null;
let openedAt = 0;

function back(key) {
  if (stack.length > 1) { stack.pop(); render(); } else closeOnUp = key || 'Backspace';
}

function close() {
  $('menu').hidden = true;
  editing = false;
  post('close');
}

// A key of the keyboard, or one the pad stands for (client.lua). False: not ours, the page keeps it.
function handleKey(key) {
  const r = rows[stack[stack.length - 1].sel];
  switch (key) {
    case 'ArrowUp': move(-1); break;
    case 'ArrowDown': move(1); break;
    case 'ArrowLeft':
    case 'ArrowRight': {
      const d = key === 'ArrowLeft' ? -1 : 1;
      if (r && r.type === 'choice') { r.change(d); render(); }
      else if (r && r.type === 'toggle' && r.get() !== d > 0) r.set(d > 0);
      else if (d < 0) back(key);
      else if (r && r.type === 'link') activate();
      break;
    }
    case 'Enter':
    case ' ': activate(); break;
    case 'Backspace': back(key); break;
    case 'Escape': closeOnUp = key; break;
    case 'Delete': if (r && r.forget) r.forget(); break;
    default:
      if (S && key === (S.key || 'F1')) closeOnUp = key;
      else return false;
  }
  return true;
}

function keyUp(key) {
  if (!closeOnUp || key !== closeOnUp) return false;
  closeOnUp = null;
  if (!$('menu').hidden) close();
  return true;
}

window.addEventListener('keydown', (e) => {
  if ($('menu').hidden || editing) return;
  // The game can open the page before Windows delivers the same keydown
  // to it. Only a new press should arm close-on-release.
  if (S && e.key === (S.key || 'F1') && (e.repeat || performance.now() - openedAt < 180)) {
    e.preventDefault();
    return;
  }
  if (handleKey(e.key)) e.preventDefault();
});

window.addEventListener('keyup', (e) => {
  if (keyUp(e.key)) e.preventDefault();
});

window.addEventListener('message', (e) => {
  const m = e.data || {};
  if (m.type === 'open') {
    openedAt = performance.now();
    closeOnUp = null;
    S = m.state;
    stack = [{ page: 'main', sel: 0 }];
    pick.rain = pick.wind = null;
    if (S.world) { pick.hour = S.world.hour; pick.minute = [0, 15, 30, 45].reduce((a, b) => (Math.abs(b - S.world.minute) < Math.abs(a - S.world.minute) ? b : a)); }
    $('menu').hidden = false;
    render();
  } else if (m.type === 'close') {
    $('menu').hidden = true;
    editing = false;
  } else if (m.type === 'state') {
    S = m.state;
    render();
  } else if (m.type === 'data') {
    Object.assign(D, m.data || {});
    render();
  } else if (m.type === 'toast') {
    toast(m.text, m.kind);
  } else if (m.type === 'pad') {
    if ($('menu').hidden) return;
    if (m.up) keyUp(m.key);
    else if (!editing) handleKey(m.key);
    else if (m.key === 'Backspace' || m.key === 'Escape') { editing = false; render(); }  // a pad cannot type: B leaves the field
  } else if (m.type === 'hud') {
    const h = $('hud');
    h.hidden = m.pos == null && m.speed == null;
    h.innerHTML = (m.speed != null ? `<div class="speed">${esc(m.speed)}<small>KM/H</small></div>` : '') +
      (m.pos != null ? `<div class="pos">${esc(m.pos)}</div>` : '');
  }
});
