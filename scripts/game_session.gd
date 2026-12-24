extends Node
## Shared settings passed from the menu to the active world.

var world_name: String = "My World"
var world_seed: int = 2009
var save_path: String = "user://worlds/my_world.json"
var load_existing: bool = false

func create_world(display_name: String, seed_value: int) -> void:
    world_name = display_name.strip_edges()
    if world_name.is_empty():
        world_name = "My World"
    world_seed = seed_value
    load_existing = false

    var directory := DirAccess.open("user://worlds")
    if directory == null:
        DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://worlds"))

    var slug := _make_slug(world_name)
    var candidate := "user://worlds/%s.json" % slug
    var suffix := 2
    while FileAccess.file_exists(candidate):
        candidate = "user://worlds/%s_%d.json" % [slug, suffix]
        suffix += 1
    save_path = candidate

func open_world(path: String, display_name: String, seed_value: int) -> void:
    save_path = path
    world_name = display_name
    world_seed = seed_value
    load_existing = true

func _make_slug(value: String) -> String:
    var slug := value.to_lower()
    var regex := RegEx.new()
    regex.compile("[^a-z0-9_-]+")
    slug = regex.sub(slug, "_", true).strip_edges()
    slug = slug.trim_prefix("_").trim_suffix("_")
    if slug.is_empty():
        slug = "world"
    return slug
