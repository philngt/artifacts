/* Acceptance checks against the actual Lua/WASM bundle, using isolated workers. */

function requireThat(condition, message) {
  if (!condition) throw new Error(message);
}

function moduleState(state) { return state.module || {}; }

function metric(state, name) {
  const value = state.metrics?.[name];
  requireThat(typeof value === 'number' && Number.isFinite(value), `Snapshot lacks numeric metric ${name}`);
  return value;
}

function normal(value) { return String(value ?? '').trim().replace(/\s+/g, ' '); }

function canonical(value) {
  if (Array.isArray(value)) return value.map(canonical);
  if (value && typeof value === 'object') {
    return Object.fromEntries(Object.keys(value).sort().map(key => [key, canonical(value[key])]));
  }
  return value;
}

function sameData(left, right) {
  return JSON.stringify(canonical(left)) === JSON.stringify(canonical(right));
}

async function clickText(session, text) {
  const state = await session.snapshot();
  const matches = (state.nodes || []).filter(node => node.isButton && node.visible && normal(node.text) === normal(text));
  requireThat(matches.length === 1, `Expected one visible button ${JSON.stringify(text)}; found ${matches.length}`);
  return session.command({ action: 'click', id: matches[0].id });
}

async function loaded(session, slug) {
  const state = await session.command({ action: 'execute' });
  requireThat(state.hub?.status === 'loaded', `Hub did not load: ${String(state.logs || '').slice(-2400)}`);
  requireThat(moduleState(state).slug === slug, 'Hub selected the wrong module');
  requireThat(moduleState(state).running === true, 'Module is not running');
  return state;
}

async function samuraiDefaults(session) {
  let state = await loaded(session, 'one-plus-samurai-adventure');
  requireThat(moduleState(state).autoRebirth === false, 'Auto Rebirth must start OFF');
  requireThat(moduleState(state).antiAfk === false, 'Anti-AFK must start OFF');
  requireThat(state.hub.collapsed === true, 'Successful load must collapse the hub');
  state = await session.command({ action: 'advance', seconds: 6 });
  requireThat(metric(state, 'rebirths') === 0, 'Disabled automation changed the fixture');
  requireThat(metric(state, 'afkDown') === 0, 'Disabled Anti-AFK sent input');
  return 'Correct Samurai module; both toggles OFF; no fixture action while the clock advances.';
}

async function saspDefaults(session) {
  let state = await loaded(session, 'steal-a-superpower');
  const toggles = (state.nodes || []).filter(node => node.isButton && normal(node.text).startsWith('OFF '));
  requireThat(toggles.length === 10, `Expected 10 OFF SASP toggles; found ${toggles.length}`);
  state = await session.command({ action: 'advance', seconds: 4 });
  requireThat(metric(state, 'toolActivations') === 0, 'SASP activated a tool while OFF');
  return 'Correct SASP module; all 10 automation controls start OFF.';
}

async function unsupported(session) {
  const state = await session.command({ action: 'execute' });
  requireThat(state.hub?.status === 'unsupported', 'Unknown place was not rejected');
  requireThat(!moduleState(state).running, 'Unknown place started a game module');
  requireThat(!moduleState(state).slug, 'Unknown place selected a game module');
  requireThat(String(state.logs || '').includes('PlaceId'), 'Diagnostics do not identify the place');
  return 'Unknown PlaceId opens only hub diagnostics and executes no game module.';
}

async function levelGate(session) {
  await session.command({ action: 'configure', values: { level: 10, requiredLevel: 100, readable: true } });
  await loaded(session, 'one-plus-samurai-adventure');
  let state = await clickText(session, 'Rebirth: OFF');
  requireThat(moduleState(state).autoRebirth === true, 'Real GUI click did not enable Rebirth');
  state = await session.command({ action: 'advance', seconds: 8 });
  requireThat(metric(state, 'popupOpens') >= 1, 'Automation did not open the fixture popup');
  requireThat(metric(state, 'rebirths') === 0, 'Rebirth occurred below the required level');
  await session.command({ action: 'configure', values: { level: 100 } });
  state = await session.command({ action: 'advance', seconds: 8 });
  requireThat(metric(state, 'rebirths') >= 1, 'Eligible fixture level did not produce a simulated rebirth');
  requireThat(metric(state, 'paidActions') === 0, 'Automation activated the paid sentinel');
  return 'Real module opens the popup, waits below the threshold, then completes a fixture rebirth without paid input.';
}

async function unreadableLevel(session) {
  await session.command({ action: 'configure', values: { level: 100, requiredLevel: 100, readable: false } });
  await loaded(session, 'one-plus-samurai-adventure');
  await clickText(session, 'Rebirth: OFF');
  let state = await session.command({ action: 'advance', seconds: 8 });
  requireThat(metric(state, 'rebirths') === 0, 'Unreadable level text triggered a rebirth');
  await session.command({ action: 'configure', values: { readable: true } });
  state = await session.command({ action: 'advance', seconds: 8 });
  requireThat(metric(state, 'rebirths') >= 1, 'Readable level did not resume the existing module');
  requireThat(metric(state, 'paidActions') === 0, 'Unreadable-level handling invoked the paid sentinel');
  return 'Loading/unreadable text pauses the action; restoring the label lets the same module continue.';
}

async function idleBalance(session) {
  await loaded(session, 'one-plus-samurai-adventure');
  let state = await clickText(session, 'Anti-AFK: OFF');
  requireThat(moduleState(state).antiAfk === true, 'Real GUI click did not enable Anti-AFK');
  await session.command({ action: 'idle' });
  state = await session.command({ action: 'advance', seconds: 1 });
  const down = metric(state, 'afkDown');
  const up = metric(state, 'afkUp');
  requireThat(down >= 1 && down === up, `Unbalanced AFK fixture input: down=${down}, up=${up}`);
  await session.command({ action: 'hub', method: 'StopModule' });
  await session.command({ action: 'idle' });
  state = await session.command({ action: 'advance', seconds: 1 });
  requireThat(metric(state, 'afkDown') === down && metric(state, 'afkUp') === up, 'Stopped module still reacts to idle');
  return 'Idle produces balanced VirtualUser down/up; stopping the module removes its idle reaction.';
}

async function lifecycle(session) {
  const baseline = await session.snapshot();
  await loaded(session, 'one-plus-samurai-adventure');
  let state = await session.command({ action: 'advance', seconds: 4 });
  const connections = metric(state, 'connections');
  const jobs = metric(state, 'jobs');
  requireThat(connections > metric(baseline, 'connections'), 'No module/hub listeners were registered');
  for (let i = 0; i < 2; i += 1) {
    state = await session.command({ action: 'execute' });
    requireThat(state.hub?.status === 'loaded', 'Re-execution failed');
    state = await session.command({ action: 'advance', seconds: 4 });
    requireThat(metric(state, 'connections') === connections, 'Re-execution leaked active listeners');
    requireThat(metric(state, 'jobs') === jobs, 'Re-execution leaked scheduled loops');
  }
  await session.command({ action: 'hub', method: 'Stop' });
  state = await session.command({ action: 'advance', seconds: 4 });
  requireThat(!state.hub?.running, 'Hub remains running after full Stop');
  requireThat(!moduleState(state).running, 'Module remains running after full Stop');
  requireThat(metric(state, 'connections') === metric(baseline, 'connections'), 'Full Stop did not restore the fixture listener baseline');
  requireThat(metric(state, 'jobs') === metric(baseline, 'jobs'), 'Full Stop left a scheduled hub/module job');
  return 'Repeated Execute keeps listener/job counts stable; full Stop restores the fixture baseline.';
}

async function visibilityPicker(session) {
  await session.command({ action: 'configure', values: { level: 10, requiredLevel: 100 } });
  await loaded(session, 'one-plus-samurai-adventure');
  await clickText(session, 'Rebirth: OFF');
  let state = await clickText(session, 'Chon nut mo');
  requireThat(moduleState(state).learning === true, 'The real opener picker did not start');
  state = await session.command({ action: 'hub', method: 'ToggleTools' });
  requireThat(moduleState(state).learning === false, 'Hiding tools left the global picker active');
  requireThat(moduleState(state).autoRebirth === true, 'Hiding tools changed the automation switch');
  state = await session.command({ action: 'hub', method: 'ToggleTools' });
  requireThat((state.nodes || []).some(node => node.visible && normal(node.text) === 'Rebirth: ON'), 'Showing tools did not restore their controls');
  return 'Tools visibility cancels the selection overlay while preserving the enabled automation switch.';
}

async function missingCapability(session) {
  await session.command({ action: 'configure', values: { level: 100, requiredLevel: 100 } });
  await loaded(session, 'one-plus-samurai-adventure');
  await clickText(session, 'Rebirth: OFF');
  const state = await session.command({ action: 'advance', seconds: 8 });
  requireThat(metric(state, 'rebirths') === 0, 'Missing getconnections still dispatched a fixture rebirth');
  requireThat(String(state.logs || '').toLowerCase().includes('getconnections'), 'Missing capability is absent from diagnostics');
  requireThat(state.hub?.running === true, 'Capability loss destroyed the hub');
  return 'Unavailable getconnections is visible in diagnostics; no fixture rebirth is fabricated.';
}

async function manualPicker(session) {
  await session.command({ action: 'configure', values: { level: 100, requiredLevel: 100, openerMode: 'unknown' } });
  await loaded(session, 'one-plus-samurai-adventure');
  let state = await clickText(session, 'Chon nut mo');
  requireThat(moduleState(state).learning === true, 'Picker did not become active');
  const icons = (state.nodes || []).filter(node => node.isButton && node.visible && node.name === 'Icon7');
  requireThat(icons.length === 1, 'Unknown-opener fixture icon is missing');
  state = await session.command({ action: 'click', id: icons[0].id });
  requireThat(metric(state, 'popupOpens') === 0, 'Picker input clicked through its shield into the game');
  state = await clickText(session, 'Luu nut mo');
  requireThat(moduleState(state).learning === false, 'Saving did not finish selection');
  await clickText(session, 'Rebirth: OFF');
  state = await session.command({ action: 'advance', seconds: 8 });
  requireThat(metric(state, 'rebirths') >= 1, 'Saved unknown opener did not drive a fixture rebirth');
  requireThat(metric(state, 'paidActions') === 0, 'Manual picker selected a paid action');
  return 'Actual picker input selects the unknown icon without clicking through; saved selection drives the module.';
}

async function saspFarm(session) {
  await loaded(session, 'steal-a-superpower');
  let state = await clickText(session, 'OFF Auto Farm Mobs');
  requireThat((state.nodes || []).some(node => normal(node.text) === 'ON Auto Farm Mobs'), 'SASP farm toggle did not turn ON');
  state = await session.command({ action: 'advance', seconds: 4 });
  const activations = metric(state, 'toolActivations');
  requireThat(activations >= 1, 'SASP did not activate its equipped fixture tool');
  await session.command({ action: 'hub', method: 'StopModule' });
  state = await session.command({ action: 'advance', seconds: 4 });
  requireThat(metric(state, 'toolActivations') === activations, 'Stopped SASP module continues activating its tool');
  return 'The real SASP loop finds the fixture NPC, activates its tool, and stops producing actions after Stop.';
}

async function clockRespawn(session) {
  let state = await loaded(session, 'one-plus-samurai-adventure');
  const before = state.time;
  state = await session.command({ action: 'advance', seconds: 1.25 });
  requireThat(Math.abs(state.time - before - 1.25) < 1e-6, 'Virtual clock did not advance deterministically');
  state = await session.command({ action: 'respawn' });
  requireThat(state.hub?.status === 'loaded', 'Respawn unexpectedly unloaded the hub');
  requireThat(moduleState(state).running === true, 'Respawn destroyed the non-resetting module GUI');
  await clickText(session, 'Anti-AFK: OFF');
  await session.command({ action: 'idle' });
  state = await session.command({ action: 'advance', seconds: 1 });
  requireThat(metric(state, 'afkDown') >= 1 && metric(state, 'afkDown') === metric(state, 'afkUp'), 'Post-respawn controls or idle events no longer function');
  return 'The virtual clock advances exactly; the hub and module controls survive a fixture respawn.';
}

async function workerIsolation(session, createSession) {
  await session.command({ action: 'configure', values: { level: 37 } });
  await loaded(session, 'one-plus-samurai-adventure');
  await clickText(session, 'Anti-AFK: OFF');
  await session.command({ action: 'advance', seconds: 1.25 });
  const before = await session.snapshot();
  const isolated = await createSession({ scenario: 'sasp' });
  try {
    await saspFarm(isolated);
  } finally {
    await isolated.close();
  }
  const after = await session.snapshot();
  requireThat(sameData(before, after), 'Running checks in another worker mutated the existing session');
  return 'A second worker executes real SASP actions and closes without changing the existing Samurai session.';
}

async function exportedReplay(session, createSession) {
  await loaded(session, 'steal-a-superpower');
  await session.command({ action: 'advance', seconds: 1.25 });
  await session.command({ action: 'reset', scenario: 'samurai', controls: { level: 100, requiredLevel: 100 } });
  await loaded(session, 'one-plus-samurai-adventure');
  await clickText(session, 'Rebirth: OFF');
  await session.command({ action: 'advance', seconds: 8 });
  requireThat(typeof session.export === 'function', 'Session cannot export a report');
  const report = await session.export();
  requireThat(report.kind === 'roblox-hub-simulation' && report.schemaVersion === 1, 'Export does not use the simulator report schema');
  requireThat(!report.historyTruncated && Array.isArray(report.commands), 'Export is not replayable');
  requireThat(/^[a-f0-9]{64}$/.test(report.bundle?.sha256 || ''), 'Export lacks a SHA-256 bundle identity');
  requireThat(report.bundle.sha256 === session.metadata?.sha256, 'Export hash differs from the loaded bundle');
  requireThat(metric(report.snapshot, 'rebirths') >= 1, 'Recorded GUI sequence did not cause a fixture rebirth');
  const replay = await createSession(report.initialOptions);
  try {
    requireThat(replay.metadata?.sha256 === report.bundle.sha256, 'Replay worker loaded a different bundle');
    for (const command of report.commands) await replay.command(command);
    const result = await replay.export();
    requireThat(sameData(result.commands, report.commands), 'Replay changed the command history');
    requireThat(sameData(result.snapshot, report.snapshot), 'Replay did not reproduce the complete exported snapshot');
  } finally {
    await replay.close();
  }
  return 'Export identifies the actual bundle hash; its real GUI command sequence, including Reset, reproduces the full snapshot.';
}

const CHECKS = [
  ['samurai-defaults', 'Samurai: routing and OFF defaults', 'samurai', {}, samuraiDefaults],
  ['sasp-defaults', 'SASP: routing and OFF defaults', 'sasp', {}, saspDefaults],
  ['unsupported', 'Unknown place: no module execution', 'unsupported', {}, unsupported],
  ['level-gate', 'Samurai: actual GUI and level gate', 'samurai', {}, levelGate],
  ['unreadable-level', 'Samurai: unreadable level pause/resume', 'samurai', {}, unreadableLevel],
  ['idle-balance', 'Anti-AFK: balanced idle input and Stop', 'samurai', {}, idleBalance],
  ['lifecycle', 'Hub: re-execution and full cleanup', 'samurai', {}, lifecycle],
  ['visibility-picker', 'Hub: hiding cancels the active picker', 'samurai', {}, visibilityPicker],
  ['missing-capability', 'Capability: getconnections unavailable', 'samurai', { capabilities: { getconnections: false } }, missingCapability],
  ['manual-picker', 'Samurai: actual opener picker and input shield', 'samurai', {}, manualPicker],
  ['sasp-farm', 'SASP: fixture farming and Stop', 'sasp', {}, saspFarm],
  ['clock-respawn', 'Clock and fixture respawn', 'samurai', {}, clockRespawn],
  ['worker-isolation', 'Browser: independent workers preserve the current session', 'samurai', {}, workerIsolation],
  ['export-replay', 'Browser: bundle hash and exact report replay', 'sasp', {}, exportedReplay],
];

export const browserCheckCount = CHECKS.length;

/** Every case creates its own session and executes the supplied actual Lua bundle. */
export async function runChecks(createSession, { onResult } = {}) {
  if (typeof createSession !== 'function') throw new TypeError('runChecks requires an async session factory');
  const started = performance.now();
  const results = [];
  for (const [id, name, scenario, options, check] of CHECKS) {
    const checkStarted = performance.now();
    let session;
    let passed = false;
    let detail;
    try {
      session = await createSession({ scenario, ...options });
      detail = await check(session, createSession);
      passed = true;
    } catch (error) {
      detail = `${error?.name || 'Error'}: ${error?.message || String(error)}`;
    } finally {
      if (session) {
        try { await session.close(); }
        catch (error) { passed = false; detail = `Session cleanup failed: ${error?.message || String(error)}`; }
      }
    }
    const result = { id, name, scenario, passed, detail, durationMs: Math.round((performance.now() - checkStarted) * 10) / 10 };
    results.push(result);
    if (typeof onResult === 'function') await onResult({ ...result });
  }
  const passed = results.filter(result => result.passed).length;
  return {
    schemaVersion: 1, kind: 'simulator-checks', runtime: 'Lua 5.4 / WebAssembly',
    passed, failed: results.length - passed, total: results.length, results,
    durationMs: Math.round((performance.now() - started) * 10) / 10,
    scope: 'Actual bundled Lua against browser-worker local fixtures; not live Roblox/Delta verification.',
  };
}
