extends Node2D
## Coin & Claw: earn each gate's toll in coins, collect loot, then face the giant kitten.

const D = preload("res://data.gd")
const Art = preload("res://art.gd")
const Sfx = preload("res://sfx.gd")

const W = 1280.0
const H = 720.0
const ARENA = Rect2(40, 100, 1200, 580)
const GATE = Vector2(640, 128)
const BOSS_HP = 3800.0
const SAVE = "user://best.cfg"

enum S { TITLE, PLAY, CARDS, DEAD, WIN }

var state = S.TITLE
var paused = false
var sfx: Node
var t = 0.6            # animation clock
var run_time = 0.0
var best = 0.0
var input_lock = 0.0   # stops held keys from skipping a screen

# player
var pos = Vector2(640, 420)
var hp = 100.0
var max_hp = 100.0
var face = 1.0
var walk = 0.0
var iframes = 0.0
var dash_t = 0.0
var dash_cd = 0.0
var dash_dir = Vector2.RIGHT
var stored = 0         # Tireless Blade: stored exhaustion
var last_move = Vector2.RIGHT
var weapon = {}
var trinkets = {}
var atk_cd = 0.0
var swing_t = 0.0
var swing_a = 0.0
var swing_side = 1.0
var hat_cd = 0.0
var boss_hits = 0

# world
var stage = 0
var coins = 0
var earned = 0
var kills = 0
var gate_open = false
var spawn_t = 0.0
var weapon_pity = 0
var foes = []
var drops = []
var shots = []
var hazards = []
var parts = []
var floats = []
var deco = []
var boss = {}
var banner = ""
var banner_sub = ""
var banner_t = 0.0
var shake = 0.0
var off = Vector2.ZERO

# cards
var cards = []
var cards_title = ""
var cards_next = false

# touch
var touch_id = -1
var touch_from = Vector2.ZERO
var touch_vec = Vector2.ZERO
var seen_touch = false

# lets the automated playtest drive the hero
var bot_move = null
var bot_dash = false

func _ready() -> void:
	randomize()
	sfx = Sfx.new()
	add_child(sfx)
	var cfg = ConfigFile.new()
	if cfg.load(SAVE) == OK:
		best = cfg.get_value("run", "best", 0.0)
	_make_deco()

func new_run() -> void:
	hp = 100.0
	max_hp = 100.0
	weapon = make_weapon("sword", 0)
	trinkets = {}
	stored = 0
	coins = 0
	earned = 0
	kills = 0
	run_time = 0.0
	weapon_pity = 0
	boss_hits = 0
	start_stage(0)

func start_stage(n: int) -> void:
	stage = n
	state = S.PLAY
	gate_open = false
	pos = Vector2(640, 480)
	foes.clear()
	drops.clear()
	shots.clear()
	hazards.clear()
	parts.clear()
	floats.clear()
	boss = {}
	spawn_t = 1.2
	iframes = 1.0
	dash_t = 0.0
	dash_cd = 0.0
	_make_deco()
	var st = D.STAGES[n]
	show_banner(st["name"], st["line"])
	if n == 3:
		boss = {"pos": Vector2(640, 270), "hp": BOSS_HP, "st": "intro", "t": 2.6, "from": Vector2.ZERO, "to": Vector2.ZERO,
			"n": 0, "z": 0.0, "flash": 0.0, "touch": 0.0, "last": "", "dir": Vector2.ZERO, "phase": 1}
		sfx.play("meow")

func show_banner(a: String, b: String) -> void:
	banner = a
	banner_sub = b
	banner_t = 3.2

func _make_deco() -> void:
	deco.clear()
	for i in 46:
		deco.append([Vector2(randf_range(60, 1175), randf_range(130, 640)), randf_range(5, 20), randi() % 3])

func has(id: String) -> int:
	return trinkets.get(id, 0)

func make_weapon(id: String, rar: int) -> Dictionary:
	return {"id": id, "rar": rar, "dmg": D.WEAPONS[id]["dmg"] * D.RARITY[rar]["mult"]}

func roll_weapon() -> Dictionary:
	var ids = []
	for k in D.WEAPONS:
		if D.WEAPONS[k]["drop"] and k != weapon["id"]:
			ids.append(k)
	var r = randf() - stage * 0.08
	return make_weapon(ids.pick_random(), 2 if r < 0.08 else (1 if r < 0.42 else 0))

# ---------------------------------------------------------------- input

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		seen_touch = true
		if e.pressed:
			if touch_id == -1:
				touch_id = e.index
				touch_from = e.position
				touch_vec = Vector2.ZERO
			elif state == S.PLAY:
				try_dash()
		elif e.index == touch_id:
			touch_id = -1
			touch_vec = Vector2.ZERO
	elif e is InputEventScreenDrag and e.index == touch_id:
		touch_vec = ((e.position - touch_from) / 60.0).limit_length(1.0)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if state == S.PLAY:
			if paused:
				paused = false
			elif e.device != InputEvent.DEVICE_ID_EMULATION:
				try_dash()
		elif state == S.CARDS:
			for i in cards.size():
				if card_rect(i).has_point(e.position):
					pick(i)
					return
		else:
			advance_screen()
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_M:
				sfx.muted = not sfx.muted
			KEY_P, KEY_ESCAPE:
				if state == S.PLAY:
					paused = not paused
			KEY_1, KEY_2, KEY_3:
				if state == S.CARDS:
					pick(e.physical_keycode - KEY_1)
			KEY_SPACE, KEY_SHIFT, KEY_ENTER:
				if state == S.PLAY:
					try_dash()
				elif state != S.CARDS:
					advance_screen()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == S.PLAY and bot_move == null:
		paused = true

func advance_screen() -> void:
	if input_lock <= 0.0:
		new_run()

func move_input() -> Vector2:
	if bot_move != null:
		return bot_move
	var v = Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT): v.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): v.x += 1
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): v.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): v.y += 1
	return v.normalized() if v != Vector2.ZERO else touch_vec

func try_dash() -> void:
	if dash_cd > 0.0 or paused or state != S.PLAY:
		return
	dash_dir = last_move.normalized()
	dash_t = 0.17
	iframes = maxf(iframes, 0.28)
	dash_cd = 1.0
	if weapon["id"] == "tireless":
		dash_cd = 0.25
		stored = mini(stored + 1, 6)
	sfx.play("dash")

# ---------------------------------------------------------------- update

func _process(delta: float) -> void:
	var dt = minf(delta, 0.05)
	t += dt
	input_lock = maxf(0.0, input_lock - dt)
	if state == S.PLAY and not paused:
		update_play(dt)
	elif state == S.WIN:
		update_fx(dt)
		boss["pos"] = boss["pos"].lerp(Vector2(640, 280), 1.0 - exp(-3.0 * dt))
		pos = pos.lerp(Vector2(480, 350), 1.0 - exp(-3.0 * dt))
	queue_redraw()

func update_play(dt: float) -> void:
	run_time += dt
	banner_t = maxf(0.0, banner_t - dt)
	update_player(dt)
	update_spawns(dt)
	update_foes(dt)
	if not boss.is_empty():
		update_boss(dt)
	update_shots(dt)
	update_hazards(dt)
	update_fx(dt)
	if state == S.PLAY:
		update_drops(dt)
	if state == S.PLAY and gate_open and pos.distance_to(GATE) < 46:
		enter_gate()

func update_player(dt: float) -> void:
	iframes = maxf(0.0, iframes - dt)
	dash_cd = maxf(0.0, dash_cd - dt)
	atk_cd -= dt
	swing_t = maxf(0.0, swing_t - dt)
	var mv = move_input()
	if mv.length() > 0.15:
		last_move = mv
		walk += dt * 13.0
		if absf(mv.x) > 0.1:
			face = signf(mv.x)
	if bot_dash:
		bot_dash = false
		try_dash()
	if dash_t > 0.0:
		dash_t -= dt
		pos += dash_dir * 820.0 * dt
		parts.append({"p": pos, "v": Vector2.ZERO, "l": 0.25, "c": Color(0.6, 0.8, 1.0, 0.5), "s": 11.0})
	else:
		pos += mv * 235.0 * (1.0 + 0.1 * has("star")) * dt
	pos = pos.clamp(ARENA.position + Vector2(16, 16), ARENA.end - Vector2(16, 20))

	var target = nearest_target()
	if target != Vector2.INF:
		var w = D.WEAPONS[weapon["id"]]
		var reach: float = w["range"] * (1.0 + 0.15 * has("hand"))
		if atk_cd <= 0.0 and target_gap() < reach:
			swing(target, reach, w)
		if has("hat"):
			hat_cd -= dt
			if hat_cd <= 0.0:
				hat_cd = 1.6 / has("hat")
				shots.append({"p": pos, "v": (target - pos).normalized() * 520.0, "r": 7.0, "dmg": 16.0, "k": "bolt", "l": 2.0})

func nearest_target() -> Vector2:
	var out = Vector2.INF
	var d = INF
	for f in foes:
		var g: float = pos.distance_to(f["p"]) - f["r"]
		if g < d:
			d = g
			out = f["p"]
	if boss_hittable() and pos.distance_to(boss["pos"]) - 75.0 < d:
		out = boss["pos"]
	return out

func target_gap() -> float:
	var d = INF
	for f in foes:
		d = minf(d, pos.distance_to(f["p"]) - f["r"])
	if boss_hittable():
		d = minf(d, pos.distance_to(boss["pos"]) - 75.0)
	return d

func boss_hittable() -> bool:
	return not boss.is_empty() and boss["z"] < 30.0 and boss["st"] not in ["intro", "asleep"]

func swing(target: Vector2, reach: float, w: Dictionary) -> void:
	atk_cd = w["cd"]
	swing_t = 0.16
	swing_a = (target - pos).angle()
	swing_side = -swing_side
	face = 1.0 if target.x >= pos.x else -1.0
	sfx.play("swing")
	for f in foes.duplicate():
		var to: Vector2 = f["p"] - pos
		if to.length() - f["r"] < reach and absf(angle_difference(to.angle(), swing_a)) < w["arc"]:
			f["kb"] = to.normalized() * w["knock"]
			hit_foe(f, roll_damage())
	if boss_hittable() and pos.distance_to(boss["pos"]) - 75.0 < reach:
		hit_boss(roll_damage())

func roll_damage() -> Array:
	var base: float = weapon["dmg"] * (1.0 + 0.18 * has("steel"))
	var dmg = base * randf_range(0.85, 1.15)
	var big = false
	if weapon["id"] == "once":
		while randf() < 0.35:
			dmg += base
			big = true
	if randf() < 0.05 + 0.12 * has("foot"):
		dmg *= 2.0
		big = true
	return [dmg, big]

func hit_foe(f: Dictionary, roll: Array, burn = true) -> void:
	if f["hp"] <= 0.0:
		return
	f["hp"] -= roll[0]
	f["flash"] = 0.1
	if burn and has("lava"):
		f["burn"] = 2.0
	add_float(f["p"] + Vector2(0, -24), str(int(roll[0])), Color("ffd24a") if roll[1] else Color.WHITE, 26 if roll[1] else 18)
	burst(f["p"], f["col"], 4)
	sfx.play("hit")
	if f["hp"] <= 0.0:
		kill_foe(f)

func kill_foe(f: Dictionary) -> void:
	foes.erase(f)
	kills += 1
	weapon_pity += 1
	burst(f["p"], f["col"], 14)
	if has("tooth"):
		hp = minf(max_hp, hp + has("tooth"))
	drop_coins(f["p"], f["coins"])
	var r = randf()
	if weapon_pity >= 14 or r < 0.035:
		weapon_pity = 0
		add_drop(f["p"], "weapon", roll_weapon())
	elif r < 0.095:
		add_drop(f["p"], "trinket", D.TRINKETS.keys().pick_random())
	elif r < 0.17:
		add_drop(f["p"], "potion", null)

func drop_coins(at: Vector2, n: int) -> void:
	for i in n:
		add_drop(at, "coin", null)
	if randf() < 0.3 * has("crown"):
		add_drop(at, "coin", null)

func add_drop(at: Vector2, kind: String, val) -> void:
	drops.append({"p": at.clamp(ARENA.position + Vector2(30, 60), ARENA.end - Vector2(30, 30)), "v": Vector2.from_angle(randf() * TAU) * randf_range(60, 190), "k": kind, "val": val, "age": 0.0})

func update_drops(dt: float) -> void:
	var reach = 85.0 * (1.0 + 0.6 * has("rocks"))
	for d in drops.duplicate():
		d["age"] += dt
		d["p"] = (d["p"] + d["v"] * dt).clamp(ARENA.position + Vector2(14, 14), ARENA.end - Vector2(14, 14))
		d["v"] = d["v"].move_toward(Vector2.ZERO, 420.0 * dt)
		if d["age"] < 0.35:
			continue
		var gap: float = pos.distance_to(d["p"])
		if d["k"] == "potion" and hp >= max_hp:
			continue
		if gap < reach and d["k"] in ["coin", "potion"]:
			d["p"] = d["p"].move_toward(pos, 460.0 * dt)
		if gap < 26.0:
			drops.erase(d)
			collect(d)
			if state != S.PLAY:
				return

func collect(d: Dictionary) -> void:
	match d["k"]:
		"coin":
			coins += 1
			earned += 1
			sfx.play("coin")
			if stage < 3 and not gate_open and coins >= D.STAGES[stage]["goal"]:
				gate_open = true
				show_banner("The gate is open", "Pay the toll, or stay and farm loot.")
				sfx.play("gate")
		"potion":
			hp = minf(max_hp, hp + 25.0)
			add_float(pos + Vector2(0, -34), "+25", Color("7dea8b"), 24)
			sfx.play("loot")
		"trinket":
			gain_trinket(d["val"])
		"weapon":
			sfx.play("loot")
			open_cards("You found a weapon", [weapon_card(d["val"]), {"kind": "sell", "title": "Sell it", "sub": "Keep " + D.WEAPONS[weapon["id"]]["name"], "text": "+8 coins", "col": Color("ffd24a")}], false)

func gain_trinket(id: String) -> void:
	trinkets[id] = has(id) + 1
	add_float(pos + Vector2(0, -44), D.TRINKETS[id]["name"], Color("ffb6e6"), 24, 2.2)
	add_float(pos + Vector2(0, -18), D.TRINKETS[id]["perk"], Color.WHITE, 17, 2.2)
	sfx.play("loot")

func update_spawns(dt: float) -> void:
	var st = D.STAGES[stage]
	if st["foes"].is_empty():
		return
	spawn_t -= dt
	if spawn_t > 0.0 or foes.size() >= st["cap"]:
		return
	spawn_t = st["every"] * randf_range(0.7, 1.3) * (0.75 if weapon["id"] == "malice" else 1.0)
	var side = randi() % 3
	var at = Vector2(randf_range(80, 1200), 660)
	if side == 0: at = Vector2(60, randf_range(160, 640))
	elif side == 1: at = Vector2(1220, randf_range(160, 640))
	spawn_foe(st["foes"].pick_random(), at)

func spawn_foe(kind: String, at: Vector2) -> void:
	var k = D.FOES[kind]
	foes.append({"k": kind, "p": at, "hp": k["hp"], "max": k["hp"], "speed": k["speed"] * randf_range(0.9, 1.1), "dmg": k["dmg"], "r": k["r"],
		"coins": k["coins"], "col": k["col"], "ai": k["ai"], "kb": Vector2.ZERO, "flash": 0.0, "burn": 0.0, "tick": 0.0,
		"cd": randf_range(1.0, 2.5), "wind": 0.0, "rush": 0.0, "dir": Vector2.ZERO, "seed": randf() * 10.0, "born": 0.45})

func update_foes(dt: float) -> void:
	for f in foes.duplicate():
		f["flash"] = maxf(0.0, f["flash"] - dt)
		if f["born"] > 0.0:
			f["born"] -= dt
			continue
		if f["burn"] > 0.0:
			f["burn"] -= dt
			f["tick"] -= dt
			if f["tick"] <= 0.0:
				f["tick"] = 0.5
				hit_foe(f, [4.0 * has("lava"), false], false)
				if f["hp"] <= 0.0:
					continue
		var to: Vector2 = pos - f["p"]
		var dir = to.normalized()
		var v = dir * f["speed"]
		f["cd"] -= dt
		match f["ai"]:
			"flutter":
				v = v.rotated(sin(t * 4.0 + f["seed"]) * 0.9)
			"shoot":
				if to.length() < 240.0:
					v = -dir.rotated(0.9) * f["speed"] * 0.7
				if f["cd"] <= 0.0 and to.length() < 520.0:
					f["cd"] = randf_range(2.0, 3.0)
					shots.append({"p": f["p"], "v": dir * 255.0, "r": 8.0, "dmg": f["dmg"], "k": "fire" if f["k"] == "imp" else "arrow", "l": 4.0})
			"charge":
				if f["rush"] > 0.0:
					f["rush"] -= dt
					v = f["dir"] * 430.0
				elif f["wind"] > 0.0:
					f["wind"] -= dt
					v = Vector2.ZERO
					if f["wind"] <= 0.0:
						f["rush"] = 0.5
						f["dir"] = dir
				elif f["cd"] <= 0.0 and to.length() < 330.0:
					f["cd"] = 3.2
					f["wind"] = 0.6
		for o in foes:
			if o != f:
				var gap: Vector2 = f["p"] - o["p"]
				var want: float = f["r"] + o["r"]
				if gap.length_squared() < want * want and gap != Vector2.ZERO:
					v += gap.normalized() * 60.0
		f["p"] = (f["p"] + (v + f["kb"]) * dt).clamp(ARENA.position + Vector2(18, 18), ARENA.end - Vector2(18, 18))
		f["kb"] = f["kb"].move_toward(Vector2.ZERO, 900.0 * dt)
		if to.length() < f["r"] + 13.0:
			hurt(f["dmg"])
			if state != S.PLAY:
				return

func hurt(d: float) -> void:
	if iframes > 0.0 or state != S.PLAY:
		return
	hp -= d
	iframes = 0.7
	shake = 9.0
	add_float(pos + Vector2(0, -30), "-" + str(int(d)), Color("ff6a5a"), 24)
	sfx.play("hurt")
	if hp <= 0.0:
		hp = 0.0
		state = S.DEAD
		input_lock = 0.9
		burst(pos, Color("ff6a5a"), 30)

func update_shots(dt: float) -> void:
	for s in shots.duplicate():
		s["p"] += s["v"] * dt
		s["l"] -= dt
		if s["k"] == "yarn":
			if s["p"].x < ARENA.position.x + s["r"] or s["p"].x > ARENA.end.x - s["r"]:
				s["v"].x = -s["v"].x
			if s["p"].y < ARENA.position.y + s["r"] or s["p"].y > ARENA.end.y - s["r"]:
				s["v"].y = -s["v"].y
			s["p"] = s["p"].clamp(ARENA.position + Vector2(s["r"], s["r"]), ARENA.end - Vector2(s["r"], s["r"]))
		elif not ARENA.has_point(s["p"]):
			s["l"] = 0.0
		if s["k"] == "bolt":
			for f in foes:
				if f["p"].distance_to(s["p"]) < f["r"] + s["r"]:
					s["l"] = 0.0
					hit_foe(f, [s["dmg"], false])
					break
			if s["l"] > 0.0 and boss_hittable() and boss["pos"].distance_to(s["p"]) < 80.0:
				s["l"] = 0.0
				hit_boss([s["dmg"], false])
		elif pos.distance_to(s["p"]) < s["r"] + 11.0:
			if iframes <= 0.0 and s["k"] != "yarn":
				s["l"] = 0.0
			hurt(s["dmg"])
		if s["l"] <= 0.0:
			shots.erase(s)

func update_hazards(dt: float) -> void:
	for h in hazards.duplicate():
		h["t"] -= dt
		if h["t"] <= 0.0 and not h["done"]:
			h["done"] = true
			shake = 12.0
			sfx.play("boom")
			burst(h["p"], Color("d9c7a8"), 16)
			if pos.distance_to(h["p"]) < h["r"] + 8.0:
				hurt(h["dmg"])
		if h["t"] < -0.3:
			hazards.erase(h)

func update_fx(dt: float) -> void:
	shake = maxf(0.0, shake - 40.0 * dt)
	for q in parts.duplicate():
		q["p"] += q["v"] * dt
		q["l"] -= dt
		if q["l"] <= 0.0:
			parts.erase(q)
	for q in floats.duplicate():
		q["p"].y -= 34.0 * dt
		q["l"] -= dt
		if q["l"] <= 0.0:
			floats.erase(q)

func burst(at: Vector2, col: Color, n: int) -> void:
	for i in n:
		parts.append({"p": at, "v": Vector2.from_angle(randf() * TAU) * randf_range(40, 230), "l": randf_range(0.2, 0.5), "c": col, "s": randf_range(2, 5)})

func add_float(at: Vector2, s: String, col: Color, size: int, life = 0.8) -> void:
	floats.append({"p": at, "s": s, "c": col, "z": size, "l": life})

# ---------------------------------------------------------------- boss

func hit_boss(roll: Array) -> void:
	boss["hp"] -= roll[0]
	boss["flash"] = 0.08
	add_float(boss["pos"] + Vector2(randf_range(-50, 50), -90), str(int(roll[0])), Color("ffd24a") if roll[1] else Color.WHITE, 30 if roll[1] else 20)
	sfx.play("hit")
	boss_hits += 1
	if has("tooth") and boss_hits % 8 == 0:
		hp = minf(max_hp, hp + has("tooth"))
	if randf() < 0.12:
		drop_coins(boss["pos"] + Vector2(0, 70), 1)
	var phase = 1
	if boss["hp"] < BOSS_HP * 0.66: phase = 2
	if boss["hp"] < BOSS_HP * 0.33: phase = 3
	if phase > boss["phase"]:
		boss["phase"] = phase
		sfx.play("bigmeow")
		shake = 14.0
		show_banner("The kitten wants to play" if phase == 2 else "ZOOMIES", "Yarn incoming." if phase == 2 else "Get out of its way.")
		add_drop(boss["pos"] + Vector2(0, 90), "potion", null)
		add_drop(boss["pos"] + Vector2(0, 90), "potion", null)
	if boss["hp"] <= 0.0:
		win()

func win() -> void:
	boss["hp"] = 0.0
	boss["st"] = "asleep"
	boss["z"] = 0.0
	boss["flash"] = 0.0
	floats.clear()
	drops.clear()
	swing_t = 0.0
	iframes = 0.0
	face = 1.0
	shots.clear()
	hazards.clear()
	state = S.WIN
	input_lock = 1.5
	sfx.play("purr")
	for i in 60:
		burst(Vector2(randf_range(100, 1180), randf_range(120, 640)), [Color("ffd24a"), Color("ff8fab"), Color("8fd8ff")].pick_random(), 2)
	if bot_move == null and (best <= 0.0 or run_time < best):
		best = run_time
		var cfg = ConfigFile.new()
		cfg.set_value("run", "best", best)
		cfg.save(SAVE)

func boss_go(st: String, time: float) -> void:
	boss["st"] = st
	boss["t"] = time

func boss_clamp(v: Vector2) -> Vector2:
	return v.clamp(ARENA.position + Vector2(90, 110), ARENA.end - Vector2(90, 95))

func update_boss(dt: float) -> void:
	var b = boss
	b["t"] -= dt
	b["flash"] = maxf(0.0, b["flash"] - dt)
	b["touch"] = maxf(0.0, b["touch"] - dt)
	var ph: int = b["phase"]
	var done: bool = b["t"] <= 0.0
	match b["st"]:
		"intro":
			if done:
				sfx.play("bigmeow")
				shake = 14.0
				boss_go("idle", 0.9)
		"idle":
			var to: Vector2 = pos - b["pos"]
			if to.length() > 120.0:
				b["pos"] = boss_clamp(b["pos"] + to.normalized() * (55.0 + ph * 15.0) * dt)
			if done:
				boss_choose(ph)
		"paw":
			if done:
				b["n"] -= 1
				if b["n"] > 0:
					add_paw(ph)
					b["t"] = 0.5
				else:
					boss_go("idle", 1.3 - ph * 0.2)
		"crouch":
			if done:
				b["from"] = b["pos"]
				b["to"] = boss_clamp(pos)
				boss_go("leap", 0.65)
				sfx.play("dash", 0.6)
		"leap":
			var k = clampf(1.0 - b["t"] / 0.65, 0.0, 1.0)
			b["pos"] = b["from"].lerp(b["to"], k)
			b["z"] = sin(k * PI) * 190.0
			if done:
				b["z"] = 0.0
				shake = 16.0
				sfx.play("boom")
				burst(b["pos"] + Vector2(0, 70), Color("d9c7a8"), 24)
				if pos.distance_to(b["pos"]) < 125.0:
					hurt(24.0)
				var ring = 8 + ph * 2
				for i in ring:
					add_shot(b["pos"], Vector2.from_angle(TAU * i / ring) * 230.0, 9.0, 12.0, "puff", 3.0)
				boss_go("idle", 1.6 - ph * 0.2)
		"meow":
			if done:
				b["n"] -= 1
				var aim: float = (pos - b["pos"]).angle()
				for i in range(-2, 3):
					add_shot(b["pos"] + Vector2(0, -10), Vector2.from_angle(aim + i * 0.24) * 290.0, 12.0, 12.0, "hair", 4.0)
				sfx.play("meow", 0.9)
				if b["n"] > 0:
					b["t"] = 0.6
				else:
					boss_go("idle", 1.2 - ph * 0.15)
		"yarn":
			if done:
				for i in ph:
					add_shot(b["pos"], (pos - b["pos"]).normalized().rotated(randf_range(-0.8, 0.8)) * 270.0, 22.0, 15.0, "yarn", 6.5)
				boss_go("idle", 1.0)
		"aim":
			if b["t"] > 0.25:
				b["dir"] = (pos - b["pos"]).normalized()
			if done:
				boss_go("zoom", 0.62)
				sfx.play("dash", 0.7)
		"zoom":
			b["pos"] = boss_clamp(b["pos"] + b["dir"] * 980.0 * dt)
			parts.append({"p": b["pos"] + Vector2(randf_range(-40, 40), 70), "v": Vector2.ZERO, "l": 0.4, "c": Color(1, 0.8, 0.5, 0.5), "s": 14.0})
			if pos.distance_to(b["pos"]) < 82.0:
				hurt(20.0)
			if done:
				b["n"] -= 1
				if b["n"] > 0:
					boss_go("aim", 0.55)
				else:
					boss_go("idle", 1.7)
	if state == S.PLAY and b["z"] < 10.0 and b["st"] != "zoom" and pos.distance_to(b["pos"]) < 72.0:
		# soft body: fluff pushes you out and only nips occasionally
		pos += (pos - b["pos"] + Vector2(0.1, 0.1)).normalized() * 260.0 * dt
		pos = pos.clamp(ARENA.position + Vector2(16, 16), ARENA.end - Vector2(16, 20))

func boss_choose(ph: int) -> void:
	var opts = ["paw", "paw", "crouch", "meow"]
	if ph >= 2: opts.append_array(["yarn", "crouch"])
	if ph >= 3: opts.append_array(["zoom", "zoom"])
	opts = opts.filter(func(o): return o != boss["last"])
	var pickd: String = opts.pick_random()
	boss["last"] = pickd
	match pickd:
		"paw":
			boss["n"] = ph + 1
			add_paw(ph)
			boss_go("paw", 0.5)
		"crouch":
			boss_go("crouch", 0.85)
			sfx.play("purr")
		"meow":
			boss["n"] = ph
			boss_go("meow", 0.55)
		"yarn":
			boss_go("yarn", 0.5)
		"zoom":
			boss["n"] = 3
			boss_go("aim", 0.85)

func add_paw(ph: int) -> void:
	hazards.append({"p": pos + last_move * randf_range(0, 40), "r": 68.0, "t": 0.95 - ph * 0.08, "max": 0.95 - ph * 0.08, "dmg": 20.0, "done": false})

func add_shot(at: Vector2, v: Vector2, r: float, dmg: float, kind: String, life: float) -> void:
	shots.append({"p": at, "v": v, "r": r, "dmg": dmg, "k": kind, "l": life})

# ---------------------------------------------------------------- cards

func weapon_card(w: Dictionary) -> Dictionary:
	var d = D.WEAPONS[w["id"]]
	var dps = int(w["dmg"] / d["cd"])
	var now = int(weapon["dmg"] / D.WEAPONS[weapon["id"]]["cd"])
	return {"kind": "weapon", "val": w, "title": d["name"], "sub": D.RARITY[w["rar"]]["name"] + " weapon", "text": "DPS %d (now %d)\n%s" % [dps, now, d["perk"]], "col": D.RARITY[w["rar"]]["col"]}

func enter_gate() -> void:
	coins -= D.STAGES[stage]["goal"]
	sfx.play("gate")
	var ids = D.TRINKETS.keys()
	ids.shuffle()
	var opts = [weapon_card(roll_weapon())]
	var tr = D.TRINKETS[ids[0]]
	opts.append({"kind": "trinket", "val": ids[0], "title": tr["name"], "sub": "Trinket", "text": tr["perk"], "col": Color("ffb6e6")})
	opts.append({"kind": "feast", "title": "Hot Meal", "sub": "Inn of Good Faith", "text": "+30 max HP", "col": Color("7dea8b")})
	open_cards("Toll paid. Choose one reward", opts, true)

func open_cards(title: String, list: Array, next: bool) -> void:
	cards = list
	cards_title = title
	cards_next = next
	state = S.CARDS
	input_lock = 0.35

func card_rect(i: int) -> Rect2:
	var n = cards.size()
	return Rect2(640 - (n * 340 - 30) / 2.0 + i * 340, 220, 310, 320)

func pick(i: int) -> void:
	if input_lock > 0.0 or i >= cards.size():
		return
	var c = cards[i]
	state = S.PLAY
	iframes = maxf(iframes, 0.8)
	match c["kind"]:
		"weapon":
			if weapon["id"] == "tireless" and stored > 0:
				# never lethal: the spirit is vengeful, not unfair
				hp = maxf(1.0, hp - stored * 4.0)
				add_float(pos + Vector2(0, -50), "Exhaustion catches up", Color("ff6a5a"), 22, 1.8)
			stored = 0
			weapon = c["val"]
		"sell":
			for k in 8:
				collect({"k": "coin"})
		"trinket":
			gain_trinket(c["val"])
		"feast":
			max_hp += 30.0
	sfx.play("loot")
	if cards_next:
		hp = minf(max_hp, hp + max_hp * 0.6)
		start_stage(stage + 1)

# ---------------------------------------------------------------- drawing

func txt(s: String, at: Vector2, size: int, col = Color.WHITE, align = HORIZONTAL_ALIGNMENT_CENTER, width = 1000.0) -> void:
	var font = ThemeDB.fallback_font
	var x = at.x
	if align == HORIZONTAL_ALIGNMENT_CENTER: x -= width / 2.0
	elif align == HORIZONTAL_ALIGNMENT_RIGHT: x -= width
	draw_multiline_string_outline(font, Vector2(x, at.y), s, align, width, size, -1, maxi(4, size / 5), Color(0.05, 0.04, 0.08, col.a))
	draw_multiline_string(font, Vector2(x, at.y), s, align, width, size, -1, col)

func at_world(v: Vector2) -> Transform2D:
	return Transform2D(0.0, v + off)

func reset_xf() -> void:
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	off = Vector2(randf_range(-shake, shake), randf_range(-shake, shake)) * 0.6 if not paused else Vector2.ZERO
	if state == S.TITLE:
		draw_title()
		return
	draw_floor()
	draw_drops()
	draw_hazards(false)
	draw_actors()
	draw_shots()
	draw_hazards(true)
	for q in parts:
		draw_circle(q["p"] + off, q["s"] * clampf(q["l"] * 4.0, 0.2, 1.0), q["c"])
	for q in floats:
		txt(q["s"], q["p"], q["z"], Color(q["c"], clampf(q["l"] * 3.0, 0, 1)), HORIZONTAL_ALIGNMENT_CENTER, 600)
	draw_hud()
	if touch_id != -1 and state == S.PLAY:
		draw_circle(touch_from, 60, Color(1, 1, 1, 0.08))
		draw_circle(touch_from + touch_vec * 60.0, 26, Color(1, 1, 1, 0.22))
	match state:
		S.CARDS: draw_cards()
		S.DEAD: draw_end("You were defeated", "The kitten remains unpetted." if stage == 3 else "The gate stays shut.", Color("ff6a5a"))
		S.WIN: draw_end("The kitten is asleep", "It only wanted someone to play with.", Color("ffd24a"))
	if paused:
		draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.6))
		txt("Paused", Vector2(640, 340), 56)
		txt("Click, or press P to continue", Vector2(640, 390), 22, Color("c9c4d8"))

func draw_floor() -> void:
	var st = D.STAGES[stage]
	draw_rect(Rect2(0, 0, W, H), st["bg"].darkened(0.55))
	draw_rect(Rect2(ARENA.position + off, ARENA.size), st["bg"])
	for d in deco:
		var p: Vector2 = d[0] + off
		if stage == 0:
			for i in 3:
				draw_line(p + Vector2(i * 5, 0), p + Vector2(i * 7 - 3, -d[1] * 0.8), st["deco"], 3)
		elif d[2] == 0:
			draw_rect(Rect2(p, Vector2(d[1] * 2.6, d[1] * 1.6)), st["deco"], false, 2)
		else:
			draw_circle(p, d[1] * 0.3, st["deco"])
	draw_rect(Rect2(ARENA.position + off, ARENA.size), st["deco"].lightened(0.15), false, 5)
	if stage < 3:
		var g = GATE + off
		var glow = 0.5 + 0.5 * sin(t * 4.0)
		draw_rect(Rect2(g + Vector2(-46, -44), Vector2(92, 76)), Color("5b5468"))
		if gate_open:
			draw_circle(g, 62 + glow * 8, Color(1, 0.85, 0.35, 0.16))
			draw_rect(Rect2(g + Vector2(-34, -34), Vector2(68, 66)), Color("ffe08a").lerp(Color.WHITE, glow * 0.4))
			txt("ENTER", g + Vector2(0, 58), 18, Color("ffe08a"))
		else:
			draw_rect(Rect2(g + Vector2(-34, -34), Vector2(68, 66)), Color("17131f"))
			for i in 5:
				draw_line(g + Vector2(-28 + i * 14, -34), g + Vector2(-28 + i * 14, 32), Color("8b8499"), 4)

func draw_drops() -> void:
	for d in drops:
		var p: Vector2 = d["p"] + off + Vector2(0, sin(t * 4.0 + d["p"].x) * 3.0)
		match d["k"]:
			"coin":
				if weapon["id"] != "torment":
					Art.coin(self, p, t + d["p"].x)
			"potion":
				draw_circle(p + Vector2(0, 4), 10, Color("e24a5e"))
				draw_circle(p + Vector2(-3, 1), 3, Color("ff9dab"))
				draw_rect(Rect2(p + Vector2(-4, -13), Vector2(8, 9)), Color("e8e2d0"))
			"trinket":
				draw_circle(p, 20, Color(1, 0.7, 0.9, 0.2))
				draw_set_transform(p, t)
				draw_rect(Rect2(-8, -8, 16, 16), Color("ffb6e6"))
				draw_rect(Rect2(-8, -8, 16, 16), Color.WHITE, false, 2)
				reset_xf()
			"weapon":
				var c: Color = D.RARITY[d["val"]["rar"]]["col"]
				draw_rect(Rect2(p + Vector2(-5, -260), Vector2(10, 260)), Color(c, 0.22))
				draw_circle(p, 26, Color(c, 0.25))
				draw_weapon(d["val"]["id"], p + Vector2(-14, 14), -PI / 4, 40)

func draw_weapon(id: String, at: Vector2, ang: float, length: float) -> void:
	draw_set_transform(at, ang)
	var col: Color = D.WEAPONS[id]["col"]
	draw_line(Vector2(0, 0), Vector2(12, 0), Color("6b4426"), 5)
	if id == "malice":
		draw_line(Vector2(10, 0), Vector2(length - 8, 0), Color("a8a4b8"), 5)
		draw_circle(Vector2(length - 4, 0), 11, Color("2a2038"))
		draw_circle(Vector2(length - 7, -3), 4, col)
	else:
		draw_line(Vector2(12, -8), Vector2(12, 8), Color("c9a227"), 4)
		draw_colored_polygon(PackedVector2Array([Vector2(13, -4), Vector2(length - 8, -4), Vector2(length, 0), Vector2(length - 8, 4), Vector2(13, 4)]), col)
	reset_xf()

func draw_actors() -> void:
	var order = []
	for f in foes:
		order.append([f["p"].y + f["r"], "foe", f])
	order.append([pos.y + 18.0, "hero", null])
	if not boss.is_empty():
		order.append([boss["pos"].y + 80.0, "boss", null])
	order.sort_custom(func(a, b): return a[0] < b[0])
	for o in order:
		match o[1]:
			"hero":
				draw_hero()
			"boss":
				draw_boss()
			_:
				var f = o[2]
				if f["born"] > 0.0:
					draw_circle(f["p"] + off, f["r"] * (1.0 - f["born"]) * 1.4, Color(0, 0, 0, 0.45))
					continue
				var jig = Vector2(randf_range(-3, 3), 0) if f["wind"] > 0.0 else Vector2.ZERO
				var col: Color = Color.WHITE if f["flash"] > 0.0 else f["col"]
				if f["burn"] > 0.0 and f["flash"] <= 0.0:
					col = col.lerp(Color("ff7a2a"), 0.5)
				Art.foe(self, at_world(f["p"] + jig), f["k"], f["r"], col, t + f["seed"], signf(pos.x - f["p"].x))
				reset_xf()
				if f["hp"] < f["max"]:
					var bp: Vector2 = f["p"] + off + Vector2(-18, -f["r"] - 14)
					draw_rect(Rect2(bp, Vector2(36, 5)), Color(0, 0, 0, 0.6))
					draw_rect(Rect2(bp, Vector2(36 * f["hp"] / f["max"], 5)), Color("e24a5e"))

func draw_hero() -> void:
	if state == S.DEAD:
		return
	var blink = iframes > 0.0 and dash_t <= 0.0 and int(t * 18.0) % 2 == 0
	if not blink:
		Art.hero(self, at_world(pos), face, walk, false)
		reset_xf()
	var w = D.WEAPONS[weapon["id"]]
	var reach: float = w["range"] * (1.0 + 0.15 * has("hand"))
	if swing_t > 0.0:
		var k = 1.0 - swing_t / 0.16
		var a: float = swing_a + swing_side * lerpf(-w["arc"], w["arc"], k)
		draw_arc(pos + off, reach * 0.85, a - swing_side * w["arc"] * 0.9, a, 18, Color(w["col"], 0.45 * (1.0 - k) + 0.15), 16)
		draw_weapon(weapon["id"], pos + off + Vector2.from_angle(a) * 12.0, a, reach * 0.75)
	else:
		draw_weapon(weapon["id"], pos + off + Vector2(face * 11, 6), -PI / 2 + face * 0.6, minf(reach * 0.5, 48))

func draw_boss() -> void:
	var b = boss
	var p: Vector2 = b["pos"] + off
	var z: float = b["z"]
	draw_set_transform(p + Vector2(0, 90), 0, Vector2(1, 0.3))
	draw_circle(Vector2.ZERO, 95 - z * 0.2, Color(0, 0, 0, 0.35))
	reset_xf()
	if b["st"] == "leap":
		draw_arc(b["to"] + off, 125, 0, TAU, 48, Color(1, 0.35, 0.3, 0.7), 4)
	if b["st"] == "aim":
		draw_line(p, p + b["dir"] * 620.0, Color(1, 0.35, 0.3, 0.28), 110)
	var mood = "idle"
	var sq = Vector2(1, 1 + sin(t * 3.0) * 0.015)
	match b["st"]:
		"intro", "meow": mood = "meow"
		"yarn", "leap": mood = "crouch"
		"zoom", "aim": mood = "zoom"
		"asleep":
			mood = "asleep"
			sq = Vector2(1.08, 0.86 + sin(t * 1.6) * 0.02)
		"crouch":
			mood = "crouch"
			sq = Vector2(1.1, 0.82)
			p.x += sin(t * 28.0) * 6.0
	var look = (pos - b["pos"]).normalized()
	var xf = Transform2D(0.0, sq * 1.15, 0.0, p + Vector2(0, -z + (1.0 - sq.y) * 90.0))
	Art.kitten(self, xf, t, look, mood, b["flash"] > 0.0)
	if b["st"] == "asleep":
		for i in 3:
			var k = fmod(t * 0.4 + i * 0.33, 1.0)
			txt("z", p + Vector2(80 + k * 40, -80 - k * 80), 22 + i * 8, Color(1, 1, 1, 1.0 - k), HORIZONTAL_ALIGNMENT_CENTER, 60)

func draw_shots() -> void:
	for s in shots:
		var p: Vector2 = s["p"] + off
		match s["k"]:
			"arrow":
				var d: Vector2 = s["v"].normalized()
				draw_line(p - d * 14, p + d * 8, Color("e8dcc0"), 4)
			"fire":
				draw_circle(p, s["r"] + 4, Color(1, 0.4, 0.1, 0.35))
				draw_circle(p, s["r"], Color("ff9a3a"))
				draw_circle(p, s["r"] * 0.5, Color("fff0a0"))
			"bolt":
				draw_circle(p, 10, Color(0.6, 0.5, 1, 0.35))
				draw_circle(p, 5, Color("d8ccff"))
			"yarn":
				Art.yarn(self, p, s["r"], t * 7.0)
			"hair":
				for i in 7:
					var a = i * TAU / 7.0 + t * 3.0
					draw_line(p, p + Vector2.from_angle(a) * 17, Color("d9853a"), 3)
				draw_circle(p, s["r"], Color("a85f28"))
			"puff":
				draw_circle(p, s["r"] + 3, Color(1, 0.9, 0.7, 0.35))
				draw_circle(p, s["r"], Color("ffe2b0"))

func draw_hazards(top: bool) -> void:
	for h in hazards:
		var p: Vector2 = h["p"] + off
		if not top:
			var k = clampf(1.0 - h["t"] / h["max"], 0.0, 1.0)
			draw_circle(p, h["r"] * k, Color(1, 0.25, 0.2, 0.28))
			draw_arc(p, h["r"], 0, TAU, 40, Color(1, 0.35, 0.3, 0.8), 3)
		elif h["t"] < 0.12:
			var drop = maxf(0.0, h["t"]) / 0.12
			Art.paw(self, p + Vector2(0, -drop * 420.0 - maxf(0.0, -h["t"] - 0.12) * 2600.0), 1.45)

func bar(r: Rect2, k: float, col: Color) -> void:
	draw_rect(r.grow(3), Color("0f0c16"))
	draw_rect(r, Color("3a3148"))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0, 1), r.size.y)), col)

func draw_hud() -> void:
	bar(Rect2(40, 22, 280, 24), hp / max_hp, Color("e24a5e"))
	txt("%d / %d" % [ceil(hp), max_hp], Vector2(180, 41), 18)
	bar(Rect2(40, 54, 280, 7), 1.0 - dash_cd / 1.0, Color("6db4ff"))
	txt("DASH" + ("   %d exhaustion stored" % stored if stored > 0 else ""), Vector2(40, 82), 15, Color("a9c9f0"), HORIZONTAL_ALIGNMENT_LEFT, 400)
	var w = D.WEAPONS[weapon["id"]]
	txt(w["name"], Vector2(1240, 40), 22, D.RARITY[weapon["rar"]]["col"], HORIZONTAL_ALIGNMENT_RIGHT, 400)
	var names = []
	for id in trinkets:
		names.append(D.TRINKETS[id]["name"].split(" ")[-1] + (" x%d" % trinkets[id] if trinkets[id] > 1 else ""))
	txt(", ".join(names) if names else "No trinkets yet", Vector2(1240, 66), 15, Color("ffb6e6"), HORIZONTAL_ALIGNMENT_RIGHT, 440)
	if stage < 3:
		var goal: int = D.STAGES[stage]["goal"]
		bar(Rect2(460, 26, 360, 26), float(coins) / goal, Color("e8b02e"))
		Art.coin(self, Vector2(446, 39), t)
		var shown = "? ? ?" if weapon["id"] == "torment" and not gate_open else "%d / %d coins" % [coins, goal]
		txt(shown, Vector2(640, 46), 20)
		txt("Gate %d of 3" % (stage + 1), Vector2(640, 78), 16, Color("c9c4d8"))
	elif not boss.is_empty():
		bar(Rect2(400, 26, 480, 26), boss["hp"] / BOSS_HP, Color("f2a64b"))
		for k in [0.33, 0.66]:
			draw_line(Vector2(400 + 480 * k, 26), Vector2(400 + 480 * k, 52), Color("0f0c16"), 3)
		txt("Dastur's Darling, the Giant Kitten", Vector2(640, 78), 18, Color("ffd9a6"))
	if banner_t > 0.0 and state == S.PLAY:
		var a = clampf(banner_t, 0, 1)
		txt(banner, Vector2(640, 236), 46, Color(1, 0.93, 0.75, a))
		txt(banner_sub, Vector2(640, 272), 22, Color(0.9, 0.88, 0.96, a))

func draw_cards() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.04, 0.03, 0.07, 0.78))
	txt(cards_title, Vector2(640, 170), 42, Color("ffe08a"))
	var mouse = get_global_mouse_position()
	for i in cards.size():
		var r = card_rect(i)
		var c = cards[i]
		var hot = r.has_point(mouse) and not seen_touch
		if hot:
			r.position.y -= 8
		draw_rect(r, Color("2f2742") if hot else Color("241d33"))
		draw_rect(r, c["col"], false, 4 if hot else 2)
		var m = r.position + Vector2(155, 0)
		if c["kind"] == "weapon":
			draw_weapon(c["val"]["id"], m + Vector2(-38, 92), -PI / 5, 92)
		elif c["kind"] == "sell":
			Art.coin(self, m + Vector2(0, 66), 0.0)
			Art.coin(self, m + Vector2(-18, 74), 0.0)
			Art.coin(self, m + Vector2(18, 74), 0.0)
		elif c["kind"] == "feast":
			draw_circle(m + Vector2(0, 66), 26, Color("8a5a34"))
			draw_circle(m + Vector2(0, 62), 21, Color("e2a84f"))
		else:
			draw_set_transform(m + Vector2(0, 66), PI / 4)
			draw_rect(Rect2(-20, -20, 40, 40), Color("ffb6e6"))
			reset_xf()
		txt(c["title"], m + Vector2(0, 146), 24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 295)
		txt(c["sub"], m + Vector2(0, 172), 16, c["col"], HORIZONTAL_ALIGNMENT_CENTER, 290)
		txt(c["text"], m + Vector2(0, 206), 17, Color("d9d4e6"), HORIZONTAL_ALIGNMENT_CENTER, 280)
	txt("Tap a card" if seen_touch else "Click a card, or press its number: 1, 2, 3", Vector2(640, 600), 20, Color("c9c4d8"))

func clock(s: float) -> String:
	return "%d:%02d" % [int(s) / 60, int(s) % 60]

func draw_end(title: String, sub: String, col: Color) -> void:
	var y = 480.0 if state == S.WIN else 270.0
	draw_rect(Rect2(0, y - 70, W, 250), Color(0.04, 0.03, 0.07, 0.82))
	txt(title, Vector2(640, y), 52, col)
	txt(sub, Vector2(640, y + 42), 24)
	txt("Time %s     Coins %d     Foes %d%s" % [clock(run_time), earned, kills, "     Best " + clock(best) if best > 0 else ""], Vector2(640, y + 92), 22, Color("ffe08a"))
	txt("Tap to play again" if seen_touch else "Click or press Space to play again", Vector2(640, y + 138), 22, Color("c9c4d8"))

func draw_title() -> void:
	draw_rect(Rect2(0, 0, W, H), Color("1b1628"))
	for d in deco:
		Art.coin(self, d[0], t * 0.5 + d[1], 0.13)
	Art.kitten(self, Transform2D(0.0, Vector2(1.9, 1.9), 0.0, Vector2(960, 400)), t, (get_global_mouse_position() - Vector2(960, 330)).limit_length(1.0), "idle", false)
	Art.hero(self, Transform2D(0.0, Vector2(2, 2), 0.0, Vector2(690, 545)), 1.0, t * 4.0, false)
	reset_xf()
	draw_weapon("once", Vector2(712, 556), -0.7, 70)
	var L = HORIZONTAL_ALIGNMENT_LEFT
	txt("Coin & Claw", Vector2(80, 210), 84, Color("ffd24a"), L, 640)
	txt("Earn the toll. Open three gates.\nSomething fluffy waits behind the last one.", Vector2(84, 264), 25, Color.WHITE, L, 600)
	txt("Move\nDash\nAttack\nPause\nMute", Vector2(84, 360), 20, Color("ffe08a"), L, 100)
	txt("WASD, arrows, or drag\nSpace, click, or tap a second finger\nAutomatic when a foe is in reach\nP\nM", Vector2(180, 360), 20, Color("c9c4d8"), L, 500)
	if fmod(t, 1.2) < 0.85:
		txt("Tap to start" if seen_touch else "Click or press Space to start", Vector2(84, 540), 30, Color("ffe08a"), L, 640)
	if best > 0:
		txt("Best time " + clock(best), Vector2(84, 584), 20, Color("7dea8b"), L, 500)
	txt("Items and places adapted from the RPG Resource Repository by Kirk Wiebe, PhD20.com, CC BY 4.0", Vector2(640, 696), 15, Color("8f88a3"))
