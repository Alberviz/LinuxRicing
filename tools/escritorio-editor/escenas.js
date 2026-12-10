const $ = (s, r = document) => r.querySelector(s);
const esc = (s) => String(s ?? "").replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]);
const pad = (n) => String(n).padStart(2, "0");
const W = 1920, H = 1080, GRID = 8, SNAP = 7;
const FAMS = ["Geist", "Geist Mono", "Noto Serif Display"];
const DEFAULT_THEME = { ink: "#f3ecc8", accent: "#86cbc4", hot: "#ee8462", sans: "Geist", mono: "Geist Mono", display: "Geist Mono", skew: -0.325 };
const ROLES = [["ink", "Tinta"], ["accent", "Acento"], ["hot", "Aviso"]];
const DEV = { casco: "Casco", raton: "Ratón", mando: "Mando" };

const TYPES = {
  clock: { name: "Reloj", w: null },
  date: { name: "Fecha", w: null },
  next: { name: "Siguiente", w: 470 },
  countdown: { name: "Cuenta atrás", w: 470 },
  day: { name: "Hoy", w: 470 },
  focus: { name: "Foco", w: 470 },
  music: { name: "Música", w: 470 },
  battery: { name: "Batería", w: 470 },
  ai: { name: "IA", w: 470 },
  label: { name: "Rótulo", w: 300 },
  line: { name: "Línea", w: 52 },
  stack: { name: "Pila", w: 470 },
  space: { name: "Espacio", w: null },
};

const F = {
  num: (k, label, def, step = 1) => ({ k, label, t: "num", def, step }),
  text: (k, label, def) => ({ k, label, t: "text", def }),
  bool: (k, label, def) => ({ k, label, t: "bool", def }),
  font: (k, label) => ({ k, label, t: "font" }),
  color: (k, label, def) => ({ k, label, t: "color", def }),
  sel: (k, label, def, opts) => ({ k, label, t: "sel", def, opts }),
};
const GAUGE = [F.text("label", "Rótulo"), F.num("size", "Tamaño", 24), F.num("nameWidth", "Ancho nombre", 150), F.num("valueWidth", "Ancho valor", 92), F.num("barHeight", "Alto barra", 22), F.num("spacing", "Separación", 22)];
const SCHEMA = {
  clock: [F.num("size", "Tamaño", 148), F.font("family", "Fuente"), F.num("weight", "Peso", 500, 50), F.num("tracking", "Espaciado", -0.04, 0.01), F.bool("blink", "Parpadeo", true), F.color("color", "Color")],
  date: [F.num("size", "Tamaño", 21), F.num("tracking", "Espaciado", 0.22, 0.01), F.bool("weather", "Tiempo", true), F.bool("upper", "Mayúsculas", true), F.text("format", "Formato", "ddd d MMM"), F.color("color", "Color")],
  next: [F.text("label", "Rótulo", "Siguiente"), F.num("titleSize", "Título", 70), F.num("titleWeight", "Peso título", 750, 50), F.font("titleFamily", "Fuente título"), F.bool("upper", "Mayúsculas", true), F.num("etaSize", "Tamaño «en N min»", 44), F.color("etaColor", "Color «en N min»")],
  countdown: [F.num("count", "Segmentos", 24), F.color("fill", "Relleno")],
  day: [F.text("label", "Rótulo", "Hoy"), F.num("maxRows", "Filas", 5), F.num("rowHeight", "Alto fila", 44), F.num("size", "Tamaño", 25), F.num("timeWidth", "Ancho hora", 90), F.bool("upper", "Mayúsculas", false)],
  focus: [F.text("label", "Rótulo", "Foco"), F.num("rowHeight", "Alto fila", 46), F.num("size", "Tamaño", 27), F.num("indexWidth", "Ancho índice", 44)],
  music: [F.num("coverSize", "Carátula", 76), F.bool("showLabel", "Rótulo", true)],
  battery: GAUGE,
  ai: [...GAUGE, F.bool("showSub", "Subtítulo", true)],
  label: [F.text("text", "Texto", "Rótulo"), F.color("color", "Color"), F.bool("rule", "Filete", true)],
  line: [F.sel("dot", "Punto", "right", ["left", "right", "none"])],
  stack: [F.num("spacing", "Separación", 0)],
  space: [F.num("h", "Alto", 20)],
};
const ADD_DEFAULTS = {
  clock: { size: 148 }, date: {}, next: {}, countdown: {}, day: { maxRows: 4 }, focus: {}, music: {}, battery: {}, ai: {},
  label: { text: "Rótulo" }, line: {}, stack: { spacing: 24, items: [{ type: "next" }, { type: "day", maxRows: 4 }] }, space: {},
};

const TEMPLATE = (wallpaper) => ({
  wallpaper,
  theme: { ink: DEFAULT_THEME.ink, accent: DEFAULT_THEME.accent, hot: DEFAULT_THEME.hot, display: DEFAULT_THEME.display },
  blocks: [
    { type: "clock", x: 92, y: 84, size: 148 },
    { type: "date", x: 92, y: 262 },
    { type: "stack", x: 92, y: 336, w: 470, spacing: 34, items: [{ type: "next" }, { type: "day", maxRows: 4, rowHeight: 42 }] },
    { type: "focus", right: 92, y: 96, w: 470 },
    { type: "music", x: 92, bottom: 70, w: 470 },
    { type: "battery", right: 92, y: 508, w: 470 },
    { type: "ai", right: 92, y: 748, w: 470 },
  ],
});

const state = { walls: [], stems: new Set(), wall: null, scene: null, sel: -1, data: null, role: "ink", palette: [], scale: 1, drag: null };
const history = [];
let lastSnap = { key: "", at: 0 };
let saveTimer = 0, saveChain = Promise.resolve(), saveSeq = 0;

const stem = (name) => name.replace(/\.[^.]+$/, "");
const hasScene = (name) => state.stems.has(stem(name));
const theme = () => ({ ...DEFAULT_THEME, ...(state.scene?.theme ?? {}) });
const defOf = (type, k) => SCHEMA[type]?.find((f) => f.k === k)?.def;
const val = (b, k) => b[k] ?? defOf(b.type, k);

const hexRgb = (h) => { const m = /^#?([0-9a-f]{6})$/i.exec(h ?? ""); const n = m ? parseInt(m[1], 16) : 0xffffff; return [n >> 16, (n >> 8) & 255, n & 255]; };
const rgba = (h, a) => { const [r, g, b] = hexRgb(h); return "rgba(" + r + "," + g + "," + b + "," + a + ")"; };
const toHex = (r, g, b) => "#" + [r, g, b].map((v) => Math.round(v).toString(16).padStart(2, "0")).join("");
const fam = (f) => "'" + f + "'";

function status(text, cls = "") { const s = $("#saved"); s.textContent = text; s.className = "saved " + cls; }

function snapshot(key) {
  const now = performance.now();
  if (key && key === lastSnap.key && now - lastSnap.at < 900) { lastSnap.at = now; return; }
  history.push(JSON.stringify(state.scene));
  if (history.length > 120) history.shift();
  lastSnap = { key, at: now };
  $("#btn-undo").disabled = false;
}
function undo() {
  if (!history.length || !state.scene) return;
  state.scene = JSON.parse(history.pop());
  lastSnap = { key: "", at: 0 };
  $("#btn-undo").disabled = !history.length;
  if (state.sel >= state.scene.blocks.length) state.sel = state.scene.blocks.length - 1;
  renderAll();
  scheduleSave();
}

function scheduleSave() {
  status("Guardando…");
  clearTimeout(saveTimer);
  saveTimer = setTimeout(flushSave, 400);
}
function flushSave() {
  clearTimeout(saveTimer);
  if (!state.scene || !state.wall) return saveChain;
  const name = stem(state.wall), body = JSON.stringify(state.scene), seq = ++saveSeq;
  saveChain = saveChain.then(async () => {
    try {
      const r = await fetch("/api/escenas/" + encodeURIComponent(name), { method: "PUT", headers: { "content-type": "application/json" }, body });
      if (!r.ok) throw new Error(await r.text());
      state.stems.add(name);
      if (seq === saveSeq) status("Guardado · se ve ya en el escritorio", "ok");
      updateWallHeader();
    } catch (e) {
      status("No se pudo guardar: " + e.message, "err");
    }
  });
  return saveChain;
}

const hhmm = (d) => d.toLocaleTimeString("es-ES", { hour: "2-digit", minute: "2-digit", hour12: false });
const clean = (t) => t.replace(/^CW[A-Z]? - /, "").split(" — ")[0].split(" (")[0].replace(/ - partido.*/, "");
const daysLate = (iso) => iso ? Math.floor((Date.now() - new Date(iso + "T23:59:59")) / 86400000) + 1 : 0;
const mmss = (s) => Math.floor(s / 60) + ":" + pad(Math.floor(s % 60));

function qtFormat(d, fmt) {
  const L = "es-ES";
  const map = {
    dddd: () => d.toLocaleDateString(L, { weekday: "long" }), ddd: () => d.toLocaleDateString(L, { weekday: "short" }).replace(/\./g, ""),
    dd: () => pad(d.getDate()), d: () => String(d.getDate()),
    MMMM: () => d.toLocaleDateString(L, { month: "long" }), MMM: () => d.toLocaleDateString(L, { month: "short" }).replace(/\./g, ""),
    MM: () => pad(d.getMonth() + 1), M: () => String(d.getMonth() + 1),
    yyyy: () => String(d.getFullYear()), yy: () => String(d.getFullYear()).slice(-2),
    HH: () => pad(d.getHours()), mm: () => pad(d.getMinutes()),
  };
  return fmt.replace(/dddd|ddd|dd|d|MMMM|MMM|MM|M|yyyy|yy|HH|mm/g, (t) => map[t]());
}

function model() {
  const data = state.data, n = new Date();
  const hoy = data?.agenda?.hoy;
  const evs = (data?.agenda?.dias?.find((d) => d.fecha === hoy)?.eventos ?? []).filter((e) => !e.todo_el_dia)
    .map((e) => ({ t: clean(e.titulo), a: new Date(e.inicio), b: new Date(e.fin), lugar: e.lugar?.split(",")[0] }));
  const next = evs.find((e) => e.b > n) ?? null;
  const tasks = (data?.foco?.tareas ?? []).filter((x) => x.estado !== "hecha").sort((a, b) => (a.prioridad ?? 9) - (b.prioridad ?? 9)).slice(0, 6)
    .map((x) => ({ t: clean(x.titulo), late: daysLate(x.fecha_limite) }));
  const devs = ["casco", "raton", "mando"].map((k) => { const d = (data?.devices ?? []).find((x) => x.kind === k); return { name: DEV[k], on: !!(d?.connected && typeof d.battery === "number"), v: d?.battery ?? 0 }; });
  const ia = (data?.uso?.cuentas ?? []).map((c) => {
    const w = (tp) => c.ventanas?.find((x) => x.tipo === tp);
    const l5 = w("5h") ? 100 - Math.round(w("5h").usado_pct) : 100, lw = w("semanal") ? 100 - Math.round(w("semanal").usado_pct) : 100;
    const [prov, acct] = c.nombre.split(" · ");
    return { name: prov === "Claude" ? acct : prov, left: Math.min(l5, lw), weekly: lw <= l5 };
  });
  const t = data?.tiempo?.ahora;
  const weather = t ? Math.round(t.temp) + "° " + (t.cielo ?? "") : "";
  let mu = data?.musica ?? { status: "Playing", artist: "Hans Zimmer", title: "Day One", pos: 95, len: 199, at: Date.now(), art: "" };
  mu = { ...mu, now: Math.min(mu.len || 0, mu.pos + (mu.status === "Playing" ? (Date.now() - mu.at) / 1000 : 0)) };
  const prevEnd = [...evs].reverse().find((e) => e.b <= n)?.b ?? null;
  return { n, evs, next, tasks, devs, ia, weather, mu, prevEnd };
}

function segs(count, filled, pulseAt, gap, height, fill, track = 0.45) {
  let h = "";
  for (let i = 0; i < count; i++) h += "<i" + (i < filled ? ' class="on"' : i === pulseAt ? ' class="pulse"' : "") + (i >= filled && i !== pulseAt && track !== 0.45 ? ' style="opacity:' + track + '"' : "") + "></i>";
  return '<div class="sc-seg" style="--n:' + count + ";--g:" + gap + "px;height:" + height + "px;--fill:" + fill + '">' + h + "</div>";
}
const labelHtml = (text, color, rule = true) => '<div class="sc-label"' + (color ? ' style="color:' + color + '"' : "") + "><span>" + esc(String(text).toUpperCase()) + "</span>" + (rule ? "<i></i>" : "") + "</div>";
const spacer = (h) => '<div style="height:' + h + 'px"></div>';
const col = (b, k, fallback) => b[k] ?? fallback;

function countdownHtml(b, m, fillDefault, count = 24) {
  const nx = m.next, fill = fillDefault;
  if (!nx) return "";
  if (nx.a <= m.n) { const f = Math.min(1, (m.n - nx.a) / (nx.b - nx.a)); return '<div class="sc-live" style="--fill:' + fill + '"><i style="width:' + (f * 100).toFixed(1) + '%"></i></div>'; }
  const from = Math.max(+(m.prevEnd ?? 0), +nx.a - 4 * 3600e3), f = Math.min(1, Math.max(0, (m.n - from) / (nx.a - from)));
  const k = Math.floor(f * count);
  return segs(count, k, Math.min(count - 1, k), 4, 16, fill, 0.5);
}

function content(b, m) {
  const T = theme(), v = (k) => val(b, k);
  switch (b.type) {
    case "clock": {
      const size = v("size"), ls = size * v("tracking"), style = "font:" + v("weight") + " " + size + "px/1.2 " + (b.family ? fam(b.family) : "var(--display)") + ";letter-spacing:" + ls + "px;color:" + (b.color ?? "var(--ink)");
      return '<div style="display:flex;white-space:nowrap;' + style + '"><span>' + pad(m.n.getHours()) + '</span><span class="colon' + (v("blink") ? " blink" : "") + '">:</span><span>' + pad(m.n.getMinutes()) + "</span></div>";
    }
    case "date": {
      const size = v("size"), raw = qtFormat(m.n, v("format")) + (v("weather") && m.weather ? " · " + m.weather : "");
      return '<div style="white-space:nowrap;font:500 ' + size + "px/1.3 var(--mono);letter-spacing:" + size * v("tracking") + "px;color:" + (b.color ?? "var(--dim)") + '">' + esc(v("upper") ? raw.toUpperCase() : raw) + "</div>";
    }
    case "next": {
      const nx = m.next, tf = b.titleFamily ? fam(b.titleFamily) : "var(--sans)", tsz = v("titleSize");
      let eta = "nada más hoy";
      if (nx) { if (nx.a <= m.n) eta = "Ahora"; else { const mm = Math.max(0, Math.round((nx.a - m.n) / 60000)), h = Math.floor(mm / 60); eta = "en " + (h ? h + " h " + pad(mm % 60) : mm + " min"); } }
      const etaCol = b.etaColor ?? "var(--accent)";
      return labelHtml(v("label")) +
        '<div class="sc-t" style="padding-top:22px;font:' + v("titleWeight") + " " + tsz + "px/1.25 " + tf + ";letter-spacing:" + -tsz * 0.02 + 'px">' + esc(nx ? (v("upper") ? nx.t.toUpperCase() : nx.t) : "Libre") + "</div>" +
        '<div style="padding-top:14px;font:600 ' + v("etaSize") + "px/1.25 var(--sans);color:" + etaCol + '">' + esc(eta) + "</div>" +
        (nx ? '<div style="padding-top:8px;font:400 21px/1.3 var(--mono);color:var(--dim);white-space:nowrap">' + hhmm(nx.a) + (nx.lugar ? " · " + esc(nx.lugar) + ' <span class="ms" style="font-size:20px;color:var(--faint);vertical-align:-3px;margin-left:8px">north_east</span>' : "") + "</div>" + spacer(20) + countdownHtml(b, m, etaCol) : "");
    }
    case "countdown": return countdownHtml(b, m, b.fill ?? "var(--accent)", v("count"));
    case "day": {
      const maxRows = v("maxRows"), size = v("size"), rh = v("rowHeight"), tw = v("timeWidth");
      let rows = m.evs;
      if (rows.length > maxRows) { const i = m.next ? rows.indexOf(m.next) : rows.length; const s = Math.min(Math.max(0, i - 1), rows.length - maxRows); rows = rows.slice(s, s + maxRows); }
      return labelHtml(v("label")) + spacer(8) + rows.map((e) => {
        const done = e.b <= m.n, isNext = e === m.next, tt = v("upper") ? e.t.toUpperCase() : e.t;
        return '<div class="sc-row" style="height:' + rh + 'px;white-space:nowrap"><span style="position:absolute;left:0;font:400 ' + (size - 2) + "px var(--mono);color:" + (done ? "var(--faint)" : "var(--dim)") + '">' + hhmm(e.a) + '</span><span class="sc-t" style="position:absolute;left:' + tw + "px;right:40px;font:500 " + size + "px var(--sans);color:" + (done ? "var(--faint)" : "var(--ink)") + '">' + esc(tt) + '</span><span style="position:absolute;right:0;font:400 18px var(--mono);color:' + (isNext ? "var(--accent)" : "var(--faint)") + '">' + (done ? "✓" : isNext ? "●" : "") + "</span></div>";
      }).join("") + (rows.length ? "" : '<div style="padding-top:8px;font:400 ' + size + 'px var(--sans);color:var(--faint)">Nada en la agenda</div>');
    }
    case "focus": {
      const size = v("size"), rh = v("rowHeight"), iw = v("indexWidth");
      return labelHtml(v("label")) + spacer(8) + m.tasks.slice(0, 5).map((x, i) =>
        '<div class="sc-row" style="height:' + rh + 'px;white-space:nowrap"><span style="position:absolute;left:0;font:400 ' + (size - 4) + 'px var(--mono);color:var(--accent)">' + pad(i + 1) + '</span><span class="sc-t" style="position:absolute;left:' + iw + "px;right:" + (x.late > 0 ? 16 + String(x.late).length * 12 + 26 : 0) + "px;font:500 " + size + 'px var(--sans)">' + esc(x.t) + "</span>" +
        (x.late > 0 ? '<span style="position:absolute;right:0;font:700 ' + (size - 6) + 'px var(--sans);color:var(--hot)">' + x.late + " d</span>" : "") + "</div>").join("") +
        (m.tasks.length ? "" : '<div style="padding-top:8px;font:400 ' + size + 'px var(--sans);color:var(--faint)">Foco libre</div>');
    }
    case "music": {
      const mu = m.mu, cs = v("coverSize"), f = mu.len ? mu.now / mu.len : 0;
      const cover = mu.art && /^https?:/.test(mu.art) ? '<span class="sc-cover art" style="width:' + cs + "px;height:" + cs + "px;background-image:url(" + esc(mu.art) + ')"></span>' : '<span class="sc-cover" style="width:' + cs + "px;height:" + cs + 'px"><span class="ms" style="font-size:' + Math.round(cs * 0.42) + 'px">music_note</span></span>';
      return (v("showLabel") ? labelHtml(mu.status === "Playing" ? "Sonando" : "En pausa") + spacer(16) : "") +
        '<div style="display:flex;gap:20px;align-items:center">' + cover + '<div style="min-width:0;display:grid;gap:4px"><div class="sc-t" style="font:700 30px/1.25 var(--sans)">' + esc(mu.title || "Spotify") + '</div><div class="sc-t" style="font:400 21px/1.3 var(--mono);color:var(--dim)">' + esc(mu.artist) + "</div></div></div>" +
        '<div class="sc-bar"><span>' + mmss(mu.now) + '</span><span class="tr"><i style="width:' + (f * 100).toFixed(1) + '%"></i></span><span>' + mmss(mu.len) + "</span></div>";
    }
    case "battery":
    case "ai": {
      const size = v("size"), nw = v("nameWidth"), vw = v("valueWidth"), bh = v("barHeight"), ai = b.type === "ai";
      const label = b.label ?? (ai ? "IA · lo que queda" : "Batería");
      const items = ai ? m.ia.map((c) => ({ name: c.name, on: true, v: c.left, low: c.left < 16, sub: v("showSub") ? (c.weekly ? "límite semanal" : "límite de 5 h") : "" })) : m.devs.map((d) => ({ name: d.name, on: d.on, v: d.v, low: d.on && d.v < 20, sub: "" }));
      return (label ? labelHtml(label) : "") + items.map((g) => {
        const fill = g.low ? "var(--hot)" : "var(--ink)";
        return '<div><div class="sc-g" style="grid-template-columns:' + nw + "px 1fr " + vw + "px;min-height:" + bh + "px;font-size:" + size + 'px"><span class="n" style="color:' + (g.on ? "var(--ink)" : "var(--faint)") + '">' + esc(g.name) + "</span>" +
          segs(10, g.on ? Math.round(g.v / 10) : 0, -1, 5, bh, fill) + '<span class="v" style="font-size:' + (g.on ? size + 2 : size - 5) + "px;color:" + (!g.on ? "var(--faint)" : g.low ? "var(--hot)" : "var(--ink)") + '">' + (g.on ? Math.round(g.v) + "%" : "apagado") + "</span></div>" + (g.sub ? '<div class="sc-sub">' + g.sub + "</div>" : "") + "</div>";
      }).join("");
    }
    case "label": return labelHtml(v("text"), b.color, v("rule"));
    case "line": {
      const dot = v("dot"), dl = dot === "left";
      return '<div style="position:relative;height:8px"><i style="position:absolute;top:3.25px;left:' + (dl ? 4 : 0) + "px;right:" + (dot === "right" ? 4 : 0) + 'px;height:1.5px;background:' + rgba(T.ink, 0.45) + '"></i>' + (dot === "none" ? "" : '<i style="position:absolute;top:0;' + (dl ? "left" : "right") + ':0;width:8px;height:8px;border-radius:4px;background:var(--accent)"></i>') + "</div>";
    }
    case "stack": {
      const items = Array.isArray(b.items) ? b.items : [];
      return '<div style="display:flex;flex-direction:column;gap:' + v("spacing") + 'px">' + items.map((it) => '<div' + (it.w ? ' style="width:' + it.w + 'px"' : "") + ">" + content(it, m) + "</div>").join("") + "</div>";
    }
    case "space": return spacer(v("h"));
    default: return '<div class="sc-unknown">tipo desconocido: ' + esc(b.type) + "</div>";
  }
}

function blockWidth(b) {
  if (b.w) return b.w + "px";
  const d = TYPES[b.type]?.w;
  return d ? d + "px" : "max-content";
}
function posStyle(el, b) {
  el.style.left = b.right === undefined ? (b.x ?? 0) + "px" : "auto";
  el.style.right = b.right === undefined ? "auto" : b.right + "px";
  el.style.top = b.bottom === undefined ? (b.y ?? 0) + "px" : "auto";
  el.style.bottom = b.bottom === undefined ? "auto" : b.bottom + "px";
}

const stage = $("#stage"), layer = $("#blocks"), guides = $("#guides"), viewport = $("#viewport");

function renderStage() {
  const T = theme(), s = stage.style;
  s.setProperty("--ink", T.ink); s.setProperty("--dim", rgba(T.ink, 0.62)); s.setProperty("--faint", rgba(T.ink, 0.32));
  s.setProperty("--accent", T.accent); s.setProperty("--hot", T.hot);
  s.setProperty("--sans", fam(T.sans) + ",sans-serif"); s.setProperty("--mono", fam(T.mono) + ",monospace"); s.setProperty("--display", fam(T.display) + ",monospace");
  s.setProperty("--sk", Math.atan(T.skew) * 180 / Math.PI + "deg");
  stage.classList.toggle("nowall", !state.wall);
  if (!state.scene) { layer.innerHTML = ""; return; }
  const m = model();
  layer.innerHTML = state.scene.blocks.map((b, i) => '<div class="blk" data-i="' + i + '" style="width:' + blockWidth(b) + '">' + content(b, m) + "</div>").join("");
  layer.querySelectorAll(".blk").forEach((el) => posStyle(el, state.scene.blocks[+el.dataset.i]));
  applySelection();
}

function applySelection() {
  layer.querySelectorAll(".blk").forEach((el) => {
    const on = +el.dataset.i === state.sel;
    el.classList.toggle("sel", on);
    el.querySelector(":scope > .hnd")?.remove();
    if (on) {
      const h = document.createElement("div");
      h.className = "hnd " + (state.scene.blocks[state.sel].right !== undefined ? "l" : "r");
      el.append(h);
    }
  });
}

const blkEl = (i) => layer.querySelector('.blk[data-i="' + i + '"]');
const rectOf = (el) => ({ L: el.offsetLeft, T: el.offsetTop, w: el.offsetWidth, h: el.offsetHeight });

function place(b, L, T, w, h) {
  if (b.right !== undefined) b.right = Math.round(W - L - w); else b.x = Math.round(L);
  if (b.bottom !== undefined) b.bottom = Math.round(H - T - h); else b.y = Math.round(T);
}

function nudge(dx, dy) {
  const b = state.scene?.blocks[state.sel];
  if (!b) return;
  snapshot("nudge");
  if (b.right !== undefined) b.right -= dx; else b.x = (b.x ?? 0) + dx;
  if (b.bottom !== undefined) b.bottom -= dy; else b.y = (b.y ?? 0) + dy;
  posStyle(blkEl(state.sel), b);
  syncProps();
  scheduleSave();
}

function showGuides(xs, ys) {
  guides.innerHTML = xs.map((x) => '<i class="gl v" style="left:' + x + 'px"></i>').join("") + ys.map((y) => '<i class="gl h" style="top:' + y + 'px"></i>').join("");
}

function snapAxis(start, size, targets, anchoredEnd) {
  let best = null;
  for (const t of targets) for (const off of [0, size / 2, size]) {
    const d = t - (start + off);
    if (Math.abs(d) <= SNAP && (best === null || Math.abs(d) < Math.abs(best.d))) best = { d, line: t };
  }
  if (best) return { pos: start + best.d, line: best.line };
  const edge = anchoredEnd ? start + size : start, snapped = Math.round(edge / GRID) * GRID;
  return { pos: start + snapped - edge, line: null };
}

layer.addEventListener("pointerdown", (e) => {
  if (e.button !== 0) return;
  const hnd = e.target.closest(".hnd"), el = e.target.closest(".blk");
  if (!el) return;
  const i = +el.dataset.i, b = state.scene.blocks[i];
  if (state.sel !== i) { state.sel = i; applySelection(); renderPanel(); }
  const r = rectOf(el);
  state.drag = { mode: hnd ? "resize" : "move", i, el, x0: e.clientX, y0: e.clientY, r, moved: false, noSnap: e.altKey };
  stage.setPointerCapture(e.pointerId);
  e.preventDefault();
});
stage.addEventListener("pointerdown", (e) => {
  if (e.target === stage || e.target === layer || e.target === guides) { state.sel = -1; applySelection(); renderPanel(); }
});
stage.addEventListener("pointermove", (e) => {
  const d = state.drag;
  if (!d) return;
  const dx = (e.clientX - d.x0) / state.scale, dy = (e.clientY - d.y0) / state.scale;
  if (!d.moved) {
    if (Math.hypot(dx, dy) * state.scale < 3) return;
    d.moved = true;
    snapshot("drag" + performance.now());
    d.el.classList.add("dragging");
  }
  const b = state.scene.blocks[d.i];
  if (d.mode === "resize") {
    const dir = b.right !== undefined ? -1 : 1;
    b.w = Math.max(40, Math.round((d.r.w + dx * dir) / (d.noSnap || e.altKey ? 1 : GRID)) * (d.noSnap || e.altKey ? 1 : GRID));
    d.el.style.width = b.w + "px";
  } else {
    let L = d.r.L + dx, T = d.r.T + dy, gx = [], gy = [];
    if (!e.altKey) {
      const others = [...layer.querySelectorAll(".blk")].filter((o) => o !== d.el).map(rectOf);
      const tx = [0, W / 2, W], ty = [0, H / 2, H];
      for (const o of others) { tx.push(o.L, o.L + o.w / 2, o.L + o.w); ty.push(o.T, o.T + o.h / 2, o.T + o.h); }
      const sx = snapAxis(L, d.r.w, tx, b.right !== undefined), sy = snapAxis(T, d.r.h, ty, b.bottom !== undefined);
      L = sx.pos; T = sy.pos;
      if (sx.line !== null) gx.push(sx.line);
      if (sy.line !== null) gy.push(sy.line);
    }
    place(b, L, T, d.r.w, d.r.h);
    posStyle(d.el, b);
    showGuides(gx, gy);
  }
  syncProps();
  scheduleSave();
});
const endDrag = () => {
  const d = state.drag;
  if (!d) return;
  d.el.classList.remove("dragging");
  state.drag = null;
  showGuides([], []);
  renderBlist();
};
stage.addEventListener("pointerup", endDrag);
stage.addEventListener("pointercancel", endDrag);

function addBlock(type) {
  if (!state.scene) return;
  snapshot("");
  const b = { type, x: 120, y: 120, ...structuredClone(ADD_DEFAULTS[type]) };
  if (TYPES[type].w) b.w = TYPES[type].w;
  state.scene.blocks.push(b);
  state.sel = state.scene.blocks.length - 1;
  renderAll();
  scheduleSave();
}
function removeSelected() {
  if (!state.scene || state.sel < 0) return;
  snapshot("");
  state.scene.blocks.splice(state.sel, 1);
  state.sel = Math.min(state.sel, state.scene.blocks.length - 1);
  renderAll();
  scheduleSave();
}

document.addEventListener("keydown", (e) => {
  const inField = /^(INPUT|TEXTAREA|SELECT)$/.test(e.target.tagName);
  if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "z" && !(inField && e.target.type !== "color" && e.target.type !== "checkbox")) { e.preventDefault(); undo(); return; }
  if (inField || e.target.closest("dialog")) return;
  const step = e.shiftKey ? 10 : 1;
  if (e.key === "ArrowLeft") { nudge(-step, 0); e.preventDefault(); }
  else if (e.key === "ArrowRight") { nudge(step, 0); e.preventDefault(); }
  else if (e.key === "ArrowUp") { nudge(0, -step); e.preventDefault(); }
  else if (e.key === "ArrowDown") { nudge(0, step); e.preventDefault(); }
  else if (e.key === "Delete") { removeSelected(); e.preventDefault(); }
  else if (e.key === "Escape") { state.sel = -1; applySelection(); renderPanel(); }
});

const blockLabel = (b) => TYPES[b.type]?.name ?? b.type;
const posText = (b) => (b.right !== undefined ? "der " + b.right : "x " + (b.x ?? 0)) + " · " + (b.bottom !== undefined ? "inf " + b.bottom : "y " + (b.y ?? 0));

function renderBlist() {
  const sc = state.scene;
  $("#blocks-hint").textContent = sc ? sc.blocks.length + " en la escena" : "";
  $("#blist").innerHTML = sc ? sc.blocks.map((b, i) => '<li data-i="' + i + '" aria-selected="' + (i === state.sel) + '"><span>' + esc(blockLabel(b)) + '</span><span class="pos">' + posText(b) + "</span></li>").join("") : "";
  $("#addtype").disabled = $("#btn-add").disabled = !sc;
}
$("#blist").addEventListener("click", (e) => {
  const li = e.target.closest("li");
  if (!li) return;
  state.sel = +li.dataset.i;
  applySelection(); renderBlist(); renderPanel();
});
$("#addtype").innerHTML = Object.entries(TYPES).map(([k, t]) => '<option value="' + k + '">' + t.name + " — " + k + "</option>").join("");
$("#btn-add").addEventListener("click", () => addBlock($("#addtype").value));

function fieldHtml(b, f) {
  const cur = b[f.k], id = "f-" + f.k;
  let ctl = "";
  if (f.t === "num") ctl = '<input class="in" type="number" id="' + id + '" data-k="' + f.k + '" step="' + f.step + '" placeholder="' + f.def + '" value="' + (cur ?? "") + '">';
  else if (f.t === "text") ctl = '<input class="in" type="text" id="' + id + '" data-k="' + f.k + '" placeholder="' + esc(f.def ?? "") + '" value="' + esc(cur ?? "") + '">';
  else if (f.t === "bool") ctl = '<span class="chk"><input type="checkbox" id="' + id + '" data-k="' + f.k + '"' + (val(b, f.k) ? " checked" : "") + "></span>";
  else if (f.t === "font") ctl = '<select class="in" id="' + id + '" data-k="' + f.k + '"><option value="">Del tema</option>' + FAMS.map((x) => "<option" + (cur === x ? " selected" : "") + ">" + x + "</option>").join("") + "</select>";
  else if (f.t === "sel") ctl = '<select class="in" id="' + id + '" data-k="' + f.k + '">' + f.opts.map((x) => "<option" + (val(b, f.k) === x ? " selected" : "") + ">" + x + "</option>").join("") + "</select>";
  else if (f.t === "color") ctl = '<span class="col"><input type="color" id="' + id + '" data-k="' + f.k + '" value="' + (cur ?? theme().ink) + '">' + (cur ? '<button class="clr" data-clear="' + f.k + '">Quitar</button>' : '<span class="tm">del tema</span>') + "</span>";
  return '<label for="' + id + '">' + f.label + "</label>" + ctl;
}

function renderPanel() {
  const sec = $("#sec-props"), sc = state.scene;
  renderBlist();
  if (!sc) { sec.innerHTML = '<div class="sec-h"><h2>Propiedades</h2></div><p class="empty">Este fondo no tiene escena. Crea una desde la barra superior para empezar.</p>'; return; }
  const b = sc.blocks[state.sel];
  if (!b) { sec.innerHTML = '<div class="sec-h"><h2>Propiedades</h2></div><p class="empty">Selecciona un bloque en el lienzo o en la lista. Flechas para mover (Mayús: 10 px), Supr para borrar, Ctrl+Z para deshacer.</p>'; return; }
  const hx = b.right !== undefined ? "right" : "x", vy = b.bottom !== undefined ? "bottom" : "y";
  let h = '<div class="phead"><h2>' + esc(blockLabel(b)) + '</h2><button class="link" id="btn-del">Quitar</button></div><div class="meta" id="meta"></div><div class="fgrid">';
  h += '<label>Horizontal</label><span class="pair"><select class="in" data-anchor="h"><option value="x"' + (hx === "x" ? " selected" : "") + '>Izquierda</option><option value="right"' + (hx === "right" ? " selected" : "") + '>Derecha</option></select><input class="in" type="number" data-pos="' + hx + '"></span>';
  h += '<label>Vertical</label><span class="pair"><select class="in" data-anchor="v"><option value="y"' + (vy === "y" ? " selected" : "") + '>Arriba</option><option value="bottom"' + (vy === "bottom" ? " selected" : "") + '>Abajo</option></select><input class="in" type="number" data-pos="' + vy + '"></span>';
  h += '<label for="f-w">Ancho</label><input class="in" type="number" id="f-w" data-k="w" placeholder="' + (TYPES[b.type]?.w ?? "auto") + '" value="' + (b.w ?? "") + '">';
  const fs = SCHEMA[b.type] ?? [];
  if (fs.length) h += '<div class="divl"></div>' + fs.map((f) => fieldHtml(b, f)).join("");
  h += "</div>";
  if (b.type === "stack") h += '<div class="sub">Elementos (JSON)</div><textarea class="in" id="items" spellcheck="false">' + esc(JSON.stringify(b.items ?? [], null, 2)) + '</textarea><div class="perr" id="perr"></div>';
  sec.innerHTML = h;
  syncProps();
}

function syncProps() {
  const b = state.scene?.blocks[state.sel];
  if (!b) return;
  const el = blkEl(state.sel);
  const meta = $("#meta");
  if (meta && el) meta.textContent = "x " + el.offsetLeft + " · y " + el.offsetTop + " · " + el.offsetWidth + " × " + el.offsetHeight;
  document.querySelectorAll("#sec-props [data-pos]").forEach((inp) => { if (document.activeElement !== inp) inp.value = b[inp.dataset.pos] ?? 0; });
  const w = $("#f-w");
  if (w && document.activeElement !== w) w.value = b.w ?? "";
  const bl = document.querySelector('#blist li[data-i="' + state.sel + '"] .pos');
  if (bl) bl.textContent = posText(b);
}

function setKey(b, k, v) { if (v === undefined || v === "") delete b[k]; else b[k] = v; }
function rerenderBlock(i) {
  const el = blkEl(i), b = state.scene.blocks[i];
  if (!el) return;
  el.style.width = blockWidth(b);
  posStyle(el, b);
  const hnd = el.querySelector(":scope > .hnd");
  el.innerHTML = content(b, model());
  if (hnd) el.append(hnd);
  syncProps();
}

const props = $("#sec-props");
props.addEventListener("input", onProp);
props.addEventListener("change", onProp);
props.addEventListener("click", (e) => {
  if (e.target.id === "btn-del") removeSelected();
  const c = e.target.closest("[data-clear]");
  if (c) { snapshot(""); setKey(state.scene.blocks[state.sel], c.dataset.clear, undefined); rerenderBlock(state.sel); renderPanel(); scheduleSave(); }
});
function onProp(e) {
  const t = e.target, b = state.scene?.blocks[state.sel];
  if (!b) return;
  if (t.id === "items") {
    try {
      const v = JSON.parse(t.value);
      if (!Array.isArray(v) || v.some((x) => !x || typeof x !== "object" || typeof x.type !== "string")) throw new Error("debe ser un array de objetos con «type»");
      snapshot("items"); b.items = v; t.classList.remove("bad"); $("#perr").textContent = "";
    } catch (err) { t.classList.add("bad"); $("#perr").textContent = String(err.message); return; }
  } else if (t.dataset.anchor) {
    if (e.type !== "change") return;
    snapshot("");
    const el = blkEl(state.sel), r = rectOf(el);
    if (t.dataset.anchor === "h") { delete b.x; delete b.right; if (t.value === "right") b.right = Math.round(W - r.L - r.w); else b.x = Math.round(r.L); }
    else { delete b.y; delete b.bottom; if (t.value === "bottom") b.bottom = Math.round(H - r.T - r.h); else b.y = Math.round(r.T); }
    renderPanel();
  } else if (t.dataset.pos) {
    snapshot("pos"); b[t.dataset.pos] = Number(t.value) || 0;
  } else if (t.dataset.k) {
    const k = t.dataset.k, f = k === "w" ? { t: "num" } : SCHEMA[b.type].find((x) => x.k === k);
    snapshot("k:" + k);
    if (f.t === "bool") { if (t.checked === f.def) delete b[k]; else b[k] = t.checked; }
    else if (f.t === "num") setKey(b, k, t.value === "" ? undefined : Number(t.value));
    else if (f.t === "color") { b[k] = t.value; if (e.type === "change") renderPanel(); }
    else setKey(b, k, t.value);
  } else return;
  rerenderBlock(state.sel);
  scheduleSave();
}

function renderTheme() {
  const sec = $("#sec-theme"), T = theme();
  if (!state.scene) { sec.innerHTML = ""; return; }
  const famSel = (k, label) => '<label for="t-' + k + '">' + label + '</label><select class="in" id="t-' + k + '" data-fam="' + k + '">' + FAMS.map((x) => "<option" + (T[k] === x ? " selected" : "") + ">" + x + "</option>").join("") + "</select>";
  sec.innerHTML = '<div class="sec-h"><h2>Tema</h2></div><div class="roles" id="roles">' + ROLES.map(([k, n]) =>
    '<div class="role" data-role="' + k + '" aria-current="' + (state.role === k) + '"><span class="rn">' + n + '</span><input type="color" data-trole="' + k + '" value="' + T[k] + '" aria-label="' + n + '"><span class="mono" style="font:500 12px \'Geist Mono\',monospace;color:var(--dim)">' + T[k] + "</span></div>").join("") + "</div>" +
    '<div class="sub tight">Del fondo · aplica a «' + ROLES.find((r) => r[0] === state.role)[1] + '»</div><div class="pal" id="pal">' + state.palette.map((c) => '<button style="background:' + c + '" data-c="' + c + '" title="' + c + '" aria-label="' + c + '"></button>').join("") + "</div>" +
    '<div class="sub tight">Tipografías</div><div class="fgrid">' + famSel("display", "Display") + famSel("sans", "Sans") + famSel("mono", "Mono") +
    '<label for="t-skew">Inclinación</label><input class="in" type="number" step="0.025" id="t-skew" data-skew placeholder="-0.325" value="' + (state.scene.theme?.skew ?? "") + '"></div>';
}
function setTheme(k, v, key) {
  snapshot("theme:" + key);
  state.scene.theme = { ...(state.scene.theme ?? {}) };
  if (v === "" || v === undefined || Number.isNaN(v)) delete state.scene.theme[k]; else state.scene.theme[k] = v;
  renderStage();
  scheduleSave();
}
$("#sec-theme").addEventListener("click", (e) => {
  const c = e.target.closest("[data-c]");
  if (c) { setTheme(state.role, c.dataset.c, "pal"); renderTheme(); return; }
  const r = e.target.closest("[data-role]");
  if (r && !e.target.matches("input")) { state.role = r.dataset.role; renderTheme(); }
});
$("#sec-theme").addEventListener("input", (e) => {
  const t = e.target;
  if (t.dataset.trole) { setTheme(t.dataset.trole, t.value, "c" + t.dataset.trole); t.nextElementSibling.textContent = t.value; if (state.role !== t.dataset.trole) { state.role = t.dataset.trole; document.querySelectorAll(".role").forEach((x) => x.setAttribute("aria-current", x.dataset.role === state.role)); } }
  else if (t.dataset.skew !== undefined) setTheme("skew", t.value === "" ? "" : Number(t.value), "skew");
});
$("#sec-theme").addEventListener("change", (e) => {
  const t = e.target;
  if (t.dataset.fam) setTheme(t.dataset.fam, t.value, "fam" + t.dataset.fam);
  if (t.dataset.trole) renderTheme();
});

async function extractPalette(name) {
  state.palette = [];
  if (!name) return;
  const img = new Image();
  img.src = "/thumb/" + encodeURIComponent(name);
  try { await img.decode(); } catch { return; }
  if (state.wall !== name) return;
  const c = document.createElement("canvas"); c.width = 96; c.height = 54;
  const ctx = c.getContext("2d", { willReadFrequently: true });
  ctx.drawImage(img, 0, 0, 96, 54);
  const px = ctx.getImageData(0, 0, 96, 54).data, buckets = new Map();
  for (let i = 0; i < px.length; i += 4) {
    const k = (px[i] >> 4) << 8 | (px[i + 1] >> 4) << 4 | px[i + 2] >> 4, e = buckets.get(k) ?? { n: 0, r: 0, g: 0, b: 0 };
    e.n++; e.r += px[i]; e.g += px[i + 1]; e.b += px[i + 2]; buckets.set(k, e);
  }
  const list = [...buckets.values()].map((e) => {
    const r = e.r / e.n, g = e.g / e.n, b = e.b / e.n, mx = Math.max(r, g, b), mn = Math.min(r, g, b);
    return { r, g, b, n: e.n, sat: mx ? (mx - mn) / mx : 0, lum: 0.2126 * r + 0.7152 * g + 0.0722 * b };
  });
  const score = (x) => x.n * (0.35 + x.sat * 1.6);
  list.sort((a, b) => score(b) - score(a));
  const dist = (a, b) => Math.hypot(a.r - b.r, a.g - b.g, a.b - b.b);
  const chosen = [];
  for (const x of list) { if (chosen.length >= 7) break; if (chosen.every((y) => dist(x, y) > 70)) chosen.push(x); }
  const byLum = [...list].filter((x) => x.n > 6).sort((a, b) => a.lum - b.lum);
  for (const x of [byLum[byLum.length - 1], byLum[0]]) if (x && chosen.every((y) => dist(x, y) > 40)) chosen.push(x);
  state.palette = chosen.sort((a, b) => b.lum - a.lum).map((x) => toHex(x.r, x.g, x.b));
  renderTheme();
}

function updateWallHeader() {
  const name = state.wall;
  $("#wallname").textContent = name ?? "Sin fondos";
  $("#wallthumb").src = name ? "/thumb/" + encodeURIComponent(name) : "";
  const has = name && hasScene(name);
  const h = $("#wallhas");
  h.textContent = has ? "con escena" : "sin escena";
  h.className = "wh" + (has ? " has" : "");
  $("#btn-create").hidden = !name || !!state.scene;
}

function renderAll() { renderStage(); renderPanel(); renderTheme(); updateWallHeader(); }

async function selectWall(name) {
  await flushSave();
  state.wall = name;
  state.sel = -1;
  history.length = 0; lastSnap = { key: "", at: 0 };
  $("#btn-undo").disabled = true;
  stage.style.backgroundImage = 'url("/full/' + encodeURIComponent(name) + '")';
  history_replace(name);
  const r = await fetch("/api/escenas/" + encodeURIComponent(stem(name)), { cache: "no-store" });
  state.scene = r.ok ? await r.json() : null;
  status("");
  renderAll();
  extractPalette(name);
}
function history_replace(name) { const u = new URL(location.href); u.searchParams.set("f", name); window.history.replaceState(null, "", u); }

$("#btn-create").addEventListener("click", () => {
  if (!state.wall || state.scene) return;
  state.scene = TEMPLATE(state.wall);
  state.sel = 0;
  renderAll();
  scheduleSave();
});
$("#btn-undo").addEventListener("click", undo);

const dlg = $("#walls");
let wfilter = "all";
function renderWalls() {
  const q = $("#wsearch").value.trim().toLowerCase();
  $("#wgrid").innerHTML = state.walls.filter((n) => n.toLowerCase().includes(q) && (wfilter === "all" || hasScene(n))).map((n) =>
    '<button class="cell" data-n="' + esc(n) + '" aria-current="' + (n === state.wall) + '"><span class="im"><img loading="lazy" src="/thumb/' + encodeURIComponent(n) + '" alt=""></span><span class="cap"><span>' + esc(stem(n)) + "</span>" + (hasScene(n) ? '<span class="has">escena</span>' : "") + "</span></button>").join("") ||
    '<p class="empty" style="padding:12px">Nada que mostrar.</p>';
}
$("#wallsel").addEventListener("click", () => { renderWalls(); dlg.showModal(); $("#wsearch").focus(); });
$("#walls-close").addEventListener("click", () => dlg.close());
$("#wsearch").addEventListener("input", renderWalls);
$("#wfilter").addEventListener("click", (e) => {
  const b = e.target.closest("button");
  if (!b) return;
  wfilter = b.dataset.v;
  document.querySelectorAll("#wfilter button").forEach((x) => x.setAttribute("aria-checked", x === b));
  renderWalls();
});
$("#wgrid").addEventListener("click", (e) => {
  const c = e.target.closest(".cell");
  if (!c) return;
  dlg.close();
  selectWall(c.dataset.n);
});
dlg.addEventListener("click", (e) => { if (e.target === dlg) dlg.close(); });

function fit() {
  const pad = 28, w = viewport.clientWidth - pad * 2, h = viewport.clientHeight - pad * 2;
  state.scale = Math.max(0.05, Math.min(w / W, h / H));
  stage.style.transform = "translate(-50%,-50%) scale(" + state.scale + ")";
  stage.style.setProperty("--inv", String(1 / state.scale));
}
new ResizeObserver(fit).observe(viewport);

async function loadData() {
  try { state.data = await fetch("/api/data").then((r) => r.json()); } catch { }
  if (!state.drag && state.scene) renderStage();
}

async function init() {
  fit();
  const [walls, stems] = await Promise.all([fetch("/api/wallpapers").then((r) => r.json()), fetch("/api/escenas").then((r) => r.json())]);
  state.walls = walls; state.stems = new Set(stems);
  loadData();
  setInterval(loadData, 60000);
  setInterval(() => { if (!state.drag && state.scene && document.activeElement?.tagName !== "TEXTAREA") renderStage(); }, 15000);
  const want = new URL(location.href).searchParams.get("f");
  const first = walls.includes(want) ? want : walls.find(hasScene) ?? walls[0];
  if (first) await selectWall(first); else renderAll();
}
addEventListener("beforeunload", () => { if (saveTimer) flushSave(); });
init();
