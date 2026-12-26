// Cinder's Code - OSS script, loaded before the workbench by bin/code-build's patched
// workbench.html. Keeps the injected styles live: when apply-theme rewrites
// scheme.css (a scheme switch) or workbench.css is edited, every open window picks it
// up within a few seconds, without a reload. (The colour theme itself is an extension,
// so a scheme switch reaches the editor colours on the next window reload.)
const files = ["scheme.css", "workbench.css"];
const last = {};

async function check() {
  for (const f of files) {
    try {
      const text = await (await fetch(`./cinder/${f}`, { cache: "no-store" })).text();
      if (last[f] !== undefined && last[f] !== text) {
        const link = document.querySelector(`link[href^="./cinder/${f}"]`);
        if (link) link.href = `./cinder/${f}?v=${Date.now()}`;
      }
      last[f] = text;
    } catch { /* the file is mid-write; next round */ }
  }
}
check();
setInterval(check, 3000);
