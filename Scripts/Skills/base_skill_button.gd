extends TextureButton
class_name SkillNode

@onready var line_2d : Line2D = $Line2D
@onready var panel : Panel = $Panel
@onready var label : Label = $MarginContainer/Label
@onready var price_label : Label = $MarginContainer/Price

@export var skill_name: String
@export var is_active: bool


var max_level=3
var level: int=0:
	set(value):
		level=value
		update_label()
		line_2d.default_color = Color(0, 0.8, 0) if level>0 else Color(1, 1, 1)
		for child in get_children():
			if child is SkillNode:
				child.disabled = level < max_level

func _ready():
	update_label()
	if get_parent() is SkillNode:
		line_2d.top_level=false
		line_2d.z_index=0
		item_rect_changed.connect(update_line)
		get_parent().item_rect_changed.connect(update_line)
		update_line.call_deferred()

# Connector from this child skill up to its parent. Child buttons sit straight below their parent (anchors in
# skill_tree.tscn), so the line joins this button's top edge to the parent's bottom edge. The points are local
# to this button: moving the whole tree does not change them, only a resize/move of the two buttons does.
func update_line():
	line_2d.clear_points()
	line_2d.add_point(Vector2(size.x/2, 0))
	line_2d.add_point(Vector2(-position.x + get_parent().size.x/2, -position.y + get_parent().size.y))

func _on_gui_input(event):
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				print("[CLICK] peer ",multiplayer.get_unique_id()," ",skill_name," t=",Time.get_ticks_msec()," ms double_click=",event.double_click) # TEMP debug
				get_node("/root/World").request_buy.rpc_id(1, skill_name)
			MOUSE_BUTTON_RIGHT:
				get_node("/root/World").request_refund.rpc_id(1, skill_name)

# Display only: the host computes the real price in World.request_buy (same rule).
func next_price()->int:
	return level + (2 if get_parent() is SkillNode else 1)

func update_label():
	label.text = str(level) + "/" + str(max_level)
	price_label.text = (str(next_price()) + "●") if level < max_level else ""


func _on_toggled(button_pressed)->void:
	if not disabled:	
		panel.show_behind_parent=true
