const resource = (window.GetParentResourceName ? GetParentResourceName() : 'eventscript');

const qs = (id) => document.getElementById(id);

const wrap = document.querySelector('.wrap');
const badgeStatus = qs('badgeStatus');

let current = {
  settings: null,
  state: { active: false, closed: false, remaining: 0 },
};

function post(cb, data = {}) {
  return fetch(`https://${resource}/${cb}` , {
    method: 'POST',
    headers: { 'Content-Type': 'application/json; charset=UTF-8' },
    body: JSON.stringify(data),
  });
}

function setVisible(open) {
  if (!wrap) return;
  if (open) {
    wrap.classList.add('active');
  } else {
    wrap.classList.remove('active');
  }
}

function setStatus(state) {
  if (!badgeStatus) return;

  const active = !!(state && state.active);
  const closed = !!(state && state.closed);
  const remaining = Math.max(0, Number(state && state.remaining) || 0);

  if (!active) {
    badgeStatus.textContent = 'Inactief';
    return;
  }

  if (remaining > 0) {
    badgeStatus.textContent = `Countdown: ${remaining}s`;
    return;
  }

  badgeStatus.textContent = closed ? 'Actief (gesloten)' : 'Actief';
}

function fmt3(n) {
  const v = Number(n);
  if (!Number.isFinite(v)) return '0.000';
  return v.toFixed(3);
}

function parseVec3(str) {
  if (!str) return null;
  const nums = String(str).match(/-?\d+(?:\.\d+)?/g);
  if (!nums || nums.length < 3) return null;
  const x = Number(nums[0]);
  const y = Number(nums[1]);
  const z = Number(nums[2]);
  if (![x, y, z].every(Number.isFinite)) return null;
  return { x, y, z };
}

function readNumber(id, fallback = 0) {
  const el = qs(id);
  const v = Number(el && el.value);
  return Number.isFinite(v) ? v : fallback;
}

function readText(id) {
  const el = qs(id);
  return String((el && el.value) || '').trim();
}

function readForm() {
  const loc = parseVec3(qs('locStr') && qs('locStr').value);

  return {
    location: {
      x: loc ? loc.x : 0,
      y: loc ? loc.y : 0,
      z: loc ? loc.z : 0,
    },
    countdownSeconds: readNumber('countdown', 0),
    loadout: {
      weapon: {
        name: readText('weaponName'),
        ammo: readNumber('weaponAmmo', 0),
      },
      item: {
        name: readText('itemName'),
        count: readNumber('itemCount', 0),
      }
    },
    vehicles: {
      enabled: (qs('vehEnabled') && qs('vehEnabled').value) === 'true',
      model: readText('vehModel'),
      perRow: readNumber('vehPerRow', 0),
      row1: { x: readNumber('row1x', 0), y: readNumber('row1y', 0), z: readNumber('row1z', 0), w: readNumber('row1w', 0) },
      row2: { x: readNumber('row2x', 0), y: readNumber('row2y', 0), z: readNumber('row2z', 0), w: readNumber('row2w', 0) },
    }
  };
}

function setValue(id, value) {
  const el = qs(id);
  if (!el) return;
  el.value = value;
}

function fillForm(settings) {
  if (!settings) return;

  const lx = settings.location?.x ?? 0;
  const ly = settings.location?.y ?? 0;
  const lz = settings.location?.z ?? 0;
  setValue('locStr', `${fmt3(lx)}, ${fmt3(ly)}, ${fmt3(lz)}`);

  setValue('countdown', settings.countdownSeconds ?? 0);

  const loadout = settings.loadout ?? settings.rewards;
  setValue('weaponName', loadout?.weapon?.name ?? 'WEAPON_PISTOL');
  setValue('weaponAmmo', loadout?.weapon?.ammo ?? 120);

  setValue('itemName', loadout?.item?.name ?? 'ammopistol');
  setValue('itemCount', loadout?.item?.count ?? 0);

  setValue('vehEnabled', settings.vehicles?.enabled ? 'true' : 'false');
  setValue('vehModel', settings.vehicles?.model ?? 'rumpo3');
  setValue('vehPerRow', settings.vehicles?.perRow ?? 10);

  setValue('row1x', settings.vehicles?.row1?.x ?? 0);
  setValue('row1y', settings.vehicles?.row1?.y ?? 0);
  setValue('row1z', settings.vehicles?.row1?.z ?? 0);
  setValue('row1w', settings.vehicles?.row1?.w ?? 0);

  setValue('row2x', settings.vehicles?.row2?.x ?? 0);
  setValue('row2y', settings.vehicles?.row2?.y ?? 0);
  setValue('row2z', settings.vehicles?.row2?.z ?? 0);
  setValue('row2w', settings.vehicles?.row2?.w ?? 0);
}

async function setMyCoordsToLocation() {
  const res = await post('useMyCoords', {});
  const json = await res.json();
  if (!json || !json.coords) return;

  setValue('locStr', `${fmt3(json.coords.x)}, ${fmt3(json.coords.y)}, ${fmt3(json.coords.z)}`);
}

async function setMyCoords4(prefix) {
  const res = await post('useMyCoords4', {});
  const json = await res.json();
  if (!json || !json.coords) return;

  setValue(`${prefix}x`, json.coords.x);
  setValue(`${prefix}y`, json.coords.y);
  setValue(`${prefix}z`, json.coords.z);
  setValue(`${prefix}w`, json.coords.w);
}

function bindActions() {
  const btnClose = qs('btnClose');
  if (btnClose) btnClose.addEventListener('click', () => post('close'));

  const btnRefresh = qs('btnRefresh');
  if (btnRefresh) btnRefresh.addEventListener('click', () => post('getState'));

  async function saveAndRefresh() {
    await post('saveSettings', { settings: readForm() });
    await post('getState');
  }

  const btnSave = qs('btnSave');
  if (btnSave) btnSave.addEventListener('click', () => saveAndRefresh());

  const btnSaveLoadout = qs('btnSaveLoadout');
  if (btnSaveLoadout) btnSaveLoadout.addEventListener('click', () => saveAndRefresh());

  const btnSaveVehicles = qs('btnSaveVehicles');
  if (btnSaveVehicles) btnSaveVehicles.addEventListener('click', () => saveAndRefresh());

  const btnStart = qs('btnStart');
  if (btnStart) btnStart.addEventListener('click', () => post('startEvent', { settings: readForm() }));

  const btnStop = qs('btnStop');
  if (btnStop) btnStop.addEventListener('click', () => post('stopEvent'));

  const btnMyCoords = qs('btnMyCoords');
  if (btnMyCoords) btnMyCoords.addEventListener('click', setMyCoordsToLocation);

  document.querySelectorAll('button[data-fill]').forEach((btn) => {
    btn.addEventListener('click', async () => {
      const key = btn.getAttribute('data-fill');
      if (key) await setMyCoords4(key);
    });
  });

  document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape') {
      post('close');
    }
  });
}

function setActiveTab(key) {
  document.querySelectorAll('.tab').forEach((btn) => {
    btn.classList.toggle('active', btn.getAttribute('data-tab') === key);
  });
  document.querySelectorAll('.pane').forEach((pane) => {
    pane.classList.toggle('active', pane.id === `pane-${key}`);
  });
}

function bindTabs() {
  document.querySelectorAll('.tab').forEach((btn) => {
    btn.addEventListener('click', () => {
      const key = btn.getAttribute('data-tab');
      if (key) setActiveTab(key);
    });
  });
}

window.addEventListener('message', (event) => {
  const msg = event.data;
  if (!msg || !msg.action) return;

  if (msg.action === 'open') {
    setVisible(true);
    setActiveTab('event');
    if (msg.payload && msg.payload.settings) {
      current = msg.payload;
      fillForm(current.settings);
      setStatus(current.state);
    } else {
      post('getState');
    }
  }

  if (msg.action === 'close') {
    setVisible(false);
  }

  if (msg.action === 'state') {
    current = msg.payload || current;
    fillForm(current.settings);
    setStatus(current.state);
  }
});

bindTabs();
bindActions();
setVisible(false);
