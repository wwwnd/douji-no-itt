// ブラウザ版の試し(頭なしの Chrome):build/web を開き、ロゴ → Loading → タイトル → ゲーム開始 → 部屋の画面 まで行き、
// 自動の手(--auto=create)で部屋を作る。console のエラーを数え、画面を撮る(/tmp/web_*.png)。
// 相棒を「手もとの Godot」で入れると(tools/test_web.sh)、ブラウザ ⇄ サーバー ⇄ Godot で 1 戦を最後まで遊ぶ。
//   node tools/test_web.mjs <ページの URL> <秒> <あいことばを書くファイル>
import { spawn } from "node:child_process";
import { writeFileSync } from "node:fs";
const [url, secs = "90", codeFile = "/tmp/web_code.txt"] = process.argv.slice(2);
const port = 9333;
const chrome = spawn("google-chrome", ["--headless=new", `--remote-debugging-port=${port}`, "--no-sandbox",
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
const lines = []; let errors = 0; let code = ""; let result = "";
ws.addEventListener("message", (ev) => {
  const m = JSON.parse(ev.data);
  if (m.id && wait.has(m.id)) { wait.get(m.id)(m.result); wait.delete(m.id); return; }
  if (m.method === "Runtime.consoleAPICalled") {
    const t = m.params.args.map((a) => a.value ?? a.description ?? "").join(" ");
    lines.push(`[${m.params.type}] ${t}`);
    if (m.params.type === "error" && !/AudioContext|audio/i.test(t)) errors++;
    const c = t.match(/\[room\] code (\d{4})/); if (c && !code) { code = c[1]; writeFileSync(codeFile, code); }
    const r = t.match(/RESULT (\w+)/); if (r) result = r[1];
  }
  if (m.method === "Runtime.exceptionThrown") { errors++; lines.push("[exception] " + JSON.stringify(m.params.exceptionDetails.text)); }
});
await send("Runtime.enable");
await send("Emulation.setDeviceMetricsOverride", { width: 844, height: 390, deviceScaleFactor: 2, mobile: false });
await send("Page.enable");
await send("Page.navigate", { url });
const shot = async (name) => {
  const r = await send("Page.captureScreenshot", { format: "png" });
  writeFileSync(`/tmp/web_${name}.png`, Buffer.from(r.data, "base64"));
};
const end = Date.now() + Number(secs) * 1000;
let n = 0; let shotRoom = false;
while (Date.now() < end) {
  await sleep(1000); n++;
  if (code && !shotRoom) { await sleep(500); await shot("room"); shotRoom = true; }
  if (n % 15 === 0) await shot(`t${n}`);
  if (result) { await sleep(1500); break; }
}
await shot("end");
for (const l of lines.filter((l) => /error|exception|room|battle|RESULT|Godot Engine|WebGL/i.test(l)).slice(-40)) console.log(l);
console.log(`code=${code || "-"} result=${result || "-"} errors=${errors}`);
ws.close(); chrome.kill();
process.exit(0);
