shader_type spatial;
render_mode cull_back, diffuse_burley;
// Vân chiếu ba mặt trong không gian của cây (mái vòm, bướu, khối SDF không có UV).
#define TRI
#include "res://shaders/sea_coral.gdshaderinc"
