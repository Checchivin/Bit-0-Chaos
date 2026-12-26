extends RefCounted
## Draw beneath hazards and the live ship. The replay never enters combat lists.
static func draw(canvas: Node2D, run: RunState, era: int, player_x: float, reduced: bool) -> void:
	var ghost := run.ghost
	var seconds := run.practice_seconds
	var x := roundf(ghost.position_at(seconds))
	var center := Vector2(x,352)
	var ink := Visuals.accent(era) if era<2 else Color("67f7ff")
	var overlap := absf(x-player_x)<22
	var pose := int(seconds*8)%Visuals.frame_count(era)
	var tint := Color(ink,0.16 if overlap else 0.55)
	for layer: int in Visuals.SHIP_DRAW_ORDER:
		var frames := Visuals.component(era,Visuals.SHIP_LAYERS[layer],ghost.levels[layer])
		canvas.draw_texture(frames.get_frame_texture("idle",pose),center-Vector2(16,16),tint)
	if not overlap:
		for side: int in [-1,1]:
			var edge := center+Vector2(14*side,8)
			canvas.draw_line(edge,edge-Vector2(0,6),ink)
			canvas.draw_line(edge,edge-Vector2(5*side,0),ink)
		if not reduced:
			var cues := ghost.recent_cues(seconds)
			if cues & RunState.Ghost.SHOT:
				canvas.draw_line(center-Vector2(0,14),center-Vector2(0,19),ink,2)
			if cues & RunState.Ghost.PULSE:
				canvas.draw_circle(center,16,ink,false,1)
	# Keep the label upright on the rotated rails, even when ships overlap.
	canvas.draw_set_transform(Vector2(x,377),-Rules.angle(run.rail))
	canvas.draw_rect(Rect2(-7,-5,14,10),Color("06091c"))
	PixelType.word(canvas,run.ghost_tag(),Vector2(-5,-4),1,ink)
	canvas.draw_set_transform(Vector2.ZERO)
