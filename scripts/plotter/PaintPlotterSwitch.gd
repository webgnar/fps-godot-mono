extends InteractionComponent

## The two dials on the paint plotter's control box (PaintPlotter): "mode"
## (what it paints) and "speed" (time-lapse).

var plotter: Node
var kind := "mode"


func _on_ready() -> void:
	custom_interaction_distance = 6.0
	if plotter:
		interaction_text = plotter.text_for(kind)


func _on_hover_started() -> void:
	if plotter:
		interaction_text = plotter.text_for(kind)


func _on_interacted(_player: PlayerInteractionComponent) -> void:
	if not plotter or not plotter.is_complete():
		return
	match kind:
		"mode":
			plotter.cycle_mode()
		"speed":
			plotter.cycle_speed()
	interaction_text = plotter.text_for(kind)
