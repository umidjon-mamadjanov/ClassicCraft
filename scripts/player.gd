extends CharacterBody3D
## Lightweight first-person controller with on-screen Android controls.

const MOVE_SPEED := 6.0
const JUMP_VELOCITY := 8.0
const LOOK_SENSITIVITY := 0.003
const BUTTON_SIZE := Vector2(62, 62)

var camera: Camera3D
var pitch := 0.0
var mobile_ui: CanvasLayer

func _ready() -> void:
    _setup_input_actions()
    _create_collision()
    _create_camera()
    _create_mobile_controls()
    if not OS.has_feature("android"):
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _setup_input_actions() -> void:
    _ensure_key_action("move_forward", KEY_W)
    _ensure_key_action("move_backward", KEY_S)
    _ensure_key_action("move_left", KEY_A)
    _ensure_key_action("move_right", KEY_D)
    _ensure_key_action("jump", KEY_SPACE)

func _ensure_key_action(action_name: String, keycode: Key) -> void:
    if not InputMap.has_action(action_name):
        InputMap.add_action(action_name)
    var event := InputEventKey.new()
    event.physical_keycode = keycode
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

func _create_mobile_controls() -> void:
    mobile_ui = CanvasLayer.new()
    mobile_ui.name = "MobileControls"
    add_child(mobile_ui)

    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mobile_ui.add_child(root)

    _add_control_button(root, "W", "move_forward", Vector2(86, -194), false)
    _add_control_button(root, "S", "move_backward", Vector2(86, -66), false)
    _add_control_button(root, "A", "move_left", Vector2(20, -130), false)
    _add_control_button(root, "D", "move_right", Vector2(152, -130), false)
    _add_control_button(root, "JUMP", "jump", Vector2(-150, -86), true)

func _add_control_button(root: Control, label_text: String, action_name: String, offset: Vector2, right_side: bool) -> void:
    var button := Button.new()
    button.text = label_text
    button.custom_minimum_size = BUTTON_SIZE if label_text != "JUMP" else Vector2(104, 62)
    button.add_theme_font_size_override("font_size", 17)
    button.modulate = Color(1, 1, 1, 0.78)
    button.focus_mode = Control.FOCUS_NONE

    if right_side:
        button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
        button.offset_left = offset.x
        button.offset_top = offset.y
        button.offset_right = offset.x + 104
        button.offset_bottom = offset.y + 62
    else:
        button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
        button.offset_left = offset.x
        button.offset_top = offset.y
        button.offset_right = offset.x + BUTTON_SIZE.x
        button.offset_bottom = offset.y + BUTTON_SIZE.y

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
