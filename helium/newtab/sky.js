// The desktop's flowing sky (quickshell/background/shaders/flow.frag) in WebGL,
// coloured by the same skyKeys blend for the sun's current elevation, so a new tab
// looks like the wallpaper behind it. Renders at half resolution; the browser stops
// the animation by itself while the tab is hidden.
"use strict";

const Sky = (() => {
  const C = window.CINDER;
  const rad = Math.PI / 180;

  function elevation(date) {               // same formula as quickshell/background/Sky.qml
    const { lat, lon } = C.location;
    const d = date.getTime() / 86400000 + 2440587.5 - 2451545.0;
    const g = (357.529 + 0.98560028 * d) * rad;
    const q = 280.459 + 0.98564736 * d;
    const L = (q + 1.915 * Math.sin(g) + 0.020 * Math.sin(2 * g)) * rad;
    const e = (23.439 - 0.00000036 * d) * rad;
    const ra = Math.atan2(Math.cos(e) * Math.sin(L), Math.cos(L));
    const dec = Math.asin(Math.sin(e) * Math.sin(L));
    const gmst = ((18.697374558 + 24.06570982441908 * d) % 24 + 24) % 24;
    const ha = (gmst * 15 + lon) * rad - ra;
    return Math.asin(Math.sin(lat * rad) * Math.sin(dec)
                     + Math.cos(lat * rad) * Math.cos(dec) * Math.cos(ha)) / rad;
  }

  // sunrise and sunset today: scan for the -0.833 degree crossing in 5 minute steps
  function events(date) {
    const d0 = new Date(date); d0.setHours(0, 0, 0, 0);
    const h0 = -0.833;
    let rise = null, set = null, prev = elevation(d0);
    for (let m = 5; m <= 1440; m += 5) {
      const t = new Date(d0.getTime() + m * 60000), e = elevation(t);
      if ((prev - h0) * (e - h0) < 0) {
        const at = new Date(t.getTime() - (1 - (h0 - prev) / (e - prev)) * 300000);
        if (e > prev) rise = rise || at; else set = at;
      }
      prev = e;
    }
    return { rise, set };
  }

  const hex = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16) / 255);

  function colours(elev) {
    const keys = C.skyKeys;
    if (!keys.length) return [C.colors.bg, C.colors.surface, C.colors.overlay, C.colors.bar].map(hex);
    let i = 0;
    while (i < keys.length - 1 && keys[i + 1].elev <= elev) i++;
    const a = keys[i], b = keys[Math.min(i + 1, keys.length - 1)];
    const span = b.elev - a.elev;
    let t = span > 0 ? Math.max(0, Math.min(1, (elev - a.elev) / span)) : 0;
    t = t * t * (3 - 2 * t);
    return ["c0", "c1", "c2", "c3"].map(k => {
      const x = hex(a[k]), y = hex(b[k]);
      return x.map((v, j) => v + (y[j] - v) * t);
    });
  }

  const frag = `
precision highp float;
uniform vec2 res;
uniform float time;
uniform float scaleMm;
uniform float mmPerPx;
uniform vec3 c0, c1, c2, c3;
vec2 hash2(vec2 p) {
  p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
  return -1.0 + 2.0 * fract(sin(p) * 43758.5453123);
}
float noise(vec2 p) {
  vec2 i = floor(p), f = fract(p);
  vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
  float a = dot(hash2(i), f);
  float b = dot(hash2(i + vec2(1, 0)), f - vec2(1, 0));
  float c = dot(hash2(i + vec2(0, 1)), f - vec2(0, 1));
  float d = dot(hash2(i + vec2(1, 1)), f - vec2(1, 1));
  return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}
float fbm(vec2 p) {
  mat2 rot = mat2(0.8, -0.6, 0.6, 0.8);
  float v = 0.0, a = 0.5;
  for (int i = 0; i < 3; i++) { v += a * noise(p); p = rot * p * 2.03; a *= 0.5; }
  return v;
}
vec3 sky(float v) {
  v = clamp(v, 0.0, 1.0);
  if (v < 0.45) return mix(c0, c1, smoothstep(0.0, 0.45, v));
  if (v < 0.78) return mix(c1, c2, smoothstep(0.45, 0.78, v));
  return mix(c2, c3, smoothstep(0.78, 1.0, v));
}
void main() {
  vec2 px = vec2(gl_FragCoord.x, res.y - gl_FragCoord.y);
  vec2 mm = px * mmPerPx;
  vec2 p = mm / scaleMm;
  float t = time * 0.035;
  vec2 q = vec2(fbm(p + t * 0.6), fbm(p + vec2(5.2, 1.3) - t * 0.4));
  vec2 r = vec2(fbm(p + 1.6 * q + vec2(1.7, 9.2) + t * 0.9),
                fbm(p + 1.6 * q + vec2(8.3, 2.8) - t * 0.7));
  float v = 0.5 + fbm(p + 1.4 * r);
  v += 0.2 * length(q) - 0.06;
  float h = 1.0 - px.y / res.y;
  v = v * 0.85 + h * 0.18;
  vec3 col = sky(v);
  col += (fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0 * 1.5;
  gl_FragColor = vec4(col, 1.0);
}`;

  function start(canvas) {
    const gl = canvas.getContext("webgl", { antialias: false, alpha: false });
    if (!gl) return;
    const sh = (type, src) => {
      const s = gl.createShader(type);
      gl.shaderSource(s, src); gl.compileShader(s);
      if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) console.error(gl.getShaderInfoLog(s));
      return s;
    };
    const prog = gl.createProgram();
    gl.attachShader(prog, sh(gl.VERTEX_SHADER,
      "attribute vec2 a; void main() { gl_Position = vec4(a, 0.0, 1.0); }"));
    gl.attachShader(prog, sh(gl.FRAGMENT_SHADER, frag));
    gl.linkProgram(prog);
    gl.useProgram(prog);
    gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
    gl.enableVertexAttribArray(0);
    gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);
    const u = n => gl.getUniformLocation(prog, n);

    const scale = 0.5;                       // soft shapes don't need full resolution
    function resize() {
      canvas.width = Math.max(1, Math.round(innerWidth * scale));
      canvas.height = Math.max(1, Math.round(innerHeight * scale));
      gl.viewport(0, 0, canvas.width, canvas.height);
      gl.uniform2f(u("res"), canvas.width, canvas.height);
      // 96 dpi CSS pixels are 0.2646 mm; the canvas pixel is 1/scale of one
      gl.uniform1f(u("mmPerPx"), 0.2646 / scale);
    }
    function paint() {
      colours(elevation(new Date())).forEach((c, i) => gl.uniform3fv(u("c" + i), c));
    }
    resize(); paint();
    gl.uniform1f(u("scaleMm"), C.waveScaleMm || 160);
    addEventListener("resize", resize);
    setInterval(paint, 60000);

    // start mid-flow, from the same wall clock every tab, so the sky doesn't jump
    // between tabs
    const frame = now => {
      gl.uniform1f(u("time"), (Date.now() / 1000) % 100000);
      gl.drawArrays(gl.TRIANGLES, 0, 3);
      requestAnimationFrame(frame);
    };
    requestAnimationFrame(frame);
  }

  return { start, elevation, events };
})();

Sky.start(document.getElementById("sky"));
