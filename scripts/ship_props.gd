class_name ShipProps
extends Resource
## Gói đồ vật trên tàu đã giảm lưới (tools/ship_assets.gd đóng gói từ Poly Haven, CC0): thùng, hòm, rương, xô, đèn, giỏ...
## parts: tên -> {v, n, uv, idx, size}. Mọi món dùng chung một bộ ảnh ghép 4 x 4 ô (assets/ship/props_*.jpg) nên gộp
## được vào một mesh, một lần vẽ.

@export var parts: Dictionary = {}
