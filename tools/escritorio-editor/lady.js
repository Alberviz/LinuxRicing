const $ = (s) => document.querySelector(s);
const esc = (s) => String(s ?? "").replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]);
const V = new URLSearchParams(location.search).get("v") ?? "a";
const DEV = { casco: "Casco", raton: "Ratón", mando: "Mando", teclado: "Teclado" };
let data = null;
const hhmm = (d) => d.toLocaleTimeString("es-ES", { hour: "2-digit", minute: "2-digit", hour12: false });
const daysLate = (iso) => iso ? Math.floor((Date.now() - new Date(iso + "T23:59:59")) / 86400000) + 1 : 0;
const clean = (t) => t.replace(/^CW[A-Z]? - /, "").split(" — ")[0].split(" (")[0].replace(/ - partido.*/, "");
const pad = (n) => String(n).padStart(2, "0");
function until(ms) { const m = Math.max(0, Math.round(ms / 60000)); return { h: Math.floor(m / 60), m: m % 60 }; }

function model() {
  const n = new Date();
  const hoy = data?.agenda?.hoy;
  const evs = (data?.agenda?.dias?.find((d) => d.fecha === hoy)?.eventos ?? []).filter((e) => !e.todo_el_dia)
    .map((e) => ({ t: clean(e.titulo), a: new Date(e.inicio), b: new Date(e.fin), lugar: e.lugar?.split(",")[0] }));
  const next = evs.find((e) => e.b > n);
  const tasks = (data?.foco?.tareas ?? []).filter((x) => x.estado !== "hecha").sort((a, b) => (a.prioridad ?? 9) - (b.prioridad ?? 9)).slice(0, 5)
    .map((x) => ({ t: clean(x.titulo), late: daysLate(x.fecha_limite), p1: x.prioridad === 1 }));
  const devs = ["casco", "raton", "mando"].map((k) => { const d = (data?.devices ?? []).find((x) => x.kind === k); return { k, name: DEV[k], on: !!(d?.connected && typeof d.battery === "number"), v: d?.battery }; });
  const ia = (data?.uso?.cuentas ?? []).map((c) => {
    const w = (tp) => c.ventanas?.find((x) => x.tipo === tp);
    const l5 = w("5h") ? 100 - Math.round(w("5h").usado_pct) : 100, lw = w("semanal") ? 100 - Math.round(w("semanal").usado_pct) : 100;
    const [prov, acct] = c.nombre.split(" · ");
    return { name: prov === "Claude" ? acct : prov, left: Math.min(l5, lw), by: lw <= l5 ? "semana" : "5 h" };
  });
  const t = data?.tiempo;
  const fecha = n.toLocaleDateString("es-ES", { weekday: "short", day: "numeric", month: "short" }).replace(/\./g, "");
  return { n, evs, next, tasks, devs, ia, fecha, temp: t?.ahora ? Math.round(t.ahora.temp) + "°" : "", cielo: t?.ahora?.cielo ?? "" };
}

function seg(v) { const k = Math.round((v ?? 0) / 10); return '<span class="seg">' + Array.from({ length: 10 }, (_, i) => '<i class="' + (i < k ? "on" : "") + '"></i>').join("") + "</span>"; }

function renderA(m) {
  const nx = m.next, u = nx ? until(nx.a - m.n) : null, live = nx && nx.a <= m.n;
  $("#L").innerHTML =
    '<div class="clock">' + hhmm(m.n) + '</div><div class="date">' + esc(m.fecha + " · " + m.temp + " " + m.cielo) + "</div>" +
    '<div class="mis"><div class="lab">Siguiente</div>' + (nx ? '<div class="what">' + esc(nx.t) + '</div><div class="cd">' + (live ? "Ahora" : "en " + (u.h ? u.h + " h " + pad(u.m) : u.m + " min")) + '</div><div class="where">' + hhmm(nx.a) + (nx.lugar ? " · " + esc(nx.lugar) : "") + "</div>" : '<div class="what">Libre</div>') + "</div>" +
    '<div class="log"><div class="lab">Hoy</div>' + m.evs.map((e) => { const done = e.b <= m.n, isNext = e === nx; return '<div class="row' + (done ? " done" : "") + (isNext ? " next" : "") + '"><span class="tm">' + hhmm(e.a) + '</span><span class="nm">' + esc(e.t) + '</span><span class="st">' + (done ? "✓" : isNext ? "●" : "") + "</span></div>"; }).join("") + "</div>";
  $("#R").innerHTML =
    '<div class="obj"><div class="lab">Foco</div>' + m.tasks.map((x, i) => '<div class="row"><span class="tm">' + pad(i + 1) + '</span><span class="nm">' + esc(x.t) + "</span>" + (x.late > 0 ? '<span class="st late">' + x.late + " d</span>" : "<span></span>") + "</div>").join("") + "</div>" +
    '<div class="arm"><div class="lab">Batería</div>' + m.devs.map((d) => '<div class="gauge' + (!d.on ? " off" : d.v < 20 ? " lo" : "") + '"><span>' + d.name + "</span>" + seg(d.on ? d.v : 0) + '<span class="v">' + (d.on ? d.v + "%" : "apagado") + "</span></div>").join("") + "</div>" +
    '<div class="ene"><div class="lab">IA · lo que queda</div>' + m.ia.map((c) => '<div class="gauge' + (c.left <= 15 ? " lo" : "") + '"><span>' + esc(c.name) + "</span>" + seg(c.left) + '<span class="v">' + c.left + '%</span><span class="sub">se acaba por ' + c.by + "</span></div>").join("") + "</div>";
  const L = (x1, y1, x2, y2) => '<line x1="' + x1 + '" y1="' + y1 + '" x2="' + x2 + '" y2="' + y2 + '" stroke="rgba(243,236,200,.45)" stroke-width="1.5"/><circle cx="' + x2 + '" cy="' + y2 + '" r="4" fill="#86cbc4"/>';
  $("#lines").innerHTML = L(624, 380, 572, 380) + L(1296, 120, 1340, 120) + L(1296, 520, 1340, 520) + L(1296, 760, 1340, 760);
}

function renderB(m) {
  const nx = m.next, u = nx ? until(nx.a - m.n) : null, live = nx && nx.a <= m.n;
  const dia = m.n.toLocaleDateString("es-ES", { weekday: "long" });
  $("#L").innerHTML = '<div class="clockw">' + hhmm(m.n) + "</div>" +
    '<div class="side"><div class="big">' + esc(dia) + '</div><div class="small">' +
    m.devs.map((d) => esc(d.name) + " <b" + (d.on && d.v < 20 ? ' class="lo"' : "") + ">" + (d.on ? d.v + "%" : "—") + "</b>").join("<br>") + "<br><br>" +
    m.ia.map((c) => esc(c.name) + " <b" + (c.left <= 15 ? ' class="lo"' : "") + ">" + c.left + "%</b>").join("<br>") + "</div></div>";
  $("#R").innerHTML = '<div class="head">' + esc(m.n.getDate() + " · " + m.n.toLocaleDateString("es-ES", { month: "short" }).replace(".", "").toUpperCase() + " · " + m.temp) + "</div>" +
    '<div class="nx">' + (nx ? '<div class="what">' + esc(nx.t) + '</div><div class="cd">' + (live ? "Ahora" : hhmm(nx.a) + " · en " + (u.h ? u.h + " h " : "") + u.m + " min") + "</div>" : '<div class="what">Día libre</div>') + "</div>" +
    '<div class="lineup">' + m.evs.filter((e) => e !== nx).map((e) => '<div class="r' + (e.b <= m.n ? " done" : "") + '"><span class="tm">' + hhmm(e.a) + '</span><span class="nm">' + esc(e.t) + "</span></div>").join("") + '<div class="sep"></div>' +
    m.tasks.map((x, i) => '<div class="r"><span class="tm">' + pad(i + 1) + '</span><span class="nm">' + esc(x.t) + "</span>" + (x.late > 0 ? '<span class="late">' + x.late + " D</span>" : "") + "</div>").join("") + "</div>";
  $("#lines").innerHTML = "";
}

function render() { document.body.className = "v" + V; $("#stage").className = "stage v" + V; const m = model(); (V === "b" ? renderB : renderA)(m); }
function fit() { $("#stage").style.transform = "translate(-50%,-50%) scale(" + Math.min(innerWidth / 1920, innerHeight / 1080) + ")"; }
async function load() { try { data = await fetch("/api/data").then((r) => r.json()); } catch { } render(); }
addEventListener("resize", fit); fit(); load(); setInterval(load, 60000); setInterval(render, 15000);
