import {SIMULATOR_VERSION, SCENARIOS, clone, validateOptions, validateCommand, validateReport, stableJSON} from "./browser-session.js";
import {runChecks} from "./browser-checks.js";

const COMMAND_TIMEOUT = 5000;
const START_TIMEOUT = 30000;
const HISTORY_LIMIT = 10000;
const SCOPE = "Actual bundled Lua against deterministic local fixtures; not live Roblox/Delta verification.";

async function fetchText(url) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), START_TIMEOUT);
  try {
    const response = await fetch(url, {signal: controller.signal, cache: "no-cache"});
    if (!response.ok) throw new Error(`Cannot load ${url.pathname}: HTTP ${response.status}`);
    const value = await response.text();
    if (!value || value.length > 2000000) throw new Error(`Invalid or oversized asset: ${url.pathname}`);
    return value;
  } catch (error) {
    if (error.name === "AbortError") throw new Error("Simulator assets timed out. Check your connection and reload the page.");
    throw error;
  } finally { clearTimeout(timer); }
}
async function loadAssets(base) {
  if (!globalThis.Worker || !globalThis.WebAssembly) throw new Error("This browser does not expose Web Workers and WebAssembly");
  if (!globalThis.crypto?.subtle) throw new Error("Bundle verification requires HTTPS or localhost");
  const [runtimeSource, bundleSource, manifest] = await Promise.all([
    fetchText(new URL("assets/runtime.lua", base)), fetchText(new URL("assets/hub.lua", base)), fetchText(new URL("assets/hub.json", base)),
  ]);
  const metadata = JSON.parse(manifest);
  if (!metadata || typeof metadata.version !== "string" || !/^[0-9a-f]{64}$/.test(metadata.sha256 || "")) throw new Error("Invalid hub metadata");
  const hash = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(bundleSource));
  const actual = [...new Uint8Array(hash)].map((byte) => byte.toString(16).padStart(2, "0")).join("");
  if (actual !== metadata.sha256) throw new Error("Hub bundle checksum mismatch; reload after deployment finishes");
  return {baseUrl: base.href, runtimeSource, bundleSource, metadata};
}
class BrowserSession {
  constructor(options, assets, onClose) {
    this.options = validateOptions(options);
    this.initialOptions = clone(this.options);
    this.assets = assets;
    this.metadata = clone(assets.metadata);
    this.worker = null; this.pending = new Map(); this.serial = 0; this.queue = Promise.resolve();
    this.history = []; this.historyTruncated = false; this.fault = null; this.closed = false;
    this.onClose = onClose;
  }
  async start() {
    if (this.closed) throw new Error("Session is closed");
    this.fault = null;
    const worker = new Worker(new URL("lua-worker.js", this.assets.baseUrl), {name: "roblox-lua-simulator"});
    this.worker = worker;
    worker.onmessage = (event) => {
      if (worker !== this.worker) return;
      const response = event.data, pending = this.pending.get(response?.id);
      if (!pending) return;
      this.pending.delete(response.id); clearTimeout(pending.timer);
      if (response.ok) pending.resolve(response.data);
      else {
        const error = new Error(response.error || "Lua worker failed");
        if (response.fatal) this.fail(error);
        pending.reject(error);
      }
    };
    worker.onerror = (event) => {
      event.preventDefault();
      if (worker === this.worker) this.fail(new Error(event.message || "Runtime worker failed. Reset the simulator."));
    };
    worker.onmessageerror = () => { if (worker === this.worker) this.fail(new Error("Runtime response could not be decoded. Reset the simulator.")); };
    try {
      this.last = await this.rpc({op: "initialize", baseUrl: this.assets.baseUrl,
        runtimeSource: this.assets.runtimeSource, bundleSource: this.assets.bundleSource, options: this.options}, START_TIMEOUT);
      return this;
    } catch (error) { this.fail(error); throw error; }
  }
  fail(error) {
    error.fatal = true;
    this.fault = error;
    this.stopWorker(error);
  }
  stopWorker(error = new Error("Runtime was reset")) {
    const worker = this.worker; this.worker = null;
    if (worker) worker.terminate();
    for (const pending of this.pending.values()) { clearTimeout(pending.timer); pending.reject(error); }
    this.pending.clear();
  }
  rpc(payload, timeout = COMMAND_TIMEOUT) {
    if (!this.worker) return Promise.reject(this.fault || Object.assign(new Error("Runtime worker is unavailable. Reset the simulator."), {fatal: true}));
    const id = ++this.serial;
    return new Promise((resolve, reject) => {
      const timer = setTimeout(() => {
        if (!this.pending.has(id)) return;
        this.fail(new Error(payload.op === "initialize"
          ? "WebAssembly runtime did not initialize within 30 seconds. Reload the page to retry."
          : "Runtime timed out after 5 seconds. Reset the simulator to start a new session."));
      }, timeout);
      this.pending.set(id, {resolve, reject, timer});
      try { this.worker.postMessage({...payload, id}); }
      catch (error) { this.fail(error); }
    });
  }
  command(value) {
    let request;
    try { request = validateCommand(value); } catch (error) { return Promise.reject(error); }
    const run = this.queue.catch(() => {}).then(async () => {
      if (this.closed) throw new Error("Session is closed");
      const privateInput = request.action === "text" &&
        this.last?.nodes?.some(node => node.id === request.id && node.privateInput);
      if (request.action === "reset") {
        this.stopWorker();
        const options = {...request}; delete options.action;
        this.options = options;
        await this.start();
      } else {
        if (this.fault) throw this.fault;
        this.last = await this.rpc({op: "command", command: request});
      }
      if (privateInput) {
        this.historyTruncated = true;
      } else if (request.action !== "snapshot") {
        this.history.push(request);
        if (this.history.length > HISTORY_LIMIT) { this.history.shift(); this.historyTruncated = true; }
      }
      return clone(this.last);
    });
    this.queue = run.catch(() => {});
    return run;
  }
  snapshot() { return this.command({action: "snapshot"}); }
  async export() {
    const snapshot = await this.snapshot();
    return {schemaVersion: 1, kind: "roblox-hub-simulation", runtime: "Lua 5.4",
      simulatorVersion: SIMULATOR_VERSION, execution: "browser-wasm",
      bundle: {version: this.metadata.version, sha256: this.metadata.sha256},
      initialOptions: clone(this.initialOptions), commands: clone(this.history),
      historyTruncated: this.historyTruncated, snapshot, scope: SCOPE};
  }
  close() {
    if (this.closed) return;
    this.closed = true; this.stopWorker(new Error("Session is closed"));
    if (this.onClose) this.onClose(this);
  }
}

export async function createBrowserTransport({baseUrl = new URL("./", import.meta.url)} = {}) {
  const base = new URL(baseUrl, import.meta.url);
  const assets = await loadAssets(base);
  const sessions = new Set();
  let closed = false, current = null, lastReport = null, testing = false, operations = Promise.resolve();
  async function createSession(options = {}) {
    if (closed) throw new Error("Browser transport is closed");
    const session = new BrowserSession(options, assets, (item) => sessions.delete(item));
    sessions.add(session);
    try { return await session.start(); }
    catch (error) { session.close(); throw error; }
  }
  const serial = (callback) => {
    const action = operations.catch(() => {}).then(() => {
      if (closed) throw new Error("Browser transport is closed");
      return callback();
    });
    operations = action.catch(() => {});
    return action;
  };
  current = await createSession();
  return {
    async request(path, payload) {
      if (closed) throw new Error("Browser transport is closed");
      if (path === "/api/config") return {version: SIMULATOR_VERSION, scenarios: clone(SCENARIOS), token: "",
        runtime: "Lua 5.4 / WebAssembly", mode: "browser", bundle: clone(assets.metadata)};
      if (path === "/api/state") return serial(() => current.snapshot());
      if (path === "/api/command") return serial(() => current.command(payload));
      if (path === "/api/export") return serial(async () => ({...await current.export(), checks: clone(lastReport)}));
      if (path === "/api/tests") {
        if (testing) throw new Error("Checks are already running");
        testing = true;
        try { lastReport = await runChecks(createSession); return clone(lastReport); }
        finally { testing = false; }
      }
      throw new Error(`Unknown simulator operation: ${path}`);
    },
    replay(report) {
      // Validate the entire history and bundle hash before creating/replacing a session.
      let validated;
      try { validated = validateReport(report, assets.metadata); } catch (error) { return Promise.reject(error); }
      return serial(async () => {
        let candidate;
        try {
          candidate = await createSession(validated.initialOptions);
          for (const command of validated.commands) await candidate.command(command);
          const output = await candidate.export();
          if (stableJSON(output.snapshot) !== stableJSON(validated.expectedSnapshot)) throw new Error("Replay diverged from the recorded snapshot; current session was kept");
          const previous = current;
          current = candidate; candidate = null;
          previous.close();
          lastReport = report.checks ? clone(report.checks) : null;
          return clone(output.snapshot);
        } finally { if (candidate) candidate.close(); }
      });
    },
    close() {
      if (closed) return;
      closed = true;
      for (const session of [...sessions]) session.close();
    },
  };
}
