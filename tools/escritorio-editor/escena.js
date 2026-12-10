const $ = (s) => document.querySelector(s);
const esc = (s) => String(s ?? "").replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]);
const WALL = "Tree_dark.png";
const DEV_ICON = { casco: "headphones", raton: "mouse", teclado: "keyboard", mando: "sports_esports" };
let data = null;

const hhmm = (d) => d.toLocaleTimeString("es-ES", { hour: "2-digit", minute: "2-digit", hour12: false });
const inText = (ms) => { const m = Math.max(0, Math.round(ms / 60000)), h = Math.floor(m / 60); return h ? h + " h " + String(m % 60).padStart(2, "0") : m + " min"; };
const daysLate = (iso) => iso ? Math.floor((Date.now() - new Date(iso + "T23:59:59")) / 86400000) + 1 : 0;
const clean = (t) => t.replace(/^CW[A-Z]? - /, "").split(" — ")[0].split(" (")[0].replace(/ - partido.*/, "");

function fit() {
  const s = Math.max(innerWidth / 1920, innerHeight / 1080);
  $("#stage").style.transform = "translate(-50%,-50%) scale(" + Math.min(s, Math.min(innerWidth / 1920, innerHeight / 1080) * (innerWidth < 900 ? 1 : 1)) + ")";
}

function render() {
  const n = new Date();
  const fecha = n.toLocaleDateString("es-ES", { weekday: "long", day: "numeric", month: "short" }).replace(".", "");
  const t = data?.tiempo;
  $("#clock").innerHTML = '<div class="d">' + esc(fecha) + (t?.ahora ? " · " + Math.round(t.ahora.temp) + "°" : "") + '</div><div class="t">' + hhmm(n) + "</div>";

  const hoy = data?.agenda?.hoy;
  const evs = (data?.agenda?.dias?.find((d) => d.fecha === hoy)?.eventos ?? []).filter((e) => !e.todo_el_dia);
  const next = evs.find((e) => new Date(e.fin) > n);
  if (next) {
    const a = new Date(next.inicio), now = a <= n;
    $("#next").innerHTML = '<div class="k">' + (now ? "Ahora" : "Lo siguiente") + '</div><div class="h"><span class="what">' + esc(clean(next.titulo)) + '</span><span class="seal">' + (now ? "ya" : inText(a - n).replace(" h ", " h<br>")) + "<small>" + hhmm(a) + '</small></span></div>' +
      (next.lugar ? '<div class="where">' + esc(next.lugar.split(",")[0]) + "</div>" : "");
  } else $("#next").innerHTML = '<div class="k">Hoy</div><div class="h"><span class="what">Día libre</span></div>';

  const agenda = evs.map((e) => { const a = new Date(e.inicio); return '<div class="r' + (new Date(e.fin) <= n ? " done" : "") + '"><span class="tm">' + hhmm(a) + '</span><span class="nm">' + esc(clean(e.titulo)) + "</span></div>"; }).join("");
  const ts = (data?.foco?.tareas ?? []).filter((x) => x.estado !== "hecha").sort((a, b) => (a.prioridad ?? 9) - (b.prioridad ?? 9)).slice(0, 5);
  const foco = ts.map((x) => { const l = daysLate(x.fecha_limite); return '<div class="r">' + (x.prioridad === 1 ? '<span class="p1"></span>' : "") + '<span class="nm">' + esc(clean(x.titulo)) + "</span>" + (l > 0 ? '<span class="late">' + l + " d</span>" : "") + "</div>"; }).join("");
  $("#day").innerHTML = "<div><h4>Hoy</h4>" + (agenda || '<div class="r">Nada</div>') + "</div><div><h4>Foco</h4>" + (foco || '<div class="r">Despejado</div>') + "</div>";

  const devs = ["casco", "raton", "mando"].map((k) => (data?.devices ?? []).find((d) => d.kind === k) ?? { kind: k });
  const g = devs.map((d) => { const on = d.connected && typeof d.battery === "number"; return '<span class="g ' + (!on ? "off" : d.battery < 20 ? "lo" : "") + '"><span class="ms">' + DEV_ICON[d.kind] + "</span>" + (on ? d.battery + "<small>%</small>" : "—") + "</span>"; }).join("");
  $("#ground").innerHTML = g;

  const cs = (data?.uso?.cuentas ?? []).map((c) => {
    const v = (tp) => c.ventanas?.find((x) => x.tipo === tp);
    const left = Math.min(...["5h", "semanal"].map((tp) => v(tp) ? 100 - Math.round(v(tp).usado_pct) : 100));
    const [prov, acct] = c.nombre.split(" · ");
    return { prov, acct, left };
  });
  const main = cs.reduce((a, b) => (b.left > (a?.left ?? -1) ? b : a), null);
  if (main) {
    const r = 55, hz = 29, vis = r + hz, h = vis * main.left / 100;
    const others = cs.filter((c) => c !== main).map((c) => (c.prov === main.prov ? c.acct : c.prov) + " " + c.left + " %").join(" · ");
    $("#sun").innerHTML = '<svg viewBox="-90 -90 180 180"><defs><clipPath id="sunc"><circle r="' + r + '"/></clipPath></defs>' +
      '<rect x="-' + r + '" y="' + (hz - h) + '" width="' + 2 * r + '" height="' + h + '" fill="#efeadf" clip-path="url(#sunc)"/></svg>' +
      '<div class="lab"><b>' + main.left + ' %</b><span>' + esc(main.prov + " · " + main.acct) + "</span><br><span>" + esc(others) + "</span></div>";
  }
}

async function load() { try { data = await fetch("/api/data").then((r) => r.json()); } catch { } render(); }
$("#bg").src = "/full/" + encodeURIComponent(WALL);
$("#fg").src = "/escenas/" + encodeURIComponent(WALL.replace(/\.\w+$/, "") + ".fg.png");
addEventListener("resize", fit); fit();
load(); setInterval(load, 60000); setInterval(render, 15000);
