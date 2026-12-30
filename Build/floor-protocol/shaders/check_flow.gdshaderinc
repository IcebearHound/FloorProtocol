// The same trajectory drives both the visible column and its contacts
// with the ceiling and the floor. x = height in metres, y = speed in m/s.
vec2 rising_water(float cycle,float pace) {
	return vec2(.037+3.598*cycle*(.19+.81*cycle),3.598*(.19+1.62*cycle)*pace);
}

float residual_speed(float speed) {
	return .12*speed;
}
