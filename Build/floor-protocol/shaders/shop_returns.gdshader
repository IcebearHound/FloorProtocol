shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// The post hall is a single skin; its back is also the room wall.
#include "res://shaders/shop_masonry.gdshaderinc"
