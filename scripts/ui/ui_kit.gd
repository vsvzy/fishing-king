class_name UIKit
extends RefCounted
## 코드로 UI를 만들 때 쓰는 작은 헬퍼 모음.

const BG := Color(0.07, 0.1, 0.14, 0.92)
const BG_LIGHT := Color(0.14, 0.19, 0.25, 0.95)
const ACCENT := Color(0.35, 0.75, 0.95)
const GOOD := Color(0.45, 0.9, 0.5)
const BAD := Color(1.0, 0.4, 0.35)
const GOLD := Color(1.0, 0.82, 0.3)
const MUTED := Color(0.65, 0.7, 0.75)


static func make_theme() -> Theme:
	var t := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Malgun Gothic", "맑은 고딕", "Apple SD Gothic Neo", "Noto Sans CJK KR", "NanumGothic", "sans-serif"])
	t.default_font = font
	t.default_font_size = 18
	t.set_stylebox("panel", "PanelContainer", box(BG, 10, 14))
	t.set_stylebox("panel", "Panel", box(BG, 10, 0))
	t.set_stylebox("normal", "Button", box(BG_LIGHT, 6, 8))
	t.set_stylebox("hover", "Button", box(Color(0.22, 0.32, 0.42), 6, 8))
	t.set_stylebox("pressed", "Button", box(Color(0.15, 0.45, 0.6), 6, 8))
	t.set_stylebox("disabled", "Button", box(Color(0.12, 0.13, 0.15, 0.9), 6, 8))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.47, 0.5))
	t.set_stylebox("background", "ProgressBar", box(Color(0.05, 0.06, 0.08, 0.9), 5, 0))
	t.set_stylebox("fill", "ProgressBar", box(ACCENT, 5, 0))
	t.set_constant("separation", "VBoxContainer", 8)
	t.set_constant("separation", "HBoxContainer", 8)
	t.set_stylebox("panel", "TabContainer", box(BG_LIGHT, 6, 10))
	return t


static func box(color: Color, radius: int, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s


static func label(text: String, size: int = 18, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 4)
	return l


static func button(text: String, callback: Callable, min_w: int = 0) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	if min_w > 0:
		b.custom_minimum_size.x = min_w
	b.pressed.connect(Sfx.play.bind("click"))
	b.pressed.connect(callback)
	return b


static func bar(fill: Color, height: int = 22) -> ProgressBar:
	var p := ProgressBar.new()
	p.min_value = 0.0
	p.max_value = 1.0
	p.show_percentage = false
	p.custom_minimum_size.y = height
	p.add_theme_stylebox_override("fill", box(fill, 5, 0))
	return p


static func set_bar_color(p: ProgressBar, c: Color) -> void:
	var s: StyleBoxFlat = p.get_theme_stylebox("fill")
	s.bg_color = c


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


static func scroll_list() -> Array:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(vb)
	return [sc, vb]


static func money(v: int) -> String:
	return GameState.format_money(v) + "원"


## 한 줄 아이템 행: 색 표시 + 텍스트 + 오른쪽 버튼들
static func row(color: Color, title: String, subtitle: String, buttons: Array) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", box(BG_LIGHT, 6, 8))
	var hb := HBoxContainer.new()
	pc.add_child(hb)
	var swatch := ColorRect.new()
	swatch.color = color
	swatch.custom_minimum_size = Vector2(10, 40)
	hb.add_child(swatch)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vb)
	var t := label(title, 18)
	vb.add_child(t)
	if subtitle != "":
		var s := label(subtitle, 14, MUTED)
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s.custom_minimum_size.x = 320   # 자동 줄바꿈 라벨은 폭이 없으면 높이가 폭주한다
		vb.add_child(s)
	for b in buttons:
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(b)
	return pc
