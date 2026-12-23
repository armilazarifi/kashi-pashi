shader_type canvas_item;
void fragment() {
	COLOR.a *= smoothstep(0.0,0.055,UV.y) * smoothstep(0.0,0.055,1.0-UV.y);
}
