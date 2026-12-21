"use strict";

(() => {
  const $ = (id) => document.getElementById(id);
  const browserMode = document.documentElement.dataset.simulatorMode === "browser";
  const state = {
    config: null, snapshot: null, queue: Promise.resolve(), pending: 0,
    playing: false, clockTimer: null, toastTimer: null, activeTab: "events",
    pointer: null, pendingMove: null, moveTimer: null, lastClipboard: "",
    testReport: null, testing: false, lastError: "", connected: false,
    transport: null, initializing: false,
    textDrafts: new Map(), focusDrafts: new Map(), editSerial: 0, syncingFocus: false, shortcutDown: false,
  };
  const statusNames = {
    "not-loaded": "Chưa chạy", booting: "Khởi tạo", loading: "Đang nạp",
    loaded: "Hub đã nạp", stopped: "Đã dừng", unsupported: "Chưa có module", error: "Lỗi runtime",
  };
  const moduleNames = {
    "one-plus-samurai-adventure": "+1 Samurai Adventure",
    "steal-a-superpower": "Steal a Superpower!",
  };
  const finite = (value, fallback = 0) => Number.isFinite(Number(value)) ? Number(value) : fallback;
  const clamp = (value, min, max) => Math.max(min, Math.min(max, value));
  const element = (tag, className, text) => {
    const node = document.createElement(tag);
    if (className) node.className = className;
    if (text !== undefined) node.textContent = String(text);
    return node;
  };
  function toast(message, error = false) {
    clearTimeout(state.toastTimer);
    $("toast-message").textContent = message;
    $("toast").classList.toggle("error", error);
    $("toast").hidden = false;
    state.toastTimer = setTimeout(() => { $("toast").hidden = true; }, error ? 9000 : 3800);
  }
  function connection(online) {
    state.connected = online;
    $("connection").className = `connection ${online ? "online" : "error"}`;
    $("connection-label").textContent = online ? (browserMode ? "Lua trong trình duyệt" : "Local engine") : "Engine chưa sẵn sàng";
    $("offline-banner").hidden = online;
  }
  async function request(path, payload) {
    if (browserMode) {
      if (!state.transport) throw new Error("Engine đang khởi tạo. Chờ tải Lua rồi thử lại.");
      try {
        const data = await state.transport.request(path, payload);
        connection(true);
        return data;
      } catch (error) {
        if (error.fatal || /timeout|timed out|terminated|worker.*(closed|failed)|worker.*error/i.test(error.message || "")) connection(false);
        throw error;
      }
    }
    const options = payload === undefined ? {} : {
      method: "POST", headers: {"Content-Type": "application/json", "X-Simulator-Token": state.config?.token || ""},
      body: JSON.stringify(payload),
    };
    let response;
    try {
      response = await fetch(path, {...options, cache: "no-store"});
    } catch (error) {
      connection(false);
      throw new Error("Không kết nối được engine. Kiểm tra tiến trình simulator rồi kết nối lại.");
    }
    let data;
    try { data = await response.json(); }
    catch (error) { throw new Error(`Phản hồi không hợp lệ từ engine (${response.status}).`); }
    if (!response.ok || data.error) throw new Error(data.error || `HTTP ${response.status}`);
    connection(true);
    return data;
  }
  function enqueue(callback) {
    state.pending += 1;
    $("pending-dot").hidden = false;
    const work = state.queue.catch(() => {}).then(callback);
    state.queue = work.catch(() => {});
    return work.catch((error) => {
      stopClock();
      toast(error.message || String(error), true);
      throw error;
    }).finally(() => {
      state.pending -= 1;
      $("pending-dot").hidden = state.pending === 0;
    });
  }
  function command(payload) {
    return enqueue(async () => {
      const snapshot = await request("/api/command", payload);
      render(snapshot);
      return snapshot;
    });
  }
  // Event handlers report errors through enqueue; consume their rejected promises.
  const send = (payload) => command(payload).catch(() => {});

  function viewportChoice() {
    const [width, height] = $("viewport").value.split("x").map(Number);
    return {width, height};
  }
  function capabilityValues() {
    return Object.fromEntries([...document.querySelectorAll("[data-capability]")].map((input) => [input.dataset.capability, input.checked]));
  }
  function controlValues() {
    return {
      level: Math.max(0, Math.floor(finite($("level").value, 100))),
      requiredLevel: Math.max(1, Math.floor(finite($("required-level").value, 100))),
      readable: $("readable").checked, openerMode: $("opener-mode").value,
      openerDelay: clamp(finite($("opener-delay").value, 1), 0, 10),
      openerEvent: $("opener-event").value, eggMode: $("egg-mode").value,
      eggDelay: clamp(finite($("egg-delay").value, 1), 0, 10),
      farmMode: $("farm-mode").value,
    };
  }
  function reset() {
    stopClock();
    state.pointer = null;
    state.pendingMove = null;
    clearTimeout(state.moveTimer);
    return command({action: "reset", scenario: $("scenario").value, ...viewportChoice(),
      capabilities: capabilityValues(), controls: controlValues()});
  }
  function updateControl(id, value, checked = false) {
    const input = $(id);
    if (value !== undefined && document.activeElement !== input) {
      if (checked) input.checked = value === true;
      else input.value = String(value);
    }
  }
  function describeScenario(id) {
    const current = state.config?.scenarios?.find((scenario) => scenario.id === id);
    $("scenario-description").textContent = current?.description || "Môi trường thử nghiệm cho hub.";
    $("samurai-controls").hidden = id !== "samurai";
    $("sasp-controls").hidden = id !== "sasp";
  }
  function formatClock(value) {
    const seconds = Math.max(0, finite(value));
    const minutes = Math.floor(seconds / 60);
    return `${String(minutes).padStart(2, "0")}:${(seconds % 60).toFixed(2).padStart(5, "0")}`;
  }
  function render(snapshot) {
    state.snapshot = snapshot;
    const hub = snapshot.hub || {};
    const module = snapshot.module || {};
    const metrics = snapshot.metrics || {};
    const controls = snapshot.controls || {};
    const selected = typeof hub.selected === "object" ? hub.selected?.slug : hub.selected;
    const sharedOnly = hub.status === "unsupported" && hub.shared;
    $("hub-status").textContent = sharedOnly ? "Hub đã nạp" : statusNames[hub.status] || hub.status || "Chưa chạy";
    $("status-indicator").className = `status-indicator ${hub.status || ""}`;
    $("selected-module").textContent = sharedOnly ? "Chỉ công cụ dùng chung" : selected ? (moduleNames[selected] || selected) : "Chưa nạp module";
    $("place-id").textContent = String(snapshot.placeId ?? "—");
    $("clock-time").textContent = formatClock(snapshot.time);
    $("node-count").textContent = `${(snapshot.nodes || []).filter((node) => node.visible).length} GUI nodes`;
    $("reload-button").disabled = !hub.running;
    $("stop-button").disabled = !hub.running;
    if (snapshot.scenario && document.activeElement !== $("scenario")) $("scenario").value = snapshot.scenario;
    if (snapshot.viewport) {
      const value = `${snapshot.viewport.width}x${snapshot.viewport.height}`;
      if (![...$("viewport").options].some((option) => option.value === value)) {
        const option = element("option", "", `Báo cáo · ${snapshot.viewport.width} × ${snapshot.viewport.height}`);
        option.value = value;
        $("viewport").append(option);
      }
      updateControl("viewport", value);
    }
    describeScenario(snapshot.scenario);
    updateControl("level", controls.level);
    updateControl("required-level", controls.requiredLevel);
    updateControl("readable", controls.readable, true);
    updateControl("opener-mode", controls.openerMode);
    updateControl("opener-delay", controls.openerDelay);
    updateControl("opener-event", controls.openerEvent);
    updateControl("egg-mode", controls.eggMode);
    updateControl("egg-delay", controls.eggDelay);
    updateControl("farm-mode", controls.farmMode);
    $("farm-controls").hidden = snapshot.scenario !== "samurai" || !controls.farmMode || controls.farmMode === "hidden";
    if (!$("farm-controls").hidden) {
      $("fixture-boss-invite").hidden = controls.bossInvite;
      $("fixture-dismiss-invite").hidden = !controls.bossInvite;
      $("farm-status").textContent = `${controls.farmMap} · Auto Fight ${controls.farmAuto ? "On" : "Off"}`;
      $("farm-metrics").textContent = `Yêu cầu ${finite(metrics.respawnRequests)} · Hồi sinh ${finite(metrics.respawns)} · Đổi Auto Fight ${finite(metrics.farmToggles)}`;
    }
    $("egg-delay-field").hidden = $("egg-mode").value === "hidden";
    $("delay-field").hidden = !["delayed", "lazy"].includes($("opener-mode").value);
    for (const input of document.querySelectorAll("[data-capability]")) {
      const value = snapshot.capabilities?.[input.dataset.capability];
      if (typeof value === "boolean" && document.activeElement !== input) input.checked = value;
    }
    if (snapshot.scenario === "unsupported") {
      $("metric-one-label").textContent = "Công cụ dùng chung";
      $("metric-one").textContent = String((hub.features || []).filter(item => item.scope === "shared").length);
      $("metric-one-note").textContent = "Chưa có module riêng";
      $("metric-two-label").textContent = "Sự kiện đã ghi";
      $("metric-two").textContent = String(finite(hub.shared?.recentEventCount));
      $("metric-two-note").textContent = hub.shared?.recordEvents ? "Đang ghi" : "Đã tắt ghi";
      $("metric-one").title = "";
    } else {
      const sasp = snapshot.scenario === "sasp";
      $("metric-one-label").textContent = sasp ? "Tool activations" : "Rebirth mô phỏng";
      $("metric-one").textContent = String(finite(sasp ? metrics.toolActivations : metrics.rebirths));
      $("metric-one-note").textContent = sasp ? "Tool:Activate() trong fixture" : "Kết quả từ fixture";
      $("metric-two-label").textContent = sasp ? "Prompt activations" : "Lượt mở popup";
      const prompts = typeof metrics.prompts === "object" ? Object.values(metrics.prompts || {}).reduce((total, value) => total + finite(value), 0) : finite(metrics.prompts);
      $("metric-two").textContent = String(sasp ? prompts : finite(metrics.popupOpens));
      $("metric-two-note").textContent = sasp ? `${finite(metrics.highlights)} highlights trong world` : "Callback đã chạy";
      $("metric-one").title = `Paid actions: ${finite(metrics.paidActions)}`;
    }
    replaceMetricPair($("metric-afk"), metrics.afkDown, metrics.afkUp);
    replaceMetricPair($("metric-runtime"), metrics.jobs, metrics.connections);
    renderStage(snapshot);
    renderEvents(snapshot.events || []);
    renderInstances(snapshot.nodes || []);
    $("hub-log").textContent = snapshot.logs || "Log sẽ xuất hiện sau khi hub được chạy.";
    $("input-hint").textContent = module.learning ? "Đang chọn nút: chạm icon trong fixture rồi Lưu nút mở" : "Click / kéo để tương tác · Cuộn trong bảng công cụ";
    if (snapshot.clipboard && snapshot.clipboard !== state.lastClipboard) {
      state.lastClipboard = snapshot.clipboard;
      toast("Script đã ghi clipboard mô phỏng. Chọn Copy log để copy ra trình duyệt.");
    }
    if (snapshot.lastError && snapshot.lastError !== state.lastError) toast(snapshot.lastError, true);
    state.lastError = snapshot.lastError || "";
  }
  function replaceMetricPair(node, first, second) {
    node.replaceChildren(document.createTextNode(`${finite(first)} `), element("span", "", "/"), document.createTextNode(` ${finite(second)}`));
  }
  function resizeStage() {
    const viewport = state.snapshot?.viewport || viewportChoice();
    const width = finite(viewport.width, 1000), height = finite(viewport.height, 650);
    const available = $("stage-outer").clientWidth;
    const scale = available / width;
    const stage = $("stage");
    stage.style.width = `${width}px`;
    stage.style.height = `${height}px`;
    stage.style.transform = `scale(${scale})`;
    $("stage-outer").style.height = `${height * scale}px`;
    $("viewport-label").textContent = `${width} × ${height}`;
  }
  function cssColor(color, alpha = 1) {
    const valid = typeof color === "string" && /^#[0-9a-f]{6}$/i.test(color) ? color : "#192633";
    const r = parseInt(valid.slice(1, 3), 16), g = parseInt(valid.slice(3, 5), 16), b = parseInt(valid.slice(5, 7), 16);
    return `rgba(${r},${g},${b},${clamp(alpha, 0, 1)})`;
  }
  function renderStage(snapshot) {
    const layer = $("gui-layer");
    const existing = new Map([...layer.children].map((item) => [item.dataset.nodeId, item]));
    const retained = new Set();
    const nodes = [...(snapshot.nodes || [])].sort((a, b) => finite(a.displayOrder) - finite(b.displayOrder) || finite(a.zIndex) - finite(b.zIndex) || finite(a.order) - finite(b.order));
    let order = 0, requestedFocus = null;
    for (const node of nodes) {
      if (!node.visible || !node.rect) continue;
      const rect = node.rect;
      const width = finite(rect.width), height = finite(rect.height);
      if (width <= 0 || height <= 0) continue;
      if (node.clipRect && (finite(rect.x) + width <= finite(node.clipRect.x)
        || finite(rect.y) + height <= finite(node.clipRect.y)
        || finite(rect.x) >= finite(node.clipRect.x) + finite(node.clipRect.width)
        || finite(rect.y) >= finite(node.clipRect.y) + finite(node.clipRect.height))) continue;
      const isText = /Text|Button/.test(node.className || "");
      const isTextBox = node.isTextBox || node.className === "TextBox";
      const id = String(node.id), tag = isTextBox ? "INPUT" : "DIV";
      let item = existing.get(id);
      if (item && item.tagName !== tag) { item.remove(); item = null; }
      if (!item) { item = element(tag.toLowerCase()); layer.append(item); }
      retained.add(id);
      item.className = `gui-node${node.isButton ? " is-button" : ""}${node.autoButtonColor !== false ? " auto-color" : ""}${isTextBox ? " is-textbox" : ""}${!isText ? " frame" : ""}`;
      item.dataset.nodeId = String(node.id);
      item.dataset.nodeName = node.name || "";
      // Explicit stacking preserves order without detaching a focused input or its IME session.
      item.style.zIndex = String(++order);
      item.style.left = `${finite(rect.x)}px`;
      item.style.top = `${finite(rect.y)}px`;
      item.style.width = `${width}px`;
      item.style.height = `${height}px`;
      item.style.backgroundColor = cssColor(node.backgroundColor, 1 - finite(node.backgroundTransparency));
      item.style.color = cssColor(node.textColor || "#ffffff", 1 - finite(node.textTransparency));
      item.style.fontSize = `${finite(node.textSize, 14)}px`;
      item.style.fontWeight = /Semibold|SemiBold/.test(node.font || "") ? "600" : /Bold|Heavy|Black/.test(node.font || "") ? "700" : /Medium/.test(node.font || "") ? "500" : "400";
      item.style.fontFamily = /Code|Mono/.test(node.font || "") ? "ui-monospace, monospace" : "Arial, Helvetica, sans-serif";
      item.style.borderRadius = `${Math.max(0, finite(node.cornerRadius))}px`;
      item.style.border = `${Math.max(0, finite(node.borderSize))}px solid ${cssColor(node.borderColor || "#000000")}`;
      item.style.boxShadow = node.stroke ? `inset 0 0 0 ${Math.max(0, finite(node.stroke.thickness, 1))}px ${cssColor(node.stroke.color, 1 - finite(node.stroke.transparency))}` : "none";
      item.style.whiteSpace = node.textWrapped === false ? "pre" : "pre-wrap";
      if (node.textXAlignment?.includes("Right")) { item.style.justifyContent = "flex-end"; item.style.textAlign = "right"; }
      else if (node.textXAlignment?.includes("Left")) { item.style.justifyContent = "flex-start"; item.style.textAlign = "left"; }
      else { item.style.justifyContent = "center"; item.style.textAlign = "center"; }
      if (node.textYAlignment?.includes("Top")) item.style.alignItems = "flex-start";
      else if (node.textYAlignment?.includes("Bottom")) item.style.alignItems = "flex-end";
      else item.style.alignItems = "center";
      if (isTextBox) {
        item.type = "text";
        item.maxLength = 240; // 120 Unicode code points can occupy 240 UTF-16 code units.
        item.autocomplete = "off"; item.autocapitalize = "off"; item.spellcheck = false;
        item.setAttribute("autocorrect", "off"); item.enterKeyHint = "search";
        item.readOnly = node.editable === false;
        item.tabIndex = node.editable === false ? -1 : 0;
        item.placeholder = node.placeholderText || "";
        item.style.setProperty("--placeholder-color", cssColor(node.placeholderColor || "#a0a0a0"));
        item.setAttribute("aria-label", node.placeholderText || node.name || "GUI text input");
        setTextValue(item, state.textDrafts.get(id)?.value ?? String(node.text || ""));
        if ((state.focusDrafts.get(id)?.focused ?? node.focused) && node.editable !== false) requestedFocus = item;
      } else item.textContent = node.text || "";
      item.style.clipPath = "none";
      if (node.clipRect) {
        const clip = node.clipRect;
        const left = Math.max(0, finite(clip.x) - finite(rect.x));
        const top = Math.max(0, finite(clip.y) - finite(rect.y));
        const right = Math.max(0, finite(rect.x) + width - finite(clip.x) - finite(clip.width));
        const bottom = Math.max(0, finite(rect.y) + height - finite(clip.y) - finite(clip.height));
        item.style.clipPath = `inset(${top}px ${right}px ${bottom}px ${left}px)`;
      }
      if (node.isButton) {
        item.setAttribute("role", "button");
        const label = node.text || nodes.filter((child) => child.visible && String(child.parentId) === id).map((child) => child.text || "").filter(Boolean).join(" ");
        item.setAttribute("aria-label", label || node.name || "GUI button");
        item.tabIndex = 0;
      } else if (!isTextBox) {
        item.removeAttribute("role"); item.removeAttribute("aria-label"); item.removeAttribute("tabindex");
      }
    }
    for (const [id, item] of existing) if (!retained.has(id)) item.remove();
    for (const id of state.textDrafts.keys()) if (!retained.has(id)) state.textDrafts.delete(id);
    for (const id of state.focusDrafts.keys()) if (!retained.has(id)) state.focusDrafts.delete(id);
    if (requestedFocus && document.activeElement !== requestedFocus && !document.activeElement?.matches("input,textarea,select,[contenteditable=true]")) {
      state.syncingFocus = true;
      requestedFocus.focus({preventScroll: true});
      state.syncingFocus = false;
    }
    renderWorld(snapshot);
    $("empty-stage").hidden = snapshot.hub?.status !== "not-loaded";
    resizeStage();
  }
  function setTextValue(input, value) {
    if (input.value === value) return;
    const focused = document.activeElement === input;
    const start = input.selectionStart, end = input.selectionEnd, direction = input.selectionDirection;
    input.value = value;
    if (focused && start !== null && end !== null) input.setSelectionRange(Math.min(start, value.length), Math.min(end, value.length), direction || "none");
  }
  function textInput(event) {
    return event.target instanceof HTMLInputElement && event.target.classList.contains("is-textbox") ? event.target : null;
  }
  function submitFocus(input, focused, enterPressed = false) {
    const id = input.dataset.nodeId, revision = ++state.editSerial;
    state.focusDrafts.set(id, {focused, revision});
    enqueue(async () => {
      const snapshot = await request("/api/command", {action: "focus", id, focused, enterPressed});
      if (state.focusDrafts.get(id)?.revision === revision) state.focusDrafts.delete(id);
      render(snapshot);
    }).catch(() => { if (state.focusDrafts.get(id)?.revision === revision) state.focusDrafts.delete(id); });
  }
  function submitText(input, composing = false) {
    if (input.readOnly || !input.isConnected) return;
    const id = input.dataset.nodeId;
    const value = [...input.value].slice(0, 120).join("");
    setTextValue(input, value);
    const previous = state.textDrafts.get(id);
    if (previous && previous.value === value && previous.composing === composing) return;
    if (!previous && !composing && state.snapshot?.nodes?.find((node) => String(node.id) === id)?.text === value) return;
    const revision = ++state.editSerial;
    state.textDrafts.set(id, {value, revision, composing});
    if (composing) return;
    enqueue(async () => {
      const snapshot = await request("/api/command", {action: "text", id, text: value});
      if (state.textDrafts.get(id)?.revision === revision) state.textDrafts.delete(id);
      render(snapshot);
    }).catch(() => {
      if (state.textDrafts.get(id)?.revision === revision) {
        state.textDrafts.delete(id);
        if (state.snapshot) renderStage(state.snapshot);
      }
    });
  }
  function renderWorld(snapshot) {
    const world = snapshot.world || [];
    const viewport = snapshot.viewport || {width: 1000, height: 650};
    const width = finite(viewport.width, 1000), height = finite(viewport.height, 650);
    const range = Math.max(35, ...world.map((entity) => Math.max(Math.abs(finite(entity.x)), Math.abs(finite(entity.z)))));
    const scale = Math.min(width * .33, height * .29) / range;
    const fragment = document.createDocumentFragment();
    fragment.append(element("div", "world-origin"));
    for (const entity of world) {
      const kind = /^[a-z]+$/i.test(entity.kind || "") ? entity.kind : "object";
      const item = element("div", `world-entity ${kind}`);
      item.style.left = `${width / 2 + finite(entity.x) * scale}px`;
      item.style.top = `${height * .52 + finite(entity.z) * scale}px`;
      const marker = element("div", "entity-marker");
      if (entity.highlighted) { marker.style.outline = "2px solid #72e5d4"; marker.style.outlineOffset = "4px"; }
      item.append(marker, element("span", "entity-label", entity.name || entity.kind));
      if (entity.health !== undefined) {
        const bar = element("div", "entity-health");
        const fill = element("span");
        fill.style.width = `${clamp(finite(entity.health), 0, 100)}%`;
        bar.append(fill);
        item.append(bar);
      }
      fragment.append(item);
    }
    $("world-layer").replaceChildren(fragment);
  }
  function emptyPanel(title, description) {
    const node = element("div", "empty-panel");
    node.append(element("span", "", title));
    if (description) node.append(element("small", "", description));
    return node;
  }
  function renderEvents(events) {
    $("event-count").textContent = String(events.length);
    const list = $("events-list");
    const panel = $("panel-events");
    const atEnd = panel.scrollHeight - panel.scrollTop - panel.clientHeight < 45;
    if (!events.length) { list.replaceChildren(emptyPanel("Chưa có sự kiện", "Run Hub hoặc tương tác với fixture để bắt đầu.")); return; }
    const fragment = document.createDocumentFragment();
    for (const event of events) {
      const kind = String(event.kind || "event");
      const severity = /error|fail/i.test(kind) ? " error" : /warn|timeout/i.test(kind) ? " warning" : "";
      const row = element("div", `event-row${severity}`);
      row.append(element("span", "event-time", `${finite(event.time).toFixed(2)}s`), element("span", "event-kind", kind), element("span", "event-message", event.message ?? event.detail ?? ""));
      fragment.append(row);
    }
    list.replaceChildren(fragment);
    if (atEnd) panel.scrollTop = panel.scrollHeight;
  }
  function renderInstances(nodes) {
    if (!nodes.length) { $("instances-list").replaceChildren(emptyPanel("Chưa có GUI Instance")); return; }
    const index = new Map(nodes.map((node) => [String(node.id), node]));
    const depth = (node) => {
      let count = 0, parent = index.get(String(node.parentId));
      while (parent && count < 8) { count += 1; parent = index.get(String(parent.parentId)); }
      return count;
    };
    const fragment = document.createDocumentFragment();
    for (const node of [...nodes].sort((a, b) => finite(a.order) - finite(b.order))) {
      const row = element("div", `instance-row${node.visible ? "" : " hidden-node"}`);
      const name = element("span");
      name.style.paddingLeft = `${depth(node) * 12}px`;
      name.append(element("span", "instance-icon", node.isButton ? "◇" : "▱"), document.createTextNode(node.name || node.id));
      name.title = `${node.id} · ${node.text || node.name || ""}`;
      const rect = node.rect || {};
      row.append(name, element("span", "instance-class", node.className), element("span", "instance-rect", `${Math.round(finite(rect.x))},${Math.round(finite(rect.y))} · ${Math.round(finite(rect.width))}×${Math.round(finite(rect.height))}`), element("span", "instance-visibility", node.visible ? "visible" : "hidden"));
      fragment.append(row);
    }
    $("instances-list").replaceChildren(fragment);
  }
  function selectTab(name) {
    state.activeTab = name;
    for (const tab of document.querySelectorAll("[data-tab]")) {
      const active = tab.dataset.tab === name;
      tab.classList.toggle("active", active);
      tab.setAttribute("aria-selected", String(active));
      $(`panel-${tab.dataset.tab}`).hidden = !active;
    }
  }
  async function runTests() {
    if (state.testing) return;
    stopClock();
    state.testing = true;
    $("run-tests").disabled = true;
    $("run-tests").textContent = "Đang kiểm thử…";
    selectTab("tests");
    $("test-summary").textContent = "Đang chạy các kịch bản trên những phiên Lua riêng…";
    $("test-summary").className = "test-summary";
    $("tests-list").replaceChildren();
    try {
      const report = await enqueue(() => request("/api/tests", {}));
      state.testReport = report;
      const results = report.results || [];
      const passed = finite(report.passed, results.filter((entry) => entry.passed).length);
      const failed = finite(report.failed, results.length - passed);
      $("test-count").textContent = `${passed}/${passed + failed}`;
      const duration = report.durationMs !== undefined ? finite(report.durationMs) / 1000 : report.duration;
      $("test-summary").textContent = `${passed} passed · ${failed} failed${duration !== undefined ? ` · ${finite(duration).toFixed(2)}s` : ""}. Phiên tương tác hiện tại được giữ nguyên.`;
      $("test-summary").className = `test-summary ${failed ? "failure" : "success"}`;
      const fragment = document.createDocumentFragment();
      for (const result of results) {
        const passedResult = result.passed === true || result.status === "passed";
        const row = element("div", `test-row${passedResult ? "" : " failed"}`);
        const text = element("div");
        text.append(element("div", "test-title", result.name || result.id || "Check"));
        if (result.detail || result.error) text.append(element("div", "test-detail", result.detail || result.error));
        row.append(element("span", "test-result-icon", passedResult ? "✓" : "×"), text);
        fragment.append(row);
      }
      $("tests-list").replaceChildren(fragment);
    } catch (error) {
      $("test-summary").textContent = `Không hoàn tất bộ kiểm thử: ${error.message}`;
      $("test-summary").className = "test-summary failure";
    } finally {
      state.testing = false;
      $("run-tests").disabled = false;
      $("run-tests").textContent = "✓ Run tests";
    }
  }
  function stopClock() {
    state.playing = false;
    clearTimeout(state.clockTimer);
    $("play-button").textContent = "▶";
    $("play-button").classList.remove("playing");
    $("play-button").setAttribute("aria-pressed", "false");
    $("play-button").setAttribute("aria-label", "Chạy đồng hồ mô phỏng");
    $("play-button").title = "Chạy đồng hồ mô phỏng";
  }
  async function clockTick() {
    if (!state.playing) return;
    try { await command({action: "advance", seconds: .25 * finite($("speed").value, 1)}); }
    catch (error) { return; }
    if (state.playing) state.clockTimer = setTimeout(clockTick, 250);
  }
  function toggleClock() {
    if (state.playing) { stopClock(); return; }
    state.playing = true;
    $("play-button").textContent = "Ⅱ";
    $("play-button").classList.add("playing");
    $("play-button").setAttribute("aria-pressed", "true");
    $("play-button").setAttribute("aria-label", "Tạm dừng đồng hồ mô phỏng");
    $("play-button").title = "Tạm dừng đồng hồ mô phỏng";
    clockTick();
  }
  function stagePoint(event) {
    const rect = $("stage").getBoundingClientRect();
    const viewport = state.snapshot?.viewport || viewportChoice();
    return {x: clamp((event.clientX - rect.left) * viewport.width / rect.width, -4096, 4096),
      y: clamp((event.clientY - rect.top) * viewport.height / rect.height, -4096, 4096)};
  }
  function flushMove() {
    clearTimeout(state.moveTimer);
    state.moveTimer = null;
    if (state.pendingMove && state.pointer) {
      const point = state.pendingMove;
      state.pendingMove = null;
      send({action: "pointer", phase: "move", ...point, inputType: state.pointer.type});
    }
  }
  $("stage").addEventListener("focusin", (event) => {
    const input = textInput(event);
    if (!input || input.readOnly || state.syncingFocus) return;
    const node = state.snapshot?.nodes?.find((item) => String(item.id) === input.dataset.nodeId);
    if (node) submitFocus(input, true);
  });
  $("stage").addEventListener("focusout", (event) => {
    const input = textInput(event);
    if (!input || !input.isConnected || state.syncingFocus) return;
    const node = state.snapshot?.nodes?.find((item) => String(item.id) === input.dataset.nodeId);
    if (!node) return;
    if (input.composingText) { input.composingText = false; submitText(input); }
    submitFocus(input, false, input.enterPressed === true);
    input.enterPressed = false;
  });
  $("stage").addEventListener("compositionstart", (event) => {
    const input = textInput(event);
    if (input) { input.composingText = true; submitText(input, true); }
  });
  $("stage").addEventListener("compositionend", (event) => {
    const input = textInput(event);
    if (input) { input.composingText = false; submitText(input); }
  });
  $("stage").addEventListener("input", (event) => {
    const input = textInput(event);
    if (input) submitText(input, event.isComposing || input.composingText === true);
  });
  $("stage").addEventListener("pointerdown", (event) => {
    if (textInput(event)) return;
    if (event.button !== 0 || state.pointer || !state.snapshot) return;
    state.pointer = {id: event.pointerId, type: event.pointerType === "touch" ? "touch" : "mouse"};
    $("stage").setPointerCapture(event.pointerId);
    send({action: "pointer", phase: "down", ...stagePoint(event), inputType: state.pointer.type});
  });
  $("stage").addEventListener("pointermove", (event) => {
    if (!state.pointer || state.pointer.id !== event.pointerId) return;
    state.pendingMove = stagePoint(event);
    if (!state.moveTimer) state.moveTimer = setTimeout(flushMove, 55);
  });
  function releasePointer(event) {
    if (!state.pointer || state.pointer.id !== event.pointerId) return;
    flushMove();
    const type = state.pointer.type;
    state.pointer = null;
    send({action: "pointer", phase: "up", ...stagePoint(event), inputType: type});
    if ($("stage").hasPointerCapture(event.pointerId)) $("stage").releasePointerCapture(event.pointerId);
  }
  $("stage").addEventListener("pointerup", releasePointer);
  $("stage").addEventListener("pointercancel", releasePointer);
  $("stage").addEventListener("keydown", (event) => {
    const input = textInput(event);
    if (input) {
      if (event.key === "Enter" && !event.isComposing && !input.composingText) {
        event.preventDefault(); submitText(input); input.enterPressed = true; input.blur();
      }
      return;
    }
    const id = event.target.dataset?.nodeId;
    if (id && (event.key === "Enter" || event.key === " ")) { event.preventDefault(); send({action: "click", id}); }
  });
  document.addEventListener("keydown", (event) => {
    if (event.code !== "ShiftRight" || event.repeat || !state.snapshot?.hub?.running
      || event.target.closest?.("input,textarea,select,[contenteditable=true]")) return;
    state.shortcutDown = true;
    send({action: "key", key: "RightShift", phase: "down"});
  });
  document.addEventListener("keyup", (event) => {
    if (event.code !== "ShiftRight" || !state.shortcutDown) return;
    state.shortcutDown = false;
    send({action: "key", key: "RightShift", phase: "up"});
  });
  $("stage").addEventListener("wheel", (event) => {
    const point = stagePoint(event);
    const frames = (state.snapshot?.nodes || []).filter((node) => node.visible && node.scrollable && node.rect
      && point.x >= node.rect.x && point.x <= node.rect.x + node.rect.width
      && point.y >= node.rect.y && point.y <= node.rect.y + node.rect.height)
      .sort((a, b) => finite(b.displayOrder) - finite(a.displayOrder) || finite(b.zIndex) - finite(a.zIndex) || finite(b.order) - finite(a.order));
    if (!frames.length) return;
    event.preventDefault();
    send({action: "scroll", id: String(frames[0].id), delta: clamp(event.deltaY * (event.deltaMode === 1 ? 16 : 1), -1000, 1000)});
  }, {passive: false});

  $("execute-button").addEventListener("click", () => send({action: "execute"}));
  $("reload-button").addEventListener("click", () => send({action: "hub", method: "Load"}));
  $("stop-button").addEventListener("click", () => { stopClock(); send({action: "hub", method: "Stop"}); });
  $("reset-button").addEventListener("click", () => reset().catch(() => {}));
  $("scenario").addEventListener("change", () => reset().catch(() => {}));
  $("viewport").addEventListener("change", () => reset().catch(() => {}));
  $("play-button").addEventListener("click", toggleClock);
  $("step-button").addEventListener("click", () => send({action: "advance", seconds: 1}));
  $("respawn-advance").addEventListener("click", () => send({action: "advance", seconds: 10}));
  $("farm-advance").addEventListener("click", () => send({action: "advance", seconds: 60}));
  $("idle-button").addEventListener("click", () => send({action: "idle"}));
  $("respawn-button").addEventListener("click", () => send({action: "respawn"}));
  for (const id of ["level", "required-level", "readable", "opener-mode", "opener-delay", "opener-event", "egg-mode", "egg-delay", "farm-mode"]) $(id).addEventListener("change", () => {
    $("delay-field").hidden = !["delayed", "lazy"].includes($("opener-mode").value);
    $("egg-delay-field").hidden = $("egg-mode").value === "hidden";
    send({action: "configure", values: controlValues()});
  });
  for (const operation of ["close-popup", "recreate-opener", "recreate-popup", "boss-invite", "dismiss-invite"]) $("fixture-" + operation).addEventListener("click", () => send({action: "fixture", operation}));
  for (const input of document.querySelectorAll("[data-capability]")) input.addEventListener("change", () => send({action: "capabilities", values: {[input.dataset.capability]: input.checked}}));
  for (const tab of document.querySelectorAll("[data-tab]")) tab.addEventListener("click", () => selectTab(tab.dataset.tab));
  $("run-tests").addEventListener("click", runTests);
  $("copy-log").addEventListener("click", async () => {
    const output = state.snapshot?.clipboard || state.snapshot?.logs || "";
    if (!output) { toast("Chưa có log. Chạy hub trước khi copy."); return; }
    try {
      if (!navigator.clipboard?.writeText) throw new Error("Clipboard API unavailable");
      await navigator.clipboard.writeText(output);
      toast("Đã copy log.");
    } catch (error) {
      selectTab("logs");
      $("hub-log").textContent = output;
      const selection = window.getSelection();
      const range = document.createRange();
      range.selectNodeContents($("hub-log"));
      selection.removeAllRanges(); selection.addRange(range);
      toast("Trình duyệt không cho copy tự động. Log đã được chọn để bạn copy thủ công.");
    }
  });
  $("toast-close").addEventListener("click", () => { $("toast").hidden = true; });
  $("export-button").addEventListener("click", () => {
    stopClock();
    enqueue(async () => {
      const report = await request("/api/export");
      const url = URL.createObjectURL(new Blob([JSON.stringify(report, null, 2) + "\n"], {type: "application/json"}));
      const link = element("a");
      link.href = url;
      link.download = "roblox-simulator-report.json";
      document.body.append(link);
      link.click();
      link.remove();
      setTimeout(() => URL.revokeObjectURL(url), 10000);
      toast("Đã xuất báo cáo phiên mô phỏng.");
    }).catch(() => {});
  });
  $("import-button").hidden = !browserMode;
  $("import-button").addEventListener("click", () => $("import-report").click());
  $("import-report").addEventListener("change", () => {
    const file = $("import-report").files?.[0];
    $("import-report").value = "";
    if (!file) return;
    stopClock();
    enqueue(async () => {
      if (file.size > 12 * 1024 * 1024) throw new Error("Báo cáo vượt giới hạn 12 MB.");
      if (!state.transport) throw new Error("Engine chưa sẵn sàng để replay.");
      let report;
      try { report = JSON.parse(await file.text()); }
      catch { throw new Error("Báo cáo phải là file JSON hợp lệ."); }
      $("import-button").disabled = true;
      try {
        const snapshot = await state.transport.replay(report);
        render(snapshot);
        connection(true);
        toast(`Đã phát lại ${report.commands?.length || 0} thao tác từ báo cáo.`);
      } finally {
        $("import-button").disabled = false;
      }
    }).catch(() => {});
  });
  $("retry-button").addEventListener("click", () => initialize());
  new ResizeObserver(resizeStage).observe($("stage-outer"));
  document.addEventListener("visibilitychange", () => { if (document.hidden) stopClock(); });
  window.addEventListener("pagehide", (event) => { stopClock(); if (!event.persisted) state.transport?.close(); });
  async function initialize() {
    if (state.initializing) return;
    state.initializing = true;
    stopClock();
    $("execute-button").disabled = true;
    $("run-tests").disabled = true;
    $("export-button").disabled = true;
    $("import-button").disabled = true;
    try {
      if (browserMode) {
        $("connection-label").textContent = "Đang nạp Lua…";
        $("offline-message").textContent = "Engine trình duyệt chưa sẵn sàng. Thử khởi tạo lại phiên.";
        $("retry-button").textContent = "Khởi tạo lại";
        state.transport?.close();
        state.transport = null;
        const {createBrowserTransport} = await import("./browser-client.js");
        state.transport = await createBrowserTransport({baseUrl: new URL("./", document.baseURI)});
      }
      const config = await request("/api/config");
      state.config = config;
      $("app-version").textContent = `v${config.version || "1"}`;
      $("scenario").replaceChildren(...(config.scenarios || []).map((scenario) => {
        const option = element("option", "", scenario.name);
        option.value = scenario.id;
        return option;
      }));
      $("scenario").disabled = false;
      render(await request("/api/state"));
      $("execute-button").disabled = false;
      $("run-tests").disabled = false;
      $("export-button").disabled = false;
      $("import-button").disabled = false;
    } catch (error) {
      connection(false);
      toast(error.message, true);
    } finally {
      state.initializing = false;
    }
  }
  initialize();
})();
