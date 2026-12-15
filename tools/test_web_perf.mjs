// ブラウザ版(スレッドなし)の重さと曲の途切れを測る(頭なしの Chrome・SwiftShader)。tools/test_web_perf.sh から呼ぶ。
//   node tools/test_web_perf.mjs <ページの URL> <幅> <高さ> <deviceScaleFactor> <名前> <目印の正規表現> <目印のあと待つ秒> <測る秒>
// 目印:Godot の console の行(例「AUTO STAGE」)。"-" なら Godot が動き出してからの秒で数える。
// フレーム:requestAnimationFrame の間(ms)の 平均・95%・最長 と、Godot の 1 フレームの処理の時間(rAF の中の時間)の平均。
// 曲:出口(AudioContext.destination)の手前に 聞き耳(AudioWorklet)を入れて、全部の大きさ(db・dBFS)と、Godot が自分で混ぜる音(STREAM)の
//     大きさ(stream_db)・とぎれ(drops:信号のあとに 5 ms 以上の 0 が続いた回数。SAMPLE で鳴る音は Web Audio が直接鳴らすので とぎれない)。
// 出力:「PERF <名前> <幅>x<高さ>@<dpr> frame_avg=… p95=… max=… busy=… fps=… db=… stream_db=… drops=… quiet=… ctx=… errors=…」
//   quiet = 1 秒ごとの大きさの いちばん小さい所(曲が止まると下がる)。TRACE=1 で 1 秒ごとの大きさも出す
import { spawn } from "node:child_process";
const [url, W = "1920", H = "1080", DPR = "1", name = "x", mark = "-", after = "20", secs = "10"] = process.argv.slice(2);
const port = Number(process.env.CDP_PORT || 9361);
const shot = process.env.SHOT || "";
const chrome = spawn("google-chrome", ["--headless=new", `--remote-debugging-port=${port}`, "--no-sandbox", `--user-data-dir=/tmp/chrome_perf_${port}`,
  "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist", `--window-size=${W},${H}`,
  "--autoplay-policy=no-user-gesture-required", "about:blank"], { stdio: "ignore" });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let target;
for (let i = 0; i < 50 && !target; i++) {
  await sleep(200);
  try { target = (await (await fetch(`http://127.0.0.1:${port}/json/list`)).json()).find((t) => t.type === "page"); } catch {}
}
const ws = new WebSocket(target.webSocketDebuggerUrl);
await new Promise((r) => ws.addEventListener("open", r));
let id = 0; const wait = new Map();
const send = (method, params = {}) => new Promise((r) => { const k = ++id; wait.set(k, r); ws.send(JSON.stringify({ id: k, method, params })); });
let errors = 0; let markAt = 0; let started = 0; const re = mark === "-" ? null : new RegExp(mark);
ws.addEventListener("message", (ev) => {
  const m = JSON.parse(ev.data);
  if (m.id && wait.has(m.id)) { wait.get(m.id)(m.result); wait.delete(m.id); return; }
  if (m.method === "Runtime.consoleAPICalled") {
    const t = m.params.args.map((a) => a.value ?? a.description ?? "").join(" ");
    if (!started && /Godot Engine/.test(t)) started = Date.now();
    if (re && !markAt && re.test(t)) markAt = Date.now();
    if (m.params.type === "error" && !/AudioContext|audio/i.test(t)) { errors++; if (process.env.VERBOSE) console.log("ERR", t); }
    if (/\[perf\]/.test(t)) console.log(t);
  }
  if (m.method === "Runtime.exceptionThrown") errors++;
});
await send("Runtime.enable");
const mobile = Number(DPR) > 1;
await send("Emulation.setDeviceMetricsOverride", { width: Number(W), height: Number(H), deviceScaleFactor: Number(DPR), mobile });
if (mobile) await send("Emulation.setTouchEmulationEnabled", { enabled: true, maxTouchPoints: 5 });
await send("Page.enable");
await send("Page.addScriptToEvaluateOnNewDocument", { source: `
(() => {
  // フレーム:すべての rAF の時刻と、ページの rAF(Godot の 1 フレーム)の中の時間
  window.__frames = []; window.__busy = [];
  const oraf = window.requestAnimationFrame.bind(window);
  const tick = (t) => { window.__frames.push(performance.now()); oraf(tick); };
  oraf(tick);
  window.requestAnimationFrame = (cb) => oraf((t) => { const s = performance.now(); cb(t); window.__busy.push([s, performance.now() - s]); });
  // 曲:出口の手前の 聞き耳
  window.__aud = { blocks: [], ctxs: [] };
  const orig = AudioNode.prototype.connect;
  const buses = new Map();
  const src = "class T extends AudioWorkletProcessor{constructor(){super();this.z=0;this.sig=false;this.d=0;this.s=0;this.n=0;this.c=0}" +
    "process(i){const a=i[0]&&i[0][0];if(a){for(let k=0;k<a.length;k++){const x=a[k];this.s+=x*x;this.n++;if(x>-1e-7&&x<1e-7){this.z++}else{if(this.sig&&this.z>=240)this.d++;this.z=0;this.sig=true}}}else{this.z+=128;this.n+=128}" +
    "this.c+=128;if(this.c>=4800){this.port.postMessage([this.s,this.n,this.d]);this.s=0;this.n=0;this.d=0;this.c=0}return true}}registerProcessor('perf-tap',T);";
  // 出口の手前に 2 つ:all = 全部の音(大きさ)・stream = Godot が自分で混ぜる音(AudioWorklet)だけ(とぎれ)
  const tap = (ctx, g, tag) => ctx.audioWorklet.addModule(URL.createObjectURL(new Blob([src], { type: "application/javascript" }))).then(() => {
    const t = new AudioWorkletNode(ctx, "perf-tap"); t.__tap = 1; orig.call(g, t);
    const z = ctx.createGain(); z.gain.value = 0; orig.call(t, z); orig.call(z, ctx.destination);
    t.port.onmessage = (e) => window.__aud.blocks.push([performance.now(), tag, ...e.data]);
  });
  const bus = (ctx) => {
    if (buses.has(ctx)) return buses.get(ctx);
    const all = ctx.createGain(); orig.call(all, ctx.destination);
    const st = ctx.createGain(); orig.call(st, all);
    const b = { all, st }; buses.set(ctx, b); window.__aud.ctxs.push(ctx);
    tap(ctx, all, "all"); tap(ctx, st, "stream");
    return b;
  };
  AudioNode.prototype.connect = function (d, ...r) {
    if (d instanceof AudioDestinationNode) { const b = bus(d.context); return orig.call(this, (this instanceof AudioWorkletNode && !this.__tap) ? b.st : b.all, ...r); }
    return orig.call(this, d, ...r);
  };
})();` });
await send("Page.navigate", { url });
const limit = Date.now() + 240000;
const ready = () => (re ? markAt : started);
while (Date.now() < limit && !ready()) await sleep(250);
if (!ready()) { console.log(`PERF ${name} ${W}x${H}@${DPR} FAILED(目印 ${mark} が来ない) errors=${errors}`); ws.close(); chrome.kill(); process.exit(0); }
while (Date.now() < ready() + Number(after) * 1000) await sleep(200);
const t0 = (await send("Runtime.evaluate", { expression: "performance.now()", returnByValue: true })).result.value;
await sleep(Number(secs) * 1000);
const r = await send("Runtime.evaluate", { returnByValue: true, expression: `(() => {
  const t0 = ${t0};
  const f = window.__frames.filter((t) => t >= t0); const g = [];
  for (let i = 1; i < f.length; i++) g.push(f[i] - f[i - 1]);
  g.sort((a, b) => a - b);
  const avg = g.reduce((a, b) => a + b, 0) / Math.max(1, g.length);
  const p95 = g[Math.min(g.length - 1, Math.floor(g.length * 0.95))] || 0;
  const mx = g[g.length - 1] || 0;
  const b = window.__busy.filter(([s]) => s >= t0).map(([, d]) => d);
  const busy = b.reduce((a, c) => a + c, 0) / Math.max(1, b.length);
  const blk = window.__aud.blocks.filter(([t]) => t >= t0);
  let s = 0, n = 0, d = 0, ss = 0, sn = 0;
  for (const [, tag, bs, bn, bd] of blk) { if (tag === "all") { s += bs; n += bn; } else { d += bd; ss += bs; sn += bn; } }
  const sdb = sn ? 10 * Math.log10(Math.max(1e-12, ss / sn)) : -999;
  const db = n ? 10 * Math.log10(Math.max(1e-12, s / n)) : -999;
  const ctx = window.__aud.ctxs.map((c) => c.state).join("/") || "none";
  // 1 秒ごとの大きさ(曲のくり返しの点検。いちばん小さい 1 秒を出す)
  const per = {}; for (const [t, tag, bs, bn] of blk) { if (tag !== "all") continue; const k = Math.floor((t - t0) / 1000); per[k] = per[k] || [0, 0]; per[k][0] += bs; per[k][1] += bn; }
  const secs = Object.keys(per).map(Number).sort((a, b) => a - b).map((k) => 10 * Math.log10(Math.max(1e-12, per[k][0] / Math.max(1, per[k][1]))));
  const quiet = secs.length ? Math.min(...secs.slice(1, -1).concat([0])) : -999;
  return { avg, p95, mx, busy, fps: 1000 / Math.max(1, avg), db, sdb, d, ctx, blocks: blk.length, quiet, secs };
})()` });
const v = r.result.value;
if (shot) {
  const s = await send("Page.captureScreenshot", { format: "png" });
  (await import("node:fs")).writeFileSync(shot, Buffer.from(s.data, "base64"));
}
if (process.env.TRACE) console.log(`TRACE ${name} ` + v.secs.map((x) => x.toFixed(0)).join(" "));
console.log(`PERF ${name} ${W}x${H}@${DPR} frame_avg=${v.avg.toFixed(1)} p95=${v.p95.toFixed(1)} max=${v.mx.toFixed(0)} busy=${v.busy.toFixed(1)} fps=${v.fps.toFixed(1)} db=${v.db.toFixed(1)} stream_db=${v.sdb.toFixed(1)} drops=${v.d} quiet=${v.quiet.toFixed(1)} ctx=${v.ctx} errors=${errors}`);
ws.close(); chrome.kill();
process.exit(0);
