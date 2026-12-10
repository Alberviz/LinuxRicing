const $ = (s) => document.querySelector(s);
const esc = (s) => String(s ?? "").replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]);
const CX = 961, CY = 543, R = 355, A0 = 147, A1 = 394, H0 = 7, H1 = 24;
const DEV = { casco: "Casco", raton: "Ratón", mando: "Mando" };
const DEMO = new URLSearchParams(location.search).has("demo");
let data = null;
const hhmm = (d) => d.toLocaleTimeString("es-ES", { hour: "2-digit", minute: "2-digit", hour12: false });
const daysLate = (iso) => iso ? Math.floor((Date.now() - new Date(iso + "T23:59:59")) / 86400000) + 1 : 0;
const clean = (t) => t.replace(/^CW[A-Z]? - /, "").split(" — ")[0].split(" (")[0].replace(/ - partido.*/, "");
const rad = (a) => a * Math.PI / 180;
const angOf = (d) => { const h = d.getHours() + d.getMinutes() / 60; return A0 + (Math.min(H1, Math.max(H0, h)) - H0) / (H1 - H0) * (A1 - A0); };
const pt = (a, r = R) => [CX + r * Math.cos(rad(a)), CY + r * Math.sin(rad(a))];
function arc(a, b, r = R) { const [x0, y0] = pt(a, r), [x1, y1] = pt(b, r); return "M" + x0 + " " + y0 + " A" + r + " " + r + " 0 " + (b - a > 180 ? 1 : 0) + " 1 " + x1 + " " + y1; }
function inText(ms) { const m = Math.max(0, Math.round(ms / 60000)), h = Math.floor(m / 60); return h ? h + " h " + String(m % 60).padStart(2, "0") : m + " min"; }

function render() {
  const n = new Date();
  const t = data?.tiempo;
  const fecha = n.toLocaleDateString("es-ES", { weekday: "long", day: "numeric", month: "short" }).replace(".", "");
  $("#clock").innerHTML = '<div class="t">' + hhmm(n) + "</div>";
  $("#date").textContent = fecha + (t?.ahora ? " · " + Math.round(t.ahora.temp) + "° " + (t.ahora.cielo ?? "") : "");

  const hoy = data?.agenda?.hoy;
  const evs = (data?.agenda?.dias?.find((d) => d.fecha === hoy)?.eventos ?? []).filter((e) => !e.todo_el_dia)
    .map((e) => ({ t: clean(e.titulo), a: new Date(e.inicio), b: new Date(e.fin) }));
  const next = evs.find((e) => e.b > n);
  const groups = [];
  for (const e of evs) { const g = groups.find((x) => +x.a === +e.a); if (g) g.items.push(e); else groups.push({ a: e.a, b: e.b, items: [e] }); }
  const an = angOf(n);
  $("#arc").innerHTML = '<path d="' + arc(A0, an) + '" fill="none" stroke="#fff6fb" stroke-width="5" stroke-linecap="round" filter="url(#glow)" opacity=".95"/>';
  let ticks = "", labels = "";
  for (const g of groups) {
    const a = angOf(g.a), [x, y] = pt(a), [lx, ly] = pt(a, R + 34);
    const done = g.b <= n, isNext = g.items.includes(next);
    ticks += '<circle cx="' + x + '" cy="' + y + '" r="' + (isNext ? 11 : 8) + '" fill="' + (done ? "#fff6fb" : "#2a1160") + '" stroke="#ffd2ea" stroke-width="3"' + (done ? "" : ' filter="url(#glow)"') + "/>";
    const left = Math.cos(rad(a)) < -0.05;
    const name = g.items.map((e) => e.t).join(" · ");
    const nm = '<span class="nm">' + esc(name) + "</span>";
    const inner = left ? nm + '<span class="tm">' + hhmm(g.a) + "</span>" : '<span class="tm">' + hhmm(g.a) + "</span>" + nm;
    labels += '<div class="ev' + (left ? " l" : "") + (done ? " done" : "") + (isNext ? " next" : "") + '" style="left:' + lx.toFixed(0) + "px;top:" + ly.toFixed(0) + 'px">' + inner + (isNext ? '<span class="cd">' + (g.a <= n ? "ahora" : "en " + inText(g.a - n)) + "</span>" : "") + "</div>";
  }
  const [nx, ny] = pt(an);
  ticks += '<circle class="nowdot" cx="' + nx + '" cy="' + ny + '" r="13" fill="#fff" filter="url(#glow)"/>';
  $("#ticks").innerHTML = ticks;
  $("#labels").innerHTML = labels;

  const ts = (data?.foco?.tareas ?? []).filter((x) => x.estado !== "hecha").sort((a, b) => (a.prioridad ?? 9) - (b.prioridad ?? 9)).slice(0, 5);
  $("#br").innerHTML = '<div class="lab">Foco</div>' + ts.map((x) => { const l = daysLate(x.fecha_limite); return '<div class="r"><span class="nm">' + esc(clean(x.titulo)) + "</span>" + (l > 0 ? '<span class="late">' + l + " d</span>" : "<span></span>") + "</div>"; }).join("");

  const devs = ["casco", "raton", "mando"].map((k) => { const d = (data?.devices ?? []).find((x) => x.kind === k); return { name: DEV[k], on: !!(d?.connected && typeof d.battery === "number"), v: d?.battery }; });
  const ia = (data?.uso?.cuentas ?? []).map((c) => { const w = (tp) => c.ventanas?.find((x) => x.tipo === tp); const l = Math.min(...["5h", "semanal"].map((tp) => (w(tp) ? 100 - Math.round(w(tp).usado_pct) : 100))); const [p, a] = c.nombre.split(" · "); return { name: p === "Claude" ? a : p, v: l }; });
  const g = (name, v, on, lo) => '<div class="g' + (!on ? " off" : lo ? " lo" : "") + '"><span>' + esc(name) + "</span><b>" + (on ? v + "%" : "apagado") + "</b>" + (on ? '<span class="bar"><i style="width:' + v + '%"></i></span>' : "") + "</div>";
  $("#tl").innerHTML = '<div class="lab">IA · lo que queda</div>' + ia.map((c) => g(c.name, c.v, true, c.v <= 15)).join("");
  $("#bat").innerHTML = devs.map((d) => '<span class="b' + (!d.on ? " off" : d.v < 20 ? " lo" : "") + '">' + esc(d.name) + " <b>" + (d.on ? d.v + "%" : "—") + "</b></span>").join("");

  const mu = data?.musica ?? (DEMO ? { status: "Playing", artist: "Hans Zimmer", title: "Day One", art: "" } : null);
  $("#bl").className = "bl" + (mu?.status === "Playing" ? "" : " paused");
  $("#bl").innerHTML = mu ? '<span class="cv"' + (mu.art ? ' style="background-image:url(' + esc(mu.art) + ')"' : "") + '></span><span><div class="t">' + esc(mu.title) + '</div><div class="a">' + esc(mu.artist) + '</div></span><span class="eq">' + "<i></i>".repeat(5) + "</span>" : '<span class="a">Nada sonando</span>';
  document.querySelectorAll(".bl .eq i").forEach((i, k) => (i.style.animationDelay = (k * 0.17) + "s"));
}
function fit() { $("#stage").style.transform = "translate(-50%,-50%) scale(" + Math.min(innerWidth / 1920, innerHeight / 1080) + ")"; }
async function load() { try { data = await fetch("/api/data").then((r) => r.json()); } catch { } render(); }
addEventListener("resize", fit); fit(); load(); setInterval(load, 60000); setInterval(render, 15000);
