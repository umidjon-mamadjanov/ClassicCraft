extends Control
## Main menu and local world selector.

var name_input: LineEdit
var seed_input: SpinBox
var worlds_list: ItemList
var status_label: Label
var continue_button: Button

func _ready() -> void:
    _build_ui()
    _refresh_world_list()

func _build_ui() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    var background := ColorRect.new()
    background.color = Color(0.10, 0.15, 0.19)
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    background.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(background)

    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(center)

    var panel := PanelContainer.new()
    panel.custom_minimum_size = Vector2( minf(560.0, get_viewport_rect().size.x - 32.0), 0)
    center.add_child(panel)

    var outer := VBoxContainer.new()
    outer.add_theme_constant_override("separation", 14)
    panel.add_child(outer)

    var title := Label.new()
    title.text = "CLASSICCRAFT"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 34)
    title.add_theme_color_override("font_color", Color(0.28, 0.72, 0.42))
    outer.add_child(title)

    var subtitle := Label.new()
    subtitle.text = "A simple offline voxel sandbox"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_color_override("font_color", Color(0.68, 0.74, 0.78))
    outer.add_child(subtitle)

    var separator := HSeparator.new()
    outer.add_child(separator)

    var new_heading := Label.new()
    new_heading.text = "CREATE WORLD"
    new_heading.add_theme_font_size_override("font_size", 16)
    outer.add_child(new_heading)

    name_input = LineEdit.new()
    name_input.placeholder_text = "World name"
    name_input.text = "My World"
    name_input.custom_minimum_size.y = 44
    outer.add_child(name_input)

    var seed_row := HBoxContainer.new()
    outer.add_child(seed_row)
    var seed_label := Label.new()
    seed_label.text = "Seed"
    seed_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    seed_row.add_child(seed_label)

    seed_input = SpinBox.new()
    seed_input.min_value = -2147483648
    seed_input.max_value = 2147483647
    seed_input.step = 1
    seed_input.value = 2009
    seed_input.custom_minimum_size.x = 170
    seed_row.add_child(seed_input)

    var create_button := Button.new()
    create_button.text = "CREATE NEW WORLD"
    create_button.custom_minimum_size.y = 48
    create_button.pressed.connect(_on_create_world)
    outer.add_child(create_button)

    outer.add_child(HSeparator.new())

    var saved_heading := Label.new()
    saved_heading.text = "SAVED WORLDS"
    saved_heading.add_theme_font_size_override("font_size", 16)
    outer.add_child(saved_heading)

    worlds_list = ItemList.new()
    worlds_list.custom_minimum_size.y = 150
    worlds_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
    worlds_list.item_selected.connect(_on_world_selected)
    outer.add_child(worlds_list)

    continue_button = Button.new()
    continue_button.text = "CONTINUE"
    continue_button.disabled = true
    continue_button.custom_minimum_size.y = 46
    continue_button.pressed.connect(_on_continue)
    outer.add_child(continue_button)

    status_label = Label.new()
    status_label.text = "Worlds are stored locally on this device."
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    status_label.add_theme_color_override("font_color", Color(0.68, 0.74, 0.78))
    outer.add_child(status_label)

func _refresh_world_list() -> void:
    worlds_list.clear()
    continue_button.disabled = true

    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://worlds"))
    var directory := DirAccess.open("user://worlds")
    if directory == null:
        status_label.text = "Could not open the local worlds folder."
        return

    directory.list_dir_begin()
    var file_name := directory.get_next()
    while not file_name.is_empty():
        if not directory.current_is_dir() and file_name.ends_with(".json"):
            var path := "user://worlds/" + file_name
            var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
            if typeof(parsed) == TYPE_DICTIONARY and int(parsed.get("format", 0)) == 1:
                var display_name := str(parsed.get("world_name", file_name.trim_suffix(".json")))
                var seed_value := int(parsed.get("seed", 2009))
                var index := worlds_list.add_item("%s  |  Seed: %d" % [display_name, seed_value])
                worlds_list.set_item_metadata(index, {
                    "path": path,
                    "name": display_name,
                    "seed": seed_value
                })
        file_name = directory.get_next()
    directory.list_dir_end()

    if worlds_list.item_count == 0:
        status_label.text = "No saved worlds yet. Create your first world."
    else:
        status_label.text = "%d saved world(s) on this device." % worlds_list.item_count

func _on_world_selected(_index: int) -> void:
    continue_button.disabled = false

func _on_create_world() -> void:
    var display_name := name_input.text.strip_edges()
    if display_name.is_empty():
        status_label.text = "Enter a world name first."
        return
    get_node("/root/GameSession").create_world(display_name, int(seed_input.value))
    get_tree().change_scene_to_file("res://scenes/game_world.tscn")

func _on_continue() -> void:
    var selected := worlds_list.get_selected_items()
    if selected.is_empty():
        return
    var metadata: Dictionary = worlds_list.get_item_metadata(selected[0])
    get_node("/root/GameSession").open_world(
        str(metadata.get("path", "")),
        str(metadata.get("name", "My World")),
        int(metadata.get("seed", 2009))
    )
    get_tree().change_scene_to_file("res://scenes/game_world.tscn")
