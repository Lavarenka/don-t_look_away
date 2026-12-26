shader_type canvas_item;
#define PRINT_SRGB
uniform bool linear_canvas = false;
#include "res://shaders/f2_print.gdshaderinc"
void fragment(){
	vec3 c=develop(UV);
	if (!linear_canvas) {
		c = pow(max(c,vec3(0.)),vec3(1./2.2));
	}
	COLOR = vec4(c,1.);
}
