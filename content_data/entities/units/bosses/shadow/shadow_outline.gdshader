shader_type canvas_item;
render_mode unshaded;

// 影子 Boss 专用描边 shader：沿用原版 outline.gdshader 的描边算法，
// 但把「本体压暗/半透明」作为独立参数只作用在本体上，
// 进化的外描边保持原版颜色与不透明度（不被 Sprite.modulate 一起压暗）。

uniform float width : hint_range(0.0, 16.0) = 3.0;
uniform float alpha : hint_range(0.0, 1.0) = 1.0;
uniform float desaturation : hint_range(0.0, 1.0) = 0.0;
uniform vec2 texture_size = vec2(0.0, 0.0);
uniform vec4 body_tint : hint_color = vec4(1.0, 1.0, 1.0, 1.0);

// uniform arrays are not supported in Godot 3. Shader needs to be adapted for additional outlines
uniform vec4 outline_color_0 : hint_color = vec4(0.0);
uniform vec4 outline_color_1 : hint_color = vec4(0.0);
uniform vec4 outline_color_2 : hint_color = vec4(0.0);
uniform vec4 outline_color_3 : hint_color = vec4(0.0);


float get_neighboring_alpha(sampler2D texture, vec2 uv, vec2 size) {
    vec4 sprite_color = texture(texture, uv);
    float a = sprite_color.a;
	a += texture(texture, uv + vec2(0, size.y)).a;
	a += texture(texture, uv + vec2(size.x, 0)).a;
	a += texture(texture, uv + vec2(0, -size.y)).a;
	a += texture(texture, uv + vec2(-size.x, size.y)).a;
	a += texture(texture, uv + vec2(-size.x, size.y * 0.5)).a;
    a += texture(texture, uv + vec2(-size.x * 0.5, size.y)).a;
	a += texture(texture, uv + vec2(size.x * 0.5, size.y)).a;
	a += texture(texture, uv + vec2(-size.x, -size.y)).a;
	a += texture(texture, uv + vec2(-size.x, -size.y * 0.5)).a;
    a += texture(texture, uv + vec2(-size.x * 0.5, -size.y)).a;
	a += texture(texture, uv + vec2(size.x, -size.y)).a;
	a += texture(texture, uv + vec2(size.x, -size.y * 0.5)).a;
    a += texture(texture, uv + vec2(size.x * 0.5, -size.y)).a;
    a = clamp(a, 0.0, 1.0);
    return a;
}


float get_outline_alpha(int outline_number, sampler2D texture, vec2 uv) {
    vec2 size = vec2(width * float(outline_number)) / texture_size;
    return get_neighboring_alpha(texture, uv, size);
}

void fragment()
{
    vec4 sprite_color = texture(TEXTURE, UV);
    // coverage 只跟踪原始贴图的轮廓覆盖，用于多层描边之间的原版式混合；
    // 本体 alpha 被 body_tint.a 压暗（半透明）不会参与描边颜色的混合权重，避免描边被冲淡。
    float coverage = sprite_color.a;
    COLOR = vec4(sprite_color.rgb * body_tint.rgb, sprite_color.a * body_tint.a);
    if (outline_color_0.a > 0.0) {
        float a = get_outline_alpha(1, TEXTURE, UV);
        if (a > 0.0) {
            COLOR.rgb = mix(outline_color_0.rgb, COLOR.rgb, coverage);
            coverage = a;
            if (sprite_color.a < 0.999) {
                COLOR.a = a;
            }
        }
    }
    if (outline_color_1.a > 0.0) {
        float a = get_outline_alpha(2, TEXTURE, UV);
        if (a > 0.0) {
            COLOR.rgb = mix(outline_color_1.rgb, COLOR.rgb, coverage);
            coverage = a;
            if (sprite_color.a < 0.999) {
                COLOR.a = a;
            }
        }
    }
    if (outline_color_2.a > 0.0) {
        float a = get_outline_alpha(3, TEXTURE, UV);
        if (a > 0.0) {
            COLOR.rgb = mix(outline_color_2.rgb, COLOR.rgb, coverage);
            coverage = a;
            if (sprite_color.a < 0.999) {
                COLOR.a = a;
            }
        }
    }
    if (outline_color_3.a > 0.0) {
        float a = get_outline_alpha(4, TEXTURE, UV);
        if (a > 0.0) {
            COLOR.rgb = mix(outline_color_3.rgb, COLOR.rgb, coverage);
            coverage = a;
            if (sprite_color.a < 0.999) {
                COLOR.a = a;
            }
        }
    }

	float grayscale = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	COLOR.rgb = mix(COLOR.rgb, vec3(grayscale), desaturation);

	COLOR.a *= alpha;
}
