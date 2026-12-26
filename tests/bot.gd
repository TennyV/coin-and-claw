extends Node
## Automated playtest: godot --path . res://tests/bot.tscn -- [start_stage] [shot_dir]
## Kites, dodges and loots through the real game code, then prints the outcome.

var g
var start = 0
var dir = ""
var clock = 0.0
var last_stage = -1
var stage_at = 0.0
var shot = {}

func _ready() -> void:
	var a = OS.get_cmdline_user_args()
	if a.size() > 0: start = int(a[0])
	if a.size() > 1: dir = a[1]
	g = load("res://main.tscn").instantiate()
	add_child(g)
	g.bot_move = Vector2.ZERO
	g.sfx.muted = true
	await snap("title")
	g.new_run()
	if start > 0:
		g.weapon = g.make_weapon("once", 1)
		for id in ["steel", "tooth", "foot"]: g.trinkets[id] = 1
		g.start_stage(start)
		if a.size() > 2 and start == 3: g.boss["hp"] = 60.0 # quick look at the ending

func snap(id: String) -> void:
	if dir == "" or shot.has(id): return
	shot[id] = true
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir + "/" + id + ".png")

func _process(dt: float) -> void:
	if g == null or g.state == g.S.TITLE: return
	clock += dt
	if g.state == g.S.CARDS:
		snap("cards%d_%s" % [g.stage, g.cards_next])
		if g.input_lock <= 0.0: g.pick(0)
		return
	if g.state in [g.S.DEAD, g.S.WIN]:
		snap("end")
		print("RESULT ", "WIN" if g.state == g.S.WIN else "DEAD", " stage=", g.stage, " time=", int(g.run_time), " kills=", g.kills, " coins=", g.earned, " hp=", int(g.hp), " boss=", int(g.boss.get("hp", -1)))
		set_process(false)
		await get_tree().create_timer(2.0).timeout
		await snap("end_settled")
		get_tree().quit()
		return
	if g.stage != last_stage:
		print("stage ", g.stage, " at ", int(g.run_time), "s hp=", int(g.hp), " weapon=", g.weapon["id"], " trinkets=", g.trinkets)
		last_stage = g.stage
		stage_at = g.run_time
	if g.run_time - stage_at > 9.0: snap("stage%d" % g.stage)
	if not g.boss.is_empty() and g.run_time - stage_at > 3.0: snap("boss_" + g.boss["st"])
	if clock > 900.0:
		print("RESULT TIMEOUT stage=", g.stage)
		get_tree().quit()
	var v = Vector2.ZERO
	var goal = Vector2(640, 400)
	if g.gate_open: goal = g.GATE
	elif not g.boss.is_empty(): goal = g.boss["pos"] + (g.pos - g.boss["pos"]).normalized() * 130.0
	else:
		var near = INF
		for d in g.drops:
			if g.pos.distance_to(d["p"]) < near:
				near = g.pos.distance_to(d["p"])
				goal = d["p"]
		if near == INF and not g.foes.is_empty(): goal = g.foes[0]["p"]
	v = (goal - g.pos).limit_length(60.0) / 60.0
	for f in g.foes:
		var d: Vector2 = g.pos - f["p"]
		if d.length() < 75.0: v += d.normalized() * 1.3
	for s in g.shots:
		var d: Vector2 = g.pos - s["p"]
		if s["k"] != "bolt" and d.length() < 95.0: v += s["v"].normalized().orthogonal() * signf(s["v"].cross(d) + 0.01) * 1.5
	for h in g.hazards:
		var d: Vector2 = g.pos - h["p"] + Vector2(0.1, 0)
		if d.length() < h["r"] + 25.0:
			v += d.normalized() * 2.5
			if h["t"] < 0.2: g.bot_dash = true
	if g.boss.get("st", "") in ["leap", "zoom", "aim"]:
		v = (g.pos - g.boss.get("to", g.pos)).normalized() if g.boss["st"] == "leap" else g.boss["dir"].orthogonal()
		if g.boss["st"] != "aim" and randf() < 0.1: g.bot_dash = true
	g.bot_move = v.limit_length(1.0)
