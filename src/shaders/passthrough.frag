#version 440
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {mat4 layercake_matrix; float layercake_opacity;} ubuf;
void main() { fragColor = texture(source, v_uv) * ubuf.layercake_opacity; }
