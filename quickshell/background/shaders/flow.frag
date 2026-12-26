#version 440
// Flowing background: domain-warped fbm noise (the wave field behind React
// Bits' "Dither", without its pixelation / ordered dither), laid out in
// physical millimetres so it continues seamlessly across monitors.
// Colours: four sky colours (c0 darkest .. c3 brightest) from the time of day.
// A one-shade grain hides gradient banding.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;        // seconds, shared by every monitor
    float calib;       // 1 = calibration pattern
    float fade;        // 0..1 overall brightness (fullscreen fade)
    vec2 originMm;     // this monitor's top-left in the shared canvas (mm)
    vec2 sizeMm;       // this monitor's physical size (mm)
    vec2 canvasMm;     // whole canvas size (mm)
    float scaleMm;     // mm per noise unit (bigger = larger waves)
    float energy;      // audio / activity boost 0..1
    vec4 c0;
    vec4 c1;
    vec4 c2;
    vec4 c3;
    vec4 accent;       // calibration line colour
};

// ---------------------------------------------------------------- noise
vec2 hash2(vec2 p) {
    p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
    return -1.0 + 2.0 * fract(sin(p) * 43758.5453123);
}

float noise(vec2 p) {                       // gradient noise, -1..1
    vec2 i = floor(p), f = fract(p);
    vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    float a = dot(hash2(i + vec2(0, 0)), f - vec2(0, 0));
    float b = dot(hash2(i + vec2(1, 0)), f - vec2(1, 0));
    float c = dot(hash2(i + vec2(0, 1)), f - vec2(0, 1));
    float d = dot(hash2(i + vec2(1, 1)), f - vec2(1, 1));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
    const mat2 rot = mat2(0.8, -0.6, 0.6, 0.8);
    float v = 0.0, a = 0.5;
    for (int i = 0; i < 3; i++) {
        v += a * noise(p);
        p = rot * p * 2.03;
        a *= 0.5;
    }
    return v;                               // ~ -0.6..0.6
}

float grain(vec2 p) {
    return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// ---------------------------------------------------------------- colour
vec3 sky(float v) {                          // v 0..1 through c0..c3
    v = clamp(v, 0.0, 1.0);
    if (v < 0.45) return mix(c0.rgb, c1.rgb, smoothstep(0.0, 0.45, v));
    if (v < 0.78) return mix(c1.rgb, c2.rgb, smoothstep(0.45, 0.78, v));
    return mix(c2.rgb, c3.rgb, smoothstep(0.78, 1.0, v));
}

// ---------------------------------------------------------------- calibration
float lineAA(float d, float w) {              // d in mm, w in mm
    return 1.0 - smoothstep(w * 0.5, w * 0.5 + 0.35, abs(d));
}

vec3 calibration(vec2 mm) {
    vec3 col = vec3(0.07, 0.05, 0.04);
    vec2 g10 = mod(mm + 5.0, 10.0) - 5.0;
    vec2 g50 = mod(mm + 25.0, 50.0) - 25.0;
    float grid = max(lineAA(g10.x, 0.3), lineAA(g10.y, 0.3)) * 0.25;
    grid = max(grid, max(lineAA(g50.x, 0.8), lineAA(g50.y, 0.8)) * 0.6);
    // diagonals every 40 mm: the clearest check across the gap
    float d1 = mod(mm.x + mm.y + 20.0, 40.0) - 20.0;
    float d2 = mod(mm.x - mm.y + 20.0, 40.0) - 20.0;
    float diag = max(lineAA(d1 * 0.7071, 1.0), lineAA(d2 * 0.7071, 1.0));
    // circles around the canvas centre
    float r = length(mm - canvasMm * 0.5);
    float circ = lineAA(mod(r + 30.0, 60.0) - 30.0, 1.2);
    col = mix(col, vec3(0.45, 0.36, 0.30), grid);
    col = mix(col, accent.rgb, diag);
    col = mix(col, vec3(1.0, 0.85, 0.65), circ);
    return col;
}

void main() {
    vec2 mm = originMm + qt_TexCoord0 * sizeMm;

    vec3 col;
    if (calib > 0.5) {
        col = calibration(mm);
    } else {
        vec2 p = mm / scaleMm;
        float t = time * 0.035;
        vec2 q = vec2(fbm(p + vec2(0.0, 0.0) + t * 0.6),
                      fbm(p + vec2(5.2, 1.3) - t * 0.4));
        vec2 r = vec2(fbm(p + 1.6 * q + vec2(1.7, 9.2) + t * 0.9),
                      fbm(p + 1.6 * q + vec2(8.3, 2.8) - t * 0.7));
        float v = fbm(p + 1.4 * r);
        v = 0.5 + v * (1.0 + 0.35 * energy);      // spread to ~0..1
        v += 0.2 * length(q) - 0.06;              // soft highlights along the flow
        // sky gradient: a little brighter towards the top of the canvas
        float h = 1.0 - mm.y / canvasMm.y;
        v = v * 0.85 + h * 0.18;
        col = sky(v);
        // music: highlights glow a little brighter
        col *= 1.0 + 0.14 * energy * smoothstep(0.45, 0.95, v);
    }

    // one-shade grain against banding (in output pixels)
    col += (grain(gl_FragCoord.xy + fract(time) * 61.0) - 0.5) / 255.0 * 1.5;
    fragColor = vec4(col * fade, 1.0) * qt_Opacity;
}
