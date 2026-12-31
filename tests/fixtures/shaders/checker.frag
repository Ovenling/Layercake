#version 440

layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;

void main()
{
    vec2 cell = floor(v_uv * 10.0);
    float checker = mod(cell.x + cell.y, 2.0);
    fragColor = mix(vec4(0.086, 0.086, 0.161, 1.0), vec4(0.424, 0.361, 0.906, 1.0), checker);
}
