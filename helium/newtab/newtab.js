// Cinder new tab: clock, search through the default engine, top sites.
"use strict";

const C = window.CINDER;
const root = document.documentElement.style;
for (const [k, v] of Object.entries(C.colors)) root.setProperty("--" + k, v);
root.setProperty("--ui", `"${C.fonts.ui}"`);
root.setProperty("--mono", `"${C.fonts.mono}"`);
{
  const [r, g, b] = [1, 3, 5].map(i => parseInt(C.colors.surface.slice(i, i + 2), 16));
  root.setProperty("--glass", `rgba(${r}, ${g}, ${b}, ${C.glass.popup ?? 0.72})`);
  const [lr, lg, lb] = [1, 3, 5].map(i => parseInt(C.colors.barBorder.slice(i, i + 2), 16));
  root.setProperty("--line", `rgba(${lr}, ${lg}, ${lb}, 0.9)`);
  const [tr, tg, tb] = [1, 3, 5].map(i => parseInt(C.colors.text.slice(i, i + 2), 16));
  root.setProperty("--skyDim", `rgba(${tr}, ${tg}, ${tb}, 0.78)`);
  root.setProperty("--skyMute", `rgba(${tr}, ${tg}, ${tb}, 0.56)`);
}

// clock, like the bar and the desktop clock widget
const pad = n => String(n).padStart(2, "0");
const days = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
const months = ["January", "February", "March", "April", "May", "June", "July",
                "August", "September", "October", "November", "December"];
const hm = d => d ? pad(d.getHours()) + ":" + pad(d.getMinutes()) : "--:--";
function tick() {
  const d = new Date();
  document.getElementById("time").textContent = hm(d);
  document.getElementById("date").textContent =
    days[d.getDay()] + ", " + d.getDate() + " " + months[d.getMonth()];
  const ev = Sky.events(d);
  const rise = document.createElement("span"), set = document.createElement("span");
  rise.textContent = "\u{f059c} " + hm(ev.rise);
  set.textContent = "\u{f059b} " + hm(ev.set);
  document.getElementById("sun").replaceChildren(rise, set);
  setTimeout(tick, 60000 - d.getSeconds() * 1000 - d.getMilliseconds() + 20);
}
tick();

// search: a URL opens directly, anything else goes to the browser's search engine
const q = document.getElementById("q");
function asUrl(s) {
  if (/^[a-z][a-z0-9+.-]*:\/\//i.test(s) || /^(about|chrome):/i.test(s)) return s;
  if (/\s/.test(s)) return null;
  if (/^localhost(:\d+)?(\/|$)/.test(s) || /^\d{1,3}(\.\d{1,3}){3}(:\d+)?(\/|$)/.test(s))
    return "http://" + s;
  if (/^[^./]+(\.[^./]+)*\.[a-z]{2,}(:\d+)?(\/.*)?$/i.test(s)) return "https://" + s;
  return null;
}
document.getElementById("search").addEventListener("submit", e => {
  e.preventDefault();
  const s = q.value.trim();
  if (!s) return;
  const url = asUrl(s);
  if (url) location.href = url;
  else chrome.search.query({ text: s, disposition: "CURRENT_TAB" });
});
// Chromium focuses the address bar on a new tab; any key typed while the page
// has focus (after a click) goes to the box
addEventListener("keydown", e => {
  if (document.activeElement === q || e.ctrlKey || e.altKey || e.metaKey) return;
  if (e.key.length === 1) q.focus();
});

// top sites with their favicons from the browser's cache
function favicon(url) {
  const u = new URL(chrome.runtime.getURL("/_favicon/"));
  u.searchParams.set("pageUrl", url);
  u.searchParams.set("size", "32");
  return u.toString();
}
// "(2) Instagram" -> "Instagram", "Steam Community :: Search" -> "Steam Community",
// "Alex - Dashboard - Forgejo" -> "Alex"; the hostname when there's no title
function label(s) {
  const host = new URL(s.url).hostname.replace(/^www\./, "");
  const t = (s.title || "").replace(/^\(\d+\)\s*/, "").split(/\s+(?:-|\||::|\u2013|\u2014)\s+/)[0].trim();
  return t || host;
}
chrome.topSites.get(list => {
  const nav = document.getElementById("sites");
  for (const s of list.slice(0, 8)) {
    const a = document.createElement("a");
    a.className = "glass";
    a.href = s.url;
    // if the icon fails to load, show the first letter instead
    const letter = document.createElement("i");
    letter.textContent = (new URL(s.url).hostname.replace(/^www\./, "")[0] || "?").toUpperCase();
    const img = document.createElement("img");
    img.onerror = () => img.replaceWith(letter);
    img.src = favicon(s.url);
    const span = document.createElement("span");
    span.textContent = label(s);
    a.append(img, span);
    nav.append(a);
  }
});
