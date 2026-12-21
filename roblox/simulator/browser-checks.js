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

function nodeNamed(state, name, visible = true) {
  const matches = (state.nodes || []).filter(node => node.name === name && (node.visible || !visible));
  requireThat(matches.length === 1, `Expected one ${visible ? 'visible ' : ''}node ${JSON.stringify(name)}; found ${matches.length}`);
  return matches[0];
}

function visibleFeatures(state) {
  return (state.nodes || []).filter(node => node.visible && node.isButton && node.name.startsWith('AutoHubFeature_'))
    .map(node => node.name.slice('AutoHubFeature_'.length)).sort();
}

function feature(state, id) {
  const matches = (state.hub?.features || []).filter(item => item.id === id);
  requireThat(matches.length === 1, `Expected actual module descriptor for ${JSON.stringify(id)}`);
  return matches[0];
}

function profile(state) {
  const value = moduleState(state).learnedProfile;
  requireThat(value?.origin === 'observed-user', 'A natural game interaction did not produce an observed-user profile');
  requireThat(value.placeId === state.placeId && Array.isArray(value.path) && value.path.length > 0, 'Learned profile lacks its actual place or relative instance path');
  requireThat(value.evidence?.beforePopupCount === 0 && value.evidence?.afterPopupCount === 1, 'Learned profile lacks evidence of a unique newly opened popup');
  return value;
}

function interactionEvents(state) {
  const events = moduleState(state).interactionEvents;
  requireThat(Array.isArray(events), 'Snapshot lacks the actual recorder event array');
  return events;
}

async function reveal(session, name) {
  let state = await session.snapshot();
  const node = nodeNamed(state, name, false);
  if (node.visible) return node;
  const nodes = new Map((state.nodes || []).map(item => [item.id, item]));
  let ancestor = nodes.get(node.parentId);
  while (ancestor && !ancestor.scrollable) ancestor = nodes.get(ancestor.parentId);
  requireThat(ancestor?.visible, `Control ${JSON.stringify(name)} is hidden outside an available scrolling frame`);
  const delta = node.rect.y + node.rect.height / 2 - ancestor.rect.y - ancestor.rect.height / 2;
  state = await session.command({action: 'scroll', id: ancestor.id, delta});
  return nodeNamed(state, name);
}

async function clickNamed(session, name) {
  const node = await reveal(session, name);
  requireThat(node.isButton, `Control ${JSON.stringify(name)} is not a real GUI button`);
  return session.command({action: 'click', id: node.id});
}

async function search(session, text) {
  const node = nodeNamed(await session.snapshot(), 'AutoHubSearchText');
  return session.command({action: 'text', id: node.id, text});
}

async function loaded(session, slug) {
  const state = await session.command({ action: 'execute' });
  requireThat(state.hub?.status === 'loaded', `Hub did not load: ${String(state.logs || '').slice(-2400)}`);
  requireThat(moduleState(state).slug === slug, 'Hub selected the wrong module');
  requireThat(moduleState(state).running === true, 'Module is not running');
  return state;
}

const COMMON_IDS = ['anti-afk', 'auto-relocate', 'force-landscape', 'telegram-settings', 'telegram-events'];
const REPORT_IDS = ['record-events', 'copy-event-report', 'telegram-report', 'clear-event-log'];
const SHARED_IDS = [...COMMON_IDS, ...REPORT_IDS];
const DEVELOPER_IDS = [...REPORT_IDS, 'learn-opener', 'save-opener', 'cancel-picker', 'clear-opener',
  'cycle-open-mode', 'cycle-click-mode'];

async function enableRecorder(session) {
  await clickNamed(session, 'AutoHubTab_developer');
  const state = await clickNamed(session, 'AutoHubFeature_record-events');
  requireThat(state.hub.shared.recordEvents && feature(state, 'record-events').enabled, 'Recorder did not opt in');
  await clickNamed(session, 'AutoHubTab_all');
}

function sharedDefaults(state, hasVirtualUser = true) {
  const {features, shared} = state.hub;
  requireThat(new Set(features.map(f => f.id)).size === features.length, 'Duplicate Hub tool');
  requireThat(features.every(f => f.scope === (SHARED_IDS.includes(f.id) ? 'shared' : 'game')),
    'A feature has the wrong owner');
  requireThat(COMMON_IDS.every(id => feature(state, id).group === 'Dùng chung'), 'Common tools are missing their group');
  requireThat(REPORT_IDS.every(id => feature(state, id).group === 'Phát triển'), 'Reporting tools belong in developer tools');
  const sharedIds = features.filter(f => f.scope === 'shared').map(f => f.id);
  const relocate = feature(state, 'auto-relocate');
  requireThat(relocate.kind === 'toggle' && relocate.enabled === false && shared.relocate.radius === 0,
    'Auto Relocate should start OFF with a zero-stud radius in every place');
  const landscape = feature(state, 'force-landscape');
  requireThat(landscape.kind === 'toggle' && landscape.available && !landscape.enabled && !shared.forceLandscape,
    'Force Landscape should start OFF in every place');
  const report = feature(state, 'telegram-report');
  requireThat(sharedIds.indexOf('telegram-report') === sharedIds.indexOf('copy-event-report') + 1
    && report.kind === 'action' && report.available === false,
    'Expected a disabled Telegram report action after Copy event report before setup');
  const expected = hasVirtualUser ? ['anti-afk'] : [];
  requireThat(shared.antiAfk === hasVirtualUser && !shared.recordEvents && !shared.telegram.enabled
    && sameData(features.filter(f => f.enabled).map(f => f.id), expected),
    'Only Anti-AFK should start enabled when available');
  requireThat(state.hub.passiveCount === 0 && nodeNamed(state, 'AutoHubActiveCount').text.startsWith(expected.length + ' '),
    'The active or passive count differs from the startup switches');
}

async function sharedTools(session) {
  let state = await session.command({action: 'execute'});
  sharedDefaults(state);
  const sasp = state.scenario === 'sasp';
  if (sasp) {
    requireThat(moduleState(state).running && feature(state, 'auto-farm-mobs').scope === 'game',
      'SASP lost its own controls');
  } else {
    requireThat(state.hub.status === 'unsupported' && !moduleState(state).running && state.hub.features.length === SHARED_IDS.length,
      'Unexpected game controls at an unknown PlaceId');
  }
  state = await clickNamed(session, 'AutoHubTab_shared');
  requireThat(state.hub.tab === 'shared' && visibleFeatures(state).every(id => COMMON_IDS.includes(id)),
    'The shared tab included a game-specific or developer control');
  for (const id of COMMON_IDS) await reveal(session, 'AutoHubFeature_' + id);
  const {viewport} = state;
  await search(session, 'force-landscape');
  state = await clickNamed(session, 'AutoHubFeature_force-landscape');
  const orientation = state.hub.shared.landscape;
  requireThat(orientation.enabled && orientation.requested === 'LandscapeRight'
    && orientation.current === (viewport.width > viewport.height ? 'LandscapeRight' : 'Portrait')
    && sameData(state.viewport, viewport), 'The requested orientation must be distinct from the fixed viewport');
  state = await clickNamed(session, 'AutoHubFeature_force-landscape');
  requireThat(!state.hub.shared.forceLandscape && state.hub.shared.landscape.requested === 'Sensor',
    'Force Landscape did not restore the initial orientation preference');
  await search(session, '');
  await clickNamed(session, 'AutoHubFavorite_anti-afk');
  state = await clickNamed(session, 'AutoHubTab_favorites');
  requireThat(sameData(visibleFeatures(state), ['anti-afk']), 'Cannot save a shared favorite');
  await enableRecorder(session);
  await clickNamed(session, 'AutoHubCollapse');
  const button = sasp ? 'OpenPack' : 'SampleAction';
  state = await clickNamed(session, button);
  requireThat(state.hub.shared.interactionEvents.some(e => e.kind === 'interaction.begin' && e.details.path.endsWith('/' + button)),
    'Shared recorder missed a game GUI click');
  await session.command({action: 'advance', seconds: 60});
  state = await session.command({action: 'advance', seconds: 16});
  requireThat(state.hub.shared.antiAfkPulses === 1 && metric(state, 'afkDown') === 1 && metric(state, 'afkUp') === 1,
    'Expected a single balanced shared timer pulse while collapsed');
  await clickNamed(session, 'AutoHubLauncher');
  await clickNamed(session, 'AutoHubTab_developer');
  state = await clickNamed(session, 'AutoHubFeature_record-events');
  requireThat(!state.hub.shared.recordEvents, 'Recorder did not turn off');
  const before = state.hub.shared.interactionEvents;
  await clickNamed(session, 'AutoHubCollapse');
  await clickNamed(session, button);
  await clickNamed(session, 'AutoHubLauncher');
  await session.command({action: 'respawn'});
  state = await session.command({action: 'advance', seconds: 6});
  requireThat(sameData(state.hub.shared.interactionEvents, before), 'Recorder captured events while off');
  await clickNamed(session, 'AutoHubFeature_record-events');
  state = await clickNamed(session, 'AutoHubFeature_copy-event-report');
  const report = JSON.parse(state.clipboard);
  requireThat(report.schemaVersion === 1 && report.placeId === state.placeId && report.hubVersion === state.hub.version,
    'Report lacks the hub or place identity');
  requireThat(report.state.recording && report.state.antiAfk && report.state.antiAfkPulses === 1
    && Array.isArray(report.recentEvents) && report.recentEvents.length > 0 && report.recentEvents.length <= 100,
    'Report lacks shared state or bounded events');
  state = await clickNamed(session, 'AutoHubFeature_clear-event-log');
  requireThat(sameData(state.hub.shared.interactionEvents.map(e => e.kind), ['recorder.cleared']),
    'Clear event log failed to replace earlier events with a single marker');
  state = await session.command({action: 'idle'});
  requireThat(metric(state, 'afkDown') === 2 && metric(state, 'afkUp') === 1, 'Idle did not produce one held input');
  state = await clickNamed(session, 'AutoHubStopAll');
  requireThat(!state.hub.shared.antiAfk && !state.hub.shared.recordEvents && metric(state, 'afkUp') === 2
    && moduleState(state).running === sasp, 'Stop All did not release shared input or changed game routing');
  state = await clickNamed(session, 'AutoHubReload');
  sharedDefaults(state);
  state = await clickNamed(session, 'AutoHubTab_favorites');
  requireThat(sameData(visibleFeatures(state), ['anti-afk']) && feature(state, 'anti-afk').enabled,
    'Reload lost the shared favorite or did not restart Anti-AFK');
  return `Shared favorites, timer, idle, reports, clear and Stop All work on ${state.scenario}.`;
}

async function sharedTelegram(session) {
  await loaded(session, 'one-plus-samurai-adventure');
  await clickNamed(session, 'AutoHubTab_developer');
  await search(session, 'copy-event-report');
  const copied = (await clickNamed(session, 'AutoHubFeature_copy-event-report')).clipboard;
  requireThat(!JSON.parse(copied).state.telegram.configured, 'Expected a local report captured before Telegram setup');
  await clickNamed(session, 'AutoHubTab_shared');
  await search(session, 'telegram-settings');
  let state = await clickNamed(session, 'AutoHubFeature_telegram-settings');
  requireThat(state.hub.shared.telegram.demo && !state.nodes.some(n => n.isTextBox && n.name.startsWith('AutoHubTelegram')),
    'Simulator must use demo mode without credential inputs');
  await clickNamed(session, 'AutoHubTelegramSave');
  await clickNamed(session, 'AutoHubTelegramTest');
  state = await session.command({action: 'advance', seconds: .5});
  const {telegram} = state.hub.shared;
  requireThat(telegram.configured && telegram.sent === 1 && !telegram.enabled,
    'Demo test must run once without subscribing to events');
  await clickNamed(session, 'AutoHubTelegramClose');
  await clickNamed(session, 'AutoHubTab_developer');
  state = await search(session, 'telegram-report');
  requireThat(feature(state, 'telegram-report').available, 'Report requires more than saved settings');
  await clickNamed(session, 'AutoHubFeature_telegram-report');
  state = await session.command({action: 'advance', seconds: 2});
  const sent = state.hub.shared.telegram;
  requireThat(sent.sent === telegram.sent + 1 && sent.pending === 0 && sent.status.includes('JSON')
    && !sent.enabled, 'One JSON file should be simulated with event notifications still OFF');
  requireThat(state.clipboard === copied, 'Sending a report overwrote the local clipboard');
  await clickNamed(session, 'AutoHubTab_shared');
  await search(session, 'telegram-events');
  state = await clickNamed(session, 'AutoHubFeature_telegram-events');
  requireThat(state.hub.shared.telegram.enabled, 'Could not enable demo events');
  await search(session, 'anti-afk');
  await clickNamed(session, 'AutoHubFeature_anti-afk');
  state = await session.command({action: 'advance', seconds: 2});
  requireThat(!state.hub.shared.antiAfk && state.hub.shared.telegram.sent === 3, 'Anti-AFK OFF did not send one demo event');
  state = await clickNamed(session, 'AutoHubFeature_anti-afk');
  requireThat(state.hub.shared.antiAfk && state.hub.shared.telegram.pending > 0, 'Anti-AFK ON was not queued');
  await clickNamed(session, 'AutoHubStopAll');
  state = await session.command({action: 'advance', seconds: 3});
  const stopped = state.hub.shared.telegram;
  requireThat(!stopped.enabled && stopped.pending === 0 && stopped.sent === 3,
    'Stop All left demo events enabled or delivered a pending event');
  return 'The Telegram demo sends one JSON file locally, preserves the clipboard and leaves notifications OFF until enabled.';
}

async function samuraiDefaults(session) {
  let state = await loaded(session, 'one-plus-samurai-adventure');
  sharedDefaults(state);
  requireThat(moduleState(state).autoRebirth === false, 'Auto Rebirth must start OFF');
  requireThat(moduleState(state).autoRespawn === false && feature(state, 'auto-respawn').enabled === false,
    'Auto Farm must start OFF');
  requireThat(moduleState(state).respawn.fightAfter === 'on', 'Auto Fight after respawn must default to ON');
  requireThat(!state.hub.features.some(f => f.id === 'auto-farm'), 'Retired Auto Farm is still present');
  requireThat(!state.hub.features.some(f => f.id.includes('raid')), 'Retired Raid tools are present');
  for (const id of ['auto-rush', 'auto-skill', 'auto-retry']) {
    const f = feature(state, id);
    requireThat(f.kind === 'toggle' && f.scope === 'game' && f.enabled === false,
      id + ' should be an independent Samurai toggle starting OFF');
  }
  requireThat(moduleState(state).antiAfk === true, 'Anti-AFK must start ON');
  requireThat(moduleState(state).recordEvents === false, 'Passive recording must start OFF');
  requireThat(feature(state, 'record-events').passive === true, 'The recorder is not marked passive');
  requireThat(state.hub.collapsed === false, 'The unified hub must start expanded');
  await reveal(session, 'AutoHubFeature_auto-rebirth');
  await reveal(session, 'AutoHubFeature_auto-retry');
  state = await session.command({ action: 'advance', seconds: 6 });
  requireThat(metric(state, 'rebirths') === 0, 'Disabled automation changed the fixture');
  requireThat(metric(state, 'afkDown') === 0, 'Anti-AFK sent input before its deadline without an idle event');
  await clickNamed(session, 'AutoHubTab_shared');
  await clickNamed(session, 'AutoHubFeature_anti-afk');
  await clickNamed(session, 'AutoHubTab_all');
  state = await clickNamed(session, 'AutoHubFeature_auto-rush');
  requireThat(moduleState(state).autoRush && !moduleState(state).autoSkill
    && sameData(state.hub.features.filter(f => f.enabled).map(f => f.id), ['auto-rush']),
    'Auto Rush requires or enables another toggle');
  await clickNamed(session, 'AutoHubFeature_auto-skill');
  state = await clickNamed(session, 'AutoHubFeature_auto-rush');
  requireThat(moduleState(state).autoSkill && !moduleState(state).autoRush
    && sameData(state.hub.features.filter(f => f.enabled).map(f => f.id), ['auto-skill']),
    'Auto Skill depends on another toggle');
  return 'Only Anti-AFK starts ON. Auto Rush and Auto Skill can each run independently.';
}

async function saspDefaults(session) {
  let state = await loaded(session, 'steal-a-superpower');
  sharedDefaults(state);
  const ids = ['auto-farm-mobs', 'auto-boss', 'auto-collect-packs', 'auto-open-packs', 'auto-train-power',
    'auto-return-base', 'auto-rebirth', 'auto-upgrade', 'esp', 'auto-equip-best-card'];
  const toggles = (state.nodes || []).filter(node => node.isButton && ids.includes(node.name.slice('AutoHubFeature_'.length)));
  requireThat(toggles.length === 10, `Expected 10 OFF SASP toggles; found ${toggles.length}`);
  requireThat(ids.every(id => feature(state, id).enabled === false), 'A SASP toggle did not start OFF');
  state = await session.command({ action: 'advance', seconds: 4 });
  requireThat(metric(state, 'toolActivations') === 0, 'SASP activated a tool while OFF');
  return 'Only Anti-AFK starts ON. All 10 SASP automations start OFF.';
}

async function unsupported(session) {
  let state = await session.command({ action: 'execute' });
  requireThat(state.hub?.status === 'unsupported', 'Unknown place was routed incorrectly');
  requireThat(!moduleState(state).running, 'Unknown place started a game module');
  requireThat(!moduleState(state).slug, 'Unknown place selected a game module');
  requireThat(String(state.logs || '').includes('PlaceId'), 'Diagnostics do not identify the place');
  await clickNamed(session, 'AutoHubTab_diagnostics');
  state = await clickNamed(session, 'AutoHubCopyLog');
  requireThat(String(state.clipboard || '').includes(String(state.placeId)), 'Copy log omitted the unsupported PlaceId');
  requireThat(!moduleState(state).running, 'Diagnostics unexpectedly started a module');
  return 'Unknown PlaceId executes no module; the real diagnostics Copy log includes its place identity.';
}

async function progressGate(session) {
  await session.command({ action: 'configure', values: { level: 10, requiredLevel: 100, readable: true } });
  await loaded(session, 'one-plus-samurai-adventure');
  let state = await clickNamed(session, 'AutoHubFeature_auto-rebirth');
  requireThat(moduleState(state).autoRebirth === true, 'Real GUI click did not enable Rebirth');
  state = await session.command({ action: 'advance', seconds: 8 });
  requireThat(metric(state, 'popupOpens') === 0 && !state.controls.popupVisible,
    'Automation opened the popup before the Rebirth icon reached 100%');
  requireThat(metric(state, 'rebirths') === 0, 'Rebirth occurred before the Rebirth icon reached 100%');
  requireThat(state.controls.farmAuto === false, 'Auto Fight should start OFF');
  await session.command({ action: 'configure', values: { level: 100 } });
  state = await session.command({ action: 'advance', seconds: 8 });
  requireThat(metric(state, 'popupOpens') === 1 && metric(state, 'rebirths') === 1
    && !state.controls.popupVisible, 'Expected one popup and one rebirth, then a closed popup');
  requireThat(state.controls.farmAuto === false && metric(state, 'farmToggles') === 0,
    'Rebirth toggled Auto Fight even though it was already OFF');
  requireThat(metric(state, 'paidActions') === 0, 'Automation activated the paid sentinel');
  return 'The popup opens once at 100%. Auto Fight stays OFF through the reset.';
}

async function samuraiLayout(session) {
  let state = await session.command({action: 'fixture', operation: 'samurai-layout'});
  requireThat(state.nodes.filter(node => node.isButton && node.visible && node.name.startsWith('Slot')).length > 512,
    'Stress fixture lacks its visible background buttons');
  state = await loaded(session, 'one-plus-samurai-adventure');
  requireThat(!moduleState(state).learnedProfile && metric(state, 'popupOpens') === 0,
    'The fixture did not start with a fresh, unopened menu');
  state = await clickNamed(session, 'AutoHubFeature_auto-rebirth');
  requireThat(moduleState(state).autoRebirth === true, 'Nested Rebirth icon still requires manual setup');
  state = await session.command({action: 'advance', seconds: 5});
  const bar = nodeNamed(state, 'Level', false);
  requireThat(metric(state, 'popupOpens') === 0 && !bar.visible, 'Reach opened at 99%');
  requireThat(bar.text === 'Level 1234/1235' && nodeNamed(state, 'Progress').text === '99%',
    'The nested icon must show 99% at 1234/1235');
  requireThat(state.controls.farmAuto === true && metric(state, 'farmToggles') === 0,
    'Auto Fight must stay ON before rebirth');
  requireThat(moduleState(state).attempts === 0 && metric(state, 'rebirths') === 0, 'A confirmation was attempted at 99%');
  await session.command({action: 'configure', values: {level: 1235}});
  state = await session.command({action: 'advance', seconds: 10});
  requireThat(metric(state, 'popupOpens') === 1 && state.logs.includes('PlayerGui/SamuraiHud/Left/Rebirth/Reach')
    && state.logs.includes('PlayerGui/SamuraiRebirth/Scene/Body/Panel/Content/Rebirth'),
    'Expected one eligible opening via Reach and the nested confirmation');
  requireThat(metric(state, 'rebirths') === 1 && moduleState(state).attempts === 1 && metric(state, 'paidActions') === 0
    && !state.lastError, 'Expected one eligible free rebirth with no runtime errors');
  requireThat(state.controls.farmAuto === true && metric(state, 'farmToggles') === 1,
    'Expected one Auto Fight restoration after the delayed HUD reset');
  return 'In a crowded HUD, Reach waits for 100% and Auto Fight returns to ON after rebirth.';
}

async function unreadableLevel(session) {
  let state = await session.command({ action: 'configure', values: { level: 101, requiredLevel: 100, readable: false } });
  requireThat(nodeNamed(state, 'Progress').text === '100%' && nodeNamed(state, 'LevelBar', false).text === 'Loading...',
    'Fixture must cap progress at 100% while the popup label is loading');
  await loaded(session, 'one-plus-samurai-adventure');
  await clickNamed(session, 'AutoHubFeature_auto-rebirth');
  state = await session.command({ action: 'advance', seconds: 8 });
  requireThat(metric(state, 'popupOpens') === 1 && metric(state, 'rebirths') === 1
    && moduleState(state).attempts === 1 && nodeNamed(state, 'Progress').text === '1%',
    'Expected one free Rebirth and a progress reset without readable level text');
  requireThat(metric(state, 'paidActions') === 0, 'Unreadable-level handling invoked the paid sentinel');
  return 'The 100% badge triggers a single free Rebirth while the Level label is loading.';
}

async function idleBalance(session) {
  await loaded(session, 'one-plus-samurai-adventure');
  await clickNamed(session, 'AutoHubTab_shared');
  let state = await clickNamed(session, 'AutoHubFeature_anti-afk');
  requireThat(moduleState(state).antiAfk === false, 'Real GUI click did not disable the default Anti-AFK');
  state = await clickNamed(session, 'AutoHubFeature_anti-afk');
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

async function proactiveAfk(session) {
  await loaded(session, 'one-plus-samurai-adventure');
  await clickNamed(session, 'AutoHubCollapse');
  // Advance across both 75-second deadlines without injecting an idle event.
  for (const [seconds, expected] of [[60, 0], [14, 0], [2, 1], [60, 1], [13, 1], [2, 2]]) {
    const state = await session.command({action: 'advance', seconds});
    requireThat(state.hub.collapsed && moduleState(state).antiAfk === true,
      'Anti-AFK did not stay enabled while collapsed');
    requireThat(metric(state, 'afkDown') === expected && metric(state, 'afkUp') === expected,
      `Expected down=up=${expected} at ${state.time} seconds`);
  }
  await clickNamed(session, 'AutoHubLauncher');
  await clickNamed(session, 'AutoHubTab_shared');
  await clickNamed(session, 'AutoHubFeature_anti-afk');
  await session.command({action: 'advance', seconds: 60});
  const state = await session.command({action: 'advance', seconds: 16});
  requireThat(moduleState(state).antiAfk === false && metric(state, 'afkDown') === 2 && metric(state, 'afkUp') === 2
    && !state.lastError, 'Turning Anti-AFK off failed to stop the timer cleanly');
  return 'With the hub collapsed, two balanced input pulses occur 75 seconds apart without an idle event. Turning Anti-AFK off stops further pulses.';
}

async function samuraiRetry(session) {
  let state = await loaded(session, 'one-plus-samurai-adventure');
  requireThat(moduleState(state).autoRetry === false, 'Auto Retry must start OFF');
  await session.command({action: 'fixture', operation: 'raid-results'});
  state = await session.command({action: 'advance', seconds: .25});
  requireThat(metric(state, 'raidRetries') === 0 && moduleState(state).retry.attempts === 0,
    'Disabled Auto Retry touched the result screen');
  await clickNamed(session, 'AutoHubFeature_auto-retry');
  await clickNamed(session, 'AutoHubCollapse');
  for (const count of [1, 2]) {
    if (count === 2) await session.command({action: 'fixture', operation: 'raid-results'});
    state = await session.command({action: 'advance', seconds: .15});
    requireThat(moduleState(state).autoRetry && state.hub.collapsed
      && metric(state, 'raidRetries') === count && moduleState(state).retry.attempts === count,
    'Auto Retry did not press Retry once within 150 ms');
    state = await session.command({action: 'advance', seconds: 6});
    requireThat(metric(state, 'raidRetries') === count && moduleState(state).retry.attempts === count
      && metric(state, 'paidActions') === 0 && !state.lastError,
    'Retry repeated, triggered a paid action or raised a runtime error');
  }
  return 'Auto Retry handles open results and the next round immediately, once per screen.';
}

async function samuraiRespawn(session, fightAfter) {
  let state = await loaded(session, 'one-plus-samurai-adventure');
  const mode = state.controls.farmMode;
  if (!fightAfter) {
    state = await clickNamed(session, 'AutoHubInline_auto-respawn-fight');
    requireThat(moduleState(state).respawn.fightAfter === 'off' && !moduleState(state).autoRespawn,
      'Changing the post-respawn preference should leave automation disabled');
  }
  await clickNamed(session, 'AutoHubFeature_auto-respawn');
  await clickNamed(session, 'AutoHubCollapse');
  state = await session.command({action: 'advance', seconds: 59});
  requireThat(metric(state, 'respawnRequests') === 0, 'Auto Farm reset before a full minute without progress');
  if (mode === 'samurai-alert') {
    state = await session.command({action: 'fixture', operation: 'boss-invite'});
    requireThat(state.controls.bossInvite === true, 'Fixture did not show the World Boss invitation');
  }
  state = await session.command({action: 'advance', seconds: 3});
  const expected = mode === 'moving' ? 0 : 1;
  requireThat(metric(state, 'respawnRequests') === expected && metric(state, 'respawns') === 0,
    'Unexpected reset count while waiting for the replacement character');
  requireThat(metric(state, 'farmToggles') === 0 && moduleState(state).respawnRecoveries === 0,
    'Auto Farm acted before the character was replaced');
  const noReplacement = mode === 'moving' || mode === 'respawn-failed';
  state = await session.command({action: 'advance', seconds: noReplacement ? 60 : 10});
  requireThat(state.hub.collapsed && !state.lastError, 'Auto Farm failed with the hub collapsed');
  requireThat(['farmJoins', 'farmLeaves', 'paidActions'].every(key => metric(state, key) === 0),
    'Auto Farm touched a boss or paid control');
  requireThat(metric(state, 'respawnRequests') === expected, 'Auto Farm issued an unexpected extra reset');
  if (noReplacement) {
    requireThat(metric(state, 'respawns') === 0 && metric(state, 'farmToggles') === 0
      && moduleState(state).respawnRecoveries === 0,
      'Auto Farm changed Auto Fight or counted a missing character as recovered');
    if (mode === 'moving') {
      requireThat(state.controls.farmMap !== 'World 8' && state.controls.farmAuto, 'Normal map progression stopped');
      return 'Map changes prevent a reset while Auto Fight remains ON.';
    }
    requireThat(!moduleState(state).autoRespawn && moduleState(state).respawnState === 'paused'
      && moduleState(state).respawnReason.includes('timeout'),
      'Auto Farm failed to pause after a replacement timeout');
    return 'A missing replacement character triggers no second reset or Auto Fight click.';
  }
  requireThat(metric(state, 'respawns') === 1 && moduleState(state).respawnRecoveries === 1
    && state.controls.farmMap === 'Home' && moduleState(state).autoRespawn,
    'Expected one completed recovery using a replacement character');
  const toggles = mode === 'auto-stays-on' && fightAfter ? 0 : 1;
  requireThat(state.controls.farmAuto === fightAfter && metric(state, 'farmToggles') === toggles,
    'Auto Fight did not converge to the selected state with the minimum number of clicks');
  return `One direct respawn, Auto Fight ${fightAfter ? 'ON' : 'OFF'}, no World Boss interaction.`;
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

async function visibilityObserver(session) {
  await session.command({ action: 'configure', values: { level: 10, requiredLevel: 100, openerMode: 'unknown' } });
  await loaded(session, 'one-plus-samurai-adventure');
  await enableRecorder(session);
  let state = await clickNamed(session, 'AutoHubCollapse');
  requireThat(state.hub?.collapsed === true, 'Collapse did not hide the hub panel');
  await clickNamed(session, 'Icon7');
  state = await session.command({action: 'advance', seconds: 0.4});
  profile(state);
  requireThat(moduleState(state).autoRebirth === false && moduleState(state).recordEvents === true, 'Collapsing the hub changed recording or enabled automation');
  requireThat(metric(state, 'popupOpens') === 1 && metric(state, 'rebirths') === 0, 'Passive observation duplicated a natural click or performed a rebirth');
  state = await clickNamed(session, 'AutoHubLauncher');
  requireThat(state.hub?.collapsed === false, 'Launcher did not reopen the panel');
  await search(session, 'auto-rebirth');
  nodeNamed(await session.snapshot(), 'AutoHubFeature_auto-rebirth');
  return 'A natural game click is learned while the hub is collapsed; recording does not block, duplicate or automate the click.';
}

async function missingCapability(session) {
  await session.command({ action: 'configure', values: { level: 100, requiredLevel: 100 } });
  await loaded(session, 'one-plus-samurai-adventure');
  await clickNamed(session, 'AutoHubFeature_auto-rebirth');
  await clickNamed(session, 'AutoHubFeature_auto-respawn');
  await clickNamed(session, 'AutoHubFeature_auto-retry');
  const state = await session.command({ action: 'advance', seconds: 8 });
  requireThat(moduleState(state).autoRebirth === false, 'A missing capability must keep Auto Rebirth OFF');
  requireThat(moduleState(state).autoRespawn === false && feature(state, 'auto-respawn').available === false,
    'Auto Farm must remain unavailable without getconnections');
  requireThat(moduleState(state).autoRetry === false && !feature(state, 'auto-retry').available,
    'Auto Retry must remain unavailable without getconnections');
  requireThat(metric(state, 'rebirths') === 0, 'Missing getconnections still dispatched a fixture rebirth');
  requireThat(String(state.logs || '').toLowerCase().includes('getconnections'), 'Missing capability is absent from diagnostics');
  requireThat(state.hub?.running === true, 'Capability loss destroyed the hub');
  return 'Unavailable getconnections is visible in diagnostics; no fixture rebirth is fabricated.';
}

async function passiveLearning(session) {
  await session.command({ action: 'configure', values: { level: 10, requiredLevel: 100, openerMode: 'unknown' } });
  await loaded(session, 'one-plus-samurai-adventure');
  await enableRecorder(session);
  await clickNamed(session, 'Icon7');
  let state = await session.command({action: 'advance', seconds: 0.4});
  const learned = profile(state);
  requireThat(metric(state, 'popupOpens') === 1 && metric(state, 'rebirths') === 0, 'Learning blocked/duplicated the natural click or enabled automation');
  await clickNamed(session, 'Icon7');
  state = await clickNamed(session, 'AutoHubReload');
  requireThat(sameData(profile(state).path, learned.path), 'Reload did not retain the learned opener profile');
  sharedDefaults(state);
  requireThat(moduleState(state).autoRebirth === false, 'Reload enabled Auto Rebirth');
  const beforeOpens = metric(state, 'popupOpens');
  await clickNamed(session, 'AutoHubFeature_auto-rebirth');
  state = await session.command({ action: 'advance', seconds: 8 });
  requireThat(metric(state, 'popupOpens') === beforeOpens && metric(state, 'rebirths') === 0,
    'The learned opener was used before the icon reached 100%');
  await session.command({action: 'configure', values: {level: 100}});
  state = await session.command({action: 'advance', seconds: 8});
  requireThat(metric(state, 'popupOpens') === beforeOpens + 1 && metric(state, 'rebirths') === 1,
    'Expected one eligible rebirth via the naturally learned opener');
  requireThat(metric(state, 'paidActions') === 0, 'Passive learning selected a paid action');
  return 'A natural unknown-icon click creates an evidence-backed profile without Choose/Save; Reload preserves it and automation waits for 100%.';
}

async function saspFarm(session) {
  await loaded(session, 'steal-a-superpower');
  let state = await clickNamed(session, 'AutoHubFeature_auto-farm-mobs');
  requireThat(feature(state, 'auto-farm-mobs').enabled === true, 'SASP farm toggle did not turn ON');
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
  requireThat(moduleState(state).antiAfk === true, 'Respawn disabled Anti-AFK');
  await session.command({ action: 'idle' });
  state = await session.command({ action: 'advance', seconds: 1 });
  requireThat(metric(state, 'afkDown') >= 1 && metric(state, 'afkDown') === metric(state, 'afkUp'), 'Post-respawn controls or idle events no longer function');
  return 'The virtual clock advances exactly; the hub and module controls survive a fixture respawn.';
}

async function searchFilters(session) {
  await loaded(session, 'one-plus-samurai-adventure');
  let state = await search(session, '  ANTI-AFK  ');
  requireThat(sameData(visibleFeatures(state), ['anti-afk']), 'Case-insensitive search did not isolate Anti-AFK');
  state = await search(session, feature(state, 'record-events').group);
  await reveal(session, 'AutoHubFeature_record-events');
  requireThat(!visibleFeatures(state).includes('auto-rebirth'), 'Group search left an unrelated toggle visible');
  state = await search(session, 'no-such-feature-987');
  requireThat(visibleFeatures(state).length === 0, 'An unmatched query leaves feature controls visible');
  state = await search(session, '');
  requireThat(visibleFeatures(state).includes(state.hub.features[0].id), 'Clearing search did not restore the first feature control');
  await reveal(session, 'AutoHubFeature_auto-rebirth');
  await reveal(session, 'AutoHubFeature_anti-afk');
  requireThat(moduleState(state).autoRebirth === false && moduleState(state).antiAfk === true, 'Searching changed an automation switch');
  return 'Actual TextBox input filters by ID, label and group. Clearing an empty result restores controls and preserves their state.';
}

async function favorites(session) {
  await loaded(session, 'one-plus-samurai-adventure');
  await clickNamed(session, 'AutoHubTab_favorites');
  requireThat(visibleFeatures(await session.snapshot()).length === 0, 'A new session unexpectedly has favorites');
  await clickNamed(session, 'AutoHubTab_all');
  await clickNamed(session, 'AutoHubFavorite_auto-rebirth');
  await clickNamed(session, 'AutoHubTab_favorites');
  requireThat(sameData(visibleFeatures(await session.snapshot()), ['auto-rebirth']), 'Favorites tab does not show the selected feature');
  await clickNamed(session, 'AutoHubFeature_auto-rebirth');
  let state = await clickNamed(session, 'AutoHubReload');
  sharedDefaults(state);
  requireThat(moduleState(state).autoRebirth === false, 'Reload restored an enabled automation switch');
  await clickNamed(session, 'AutoHubTab_favorites');
  requireThat(sameData(visibleFeatures(await session.snapshot()), ['auto-rebirth']), 'Reload lost the session favorite');
  await loaded(session, 'one-plus-samurai-adventure');
  await clickNamed(session, 'AutoHubTab_favorites');
  requireThat(sameData(visibleFeatures(await session.snapshot()), ['auto-rebirth']), 'Hub re-execution lost the session favorite');
  await session.command({action: 'reset', scenario: 'samurai'});
  await loaded(session, 'one-plus-samurai-adventure');
  state = await clickNamed(session, 'AutoHubTab_favorites');
  requireThat(visibleFeatures(state).length === 0, "A fresh simulator session retained the previous environment's favorites");
  return 'Favorites survive Reload and Execute and reset in a fresh environment. Reload restores only Anti-AFK.';
}

async function landscapeControls(session) {
  let state = await loaded(session, 'one-plus-samurai-adventure');
  sharedDefaults(state);
  const quick = ['auto-rebirth', 'auto-respawn', 'auto-rush', 'auto-skill', 'auto-retry', 'auto-relocate'];
  requireThat(!visibleFeatures(state).includes('anti-afk'), 'Anti-AFK is still in the quick controls');
  requireThat(nodeNamed(state, 'AutoHubFeatureLabel_auto-retry').text === 'Auto Retry', 'Missing Auto Retry label');
  const buttons = quick.map(id => nodeNamed(state, 'AutoHubFeature_' + id));
  for (const {name, isButton, rect, clipRect} of buttons) {
    requireThat(isButton && rect.height >= 42 && rect.x >= clipRect.x && rect.y >= clipRect.y
      && rect.x + rect.width <= clipRect.x + clipRect.width
      && rect.y + rect.height <= clipRect.y + clipRect.height, name + ' must be fully tappable before scrolling');
    for (const other of buttons) {
      if (other.name === name) continue;
      const b = other.rect;
      requireThat(rect.x + rect.width <= b.x || b.x + b.width <= rect.x
        || rect.y + rect.height <= b.y || b.y + b.height <= rect.y, name + ' overlaps ' + other.name);
    }
  }
  requireThat(new Set(buttons.map(node => node.rect.x)).size >= 2, 'Expected multiple columns on a landscape phone');
  state = await clickNamed(session, 'AutoHubTab_shared');
  requireThat(visibleFeatures(state).includes('anti-afk') && !visibleFeatures(state).includes('auto-retry')
    && moduleState(state).antiAfk, 'Anti-AFK must remain enabled and reachable from shared tools');
  await clickNamed(session, 'AutoHubTab_all');
  state = await clickNamed(session, 'AutoHubFeature_auto-relocate');
  requireThat(state.hub.shared.relocate.phase === 'warming-up', 'Auto Relocate anchored too early');
  for (const radius of [5, 10, 15, 20, 0]) {
    state = await clickNamed(session, 'AutoHubInline_relocate-radius');
    requireThat(state.hub.shared.relocate.radius === radius, 'Unexpected Auto Relocate radius');
  }
  state = await session.command({action: 'advance', seconds: 4.9});
  requireThat(state.hub.shared.relocate.phase === 'warming-up', 'Auto Relocate skipped its entry delay');
  state = await session.command({action: 'advance', seconds: .4});
  requireThat(state.hub.shared.relocate.phase === 'anchored', 'Auto Relocate failed to anchor after five seconds');
  await clickNamed(session, 'AutoHubFeature_auto-relocate');
  requireThat(DEVELOPER_IDS.every(id => feature(state, id).group === 'Phát triển'
    && !visibleFeatures(state).includes(id)), 'Developer tools leaked onto the main dashboard');
  state = await clickNamed(session, 'AutoHubTab_developer');
  requireThat(state.hub.tab === 'developer' && visibleFeatures(state).every(id => DEVELOPER_IDS.includes(id)),
    'Developer tab contains unrelated controls');
  for (const id of DEVELOPER_IDS) await reveal(session, 'AutoHubFeature_' + id);
  await search(session, 'record-events');
  await clickNamed(session, 'AutoHubFavorite_record-events');
  state = await clickNamed(session, 'AutoHubTab_shared');
  requireThat(nodeNamed(state, 'AutoHubSearchText').text === 'record-events' && !visibleFeatures(state).length,
    'The shared tab lost the query or included the developer recorder');
  for (const tab of ['favorites', 'all']) {
    state = await clickNamed(session, 'AutoHubTab_' + tab);
    requireThat(sameData(visibleFeatures(state), ['record-events']), 'Expected only the recorder in ' + tab);
  }
  state = await search(session, '');
  requireThat(!visibleFeatures(state).includes('record-events') && !state.hub.shared.recordEvents,
    'Clearing search left the recorder visible or enabled');
  return 'All six frequently used actions fit without scrolling. Developer tools are separate and remain searchable and saveable.';
}

async function stopAll(session) {
  await loaded(session, 'one-plus-samurai-adventure');
  await enableRecorder(session);
  await clickNamed(session, 'AutoHubFeature_auto-rebirth');
  const held = await session.command({action: 'idle'});
  requireThat(metric(held, 'afkDown') > metric(held, 'afkUp'), 'Idle did not begin an in-flight input pulse');
  let state = await clickNamed(session, 'AutoHubStopAll');
  requireThat(moduleState(state).running === true, 'Stop All unloaded the module');
  requireThat(moduleState(state).autoRebirth === false && moduleState(state).antiAfk === false, 'Stop All did not disable both automation controls');
  requireThat(moduleState(state).recordEvents === false, 'Stop All left passive recording enabled');
  requireThat(state.hub.features.every(f => !f.enabled), 'Stop All left a feature enabled');
  requireThat(metric(state, 'afkDown') === metric(state, 'afkUp'), 'Stop All did not immediately release held AFK input');
  const stopped = ['rebirths', 'afkDown', 'afkUp'].map(name => metric(state, name));
  await session.command({action: 'idle'});
  state = await session.command({action: 'advance', seconds: 6});
  requireThat(sameData(['rebirths', 'afkDown', 'afkUp'].map(name => metric(state, name)), stopped), 'Stop All left automation or a duplicate input release running');
  await clickNamed(session, 'AutoHubTab_shared');
  state = await clickNamed(session, 'AutoHubFeature_anti-afk');
  requireThat(moduleState(state).antiAfk === true, 'Stop All left the hub unable to restart a feature');
  requireThat(moduleState(state).recordEvents === false, 'Starting a feature silently resumed passive recording');
  return 'Stop All disables automation and immediately balances held input while preserving usable module controls.';
}

async function missingAfkCapability(session) {
  let state = await loaded(session, 'one-plus-samurai-adventure');
  sharedDefaults(state, false);
  const afk = feature(state, 'anti-afk');
  requireThat(afk.available === false && afk.reason && !afk.enabled && !state.hub.shared.antiAfk,
    'Unavailable Anti-AFK should be OFF with a blocking reason');
  await clickNamed(session, 'AutoHubTab_shared');
  await clickNamed(session, 'AutoHubFeature_anti-afk');
  await session.command({action: 'idle'});
  state = await session.command({action: 'advance', seconds: 1});
  requireThat(moduleState(state).antiAfk === false, 'Unavailable Anti-AFK became enabled');
  requireThat(metric(state, 'afkDown') === 0 && metric(state, 'afkUp') === 0, 'Unavailable VirtualUser still received a simulated input');
  return 'The real feature descriptor gives a blocked reason; clicking the unavailable feature leaves Anti-AFK OFF and sends no input.';
}

async function mobileDrag(session) {
  const state = await loaded(session, 'one-plus-samurai-adventure');
  const {width, height} = state.viewport;
  async function inside(name) {
    const rect = nodeNamed(await session.snapshot(), name).rect;
    requireThat(rect.x >= -0.1 && rect.y >= -0.1 && rect.x + rect.width <= width + 0.1 && rect.y + rect.height <= height + 0.1,
      `Mobile ${name} escaped the viewport: ${JSON.stringify(rect)}`);
  }
  await inside('AutoHubPanel');
  let moved = false;
  for (const [x, y] of [[-1500, -1500], [2000, 2000]]) {
    const before = nodeNamed(await session.snapshot(), 'AutoHubPanel').rect;
    const header = nodeNamed(await session.snapshot(), 'AutoHubHeader').rect;
    await session.command({action: 'pointer', phase: 'down', x: header.x + 20, y: header.y + header.height / 2, inputType: 'touch'});
    await session.command({action: 'pointer', phase: 'move', x, y, inputType: 'touch'});
    await session.command({action: 'pointer', phase: 'up', x, y, inputType: 'touch'});
    await inside('AutoHubPanel');
    const after = nodeNamed(await session.snapshot(), 'AutoHubPanel').rect;
    moved ||= before.x !== after.x || before.y !== after.y;
  }
  requireThat(moved, 'Touch dragging did not move the actual panel');
  await clickNamed(session, 'AutoHubCollapse');
  await inside('AutoHubLauncher');
  const launcher = nodeNamed(await session.snapshot(), 'AutoHubLauncher');
  requireThat(launcher.rect.width === 52 && launcher.rect.height === 52 && launcher.cornerRadius >= 26, 'The minimized hub is not the circular 52px launcher');
  await session.command({action: 'pointer', phase: 'down', x: launcher.rect.x + 26, y: launcher.rect.y + 26, inputType: 'touch'});
  await session.command({action: 'pointer', phase: 'move', x: 3, y: 3, inputType: 'touch'});
  const dragged = await session.command({action: 'pointer', phase: 'up', x: 3, y: 3, inputType: 'touch'});
  requireThat(dragged.hub.collapsed === true, 'Dragging the launcher accidentally opened the panel');
  await inside('AutoHubLauncher');
  const movedLauncher = nodeNamed(dragged, 'AutoHubLauncher').rect;
  requireThat(movedLauncher.x !== launcher.rect.x || movedLauncher.y !== launcher.rect.y, 'Launcher touch drag did not move the circle');
  const expanded = await clickNamed(session, 'AutoHubLauncher');
  await inside('AutoHubPanel');
  requireThat(moduleState(expanded).running === true, 'Mobile collapse/expand unloaded the module');
  return 'Real touch drags clamp both panel and circular launcher; dragging the launcher does not open it, and the next tap restores the hub.';
}

async function recoverableError(session) {
  await session.command({action: 'configure', values: {level: 100, requiredLevel: 100, openerMode: 'error'}});
  await loaded(session, 'one-plus-samurai-adventure');
  await clickNamed(session, 'AutoHubFeature_auto-rebirth');
  let state = await session.command({action: 'advance', seconds: 2});
  requireThat(metric(state, 'rebirths') === 0, 'A failing opener produced a fixture rebirth');
  requireThat(moduleState(state).autoRebirth === true && feature(state, 'auto-rebirth').enabled === true,
    'A callback failure switched Auto Rebirth OFF');
  requireThat(moduleState(state).running === true && state.hub?.running === true, 'A callback failure destroyed the usable hub/module');
  requireThat(String(state.logs || '').includes('Injected opener callback error'), 'Callback failure is absent from real diagnostics');
  await search(session, 'clear-event-log');
  await clickNamed(session, 'AutoHubFeature_clear-event-log');
  await search(session, 'copy-event-report');
  const recovery = JSON.parse((await clickNamed(session, 'AutoHubFeature_copy-event-report')).clipboard).state.rebirthRecovery;
  requireThat(recovery?.reason === 'opener-error' && recovery.retryAfterSeconds === 6,
    'Clearing the event log lost the active opener error or retry delay');
  await session.command({action: 'configure', values: {openerMode: 'normal'}});
  state = await session.command({action: 'advance', seconds: 4});
  requireThat(metric(state, 'popupOpens') === 0 && metric(state, 'rebirths') === 0,
    'Auto Rebirth retried before the initial six-second delay elapsed');
  state = await session.command({action: 'advance', seconds: 8});
  requireThat(moduleState(state).autoRebirth === true && metric(state, 'popupOpens') === 1
    && metric(state, 'rebirths') === 1 && metric(state, 'paidActions') === 0,
    'Auto Rebirth failed to resume exactly once after the opener recovered');
  const report = JSON.parse((await clickNamed(session, 'AutoHubFeature_copy-event-report')).clipboard);
  requireThat(report.state.rebirthRecovery == null, 'A successful retry left the recovery status active');
  return 'Auto Rebirth stays ON during an opener error, waits before retrying and resumes without manual intervention.';
}

async function lazyLearning(session) {
  await session.command({action: 'configure', values: {openerMode: 'lazy', openerDelay: 0.6, openerEvent: 'MouseButton1Click', level: 10}});
  await loaded(session, 'one-plus-samurai-adventure');
  await enableRecorder(session);
  await clickNamed(session, 'Icon7');
  let state = await session.command({action: 'advance', seconds: 0.2});
  requireThat(!moduleState(state).learnedProfile, 'The observer learned before the delayed popup existed');
  state = await session.command({action: 'advance', seconds: 1});
  profile(state);
  requireThat(metric(state, 'popupOpens') === 1 && metric(state, 'rebirths') === 0, 'Lazy popup observation duplicated game input or performed automation');
  return 'A natural Click-family gesture is correlated with a popup created later; no profile is fabricated before the popup exists.';
}

async function recorderReport(session) {
  await session.command({action: 'configure', values: {openerMode: 'unknown', level: 10}});
  let state = await loaded(session, 'one-plus-samurai-adventure');
  requireThat(moduleState(state).recordEvents === false, 'Recorder did not start OFF');
  const before = interactionEvents(state);
  await clickNamed(session, 'Icon7');
  state = await session.command({action: 'advance', seconds: 0.4});
  requireThat(sameData(interactionEvents(state), before) && !moduleState(state).learnedProfile, 'Disabled recording still collected events or learned a profile');
  await clickNamed(session, 'Icon7');
  await enableRecorder(session);
  await clickNamed(session, 'Icon7');
  state = await session.command({action: 'advance', seconds: 0.4});
  const learned = profile(state);
  const privateText = 'SIMULATOR_PRIVATE_TYPED_VALUE_45291';
  const input = nodeNamed(state, 'FixtureSecretInput');
  await session.command({action: 'focus', id: input.id, focused: true});
  await session.command({action: 'text', id: input.id, text: privateText});
  await search(session, privateText);
  await search(session, 'copy-event-report');
  state = await clickNamed(session, 'AutoHubFeature_copy-event-report');
  const encoded = state.clipboard || '';
  const report = JSON.parse(encoded);
  requireThat(report.schemaVersion === 1 && report.placeId === state.placeId, 'Event report lacks its schema/place identity');
  const data = report.state;
  requireThat(data.autoSkill === false && data.skill.attempts === 0 && data.autoRush === false && data.rush.confirmed === 0,
    'Event report lacks independent Skill and Rush counters');
  requireThat(data.autoRetry === false && data.retry.attempts === 0,
    'Event report lacks the Auto Retry state and attempt counter');
  requireThat(!['raid', 'raidBoss', 'autoRaid', 'antiAfkRush'].some(key => key in data),
    'Obsolete Raid or Anti-AFK Rush report fields are present');
  requireThat(sameData(report.profile?.path, learned.path), 'Event report dropped the observed profile');
  requireThat(Array.isArray(report.recentEvents) && report.recentEvents.length > 0, 'Event report lacks the actual recorded events');
  requireThat(![privateText, 'SimulatorPlayer', 'Simulator Player', '123456789'].some(value => encoded.includes(value)), 'Event report exposed a typed value or fixture account identity');
  return 'Recorder OFF stops collection and learning; re-enabling learns naturally, and the real Copy event report action exports JSON without account or typed values.';
}

async function openThree(session) {
  await session.command({action: 'configure', values: {eggMode: 'ready', eggDelay: 1}});
  let state = await loaded(session, 'one-plus-samurai-adventure');
  requireThat(feature(state, 'auto-open-three').enabled === false, 'Auto Open 3 must start OFF');
  await search(session, 'auto-open-three');
  await clickNamed(session, 'AutoHubFeature_auto-open-three');
  state = await session.command({action: 'advance', seconds: 10});
  const opens = metric(state, 'eggOpen3');
  const times = state.events.filter(event => event.kind === 'fixture.egg_open3').map(event => event.time);
  requireThat(opens >= 6 && opens <= 7 && times.length === opens && metric(state, 'eggRejected') === 0,
    'Expected six or seven accepted Open 3 callbacks in ten seconds');
  requireThat(times.slice(1).every((end, i) => Math.abs(end - times[i] - 1.5) < 1e-6),
    'Ready Open 3 callbacks were not 1.5 seconds apart: ' + times.join(', '));
  requireThat(metric(state, 'eggOpen1') === 0 && metric(state, 'eggAuto') === 0 && metric(state, 'paidActions') === 0, 'Auto Open 3 activated a neighboring or paid control');
  await clickNamed(session, 'AutoHubStopAll');
  state = await session.command({action: 'advance', seconds: 8});
  requireThat(metric(state, 'eggOpen3') === opens, 'Stop All left egg opening active');
  return 'The real module activates the ready Open 3 button every 1.5 seconds and stops without touching Open 1, Auto or paid controls.';
}

async function workerIsolation(session, createSession) {
  await session.command({ action: 'configure', values: { level: 37 } });
  await loaded(session, 'one-plus-samurai-adventure');
  await enableRecorder(session);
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
  await clickNamed(session, 'AutoHubFeature_auto-rebirth');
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

async function guidedRebirth(session) {
  await session.command({action: 'configure', values: {openerMode: 'unknown', level: 10, requiredLevel: 100}});
  await loaded(session, 'one-plus-samurai-adventure');
  await search(session, 'setup-rebirth');
  let state = await clickNamed(session, 'AutoHubFeature_setup-rebirth');
  requireThat(state.hub.collapsed === true && !nodeNamed(state, 'AutoHubPanel', false).visible,
    'Starting onboarding left the full hub over the game');
  nodeNamed(state, 'AutoHubGuide');
  requireThat(Boolean(nodeNamed(state, 'AutoHubGuideMessage').text), 'The compact guide lacks a game action instruction');
  requireThat(moduleState(state).autoRebirth === false, 'Starting setup enabled automation');
  requireThat(!moduleState(state).recordEvents && nodeNamed(state, 'AutoHubGuideAction1').text === 'Bật ghi nhận',
    'The guide must ask before recording');
  state = await clickNamed(session, 'AutoHubGuideAction1');
  requireThat(moduleState(state).recordEvents && !moduleState(state).autoRebirth, 'Recorder opt-in failed or started Rebirth');
  await session.command({action: 'click', id: nodeNamed(state, 'Icon7').id, inputType: 'touch'});
  state = await session.command({action: 'advance', seconds: 0.6});
  profile(state);
  requireThat(metric(state, 'popupOpens') === 1 && metric(state, 'rebirths') === 0,
    "The guide blocked, duplicated or automated the user's real opening gesture");
  requireThat(nodeNamed(state, 'AutoHubGuideAction1').text === 'Bật Auto Rebirth', 'Learning did not offer the enable step');
  requireThat(moduleState(state).autoRebirth === false, 'Learning skipped the explicit enable step');
  await session.command({action: 'fixture', operation: 'close-popup'});
  state = await clickNamed(session, 'AutoHubGuideAction1');
  requireThat(moduleState(state).autoRebirth === true, 'The guide enable control did not enable Auto Rebirth');
  state = await session.command({action: 'advance', seconds: 8});
  requireThat(metric(state, 'popupOpens') === 1 && metric(state, 'rebirths') === 0,
    'Guided automation reopened before the Rebirth icon reached 100%');
  await session.command({action: 'configure', values: {level: 100}});
  state = await session.command({action: 'advance', seconds: 8});
  requireThat(metric(state, 'popupOpens') === 2 && metric(state, 'rebirths') === 1 && metric(state, 'paidActions') === 0,
    'Guided automation did not perform the eligible free rebirth');
  requireThat(nodeNamed(state, 'AutoHubGuideAction1').text === 'Xong', 'The enabled guide lacks a completion control');
  state = await clickNamed(session, 'AutoHubGuideAction1');
  requireThat(state.hub.collapsed === true && moduleState(state).autoRebirth === true,
    'Finishing setup expanded the full hub or stopped the enabled automation');
  requireThat(!nodeNamed(state, 'AutoHubGuide', false).visible, 'Completed onboarding remained visible');
  nodeNamed(state, 'AutoHubLauncher');
  return 'The compact touch guide exposes the actual game icon, learns its real popup transition, requires explicit enable, and waits for 100% before finishing as an icon.';
}

async function guidedManualPicker(session) {
  await session.command({action: 'configure', values: {openerMode: 'unknown', level: 100, requiredLevel: 100}});
  await loaded(session, 'one-plus-samurai-adventure');
  await search(session, 'learn-opener');
  let state = await clickNamed(session, 'AutoHubFeature_learn-opener');
  requireThat(state.hub.collapsed === true && moduleState(state).learning === true,
    'Compacting the manual guide cancelled the real picker');
  nodeNamed(state, 'AutoHubGuide');
  await session.command({action: 'click', id: nodeNamed(state, 'Icon7').id, inputType: 'touch'});
  state = await session.command({action: 'advance', seconds: 0.6});
  requireThat(metric(state, 'popupOpens') === 0, 'Manual selection clicked through its input shield');
  requireThat(nodeNamed(state, 'AutoHubGuideAction1').text === 'Lưu icon này', 'The compact picker did not expose Save');
  state = await clickNamed(session, 'AutoHubGuideAction1');
  const chosen = moduleState(state).learnedProfile || {};
  requireThat(chosen.origin === 'manual' && chosen.path?.at(-1)?.Name === 'Icon7',
    'Saving from the compact guide did not keep the actual selected icon');
  requireThat(moduleState(state).learning === false && moduleState(state).autoRebirth === false,
    'Saving kept the picker shield active or silently enabled automation');
  requireThat(nodeNamed(state, 'AutoHubGuideAction1').text === 'Bật Auto Rebirth', 'The saved binding did not reach the enable step');
  await clickNamed(session, 'AutoHubGuideAction1');
  state = await session.command({action: 'advance', seconds: 8});
  requireThat(metric(state, 'rebirths') >= 1 && metric(state, 'paidActions') === 0,
    'The saved manual opener did not drive the real fixture callback');
  return 'Choosing an unknown icon keeps the picker active under a compact guide; its Save control binds the selected button without clicking through, then explicit enable drives the real callback.';
}

const CHECKS = [
  ['samurai-defaults', 'Samurai: only Anti-AFK enabled by default', 'samurai', {}, samuraiDefaults],
  ['sasp-defaults', 'SASP: only Anti-AFK enabled by default', 'sasp', {}, saspDefaults],
  ['unsupported', 'Unknown place: no module execution', 'unsupported', {}, unsupported],
  ['shared-sasp', 'Shared tools in Steal a Superpower!', 'sasp', {}, sharedTools],
  ['shared-unsupported', 'Shared tools without a game module', 'unsupported', {width: 390, height: 844}, sharedTools],
  ['shared-telegram', 'Telegram demo in the shared tab', 'samurai', {width: 390, height: 844}, sharedTelegram],
  ['level-gate', 'Samurai: 100% progress and Auto Fight OFF', 'samurai',
    {controls: {farmMode: 'off'}}, progressGate],
  ['samurai-layout', 'Samurai: nested Reach, 99% to 100% and Auto Fight ON', 'samurai',
    {controls: {level: 1234, requiredLevel: 1235, farmMode: 'samurai-alert'}}, samuraiLayout],
  ['unreadable-level', 'Samurai: 100% with unreadable level', 'samurai', {}, unreadableLevel],
  ['idle-balance', 'Anti-AFK: balanced idle input and Stop', 'samurai', {}, idleBalance],
  ['proactive-afk', 'Anti-AFK: 75-second timer while collapsed', 'samurai', {}, proactiveAfk],
  ['samurai-retry', 'Auto Retry: immediately retry each raid result once', 'samurai',
    {width: 640, height: 360}, samuraiRetry],
  ['samurai-respawn', 'Auto Farm: Restore Auto Fight ON after a direct reset', 'samurai',
    {controls: {farmMode: 'stuck'}}, session => samuraiRespawn(session, true)],
  ['samurai-respawn-moving', 'Auto Farm: Keep playing while maps change', 'samurai',
    {controls: {farmMode: 'moving'}}, session => samuraiRespawn(session, true)],
  ['samurai-respawn-off', 'Auto Farm: Turn Auto Fight OFF after respawn', 'samurai',
    {controls: {farmMode: 'auto-stays-on'}}, session => samuraiRespawn(session, false)],
  ['samurai-respawn-stays-on', 'Auto Farm: Leave Auto Fight ON when already enabled', 'samurai',
    {controls: {farmMode: 'auto-stays-on'}}, session => samuraiRespawn(session, true)],
  ['samurai-respawn-alert', 'Auto Farm: Ignore the World Boss invitation', 'samurai',
    {width: 390, height: 844, controls: {farmMode: 'samurai-alert'}}, session => samuraiRespawn(session, true)],
  ['samurai-respawn-top', 'Auto Farm: Read the rebuilt Auto Fight control on mobile', 'samurai',
    {width: 390, height: 844, controls: {farmMode: 'samurai-top'}}, session => samuraiRespawn(session, true)],
  ['samurai-respawn-failed', 'Auto Farm: Wait for a replacement without repeating the reset', 'samurai',
    {controls: {farmMode: 'respawn-failed'}}, session => samuraiRespawn(session, true)],
  ['lifecycle', 'Hub: re-execution and full cleanup', 'samurai', {}, lifecycle],
  ['visibility-observer', 'Hub: passive learning while collapsed', 'samurai', {}, visibilityObserver],
  ['missing-capability', 'Capability: getconnections unavailable', 'samurai', { capabilities: { getconnections: false } }, missingCapability],
  ['passive-learning', 'Samurai: natural opener learning and reuse', 'samurai', {}, passiveLearning],
  ['sasp-farm', 'SASP: fixture farming and Stop', 'sasp', {}, saspFarm],
  ['clock-respawn', 'Clock and fixture respawn', 'samurai', {}, clockRespawn],
  ['search-filters', 'Hub: actual search input and empty results', 'samurai', {}, searchFilters],
  ['landscape-controls', 'Hub: six shortcuts and separate developer tools', 'samurai', {width: 640, height: 360}, landscapeControls],
  ['favorites', 'Hub: session favorites and default toggles on reload', 'samurai', {}, favorites],
  ['stop-all', 'Hub: Stop All releases input without unloading', 'samurai', {}, stopAll],
  ['missing-afk-capability', 'Capability: unavailable Anti-AFK stays blocked', 'samurai', {capabilities: {virtualUser: false}}, missingAfkCapability],
  ['mobile-drag', 'Mobile: clamped touch drag and launcher', 'samurai', {width: 390, height: 844}, mobileDrag],
  ['recoverable-error', 'Samurai: real callback failure and recovery', 'samurai', {}, recoverableError],
  ['lazy-learning', 'Samurai: natural click with a newly created popup', 'samurai', {}, lazyLearning],
  ['recorder-report', 'Recorder: OFF behavior and private JSON export', 'samurai', {}, recorderReport],
  ['open-three', 'Samurai: exact Open 3, bounded cadence and Stop All', 'samurai', {}, openThree],
  ['guided-rebirth', 'Onboarding: compact touch guide and activation at 100%', 'samurai', {width: 390, height: 844}, guidedRebirth],
  ['guided-manual', 'Onboarding: compact manual picker and Save', 'samurai', {width: 844, height: 320}, guidedManualPicker],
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
