shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_back;

// Below the mirrored motorway even at its farthest bend. This entirely
// opaque depth stop never enters the water shader's submerged envelope.
void vertex() {
	VERTEX.y=-10.-.00134*dot(VERTEX.xz,VERTEX.xz);
	if (abs(CAMERA_POSITION_WORLD.y-MODEL_MATRIX[3].y)>8.) {
		VERTEX=vec3(0.);
	}
}

void fragment() {
	ALBEDO=vec3(.003,.008,.012);
}
