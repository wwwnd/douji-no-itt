// ブラウザ版の「止まり」を測る(頭なしの Chrome・スマホのつもり 844×390・タッチ)。tools/test_web_stall.sh から呼ぶ。
//   node tools/test_web_stall.mjs <ページの URL> <秒> <名前> [あいことばを書くファイル]
// ページに requestAnimationFrame の見張りを入れ、前のフレームからの間(ms)を記録する(スレッドなしの Web 版は Godot の 1 フレームが終わるまで次が来ない)。
// Godot の console の「[go] run|battle」(幕を閉じはじめる)から「AUTO RUN|AUTO STAGE」(画面ができた)の 3 秒あとまでを 1 つの切り替わりとし、
// その中の一番長い間を出す:「STALL <名前> <切り替わり> <ms>」。最後に「STALLMAX <名前> <ms>」。
import { spawn } from "node:child_process";
import { writeFileSync } from "node:fs";
const [url, secs = "120", name = "x", codeFile = "/tmp/stall_code.txt"] = process.argv.slice(2);
const port = Number(process.env.CDP_PORT || 9351);
const chrome = spawn("google-chrome", ["--headless=new", `--remote-debugging-port=${port}`, "--no-sandbox", `--user-data-dir=/tmp/chrome_${port}`,
  "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist", "--window-size=1688,780",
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
const logs = []; let code = ""; let errors = 0;
const want = Number(process.env.STAGES || 1);   // この数の戦いが始まったら(+3 秒)終わる
let stages = 0; let doneAt = 0;
ws.addEventListener("message", (ev) => {
  const m = JSON.parse(ev.data);
  if (m.id && wait.has(m.id)) { wait.get(m.id)(m.result); wait.delete(m.id); return; }
  if (m.method === "Runtime.consoleAPICalled") {
    const t = m.params.args.map((a) => a.value ?? a.description ?? "").join(" ");
    logs.push({ at: m.params.timestamp, t });
    if (m.params.type === "error" && !/AudioContext|audio/i.test(t)) errors++;
    const c = t.match(/\[room\] code (\d{4})/); if (c && !code) { code = c[1]; writeFileSync(codeFile, code); }
    if (/AUTO STAGE/.test(t) && ++stages >= want && !doneAt) doneAt = Date.now() + 3500;
    if (/\[stall\]|\[warm\]/.test(t)) console.log(t);
  }
  if (m.method === "Runtime.exceptionThrown") errors++;
});
await send("Runtime.enable");
await send("Emulation.setDeviceMetricsOverride", { width: 844, height: 390, deviceScaleFactor: 2, mobile: true });
await send("Emulation.setTouchEmulationEnabled", { enabled: true, maxTouchPoints: 5 });
await send("Page.enable");
await send("Page.addScriptToEvaluateOnNewDocument", { source: `
  window.__gaps = []; let last = 0;
  const tick = (t) => { const now = performance.timeOrigin + t; if (last) { const g = now - last; if (g > 40) window.__gaps.push([now, g]); } last = now; requestAnimationFrame(tick); };
  requestAnimationFrame(tick);` });
await send("Page.navigate", { url });
const end = Date.now() + Number(secs) * 1000;
while (Date.now() < end && !(doneAt && Date.now() > doneAt)) await sleep(500);
const r = await send("Runtime.evaluate", { expression: "JSON.stringify(window.__gaps)", returnByValue: true });
const gaps = JSON.parse(r?.result?.value || "[]");
// 切り替わり:[go] から AUTO の 3 秒あとまで
const spans = []; let open = null;
for (const l of logs) {
  const g = l.t.match(/\[go\] (\w+)/); if (g && !open) open = { kind: g[1], from: l.at - 50 };
  const a = l.t.match(/AUTO (RUN|STAGE)/);
  if (a && open) { spans.push({ ...open, to: l.at + 3000, label: l.t.replace(/^AUTO /, "").trim() }); open = null; }
}
let worst = 0;
for (const s of spans) {
  const inside = gaps.filter(([at, g]) => at >= s.from && at - g <= s.to);
  const mx = inside.reduce((m, [, g]) => Math.max(m, g), 0);
  const big = inside.filter(([, g]) => g > 100).map(([, g]) => Math.round(g)).join(",");
  worst = Math.max(worst, mx);
  console.log(`STALL ${name} ${s.kind}(${s.label}) ${Math.round(mx)} ms  [100ms超: ${big || "-"}]`);
}
// 温め(scripts/battle/battle_warm.gd・部屋にいるあいだ)の止まり:目標には入れない。参考に出す
const w0 = logs.find((l) => /\[warm\] 描き方/.test(l.t)); const w1 = logs.find((l) => /\[warm\] 温め終わった/.test(l.t));
if (w0 && w1) {
  const inw = gaps.filter(([at, g]) => at >= w0.at && at - g <= w1.at);
  console.log(`WARM ${name} ${Math.round((w1.at - w0.at) / 100) / 10} 秒・一番長いフレーム ${Math.round(inw.reduce((m, [, g]) => Math.max(m, g), 0))} ms`);
}
console.log(`spans=${spans.length} stages=${stages} errors=${errors} code=${code || "-"}`);
console.log(`STALLMAX ${name} ${Math.round(worst)}`);
ws.close(); chrome.kill();
process.exit(0);
