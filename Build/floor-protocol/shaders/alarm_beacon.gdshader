shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D lit_reference : source_color, filter_linear_mipmap, repeat_disable;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform bool base_surface = false;
varying float upward;

void vertex() {
    upward = NORMAL.y;
}

void fragment() {
    // Sample only the object interior: the photograph's white surround never
    // becomes geometry. Mirror the front around the real cylindrical shell.
    float front = 0.5 - 0.5 * cos(UV.x * 6.2831853);
    vec2 photo_uv = vec2(mix(0.34, 0.66, front), mix(0.215, 0.60, UV.y));
    // Cap triangles have radial UVs; use the photo's red crown instead of
    // projecting its front ribs into a pinwheel on the top of the model.
    if (!base_surface && upward > 0.5) photo_uv = vec2(0.50, 0.17);
    if (base_surface) {
        photo_uv = vec2(mix(0.30, 0.70, front), mix(0.705, 0.785, UV.y));
        ALBEDO = texture(lit_reference, photo_uv).rgb;
        ROUGHNESS = 0.47;
        METALLIC = 0.0;
    } else {
        vec3 lit = texture(lit_reference, photo_uv).rgb;
        // The supplied picture is ON. Reconstruct a dark red OFF surface,
        // suppressing the yellow hotspot instead of leaving it permanently lit.
        float detail = clamp(lit.r * 0.3 + lit.g * 0.7, 0.15, 1.0);
        vec3 dark_red = vec3(0.20, 0.004, 0.006) * (0.50 + detail * 0.50);
        ALBEDO = mix(dark_red, lit * 0.50, flash);
        EMISSION = lit * flash * 1.15;
        ROUGHNESS = 0.30;
        METALLIC = 0.0;
    }
}
