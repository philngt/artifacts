// Shared browser protocol validation; the native CLI uses the same field names.
export const SIMULATOR_VERSION = "1.6.0";
export const SCENARIOS = Object.freeze([
  {id: "samurai", name: "+1 Samurai Adventure", placeId: 120076752101491, description: "Auto Farm, Auto Fight, Rebirth, mở trứng và Anti-AFK."},
  {id: "sasp", name: "Steal a Superpower!", placeId: 74183246285569, description: "NPC, boss, packs, prompts và bộ công cụ hiện có."},
  {id: "unsupported", name: "Game chưa có module", placeId: 999999, description: "Thử Anti-AFK, ghi sự kiện và xuất báo cáo trong nhóm Dùng chung."},
]);
const CAPABILITIES = new Set(["getconnections", "fireproximityprompt", "firesignal", "virtualUser", "clipboard"]);
export function clone(value) { return structuredClone(value); }
function object(value, name) {
  if (!value || typeof value !== "object" || Array.isArray(value)) throw new Error(`${name} must be an object`);
  return value;
}
function keys(value, allowed, name) {
  object(value, name);
  if (Object.keys(value).some((key) => !allowed.has(key))) throw new Error(`Unknown ${name} field`);
}
function number(value, name, min, max, integer = false) {
  if (typeof value !== "number" || !Number.isFinite(value) || value < min || value > max || (integer && !Number.isInteger(value))) {
    throw new Error(`${name} must be ${integer ? "an integer" : "a number"} between ${min} and ${max}`);
  }
  return value;
}
function capabilities(values) {
  keys(values, CAPABILITIES, "capability");
  if (Object.values(values).some((value) => typeof value !== "boolean")) throw new Error("Capability values must be boolean");
  return clone(values);
}
function controls(values) {
  keys(values, new Set(["level", "requiredLevel", "readable", "openerMode", "openerDelay", "openerEvent", "eggMode", "eggDelay", "farmMode"]), "fixture control");
  const result = clone(values);
  for (const name of ["level", "requiredLevel"]) if (name in values) number(values[name], name, name === "level" ? 0 : 1, 1000000000, true);
  if ("readable" in values && typeof values.readable !== "boolean") throw new Error("readable must be boolean");
  if ("openerMode" in values && !["normal", "delayed", "noop", "error", "unknown", "lazy", "ambiguous", "unrelated", "paid"].includes(values.openerMode)) throw new Error("Invalid openerMode");
  if ("openerEvent" in values && !["Activated", "MouseButton1Click"].includes(values.openerEvent)) throw new Error("Invalid openerEvent");
  if ("openerDelay" in values) number(values.openerDelay, "openerDelay", 0, 10);
  if ("eggMode" in values && !["hidden", "ready", "busy", "disabled", "ambiguous"].includes(values.eggMode)) throw new Error("Invalid eggMode");
  if ("farmMode" in values && ![
    "hidden", "stuck", "moving", "off", "position", "position-failed", "mixed", "warming", "unrelated",
    "boss-banner", "boss-moving", "boss-countdown", "boss-paid",
    "samurai-alert", "samurai-live", "samurai-paid", "samurai-off",
    "samurai-top", "samurai-late", "samurai-unsafe", "samurai-outside", "samurai-duplicate",
    "join-failed", "leave-failed", "auto-failed", "respawn-failed", "auto-stays-on", "ambiguous", "paid", "price-label",
  ].includes(values.farmMode)) throw new Error("Invalid farmMode");
  if ("eggDelay" in values) number(values.eggDelay, "eggDelay", 0, 10);
  return result;
}
function textNodeId(value) {
  if (typeof value === "number") return `i${number(value, "TextBox id", 1, Number.MAX_SAFE_INTEGER, true)}`;
  if (typeof value !== "string" || [...value].length < 1 || [...value].length > 100) throw new Error("Invalid TextBox id");
  return value;
}
export function validateOptions(options = {}) {
  keys(options, new Set(["scenario", "width", "height", "capabilities", "controls"]), "session option");
  const scenario = Object.hasOwn(options, "scenario") ? options.scenario : "samurai";
  if (!SCENARIOS.some((item) => item.id === scenario)) throw new Error("Unknown scenario");
  return {scenario, width: number(Object.hasOwn(options, "width") ? options.width : 1000, "width", 320, 1920, true),
    height: number(Object.hasOwn(options, "height") ? options.height : 650, "height", 320, 1200, true),
    capabilities: capabilities(options.capabilities ?? {}), controls: controls(options.controls ?? {})};
}
const FIELDS = {
  snapshot: [], execute: [], idle: [], respawn: [],
  reset: ["scenario", "width", "height", "capabilities", "controls"],
  advance: ["seconds"], click: ["id", "x", "y", "inputType"], pointer: ["phase", "x", "y", "inputType"],
  scroll: ["id", "delta"], configure: ["values"], capabilities: ["values"], hub: ["method", "value"],
  text: ["id", "text"], focus: ["id", "focused", "enterPressed"], key: ["key", "phase"],
  fixture: ["operation"],
};
export function validateCommand(value) {
  object(value, "command");
  const action = value.action;
  if (typeof action !== "string" || !Object.hasOwn(FIELDS, action)) throw new Error("Unknown command");
  keys(value, new Set(["action", ...FIELDS[action]]), "command");
  const request = clone(value);
  if (action === "reset") {
    const options = {...request}; delete options.action;
    return {action, ...validateOptions(options)};
  }
  if (action === "advance") number(request.seconds, "seconds", 0, 60);
  if (action === "text" || action === "focus") {
    request.id = textNodeId(request.id);
    if (action === "text") {
      if (typeof request.text !== "string" || [...request.text].length > 120
        || [...request.text].some((char) => char.length === 1 && /[\ud800-\udfff]/.test(char))) {
        throw new Error("Text must contain at most 120 valid Unicode characters");
      }
    } else {
      if (typeof request.focused !== "boolean") throw new Error("Focused must be boolean");
      if ("enterPressed" in request && typeof request.enterPressed !== "boolean") throw new Error("EnterPressed must be boolean");
    }
  }
  if (action === "key" && (request.key !== "RightShift" || !["down", "up"].includes(request.phase))) throw new Error("Unsupported keyboard key or phase");
  if (action === "fixture" && !["recreate-opener", "recreate-popup", "close-popup", "samurai-layout", "raid-results", "boss-invite", "dismiss-invite"].includes(request.operation)) throw new Error("Unknown fixture operation");
  if (action === "click" || action === "pointer") {
    if (action === "pointer" || !("id" in request)) for (const name of ["x", "y"]) number(request[name], name, -4096, 4096);
    if ("id" in request && (typeof request.id !== "string" || request.id.length > 100)) throw new Error("Invalid node id");
    if ("inputType" in request && !["mouse", "touch"].includes(request.inputType)) throw new Error("Invalid inputType");
    if (action === "pointer" && !["down", "move", "up"].includes(request.phase)) throw new Error("Invalid pointer phase");
  }
  if (action === "scroll") {
    if (typeof request.id !== "string" || request.id.length > 100) throw new Error("Invalid scroll node id");
    number(request.delta, "delta", -2000, 2000);
  }
  if (action === "configure") request.values = controls(request.values);
  if (action === "capabilities") request.values = capabilities(request.values);
  if (action === "hub") {
    if (!["Load", "StopModule", "Stop", "ToggleTools", "SetCollapsed"].includes(request.method)) throw new Error("Unknown hub control");
    if (request.method === "SetCollapsed" && typeof request.value !== "boolean") throw new Error("SetCollapsed requires a boolean value");
  }
  return request;
}
export function validateReport(report, metadata) {
  object(report, "report");
  if (report.kind !== "roblox-hub-simulation" || report.schemaVersion !== 1 || report.historyTruncated) throw new Error("Replay requires a complete simulator export");
  if (!Array.isArray(report.commands) || report.commands.length > 10000) throw new Error("Invalid replay command sequence");
  if (report.bundle?.sha256 !== metadata.sha256) throw new Error("Bundle hash differs from the report; load its matching simulator release");
  const initialOptions = validateOptions(object(report.initialOptions, "initial options"));
  const commands = report.commands.map(validateCommand);
  object(report.snapshot, "report snapshot");
  return {initialOptions, commands, expectedSnapshot: clone(report.snapshot)};
}
export function stableJSON(value) {
  if (Array.isArray(value)) return `[${value.map(stableJSON).join(",")}]`;
  if (value && typeof value === "object") return `{${Object.keys(value).sort().map((key) => `${JSON.stringify(key)}:${stableJSON(value[key])}`).join(",")}}`;
  return JSON.stringify(value);
}
