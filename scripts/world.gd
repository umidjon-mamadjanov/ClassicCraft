extends Node3D
## First playable terrain prototype. The world is generated locally and needs no server.

const WORLD_SIZE := 32
const PLAYER_SCENE := preload("res://scripts/player.gd")

@export var world_seed: int = 2009
@export_range(0.0, 1.0, 0.01) var terrain_roughness := 0.32

func _ready() -> void:
    _create_environment()
    _generate_terrain()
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

func _height_at(noise: FastNoiseLite, x: int, z: int) -> int:
    var sample := noise.get_noise_2d(float(x), float(z))
    return 4 + int(round((sample + 1.0) * 3.5))

func _generate_terrain() -> void:
    var noise := FastNoiseLite.new()
    noise.seed = world_seed
    noise.frequency = terrain_roughness * 0.035
    noise.fractal_octaves = 3
    noise.fractal_gain = 0.48

    var heights: Array = []
    for x in range(WORLD_SIZE):
        var column: Array[int] = []
        for z in range(WORLD_SIZE):
            column.append(_height_at(noise, x, z))
        heights.append(column)

    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    var grass := Color(0.34, 0.64, 0.25)
    var dirt := Color(0.43, 0.29, 0.17)
    var stone := Color(0.48, 0.49, 0.50)

    for x in range(WORLD_SIZE):
        for z in range(WORLD_SIZE):
            var h: int = heights[x][z]
            var top_color := grass if h >= 4 else stone

            # Top face.
            _add_quad(surface,
                Vector3(x, h, z),
                Vector3(x + 1, h, z),
                Vector3(x + 1, h, z + 1),
                Vector3(x, h, z + 1),
                top_color)

            # Exposed sides only: no hidden internal cube faces are rendered.
            var west: int = heights[maxi(x - 1, 0)][z] if x > 0 else 0
            var east: int = heights[mini(x + 1, WORLD_SIZE - 1)][z] if x < WORLD_SIZE - 1 else 0
            var north: int = heights[x][maxi(z - 1, 0)] if z > 0 else 0
            var south: int = heights[x][mini(z + 1, WORLD_SIZE - 1)] if z < WORLD_SIZE - 1 else 0

            if west < h:
                _add_quad(surface, Vector3(x, west, z + 1), Vector3(x, west, z),
                    Vector3(x, h, z), Vector3(x, h, z + 1), dirt)
            if east < h:
                _add_quad(surface, Vector3(x + 1, east, z), Vector3(x + 1, east, z + 1),
                    Vector3(x + 1, h, z + 1), Vector3(x + 1, h, z), dirt)
            if north < h:
                _add_quad(surface, Vector3(x, north, z), Vector3(x + 1, north, z),
                    Vector3(x + 1, h, z), Vector3(x, h, z), dirt)
            if south < h:
                _add_quad(surface, Vector3(x + 1, south, z + 1), Vector3(x, south, z + 1),
                    Vector3(x, h, z + 1), Vector3(x + 1, h, z + 1), dirt)

    surface.generate_normals()
    var terrain_mesh := surface.commit()
    var material := StandardMaterial3D.new()
    material.vertex_color_use_as_albedo = true
    material.roughness = 1.0
    terrain_mesh.surface_set_material(0, material)

    var terrain := MeshInstance3D.new()
    terrain.name = "GeneratedTerrain"
    terrain.mesh = terrain_mesh
    add_child(terrain)

    var body := StaticBody3D.new()
    body.name = "TerrainCollision"
    var collision := CollisionShape3D.new()
    collision.shape = terrain_mesh.create_trimesh_shape()
    body.add_child(collision)
    add_child(body)

func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
    # Reverse winding so the generated normals face outwards (including the top).
    st.set_color(color)
    st.add_vertex(a)
    st.set_color(color)
    st.add_vertex(d)
    st.set_color(color)
    st.add_vertex(c)
    st.set_color(color)
    st.add_vertex(a)
    st.set_color(color)
    st.add_vertex(c)
    st.set_color(color)
    st.add_vertex(b)

func _spawn_player() -> void:
    var player := CharacterBody3D.new()
    player.set_script(PLAYER_SCENE)
    player.name = "Player"
    player.position = Vector3(WORLD_SIZE / 2.0, 16.0, WORLD_SIZE / 2.0)
    add_child(player)
