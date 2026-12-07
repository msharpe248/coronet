import Foundation
import PuzzleCore

/// A self-contained web page that draws every level of a pack and lets you play it.
func previewHTML(for pack: Pack) throws -> String {
    let json = String(decoding: try pack.encoded(), as: UTF8.self)
    return previewTemplate
        .replacingOccurrences(of: "/*TITLE*/", with: pack.name)
        .replacingOccurrences(of: "/*PACK*/", with: json)
}

private let previewTemplate = #"""
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>/*TITLE*/</title>
<style>
  :root { color-scheme: light dark; --bg:#f4f2ee; --card:#fff; --ink:#22252b; --muted:#6b7280; --line:#22252b; }
  @media (prefers-color-scheme: dark) { :root { --bg:#17181c; --card:#22242a; --ink:#eceef2; --muted:#9aa1ad; --line:#0d0e10; } }
  body { margin:0; padding:24px; background:var(--bg); color:var(--ink); font:15px/1.45 -apple-system, system-ui, sans-serif; }
  h1 { margin:0 0 4px; font-size:22px; }
  p.rules { margin:0 0 20px; color:var(--muted); max-width:70ch; }
  .grid { display:grid; grid-template-columns:repeat(auto-fill, minmax(340px, 1fr)); gap:18px; }
  .card { background:var(--card); border-radius:14px; padding:14px 14px 12px; box-shadow:0 1px 3px rgba(0,0,0,.12); }
  .head { display:flex; justify-content:space-between; align-items:baseline; margin-bottom:6px; }
  .head b { font-size:15px; }
  .head span { color:var(--muted); font-size:13px; }
  svg { width:100%; height:auto; display:block; touch-action:manipulation; user-select:none; -webkit-user-select:none; }
  .cell { stroke:var(--line); stroke-width:1.6; stroke-linejoin:round; cursor:pointer; }
  .cell.dim { opacity:.38; }
  .mark { pointer-events:none; text-anchor:middle; dominant-baseline:central; fill:#1b1d21; }
  .mark.x { font-size:15px; opacity:.55; }
  .mark.q { font-size:25px; }
  .mark.bad { fill:#c81e1e; }
  .mark.answer { font-size:25px; opacity:.5; }
  .foot { display:flex; gap:8px; align-items:center; margin-top:8px; }
  .foot .status { flex:1; color:var(--muted); font-size:13px; }
  .foot .status.done { color:#15803d; font-weight:600; }
  button { font:inherit; font-size:13px; padding:4px 10px; border-radius:8px; border:1px solid rgba(128,128,128,.4); background:transparent; color:inherit; cursor:pointer; }
</style>
</head>
<body>
<h1>/*TITLE*/</h1>
<p class="rules" id="rules"></p>
<div class="grid" id="grid"></div>
<script>
const pack = /*PACK*/;
const palette = ["#f4a3a3","#f8cd94","#f3e88f","#b4e39a","#97dcc9","#9fc9f3","#c0b0f3","#efaee0","#d6bf9f","#b3bdc7","#e8937a","#86cc97","#79b3d6","#c79ad9","#e3cc70","#95a0e6"];
const NS = "http://www.w3.org/2000/svg";
const el = (name, attrs = {}, text) => {
  const node = document.createElementNS(NS, name);
  for (const k in attrs) node.setAttribute(k, attrs[k]);
  if (text !== undefined) node.textContent = text;
  return node;
};

const anyHex = pack.levels.some(l => l.geometry === "hex");
document.getElementById("rules").textContent = anyHex
  ? "Place one queen in every colour and one in every straight line of cells, in all three directions. Queens may not sit in neighbouring cells. Click a cell once for a cross, twice for a queen. Hover to see the three lines through a cell."
  : "Place one queen in every colour, row and column. Queens may not touch, even diagonally. Click a cell once for a cross, twice for a queen.";

function build(level) {
  const hex = level.geometry === "hex";
  const S = hex ? 22 : 36, R = level.size - 1;
  const cells = [];
  level.regions.forEach((row, ri) => [...row].forEach((ch, pi) => {
    let q, r, x, y, lines;
    if (hex) {
      r = ri - R; q = Math.max(-R, -R - r) + pi;
      x = S * Math.sqrt(3) * (q + r / 2); y = S * 1.5 * r;
      lines = ["r" + r, "q" + q, "s" + (-q - r)];
    } else {
      r = ri; q = pi; x = q * S; y = r * S; lines = ["r" + r, "c" + q];
    }
    cells.push({ q, r, x, y, lines, region: ch.charCodeAt(0) - 97, state: 0, answer: level.solution[ri] === pi });
  }));
  const touches = (a, b) => {
    const dq = a.q - b.q, dr = a.r - b.r;
    return a !== b && (hex ? Math.max(Math.abs(dq), Math.abs(dr), Math.abs(dq + dr)) === 1
                           : Math.max(Math.abs(dq), Math.abs(dr)) === 1);
  };
  const clashes = (a, b) => a !== b && (a.region === b.region || a.lines.some(l => b.lines.includes(l)) || touches(a, b));

  const pad = hex ? S + 3 : 3;
  const xs = cells.map(c => c.x), ys = cells.map(c => c.y);
  const w = Math.max(...xs) - Math.min(...xs) + (hex ? 0 : S), h = Math.max(...ys) - Math.min(...ys) + (hex ? 0 : S);
  const svg = el("svg", { viewBox: `${Math.min(...xs) - pad} ${Math.min(...ys) - pad} ${w + 2 * pad} ${h + 2 * pad}` });
  let showAnswer = false;

  for (const c of cells) {
    if (hex) {
      const pts = [0, 1, 2, 3, 4, 5].map(i => {
        const a = Math.PI / 180 * (60 * i + 30);
        return (c.x + S * Math.cos(a)).toFixed(2) + "," + (c.y + S * Math.sin(a)).toFixed(2);
      }).join(" ");
      c.shape = el("polygon", { points: pts, class: "cell", fill: palette[c.region] });
      c.cx = c.x; c.cy = c.y;
    } else {
      c.shape = el("rect", { x: c.x, y: c.y, width: S, height: S, class: "cell", fill: palette[c.region] });
      c.cx = c.x + S / 2; c.cy = c.y + S / 2;
    }
    c.mark = el("text", { x: c.cx, y: c.cy, class: "mark" });
    svg.append(c.shape);
  }
  for (const c of cells) svg.append(c.mark);

  const status = document.createElement("div");
  status.className = "status";
  const total = level.regions.length;

  function refresh() {
    const queens = cells.filter(c => c.state === 2);
    for (const c of cells) {
      const bad = c.state === 2 && queens.some(o => clashes(c, o));
      c.mark.setAttribute("class", "mark " + (c.state === 2 ? "q" + (bad ? " bad" : "") : c.state === 1 ? "x" : showAnswer && c.answer ? "answer" : ""));
      c.mark.textContent = c.state === 2 ? "♛" : c.state === 1 ? "×" : showAnswer && c.answer ? "♛" : "";
    }
    const solved = queens.length === total && queens.every(c => c.answer);
    status.textContent = solved ? "Solved" : `${queens.length} of ${total} queens`;
    status.className = "status" + (solved ? " done" : "");
  }
  for (const c of cells) {
    c.shape.addEventListener("click", () => { c.state = (c.state + 1) % 3; refresh(); });
    c.shape.addEventListener("mouseenter", () => cells.forEach(o => o.shape.classList.toggle("dim", !o.lines.some(l => c.lines.includes(l)))));
  }
  svg.addEventListener("mouseleave", () => cells.forEach(o => o.shape.classList.remove("dim")));

  const card = document.createElement("div");
  card.className = "card";
  const head = document.createElement("div");
  head.className = "head";
  const shapes = level.shapes.length ? " · " + level.shapes.join(", ") : "";
  head.innerHTML = `<b>#${level.id}</b><span>${hex ? "hexagon, side " + level.size : level.size + "×" + level.size} · ${total} queens · ${level.difficulty}${shapes}</span>`;
  const foot = document.createElement("div");
  foot.className = "foot";
  const answer = document.createElement("button");
  answer.textContent = "Show solution";
  answer.onclick = () => { showAnswer = !showAnswer; answer.textContent = showAnswer ? "Hide solution" : "Show solution"; refresh(); };
  const clear = document.createElement("button");
  clear.textContent = "Clear";
  clear.onclick = () => { cells.forEach(c => c.state = 0); refresh(); };
  foot.append(status, answer, clear);
  card.append(head, svg, foot);
  refresh();
  return card;
}
const grid = document.getElementById("grid");
for (const level of pack.levels) grid.append(build(level));
if (location.hash === "#solutions") document.querySelectorAll(".foot button:first-of-type").forEach(b => b.click());
</script>
</body>
</html>
"""#
