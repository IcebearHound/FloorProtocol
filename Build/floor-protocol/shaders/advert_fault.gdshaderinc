// Separate from the physical lamp: a dead shop circuit can still carry
// the second exposure. Neither a contact cut nor its release clears it.
uniform bool blackout = false;

float fault_time(float clock) {
	// Rock back and forth inside the exposed part of the shutter travel.
	return 1.18 + 0.77 * sin(clock * 1.37);
}

float residual_light(float clock) {
	float pulse = 0.86 + 0.10 * sin(clock * 2.13) + 0.04 * sin(clock * 7.7);
	return pulse * (OUTPUT_IS_SRGB ? 0.13 : 0.026);
}
