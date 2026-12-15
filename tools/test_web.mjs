// ブラウザ版の試し(頭なしの Chrome):build/web を開き、ロゴ → Loading → タイトル → ゲーム開始 → 部屋の画面 まで行き、
// 自動の手(--auto=create)で部屋を作る。console のエラーを数え、画面を撮る(/tmp/web_*.png)。
// 相棒を「手もとの Godot」で入れると(tools/test_web.sh)、ブラウザ ⇄ サーバー ⇄ Godot で 1 戦を最後まで遊ぶ。
//   node tools/test_web.mjs <ページの URL> <秒> <あいことばを書くファイル> [phone] [撮る絵の頭(/tmp/web_)]
//   phone:スマホのつもり(844×390・2 倍・タッチあり)。戦いの途中(<頭>battle.png)を撮り、終わったら縦持ち(390×844)にして「横長にしてください」(<頭>narrow.png)も見る。
//   pc:パソコンのつもり(1920×1080・タッチなし)。
//   6 つ目に join:部屋に入る側(ページは --auto=join --auto-code=js)。<あいことばのファイル> ができたら、ページの window.autoCode に入れる。
//   6 つ目に link:招待のリンクで来る人(URL の ROOMCODE を <あいことばのファイル> の数字にして開く)。タイトルが出たら画面を 1 回タップ(本物のタッチ)するだけ。
//     音の自動再生は許さない(最初のタップで音が始まるかを見る)。1 章の地図に入ったら終わる。
//   2 つ同時に動かすときは、環境変数 CDP_PORT をちがう数にする(Chrome の口と置き場所を分ける)。
import { spawn } from "node:child_process";
import { writeFileSync } from "node:fs";
import { existsSync, readFileSync } from "node:fs";
const [url, secs = "90", codeFile = "/tmp/web_code.txt", mode = "", prefix = "/tmp/web_", role = "create"] = process.argv.slice(2);
const phone = mode === "phone";
const pc = mode === "pc";
const port = Number(process.env.CDP_PORT || 9333);
const chrome = spawn("google-chrome", ["--headless=new", `--remote-debugging-port=${port}`, "--no-sandbox", `--user-data-dir=/tmp/chrome_${port}`,
  "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist", pc ? "--window-size=1920,1080" : "--window-size=1688,780",
  ...(role === "link" ? [] : ["--autoplay-policy=no-user-gesture-required"]), "about:blank"], { stdio: "ignore" });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
process.on("SIGTERM", () => { chrome.kill(); process.exit(0); });   // 外から止められたときも Chrome を残さない(次の試しが同じ口の古いページにつながる)
let target;
for (let i = 0; i < 50 && !target; i++) {
  await sleep(200);
  try { target = (await (await fetch(`http://127.0.0.1:${port}/json/list`)).json()).find((t) => t.type === "page"); } catch {}
}
const ws = new WebSocket(target.webSocketDebuggerUrl);
await new Promise((r) => ws.addEventListener("open", r));
let id = 0; const wait = new Map(); let decided = false; let device = ""; let narrow = false;
const send = (method, params = {}) => new Promise((r) => { const k = ++id; wait.set(k, r); ws.send(JSON.stringify({ id: k, method, params })); });
const lines = []; let errors = 0; let code = ""; let result = "";
let titleReady = false; let lobby = "-"; let keypad = false; let went = false;
ws.addEventListener("message", (ev) => {
  const m = JSON.parse(ev.data);
  if (m.id && wait.has(m.id)) { wait.get(m.id)(m.result); wait.delete(m.id); return; }
  if (m.method === "Runtime.consoleAPICalled") {
    const t = m.params.args.map((a) => a.value ?? a.description ?? "").join(" ");
    lines.push(`[${m.params.type}] ${t}`);
    if (m.params.type === "error" && !/AudioContext|audio/i.test(t)) errors++;
    const c = t.match(/\[room\] code (\d{4})/); if (c && !code) { code = c[1]; if (role !== "join") writeFileSync(codeFile, code); }
    const r = t.match(/RESULT (\w+)/); if (r) result = r[1];
    if (/決定した/.test(t)) decided = true;
    const dv = t.match(/\[device\] (\w+)/); if (dv) device = dv[1];
    if (/\[narrow\]/.test(t)) narrow = true;
    if (/\[title\] ready/.test(t)) titleReady = true;
    const lb = t.match(/\[room\] lobby seat (\d)/); if (lb) lobby = lb[1];
    if (/\[room\] keypad/.test(t)) keypad = true;
    if (/\[go\] (run|battle)/.test(t)) went = true;
  }
  if (m.method === "Runtime.exceptionThrown") { errors++; lines.push("[exception] " + JSON.stringify(m.params.exceptionDetails.text)); }
});
await send("Runtime.enable");
await send("Emulation.setDeviceMetricsOverride", pc ? { width: 1920, height: 1080, deviceScaleFactor: 1, mobile: false }
  : { width: 844, height: 390, deviceScaleFactor: 2, mobile: phone });
if (phone) await send("Emulation.setTouchEmulationEnabled", { enabled: true, maxTouchPoints: 5 });
await send("Page.enable");
// 音が本当に鳴っているか:ブラウザ版(スレッドなし)は効果音を Web Audio の「サンプル」で鳴らす。鳴らした数と AudioContext の状態を数える
await send("Page.addScriptToEvaluateOnNewDocument", { source: `
  window.__audioStarts = 0; window.__audioCtx = [];
  const st = AudioBufferSourceNode.prototype.start;
  AudioBufferSourceNode.prototype.start = function (...a) { window.__audioStarts++; return st.apply(this, a); };
  const AC = window.AudioContext;
  window.AudioContext = function (...a) { const c = new AC(...a); window.__audioCtx.push(c); return c; };
  window.AudioContext.prototype = AC.prototype;` });
if (role === "link") {   // 招待のリンク:作った人のあいことばができてから開く
  for (let i = 0; i < 600 && !(existsSync(codeFile) && /^\d{4}$/.test(readFileSync(codeFile, "utf8").trim())); i++) await sleep(200);
  const k = existsSync(codeFile) ? readFileSync(codeFile, "utf8").trim() : "0000";
  console.log(`link url ${url.replace("ROOMCODE", k)}`);
  await send("Page.navigate", { url: url.replace("ROOMCODE", k) });
} else await send("Page.navigate", { url });
const shot = async (name) => {
  const r = await send("Page.captureScreenshot", { format: "png" });
  writeFileSync(`${prefix}${name}.png`, Buffer.from(r.data, "base64"));
};
const end = Date.now() + Number(secs) * 1000;
let n = 0; let shotRoom = false; let shotBattle = false; let tapped = false;
while (Date.now() < end) {
  await sleep(1000); n++;
  if (role === "link" && titleReady && !tapped) {   // タイトルの「タップで部屋に入る」を、本物のタッチで 1 回
    await sleep(500); await shot("title");
    await send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [{ x: 422, y: 195 }] });
    await send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
    tapped = true;
  }
  if (role === "link" && lobby !== "-" && !shotRoom) { await sleep(800); await shot("room"); shotRoom = true; }
  if (role === "link" && went) { await sleep(1500); break; }
  if (role === "join" && !code && existsSync(codeFile)) {   // 入る側:相手のあいことばをページに渡す(room_screen.gd の _auto_join が読む)
    const k = readFileSync(codeFile, "utf8").trim();
    if (/^\d{4}$/.test(k)) await send("Runtime.evaluate", { expression: `window.autoCode = "${k}"` });
  }
  if (code && !shotRoom) { await sleep(500); await shot("room"); shotRoom = true; }
  if (decided && !shotBattle) { await shot("battle"); shotBattle = true; }
  if (n % 15 === 0) await shot(`t${n}`);
  if (result) { await sleep(1500); break; }
}
await shot("end");
if (phone) {   // 縦持ちにすると「横長にしてください」
  await send("Emulation.setDeviceMetricsOverride", { width: 390, height: 844, deviceScaleFactor: 2, mobile: true });
  for (let i = 0; i < 20 && !narrow; i++) await sleep(250);
  await shot("narrow");
}
for (const l of lines.filter((l) => /error|exception|room|battle|RESULT|Godot Engine|WebGL/i.test(l)).slice(-40)) console.log(l);
for (const l of lines.filter((l) => /AUTO INPUT|\[device\]|\[narrow\]/.test(l))) console.log(l);
const au = await send("Runtime.evaluate", { expression: "JSON.stringify([window.__audioStarts, (window.__audioCtx || []).map((c) => c.state).join('/')])", returnByValue: true });
const [audioStarts, audioState] = JSON.parse(au?.result?.value || "[0, \"-\"]");
console.log(`audio=${audioStarts} audio_ctx=${audioState || "-"}`);
console.log(`code=${code || "-"} result=${result || "-"} errors=${errors} device=${device || "-"} narrow=${narrow} lobby=${lobby} keypad=${keypad} went=${went}`);
ws.close(); chrome.kill();
process.exit(0);
