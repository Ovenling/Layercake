#version 440
layout(location=0) in vec2 uv;
layout(location=0) out vec4 color;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform Params { vec4 params; };
vec3 encode(vec3 c) {
    return mix(1.055 * pow(max(c,vec3(0.0)), vec3(1.0/2.4)) - 0.055, c * 12.92, lessThanEqual(c,vec3(0.0031308)));
}
void main() {
    vec4 c = texture(source, uv);
    float a = c.a / params.x;
    color = vec4(encode(c.a > 0.0 ? c.rgb / c.a : vec3(0.0)) * a, a);
}
