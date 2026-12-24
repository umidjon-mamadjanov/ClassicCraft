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

func _ready() -> void:
    _setup_input_actions()
    _create_collision()
    _create_camera()
    _create_mobile_controls()
    _create_crosshair()
    if not OS.has_feature("android"):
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

func _create_mobile_controls() -> void:
    mobile_ui = CanvasLayer.new()
    mobile_ui.name = "MobileControls"
    mobile_ui.visible = OS.has_feature("android")
    add_child(mobile_ui)

    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mobile_ui.add_child(root)

    _add_control_button(root, "W", "move_forward", Vector2(86, -194), false, BUTTON_SIZE)
    _add_control_button(root, "S", "move_backward", Vector2(86, -66), false, BUTTON_SIZE)
    _add_control_button(root, "A", "move_left", Vector2(20, -130), false, BUTTON_SIZE)
    _add_control_button(root, "D", "move_right", Vector2(152, -130), false, BUTTON_SIZE)
    _add_top_button(root, "GRASS", "select_grass", -330)
    _add_top_button(root, "DIRT", "select_dirt", -220)
    _add_top_button(root, "STONE", "select_stone", -110)
    _add_control_button(root, "SAVE", "save_world", Vector2(-150, -364), true, Vector2(104, 52))
    _add_control_button(root, "LOAD", "load_world", Vector2(-150, -302), true, Vector2(104, 52))
    _add_control_button(root, "BREAK", "break_block", Vector2(-150, -224), true, Vector2(104, 58))
    _add_control_button(root, "PLACE", "place_block", Vector2(-150, -154), true, Vector2(104, 58))
    _add_control_button(root, "JUMP", "jump", Vector2(-150, -84), true, Vector2(104, 58))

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

func _create_crosshair() -> void:
    var layer := CanvasLayer.new()
    layer.name = "Crosshair"
    add_child(layer)
    var horizontal := ColorRect.new()
    horizontal.color = Color(1, 1, 1, 0.9)
    horizontal.size = Vector2(12, 2)
    horizontal.position = get_viewport().get_visible_rect().size * 0.5 - Vector2(6, 1)
    horizontal.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(horizontal)
    var vertical := ColorRect.new()
    vertical.color = Color(1, 1, 1, 0.9)
    vertical.size = Vector2(2, 12)
    vertical.position = get_viewport().get_visible_rect().size * 0.5 - Vector2(1, 6)
    vertical.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(vertical)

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

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        _rotate_view(event.relative)
    elif event is InputEventScreenDrag:
        _rotate_view(event.relative)
    elif event is InputEventMouseButton and event.pressed:
        if event.button_index == MOUSE_BUTTON_LEFT:
            Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
        elif event.button_index == MOUSE_BUTTON_RIGHT:
            Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _rotate_view(relative: Vector2) -> void:
    rotate_y(-relative.x * LOOK_SENSITIVITY)
    pitch = clampf(pitch - relative.y * LOOK_SENSITIVITY, deg_to_rad(-85), deg_to_rad(85))
    camera.rotation.x = pitch

func _process(_delta: float) -> void:
    var world: Node = get_parent()
    if Input.is_action_just_pressed("save_world"):
        world.call("save_world")
    if Input.is_action_just_pressed("load_world"):
        if bool(world.call("load_world")):
            world.call("rebuild_world")
    if Input.is_action_just_pressed("select_grass"):
        world.call("set_selected_block", 1)
    if Input.is_action_just_pressed("select_dirt"):
        world.call("set_selected_block", 2)
    if Input.is_action_just_pressed("select_stone"):
        world.call("set_selected_block", 3)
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

func _physics_process(delta: float) -> void:
    if not is_on_floor():
        velocity.y -= 24.0 * delta
    elif Input.is_action_just_pressed("jump"):
        velocity.y = JUMP_VELOCITY

    var input_vector := Vector2(
        Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
        Input.get_action_strength("move_backward") - Input.get_action_strength("move_forward")
    ).normalized()

    var direction := (transform.basis * Vector3(input_vector.x, 0, input_vector.y)).normalized()
    if direction.length() > 0.0:
        velocity.x = direction.x * MOVE_SPEED
        velocity.z = direction.z * MOVE_SPEED
    else:
        velocity.x = move_toward(velocity.x, 0.0, MOVE_SPEED)
        velocity.z = move_toward(velocity.z, 0.0, MOVE_SPEED)

    move_and_slide()
