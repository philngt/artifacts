/* Classic worker: the pinned Wasmoon UMD bundle is loaded from this release. */
"use strict";
let engine = null;
let initialized = false;
let work = Promise.resolve();

function literal(value, depth = 0) {
  if (depth > 20) throw new Error("Command nesting exceeds the protocol limit");
  if (value === null || value === undefined) return "nil";
  if (typeof value === "boolean") return value ? "true" : "false";
  if (typeof value === "number") {
    if (!Number.isFinite(value)) throw new Error("Non-finite Lua number");
    return String(value);
  }
  if (typeof value === "string") {
    return `"${value.replace(/\\/g, "\\\\").replace(/"/g, '\\"').replace(/[\x00-\x1f\x7f]/g, (c) => `\\${String(c.charCodeAt(0)).padStart(3, "0")}`)}"`;
  }
  if (Array.isArray(value)) return `{${value.map((item) => literal(item, depth + 1)).join(",")}}`;
  if (value && typeof value === "object") return `{${Object.keys(value).map((key) => `[${literal(key)}]=${literal(value[key], depth + 1)}`).join(",")}}`;
  throw new Error("Unsupported Lua command value");
}
function evaluate(source) {
  const top = engine.global.getTop();
  try { return engine.doStringSync(source); }
  finally { engine.global.setTop(top); }
}
function result(source) {
  const value = evaluate(source);
  if (typeof value !== "string") throw new Error("Lua runtime did not return a JSON snapshot");
  return JSON.parse(value);
}
function closeEngine() {
  if (engine) {
    try { engine.global.close(); } catch (_) { /* Worker termination remains the final cleanup. */ }
  }
  engine = null; initialized = false;
}
async function initialize(message) {
  if (initialized) throw new Error("Worker has already been initialized");
  if (typeof message.runtimeSource !== "string" || typeof message.bundleSource !== "string" || !message.runtimeSource || !message.bundleSource
      || message.runtimeSource.length > 2000000 || message.bundleSource.length > 2000000) throw new Error("Invalid runtime or bundle source");
  const base = new URL(message.baseUrl);
  if (base.origin !== self.location.origin) throw new Error("Runtime assets must be hosted with the simulator");
  importScripts(new URL("vendor/wasmoon.js", base).href);
  if (!self.wasmoon?.LuaFactory) throw new Error("Pinned Wasmoon runtime could not be loaded");
  const factory = new self.wasmoon.LuaFactory(new URL("vendor/glue.wasm", base).href);
  engine = await factory.createEngine({openStandardLibs: true, injectObjects: false, enableProxy: false, traceAllocations: true});
  engine.global.setMemoryMax(128 * 1024 * 1024);
  // Probe APIs used by runtime.lua instead of treating a downloaded VM as compatible.
  evaluate(`
    assert(_VERSION == 'Lua 5.4', 'Lua 5.4 is required')
    assert(type(debug) == 'table' and type(debug.sethook) == 'function', 'Coroutine debug hooks are unavailable')
    local scoped = assert(load('return value', 'environment_probe', 't', {value=42}))
    assert(scoped() == 42, 'Explicit Lua environments are unavailable')
    local hits = 0
    local co = coroutine.create(function()
      local total=0; for i=1,100 do total=total+i end
      coroutine.yield(total); return 42
    end)
    debug.sethook(co, function() hits=hits+1 end, '', 10)
    local ok, value=coroutine.resume(co)
    assert(ok and value==5050 and hits>0, 'Coroutine hook/yield probe failed')
    local ok2, final=coroutine.resume(co)
    assert(ok2 and final==42, 'Coroutine resume probe failed')
    debug.sethook(co)
    assert(os.date('!%Y-%m-%dT%H:%M:%SZ',1700000000)=='2023-11-14T22:13:20Z','UTC date probe failed')
    assert(tostring(120076752101491)=='120076752101491','PlaceId integer precision probe failed')
  `);
  // Only plain strings enter Lua. No browser objects/functions are injected into the bundle environment.
  engine.global.set("__SIM_RUNTIME", message.runtimeSource);
  engine.global.set("__SIM_BUNDLE", message.bundleSource);
  const snapshot = result(`__R = assert(load(__SIM_RUNTIME, '@simulator/runtime.lua', 't'))();
    __S = __R.new(${literal(message.options)}); return __R.encode(__S:snapshot())`);
  initialized = true;
  return snapshot;
}
async function dispatch(message) {
  if (!message || typeof message !== "object") throw new Error("Invalid worker message");
  if (message.op === "initialize") return initialize(message);
  if (message.op === "close") { closeEngine(); return null; }
  if (!initialized || !engine) throw new Error("Runtime worker is not initialized");
  if (message.op !== "command") throw new Error("Unknown worker operation");
  const command = message.command;
  if (!command || typeof command !== "object" || typeof command.action !== "string") throw new Error("Invalid worker command");
  if (command.action === "execute") return result("__S:execute(__SIM_BUNDLE); return __R.encode(__S:snapshot())");
  if (command.action === "reset") throw new Error("Reset requires a fresh worker");
  return result(`__S:command(${literal(command)}); return __R.encode(__S:snapshot())`);
}
self.onmessage = (event) => {
  const message = event.data;
  const id = message?.id;
  work = work.catch(() => {}).then(async () => {
    try { self.postMessage({id, ok: true, data: await dispatch(message)}); }
    catch (error) {
      // A Lua command error can be corrected in place; a VM trap needs a fresh worker.
      const fatal = message?.op === "initialize" || error instanceof WebAssembly.RuntimeError;
      self.postMessage({id, ok: false, fatal, error: String(error?.message || error).slice(0, 4000)});
    }
  });
};
