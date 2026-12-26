// Repoints a site's own colour variables at the Cinder scheme by value, for sites whose
// variable names are scrambled per build (YouTube), and as a net under a fixed list
// (GitHub). It reads every custom property
// that holds a colour, then writes an override: neutral greys go to the scheme's
// surfaces or text by lightness (keeping their transparency), blues go to the accent,
// every other colour stays. The scheme comes from cinder.css, injected before this.
// Per site: REMAP[host] = when the site is in dark mode, and the selector to write to.
const REMAP = {
  // under github.css: its fixed list wins (more specific selector), this catches the
  // rest, such as the older --color-* names signed-in pages still use, and inner
  // elements that carry their own theme
  "github.com": {
    when: () => true,
    selector: "html:root[data-color-mode], html:root [data-color-mode]",
    read: () => document.documentElement,
  },
  "www.youtube.com": {
    when: () => document.documentElement.hasAttribute("dark"),
    selector: "html:root[dark][dark], html:root[dark] [dark][dark]",
    read: () => document.querySelector("ytd-app") || document.documentElement,
  },
};

(() => {
  const site = REMAP[location.host];
  if (!site) return;
  const style = document.createElement("style");
  style.id = "cinder-remap";
  let done = false;

  function parse(v) {
    const ctx = parse.ctx || (parse.ctx = new OffscreenCanvas(1, 1).getContext("2d"));
    if (!/^(#|rgb|hsl)/.test(v)) return null;
    ctx.fillStyle = "#010203"; ctx.fillStyle = v;
    const s = ctx.fillStyle;
    if (s === "#010203" && v !== "#010203") return null;
    let m = s.match(/^#(..)(..)(..)$/);
    if (m) return [parseInt(m[1], 16), parseInt(m[2], 16), parseInt(m[3], 16), 1];
    m = s.match(/^rgba\((\d+), (\d+), (\d+), ([\d.]+)\)$/);
    return m ? [+m[1], +m[2], +m[3], +m[4]] : null;
  }
  const mix = (name, a) => a >= 0.995 ? `var(--cinder-${name})`
    : `color-mix(in srgb, var(--cinder-${name}) ${Math.round(a * 100)}%, transparent)`;

  function target([r, g, b, a]) {
    const max = Math.max(r, g, b), min = Math.min(r, g, b);
    if (b > 180 && b - r > 60) return mix("accent", a);       // blues
    const greyish = max - min < 14 || (b >= r && b >= g && max - min < 26);  // incl. blue-greys
    if (!greyish && b - r > 20 && b >= g && max < 120) return mix("accentDim", a);  // dark navy
    if (!greyish) return null;                                // other colours stay
    if (a < 0.995) return max > 200 ? mix("text", a) : null;  // white washes; black ones stay
    if (max < 24) return mix("bg", 1);
    if (max < 36) return mix("surface", 1);
    if (max < 48) return mix("overlay", 1);
    if (max < 80) return mix("bar", 1);
    if (max < 140) return mix("textMute", 1);
    if (max < 200) return mix("textDim", 1);
    return mix("text", 1);
  }

  function build() {
    if (!site.when()) { style.textContent = ""; return; }
    style.disabled = true;                                    // read the site's own values
    const cs = getComputedStyle(site.read());
    const out = [];
    for (let i = 0; i < cs.length; i++) {
      const n = cs[i];
      if (!n.startsWith("--") || n.startsWith("--cinder-")) continue;
      const v = cs.getPropertyValue(n).trim();
      if (v.length > 40) continue;
      const c = parse(v);
      const t = c && target(c);
      if (t) out.push(`  ${n}: ${t};`);
    }
    style.textContent = `${site.selector} {\n${out.join("\n")}\n}`;
    style.disabled = false;
    if (!style.isConnected) document.documentElement.append(style);
    done = out.length > 50;
  }

  // the site's styles arrive over the first seconds; rebuild until they're in, and
  // again whenever the dark mode switches
  let tries = 0;
  const tick = () => { build(); if (!done && ++tries < 20) setTimeout(tick, 500); };
  tick();
  new MutationObserver(() => { tries = 0; done = false; tick(); })
    .observe(document.documentElement, { attributes: true, attributeFilter: ["dark"] });
})();
