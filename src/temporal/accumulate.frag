#version 440
layout(location=0) in vec2 uv;
layout(location=0) out vec4 color;
layout(binding=0) uniform sampler2D source;
vec3 linearize(vec3 c) {
    return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThanEqual(c, vec3(0.04045)));
}
void main() {
    vec4 c = texture(source, uv);
    color = vec4(linearize(c.a > 0.0 ? c.rgb / c.a : vec3(0.0)) * c.a, c.a);
}
