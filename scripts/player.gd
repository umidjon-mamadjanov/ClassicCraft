extends CharacterBody3D
## First-person controller with keyboard/mouse and Android touch controls.

const MOVE_SPEED := 6.0
const JUMP_VELOCITY := 8.0
const LOOK_SENSITIVITY := 0.003
const BUTTON_SIZE := Vector2(62, 62)

var camera: Camera3D
var pitch := 0.0
var mobile_ui: CanvasLayer
var block_ray: RayCast3D
var target_outline: MeshInstance3D
var pause_layer: CanvasLayer
var pause_status: Label
var game_paused := false
var hotbar_buttons: Array[Button] = []
var selected_hotbar_slot := 0
var mobile_forward := false
var mobile_backward := false
var mobile_left := false
var mobile_right := false
var mobile_jump := false
var touch_debug_label: Label
var active_mobile_touches: Dictionary = {}
var world_touch_states: Dictionary = {}
var look_touch_ids: Dictionary = {}
const MINE_HOLD_DELAY := 0.32
const MINE_REPEAT_DELAY := 0.18
var mobile_action_controls: Dictionary = {}

func _ready() -> void:
    _setup_input_actions()
    _create_collision()
    _create_camera()
    _create_mobile_controls()
    _create_hotbar()
    _create_target_outline()
    _create_pause_menu()
    if OS.get_name() != "Android":
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _setup_input_actions() -> void:
    _ensure_key_action("move_forward", KEY_W)
    _ensure_key_action("move_backward", KEY_S)
    _ensure_key_action("move_left", KEY_A)
    _ensure_key_action("move_right", KEY_D)
    _ensure_key_action("jump", KEY_SPACE)
    _ensure_key_action("save_world", KEY_F5)
    _ensure_key_action("load_world", KEY_F9)
    _ensure_key_action("select_grass", KEY_1)
    _ensure_key_action("select_dirt", KEY_2)
    _ensure_key_action("select_stone", KEY_3)
    _ensure_mouse_action("break_block", MOUSE_BUTTON_LEFT)
    _ensure_mouse_action("place_block", MOUSE_BUTTON_RIGHT)

func _ensure_key_action(action_name: String, keycode: Key) -> void:
    if not InputMap.has_action(action_name):
        InputMap.add_action(action_name)
    var event := InputEventKey.new()
    event.physical_keycode = keycode
    InputMap.action_add_event(action_name, event)

func _ensure_mouse_action(action_name: String, button_index: MouseButton) -> void:
    if not InputMap.has_action(action_name):
        InputMap.add_action(action_name)
    var event := InputEventMouseButton.new()
    event.button_index = button_index
    InputMap.action_add_event(action_name, event)

func _create_collision() -> void:
    var collider := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.34
    capsule.height = 1.8
    collider.shape = capsule
    collider.position.y = 0.9
    add_child(collider)

func _create_camera() -> void:
    camera = Camera3D.new()
    camera.name = "FirstPersonCamera"
    camera.position = Vector3(0, 1.62, 0)
    camera.current = true
    add_child(camera)

    block_ray = RayCast3D.new()
    block_ray.name = "BlockRay"
    block_ray.target_position = Vector3(0, 0, -6)
    block_ray.collision_mask = 1
    block_ray.enabled = true
    camera.add_child(block_ray)
    _create_first_person_arm()

func _create_mobile_controls() -> void:
    mobile_ui = CanvasLayer.new()
    mobile_ui.name = "MobileControls"
    mobile_ui.visible = OS.get_name() == "Android"
    add_child(mobile_ui)

    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    mobile_ui.add_child(root)

    touch_debug_label = Label.new()
    touch_debug_label.name = "TouchDiagnostics"
    touch_debug_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
    touch_debug_label.offset_left = 84
    touch_debug_label.offset_top = 16
    touch_debug_label.offset_right = 560
    touch_debug_label.offset_bottom = 88
    touch_debug_label.add_theme_font_size_override("font_size", 18)
    touch_debug_label.add_theme_color_override("font_color", Color.WHITE)
    touch_debug_label.add_theme_color_override("font_shadow_color", Color.BLACK)
    touch_debug_label.add_theme_constant_override("shadow_offset_x", 2)
    touch_debug_label.add_theme_constant_override("shadow_offset_y", 2)
    root.add_child(touch_debug_label)

    _add_touch_hold_button(root, "▲", Vector2(92, -270), "forward")
    _add_touch_hold_button(root, "▼", Vector2(92, -86), "backward")
    _add_touch_hold_button(root, "◀", Vector2(0, -178), "left")
    _add_touch_hold_button(root, "▶", Vector2(184, -178), "right")
    _add_touch_hold_button(root, "▲", Vector2(-148, -104), "jump", true)

    var pause_button := Button.new()
    pause_button.text = "Ⅱ"
    pause_button.custom_minimum_size = Vector2(54, 48)
    pause_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
    pause_button.offset_left = 18
    pause_button.offset_top = 18
    pause_button.offset_right = 72
    pause_button.offset_bottom = 66
    _style_touch_button(pause_button, 18)
    pause_button.mouse_filter = Control.MOUSE_FILTER_STOP
    pause_button.pressed.connect(_toggle_pause)
    mobile_action_controls["pause"] = pause_button
    root.add_child(pause_button)

func _style_touch_button(button: Button, font_size: int = 24) -> void:
    button.focus_mode = Control.FOCUS_NONE
    button.mouse_filter = Control.MOUSE_FILTER_STOP
    button.add_theme_font_size_override("font_size", font_size)
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color(0.08, 0.11, 0.13, 0.42)
    normal.border_color = Color(0.78, 0.88, 0.92, 0.48)
    normal.set_border_width_all(2)
    normal.set_corner_radius_all(10)
    normal.content_margin_left = 8
    normal.content_margin_right = 8
    normal.content_margin_top = 6
    normal.content_margin_bottom = 6
    var pressed := normal.duplicate() as StyleBoxFlat
    pressed.bg_color = Color(0.65, 0.78, 0.84, 0.62)
    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", normal)
    button.add_theme_stylebox_override("pressed", pressed)
    button.add_theme_color_override("font_color", Color(0.08, 0.12, 0.14, 0.95))
    button.add_theme_color_override("font_pressed_color", Color(0.02, 0.04, 0.05, 1.0))

func _add_touch_hold_button(root: Control, label_text: String, offset: Vector2, action: String, right_side: bool = false) -> void:
    var button := Button.new()
    button.text = label_text
    button.custom_minimum_size = Vector2(88, 88) if action != "jump" else Vector2(104, 104)
    _style_touch_button(button, 36 if action != "jump" else 42)
    button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT if right_side else Control.PRESET_BOTTOM_LEFT)
    button.offset_left = offset.x
    button.offset_top = offset.y
    button.offset_right = offset.x + button.custom_minimum_size.x
    button.offset_bottom = offset.y + button.custom_minimum_size.y
    button.mouse_filter = Control.MOUSE_FILTER_STOP
    button.button_down.connect(_set_mobile_hold.bind(action, true))
    button.button_up.connect(_set_mobile_hold.bind(action, false))
    mobile_action_controls[action] = button
    root.add_child(button)

func _set_mobile_hold(action: String, pressed: bool) -> void:
    # Drive the same InputMap actions used by keyboard controls. This keeps
    # mobile movement on the engine's standard input path.
    var input_action := ""
    match action:
        "forward":
            mobile_forward = pressed
            input_action = "move_forward"
        "backward":
            mobile_backward = pressed
            input_action = "move_backward"
        "left":
            mobile_left = pressed
            input_action = "move_left"
        "right":
            mobile_right = pressed
            input_action = "move_right"
        "jump":
            mobile_jump = pressed
            input_action = "jump"
        _:
            return
    if pressed:
        Input.action_press(input_action)
    else:
        Input.action_release(input_action)

func _add_touch_action_button(root: Control, label_text: String, offset: Vector2, button_size: Vector2, placing: bool) -> void:
    var button := Button.new()
    button.text = label_text
    button.custom_minimum_size = button_size
    _style_touch_button(button, 18)
    button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
    button.offset_left = offset.x
    button.offset_top = offset.y
    button.offset_right = offset.x + button_size.x
    button.offset_bottom = offset.y + button_size.y
    button.mouse_filter = Control.MOUSE_FILTER_STOP
    var action := "place" if placing else "break"
    button.pressed.connect(_interact_with_block.bind(placing))
    mobile_action_controls[action] = button
    root.add_child(button)

func _create_first_person_arm() -> void:
    var arm_root := Node3D.new()
    arm_root.name = "FirstPersonRightArm"
    arm_root.position = Vector3(0.52, -0.57, -0.92)
    arm_root.rotation_degrees = Vector3(0.0, -4.0, -9.0)
    arm_root.scale = Vector3(0.72, 0.72, 0.72)
    camera.add_child(arm_root)

    var sleeve := MeshInstance3D.new()
    var sleeve_mesh := BoxMesh.new()
    sleeve_mesh.size = Vector3(0.18, 0.38, 0.18)
    sleeve.mesh = sleeve_mesh
    sleeve.position = Vector3(0.0, -0.08, 0.0)
    var sleeve_material := StandardMaterial3D.new()
    sleeve_material.albedo_color = Color(0.08, 0.38, 0.82)
    sleeve_material.roughness = 1.0
    sleeve.material_override = sleeve_material
    sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    arm_root.add_child(sleeve)

    var hand := MeshInstance3D.new()
    var hand_mesh := BoxMesh.new()
    hand_mesh.size = Vector3(0.18, 0.18, 0.18)
    hand.mesh = hand_mesh
    hand.position = Vector3(0.0, 0.20, -0.005)
    var hand_material := StandardMaterial3D.new()
    hand_material.albedo_color = Color(0.78, 0.56, 0.39)
    hand_material.roughness = 1.0
    hand.material_override = hand_material
    hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    arm_root.add_child(hand)

func _add_top_button(root: Control, label_text: String, action_name: String, right_offset: float) -> void:
    var button := Button.new()
    button.text = label_text
    button.custom_minimum_size = Vector2(100, 48)
    button.add_theme_font_size_override("font_size", 13)
    button.modulate = Color(1, 1, 1, 0.82)
    button.focus_mode = Control.FOCUS_NONE
    button.mouse_filter = Control.MOUSE_FILTER_STOP
    button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    button.offset_left = right_offset
    button.offset_top = 18
    button.offset_right = right_offset + 100
    button.offset_bottom = 66
    button.button_down.connect(func(): Input.action_press(action_name))
    button.button_up.connect(func(): Input.action_release(action_name))
    root.add_child(button)

func _create_target_outline() -> void:
    # Minecraft-style target: a thin wireframe around the block being aimed at.
    target_outline = MeshInstance3D.new()
    target_outline.name = "TargetBlockOutline"
    var outline_mesh := BoxMesh.new()
    outline_mesh.size = Vector3.ONE * 1.006
    target_outline.mesh = outline_mesh
    var outline_material := StandardMaterial3D.new()
    outline_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    outline_material.albedo_color = Color(0.05, 0.05, 0.05, 0.92)
    outline_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    outline_material.wireframe = true
    outline_material.no_depth_test = false
    target_outline.material_override = outline_material
    target_outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    target_outline.visible = false
    get_parent().add_child(target_outline)

func _update_target_outline() -> void:
    if target_outline == null or block_ray == null:
        return
    block_ray.force_raycast_update()
    if not block_ray.is_colliding():
        target_outline.visible = false
        return
    var hit_position := block_ray.get_collision_point()
    var hit_normal := block_ray.get_collision_normal()
    var target_cell := Vector3i((hit_position - hit_normal * 0.01).floor())
    target_outline.global_position = Vector3(target_cell) + Vector3(0.5, 0.5, 0.5)
    target_outline.visible = true

func _add_control_button(root: Control, label_text: String, action_name: String, offset: Vector2, right_side: bool, button_size: Vector2) -> void:
    var button := Button.new()
    button.text = label_text
    button.custom_minimum_size = button_size
    button.add_theme_font_size_override("font_size", 15)
    button.modulate = Color(1, 1, 1, 0.78)
    button.focus_mode = Control.FOCUS_NONE
    button.mouse_filter = Control.MOUSE_FILTER_STOP

    if right_side:
        button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
        button.offset_left = offset.x
        button.offset_top = offset.y
        button.offset_right = offset.x + button_size.x
        button.offset_bottom = offset.y + button_size.y
    else:
        button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
        button.offset_left = offset.x
        button.offset_top = offset.y
        button.offset_right = offset.x + button_size.x
        button.offset_bottom = offset.y + button_size.y

    button.button_down.connect(func(): Input.action_press(action_name))
    button.button_up.connect(func(): Input.action_release(action_name))
    root.add_child(button)

func _input(event: InputEvent) -> void:
    # Android controls are handled here directly. This avoids depending on
    # Control GUI button dispatch, which was unreliable on the target device.
    if event is InputEventScreenTouch and OS.get_name() == "Android":
        var touch := event as InputEventScreenTouch
        if touch.pressed:
            _begin_mobile_touch(touch.index, touch.position)
        else:
            _end_mobile_touch(touch.index)
        get_viewport().set_input_as_handled()
    elif event is InputEventScreenDrag and OS.get_name() == "Android":
        var drag := event as InputEventScreenDrag
        if look_touch_ids.has(drag.index):
            _rotate_view(drag.relative)
            get_viewport().set_input_as_handled()
    elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        _rotate_view(event.relative)
    elif event is InputEventMouseButton and event.pressed:
        if event.button_index == MOUSE_BUTTON_LEFT:
            Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
        elif event.button_index == MOUSE_BUTTON_RIGHT:
            Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
        _toggle_pause()
        get_viewport().set_input_as_handled()

func _begin_mobile_touch(touch_id: int, position: Vector2) -> void:
    if game_paused:
        return
    var action := _mobile_action_at(position)
    var viewport_size := get_viewport().get_visible_rect().size
    if touch_debug_label != null:
        touch_debug_label.text = "Touch: %.0f, %.0f / %.0f x %.0f | Action: %s" % [position.x, position.y, viewport_size.x, viewport_size.y, action if not action.is_empty() else "NONE"]
    if action.is_empty():
        # A touch on the 3D world is a Minecraft-style interaction:
        # quick tap places; holding mines the targeted block.
        world_touch_states[touch_id] = {"elapsed": 0.0, "mine_elapsed": 0.0, "mining": false}
        look_touch_ids[touch_id] = true
        return
    look_touch_ids.erase(touch_id)
    active_mobile_touches[touch_id] = action
    match action:
        "pause":
            _toggle_pause()
        "forward", "backward", "left", "right", "jump":
            _set_mobile_hold(action, true)
        "hotbar_0":
            _select_hotbar_slot(0)
        "hotbar_1":
            _select_hotbar_slot(1)
        "hotbar_2":
            _select_hotbar_slot(2)

func _end_mobile_touch(touch_id: int) -> void:
    look_touch_ids.erase(touch_id)
    if world_touch_states.has(touch_id):
        var state: Dictionary = world_touch_states[touch_id]
        if not bool(state.get("mining", false)):
            _interact_with_block(true)
        world_touch_states.erase(touch_id)
    if active_mobile_touches.has(touch_id):
        var action := str(active_mobile_touches[touch_id])
        active_mobile_touches.erase(touch_id)
        _set_mobile_hold(action, false)

func _mobile_action_at(position: Vector2) -> String:
    var size := get_viewport().get_visible_rect().size
    var x := position.x / maxf(size.x, 1.0)
    var y := position.y / maxf(size.y, 1.0)

    # Pause, matching the working top-left screen location.
    if x <= 0.075 and y <= 0.13:
        return "pause"

    # Left D-pad: four separate normalized hit zones.
    if x <= 0.18 and y >= 0.64:
        if x >= 0.055 and x <= 0.125:
            if y <= 0.80:
                return "forward"
            if y >= 0.86:
                return "backward"
        if x <= 0.07 and y >= 0.76 and y <= 0.92:
            return "left"
        if x >= 0.115 and x <= 0.19 and y >= 0.76 and y <= 0.92:
            return "right"

    # Jump button only. Other right-side screen areas remain world touch zones.
    if x >= 0.88 and y >= 0.82:
        return "jump"

    # Three active hotbar slots, centred along the bottom edge.
    if x >= 0.29 and x <= 0.45 and y >= 0.90:
        return "hotbar_0"
    if x > 0.45 and x <= 0.50 and y >= 0.90:
        return "hotbar_1"
    if x > 0.50 and x <= 0.56 and y >= 0.90:
        return "hotbar_2"
    return ""

func _rotate_view(relative: Vector2) -> void:
    rotate_y(-relative.x * LOOK_SENSITIVITY)
    pitch = clampf(pitch - relative.y * LOOK_SENSITIVITY, deg_to_rad(-85), deg_to_rad(85))
    camera.rotation.x = pitch

func _process(delta: float) -> void:
    if game_paused:
        if target_outline != null:
            target_outline.visible = false
        return
    _update_target_outline()
    for touch_id in world_touch_states.keys():
        var state: Dictionary = world_touch_states[touch_id]
        state["elapsed"] = float(state.get("elapsed", 0.0)) + delta
        if float(state["elapsed"]) >= MINE_HOLD_DELAY:
            state["mining"] = true
            state["mine_elapsed"] = float(state.get("mine_elapsed", 0.0)) + delta
            if float(state["mine_elapsed"]) >= MINE_REPEAT_DELAY:
                _interact_with_block(false)
                state["mine_elapsed"] = 0.0
        world_touch_states[touch_id] = state
    var world: Node = get_parent()
    if Input.is_action_just_pressed("save_world"):
        world.call("save_world")
    if Input.is_action_just_pressed("load_world"):
        if bool(world.call("load_world")):
            world.call("rebuild_world")
    if Input.is_action_just_pressed("select_grass"):
        _select_hotbar_slot(0)
    if Input.is_action_just_pressed("select_dirt"):
        _select_hotbar_slot(1)
    if Input.is_action_just_pressed("select_stone"):
        _select_hotbar_slot(2)
    if Input.is_action_just_pressed("break_block"):
        _interact_with_block(false)
    if Input.is_action_just_pressed("place_block"):
        _interact_with_block(true)

func _interact_with_block(placing: bool) -> void:
    block_ray.force_raycast_update()
    if not block_ray.is_colliding():
        return
    var hit_position := block_ray.get_collision_point()
    var hit_normal := block_ray.get_collision_normal()
    var world: Node = get_parent()
    if placing:
        world.call("place_block", hit_position, hit_normal, global_position)
    else:
        world.call("break_block", hit_position, hit_normal)
    _update_hotbar_selection()

func _physics_process(delta: float) -> void:
    if not is_on_floor():
        velocity.y -= 24.0 * delta
    elif Input.is_action_just_pressed("jump") or mobile_jump:
        velocity.y = JUMP_VELOCITY

    var right_strength := maxf(Input.get_action_strength("move_right"), 1.0 if mobile_right else 0.0)
    var left_strength := maxf(Input.get_action_strength("move_left"), 1.0 if mobile_left else 0.0)
    var forward_strength := maxf(Input.get_action_strength("move_forward"), 1.0 if mobile_forward else 0.0)
    var backward_strength := maxf(Input.get_action_strength("move_backward"), 1.0 if mobile_backward else 0.0)
    var input_vector := Vector2(right_strength - left_strength, backward_strength - forward_strength).normalized()

    var direction := (transform.basis * Vector3(input_vector.x, 0, input_vector.y)).normalized()
    if direction.length() > 0.0:
        velocity.x = direction.x * MOVE_SPEED
        velocity.z = direction.z * MOVE_SPEED
    else:
        velocity.x = move_toward(velocity.x, 0.0, MOVE_SPEED)
        velocity.z = move_toward(velocity.z, 0.0, MOVE_SPEED)

    move_and_slide()

func _create_pause_menu() -> void:
    pause_layer = CanvasLayer.new()
    pause_layer.name = "PauseMenu"
    pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
    pause_layer.visible = false
    add_child(pause_layer)

    var overlay := Control.new()
    overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    pause_layer.add_child(overlay)

    var shade := ColorRect.new()
    shade.color = Color(0.02, 0.04, 0.06, 0.78)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.mouse_filter = Control.MOUSE_FILTER_STOP
    overlay.add_child(shade)

    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    overlay.add_child(center)

    var panel := PanelContainer.new()
    panel.custom_minimum_size = Vector2(320, 0)
    center.add_child(panel)

    var layout := VBoxContainer.new()
    layout.add_theme_constant_override("separation", 12)
    panel.add_child(layout)

    var heading := Label.new()
    heading.text = "GAME PAUSED"
    heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    heading.add_theme_font_size_override("font_size", 24)
    layout.add_child(heading)

    pause_status = Label.new()
    pause_status.text = "Your world is saved locally."
    pause_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    pause_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    layout.add_child(pause_status)

    var resume_button := Button.new()
    resume_button.text = "RESUME"
    resume_button.custom_minimum_size.y = 46
    resume_button.pressed.connect(_resume_game)
    layout.add_child(resume_button)

    var save_button := Button.new()
    save_button.text = "SAVE WORLD"
    save_button.custom_minimum_size.y = 46
    save_button.pressed.connect(_save_from_pause)
    layout.add_child(save_button)

    var menu_button := Button.new()
    menu_button.text = "RETURN TO MAIN MENU"
    menu_button.custom_minimum_size.y = 46
    menu_button.pressed.connect(_return_to_menu)
    layout.add_child(menu_button)


func _toggle_pause() -> void:
    if game_paused:
        _resume_game()
        return
    game_paused = true
    pause_layer.visible = true
    get_tree().paused = true
    if OS.get_name() != "Android":
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _resume_game() -> void:
    game_paused = false
    get_tree().paused = false
    pause_layer.visible = false
    if OS.get_name() != "Android":
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _save_from_pause() -> void:
    var saved := bool(get_parent().call("save_world"))
    pause_status.text = "World saved successfully." if saved else "Save failed. Check available storage."


func _return_to_menu() -> void:
    var saved := bool(get_parent().call("save_world"))
    if not saved:
        pause_status.text = "Could not save. Returning would lose recent changes."
        return
    get_tree().paused = false
    game_paused = false
    get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _create_hotbar() -> void:
    var layer := CanvasLayer.new()
    layer.name = "Hotbar"
    add_child(layer)

    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_PASS
    layer.add_child(root)

    var bar := HBoxContainer.new()
    bar.name = "Slots"
    bar.alignment = BoxContainer.ALIGNMENT_CENTER
    bar.add_theme_constant_override("separation", 5)
    bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
    bar.offset_left = -324
    bar.offset_top = -68
    bar.offset_right = 324
    bar.offset_bottom = -8
    root.add_child(bar)

    var slot_names := ["GRASS", "DIRT", "STONE", "", "", "", "", "", ""]
    for index in range(9):
        var button := Button.new()
        button.custom_minimum_size = Vector2(72, 62)
        button.focus_mode = Control.FOCUS_NONE
        button.add_theme_font_size_override("font_size", 11)
        button.text = "%d\n%s" % [index + 1, slot_names[index] if not slot_names[index].is_empty() else "—"]
        if index >= 3:
            button.disabled = true
        else:
            button.pressed.connect(_select_hotbar_slot.bind(index))
        bar.add_child(button)
        hotbar_buttons.append(button)
        if index < 3:
            mobile_action_controls["hotbar_%d" % index] = button

    _update_hotbar_selection()


func _select_hotbar_slot(index: int) -> void:
    if index < 0 or index > 2:
        return
    selected_hotbar_slot = index
    var world := get_parent()
    world.call("set_selected_block", index + 1)
    _update_hotbar_selection()


func _update_hotbar_selection() -> void:
    var world := get_parent()
    var block_names := ["GRASS", "DIRT", "STONE"]
    for index in range(hotbar_buttons.size()):
        var button := hotbar_buttons[index]
        if index < 3:
            var count := int(world.call("get_inventory_count", index + 1))
            button.text = "%d\n%s x%d" % [index + 1, block_names[index], count]
        if index == selected_hotbar_slot:
            button.modulate = Color(0.68, 1.0, 0.68, 1.0)
        elif index < 3:
            button.modulate = Color(0.86, 0.89, 0.92, 0.94)
        else:
            button.modulate = Color(0.55, 0.58, 0.62, 0.7)

