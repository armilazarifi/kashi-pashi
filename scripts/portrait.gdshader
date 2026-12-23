shader_type canvas_item;
// The supplied WebP has a white matte. Preserve the original RGB under it.
void fragment(){
	float white = min(COLOR.r,min(COLOR.g,COLOR.b));
	if (UV.x < 0.405 || UV.x > 0.54 || UV.y < 0.19 || UV.y > 0.26) {
		COLOR.a *= 1.0-smoothstep(0.92,0.987,white);
	}
}
