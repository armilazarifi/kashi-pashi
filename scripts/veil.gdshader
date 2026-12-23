shader_type canvas_item;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform bool teaching = false;
void fragment(){
	float focus = teaching ? smoothstep(0.57,0.63,UV.y) : 1.0;
	vec3 bg = textureLod(scene,SCREEN_UV,mix(0.45,2.25,focus)).rgb;
	COLOR = vec4(mix(bg,vec3(0.06,0.15,0.16),mix(0.08,0.30,focus)),COLOR.a);
}
