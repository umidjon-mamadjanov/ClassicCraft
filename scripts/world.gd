extends Node3D
## Offline, seed-based voxel world. Blocks are stored locally in memory and rendered by chunk.

const WORLD_SIZE := 64
const WORLD_HEIGHT := 24
const CHUNK_SIZE := 16
const PLAYER_SCRIPT := preload("res://scripts/player.gd")

const BLOCK_AIR := 0
const BLOCK_GRASS := 1
const BLOCK_DIRT := 2
const BLOCK_STONE := 3

@export var world_seed: int = 2009
@export_range(0.0, 1.0, 0.01) var terrain_roughness := 0.32

var blocks: Dictionary = {}
var chunk_nodes: Dictionary = {}
var selected_block_type: int = BLOCK_GRASS
var inventory: Dictionary = {}
var block_atlas: Texture2D

func _ready() -> void:
    _create_environment()
    block_atlas = _create_block_atlas()
    world_seed = get_node("/root/GameSession").world_seed
    if get_node("/root/GameSession").load_existing:
        if not load_world():
            _generate_world()
    else:
        _generate_world()
    get_node("/root/GameSession").load_existing = true
    _build_all_chunks()
    _spawn_player()

func _create_environment() -> void:
    var sun := DirectionalLight3D.new()
    sun.name = "Sun"
    sun.rotation_degrees = Vector3(-52.0, -32.0, 0.0)
    sun.light_energy = 1.15
    sun.shadow_enabled = true
    add_child(sun)

    var world_environment := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_COLOR
    environment.background_color = Color(0.53, 0.75, 0.92)
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.72, 0.78, 0.86)
    environment.ambient_light_energy = 0.75
    world_environment.environment = environment
    add_child(world_environment)

func _generate_world() -> void:
    var noise := FastNoiseLite.new()
    noise.seed = world_seed
    noise.frequency = terrain_roughness * 0.035
    noise.fractal_octaves = 3
    noise.fractal_gain = 0.48

    for x in range(WORLD_SIZE):
        for z in range(WORLD_SIZE):
            var sample := noise.get_noise_2d(float(x), float(z))
            var surface_y := 4 + int(round((sample + 1.0) * 3.5))
            for y in range(surface_y + 1):
                var block_type := BLOCK_STONE
                if y == surface_y:
                    block_type = BLOCK_GRASS
                elif y >= surface_y - 3:
                    block_type = BLOCK_DIRT
                blocks[Vector3i(x, y, z)] = block_type

func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
        save_world()

func save_world() -> bool:
    var records: Array = []
    for cell in blocks.keys():
        var block_position: Vector3i = cell
        records.append([block_position.x, block_position.y, block_position.z, int(blocks[cell])])

    var inventory_records: Array = []
    for block_type in inventory.keys():
        inventory_records.append([int(block_type), int(inventory[block_type])])

    var payload := {
        "format": 1,
        "world_name": get_node("/root/GameSession").world_name,
        "seed": world_seed,
        "selected_block": selected_block_type,
        "blocks": records,
        "inventory": inventory_records
    }
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://worlds"))
    var file := FileAccess.open(get_node("/root/GameSession").save_path, FileAccess.WRITE)
    if file == null:
        push_error("ClassicCraft: could not open world save file.")
        return false
    file.store_string(JSON.stringify(payload))
    file.close()
    return true

func load_world() -> bool:
    if not FileAccess.file_exists(get_node("/root/GameSession").save_path):
        return false
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(get_node("/root/GameSession").save_path))
    if typeof(parsed) != TYPE_DICTIONARY or int(parsed.get("format", 0)) != 1:
        push_warning("ClassicCraft: save file is invalid or uses an unsupported format.")
        return false
    var records: Variant = parsed.get("blocks", [])
    if typeof(records) != TYPE_ARRAY:
        return false

    var loaded_blocks: Dictionary = {}
    for record in records:
        if typeof(record) == TYPE_ARRAY and record.size() == 4:
            var cell := Vector3i(int(record[0]), int(record[1]), int(record[2]))
            var block_type := int(record[3])
            if cell.x >= 0 and cell.x < WORLD_SIZE and cell.y >= 0 and cell.y < WORLD_HEIGHT and cell.z >= 0 and cell.z < WORLD_SIZE and block_type in [BLOCK_GRASS, BLOCK_DIRT, BLOCK_STONE]:
                loaded_blocks[cell] = block_type

    var loaded_inventory: Dictionary = {}
    var inventory_records: Variant = parsed.get("inventory", [])
    if typeof(inventory_records) == TYPE_ARRAY:
        for record in inventory_records:
            if typeof(record) == TYPE_ARRAY and record.size() == 2:
                var item_type := int(record[0])
                var item_count := int(record[1])
                if item_type in [BLOCK_GRASS, BLOCK_DIRT, BLOCK_STONE] and item_count > 0 and item_count <= 64:
                    loaded_inventory[item_type] = item_count

    blocks = loaded_blocks
    inventory = loaded_inventory
    world_seed = int(parsed.get("seed", world_seed))
    get_node("/root/GameSession").world_seed = world_seed
    get_node("/root/GameSession").world_name = str(parsed.get("world_name", get_node("/root/GameSession").world_name))
    selected_block_type = int(parsed.get("selected_block", BLOCK_GRASS))
    if selected_block_type not in [BLOCK_GRASS, BLOCK_DIRT, BLOCK_STONE]:
        selected_block_type = BLOCK_GRASS
    return true

func rebuild_world() -> void:
    for node in chunk_nodes.values():
        if is_instance_valid(node):
            node.free()
    chunk_nodes.clear()
    _build_all_chunks()

func _build_all_chunks() -> void:
    for cx in range(ceili(float(WORLD_SIZE) / CHUNK_SIZE)):
        for cz in range(ceili(float(WORLD_SIZE) / CHUNK_SIZE)):
            _rebuild_chunk(Vector2i(cx, cz))

func _rebuild_chunk(chunk_coord: Vector2i) -> void:
    if chunk_nodes.has(chunk_coord):
        var old_node: Node3D = chunk_nodes[chunk_coord]
        chunk_nodes.erase(chunk_coord)
        old_node.free()

    var origin_x := chunk_coord.x * CHUNK_SIZE
    var origin_z := chunk_coord.y * CHUNK_SIZE
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    for x in range(origin_x, mini(origin_x + CHUNK_SIZE, WORLD_SIZE)):
        for z in range(origin_z, mini(origin_z + CHUNK_SIZE, WORLD_SIZE)):
            for y in range(WORLD_HEIGHT):
                var cell := Vector3i(x, y, z)
                if not blocks.has(cell):
                    continue
                _append_block_faces(surface, cell, int(blocks[cell]))

    surface.generate_normals()
    var mesh := surface.commit()
    if mesh == null or mesh.get_surface_count() == 0:
        return

    var material := StandardMaterial3D.new()
    material.vertex_color_use_as_albedo = true
    material.albedo_texture = block_atlas
    material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
    material.roughness = 1.0
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    mesh.surface_set_material(0, material)

    var chunk_root := Node3D.new()
    chunk_root.name = "Chunk_%d_%d" % [chunk_coord.x, chunk_coord.y]
    add_child(chunk_root)

    var mesh_instance := MeshInstance3D.new()
    mesh_instance.name = "TerrainMesh"
    mesh_instance.mesh = mesh
    chunk_root.add_child(mesh_instance)

    var body := StaticBody3D.new()
    body.name = "TerrainCollision"
    body.collision_layer = 1
    body.collision_mask = 1
    chunk_root.add_child(body)

    # Use stable box colliders for each solid terrain column. The rendered
    # triangle mesh remains visual-only; this avoids mobile trimesh floor
    # tunnelling and gives CharacterBody3D a continuous walkable surface.
    for x in range(origin_x, mini(origin_x + CHUNK_SIZE, WORLD_SIZE)):
        for z in range(origin_z, mini(origin_z + CHUNK_SIZE, WORLD_SIZE)):
            var top_y := -1
            for y in range(WORLD_HEIGHT - 1, -1, -1):
                if blocks.has(Vector3i(x, y, z)):
                    top_y = y
                    break
            if top_y < 0:
                continue
            var column_shape := BoxShape3D.new()
            column_shape.size = Vector3(1.0, float(top_y + 1), 1.0)
            var column_collision := CollisionShape3D.new()
            column_collision.shape = column_shape
            column_collision.position = Vector3(float(x) + 0.5, float(top_y + 1) * 0.5, float(z) + 0.5)
            body.add_child(column_collision)

    chunk_nodes[chunk_coord] = chunk_root

func _append_block_faces(surface: SurfaceTool, cell: Vector3i, block_type: int) -> void:
    var x := float(cell.x)
    var y := float(cell.y)
    var z := float(cell.z)
    var base_color := _block_color(block_type)
    var side_color := Color(0.43, 0.29, 0.17) if block_type == BLOCK_GRASS else base_color

    if not blocks.has(cell + Vector3i.UP):
        _quad(surface, Vector3(x,y+1,z), Vector3(x+1,y+1,z), Vector3(x+1,y+1,z+1), Vector3(x,y+1,z+1), Vector3.UP, base_color, block_type)
    if not blocks.has(cell + Vector3i.DOWN):
        _quad(surface, Vector3(x,y,z+1), Vector3(x+1,y,z+1), Vector3(x+1,y,z), Vector3(x,y,z), Vector3.DOWN, base_color, BLOCK_DIRT if block_type == BLOCK_GRASS else block_type)
    if not blocks.has(cell + Vector3i.RIGHT):
        _quad(surface, Vector3(x+1,y,z), Vector3(x+1,y,z+1), Vector3(x+1,y+1,z+1), Vector3(x+1,y+1,z), Vector3.RIGHT, side_color, BLOCK_DIRT if block_type == BLOCK_GRASS else block_type)
    if not blocks.has(cell + Vector3i.LEFT):
        _quad(surface, Vector3(x,y,z+1), Vector3(x,y,z), Vector3(x,y+1,z), Vector3(x,y+1,z+1), Vector3.LEFT, side_color, BLOCK_DIRT if block_type == BLOCK_GRASS else block_type)
    if not blocks.has(cell + Vector3i.BACK):
        _quad(surface, Vector3(x+1,y,z+1), Vector3(x,y,z+1), Vector3(x,y+1,z+1), Vector3(x+1,y+1,z+1), Vector3.BACK, side_color, BLOCK_DIRT if block_type == BLOCK_GRASS else block_type)
    if not blocks.has(cell + Vector3i.FORWARD):
        _quad(surface, Vector3(x,y,z), Vector3(x+1,y,z), Vector3(x+1,y+1,z), Vector3(x,y+1,z), Vector3.FORWARD, side_color, BLOCK_DIRT if block_type == BLOCK_GRASS else block_type)

func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, expected_normal: Vector3, color: Color, texture_block_type: int) -> void:
    var winding := (b - a).cross(c - a).dot(expected_normal)
    var vertices: Array[Vector3]
    var uvs: Array[Vector2]
    if winding >= 0.0:
        vertices = [a, b, c, a, c, d]
        uvs = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]
    else:
        vertices = [a, d, c, a, c, b]
        uvs = [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(1, 0)]

    var atlas_u := (float(texture_block_type - 1) * 16.0 + 0.5) / 48.0
    var atlas_v := 0.5 / 16.0
    for index in range(vertices.size()):
        surface.set_color(color)
        surface.set_uv(Vector2(atlas_u + uvs[index].x * (15.0 / 48.0), atlas_v + uvs[index].y * (15.0 / 16.0)))
        surface.add_vertex(vertices[index])


func _create_block_atlas() -> Texture2D:
    var image := Image.create(48, 16, false, Image.FORMAT_RGBA8)
    var palettes := {
        BLOCK_GRASS: [Color(0.30, 0.58, 0.20), Color(0.36, 0.66, 0.24), Color(0.25, 0.51, 0.17)],
        BLOCK_DIRT: [Color(0.42, 0.27, 0.15), Color(0.48, 0.32, 0.19), Color(0.36, 0.22, 0.12)],
        BLOCK_STONE: [Color(0.43, 0.45, 0.47), Color(0.51, 0.52, 0.53), Color(0.38, 0.40, 0.42)]
    }
    for block_type in [BLOCK_GRASS, BLOCK_DIRT, BLOCK_STONE]:
        var palette: Array = palettes[block_type]
        for y in range(16):
            for x in range(16):
                var pattern := posmod(x * 17 + y * 31 + block_type * 13 + x * y * 3, 17)
                var shade_index := 0
                if pattern >= 12:
                    shade_index = 1
                elif pattern <= 3:
                    shade_index = 2
                image.set_pixel((block_type - 1) * 16 + x, y, palette[shade_index])
    return ImageTexture.create_from_image(image)

func _block_color(block_type: int) -> Color:
    match block_type:
        BLOCK_GRASS:
            return Color(0.34, 0.64, 0.25)
        BLOCK_DIRT:
            return Color(0.43, 0.29, 0.17)
        BLOCK_STONE:
            return Color(0.48, 0.49, 0.50)
        _:
            return Color.WHITE

func set_selected_block(block_type: int) -> void:
    if block_type in [BLOCK_GRASS, BLOCK_DIRT, BLOCK_STONE]:
        selected_block_type = block_type

func get_inventory_count(block_type: int) -> int:
    return int(inventory.get(block_type, 0))

func break_block(hit_position: Vector3, hit_normal: Vector3) -> int:
    var cell := Vector3i((hit_position - hit_normal * 0.02).floor())
    if not blocks.has(cell):
        return BLOCK_AIR
    var block_type := int(blocks[cell])
    if get_inventory_count(block_type) >= 64:
        return BLOCK_AIR
    blocks.erase(cell)
    inventory[block_type] = get_inventory_count(block_type) + 1
    _refresh_cell_chunks(cell)
    return block_type

func place_block(hit_position: Vector3, hit_normal: Vector3, player_position: Vector3) -> bool:
    var cell := Vector3i((hit_position + hit_normal * 0.02).floor())
    if cell.y < 0 or cell.y >= WORLD_HEIGHT:
        return false
    if cell.x < 0 or cell.x >= WORLD_SIZE or cell.z < 0 or cell.z >= WORLD_SIZE:
        return false
    if blocks.has(cell) or get_inventory_count(selected_block_type) <= 0:
        return false
    # Prevent placing inside the player's capsule, but allow adjacent ground
    # placement. A center-distance check was overly restrictive near the player.
    var player_min := player_position + Vector3(-0.34, 0.0, -0.34)
    var player_max := player_position + Vector3(0.34, 1.8, 0.34)
    var block_min := Vector3(cell)
    var block_max := block_min + Vector3.ONE
    var overlaps_player := (
        block_min.x < player_max.x and block_max.x > player_min.x
        and block_min.y < player_max.y and block_max.y > player_min.y
        and block_min.z < player_max.z and block_max.z > player_min.z
    )
    if overlaps_player:
        return false
    blocks[cell] = selected_block_type
    var remaining := get_inventory_count(selected_block_type) - 1
    if remaining == 0:
        inventory.erase(selected_block_type)
    else:
        inventory[selected_block_type] = remaining
    _refresh_cell_chunks(cell)
    return true

func _refresh_cell_chunks(cell: Vector3i) -> void:
    var chunk_x := floori(float(cell.x) / float(CHUNK_SIZE))
    var chunk_z := floori(float(cell.z) / float(CHUNK_SIZE))
    var coords: Array[Vector2i] = [Vector2i(chunk_x, chunk_z)]
    if cell.x % CHUNK_SIZE == 0:
        coords.append(Vector2i(chunk_x - 1, chunk_z))
    elif cell.x % CHUNK_SIZE == CHUNK_SIZE - 1:
        coords.append(Vector2i(chunk_x + 1, chunk_z))
    if cell.z % CHUNK_SIZE == 0:
        coords.append(Vector2i(chunk_x, chunk_z - 1))
    elif cell.z % CHUNK_SIZE == CHUNK_SIZE - 1:
        coords.append(Vector2i(chunk_x, chunk_z + 1))
    for coord in coords:
        if coord.x >= 0 and coord.y >= 0 and coord.x * CHUNK_SIZE < WORLD_SIZE and coord.y * CHUNK_SIZE < WORLD_SIZE:
            _rebuild_chunk(coord)

func _spawn_player() -> void:
    var player := CharacterBody3D.new()
    player.set_script(PLAYER_SCRIPT)
    player.name = "Player"
    player.position = Vector3(WORLD_SIZE / 2.0, 18.0, WORLD_SIZE / 2.0)
    add_child(player)
