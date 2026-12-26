shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/f2_print.gdshaderinc"

void vertex(){
	// Кнопка прижимает верх листа. Свободные края выгибаются от сырости.
	VERTEX.z += .008*UV.y*UV.y + .025*pow(abs(UV.x-.5),2.)*UV.y;
	VERTEX.z += .0013*sin(UV.x*11.+serial)*UV.y;
}
void fragment(){
	vec3 print_color = develop(UV);
	ALBEDO = print_color*.70;
	ROUGHNESS = .72;
	SPECULAR = .07;
	EMISSION = print_color*.072;
}
