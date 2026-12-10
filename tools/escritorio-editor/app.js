const W = 1920, H = 1080, MARGIN = 64, GAP = 24, MAX_PRESETS = 5;
const WIDGETS = {
  reloj: { name: "Reloj y tiempo", icon: "schedule" },
  horario: { name: "Horario de hoy", icon: "calendar_today" },
  foco: { name: "Foco", icon: "flag" },
  dispositivos: { name: "Batería", icon: "battery_horiz_075" },
  ia: { name: "Uso de IA", icon: "auto_awesome" },
};
const SUGGESTED = ["Tree_dark.png", "Lady.png", "purple-circle-mountain.jpeg", "outer-wilds-3z19wv.png", "Northern Lights7.jpg"];
const DEV_ICON = { casco: "headphones", raton: "mouse", teclado: "keyboard", mando: "sports_esports" };
const DEV_NAME = { casco: "Casco", raton: "Ratón", teclado: "Teclado", mando: "Mando" };

const $ = (s) => document.querySelector(s);
const esc = (s) => String(s ?? "").replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]);
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));

let doc = null, data = null, walls = [], scale = 1, selected = null, saveT = null;
const cur = () => doc.presets[doc.active];

function newPreset(i, wallpaper) {
  return {
    name: "Preset " + (i + 1), wallpaper,
    style: { surface: "solido", accent: "#cdbdff", tint: "#111114" },
    devices: ["casco", "raton", "mando"],
    iaOpen: false,
    widgets: Object.fromEntries(Object.keys(WIDGETS).map((k) => [k, { x: MARGIN, y: MARGIN, s: 1, on: true }])),
    needsLayout: true,
  };
}

async function boot() {
  const [d, ws] = await Promise.all([fetch("/api/presets").then((r) => r.json()), fetch("/api/wallpapers").then((r) => r.json())]);
  walls = ws;
  const pick = SUGGESTED.filter((n) => walls.includes(n));
  doc = d && Array.isArray(d.presets) && d.presets.length ? d : { version: 1, active: 0, presets: [newPreset(0, pick[0] ?? walls[0])] };
  if (!d) for (let i = 1; i < Math.min(pick.length, MAX_PRESETS); i++) doc.presets.push(newPreset(i, pick[i]));
  await refreshData();
  render(true);
  setInterval(refreshData, 60000);
  setInterval(() => renderWidgets(), 15000);
}

async function refreshData() {
  try { data = await fetch("/api/data").then((r) => r.json()); } catch { }
  if (doc) renderWidgets();
}

function save() {
  $("#saved").textContent = "Guardando…";
  clearTimeout(saveT);
  saveT = setTimeout(async () => {
    try {
      const r = await fetch("/api/presets", { method: "PUT", headers: { "content-type": "application/json" }, body: JSON.stringify(doc) });
      $("#saved").textContent = r.ok ? "Guardado" : "No se pudo guardar";
    } catch { $("#saved").textContent = "Sin conexión: no se ha guardado"; }
  }, 500);
}

/* ---------- datos → html ---------- */
const now = () => new Date();
const toDate = (s) => new Date(s);
const hhmm = (d) => d.toLocaleTimeString("es-ES", { hour: "2-digit", minute: "2-digit", hour12: false });
function inText(ms) {
  const m = Math.max(0, Math.round(ms / 60000)), h = Math.floor(m / 60);
  return h ? h + " h " + String(m % 60).padStart(2, "0") : m + " min";
}
function daysLate(iso) {
  if (!iso) return 0;
  const d = new Date(iso + "T23:59:59");
  return Math.floor((now() - d) / 86400000) + 1;
}
const WX_ICON = { sol: "clear_day", despejado: "clear_day", nubes: "cloud", nublado: "cloud", lluvia: "rainy", nieve: "weather_snowy", niebla: "foggy", tormenta: "thunderstorm" };

function hReloj() {
  const n = now();
  const t = data?.tiempo;
  const fecha = n.toLocaleDateString("es-ES", { weekday: "long", day: "numeric", month: "long" });
  const wx = t?.ahora ? '<div class="wx"><span class="ms f">' + (WX_ICON[t.ahora.icono] ?? WX_ICON[t.ahora.cielo] ?? "partly_cloudy_day") + '</span><b class="num">' + Math.round(t.ahora.temp) + '°</b><span>' + esc(t.hoy?.ropa ?? t.ahora.cielo) + (t.hoy?.paraguas ? " · paraguas" : "") + "</span></div>" : "";
  return '<div class="t num">' + hhmm(n) + '</div><div class="d">' + esc(fecha[0].toUpperCase() + fecha.slice(1)) + "</div>" + wx;
}

function hHorario() {
  const hoy = data?.agenda?.hoy;
  const dia = data?.agenda?.dias?.find((d) => d.fecha === hoy);
  const evs = (dia?.eventos ?? []).filter((e) => !e.todo_el_dia);
  const n = now();
  const next = evs.find((e) => toDate(e.inicio) > n);
  const rows = evs.map((e) => {
    const a = toDate(e.inicio), b = toDate(e.fin);
    let cls = "", chip = "";
    if (b <= n) { cls = "done"; chip = '<span class="chip">Hecho</span>'; }
    else if (a <= n) { cls = "now"; chip = '<span class="chip">Ahora</span>'; }
    else if (e === next) { cls = "next"; chip = '<span class="chip num">en ' + inText(a - n) + "</span>"; }
    return '<div class="ev ' + cls + '"><span class="tm num">' + hhmm(a) + '</span><span class="nm">' + esc(e.titulo.replace(/^CW[A-Z]? - /, "")) + "</span>" + chip + "</div>";
  }).join("");
  const left = evs.filter((e) => toDate(e.fin) > n).length;
  return '<h3><span>Hoy</span><span class="num"><b>' + left + "</b> por delante</span></h3>" + (rows || '<div class="empty">Nada en el calendario hoy.</div>');
}

function hFoco() {
  const ts = (data?.foco?.tareas ?? []).filter((t) => t.estado !== "hecha").sort((a, b) => (a.prioridad ?? 9) - (b.prioridad ?? 9));
  const rows = ts.slice(0, 6).map((t) => {
    const late = daysLate(t.fecha_limite);
    const badge = late > 0 ? '<span class="badge late num">' + late + " d tarde</span>" : (late === 0 && t.fecha_limite ? '<span class="badge soon">hoy</span>' : "");
    const p = t.prioridad === 1 ? '<span class="p">P1</span>' : "";
    return '<div class="task"><span class="bx"></span><span class="nm">' + p + esc(t.titulo.split(" — ")[0].split(" (")[0]) + "</span>" + badge + "</div>";
  }).join("");
  const late = ts.filter((t) => daysLate(t.fecha_limite) > 0).length;
  return '<h3><span>Foco</span><span class="num"><b>' + ts.length + "</b>" + (late ? " · " + late + " vencidas" : "") + "</span></h3>" + (rows || '<div class="empty">Foco despejado.</div>');
}

function hDispositivos() {
  const want = cur().devices;
  const devs = want.map((k) => (data?.devices ?? []).find((d) => d.kind === k) ?? { kind: k, connected: false, battery: null });
  const tiles = devs.map((d) => {
    const on = d.connected && typeof d.battery === "number";
    const lvl = !on ? "off" : d.battery < 20 ? "lo" : d.battery < 50 ? "mid" : "hi";
    const val = on ? '<b class="num">' + d.battery + "<small>%</small></b>" : '<span class="off-l">Apagado</span>';
    const bar = on ? '<span class="bar"><i style="width:' + d.battery + '%"></i></span>' : "";
    const nm = DEV_NAME[d.kind] + (on && d.charging ? ' <span class="ms chg f">bolt</span>' : "");
    return '<div class="dev ' + lvl + '"><span class="ms">' + DEV_ICON[d.kind] + "</span>" + val + bar + '<span class="nm">' + nm + "</span></div>";
  }).join("");
  return '<div class="devs" style="--n:' + Math.max(1, devs.length) + '">' + tiles + "</div>";
}

function shortReset(iso) {
  if (!iso) return "";
  const d = toDate(iso), n = now();
  const same = d.toDateString() === n.toDateString();
  return same ? "a las " + hhmm(d) : d.toLocaleDateString("es-ES", { weekday: "short" }) + " " + hhmm(d);
}
function hIa() {
  const cs = data?.uso?.cuentas ?? [];
  const rows = cs.map((c) => {
    const v5 = c.ventanas?.find((v) => v.tipo === "5h"), vw = c.ventanas?.find((v) => v.tipo === "semanal");
    const l5 = v5 ? 100 - Math.round(v5.usado_pct) : null, lw = vw ? 100 - Math.round(vw.usado_pct) : null;
    const left = Math.min(l5 ?? 100, lw ?? 100);
    const [prov, acct] = c.nombre.split(" · ");
    const low = left <= 15;
    const limit = lw !== null && lw <= (l5 ?? 100) ? "semana" : "5 h";
    return '<div class="acc' + (low ? " low" : "") + '"><span class="nm">' + esc(prov) + "<small>" + esc(acct ?? "") + " · limita " + limit + '</small></span><span class="left num">' + left + "<small>%</small></span>" +
      '<div class="bars"><span class="bar"><i style="width:' + left + '%"></i></span></div>' +
      '<div class="det num"><span>5 h: ' + (l5 ?? "—") + " % · " + shortReset(v5?.reinicia_en) + "</span><span>semana: " + (lw ?? "—") + " % · " + shortReset(vw?.reinicia_en) + "</span></div></div>";
  }).join("");
  return '<h3 data-toggle><span>IA · lo que queda</span><span class="ms tog">expand_more</span></h3>' + (rows || '<div class="empty">Sin datos de uso.</div>');
}
const RENDER = { reloj: hReloj, horario: hHorario, foco: hFoco, dispositivos: hDispositivos, ia: hIa };

/* ---------- color ---------- */
function hexToRgb(h) { const n = parseInt(h.slice(1), 16); return [n >> 16 & 255, n >> 8 & 255, n & 255]; }
function rgbToHex([r, g, b]) { return "#" + [r, g, b].map((v) => Math.round(clamp(v, 0, 255)).toString(16).padStart(2, "0")).join(""); }
function lum([r, g, b]) { const f = (v) => { v /= 255; return v <= .04045 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4; }; return .2126 * f(r) + .7152 * f(g) + .0722 * f(b); }
function hsl([r, g, b]) { r /= 255; g /= 255; b /= 255; const mx = Math.max(r, g, b), mn = Math.min(r, g, b), l = (mx + mn) / 2; const s = mx === mn ? 0 : l > .5 ? (mx - mn) / (2 - mx - mn) : (mx - mn) / (mx + mn); return [s, l]; }
function mix(a, b, t) { return a.map((v, i) => v + (b[i] - v) * t); }

function applyStyle() {
  const st = cur().style, tint = hexToRgb(st.tint), acc = hexToRgb(st.accent);
  const lightBox = st.surface !== "libre" ? lum(tint) > .35 : (cur().wallLum ?? 0) > .45;
  const ink = lightBox ? [20, 20, 24] : [246, 245, 241];
  const L = $("#wlayer").style;
  L.setProperty("--w-ink", rgbToHex(ink));
  L.setProperty("--w-mute", "rgba(" + ink.join(",") + ",.66)");
  L.setProperty("--w-dim", "rgba(" + ink.join(",") + ",.4)");
  L.setProperty("--w-line", "rgba(" + ink.join(",") + ",.1)");
  L.setProperty("--w-soft", "rgba(" + ink.join(",") + ",.08)");
  const accOk = lightBox ? mix(acc, [0, 0, 0], lum(acc) > .3 ? .45 : 0) : mix(acc, [255, 255, 255], lum(acc) < .2 ? .35 : 0);
  L.setProperty("--w-accent", rgbToHex(accOk));
  L.setProperty("--w-on-accent", lum(accOk) > .35 ? "#141418" : "#f6f5f1");
  const a = st.surface === "solido" ? .9 : st.surface === "cristal" ? .5 : 0;
  L.setProperty("--w-surf", "rgba(" + tint.map(Math.round).join(",") + "," + a + ")");
  L.setProperty("--w-blur", st.surface === "cristal" ? "blur(28px) saturate(1.3)" : "none");
  $("#stage").classList.toggle("st-libre", st.surface === "libre");
  document.querySelectorAll("#surface button").forEach((b) => b.setAttribute("aria-checked", b.dataset.v === st.surface));
}

async function extractPalette(name) {
  const img = new Image();
  img.src = "/thumb/" + encodeURIComponent(name);
  await img.decode().catch(() => null);
  const c = document.createElement("canvas"); c.width = 96; c.height = 54;
  const g = c.getContext("2d"); g.drawImage(img, 0, 0, 96, 54);
  const px = g.getImageData(0, 0, 96, 54).data;
  const buckets = new Map(); let lsum = 0, n = 0;
  for (let i = 0; i < px.length; i += 4) {
    const rgb = [px[i], px[i + 1], px[i + 2]];
    lsum += lum(rgb); n++;
    const k = rgb.map((v) => v >> 4).join(",");
    const b = buckets.get(k) ?? { n: 0, s: [0, 0, 0] };
    b.n++; b.s = b.s.map((v, j) => v + rgb[j]); buckets.set(k, b);
  }
  const cols = [...buckets.values()].map((b) => ({ rgb: b.s.map((v) => v / b.n), n: b.n }));
  const accents = cols.map((c) => { const [s, l] = hsl(c.rgb); return { ...c, score: s * Math.sqrt(c.n) * (l > .3 && l < .85 ? 1 : .2) }; })
    .sort((a, b) => b.score - a.score);
  const pickDistinct = (list, k, d = 60) => { const out = []; for (const c of list) { if (out.every((o) => Math.hypot(...o.map((v, i) => v - c.rgb[i])) > d)) out.push(c.rgb); if (out.length >= k) break; } return out; };
  const acc = pickDistinct(accents, 5);
  const darks = cols.filter((c) => lum(c.rgb) < .12).sort((a, b) => b.n - a.n);
  const tints = pickDistinct(darks, 3, 25).map((t) => mix(t, [8, 8, 10], .35));
  const lights = cols.filter((c) => lum(c.rgb) > .6).sort((a, b) => b.n - a.n);
  const lt = pickDistinct(lights, 1).map((t) => mix(t, [255, 255, 255], .2));
  return { accents: acc.map(rgbToHex), tints: [...tints.map(rgbToHex), "#111114", ...lt.map(rgbToHex), "#f4f2ec"], lum: lsum / n };
}

function renderSwatches(pal) {
  const st = cur().style;
  const mk = (list, key) => list.map((h) => '<button class="sw" role="radio" aria-checked="' + (st[key].toLowerCase() === h.toLowerCase()) + '" data-key="' + key + '" data-v="' + h + '" style="background:' + h + '" aria-label="' + h + '"></button>').join("") +
    '<label class="sw pick" title="Otro color"><span class="ms">colorize</span><input type="color" data-key="' + key + '" value="' + st[key] + '"></label>';
  $("#sw-accent").innerHTML = mk([...new Set([...pal.accents, "#cdbdff", "#8fd6a5"])], "accent");
  $("#sw-tint").innerHTML = mk([...new Set(pal.tints)], "tint");
}

/* ---------- render ---------- */
function fit() {
  const v = $("#viewport");
  scale = Math.min((v.clientWidth - 24) / W, (v.clientHeight - 24) / H);
  $("#stage").style.transform = "translate(-50%,-50%) scale(" + scale + ")";
}

function renderPresets() {
  $("#presets").innerHTML = doc.presets.map((p, i) => '<button class="pchip" data-i="' + i + '" aria-current="' + (i === doc.active) + '"><img src="/thumb/' + encodeURIComponent(p.wallpaper) + '" alt="">' + esc(p.name) + "</button>").join("") +
    (doc.presets.length < MAX_PRESETS ? '<button class="pchip new" id="add"><span class="ms">add</span></button>' : "");
}

function renderList() {
  const p = cur();
  $("#wlist").innerHTML = Object.entries(WIDGETS).map(([k, w]) => {
    const c = p.widgets[k];
    return '<li class="wrow' + (c.on ? "" : " off") + '" data-k="' + k + '" aria-selected="' + (selected === k) + '"><span class="ms">' + w.icon + "</span><span>" + w.name + "</span>" +
      '<span class="size"><button data-act="minus" aria-label="Más pequeño"><span class="ms">remove</span></button><span class="num">' + Math.round(c.s * 100) + '%</span><button data-act="plus" aria-label="Más grande"><span class="ms">add</span></button></span>' +
      '<button class="eye" data-act="eye" aria-label="' + (c.on ? "Ocultar" : "Mostrar") + '"><span class="ms">' + (c.on ? "visibility" : "visibility_off") + "</span></button></li>";
  }).join("") + '<li class="wrow" style="cursor:default"><span class="ms">devices</span><span>Dispositivos a mostrar</span></li>' +
    '<li style="display:flex;gap:6px;flex-wrap:wrap;padding:0 8px 4px 48px">' + Object.keys(DEV_NAME).map((k) => '<button class="btn ' + (p.devices.includes(k) ? "" : "ghost") + '" data-dev="' + k + '" style="height:30px;padding:0 10px"><span class="ms" style="font-size:17px">' + DEV_ICON[k] + "</span>" + DEV_NAME[k] + "</button>").join("") + "</li>";
}

function renderWidgets() {
  const p = cur();
  const L = $("#wlayer");
  for (const k of Object.keys(WIDGETS)) {
    const c = p.widgets[k];
    let el = L.querySelector('[data-k="' + k + '"]');
    if (!c.on) { el?.remove(); continue; }
    if (!el) {
      el = document.createElement("div");
      el.className = "w wk-" + k; el.dataset.k = k;
      el.innerHTML = '<div class="box"></div><div class="grip" aria-label="Cambiar tamaño"><span class="ms">open_in_full</span></div>';
      L.appendChild(el);
    }
    el.querySelector(".box").innerHTML = RENDER[k]();
    el.classList.toggle("open", k === "ia" && p.iaOpen);
    el.classList.toggle("sel", selected === k);
    el.style.transform = "translate(" + c.x + "px," + c.y + "px) scale(" + c.s + ")";
  }
}

async function render(full) {
  const p = cur();
  $("#stage").style.backgroundImage = "url(/full/" + encodeURIComponent(p.wallpaper) + ")";
  $("#wallthumb").src = "/thumb/" + encodeURIComponent(p.wallpaper);
  $("#wallname").textContent = p.wallpaper;
  $("#wlayer").innerHTML = "";
  renderPresets(); renderList(); applyStyle(); renderWidgets(); fit();
  const pal = await extractPalette(p.wallpaper);
  p.wallLum = pal.lum;
  renderSwatches(pal);
  applyStyle();
  if (p.needsLayout) { autoLayout(); delete p.needsLayout; save(); }
}

/* ---------- distribución automática ---------- */
function sizeOf(k) {
  const el = $("#wlayer").querySelector('[data-k="' + k + '"]');
  return el ? { w: el.offsetWidth, h: el.offsetHeight } : { w: 0, h: 0 };
}
function autoLayout() {
  const p = cur();
  const cols = [["reloj", "horario"], ["foco", "dispositivos", "ia"]];
  cols.forEach((ks, ci) => {
    const on = ks.filter((k) => p.widgets[k].on);
    const tall = on.reduce((t, k) => t + sizeOf(k).h, 0) + GAP * (on.length - 1);
    const s = Math.min(1, (H - 2 * MARGIN) / tall);
    let y = MARGIN;
    for (const k of on) {
      const z = sizeOf(k);
      p.widgets[k].s = +s.toFixed(2);
      p.widgets[k].x = ci === 0 ? MARGIN + 24 : W - MARGIN - z.w * s;
      p.widgets[k].y = Math.round(y);
      y += z.h * s + GAP * s;
    }
  });
  renderWidgets(); renderList();
}

/* ---------- arrastrar y redimensionar ---------- */
let drag = null;
function snap(k, x, y, w, h) {
  const xs = [MARGIN, W / 2 - w / 2, W - MARGIN - w], ys = [MARGIN, H / 2 - h / 2, H - MARGIN - h];
  for (const [o, c] of Object.entries(cur().widgets)) {
    if (o === k || !c.on) continue;
    const z = sizeOf(o); const ow = z.w * c.s, oh = z.h * c.s;
    xs.push(c.x, c.x + ow - w, c.x + ow + GAP, c.x - w - GAP);
    ys.push(c.y, c.y + oh + GAP, c.y - h - GAP, c.y + oh - h);
  }
  const T = 14 / Math.max(scale, .2) * .5 + 6;
  let gx = null, gy = null;
  for (const v of xs) if (Math.abs(x - v) < T) { x = v; gx = v; break; }
  for (const v of ys) if (Math.abs(y - v) < T) { y = v; gy = v; break; }
  $("#gx").classList.toggle("on", gx !== null); if (gx !== null) $("#gx").style.left = gx + "px";
  $("#gy").classList.toggle("on", gy !== null); if (gy !== null) $("#gy").style.top = gy + "px";
  return [Math.round(clamp(x, 0, W - w)), Math.round(clamp(y, 0, H - h))];
}
$("#wlayer").addEventListener("pointerdown", (e) => {
  const el = e.target.closest(".w"); if (!el) return;
  const k = el.dataset.k, c = cur().widgets[k];
  selected = k; renderList();
  document.querySelectorAll(".w").forEach((w) => w.classList.toggle("sel", w === el));
  const z = sizeOf(k);
  drag = { k, el, id: e.pointerId, sx: e.clientX, sy: e.clientY, x: c.x, y: c.y, s: c.s, w: z.w, h: z.h, resize: !!e.target.closest(".grip"), moved: false, toggle: !!e.target.closest("[data-toggle]") };
  el.setPointerCapture(e.pointerId); el.classList.add("dragging");
  e.preventDefault();
});
addEventListener("pointermove", (e) => {
  if (!drag || e.pointerId !== drag.id) return;
  const dx = (e.clientX - drag.sx) / scale, dy = (e.clientY - drag.sy) / scale;
  if (Math.hypot(dx, dy) > 4) drag.moved = true;
  const c = cur().widgets[drag.k];
  if (drag.resize) {
    c.s = +clamp((drag.w * drag.s + dx) / drag.w, .45, 1.8).toFixed(2);
  } else {
    [c.x, c.y] = snap(drag.k, drag.x + dx, drag.y + dy, drag.w * c.s, drag.h * c.s);
  }
  drag.el.style.transform = "translate(" + c.x + "px," + c.y + "px) scale(" + c.s + ")";
});
addEventListener("pointerup", (e) => {
  if (!drag || e.pointerId !== drag.id) return;
  drag.el.classList.remove("dragging");
  $("#gx").classList.remove("on"); $("#gy").classList.remove("on");
  if (!drag.moved && drag.toggle) { cur().iaOpen = !cur().iaOpen; renderWidgets(); }
  if (drag.moved || drag.toggle) { save(); renderList(); }
  drag = null;
});
$("#stage").addEventListener("pointerdown", (e) => { if (!e.target.closest(".w")) { selected = null; renderWidgets(); renderList(); } });

/* ---------- panel ---------- */
$("#wlist").addEventListener("click", (e) => {
  const dev = e.target.closest("[data-dev]");
  if (dev) {
    const p = cur(), k = dev.dataset.dev;
    p.devices = p.devices.includes(k) ? p.devices.filter((d) => d !== k) : Object.keys(DEV_NAME).filter((d) => d === k || p.devices.includes(d));
    renderList(); renderWidgets(); save(); return;
  }
  const row = e.target.closest(".wrow[data-k]"); if (!row) return;
  const k = row.dataset.k, c = cur().widgets[k], act = e.target.closest("[data-act]")?.dataset.act;
  if (act === "eye") c.on = !c.on;
  else if (act === "plus") c.s = +Math.min(1.8, c.s + .05).toFixed(2);
  else if (act === "minus") c.s = +Math.max(.45, c.s - .05).toFixed(2);
  selected = k;
  renderList(); renderWidgets();
  if (act) save();
});
$("#surface").addEventListener("click", (e) => { const b = e.target.closest("button"); if (!b) return; cur().style.surface = b.dataset.v; applyStyle(); save(); });
const swPick = (e) => {
  const b = e.target.closest("[data-key]"); if (!b) return;
  cur().style[b.dataset.key] = b.dataset.v ?? b.value;
  document.querySelectorAll('.sw[data-key="' + b.dataset.key + '"]').forEach((s) => s.setAttribute("aria-checked", s === b));
  applyStyle(); save();
};
$("#sw-accent").addEventListener("click", swPick); $("#sw-tint").addEventListener("click", swPick);
$("#sw-accent").addEventListener("input", swPick); $("#sw-tint").addEventListener("input", swPick);
$("#btn-auto").addEventListener("click", async () => {
  const pal = await extractPalette(cur().wallpaper);
  Object.assign(cur().style, { accent: pal.accents[0] ?? "#cdbdff", tint: pal.tints[0] ?? "#111114" });
  renderSwatches(pal); applyStyle(); save();
});
$("#btn-reset").addEventListener("click", () => { for (const c of Object.values(cur().widgets)) c.s = 1; renderWidgets(); requestAnimationFrame(() => { autoLayout(); save(); }); });
$("#btn-name").addEventListener("click", () => { const n = prompt("Nombre del preset", cur().name); if (n?.trim()) { cur().name = n.trim().slice(0, 24); renderPresets(); save(); } });
$("#btn-panel").addEventListener("click", () => { const off = document.body.classList.toggle("nopanel"); $("#btn-panel").setAttribute("aria-expanded", !off); requestAnimationFrame(fit); });
$("#presets").addEventListener("click", (e) => {
  if (e.target.closest("#add")) { doc.presets.push(newPreset(doc.presets.length, walls[0])); doc.active = doc.presets.length - 1; selected = null; render(); save(); openWalls(); return; }
  const b = e.target.closest(".pchip"); if (!b) return;
  doc.active = +b.dataset.i; selected = null; render(); save();
});

/* ---------- fondos ---------- */
function openWalls() {
  const q = $("#wsearch").value.toLowerCase();
  $("#wgrid").innerHTML = walls.filter((n) => n.toLowerCase().includes(q)).map((n) => '<button data-n="' + esc(n) + '" title="' + esc(n) + '" aria-current="' + (n === cur().wallpaper) + '"><img loading="lazy" src="/thumb/' + encodeURIComponent(n) + '" alt=""></button>').join("");
  if (!$("#walls").open) $("#walls").showModal();
}
$("#btn-walls").addEventListener("click", openWalls); $("#wallcard").addEventListener("click", openWalls);
$("#wsearch").addEventListener("input", openWalls);
$("#walls-close").addEventListener("click", () => $("#walls").close());
$("#wgrid").addEventListener("click", async (e) => {
  const b = e.target.closest("[data-n]"); if (!b) return;
  cur().wallpaper = b.dataset.n; $("#walls").close();
  await render();
  const pal = await extractPalette(cur().wallpaper);
  Object.assign(cur().style, { accent: pal.accents[0] ?? cur().style.accent, tint: pal.tints[0] ?? cur().style.tint });
  renderSwatches(pal); applyStyle(); save();
});

addEventListener("resize", fit);
new ResizeObserver(fit).observe($("#viewport"));
boot();
