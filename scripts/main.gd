extends Node3D
## Główna scena: buduje świat, drzewa, magazyn, drwala, kamerę i panel informacji.

const VB = preload("res://scripts/voxel_builder.gd")
const WorldGen = preload("res://scripts/world_gen.gd")
const TreeScript = preload("res://scripts/tree.gd")
const WoodcutterScript = preload("res://scripts/woodcutter.gd")
const ForesterScript = preload("res://scripts/forester.gd")
const StorageScript = preload("res://scripts/storage.gd")
const CameraRig = preload("res://scripts/camera_rig.gd")
const BuildingScript = preload("res://scripts/building.gd")
const BuildingsGen = preload("res://scripts/buildings_gen.gd")
const SawyerScript = preload("res://scripts/sawyer.gd")
const ConstructionShader = preload("res://scripts/construction.gdshader")
const LogisticsScript = preload("res://scripts/logistics.gd")
const CarrierScript = preload("res://scripts/carrier.gd")
const SheepScript = preload("res://scripts/sheep.gd")
const StonemasonScript = preload("res://scripts/stonemason.gd")
const FarmerScript = preload("res://scripts/farmer.gd")
const ProducerScript = preload("res://scripts/producer.gd")
const RockScript = preload("res://scripts/rock.gd")
const UIScript = preload("res://scripts/ui.gd")
const TerritoryScript = preload("res://scripts/territory.gd")
const ScoutScript = preload("res://scripts/scout.gd")
const CombatScript = preload("res://scripts/combat.gd")
const QuestsScript = preload("res://scripts/quests.gd")
const HeroScript = preload("res://scripts/hero.gd")
const WorldChunks = preload("res://scripts/world_chunks.gd")
const CavesScript = preload("res://scripts/caves.gd")
const WorldSimScript = preload("res://scripts/world_sim.gd")
const WallsScript = preload("res://scripts/walls.gd")
const WarScript = preload("res://scripts/war.gd")
const DynastyScript = preload("res://scripts/dynasty.gd")
const StoryScript = preload("res://scripts/story.gd")
const SfxScript = preload("res://scripts/sfx.gd")
const AmbienceScript = preload("res://scripts/ambience.gd")
const CityLifeScript = preload("res://scripts/city_life.gd")
const MenuScript = preload("res://scripts/menu.gd")
static var show_menu := true          # menu główne na start (testy, zrzuty: false)
static var world_seed := 2026
static var s_threat := 1.0
static var s_year_days := 4
var threat := 1.0
var year_days := 4
var sfx: Node
var ambience: Node     # dźwięk, muzyka, pogoda
var city: Node         # sąsiedztwo, incydenty, plac ćwiczeń, wyprawy
var menu: CanvasLayer
var story: Node
const WALL_MODE := 102
const GATE_MODE := 103
const WTOWER_MODE := 104
const WUP_MODE := 105
var walls: Node3D
var war: Node
var wall_level := 1
var wall_start = null
var train_type := 0
var sim: Node3D
var dynasty: Node = null
var ambush_marker: Node3D
var caves: Node3D
var in_cave := false
## E3: wielki świat w kawałkach
const WORLD := Rect2(-992, -992, 2048, 2048)
static var stream_world := true    # budowanie kawałków świata (testy: false)
var world: Node3D
var pine_meshes: Array = []
const VillagerScript = preload("res://scripts/villager.gd")
## Władca (etap E1): zasięg rozkazów, złoto, werbunek wędrowców, namiestnik
const VAGRANT_CAMP := Vector3(40.0, 0, 52.0)
const CAMPFIRE_POS := Vector3(17.0, 0, 26.0)
const RECRUIT_COST := 5
const HOUSE_CAP := [3, 5, 8]
const HOUSE_UPGRADE := {2: {"plank": 4, "stone": 2}, 3: {"plank": 6, "stone": 4}}
const HOME_RADIUS := 18.0          # władca bliżej magazynu = jest w osadzie
static var start_small := true     # nowa gra: 3 osadników przy ognisku (testy: false)
var hero: Node3D
var gold := 10
var range_limit := true            # budowa tylko w zasięgu władcy lub wieży
var vagrants: Array = []
var vagrant_t := 0.0
var camp_found := false
var steward_name := ""
var hero_prov := -1
## E2: kamienie milowe osady i renoma
const LEVEL_NAMES := ["Obozowisko", "Osada", "Wieś", "Miasteczko", "Miasto z murami", "Gród królewski"]
const LEVEL_RENOWN := [0, 30, 60, 120, 250, 500]
var settlement_level := 1
var renown := 0
var gates := true                  # budynki odblokowywane poziomem osady (testy: false)
var level_t := 0.0
var school_t := 0.0
const SEASONS := ["Wiosna", "Lato", "Jesień", "Zima"]
const DAYS_PER_SEASON := 1
const RUINS := [Vector3(35.5, 0, 13.0), Vector3(44.0, 0, 40.0), Vector3(5.5, 0, 41.0), Vector3(27.0, 0, 44.5), Vector3(58.0, 0, 20.0), Vector3(12.0, 0, 58.0)]
const RUIN_REWARDS := [{"plank": 6, "stone": 4}, {"bread": 5, "flour": 2}, {"weapon": 3, "stone": 2}, {"people": 3}, {"weapon": 4, "bread": 4}, {"people": 4}]
const MAP_SIZE := 64.0
const ROAD_MODE := 100
const GOOD_NAMES := {"log": "kłody", "plank": "deski", "stone": "kamień", "wheat": "zboże", "flour": "mąka", "bread": "chleb", "weapon": "broń",
	"ore": "ruda", "coal": "węgiel", "iron": "żelazo", "meat": "mięso", "fish": "ryby"}
const FIELD_GROW_TIME := 45.0
const ALL_KINDS := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29]
const RALLY_MODE := 101

const TREE_VARIANTS := 6
const TREE_COUNT := 30
const HOUSE_CENTER := Vector3(12.5, 0, 15.0)
const STUMP_TIME := 90.0   # po tylu sekundach pniak znika
const FOREST := Rect2(20.5, 8.5, 8.7, 20.7)   # obszar lasu (x, z, szer., głęb.) w metrach

var rng := RandomNumberGenerator.new()
var trees: Array = []
var woodcutters: Array = []
var foresters: Array = []
var stumps: Array = []   # [węzeł, pozostały czas]
var tree_meshes: Array[ArrayMesh] = []
var stump_mesh: ArrayMesh
var storage: Node3D
var log_mesh: ArrayMesh
var ui: CanvasLayer
var sun: DirectionalLight3D
var env: Environment
var day_time := 0.35            # 0..1 (0,5 = południe)
var day := 1
const DAY_LENGTH := 480.0       # sekund gry na dobę
var ui_timer := 0.0
var speed := 1
var territory: Node3D
var combat: Node3D
var respawns: Array = []      # [czas, budynek albo null]
var quests: Node
var ruins: Array = []         # [węzeł, nagroda, odkryte]
var fire_t := 0.0
var spark_t := 0.0
var snowfall: CPUParticles3D
var burned := 0
# --- miasto (mechaniki w stylu Fallout Shelter) ---
var city_mode := true            # towary w granicach bez dróg, cechy, zadowolenie, przyrost
var hunger_days := 0             # kolejne doby bez pełnego posiłku
var food_variety := 0            # ile rodzajów jedzenia zjedzono ostatniej doby (0–3)
var fed_day := 1                 # numer doby, w której podano ostatni posiłek
var last_meal := {"bread": 0, "meat": 0, "fish": 0}
var city_t := 0.0
var growth_t := 0.0
var births_t := 0.0
var happiness := 70.0            # średnie zadowolenie miasta
var happy_reasons: Array = []
var recent_deaths := 0.0
var quest_flags := {}
var snow_amount := 0.0
var autumn_amount := 0.0
var rig: Node3D

# --- budowanie ---
var buildings: Array = []
var sawyers: Array = []
var building_meshes := {}          # Kind -> {body, glow, info, ...}
var construction_mat: ShaderMaterial
var placing := -1                  # rodzaj stawianego budynku albo -1
var ghost: MeshInstance3D
var ghost_ok_mat: StandardMaterial3D
var ghost_bad_mat: StandardMaterial3D
# obszary zajęte na stałe (chata startowa z zadaszeniem, magazyn) w metrach
const STORAGE_POS := Vector3(14.8, 0, 21.6)
const BLOCKED_ALL := [Rect2(8.0, 12.6, 9.2, 5.4), Rect2(12.4, 19.8, 4.8, 3.6), Rect2(8.0, 20.4, 3.4, 2.8)]
var BLOCKED: Array = BLOCKED_ALL      # w obozowisku: tylko skład (bez chaty i ogródka)

# --- drogi, tragarze, mieszkańcy ---
var logistics: Node3D
var storage_flag = null
var carriers: Array = []
var sheep: Array = []
var free_people := 4              # wolni mieszkańcy (zostają tragarzami)
var pending_roads: Array = []     # drogi czekające na tragarza
var road_start = null             # początek rysowanej drogi (Vector3) albo null
var road_ghost: MeshInstance3D
var dispatch_timer := 0.0
var plank_mesh: ArrayMesh
var workers: Array = []           # kamieniarze, rolnicy, młynarze, piekarze
var rocks: Array = []
var item_meshes := {}


func _ready() -> void:
	rng.seed = world_seed
	WorldGen.world_seed = world_seed
	threat = s_threat
	year_days = s_year_days
	territory = TerritoryScript.new()
	territory.name = "Territory"
	add_child(territory)
	territory.setup(MAP_SIZE, WORLD, 1.0)
	_setup_environment()
	WorldGen.camp_start = start_small
	BLOCKED = [BLOCKED_ALL[1]] if start_small else BLOCKED_ALL
	add_child(WorldGen.build_terrain(rng))
	_valley_solids()
	if not start_small:
		add_child(WorldGen.build_house(rng))   # nowa gra: bez chaty – tylko namioty przy ognisku
	_spawn_trees()

	log_mesh = VB.build_mesh(WorldGen.log_voxels(rng))

	plank_mesh = VB.build_mesh(BuildingsGen.plank_voxels())
	storage = StorageScript.new()
	storage.plank_mesh = plank_mesh
	storage.log_mesh = log_mesh
	storage.name = "Storage"
	var wh := BuildingsGen.warehouse(rng)
	storage.setup(VB.build_mesh(wh["voxels"]), VB.build_mesh(wh["glow"], VB.glow_material()))
	storage.position = STORAGE_POS
	add_child(storage)
	if start_small:
		storage.set_built(false, VB.build_mesh(BuildingsGen.stockpile_voxels(rng)))

	stump_mesh = VB.build_mesh(WorldGen.stump_voxels(rng))

	logistics = LogisticsScript.new()
	logistics.name = "Logistics"
	add_child(logistics)
	logistics.setup(self, plank_mesh)
	item_meshes = {"plank": plank_mesh, "log": log_mesh}
	for g in ["stone", "wheat", "flour", "bread"]:
		item_meshes[g] = VB.build_mesh(BuildingsGen.good_voxels(g))
	item_meshes["weapon"] = VB.build_mesh(BuildingsGen.weapon_voxels())
	logistics.item_meshes = item_meshes
	storage.item_meshes = item_meshes
	# złoża kamienia pod górami
	var rock_mesh := VB.build_mesh(BuildingsGen.rock_voxels(rng))
	for rp in [Vector3(3.2, 0, 9.4), Vector3(8.6, 0, 9.0), Vector3(13.5, 0, 9.6), Vector3(26.5, 0, 9.4), Vector3(38.0, 0, 9.2), Vector3(45.0, 0, 9.8), Vector3(6.0, 0, 44.0), Vector3(40.0, 0, 42.5), Vector3(52.0, 0, 9.5), Vector3(60.0, 0, 9.6)]:
		var rk := RockScript.new()
		var rmi := MeshInstance3D.new()
		rmi.mesh = rock_mesh
		rk.add_child(rmi)
		rk.position = rp
		rk.rotation.y = rng.randf_range(0, TAU)
		add_child(rk)
		rocks.append(rk)
	storage_flag = logistics.get_or_create_flag(STORAGE_POS + Vector3(-0.6, 0, 2.2))
	storage_flag.owner = storage
	territory.add_circle(STORAGE_POS, 14.0)
	territory.add_circle(HOUSE_CENTER, 12.0)

	for sp in ([] if start_small else [Vector3(3.0, 0, 26.0), Vector3(5.5, 0, 27.5), Vector3(6.5, 0, 25.2)]):
		var sh := SheepScript.new()
		sh.position = sp
		add_child(sh)
		sheep.append(sh)

	if start_small:
		free_people = 1      # wolna osadniczka (pomoże przy budowie, zostanie traczką itd.)
	var starts := [Vector3(17.0, 0, 24.2), Vector3(18.2, 0, 26.6)] if start_small else [Vector3(18.6, 0, 18.4), Vector3(18.9, 0, 17.4)]
	for start in starts:
		var cutter := WoodcutterScript.new()
		cutter.name = "Woodcutter"
		cutter.main = self
		cutter.position = start
		cutter.set_meta("t", "Drwal")
		add_child(cutter)
		woodcutters.append(cutter)

	for home in ([Vector3(15.6, 0, 27.6)] if start_small else [Vector3(13.6, 0, 17.6), Vector3(14.4, 0, 17.9)]):
		var forester := ForesterScript.new()
		forester.name = "Forester"
		forester.main = self
		if start_small:
			forester.female = true
			forester.set_meta("t", "Leśniczka")
		forester.home = home
		forester.position = home
		if not forester.has_meta("t"):
			forester.set_meta("t", "Leśniczy")
		add_child(forester)
		foresters.append(forester)

	# mgła/chmury pod krawędzią mapy zamiast pustki
	var mist := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(500, 500)
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.86, 0.88, 0.90)
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	plane.material = mm
	mist.mesh = plane
	mist.position = Vector3(WORLD.get_center().x, -2.5, WORLD.get_center().y)
	plane.size = Vector2(4400, 4400)
	add_child(mist)

	_prepare_buildings()
	combat = CombatScript.new()
	combat.name = "Combat"
	add_child(combat)
	combat.setup(self)
	quests = QuestsScript.new()
	add_child(quests)
	quests.setup(self)
	for i in RUINS.size():
		var rn := Node3D.new()
		rn.position = RUINS[i]
		var rm := MeshInstance3D.new()
		rm.mesh = VB.build_mesh(WorldGen.ruin_voxels(rng))
		rn.add_child(rm)
		add_child(rn)
		ruins.append([rn, RUIN_REWARDS[i], false])

	world = WorldChunks.new()
	world.name = "World"
	world.setup(self, world_seed)
	world.oak_meshes = tree_meshes
	world.pine_meshes = pine_meshes
	world.streaming = stream_world
	add_child(world)
	_setup_lord()
	caves = CavesScript.new()
	caves.name = "Caves"
	add_child(caves)
	caves.setup(self)
	sim = WorldSimScript.new()
	sim.name = "WorldSim"
	add_child(sim)
	sim.setup(self)
	walls = WallsScript.new()
	walls.name = "Walls"
	add_child(walls)
	walls.setup(self)
	war = WarScript.new()
	war.name = "War"
	add_child(war)
	war.setup(self)
	dynasty = DynastyScript.new()
	dynasty.name = "Dynasty"
	add_child(dynasty)
	dynasty.setup(self)
	story = StoryScript.new()
	story.name = "Story"
	add_child(story)
	story.setup(self)
	if stream_world:
		world.generate_sync(hero.position, 36.0)
	rig = CameraRig.new()
	rig.position = Vector3(hero.position.x, 0, hero.position.z)
	rig.bounds = WORLD
	rig.follow = hero
	add_child(rig)
	snowfall = CPUParticles3D.new()
	snowfall.amount = 500
	snowfall.lifetime = 6.0
	snowfall.preprocess = 6.0
	snowfall.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snowfall.emission_box_extents = Vector3(22, 0.5, 22)
	snowfall.position = Vector3(0, 9, 0)
	snowfall.direction = Vector3(0.2, -1, 0.1)
	snowfall.gravity = Vector3(0, -0.8, 0)
	snowfall.initial_velocity_min = 0.8
	snowfall.initial_velocity_max = 1.4
	var flake := BoxMesh.new()
	flake.size = Vector3(0.05, 0.05, 0.05)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(1, 1, 1)
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flake.material = fm
	snowfall.mesh = flake
	snowfall.emitting = false
	rig.add_child(snowfall)

	_setup_hud()
	sfx = SfxScript.new()
	sfx.name = "Sfx"
	add_child(sfx)
	city = CityLifeScript.new()
	city.name = "CityLife"
	add_child(city)
	city.setup(self)
	ambience = AmbienceScript.new()
	ambience.name = "Ambience"
	add_child(ambience)
	ambience.setup(self)
	ambience.music_on = music_on
	ambience.sound_on = sound_on
	if show_menu and pending_state == null:
		menu = MenuScript.new()
		add_child(menu)
		menu.setup(self)
		speed = 0
	if pending_state != null:
		var st = pending_state
		pending_state = null
		apply_state(st)


func _setup_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.42, 0.60, 0.85)
	sm.sky_horizon_color = Color(0.80, 0.85, 0.90)
	sm.ground_horizon_color = Color(0.80, 0.85, 0.90)
	sm.ground_bottom_color = Color(0.35, 0.40, 0.35)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	# Ustawienia dobrane pomiarem do konceptów (concept/): jasność ~105, kontrast ~45
	env.ambient_light_energy = 0.35
	env.ambient_light_color = Color(0.75, 0.82, 1.0)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.54
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.82
	env.adjustment_contrast = 1.45
	env.adjustment_brightness = 1.0
	env.ssao_enabled = true       # ciemne zakamarki między kostkami
	env.ssao_radius = 0.5
	env.ssao_intensity = 2.2
	env.ssil_enabled = true       # odbite, ciepłe światło
	env.glow_enabled = true       # poświata okien i latarni
	env.glow_intensity = 0.7
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.2
	env.fog_enabled = false       # mgła tylko pod krawędzią mapy (płaszczyzna mist)
	env.fog_light_color = Color(0.92, 0.90, 0.84)
	env.fog_density = 0.004
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -60, 0)   # nisko, ciepło: długie, miękkie cienie
	sun.light_energy = 1.35
	sun.light_color = Color(1.0, 0.88, 0.68)
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)
	load_settings()


func _spawn_trees() -> void:
	for i in TREE_VARIANTS:
		tree_meshes.append(VB.build_mesh_with_proxy(WorldGen.oak_voxels(rng)))
	var meshes := tree_meshes
	var placed: Array[Vector2] = []
	# lasy: [obszar w kostkach, liczba drzew]
	var regions := [[Rect2i(205, 85, 87, 207), TREE_COUNT], [Rect2i(300, 90, 170, 300), 45], [Rect2i(20, 320, 260, 150), 25], [Rect2i(300, 400, 170, 70), 12],
		[Rect2i(20, 480, 360, 150), 40]]
	for reg in regions:
		_spawn_forest(reg[0], reg[1], placed, meshes)
	# iglasty bór na wyżynie (wschód)
	var pines: Array[ArrayMesh] = []
	for i in 4:
		pines.append(VB.build_mesh_with_proxy(WorldGen.spruce_voxels(rng)))
	pine_meshes = pines
	_spawn_forest(Rect2i(490, 90, 140, 330), 60, placed, pines)
	# las na północnym skraju doliny (dawniej góry) – osobne losowanie, żeby nie zmieniać reszty mapy
	var saved := rng
	rng = RandomNumberGenerator.new()
	rng.seed = world_seed + 77
	_spawn_forest(Rect2i(10, 4, 110, 60), 20, placed, meshes)
	_spawn_forest(Rect2i(400, 4, 230, 60), 35, placed, meshes)
	rng = saved


func _spawn_forest(area: Rect2i, count: int, placed: Array[Vector2], meshes: Array[ArrayMesh]) -> void:
	var tries := 0
	var start := placed.size()
	while placed.size() - start < count and tries < 3000:
		tries += 1
		var p := Vector2(rng.randi_range(area.position.x, area.end.x), rng.randi_range(area.position.y, area.end.y))
		if WorldGen.is_puddle(int(p.x), int(p.y)):
			continue
		if absf(p.x - WorldGen.stream_center(int(p.y))) < 16.0:
			continue
		if p.distance_to(Vector2(410, 220)) < 85.0:   # polana obozu bandytów
			continue
		if WorldGen.lake_at(int(p.x), int(p.y)) != 0:
			continue
		var near_ruin := false
		for rp in RUINS:
			if p.distance_to(Vector2(rp.x, rp.z) * 10.0) < 22.0:
				near_ruin = true
		if near_ruin:
			continue
		var ok := true
		for q in placed:
			if q.distance_to(p) < 26.0:
				ok = false
				break
		if not ok:
			continue
		placed.append(p)
		var t := TreeScript.new()
		t.setup(meshes[rng.randi_range(0, meshes.size() - 1)])
		t.position = Vector3(p.x, 0, p.y) * VB.CUBE
		t.rotation.y = rng.randf_range(0, TAU)
		add_child(t)
		trees.append(t)


func _setup_hud() -> void:
	ui = UIScript.new()
	add_child(ui)
	ui.setup(self)


# ======================= USTAWIENIA GRAFIKI =======================
const SETTINGS_PATH := "user://ustawienia.cfg"
const GFX_NAMES := ["Niska", "Średnia", "Wysoka"]
static var gfx_quality := 1     # 1 = Średnia (pierwsze uruchomienie; Wysoka jest w F1)
static var music_on := true
static var sound_on := true


func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		gfx_quality = clampi(int(cf.get_value("grafika", "jakosc", 1)), 0, 2)
		music_on = bool(cf.get_value("dzwiek", "muzyka", true))
		sound_on = bool(cf.get_value("dzwiek", "efekty", true))
	else:
		# brak pliku = pierwsze uruchomienie
		gfx_quality = 1
		music_on = true
		sound_on = true
	apply_graphics(gfx_quality)


func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("grafika", "jakosc", gfx_quality)
	cf.set_value("dzwiek", "muzyka", music_on)
	cf.set_value("dzwiek", "efekty", sound_on)
	cf.save(SETTINGS_PATH)


## Wysoka = dokładnie wygląd z konceptów. Średnia i Niska – dla słabszych komputerów.
func apply_graphics(q: int) -> void:
	gfx_quality = clampi(q, 0, 2)
	if env:
		env.ssao_enabled = gfx_quality >= 1
		env.ssil_enabled = gfx_quality >= 2
	if sun:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if gfx_quality == 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = [50.0, 70.0, 90.0][gfx_quality]
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 8192][gfx_quality], true)
	if is_inside_tree():
		get_viewport().msaa_3d = Viewport.MSAA_2X if gfx_quality >= 1 else Viewport.MSAA_DISABLED
		var cs := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if gfx_quality == 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for n in get_tree().get_nodes_in_group("small_props"):
			n.cast_shadow = cs


func set_graphics(q: int) -> void:
	apply_graphics(q)
	save_settings()
	notify("Grafika: %s" % GFX_NAMES[gfx_quality], Color(0.75, 0.85, 1.0))


func set_audio(music: bool, effects: bool) -> void:
	music_on = music
	sound_on = effects
	if ambience:
		ambience.music_on = music
		ambience.sound_on = effects
	if sfx:
		sfx.enabled = effects
	save_settings()


func set_speed(sp: int) -> void:
	speed = sp


func notify(text: String, color: Color = Color(0.98, 0.94, 0.86)) -> void:
	if ui:
		ui.toast(text, color)


## Wszyscy mieszkańcy (pracujący + wolni).
func population() -> int:
	return woodcutters.size() + foresters.size() + sawyers.size() + carriers.size() + workers.size() + free_people + combat.soldiers.size()


## Pracownicy przypisani do budynku (do panelu informacji).
func workers_of(b: Node3D) -> Array:
	var out := []
	for w in workers:
		if w.home == b:
			out.append(w)
	for w in woodcutters:
		if w.home == b:
			w.set_meta("t", "Drwal")
			out.append(w)
	for sw in sawyers:
		if sw.mill == b:
			sw.set_meta("t", "Tracz")
			out.append(sw)
	return out


func _process(delta: float) -> void:
	if speed > 0:
		simulate(minf(delta, 0.05) * speed)
	# władca chodzi także na pauzie (czas gry stoi), ale nie przy otwartym menu
	if hero and not (menu and menu.visible):
		var d := Vector2.ZERO
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			d.y -= 1
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			d.y += 1
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			d.x -= 1
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			d.x += 1
		hero.control(minf(delta, 0.05), d, Input.is_key_pressed(KEY_SHIFT), rig.rotation.y)
	_apply_daylight()
	if ambience:
		ambience.frame_tick(delta)
	if world and stream_world and rig:
		world.update(rig.position, clampf(rig.zoom * 2.2, 40.0, 100.0))
	ui_timer -= delta
	if ui_timer <= 0.0 and ui:
		ui_timer = 0.25
		ui.refresh()


## Jeden krok symulacji (używany też przez testy).
func simulate(delta: float) -> void:
	if ambience:
		ambience.sim_tick(delta)
	if city and gates:
		city.tick(delta)
	if hero:
		hero.combat_tick(delta)
		if hero.hp <= 0.0 and not in_cave:
			_hero_down()
	for t in trees:
		t.tick(delta)
	for b in buildings:
		b.tick(delta)
	for sh in sheep:
		sh.tick(delta)
	combat.tick(delta)
	quests.tick(delta)
	_vagrant_tick(delta)
	caves.tick(delta)
	sim.tick(delta)
	walls.tick(delta)
	war.tick(delta)
	story.tick(delta)
	_level_tick(delta)
	if city_mode:
		_city_tick(delta)
	_fire_tick(delta)
	_check_ruins()
	for i in range(respawns.size() - 1, -1, -1):
		respawns[i][0] -= delta
		if respawns[i][0] <= 0.0 and free_people > 0:
			var rb = respawns[i][1]
			respawns.remove_at(i)
			free_people -= 1
			if rb == null:
				_spawn_default_woodcutter()
			elif is_instance_valid(rb):
				spawn_worker_for(rb)
	if combat.alarm:
		territory.flush_tick(delta)
		return
	var lf: float = lord_factor() * sim.work_factor()
	for w in woodcutters:
		w.tick(delta * (w.work_speed() if city_mode else 1.0) * lf * city.work_mult(w) * _site_speed(w.home))
	for f in foresters:
		f.tick(delta * (f.work_speed() if city_mode else 1.0) * lf * city.work_mult(f))
	for sw in sawyers:
		sw.tick(delta * (sw.work_speed() if city_mode else 1.0) * lf * city.work_mult(sw) * _site_speed(sw.mill))
	for c in carriers:
		c.tick(delta)
	for w in workers:
		w.tick(delta * (w.work_speed() if city_mode else 1.0) * lf * city.work_mult(w) * _site_speed(w.home))
	dispatch_timer -= delta
	if dispatch_timer <= 0.0:
		dispatch_timer = 0.5
		_dispatch_planks()
		_sync_idle_people()
	for i in range(stumps.size() - 1, -1, -1):
		stumps[i][1] -= delta
		if stumps[i][1] <= 0.0:
			stumps[i][0].queue_free()
			stumps.remove_at(i)
	territory.flush_tick(delta)
	day_time += delta / DAY_LENGTH
	if day_time >= 1.0:
		day_time -= 1.0
		day += 1
		if city_mode and fed_day < day:
			_serve_meal()
		if dynasty and (day - 1) % year_days == 0:
			dynasty.new_year()
		var tax := population()
		var markets := count_done(BuildingScript.Kind.MARKET)
		if markets > 0:
			tax += population() / 4 + 3 * markets
		if hero and hero.traits.has("Kupiecki zmysł"):
			tax = int(tax * 1.1)
		if dynasty and dynasty.legacies.has("Ród kupców"):
			tax = int(tax * 1.1)
		gold += tax
		var trib: int = war.dawn()
		if trib > 0:
			gold += trib
			tax += trib
		var rd := daily_renown()
		renown += rd
		notify("Świta dzień %d. Podatki: +%d złota%s." % [day, tax, (", renoma +%d" % rd) if rd > 0 else ""], Color(0.95, 0.85, 0.40))


## Cykl dnia i nocy: słońce wędruje, o zmierzchu robi się pomarańczowo, nocą księżyc i świecące okna.
func _apply_daylight() -> void:
	if sun == null:
		return
	if in_cave:
		sun.light_energy = 0.0
		env.ambient_light_energy = 1.3
		env.ambient_light_color = Color(0.55, 0.45, 0.38)
		return
	var e := sin(TAU * (day_time - 0.25))                # wysokość słońca: -1..1
	var d := smoothstep(-0.12, 0.3, e)                   # ile dnia
	var dusk := clampf(1.0 - absf(e) * 3.0, 0.0, 1.0)   # świt / zmierzch
	sun.rotation_degrees = Vector3(-lerpf(14.0, 58.0, clampf(e, 0.0, 1.0)), -60.0 + (day_time - 0.5) * 140.0, 0)
	var day_col := Color(1.0, 0.88, 0.68).lerp(Color(1.0, 0.62, 0.38), dusk * 0.8)
	sun.light_color = Color(0.55, 0.62, 0.95).lerp(day_col, d)
	sun.light_energy = lerpf(0.28, 1.35, d)
	env.ambient_light_energy = lerpf(0.16, 0.35, d)
	env.ambient_light_color = Color(0.45, 0.52, 0.85).lerp(Color(0.75, 0.82, 1.0), d)
	VB.glow_material().emission_energy_multiplier = lerpf(4.5, 2.2, d)
	# pory roku: śnieg zimą (topnieje wiosną), złote liście jesienią
	var sidx := season()
	var f := season_progress()
	var snow := 0.0
	var autumn := 0.0
	match sidx:
		0:
			snow = 1.0 - smoothstep(0.0, 0.3, f)
		2:
			autumn = smoothstep(0.0, 0.4, f)
		3:
			snow = smoothstep(0.0, 0.3, f)
			autumn = 1.0 - smoothstep(0.0, 0.3, f)
	if day == 1 and sidx == 0:
		snow = 0.0
	snow_amount = snow
	autumn_amount = autumn
	RenderingServer.global_shader_parameter_set("snow", snow)
	RenderingServer.global_shader_parameter_set("autumn", autumn)
	if snowfall:
		snowfall.emitting = sidx == 3


func clock_text() -> String:
	var minutes := int(day_time * 24.0 * 60.0)
	var w := ""
	if ambience and ambience.weather != 0:
		w = " · " + ambience.WEATHER_NAMES[ambience.weather]
	return "D%d %s %02d:%02d%s" % [day, SEASONS[season()], minutes / 60, minutes % 60, w]


func raining() -> bool:
	return ambience != null and ambience.raining()


## Pora roku: 0 wiosna, 1 lato, 2 jesień, 3 zima.
func season() -> int:
	return ((day - 1) / DAYS_PER_SEASON) % 4


func season_progress() -> float:
	return (float((day - 1) % DAYS_PER_SEASON) + day_time) / float(DAYS_PER_SEASON)


func well_near(p: Vector3, r: float) -> bool:
	for b in buildings:
		if b.done and b.kind == BuildingScript.Kind.WELL and b.position.distance_to(p) <= r:
			return true
	return false


## Pożary: ogień przechodzi na sąsiednie budynki, iskry z pieców i kuźni.
func _fire_tick(delta: float) -> void:
	fire_t -= delta
	if fire_t <= 0.0:
		fire_t = 4.0
		for b in buildings.duplicate():
			if not b.burning:
				continue
			for o in buildings:
				if o != b and not o.burning and o.footprint().grow(1.2).intersects(b.footprint()) and randf() < 0.3:
					if o.ignite():
						notify("Ogień przeszedł na: %s!" % BuildingScript.NAMES[o.kind], Color(1.0, 0.5, 0.25))
	spark_t -= delta
	if spark_t <= 0.0:
		spark_t = 120.0
		for b in buildings:
			if b.done and b.kind in [BuildingScript.Kind.BAKERY, BuildingScript.Kind.SMITHY] and randf() < 0.08:
				if b.ignite():
					notify("Iskra z pieca! Płonie: %s. Studnia w pobliżu ugasi pożar." % BuildingScript.NAMES[b.kind], Color(1.0, 0.45, 0.2))


## Budynek spłonął: zostają zgliszcza, pracownicy wracają do puli.
func burn_down(b: Node3D) -> void:
	var pos: Vector3 = b.position
	var size: Vector2 = b.info["size"]
	burned += 1
	var ui_saved = ui
	ui = null
	demolish(b)
	ui = ui_saved
	var ash := Node3D.new()
	ash.position = pos
	var am := MeshInstance3D.new()
	am.mesh = VB.build_mesh(WorldGen.charred_voxels(rng, size))
	ash.add_child(am)
	add_child(ash)
	notify("Spłonął budynek: %s. Zostały zgliszcza." % BuildingScript.NAMES[b.kind], Color(1.0, 0.4, 0.3))


func _check_ruins() -> void:
	for r in ruins:
		if r[2] or territory.seen(r[0].position) < 0.6:
			continue
		r[2] = true
		var parts := []
		for k in r[1]:
			if k == "people":
				free_people += r[1][k]
				_assign_pending_roads()
				parts.append("%d rozbitków dołącza do wioski" % r[1][k])
			else:
				for i in r[1][k]:
					storage.receive(k)
				parts.append("%d %s" % [r[1][k], GOOD_NAMES[k]])
		gold += 10
		renown += 10
		parts.append("10 złota, +10 renomy")
		notify("Odkryto ruiny! Skarb: %s." % ", ".join(parts), Color(0.95, 0.85, 0.40))
		if story:
			story.next_fragment("ruiny")


## Rozbiórka: budynek znika, pracownicy wracają do puli, połowa materiałów wraca do magazynu.
func demolish(b: Node3D) -> void:
	if not is_instance_valid(b) or not (b in buildings):
		return
	for w in workers_of(b):
		if w in workers:
			workers.erase(w)
		elif w in woodcutters:
			woodcutters.erase(w)
			if w.target_tree and is_instance_valid(w.target_tree):
				w.target_tree.reserved = false
		elif w in sawyers:
			sawyers.erase(w)
		w.queue_free()
		free_people += 1
	for fo in foresters.duplicate():
		if fo.has_meta("b") and fo.get_meta("b") == b:
			foresters.erase(fo)
			fo.queue_free()
			free_people += 1
	if b.kind == BuildingScript.Kind.HOUSE and b.done:
		free_people = maxi(free_people - 3, 0)
	if not b.burning:
		for i in BuildingScript.COST[b.kind] / 2:
			storage.receive("log")
		for m in b.delivered:
			for i in int(b.delivered[m]) / 2:
				storage.receive(m)
	buildings.erase(b)
	if b.flag != null and b.flag.owner == b:
		b.flag.owner = null
	notify("Rozebrano: %s (połowa materiałów wróciła do magazynu)." % BuildingScript.NAMES[b.kind])
	b.queue_free()


## Zwraca najbliższe wolne drzewo i rezerwuje je dla drwala.
func claim_tree(from: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for t in trees:
		if t.reserved or t.state != TreeScript.State.STANDING:
			continue
		var d: float = from.distance_squared_to(t.position)
		if d < best_d:
			best_d = d
			best = t
	if best:
		best.reserved = true
	return best


func remove_tree(t: Node3D) -> void:
	trees.erase(t)
	var stump := Node3D.new()
	stump.name = "Stump"
	var mi := MeshInstance3D.new()
	mi.mesh = stump_mesh
	stump.add_child(mi)
	stump.position = t.position
	add_child(stump)
	stumps.append([stump, STUMP_TIME])
	t.queue_free()


## Wolne miejsce w lesie na nową sadzonkę (albo null, gdy brak miejsca).
func find_planting_spot():
	for attempt in 40:
		var p := Vector3(rng.randf_range(FOREST.position.x, FOREST.end.x), 0, rng.randf_range(FOREST.position.y, FOREST.end.y))
		if WorldGen.is_puddle(int(p.x * 10.0), int(p.z * 10.0)):
			continue
		if absf(p.x * 10.0 - WorldGen.stream_center(int(p.z * 10.0))) < 16.0:
			continue
		var ok := true
		for t in trees:
			if p.distance_to(t.position) < 2.6:
				ok = false
				break
		if ok:
			for rk in rocks:
				if p.distance_to(rk.position) < 1.6:
					ok = false
		if ok:
			for s in stumps:
				if p.distance_to(s[0].position) < 1.0:
					ok = false
					break
		if ok:
			return p
	return null


func plant_tree(pos: Vector3) -> Node3D:
	var t := TreeScript.new()
	t.setup(tree_meshes[rng.randi_range(0, tree_meshes.size() - 1)])
	t.position = pos
	t.rotation.y = rng.randf_range(0, TAU)
	add_child(t)
	t.plant()
	trees.append(t)
	return t


func spawn_log(pos: Vector3, yaw: float) -> Node3D:
	var log_node := Node3D.new()
	log_node.name = "Log"
	var mi := MeshInstance3D.new()
	mi.mesh = log_mesh
	log_node.add_child(mi)
	log_node.position = pos
	log_node.rotation.y = yaw
	add_child(log_node)
	return log_node



# ======================= BUDOWANIE =======================

func _prepare_buildings() -> void:
	construction_mat = ShaderMaterial.new()
	construction_mat.shader = ConstructionShader
	var plank := plank_mesh
	var field_meshes := []
	for st in 4:
		field_meshes.append(VB.build_mesh(BuildingsGen.field_stage(rng, st)))
	for k in ALL_KINDS:
		var info: Dictionary
		match k:
			BuildingScript.Kind.WOODCUTTER_HUT:
				info = BuildingsGen.woodcutter_hut(rng)
			BuildingScript.Kind.SAWMILL:
				info = BuildingsGen.sawmill(rng)
			BuildingScript.Kind.HOUSE:
				info = BuildingsGen.house_level(rng, 1)
			BuildingScript.Kind.WELL:
				info = BuildingsGen.well(rng)
			BuildingScript.Kind.FORESTER_HUT:
				info = BuildingsGen.forester_hut(rng)
			BuildingScript.Kind.QUARRY:
				info = BuildingsGen.quarry(rng)
			BuildingScript.Kind.FARM:
				info = BuildingsGen.farm(rng)
			BuildingScript.Kind.WINDMILL:
				info = BuildingsGen.windmill(rng)
			BuildingScript.Kind.TOWER:
				info = BuildingsGen.tower(rng)
			BuildingScript.Kind.SCOUT_HUT:
				info = BuildingsGen.scout_hut(rng)
			BuildingScript.Kind.BELL:
				info = BuildingsGen.bell_tower(rng)
			BuildingScript.Kind.SMITHY:
				info = BuildingsGen.smithy(rng)
			BuildingScript.Kind.BARRACKS:
				info = BuildingsGen.barracks(rng)
			BuildingScript.Kind.CHAPEL:
				info = BuildingsGen.chapel(rng)
			BuildingScript.Kind.CHURCH:
				info = BuildingsGen.church(rng)
			BuildingScript.Kind.MARKET:
				info = BuildingsGen.market(rng)
			BuildingScript.Kind.MINT:
				info = BuildingsGen.mint(rng)
			BuildingScript.Kind.TOWN_HALL:
				info = BuildingsGen.town_hall(rng)
			BuildingScript.Kind.TAVERN:
				info = BuildingsGen.tavern(rng)
			BuildingScript.Kind.STABLE:
				info = BuildingsGen.stable(rng)
			BuildingScript.Kind.SCHOOL:
				info = BuildingsGen.school(rng)
			BuildingScript.Kind.CATHEDRAL:
				info = BuildingsGen.cathedral(rng)
			BuildingScript.Kind.CASTLE:
				info = BuildingsGen.castle(rng)
			BuildingScript.Kind.TRAINING_GROUND:
				info = BuildingsGen.training_ground(rng)
			BuildingScript.Kind.MINE:
				info = BuildingsGen.mine(rng)
			BuildingScript.Kind.CHARCOAL:
				info = BuildingsGen.charcoal_kiln(rng)
			BuildingScript.Kind.SMELTER:
				info = BuildingsGen.smelter(rng)
			BuildingScript.Kind.HUNTER:
				info = BuildingsGen.hunter_hut(rng)
			BuildingScript.Kind.FISHER:
				info = BuildingsGen.fisher_hut(rng)
			_:
				info = BuildingsGen.bakery(rng)
		var m := {
			"info": info,
			"body": VB.build_mesh(info["voxels"]),
			"glow": VB.build_mesh(info["glow"], VB.glow_material()),
			"scaffold": VB.build_mesh(BuildingsGen.scaffold(rng, info["size"], info["height"])),
			"plank": plank,
		}
		if info.has("wheel"):
			m["wheel"] = VB.build_mesh(info["wheel"])
		if info.has("blade"):
			m["blade"] = VB.build_mesh(info["blade"])
		if info.has("sails"):
			m["sails"] = VB.build_mesh(info["sails"])
		if info.has("fields"):
			m["field"] = field_meshes
		if k == BuildingScript.Kind.HOUSE:
			m["levels"] = []
			for lv in [1, 2, 3]:
				var hi: Dictionary = info if lv == 1 else BuildingsGen.house_level(rng, lv)
				m["levels"].append({"body": m["body"] if lv == 1 else VB.build_mesh(hi["voxels"]),
					"glow": m["glow"] if lv == 1 else VB.build_mesh(hi["glow"], VB.glow_material()),
					"smoke_pos": hi.get("smoke_pos", Vector3.ZERO)})
		elif k in BuildingScript.UPGRADABLE:
			m["levels"] = []
			for lv in [1, 2, 3]:
				if lv == 1:
					m["levels"].append({"body": m["body"], "glow": m["glow"], "smoke_pos": info.get("smoke_pos", Vector3.ZERO)})
				else:
					var up: Dictionary = BuildingsGen.production_level(info["voxels"], info.get("glow", {}), lv)
					m["levels"].append({"body": VB.build_mesh(up["voxels"]),
						"glow": VB.build_mesh(up["glow"], VB.glow_material()),
						"smoke_pos": up["smoke"] if lv == 3 and up["smoke"] != Vector3.ZERO else info.get("smoke_pos", Vector3.ZERO)})
		building_meshes[k] = m
	ghost_ok_mat = StandardMaterial3D.new()
	ghost_ok_mat.albedo_color = Color(0.4, 1.0, 0.4, 0.45)
	ghost_ok_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_ok_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost_bad_mat = ghost_ok_mat.duplicate()
	ghost_bad_mat.albedo_color = Color(1.0, 0.3, 0.25, 0.45)


func start_placing(kind: int) -> void:
	cancel_placing()
	placing = kind
	if kind == RALLY_MODE:
		return
	if kind >= WALL_MODE and kind <= WUP_MODE:
		wall_start = null
		road_ghost = MeshInstance3D.new()
		road_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		road_ghost.material_override = ghost_ok_mat
		add_child(road_ghost)
		return
	if kind == ROAD_MODE:
		road_start = null
		road_ghost = MeshInstance3D.new()
		road_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		road_ghost.material_override = ghost_ok_mat
		add_child(road_ghost)
		return
	ghost = MeshInstance3D.new()
	ghost.mesh = building_meshes[kind]["body"]
	ghost.material_override = ghost_bad_mat
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost.visible = false
	add_child(ghost)


func cancel_placing() -> void:
	placing = -1
	road_start = null
	wall_start = null
	if ghost:
		ghost.queue_free()
		ghost = null
	if road_ghost:
		road_ghost.queue_free()
		road_ghost = null


## Czy można postawić budynek w tym miejscu (środek podstawy w metrach).
func can_place(kind: int, center: Vector3) -> bool:
	var info: Dictionary = building_meshes[kind]["info"]
	var s: Vector2 = info["size"]
	var r := Rect2(Vector2(center.x, center.z) - s * 0.5, s).grow(0.3)
	if not WORLD.grow(-2.0).encloses(r):
		return false
	var home := Rect2(0, 0, MAP_SIZE, MAP_SIZE)
	if home.intersects(r) and not home.grow(-0.5).encloses(r):
		return false
	if not home.intersects(r):
		for cp in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y), r.get_center()]:
			var st: Vector2i = world.sample(cp.x, cp.y)
			if st.x != WorldChunks.T.LAND and st.x != WorldChunks.T.BEACH:
				return false
	if not territory.rect_inside(r):
		# wieża strażnicza może zająć wolną prowincję (albo poszerzyć własną)
		if kind != BuildingScript.Kind.TOWER or world == null:
			return false
		var po: int = world.provinces[world.province_at(center)]["owner"]
		if po != WorldChunks.Owner.FREE and po != WorldChunks.Owner.PLAYER:
			return false
	if not in_command_range(center):
		return false
	if not unlocked(kind):
		return false
	if kind == BuildingScript.Kind.CATHEDRAL and gates and not hero.has_item("relikwia"):
		return false
	if kind == BuildingScript.Kind.FISHER and not near_water(center, 6.0):
		return false
	if r.grow(0.4).has_point(Vector2(CAMPFIRE_POS.x, CAMPFIRE_POS.z)) and start_small:
		return false
	for blk in BLOCKED:
		if r.intersects(blk):
			return false
	for b in buildings:
		if r.intersects(b.footprint().grow(0.4)):
			return false
	for t in trees:
		if r.grow(0.6).has_point(Vector2(t.position.x, t.position.z)):
			return false
	for st in stumps:
		if r.has_point(Vector2(st[0].position.x, st[0].position.z)):
			return false
	for rk in rocks:
		if r.grow(0.8).has_point(Vector2(rk.position.x, rk.position.z)):
			return false
	# strumień i istniejące drogi
	var steps := 6
	for ix in steps + 1:
		for iz in steps + 1:
			var p := Vector3(r.position.x + r.size.x * ix / steps, 0, r.position.y + r.size.y * iz / steps)
			if WorldGen.is_stream_m(p) or WorldGen.lake_at(int(p.x * 10.0), int(p.z * 10.0)) != 0:
				return false
	for road in logistics.roads:
		for i in 21:
			var rp: Vector3 = road.point_at(road.length * i / 20.0)
			if r.grow(-0.2).has_point(Vector2(rp.x, rp.z)):
				return false
	return true


## Czy w tym miejscu może przebiegać droga (nie przez budynki, ogródek, chatę).
func is_walkable(p: Vector3) -> bool:
	if not WORLD.grow(-1.0).has_point(Vector2(p.x, p.z)):
		return false
	if Rect2(0, 0, MAP_SIZE, MAP_SIZE).has_point(Vector2(p.x, p.z)):
		if p.z < 0.3 or p.x < 0.3 or p.x > MAP_SIZE - 0.3 or p.z > MAP_SIZE - 0.3:
			return false
		if WorldGen.stream_blocks(p):
			return false      # strumień tylko przez most
	elif not world.walkable(p):
		return false
	if not territory.inside(p):
		return false
	var v := Vector2(p.x, p.z)
	for blk in BLOCKED:
		if blk.has_point(v):
			return false
	for b in buildings:
		if b.footprint().grow(-0.1).has_point(v):
			return false
	return true


## Stawia plac budowy (pobiera kłody z magazynu). Zwraca budynek albo null.
func place_building(kind: int, center: Vector3) -> Node3D:
	if storage.count < BuildingScript.COST[kind] or not can_place(kind, center):
		return null
	for i in BuildingScript.COST[kind]:
		storage.take_log().queue_free()
	var b := BuildingScript.new()
	b.main = self
	b.position = Vector3(snappedf(center.x, 0.1), 0, snappedf(center.z, 0.1))
	b.setup(kind, building_meshes[kind], construction_mat, building_meshes[kind]["scaffold"])
	add_child(b)
	buildings.append(b)
	b.flag = logistics.get_or_create_flag(b.door_position())
	b.flag.owner = b
	return b


## Budynek ukończony: chata drwala daje nowego drwala, tartak – tracza.
func on_building_done(b: Node3D) -> void:
	if loading:
		# wczytywanie: tylko pracownik budynku, bez nagród, koni i wpisów w kronice (są w zapisie)
		if not b.kind in [BuildingScript.Kind.TOWER, BuildingScript.Kind.HOUSE, BuildingScript.Kind.BARRACKS,
				BuildingScript.Kind.BELL, BuildingScript.Kind.TOWN_HALL, BuildingScript.Kind.CASTLE,
				BuildingScript.Kind.CATHEDRAL, BuildingScript.Kind.STABLE]:
			spawn_worker_for(b)
		return
	notify("Ukończono: %s" % BuildingScript.NAMES[b.kind], Color(0.75, 0.95, 0.65))
	territory.reveal(b.position, 4.0)
	if b.kind == BuildingScript.Kind.TOWER:
		territory.add_circle(b.position, 9.0)
		territory.reveal(b.position, 12.0)
		notify("Granice królestwa się poszerzyły!", Color(0.95, 0.85, 0.40))
		claim_province(b.position)
	elif b.kind == BuildingScript.Kind.HOUSE:
		free_people += 3
		_assign_pending_roads()
	elif b.kind == BuildingScript.Kind.BARRACKS:
		notify("Koszary gotowe: dostarcz broń i chleb, a wolni mieszkańcy zostaną żołnierzami.", Color(0.75, 0.85, 1.0))
	elif b.kind == BuildingScript.Kind.BELL:
		notify("Dzwonnica gotowa: klawisz B albo przycisk „Dzwon” u góry.", Color(0.95, 0.85, 0.40))
	elif b.kind == BuildingScript.Kind.TOWN_HALL:
		territory.add_circle(b.position, 12.0)
		territory.reveal(b.position, 14.0)
		notify("Ratusz gotowy: granice się poszerzyły, a w jego pobliżu można budować bez władcy.", Color(0.95, 0.85, 0.40))
	elif b.kind == BuildingScript.Kind.CASTLE:
		territory.add_circle(b.position, 16.0)
		territory.reveal(b.position, 20.0)
		notify("Zamek gotowy! Granice się poszerzyły, a w promieniu 20 m budujesz bez władcy.", Color(1.0, 0.86, 0.35))
		if dynasty:
			dynasty.write("Wzniesiono zamek – siedzibę rodu.")
	elif b.kind == BuildingScript.Kind.CATHEDRAL:
		notify("Katedra konsekrowana! Relikwia św. Kostka spoczywa w ołtarzu.", Color(1.0, 0.86, 0.35))
		if dynasty:
			dynasty.write("Konsekracja katedry z relikwią św. Kostka.")
	elif b.kind == BuildingScript.Kind.STABLE:
		if hero:
			hero.set_mounted(true)
		notify("Władca dosiada konia! Jeździ 1,6× szybciej (R – zsiądź / wsiądź).", Color(0.95, 0.85, 0.40))
	else:
		spawn_worker_for(b)


## Tworzy pracownika budynku (przy ukończeniu albo po śmierci poprzedniego).
func spawn_worker_for(b: Node3D) -> void:
	if b.kind == BuildingScript.Kind.SCOUT_HUT:
		var sc := ScoutScript.new()
		sc.main = self
		sc.home = b
		sc.position = b.door_position()
		sc.set_meta("t", "Zwiadowca")
		add_child(sc)
		workers.append(sc)
		return
	if b.kind == BuildingScript.Kind.WOODCUTTER_HUT:
		var cutter := WoodcutterScript.new()
		cutter.main = self
		cutter.home = b
		cutter.set_meta("t", "Drwal")
		cutter.position = b.door_position()
		add_child(cutter)
		woodcutters.append(cutter)
	elif b.kind == BuildingScript.Kind.FORESTER_HUT:
		var fo := ForesterScript.new()
		fo.main = self
		fo.home = b.door_position()
		fo.position = fo.home
		fo.set_meta("t", "Leśniczy")
		fo.set_meta("b", b)
		add_child(fo)
		foresters.append(fo)
	elif b.kind in [BuildingScript.Kind.QUARRY, BuildingScript.Kind.FARM, BuildingScript.Kind.WINDMILL, BuildingScript.Kind.BAKERY, BuildingScript.Kind.SMITHY, BuildingScript.Kind.MINT,
			BuildingScript.Kind.MINE, BuildingScript.Kind.CHARCOAL, BuildingScript.Kind.SMELTER, BuildingScript.Kind.HUNTER, BuildingScript.Kind.FISHER]:
		var w
		var jobs := {
			BuildingScript.Kind.MINE: ["Górnik", "kopie rudę", Color(0.30, 0.27, 0.25)],
			BuildingScript.Kind.CHARCOAL: ["Węglarz", "pilnuje mielerza", Color(0.18, 0.17, 0.16)],
			BuildingScript.Kind.SMELTER: ["Hutnik", "wytapia żelazo", Color(0.35, 0.22, 0.15)],
			BuildingScript.Kind.HUNTER: ["Myśliwy", "poluje w lesie", Color(0.35, 0.40, 0.20)],
			BuildingScript.Kind.FISHER: ["Rybak", "łowi ryby", Color(0.30, 0.40, 0.55)],
		}
		match b.kind:
			BuildingScript.Kind.MINE, BuildingScript.Kind.CHARCOAL, BuildingScript.Kind.SMELTER, BuildingScript.Kind.HUNTER, BuildingScript.Kind.FISHER:
				w = ProducerScript.new()
				w.recipe = BuildingScript.RECIPES[b.kind]
				w.set_meta("t", jobs[b.kind][0])
				w.job_name = jobs[b.kind][1]
				w.apron = jobs[b.kind][2]
			BuildingScript.Kind.QUARRY:
				w = StonemasonScript.new()
				w.set_meta("t", "Kamieniarz")
			BuildingScript.Kind.FARM:
				w = FarmerScript.new()
				w.set_meta("t", "Rolnik")
			BuildingScript.Kind.MINT:
				w = ProducerScript.new()
				w.recipe = BuildingScript.RECIPES[b.kind]
				w.job_name = "bije monety"
				w.set_meta("t", "Mincerz")
				w.apron = Color(0.30, 0.28, 0.32)
			BuildingScript.Kind.SMITHY:
				w = ProducerScript.new()
				w.recipe = BuildingScript.RECIPES[b.kind]
				w.job_name = "kuje broń"
				w.set_meta("t", "Kowal")
				w.apron = Color(0.25, 0.22, 0.20)
			BuildingScript.Kind.WINDMILL:
				w = ProducerScript.new()
				w.recipe = BuildingScript.RECIPES[b.kind]
				w.job_name = "miele mąkę"
				w.set_meta("t", "Młynarz")
				w.apron = Color(0.90, 0.88, 0.82)
			_:
				w = ProducerScript.new()
				w.recipe = BuildingScript.RECIPES[b.kind]
				w.job_name = "piecze chleb"
				w.set_meta("t", "Piekarz")
				w.apron = Color(0.95, 0.93, 0.88)
				w.hat_color = Color(0.98, 0.98, 0.96)
		w.main = self
		w.home = b
		w.position = b.door_position()
		add_child(w)
		workers.append(w)
	elif b.kind == BuildingScript.Kind.SAWMILL:
		var sw := SawyerScript.new()
		sw.main = self
		sw.mill = b
		sw.set_meta("t", "Tracz")
		sw.position = b.door_position()
		add_child(sw)
		sawyers.append(sw)

func _spawn_default_woodcutter() -> void:
	var cutter := WoodcutterScript.new()
	cutter.main = self
	cutter.set_meta("t", "Drwal")
	cutter.position = storage.drop_point()
	add_child(cutter)
	woodcutters.append(cutter)


## Wszyscy cywilni mieszkańcy (cele dla wilków i bandytów).
func all_villagers() -> Array:
	return woodcutters + foresters + sawyers + carriers + workers


## Śmierć mieszkańca: znika, jego praca czeka, a po chwili zastępuje go wolny mieszkaniec.
func kill_villager(v, msg: String) -> void:
	if not is_instance_valid(v):
		return
	notify("%s (%s)" % [msg, v.full_name], Color(1.0, 0.45, 0.35))
	recent_deaths += 1.0
	if v in woodcutters:
		woodcutters.erase(v)
		if v.target_tree and is_instance_valid(v.target_tree):
			v.target_tree.reserved = false
		respawns.append([45.0, v.home])
	elif v in carriers:
		carriers.erase(v)
		if v.job:
			v.job.node.queue_free()
		v.road.carrier = null
		pending_roads.append(v.road)
	elif v in workers:
		workers.erase(v)
		respawns.append([45.0, v.home])
	elif v in sawyers:
		sawyers.erase(v)
		respawns.append([45.0, v.mill])
	elif v in foresters:
		foresters.erase(v)
		if v.has_meta("b"):
			respawns.append([45.0, v.get_meta("b")])
	v.queue_free()


## Nowa droga potrzebuje tragarza: wolny mieszkaniec wychodzi z magazynu.
func request_carrier(road) -> void:
	if free_people <= 0:
		pending_roads.append(road)
		notify("Brak wolnych mieszkańców – droga czeka na tragarza. Postaw Dom!", Color(1.0, 0.6, 0.4))
		return
	free_people -= 1
	var c := CarrierScript.new()
	c.main = self
	c.road = road
	c.logistics = logistics
	c.set_meta("t", "Tragarz")
	c.position = storage.drop_point()
	add_child(c)
	carriers.append(c)
	road.carrier = c


func _assign_pending_roads() -> void:
	while free_people > 0 and not pending_roads.is_empty():
		request_carrier(pending_roads.pop_front())


## Magazyn wysyła deski na place budowy połączone drogami.
func _dispatch_planks() -> void:
	if city_mode:
		# w granicach miasta: materiały i surowce trafiają do budynków bez dróg i tragarzy
		for b in buildings:
			if not territory.inside(b.position):
				continue
			var need: Dictionary = b.needs()
			for m in need:
				if storage.take(m):
					b.receive(m)
		return
	for b in buildings:
		if b.flag == null or not logistics.connected(storage_flag, b.flag):
			continue
		var need: Dictionary = b.needs()
		for m in need:
			for i in need[m]:
				if logistics.flag_full(storage_flag) or not storage.take(m):
					break
				logistics.add_item(storage_flag, m, b.flag)
				b.incoming[m] = b.incoming.get(m, 0) + 1


## Towar jako węzeł do noszenia (np. snop zboża w rękach rolnika).
func make_item_node(kind: String) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = item_meshes.get(kind, plank_mesh)
	return mi


func nearest_rock(from: Vector3):
	var best = null
	var bd := INF
	for r in rocks:
		if r.amount > 0 and from.distance_to(r.position) < bd:
			bd = from.distance_to(r.position)
			best = r
	return best


## Wykuwa jeden blok kamienia ze skały (zwraca węzeł kamienia albo null).
func mine_rock(r) -> Node3D:
	if not is_instance_valid(r) or r.amount <= 0:
		return null
	r.mined()
	if r.amount <= 0:
		notify("Skała wyczerpana – kamieniarz poszuka następnej.")
		rocks.erase(r)
		r.queue_free()
	return make_item_node("stone")


## Dym z komina (kostki wznoszące się i znikające).
func make_smoke() -> CPUParticles3D:
	var smoke := CPUParticles3D.new()
	smoke.amount = 10
	smoke.lifetime = 5.0
	smoke.preprocess = 5.0
	smoke.direction = Vector3(0.3, 1, 0)
	smoke.spread = 12.0
	smoke.gravity = Vector3(0.15, 0.25, 0)
	smoke.initial_velocity_min = 0.15
	smoke.initial_velocity_max = 0.3
	smoke.scale_amount_min = 0.7
	smoke.scale_amount_max = 1.4
	var grad := Gradient.new()
	grad.set_color(0, Color(0.95, 0.93, 0.90, 0.9))
	grad.set_color(1, Color(0.95, 0.93, 0.90, 0.0))
	smoke.color_ramp = grad
	var puff := BoxMesh.new()
	puff.size = Vector3(0.18, 0.18, 0.18)
	var pm := StandardMaterial3D.new()
	pm.vertex_color_use_as_albedo = true
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.material = pm
	smoke.mesh = puff
	return smoke


func _mouse_ground(screen_pos: Vector2) -> Variant:
	var cam: Camera3D = rig.cam
	var origin := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.0001:
		return null
	var t := -origin.y / dir.y
	return origin + dir * t


## Kliknięcie w budynek albo magazyn pokazuje panel informacji.
func _select_at(screen_pos: Vector2) -> void:
	var p = _mouse_ground(screen_pos)
	if p == null:
		return
	var v := Vector2(p.x, p.z)
	if Rect2(STORAGE_POS.x - 2.4, STORAGE_POS.z - 1.8, 4.8, 3.8).has_point(v):
		ui.show_info(storage)
		return
	for b in buildings:
		if b.footprint().grow(0.2).has_point(v):
			ui.show_info(b)
			return
	ui.hide_info()


func _road_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		var p = _mouse_ground(event.position)
		if p == null:
			return
		var pv: Vector3 = p
		var snap = logistics.flag_at(pv)
		if snap:
			pv = snap.pos
		pv = Vector3(snappedf(pv.x, 0.1), 0, snappedf(pv.z, 0.1))
		if event is InputEventMouseMotion:
			if road_start != null:
				var pts: PackedVector3Array = logistics.road_path(road_start, pv)
				var ok: bool = logistics.can_build_road(road_start, pv)
				if pts.is_empty():
					pts = PackedVector3Array([road_start, pv])
				road_ghost.mesh = logistics.road_mesh(pts)
				road_ghost.position.y = 0.03
				road_ghost.material_override = ghost_ok_mat if ok else ghost_bad_mat
			return
		if road_start == null:
			if is_walkable(pv) or logistics.flag_at(pv):
				road_start = pv
		elif logistics.build_road(road_start, pv) != null:
			road_start = pv
			road_ghost.mesh = null
		get_viewport().set_input_as_handled()
	elif (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT) or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
		cancel_placing()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				speed = 0 if speed > 0 else 1
			KEY_1:
				speed = 1
			KEY_2:
				speed = 2
			KEY_3:
				speed = 4
			KEY_F1:
				ui.toggle_help()
			KEY_B:
				combat.ring_bell()
			KEY_M:
				ui.toggle_world_map()
			KEY_L:
				ui.toggle_people()
			KEY_F:
				interact()
			KEY_I:
				ui.toggle_hero()
			KEY_K:
				ui.toggle_diplomacy()
			KEY_T:
				ui.toggle_dynasty()
			KEY_R:
				if hero and count_done(BuildingScript.Kind.STABLE) > 0:
					hero.set_mounted(not hero.mounted)
			KEY_F3:
				ui.toggle_fps()
			KEY_X:
				hero_attack()
			KEY_G:
				combat.toggle_follow()
			KEY_F5:
				save_game()
			KEY_F9:
				load_game()
	if placing == -1:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_select_at(event.position)
		return
	if placing == ROAD_MODE:
		_road_input(event)
		return
	if placing >= WALL_MODE and placing <= WUP_MODE:
		_wall_input(event)
		return
	if placing == RALLY_MODE:
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				var rp = _mouse_ground(event.position)
				if rp != null:
					combat.set_rally(rp)
					notify("Wojsko maszeruje na nowe miejsce zbiórki.")
			cancel_placing()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		var p = _mouse_ground(event.position)
		if p != null:
			var pv: Vector3 = p
			ghost.visible = true
			ghost.position = Vector3(snappedf(pv.x, 0.1), 0.01, snappedf(pv.z, 0.1))
			ghost.material_override = ghost_ok_mat if can_place(placing, ghost.position) else ghost_bad_mat
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and ghost and ghost.visible:
			if not in_command_range(ghost.position):
				notify("Za daleko – podejdź tam władcą (zasięg %d m) albo postaw wieżę strażniczą." % int(HeroScript.RANGE), Color(1.0, 0.7, 0.4))
			elif place_building(placing, ghost.position) != null:
				cancel_placing()
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			cancel_placing()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		cancel_placing()


# ======================= ZAPIS I WCZYTANIE GRY =======================

const SAVE_PATH := "user://zapis.json"
static var pending_state = null


## Stan gry jako słownik (do pliku JSON).
var loading := false   # true podczas apply_state
var camp_tents: Array = []


## Klucz mieszkańca do zapisu: jego budynek („b3”) albo droga („r5”), „-” gdy bez przydziału.
func _person_key(v) -> String:
	if v in carriers:
		return "r%d" % logistics.roads.find(v.road)
	var b = null
	if v in sawyers:
		b = v.mill
	elif v in foresters:
		b = v.get_meta("b") if v.has_meta("b") else null
	else:
		b = v.get("home")
	if b is Node3D and b in buildings:
		return "b%d" % buildings.find(b)
	return "-"


func _people_lists() -> Dictionary:
	return {"w": woodcutters, "f": foresters, "s": sawyers, "c": carriers, "x": workers}


func _people_to_list() -> Array:
	var out := []
	var L := _people_lists()
	for cat in L:
		for v in L[cat]:
			out.append([cat, _person_key(v), v.full_name, v.stats, v.happy, v.work_done])
	return out


## Po wczytaniu: każdemu zapisanemu mieszkańcowi przywraca imię i cechy, nadmiarowych usuwa.
func _people_from_list(arr: Array) -> void:
	var L := _people_lists()
	var used := {}
	for e in arr:
		var lst: Array = L.get(e[0], [])
		for v in lst:
			if used.has(v) or _person_key(v) != str(e[1]):
				continue
			used[v] = true
			v.full_name = str(e[2])
			v.stats = (e[3] as Array).map(func(x): return int(x))
			v.happy = float(e[4])
			v.work_done = int(e[5]) if e.size() > 5 else 0
			break
	for cat in L:
		var lst: Array = L[cat]
		for v in lst.duplicate():
			if used.has(v):
				continue
			lst.erase(v)
			if cat == "c":
				if v.job:
					v.job.node.queue_free()
				v.road.carrier = null
				if not pending_roads.has(v.road):
					pending_roads.append(v.road)
			elif cat == "w" and v.target_tree and is_instance_valid(v.target_tree):
				v.target_tree.reserved = false
			v.queue_free()


func serialize() -> Dictionary:
	var goods := {}
	for g in GOOD_NAMES:
		goods[g] = storage.amount(g)
	var blds := []
	for b in buildings:
		blds.append({"kind": b.kind, "x": b.position.x, "z": b.position.z, "progress": b.progress, "done": b.done,
			"delivered": b.delivered, "stock": b.stock, "produced": b.produced, "planks": b.planks, "level": b.level})
	var rds := []
	for r in logistics.roads:
		rds.append([r.a.pos.x, r.a.pos.z, r.b.pos.x, r.b.pos.z])
	var circ := []
	for c in territory.circles:
		circ.append([c[0].x, c[0].y, c[1]])
	var trs := []
	for t in trees:
		trs.append([t.position.x, t.position.z, 1 if t.state == TreeScript.State.GROWING else 0, t.grow_t])
	var rks := []
	for r in rocks:
		rks.append([r.position.x, r.position.z, r.amount])
	var C = combat
	var camp := []
	for st in C.camp_structures:
		camp.append(st.destroyed)
	return {
		"version": 1, "goods": goods, "gold": gold, "level": settlement_level, "renown": renown, "mounted": hero.mounted, "hero_d": hero.to_dict(), "sim": sim.to_dict(), "walls": walls.to_dict(), "war": war.to_dict(), "dyn": dynasty.to_dict(), "story": story.to_dict(), "caves": caves.caves.map(func(c): return c["cleared"]), "prov": world.provinces.map(func(p): return p["owner"]), "hero": [hero.position.x, hero.position.z], "buildings": blds, "roads": rds, "circles": circ, "trees": trs, "rocks": rks,
		"people": _people_to_list(), "warehouse": storage.built, "free_people": free_people, "pending_roads": pending_roads.size(), "day": day, "day_time": day_time, "quest": quests.index, "ruins": ruins.map(func(r): return r[2]),
		"fog": Marshalls.raw_to_base64(territory.img.save_png_to_buffer()),
		"combat": {"t": C.t, "next_raid": C.next_raid if C.next_raid != INF else -1.0, "camp_cleared": C.camp_cleared,
			"camp": camp, "soldiers": C.soldiers.size(), "catapults": C.catapults.size(),
			"soldier_types": C.soldiers.map(func(s): return s.utype),
			"soldier_hp": C.soldiers.map(func(s): return s.hp),
			"formation": C.formation, "follow": C.follow_hero,
			"rally": [C.rally.x, C.rally.z], "kills": C.kills, "stolen": C.stolen, "dens": C.dens_spawned},
		"city": city.to_dict() if city else {},
		"weather": ambience.to_dict() if ambience else {},
		"hunger": hunger_days, "variety": food_variety, "fed_day": fed_day,
	}


func save_game() -> bool:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		notify("Nie udało się zapisać gry.", Color(1.0, 0.5, 0.4))
		return false
	f.store_string(JSON.stringify(serialize()))
	f.close()
	notify("Gra zapisana (F9 – wczytaj).", Color(0.75, 0.95, 0.65))
	return true


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		notify("Brak zapisanej gry.", Color(1.0, 0.6, 0.4))
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		notify("Zapis jest uszkodzony.", Color(1.0, 0.5, 0.4))
		return
	pending_state = data
	get_tree().reload_current_scene()


## Odtwarza stan na świeżo zbudowanym świecie.
func apply_state(d: Dictionary) -> void:
	var quiet := ui
	ui = null    # bez powiadomień podczas odtwarzania
	loading = true
	# granice najpierw: drogi i budynki sprawdzają, czy leżą w granicach
	territory.circles.clear()
	for c in d["circles"]:
		territory.circles.append([Vector2(c[0], c[1]), float(c[2])])
	# drzewa
	for t in trees:
		t.queue_free()
	trees.clear()
	for tr in d["trees"]:
		var t := TreeScript.new()
		t.setup(tree_meshes[rng.randi_range(0, tree_meshes.size() - 1)])
		t.position = Vector3(tr[0], 0, tr[1])
		t.rotation.y = rng.randf_range(0, TAU)
		add_child(t)
		if int(tr[2]) == 1:
			t.plant()
			t.grow_t = tr[3]
		trees.append(t)
	# skały
	for r in rocks.duplicate():
		var keep := false
		for rk in d["rocks"]:
			if Vector2(rk[0], rk[1]).distance_to(Vector2(r.position.x, r.position.z)) < 0.1:
				r.amount = int(rk[2]) + 1
				r.mined()
				keep = true
		if not keep:
			rocks.erase(r)
			r.queue_free()
	# budynki
	for bd in d["buildings"]:
		var k := int(bd["kind"])
		var b := BuildingScript.new()
		b.main = self
		b.position = Vector3(bd["x"], 0, bd["z"])
		b.setup(k, building_meshes[k], construction_mat, building_meshes[k]["scaffold"])
		add_child(b)
		buildings.append(b)
		b.flag = logistics.get_or_create_flag(b.door_position())
		b.flag.owner = b
		for m in bd["delivered"]:
			b.delivered[m] = int(bd["delivered"][m])
		for m in bd["stock"]:
			b.stock[m] = int(bd["stock"][m])
		b.produced = int(bd["produced"])
		b.planks = int(bd["planks"])
		b.progress = float(bd["progress"])
		if bd["done"]:
			b.progress = 1.0
			b._finish()
			if int(bd.get("level", 1)) > 1:
				b.set_level(int(bd["level"]), building_meshes[k])
	# drogi (tragarze z tymczasowej puli)
	free_people = 999
	for r in d["roads"]:
		logistics.build_road(Vector3(r[0], 0, r[1]), Vector3(r[2], 0, r[3]))
	free_people = int(d["free_people"])
	if d.has("people"):
		_people_from_list(d["people"])
	if d.has("warehouse") and bool(d["warehouse"]) != storage.built:
		storage.set_built(bool(d["warehouse"]), VB.build_mesh(BuildingsGen.stockpile_voxels(rng)))
	day = int(d.get("day", 1))
	day_time = float(d.get("day_time", 0.35))
	quests.index = int(d.get("quest", 0))
	gold = int(d.get("gold", 10))
	settlement_level = int(d.get("level", 1))
	if d.has("hero_d"):
		hero.from_dict(d["hero_d"])
	if d.has("sim"):
		sim.from_dict(d["sim"])
	if d.has("walls"):
		walls.from_dict(d["walls"])
	if d.has("war"):
		war.from_dict(d["war"])
	if d.has("story"):
		story.from_dict(d["story"])
	if d.has("dyn"):
		dynasty.from_dict(d["dyn"])
		hero.female = dynasty.current().get("sex", "m") == "f"
		if hero.female:
			hero.rebuild()
	var cc: Array = d.get("caves", [])
	for i in mini(cc.size(), caves.caves.size()):
		caves.caves[i]["cleared"] = bool(cc[i])
	var po: Array = d.get("prov", [])
	for i in mini(po.size(), world.provinces.size()):
		world.provinces[i]["owner"] = int(po[i])
	renown = int(d.get("renown", 0))
	if d.get("mounted", false):
		hero.set_mounted(true)
	if d.has("hero"):
		hero.position = Vector3(d["hero"][0], 0, d["hero"][1])
		rig.position = hero.position
	var rflags: Array = d.get("ruins", [])
	for i in mini(rflags.size(), ruins.size()):
		ruins[i][2] = rflags[i]
	# granice i mgła
	territory.circles.clear()
	for c in d["circles"]:
		territory.circles.append([Vector2(c[0], c[1]), float(c[2])])
	territory._rebuild_border()
	var img := Image.new()
	img.load_png_from_buffer(Marshalls.base64_to_raw(d["fog"]))
	img.convert(Image.FORMAT_L8)
	territory.img = img
	territory.dirty = true
	territory.flush()
	# magazyn
	for g in d["goods"]:
		while storage.amount(g) > 0:
			storage.take(g)
		for i in int(d["goods"][g]):
			storage.receive(g)
	# walka
	var cd: Dictionary = d["combat"]
	combat.t = cd["t"]
	combat.next_raid = INF if float(cd["next_raid"]) < 0.0 else float(cd["next_raid"])
	combat.dens_spawned = int(cd["dens"])
	combat.kills = cd["kills"]
	combat.stolen = int(cd["stolen"])
	for i in cd["camp"].size():
		if cd["camp"][i] and i < combat.camp_structures.size():
			combat.camp_structures[i]._collapse()
	if cd["camp_cleared"]:
		combat.camp_cleared = true
		for b in combat.bandits.duplicate():
			combat.bandits.erase(b)
			b.queue_free()
	var S = load("res://scripts/soldier.gd")
	var types: Array = cd.get("soldier_types", [])
	var hps: Array = cd.get("soldier_hp", [])
	if types.is_empty():
		for _i in int(cd["soldiers"]):
			types.append(0)
	combat.formation = int(cd.get("formation", 0))
	combat.follow_hero = bool(cd.get("follow", false))
	for i in types.size():
		var s = S.new()
		s.combat = combat
		s.main = self
		s.set_type(int(types[i]))
		if i < hps.size():
			s.hp = int(hps[i])
		s.position = Vector3(cd["rally"][0], 0, cd["rally"][1])
		combat.add_child(s)
		combat.soldiers.append(s)
	var Cat = load("res://scripts/catapult.gd")
	for i in int(cd["catapults"]):
		var c = Cat.new()
		c.combat = combat
		c.position = Vector3(cd["rally"][0], 0, cd["rally"][1] + 2.0)
		combat.add_child(c)
		combat.catapults.append(c)
	combat.set_rally(Vector3(cd["rally"][0], 0, cd["rally"][1]))
	if city and d.has("city"):
		city.from_dict(d["city"])
	if ambience and d.has("weather"):
		ambience.from_dict(d["weather"])
	hunger_days = int(d.get("hunger", 0))
	food_variety = int(d.get("variety", 0))
	fed_day = int(d.get("fed_day", day))
	loading = false
	ui = quiet
	notify("Gra wczytana.", Color(0.75, 0.95, 0.65))



# ======================= MIASTO: CECHY, ZADOWOLENIE, PRZYROST =======================

## Miejsca w domach: 8 na start + 3 w każdym domu (dom poziomu wyższego – więcej).
func housing() -> int:
	var cap := 4 if start_small else 8     # obozowisko: 2 namioty po 2 miejsca
	for b in buildings:
		if b.done and b.kind == BuildingScript.Kind.HOUSE:
			cap += HOUSE_CAP[clampi(b.level, 1, 3) - 1]
	return cap


func _role_trait(v) -> int:
	if v in woodcutters or v in sawyers:
		return 0
	if v in foresters:
		return 1
	if v in carriers:
		return 4
	if v.get("home") is Node3D and v.home is Node3D and v.home.has_method("rush"):
		return BuildingScript.TRAIT.get(v.home.kind, 4)
	return 4


## Chleb, mięso i ryby w magazynie.
func food_stock() -> int:
	return storage.amount("bread") + storage.amount("meat") + storage.amount("fish")


## Na ile pełnych dób starczy jedzenia przy obecnej liczbie ludzi (1 porcja na osobę).
func food_days_left() -> int:
	var pop := maxi(population(), 1)
	return int(food_stock() / float(pop))


## Trzech osadników przy ognisku dostaje zapas, żeby pierwsze minuty nie były głodem.
func grant_starting_food() -> void:
	if not start_small:
		return
	for _i in 16:
		storage.receive("bread")


## Raz na dobę: każdy mieszkaniec zjada jedną porcję (najpierw chleb, potem mięso, potem ryby).
func _serve_meal() -> void:
	var need := population()
	fed_day = day
	if need <= 0:
		return
	var got := 0
	var types := 0
	for g in ["bread", "meat", "fish"]:
		var n := 0
		while got < need and storage.take(g):
			n += 1
			got += 1
		last_meal[g] = n
		if n > 0:
			types += 1
	food_variety = types
	if got >= need:
		hunger_days = 0
		return
	hunger_days += 1
	if hunger_days >= 4 and free_people > 0:
		free_people -= 1
		notify("Głodny mieszkaniec odszedł z osady. Potrzeba chleba, mięsa albo ryb.", Color(1.0, 0.5, 0.4))
	elif ui:
		notify("Nie starczyło jedzenia dla wszystkich (%d z %d porcji)." % [got, need], Color(1.0, 0.7, 0.4))


## Co 3 s: zadowolenie każdego mieszkańca dąży do celu zależnego od warunków w mieście.
func _city_tick(delta: float) -> void:
	recent_deaths = maxf(recent_deaths - delta / 120.0, 0.0)
	city_t -= delta
	if city_t > 0.0:
		return
	city_t = 3.0
	var pop := population()
	var reasons := []
	var base := 50.0
	if hunger_days >= 3:
		base -= 18.0
		reasons.append("−18 głód (od %d dni)" % hunger_days)
	elif hunger_days >= 2:
		base -= 10.0
		reasons.append("−10 głód")
	elif food_variety >= 2:
		base += 15.0
		reasons.append("+15 urozmaicone jedzenie (chleb oraz mięso albo ryby)")
	elif food_variety == 1 or food_stock() >= pop:
		base += 10.0
		reasons.append("+10 jest co jeść")
	elif day > 2 and food_stock() == 0:
		base -= 8.0
		reasons.append("−8 pusty spichlerz")
	if pop <= housing():
		base += 10.0
		reasons.append("+10 każdy ma dach nad głową")
	else:
		base -= 20.0
		reasons.append("−20 za mało domów")
	for b in buildings:
		if b.done and b.kind == BuildingScript.Kind.WELL:
			base += 8.0
			reasons.append("+8 studnia")
			break
	for b in buildings:
		if b.done and b.kind == BuildingScript.Kind.BELL:
			base += 4.0
			reasons.append("+4 dzwonnica (poczucie bezpieczeństwa)")
			break
	if count_done(BuildingScript.Kind.CATHEDRAL) > 0:
		base += 15.0
		reasons.append("+15 katedra")
	elif count_done(BuildingScript.Kind.CHURCH) > 0:
		base += 10.0
		reasons.append("+10 kościół")
	elif count_done(BuildingScript.Kind.CHAPEL) > 0:
		base += 6.0
		reasons.append("+6 kaplica")
	if count_done(BuildingScript.Kind.TAVERN) > 0:
		base += 5.0
		reasons.append("+5 karczma")
	if count_done(BuildingScript.Kind.MARKET) > 0:
		base += 4.0
		reasons.append("+4 targ")
	if combat.camp_cleared:
		base += 10.0
		reasons.append("+10 obóz bandytów zniszczony")
	if sim and sim.happy_bonus() > 0.0:
		base += sim.happy_bonus()
		reasons.append("+15 święto")
	if season() == 3:
		base -= 6.0
		reasons.append("−6 zima")
	if recent_deaths > 0.5:
		base -= 12.0 * minf(recent_deaths, 2.0)
		reasons.append("−%d żałoba po zmarłych" % int(12.0 * minf(recent_deaths, 2.0)))
	for b in buildings:
		if b.burning:
			base -= 10.0
			reasons.append("−10 pożar w mieście")
			break
	reasons.append("± praca zgodna z cechami (Siła w kamieniołomie, Rozum w kuźni…)")
	happy_reasons = reasons
	var total := 0.0
	var n := 0
	for v in all_villagers() + combat.soldiers:
		v.job_trait = _role_trait(v)
		var fit: float = (v.stats[v.job_trait] - 5) * 3.0 if not v.stats.is_empty() else 0.0
		var target := clampf(base + fit, 0.0, 100.0)
		v.happy = lerpf(v.happy, target, 0.15)
		total += v.happy
		n += 1
	happiness = total / maxf(n, 1)
	# przyrost: przybysze, gdy miasto zadowolone i są wolne miejsca
	growth_t += 3.0
	var fed_enough := hunger_days < 2
	if fed_enough and happiness >= 60.0 and pop < housing() and growth_t >= 60.0:
		growth_t = 0.0
		free_people += 1
		_assign_pending_roads()
		notify("Do bramy przybył wędrowiec i osiedla się w mieście (zadowolenie %d%%)." % int(happiness), Color(0.75, 0.95, 0.65))
	# dzieci w domach przy dużym zadowoleniu
	births_t += 3.0
	var houses := buildings.filter(func(b): return b.done and b.kind == BuildingScript.Kind.HOUSE).size()
	if fed_enough and houses > 0 and happiness >= 70.0 and pop < housing() and births_t >= 180.0 / houses:
		births_t = 0.0
		free_people += 1
		notify("W jednym z domów urodziło się dziecko. Ludność rośnie!", Color(0.95, 0.85, 0.40))
	# bardzo niezadowoleni odchodzą
	if happiness < 25.0 and free_people > 0 and randf() < 0.15:
		free_people -= 1
		notify("Niezadowolony mieszkaniec opuścił miasto. Zadbaj o chleb i domy!", Color(1.0, 0.5, 0.4))


## Przydział jak w Fallout Shelter: do budynku trafia mieszkaniec z najwyższą potrzebną cechą
## (zamiana z obecnym pracownikiem). Zwraca opis zamiany albo "".
func assign_best(b: Node3D) -> String:
	var ws := workers_of(b)
	if ws.is_empty():
		return ""
	var w = ws[0]
	var t: int = BuildingScript.TRAIT.get(b.kind, 4)
	var best = null
	var best_score: int = w.stats[t]
	for v in all_villagers():
		if v == w or v.stats.is_empty():
			continue
		# zysk tu minus strata tam, gdzie pracuje kandydat
		var their_t := _role_trait(v)
		var gain: float = v.stats[t] - w.stats[t] - 0.5 * (v.stats[their_t] - w.stats[their_t])
		if v.stats[t] > best_score and gain > 0.0:
			best_score = v.stats[t]
			best = v
	quest_flags["assigned"] = true
	if best == null:
		return ""
	var old: String = w.full_name
	w.swap_identity(best)
	var msg := "%s przechodzi do budynku %s (%s %d), a %s przejmuje jego dawną pracę." % [w.full_name, BuildingScript.NAMES[b.kind], w.TRAITS[t], w.stats[t], old]
	notify(msg, Color(0.75, 0.85, 1.0))
	return msg


# ======================= WŁADCA (E1) =======================

# ---------- obozowisko: skład pod gołym niebem → magazyn ----------
const WAREHOUSE_COST := {"plank": 6, "stone": 4}


func can_build_warehouse() -> bool:
	if storage.built:
		return false
	for g in WAREHOUSE_COST:
		if storage.amount(g) < WAREHOUSE_COST[g]:
			return false
	return true


## Skład zamienia się w magazyn z dachem (towary zostają na swoich miejscach).
func build_warehouse() -> bool:
	if not can_build_warehouse():
		return false
	for g in WAREHOUSE_COST:
		for i in WAREHOUSE_COST[g]:
			if g == "plank":
				storage.take_plank()
			else:
				storage.take(g)
	storage.set_built(true)
	renown += 3
	notify("Stanął magazyn z dachem – towary są pod dachem (+3 renomy).", Color(0.75, 0.95, 0.65))
	return true


# ---------- wolni mieszkańcy siedzą przy ognisku (widać ich) ----------
var idle_nodes: Array = []


func _sync_idle_people() -> void:
	var want := mini(free_people, 6) if start_small else 0
	while idle_nodes.size() > want:
		idle_nodes.pop_back().queue_free()
	while idle_nodes.size() < want:
		var i := idle_nodes.size()
		var v := VillagerScript.new()
		v.main = self
		v.female = i % 2 == 0
		var a := 2.4 + i * 0.9
		v.position = CAMPFIRE_POS + Vector3(cos(a) * 1.6, 0, sin(a) * 1.6)
		add_child(v)
		v._face(CAMPFIRE_POS)
		v.set_meta("t", "wolna osadniczka" if v.female else "wolny osadnik")
		idle_nodes.append(v)


## Władca, ognisko na start i obozowisko wędrowców.
func _setup_lord() -> void:
	hero = HeroScript.new()
	hero.name = "Hero"
	hero.main = self
	hero.position = Vector3(16.0, 0, 25.0)
	add_child(hero)
	territory.reveal(hero.position, 6.0)
	if start_small:
		_build_campfire(CAMPFIRE_POS, true)
		grant_starting_food()
		_sync_idle_people()
		# dwa namioty dla czterech osadników – śpią w nich, dopóki nie stanie dom
		for tp in [[CAMPFIRE_POS + Vector3(-2.6, 0, 0.4), 1.2], [CAMPFIRE_POS + Vector3(1.0, 0, 2.6), -0.4]]:
			var tn := MeshInstance3D.new()
			var tv: Dictionary = BuildingsGen.tent_voxels(rng)
			tn.mesh = VB.build_mesh(tv)
			tn.position = tp[0]
			tn.rotation.y = tp[1]
			add_child(tn)
			add_voxel_obstacles(tv, tn.transform)
			camp_tents.append(tn)
	# obozowisko wędrowców za granicą osady: namiot, ognisko, 2 wędrowców na start
	for t in trees.duplicate():
		if Vector2(t.position.x, t.position.z).distance_to(Vector2(VAGRANT_CAMP.x, VAGRANT_CAMP.z)) < 3.5 \
				or Vector2(t.position.x, t.position.z).distance_to(Vector2(CAMPFIRE_POS.x, CAMPFIRE_POS.z)) < (4.2 if start_small else 2.0):
			trees.erase(t)
			t.queue_free()
	_build_campfire(VAGRANT_CAMP, false)
	var tent := MeshInstance3D.new()
	var tvox: Dictionary = BuildingsGen.tent_voxels(rng)
	tent.mesh = VB.build_mesh(tvox)
	tent.position = VAGRANT_CAMP + Vector3(-1.6, 0, -1.2)
	tent.rotation.y = 0.5
	add_child(tent)
	add_voxel_obstacles(tvox, tent.transform)
	for i in 2:
		_spawn_vagrant()


func _build_campfire(at: Vector3, with_logs: bool) -> void:
	var fire := Node3D.new()
	fire.position = at
	var mi := MeshInstance3D.new()
	var fvox: Dictionary = BuildingsGen.campfire_voxels(rng, with_logs)
	mi.mesh = VB.build_mesh(fvox)
	fire.add_child(mi)
	var flames := MeshInstance3D.new()
	flames.mesh = VB.build_mesh(BuildingsGen.campfire_flames(), VB.glow_material())
	fire.add_child(flames)
	var sm := make_smoke()
	sm.position.y = 0.6
	fire.add_child(sm)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.66, 0.32)
	light.light_energy = 1.6
	light.omni_range = 4.5
	light.position.y = 0.6
	fire.add_child(light)
	add_child(fire)
	add_voxel_obstacles(fvox, fire.transform, 1)


func _spawn_vagrant() -> void:
	var v := VillagerScript.new()
	v.main = self
	var k := vagrants.size() + int(vagrant_t * 7.0)
	v.shirt = [Color(0.55, 0.50, 0.42), Color(0.48, 0.44, 0.36), Color(0.60, 0.52, 0.40)][k % 3]
	v.apron = Color(0.40, 0.33, 0.25)
	v.hat_color = [Color(0.35, 0.30, 0.24), Color(0.50, 0.42, 0.30), Color(0.42, 0.34, 0.26)][k % 3]
	v.trousers = Color(0.33, 0.29, 0.24)
	v.set_meta("t", "Wędrowiec")
	var a := TAU * float(vagrants.size()) / 3.0 + 0.6
	v.position = VAGRANT_CAMP + Vector3(cos(a), 0, sin(a)) * 1.4
	add_child(v)
	v._face(VAGRANT_CAMP)
	vagrants.append(v)


func _vagrant_tick(delta: float) -> void:
	vagrant_t += delta
	var every := 45.0 if count_done(BuildingScript.Kind.TAVERN) > 0 else 90.0
	if vagrants.size() < 3 and fmod(vagrant_t, every) < delta:
		_spawn_vagrant()
	if not camp_found and hero and hero.position.distance_to(VAGRANT_CAMP) < 9.0:
		camp_found = true
		notify("Obozowisko wędrowców! Podejdź i wciśnij F, żeby zwerbować kogoś za %d złota." % RECRUIT_COST, Color(0.95, 0.85, 0.40))
	# wjazd do nowej prowincji
	if hero and world:
		var hp: int = world.province_at(hero.position)
		if hp != hero_prov:
			if hero_prov != -1:
				var pr: Dictionary = world.provinces[hp]
				var what := ""
				match int(pr["owner"]):
					WorldChunks.Owner.FREE:
						what = "ziemia niczyja – postaw wieżę strażniczą, żeby ją zająć"
					WorldChunks.Owner.PLAYER:
						what = "Twoja prowincja"
					WorldChunks.Owner.VILLAGE:
						what = "ziemie wioski %s (%s)" % [pr["village"], pr["kind"]]
					WorldChunks.Owner.BANDITS:
						what = "teren bandytów – uważaj"
				notify("Prowincja %s: %s." % [pr["name"], what], Color(0.95, 0.85, 0.40))
			hero_prov = hp
	# namiestnik: gdy władca daleko, rządzi najmądrzejszy mieszkaniec
	steward_name = ""
	if hero and not lord_home():
		var best = null
		for v in all_villagers():
			if best == null or v.stats[2] > best.stats[2]:
				best = v
		if best:
			steward_name = best.full_name


## Władca w osadzie (blisko magazynu)?
func lord_home() -> bool:
	return hero == null or hero.position.distance_to(STORAGE_POS) <= HOME_RADIUS


## Mnożnik pracy: władca w osadzie +10%, za namiestnika –10%.
func lord_factor() -> float:
	if not range_limit or hero == null:
		return 1.0
	return 1.1 if lord_home() else 0.9


## Czy punkt jest w zasięgu rozkazów: władca (12 m) albo ukończona wieża strażnicza (9 m).
func in_command_range(p: Vector3) -> bool:
	if in_cave:
		return false
	if not range_limit or hero == null:
		return true
	if Vector2(p.x, p.z).distance_to(Vector2(hero.position.x, hero.position.z)) <= HeroScript.RANGE:
		return true
	for b in buildings:
		if b.done and b.kind == BuildingScript.Kind.TOWER and b.position.distance_to(p) <= 9.0:
			return true
		if b.done and b.kind == BuildingScript.Kind.TOWN_HALL and b.position.distance_to(p) <= 14.0:
			return true
		if b.done and b.kind == BuildingScript.Kind.CASTLE and b.position.distance_to(p) <= 20.0:
			return true
	return false


## Czy władca może tu stanąć (granice mapy, budynki, magazyn, chata, jezioro).
# ---------- kolizje władcy z przedmiotami ----------
const SOLID_CELL := 0.2          # siatka kolizji 20 cm
const HERO_R := 0.25             # promień władcy
var solid_cells := {}            # Vector2i -> liczba nakładek (płoty, namioty, drzewa świata…)
var chunk_solids := {}           # Vector2i kawałka -> lista kluczy solid_cells do zdjęcia przy wyładowaniu
var _solid_chunk := Vector2i.ZERO
var _solid_chunk_on := false


func _solid_key(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / SOLID_CELL), floori(z / SOLID_CELL))


## Kolizje dokładane przy wczytaniu kawałka świata – zdejmowane razem z nim.
func begin_chunk_solids(k: Vector2i) -> void:
	_solid_chunk = k
	_solid_chunk_on = true
	chunk_solids[k] = []


func end_chunk_solids() -> void:
	_solid_chunk_on = false


func clear_chunk_solids(k: Vector2i) -> void:
	if not chunk_solids.has(k):
		return
	for key in chunk_solids[k]:
		var n := int(solid_cells.get(key, 0)) - 1
		if n <= 0:
			solid_cells.erase(key)
		else:
			solid_cells[key] = n
	chunk_solids.erase(k)


func add_solid_point(x: float, z: float) -> void:
	var key := _solid_key(x, z)
	solid_cells[key] = int(solid_cells.get(key, 0)) + 1
	if _solid_chunk_on:
		chunk_solids[_solid_chunk].append(key)


## Przeszkoda z listy kostek (namiot, ognisko z ławkami, palisada, szałas): kolumny wyższe niż 20 cm.
func add_voxel_obstacles(vox: Dictionary, xf: Transform3D, min_y := 2, max_y := 18) -> void:
	for k in vox:
		if k.y < min_y or k.y > max_y:
			continue
		var wp := xf * (Vector3(k.x + 0.5, 0, k.z + 0.5) * VB.CUBE)
		add_solid_point(wp.x, wp.z)


## Przeszkoda prostokątna (budynek wioski), obrócona razem z budynkiem.
func add_rect_obstacle(xf: Transform3D, size: Vector2) -> void:
	var hx := size.x * 0.5 - 0.15
	var hz := size.y * 0.5 - 0.15
	var x := -hx
	while x <= hx:
		var z := -hz
		while z <= hz:
			var wp := xf * Vector3(x, 0, z)
			add_solid_point(wp.x, wp.z)
			z += SOLID_CELL * 0.7
		x += SOLID_CELL * 0.7


func _valley_solids() -> void:
	for c in WorldGen.solid_decor:
		add_solid_point(c.x, c.y)


func _hits_solid(v: Vector2) -> bool:
	var a := _solid_key(v.x - HERO_R, v.y - HERO_R)
	var b := _solid_key(v.x + HERO_R, v.y + HERO_R)
	for x in range(a.x, b.x + 1):
		for z in range(a.y, b.y + 1):
			if solid_cells.has(Vector2i(x, z)):
				return true
	return false


## Wysokość gruntu pod stopami (m). W dolinie łąka jest na 0; poza nią – powierzchnia terenu.
func ground_y(p: Vector3) -> float:
	if in_cave or world == null:
		return 0.0
	if Rect2(0, 0, MAP_SIZE, MAP_SIZE).has_point(Vector2(p.x, p.z)):
		return 0.0
	if world.on_bridge(p):
		return 0.0
	return world.surface_y(p.x, p.z)


func hero_walkable(p: Vector3) -> bool:
	var v := Vector2(p.x, p.z)
	if in_cave:
		return caves.walkable(p)
	if walls and hero and walls.blocking(hero.position, p, true) != null:
		return false
	if _hits_solid(v):
		return false
	# budynki gracza blokują także poza doliną (wieża postawiona w prowincji)
	for b in buildings:
		if b.footprint().grow(-0.15 + HERO_R).has_point(v):
			return false
	if not Rect2(0, 0, MAP_SIZE, MAP_SIZE).has_point(v):
		return world != null and world.walkable(p)
	for blk in BLOCKED:
		if blk.grow(-0.2 + HERO_R).has_point(v):
			return false
	for t in trees:
		if t.state == TreeScript.State.STANDING and Vector2(t.position.x, t.position.z).distance_to(v) < 0.3 + HERO_R:
			return false
	for r in rocks:
		if Vector2(r.position.x, r.position.z).distance_to(v) < r.radius * 0.8 + HERO_R:
			return false
	if WorldGen.lake_at(int(p.x * 10.0), int(p.z * 10.0)) == 1:
		return false
	if WorldGen.stream_blocks(p):
		return false          # strumień tylko przez most
	return true


## Czy w promieniu r jest woda (strumień, jezioro doliny albo rzeka / jezioro świata).
func near_water(c: Vector3, r: float) -> bool:
	for i in 16:
		for d in [r * 0.5, r]:
			var p: Vector3 = c + Vector3(cos(TAU * i / 16.0), 0, sin(TAU * i / 16.0)) * d
			if Rect2(0, 0, MAP_SIZE, MAP_SIZE).has_point(Vector2(p.x, p.z)):
				if WorldGen.is_stream_m(p) or WorldGen.lake_at(int(p.x * 10.0), int(p.z * 10.0)) != 0:
					return true
			elif world:
				var t: int = world.sample(p.x, p.z).x
				if t == WorldChunks.T.RIVER or t == WorldChunks.T.LAKE:
					return true
	return false


## Cios mieczem władcy (X): najbliższy wróg w łuku 120° przed nim (nie za plecami).
func hero_attack() -> bool:
	if hero == null or in_cave or hero.attack_cd > 0.0 or hero.hp <= 0:
		return false
	hero.attack_cd = 0.55
	hero.swing()
	var fwd := Vector3(-sin(hero.rotation.y), 0.0, -cos(hero.rotation.y))
	var best = null
	var bd := 1.9 if not hero.mounted else 2.4
	for e in combat.enemies():
		if e.hp <= 0:
			continue
		var to: Vector3 = e.position - hero.position
		to.y = 0.0
		var d: float = to.length()
		if d >= bd or d < 0.05:
			continue
		if fwd.dot(to / d) < 0.5:
			continue
		bd = d
		best = e
	if best == null:
		return false
	hero._face(best.position)
	best.hurt(maxi(1, int(round(hero.attack_power() / 4.0))))
	if ambience:
		ambience.play("hit", -6.0)
	if best.hp <= 0:
		hero.gain_xp(10)
	return true


## Władca padł w świecie: drużyna odnosi go do osady.
func _hero_down() -> void:
	var lost := gold / 5
	gold -= lost
	hero.hp = hero.max_hp() * 0.5
	hero.position = storage.drop_point() + Vector3(1.2, 0, 1.0)
	for w in combat.wolves:
		if w.target == hero:
			w.target = null
			w.state = w.State.RETURN
	for b in combat.bandits:
		if b.foe == hero:
			b.foe = null
	notify("Władca padł ranny! Drużyna zaniosła go do osady (–%d złota)." % lost, Color(1.0, 0.45, 0.35))


## Werbunek wędrowca za złoto (władca przy obozowisku).
func recruit_vagrant() -> bool:
	if vagrants.is_empty():
		notify("W obozowisku nie ma teraz nikogo. Wróć później.", Color(1.0, 0.7, 0.4))
		return false
	var cost := recruit_cost()
	if gold < cost:
		notify("Za mało złota: werbunek kosztuje %d." % cost, Color(1.0, 0.6, 0.4))
		return false
	gold -= cost
	var v = vagrants.pop_back()
	notify("%s dołącza do królestwa (–%d złota)." % [v.full_name.split(" ")[0], cost], Color(0.75, 0.95, 0.65))
	v.queue_free()
	free_people += 1
	_assign_pending_roads()
	return true


func _site_speed(node) -> float:
	if node != null and is_instance_valid(node) and node.has_method("level_work"):
		return node.level_work()
	return 1.0


## Rozbudowa domu albo budynku produkcyjnego. Zwraca true, gdy się udało.
func upgrade_house(b) -> bool:
	if b != null and b.kind in BuildingScript.UPGRADABLE:
		return upgrade_production(b)
	if b == null or b.kind != BuildingScript.Kind.HOUSE or not b.done or b.burning or b.level >= 3:
		return false
	if not in_command_range(b.position):
		notify("Podejdź władcą do domu, żeby zlecić rozbudowę.", Color(1.0, 0.7, 0.4))
		return false
	var cost: Dictionary = HOUSE_UPGRADE[b.level + 1]
	for g in cost:
		if storage.amount(g) < cost[g]:
			notify("Za mało materiałów: potrzeba %s." % upgrade_cost_text(b), Color(1.0, 0.6, 0.4))
			return false
	for g in cost:
		for i in cost[g]:
			storage.take(g)
	b.set_level(b.level + 1, building_meshes[BuildingScript.Kind.HOUSE])
	notify("Dom rozbudowany do poziomu %d: mieszka w nim teraz %d osób." % [b.level, HOUSE_CAP[b.level - 1]], Color(0.75, 0.95, 0.65))
	return true


func upgrade_cost_text(b) -> String:
	if b.level >= 3:
		return ""
	var cost: Dictionary = HOUSE_UPGRADE[b.level + 1] if b.kind == BuildingScript.Kind.HOUSE else BuildingScript.PROD_UPGRADE[b.level + 1]
	var parts := []
	for g in cost:
		parts.append("%d %s" % [cost[g], GOOD_NAMES[g]])
	return ", ".join(parts)


## Poziom 2 przyspiesza pracę, poziom 3 dokłada drugiego pracownika i zmienia model.
func upgrade_production(b) -> bool:
	if b == null or not (b.kind in BuildingScript.UPGRADABLE) or not b.done or b.burning or b.level >= 3:
		return false
	if not in_command_range(b.position):
		notify("Podejdź władcą do budynku, żeby zlecić ulepszenie.", Color(1.0, 0.7, 0.4))
		return false
	var cost: Dictionary = BuildingScript.PROD_UPGRADE[b.level + 1]
	for g in cost:
		if storage.amount(g) < cost[g]:
			notify("Za mało materiałów: potrzeba %s." % upgrade_cost_text(b), Color(1.0, 0.6, 0.4))
			return false
	for g in cost:
		for i in cost[g]:
			storage.take(g)
	var was := workers_of(b).size()
	b.set_level(b.level + 1, building_meshes[b.kind])
	if b.level == 3:
		spawn_worker_for(b)
	notify("%s – poziom %d. Praca ×%.2f%s." % [BuildingScript.NAMES[b.kind], b.level, b.level_work(), ", doszedł pracownik" if workers_of(b).size() > was else ""], Color(0.75, 0.95, 0.65))
	return true


# ======================= KAMIENIE MILOWE OSADY (E2) =======================

## Poziom, od którego można stawiać budynek (1 = od początku).
const UNLOCK := {14: 2, 16: 2, 19: 3, 20: 3, 15: 3, 17: 3, 18: 3, 21: 4, 22: 5, 23: 5, 24: 2, 25: 2, 26: 2, 27: 3}


func unlocked(kind: int) -> bool:
	return not gates or kind < 0 or UNLOCK.get(kind, 1) <= settlement_level


func count_done(kind: int) -> int:
	var n := 0
	for b in buildings:
		if b.done and b.kind == kind:
			n += 1
	return n


func daily_renown() -> int:
	var r := 0
	if count_done(BuildingScript.Kind.CHURCH) > 0:
		r += 3
	elif count_done(BuildingScript.Kind.CHAPEL) > 0:
		r += 1
	r += 2 * mini(count_done(BuildingScript.Kind.TOWN_HALL), 1)
	r += mini(count_done(BuildingScript.Kind.TAVERN), 1)
	r += 5 * mini(count_done(BuildingScript.Kind.CATHEDRAL), 1) + 3 * mini(count_done(BuildingScript.Kind.CASTLE), 1)
	return r


## Warunki awansu na poziom lvl (2–6): lista [opis, spełniony?].
func level_reqs(lvl: int) -> Array:
	var K = BuildingScript.Kind
	var pop := population()
	var houses := count_done(K.HOUSE)
	match lvl:
		2:
			return [["10 mieszkańców (%d)" % pop, pop >= 10], ["2 domy (%d)" % houses, houses >= 2], ["studnia", count_done(K.WELL) > 0]]
		3:
			return [["25 mieszkańców (%d)" % pop, pop >= 25], ["kaplica", count_done(K.CHAPEL) > 0], ["plac targowy", count_done(K.MARKET) > 0]]
		4:
			return [["60 mieszkańców (%d)" % pop, pop >= 60], ["kościół", count_done(K.CHURCH) > 0], ["mennica", count_done(K.MINT) > 0],
				["ratusz", count_done(K.TOWN_HALL) > 0], ["renoma 200 (%d)" % renown, renown >= 200]]
		5:
			return [["120 mieszkańców (%d)" % pop, pop >= 120], ["szkoła", count_done(K.SCHOOL) > 0], ["renoma 500 (%d)" % renown, renown >= 500],
				["mur kamienny ≥ 40 m (%d m)" % int(walls.stone_length()), walls.stone_length() >= 40.0], ["brama w murze", walls.has_gate()]]
		6:
			return [["200 mieszkańców (%d)" % pop, pop >= 200], ["katedra", count_done(K.CATHEDRAL) > 0], ["zamek", count_done(K.CASTLE) > 0],
				["3 insygnia dawnej korony (%d/3)" % story.insignia_count(), story.insignia_count() >= 3]]
	return []


## Co odblokowuje poziom lvl (nazwy budynków).
func level_unlocks(lvl: int) -> Array:
	var out := []
	for k in UNLOCK:
		if UNLOCK[k] == lvl:
			out.append(BuildingScript.NAMES[k])
	return out


func level_name() -> String:
	return LEVEL_NAMES[clampi(settlement_level, 1, 6) - 1]


func _level_tick(delta: float) -> void:
	level_t -= delta
	if level_t <= 0.0:
		level_t = 2.0
		if settlement_level < 6:
			var reqs := level_reqs(settlement_level + 1)
			if not reqs.is_empty() and reqs.all(func(r): return r[1]):
				level_up()
		if combat.camp_cleared and not quest_flags.get("camp_renown", false):
			quest_flags["camp_renown"] = true
			renown += 100
	# szkoła: co minutę ktoś zyskuje +1 Rozumu
	if count_done(BuildingScript.Kind.SCHOOL) > 0:
		school_t += delta
		if school_t >= 60.0:
			school_t = 0.0
			var learners := all_villagers().filter(func(v): return v.stats.size() == 5 and v.stats[2] < 10)
			if not learners.is_empty():
				learners.sort_custom(func(a, b): return a.stats[2] < b.stats[2])
				learners[0].stats[2] += 1


func level_up() -> void:
	settlement_level += 1
	renown += LEVEL_RENOWN[settlement_level - 1]
	gold += 20 * settlement_level
	var unl := level_unlocks(settlement_level)
	if dynasty:
		dynasty.write("Osada staje się: %s." % level_name())
	notify("AWANS! Twoja osada to teraz: %s. Renoma +%d, złoto +%d.%s" % [level_name(), LEVEL_RENOWN[settlement_level - 1], 20 * settlement_level,
		(" Nowe budowle: %s." % ", ".join(unl)) if not unl.is_empty() else ""], Color(1.0, 0.86, 0.35))
	if story:
		story.on_level(settlement_level)
	if sfx:
		sfx.play("fanfare")
	if ui:
		ui.show_level_banner()


# ======================= ŚWIAT I PROWINCJE (E3) =======================

## Wieża w wolnej prowincji: prowincja przechodzi na gracza.
func claim_province(p: Vector3) -> bool:
	if world == null:
		return false
	var pi: int = world.province_at(p)
	var pr: Dictionary = world.provinces[pi]
	if pr["owner"] != WorldChunks.Owner.FREE:
		return false
	pr["owner"] = WorldChunks.Owner.PLAYER
	renown += 25
	world.refresh_map_owners()
	notify("Prowincja %s należy teraz do Ciebie! Renoma +25." % pr["name"], Color(1.0, 0.86, 0.35))
	if dynasty:
		dynasty.write("Prowincja %s przyłączona do królestwa." % pr["name"])
	return true


func owned_provinces() -> int:
	if world == null:
		return 1
	return world.provinces.filter(func(p): return p["owner"] == WorldChunks.Owner.PLAYER).size()


func in_river(p: Vector3) -> bool:
	if Rect2(0, 0, MAP_SIZE, MAP_SIZE).has_point(Vector2(p.x, p.z)):
		return false        # strumień doliny: tylko most (brodzić nie można)
	return world != null and world.is_river(p)


# ---------- strumień doliny: przejście tylko przez most (albo dookoła źródła na północy) ----------

## -1 = zachodni brzeg strumienia, 1 = wschodni, 0 = poza strumieniem (na północ od źródła albo poza doliną).
func stream_side(p: Vector3) -> int:
	if p.z < 6.3 or p.z > MAP_SIZE or p.x < 0.0 or p.x > MAP_SIZE:
		return 0
	return -1 if p.x * 10.0 < WorldGen.stream_center(int(p.z * 10.0)) else 1


## Najbliższy punkt na drodze do celu za strumieniem: wejście na most, drugi koniec mostu
## albo obejście źródła na północy. Gdy nie trzeba przechodzić – sam cel.
func via_bridge(from: Vector3, to: Vector3) -> Vector3:
	var sf := stream_side(from)
	var st := stream_side(to)
	var br := WorldGen.bridge_rect_m()
	var bz := br.get_center().y
	var west := Vector3(br.position.x - 0.2, 0, bz)
	var east := Vector3(br.end.x + 0.2, 0, bz)
	var sc := WorldGen.stream_center(WorldGen.STREAM_START_Z) / 10.0
	# na moście: idź do końca po stronie celu (nie schodź z pomostu bokiem)
	var fv := Vector2(from.x, from.z)
	if br.grow(0.4).has_point(Vector2(to.x, to.z)) and br.grow(0.4).has_point(fv):
		return to           # cel jest na samym moście
	if br.has_point(fv):
		if st != 0:
			return east if st == 1 else west
		return east if to.x > from.x else west
	if br.grow(0.3).has_point(fv) and st != 0 and sf != st:
		return east if st == 1 else west
	# na północ od źródła: najpierw obejdź źródło po stronie celu
	if sf == 0 and st != 0 and from.z < 6.3 and Rect2(-2, -2, MAP_SIZE + 4, MAP_SIZE + 4).has_point(Vector2(from.x, from.z)):
		var fs := -1 if from.x < sc else 1
		var corner := Vector3(sc + 1.0 * st, 0, 5.4)
		if fs != st and from.distance_to(corner) > 0.05:
			return corner
		return to
	# cel na północ od źródła, a idziemy z doliny: wyjdź na północ po swojej stronie
	if st == 0 and sf != 0 and to.z < 6.3 and to.x > -2.0 and to.x < MAP_SIZE + 2.0:
		var ts := -1 if to.x < sc else 1
		if ts != sf:
			return Vector3(sc + 1.0 * sf, 0, 5.4)
		return to
	if sf == 0 or st == 0 or sf == st:
		return _along_bank(from, to, sf)
	var near_end := west if sf == -1 else east
	var far_end := east if sf == -1 else west
	var up := Vector3(sc + 1.0 * sf, 0, 5.4)
	var by_bridge := from.distance_to(near_end) + near_end.distance_to(far_end) + far_end.distance_to(to)
	var by_spring := from.distance_to(up) + 2.0 + Vector3(sc + 1.0 * st, 0, 5.4).distance_to(to)
	if by_spring < by_bridge:
		return _along_bank(from, up, sf)
	return _along_bank(from, near_end, sf)


## Strumień się wije: gdy prosta droga do celu zahacza o wodę, idź brzegiem (1,2 m od nurtu).
func _along_bank(from: Vector3, to: Vector3, side: int) -> Vector3:
	if side == 0:
		return to
	var d := Vector2(to.x - from.x, to.z - from.z)
	var n := int(minf(d.length(), 6.0) / 0.25)
	var clear := true
	for i in range(1, n + 1):
		var p := from + Vector3(d.x, 0, d.y).normalized() * (i * 0.25)
		if p.z >= 6.3 and (WorldGen.is_stream_m(p) or stream_side(p) != side):
			clear = false
			break
	if clear:
		return to
	var z2 := from.z + clampf(to.z - from.z, -1.2, 1.2)
	var x2 := WorldGen.stream_center(int(z2 * 10.0)) / 10.0 + side * 1.2
	if side == 1:
		x2 = maxf(x2, from.x if absf(to.z - from.z) > 1.2 else x2)
	else:
		x2 = minf(x2, from.x if absf(to.z - from.z) > 1.2 else x2)
	return Vector3(x2, 0, z2)


# ======================= JASKINIE I WŁADCA (E4) =======================

func recruit_cost() -> int:
	return RECRUIT_COST - (2 if hero and hero.traits.has("Kupiecki zmysł") else 0)


## Budowniczy: budowa w zasięgu władcy szybciej.
func build_factor(b) -> float:
	var f := 1.0
	if hero and hero.traits.has("Budowniczy") and not in_cave and hero.position.distance_to(b.position) <= HeroScript.RANGE:
		f *= 1.25
	if dynasty and dynasty.legacies.has("Ród budowniczych"):
		f *= 1.15
	return f


## Klawisz F: wyjście/kopanie w jaskini, wejście do jaskini, werbunek.
func interact() -> void:
	if hero == null:
		return
	if in_cave:
		if caves.at_exit():
			caves.leave()
		elif not caves.mine():
			notify("Wyjście z jaskini jest przy palenisku w pierwszej komnacie.", Color(0.95, 0.85, 0.40))
		return
	var ci: int = caves.near_entrance(hero.position)
	if ci != -1:
		caves.enter(ci)
		return
	if hero.position.distance_to(VAGRANT_CAMP) < 4.0:
		recruit_vagrant()


func set_cave_mode(on: bool) -> void:
	in_cave = on
	if world:
		world.streaming = stream_world and not on
	env.background_mode = Environment.BG_COLOR if on else Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if on else Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if on else Environment.REFLECTION_SOURCE_BG
	env.background_color = Color(0.02, 0.02, 0.03)
	rig.bounds = Rect2(-1000, -1000, 8000, 8000) if on else WORLD
	if on:
		cancel_placing()
	_apply_daylight()


# ======================= ŻYWY ŚWIAT (E5) =======================

func add_ambush_marker(wagon: Node3D) -> void:
	remove_ambush_marker()
	ambush_marker = Node3D.new()
	var v := {}
	for y in 60:
		v[Vector3i(0, y, 0)] = Color(0.35, 0.22, 0.12)
	for y in range(46, 60):
		for x in range(1, 12):
			v[Vector3i(x, y, 0)] = Color(0.85, 0.12, 0.10)
	var mi := MeshInstance3D.new()
	mi.mesh = VB.build_mesh(v)
	ambush_marker.add_child(mi)
	ambush_marker.position = wagon.position + Vector3(1.5, 0, 0)
	add_child(ambush_marker)
	wagon.reparent(ambush_marker)


func remove_ambush_marker() -> void:
	if ambush_marker:
		ambush_marker.queue_free()
		ambush_marker = null


## Mariaż z rodem wioski (pełna dynastia: dynasty.gd, etap E7).
func propose_marriage(i: int) -> bool:
	if dynasty == null:
		return false
	return dynasty.propose(i)


# ======================= MURY I WOJNA (E6) =======================

func _wall_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT) or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
		cancel_placing()
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventMouseMotion or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)):
		return
	var p = _mouse_ground(event.position)
	if p == null:
		return
	var pv := Vector3(snappedf(p.x, 0.1), 0, snappedf(p.z, 0.1))
	if placing == WALL_MODE:
		# przyciąganie do końców istniejących odcinków
		for sg in walls.segs:
			for e in [sg["a"], sg["b"]]:
				if (e as Vector3).distance_to(pv) < 0.8:
					pv = e
		if event is InputEventMouseMotion:
			if wall_start != null:
				var ok: bool = walls.can_build(wall_start, pv) == ""
				road_ghost.mesh = logistics.road_mesh(PackedVector3Array([wall_start, pv]))
				road_ghost.position.y = 0.05
				road_ghost.material_override = ghost_ok_mat if ok else ghost_bad_mat
			return
		if wall_start == null:
			wall_start = pv
		elif not walls.build(wall_start, pv, wall_level).is_empty():
			wall_start = pv
			road_ghost.mesh = null
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		return
	match placing:
		GATE_MODE:
			walls.make_gate(pv)
		WTOWER_MODE:
			walls.add_tower(pv)
		WUP_MODE:
			walls.upgrade(pv)
	cancel_placing()
	get_viewport().set_input_as_handled()


func start_wall(level: int) -> void:
	wall_level = level
	start_placing(WALL_MODE)


# ======================= USTAWIENIA I DŹWIĘK (E8) =======================

func settings_static(sd: int, th: float, yd: int) -> void:
	world_seed = sd
	s_threat = th
	s_year_days = yd
