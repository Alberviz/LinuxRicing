const HOME = Deno.env.get("HOME")!;
const WALL_DIR = HOME + "/Imágenes/Wallpapers";
const CACHE = HOME + "/.cache/escritorio-editor";
const PRESETS = HOME + "/.config/caelestia/desktop-presets.json";
const HERE = new URL(".", import.meta.url).pathname;
const PORT = Number(Deno.env.get("PORT") ?? 8780);
const HOSTS = (Deno.env.get("HOSTS") ?? "127.0.0.1").split(",");
const FONTS: Record<string, string> = {
  "geist.ttf": HOME + "/.local/share/fonts/glosa/Geist[wght].ttf",
  "geist-mono.ttf": HOME + "/.local/share/fonts/glosa/GeistMono[wght].ttf",
  "symbols.ttf": "/usr/share/fonts/TTF/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf",
  "serif-display.ttf": "/usr/share/fonts/noto/NotoSerifDisplay-Bold.ttf",
  "serif.ttf": "/usr/share/fonts/noto/NotoSerif-Bold.ttf",
  "serif-regular.ttf": "/usr/share/fonts/noto/NotoSerif-Regular.ttf",
};
const ESCENAS_HOME = HOME + "/.config/caelestia/escenas";
const ESCENAS_REPO = new URL("../../configs/caelestia/escenas", import.meta.url).pathname;
const STEM = /^[A-Za-z0-9._-]+$/;
const IMG = /\.(png|jpe?g|webp)$/i;

await Deno.mkdir(CACHE + "/thumb", { recursive: true });
await Deno.mkdir(CACHE + "/full", { recursive: true });

async function run(cmd: string[], timeoutMs = 20000): Promise<string> {
  const p = new Deno.Command(cmd[0], { args: cmd.slice(1), stdout: "piped", stderr: "null", signal: AbortSignal.timeout(timeoutMs) });
  const out = await p.output();
  return new TextDecoder().decode(out.stdout);
}
async function json(cmd: string[]): Promise<unknown> {
  try { return JSON.parse(await run(cmd)); } catch { return null; }
}

async function wallpapers(): Promise<string[]> {
  const names: string[] = [];
  for await (const e of Deno.readDir(WALL_DIR)) if (e.isFile && IMG.test(e.name)) names.push(e.name);
  return names.sort((a, b) => a.localeCompare(b, "es"));
}

async function writeAtomic(dir: string, stem: string, text: string) {
  await Deno.mkdir(dir, { recursive: true });
  const target = dir + "/" + stem + ".json";
  const tmp = target + ".tmp";
  await Deno.writeTextFile(tmp, text);
  await Deno.rename(tmp, target);
}

async function escenas(req: Request, rest: string): Promise<Response> {
  if (rest === "") {
    if (req.method !== "GET") return new Response("método no permitido", { status: 405 });
    const stems: string[] = [];
    try { for await (const e of Deno.readDir(ESCENAS_HOME)) if (e.isFile && e.name.endsWith(".json")) stems.push(e.name.slice(0, -5)); } catch { return Response.json([]); }
    return Response.json(stems.sort((a, b) => a.localeCompare(b, "es")));
  }
  if (!STEM.test(rest) || rest === "." || rest === "..") return new Response("nombre inválido", { status: 400 });
  if (req.method === "GET") {
    try { return new Response(await Deno.readTextFile(ESCENAS_HOME + "/" + rest + ".json"), { headers: { "content-type": "application/json", "cache-control": "no-store" } }); }
    catch { return new Response("no encontrado", { status: 404 }); }
  }
  if (req.method === "PUT") {
    let body: unknown;
    try { body = await req.json(); } catch { return new Response("JSON inválido", { status: 400 }); }
    if (!body || typeof body !== "object" || !Array.isArray((body as { blocks?: unknown }).blocks)) return new Response("falta blocks", { status: 400 });
    const text = JSON.stringify(body, null, 2) + "\n";
    await writeAtomic(ESCENAS_REPO, rest, text);
    await writeAtomic(ESCENAS_HOME, rest, text);
    return Response.json({ ok: true });
  }
  return new Response("método no permitido", { status: 405 });
}

async function exists(p: string) { try { await Deno.stat(p); return true; } catch { return false; } }

const pending = new Map<string, Promise<void>>();
async function derived(kind: "thumb" | "full", name: string): Promise<string | null> {
  if (name.includes("/") || !IMG.test(name)) return null;
  const src = WALL_DIR + "/" + name;
  if (!(await exists(src))) return null;
  const key = kind + "/" + encodeURIComponent(name) + ".webp";
  const out = CACHE + "/" + key;
  if (await exists(out)) return out;
  if (!pending.has(key)) {
    const size = kind === "thumb" ? "480x" : "2560x";
    pending.set(key, run(["vipsthumbnail", src, "--size", size, "-o", out + (kind === "thumb" ? "[Q=78]" : "[Q=84]")], 60000).then(() => { pending.delete(key); }));
  }
  await pending.get(key);
  return (await exists(out)) ? out : null;
}

type Cached = { at: number; data: unknown };
let cache: Cached | null = null;
async function data(): Promise<unknown> {
  if (cache && Date.now() - cache.at < 60000) return cache.data;
  const [agenda, foco, uso, tiempo, mchose, upower] = await Promise.all([
    json(["olimpo", "--json", "agenda"]),
    json(["olimpo", "--json", "foco"]),
    json(["olimpo", "--json", "uso"]),
    json(["olimpo", "--json", "tiempo"]),
    json(["sh", "-c", "$HOME/.local/bin/mchose-battery --json 2>/dev/null || mchose-battery --json"]),
    run(["sh", "-c", "for d in $(upower -e | grep -v -e DisplayDevice -e line_power -e battery_BAT); do upower -i $d; echo ===; done"]).catch(() => ""),
  ]);
  const devices: unknown[] = [];
  const m = mchose as Record<string, { name: string; battery: number | null; connected: boolean; charging: boolean }> | null;
  const kinds: Record<string, string> = { headset: "casco", mouse: "raton", keyboard: "teclado" };
  for (const [k, kind] of Object.entries(kinds)) {
    const d = m?.[k];
    devices.push({ id: kind, kind, name: d?.name ?? kind, battery: d?.connected ? d.battery : null, connected: !!d?.connected, charging: !!d?.charging });
  }
  let gamepad: Record<string, unknown> | null = null;
  for (const block of (upower as string).split("===")) {
    const model = block.match(/model:\s+(.+)/)?.[1]?.trim();
    const pct = block.match(/percentage:\s+([\d.]+)%/)?.[1];
    const isPad = /gaming-input|controller|gamepad|xbox|dualsense|8bitdo/i.test(block);
    if (isPad && pct) gamepad = { id: "mando", kind: "mando", name: model ?? "Mando", battery: Math.round(Number(pct)), connected: true, charging: /state:\s+charging/.test(block) };
  }
  devices.push(gamepad ?? { id: "mando", kind: "mando", name: "Mando", battery: null, connected: false, charging: false });
  cache = { at: Date.now(), data: { ahora: new Date().toISOString(), agenda, foco, uso, tiempo, devices } };
  return cache.data;
}

async function music(): Promise<unknown> {
  const out = await run(["playerctl", "-a", "metadata", "--format", "{{status}}\t{{playerName}}\t{{artist}}\t{{title}}\t{{album}}\t{{mpris:artUrl}}\t{{position}}\t{{mpris:length}}"], 3000).catch(() => "");
  const rows = out.trim().split("\n").filter(Boolean).map((l) => {
    const [status, player, artist, title, album, art, pos, len] = l.split("\t");
    return { status, player, artist, title, album, art, pos: Number(pos) / 1e6 || 0, len: Number(len) / 1e6 || 0, at: Date.now() };
  });
  return rows.find((r) => r.status === "Playing") ?? rows.find((r) => r.status === "Paused") ?? null;
}


function file(path: string, type: string, maxAge = 0): Promise<Response> {
  return Deno.readFile(path).then(
    (b) => new Response(b, { headers: { "content-type": type, "cache-control": maxAge ? "public, max-age=" + maxAge : "no-cache" } }),
    () => new Response("no encontrado", { status: 404 }),
  );
}
const TYPES: Record<string, string> = { html: "text/html; charset=utf-8", js: "text/javascript; charset=utf-8", css: "text/css; charset=utf-8" };

async function handler(req: Request): Promise<Response> {
  const url = new URL(req.url);
  const p = decodeURIComponent(url.pathname);
  if (p === "/" || p === "/index.html") return file(HERE + "index.html", TYPES.html);
  if (p === "/escena") return file(HERE + "escena.html", TYPES.html);
  if (p === "/escenas") return file(HERE + "escenas.html", TYPES.html);
  if (p === "/lady") return file(HERE + "lady.html", TYPES.html);
  if (p.startsWith("/escenas/") && !p.slice(9).includes("/")) return file(CACHE + p, "image/png", 3600);
  if (p === "/app.js" || p === "/app.css" || p === "/escena.js" || p === "/escena.css" || p === "/lady.js" || p === "/lady.css" || p === "/escenas.js" || p === "/escenas.css") return file(HERE + p.slice(1), TYPES[p.split(".").pop()!]);
  if (p.startsWith("/fonts/") && FONTS[p.slice(7)]) return file(FONTS[p.slice(7)], "font/ttf", 86400);
  if (p === "/api/escenas" || p.startsWith("/api/escenas/")) return escenas(req, p.slice(13));
  if (p === "/api/wallpapers") return Response.json(await wallpapers());
  if (p === "/api/data") return Response.json({ ...(await data() as Record<string, unknown>), musica: await music() });
  if (p.startsWith("/thumb/") || p.startsWith("/full/")) {
    const kind = p.startsWith("/thumb/") ? "thumb" : "full";
    const out = await derived(kind, p.slice(kind.length + 2));
    return out ? file(out, "image/webp", 86400) : new Response("no encontrado", { status: 404 });
  }
  if (p === "/api/presets" && req.method === "GET") {
    try { return new Response(await Deno.readTextFile(PRESETS), { headers: { "content-type": "application/json" } }); }
    catch { return Response.json(null); }
  }
  if (p === "/api/presets" && req.method === "PUT") {
    const body = await req.json();
    if (!body || !Array.isArray(body.presets)) return new Response("formato inválido", { status: 400 });
    const tmp = PRESETS + ".tmp";
    await Deno.writeTextFile(tmp, JSON.stringify(body, null, 2) + "\n");
    await Deno.rename(tmp, PRESETS);
    return Response.json({ ok: true });
  }
  return new Response("no encontrado", { status: 404 });
}

for (const hostname of HOSTS) Deno.serve({ hostname, port: PORT, onListen: ({ hostname, port }) => console.log("escritorio-editor en http://" + hostname + ":" + port) }, handler);
