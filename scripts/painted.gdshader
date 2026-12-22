shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// Many copies of one model, each in its own colour (INSTANCE_CUSTOM = colour, UV2.x = how much of it goes here).
#define PAINT
#include "res://scripts/prop.gdshaderinc"
