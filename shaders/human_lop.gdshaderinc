// Lớp ngoài (vải, tóc, mũ) nhích về phía máy ảnh dọc theo tia nhìn: hình trên màn hình không đổi, nhưng lớp trong không lòi ra
// khi lưới đã rút bớt (LOD). lop = số lớp, tính từ da. Lượt đổ bóng của mặt trời (chiếu song song) thì để nguyên.
vec4 keo_lop(vec3 v, float lop, mat4 mv, mat4 pr) {
	vec4 p = mv * vec4(v, 1.0);
	if (pr[3][3] < 0.5 && lop > 0.0) {
		float d = max(length(p.xyz), 0.15);
		p.xyz *= 1.0 - lop * min(0.0008 + 0.0005 * d, 0.012) / d;
	}
	return pr * p;
}
