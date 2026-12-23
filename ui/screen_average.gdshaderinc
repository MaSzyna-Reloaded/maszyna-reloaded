// The scene behind a HUD element, softened: the 4x4 pixel block around it averaged by four bilinear
// taps between pixels - what the screen's mip level 2 held. Read from the screen copy without
// mipmaps: a screen texture filtered with mipmaps had the canvas copy the whole screen and build its
// mipmaps every frame for a few small tiles, 1.6 ms of the iGPU on Wrzosy.
uniform sampler2D screen_texture : hint_screen_texture, filter_linear;

vec3 screen_average(vec2 uv, vec2 pixel) {
	return 0.25 * (texture(screen_texture, uv + pixel * vec2(-1.0, -1.0)).rgb
			+ texture(screen_texture, uv + pixel * vec2(1.0, -1.0)).rgb
			+ texture(screen_texture, uv + pixel * vec2(-1.0, 1.0)).rgb
			+ texture(screen_texture, uv + pixel * vec2(1.0, 1.0)).rgb);
}
