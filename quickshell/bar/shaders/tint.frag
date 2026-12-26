#version 440
// Duotone tint for app icons: luminance maps from `shadow` to `light`,
// mixed with the original colours by `amount`. Alpha is kept.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float amount;
    vec4 shadow;
    vec4 light;
};
layout(binding = 1) uniform sampler2D source;

void main() {
    vec4 c = texture(source, qt_TexCoord0);
    vec3 rgb = c.a > 0.0 ? c.rgb / c.a : vec3(0.0);        // un-premultiply
    float l = dot(rgb, vec3(0.299, 0.587, 0.114));
    l = smoothstep(0.05, 0.95, l);
    vec3 tinted = mix(shadow.rgb, light.rgb, l);
    vec3 outc = mix(rgb, tinted, amount);
    fragColor = vec4(outc * c.a, c.a) * qt_Opacity;
}
