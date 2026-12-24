extends SceneTree
## Headless integration test for survival inventory, block edits, and persistence.

func _initialize() -> void:
    call_deferred("_run_tests")

func _run_tests() -> void:
    var session_script = load("res://scripts/game_session.gd")
    var session = session_script.new()
    session.name = "GameSession"
    root.add_child(session)
    session.call("create_world", "Integration Test", 2009)
    var world = load("res://scripts/world.gd").new()
    root.add_child(world)
    await process_frame

    var blocks: Dictionary = world.get("blocks")
    if blocks.is_empty():
        _fail("World generation produced no blocks.")
        return

    var player: Node = world.get_node_or_null("Player")
    if player == null:
        _fail("Player controller did not spawn.")
        return
    var first_person_arm: Node = player.get_node_or_null("FirstPersonCamera/FirstPersonRightArm")
    if first_person_arm == null or first_person_arm.get_child_count() < 2:
        _fail("First-person right arm was not created.")
        return

    var initial_count := blocks.size()
    var target := Vector3i(-1, -1, -1)
    for candidate in blocks.keys():
        var candidate_cell: Vector3i = candidate
        if not blocks.has(candidate_cell + Vector3i.UP):
            target = candidate_cell
            break
    if target.x < 0:
        _fail("Could not find an exposed surface block.")
        return

    var hit_position := Vector3(target.x + 0.5, target.y + 1.0, target.z + 0.5)
    var removed_type := int(world.call("break_block", hit_position, Vector3.UP))
    if removed_type != 1 or int(world.call("get_inventory_count", 1)) != 1:
        _fail("Breaking a grass block did not add one grass item.")
        return

    world.call("set_selected_block", 1)
    if not bool(world.call("place_block", hit_position, Vector3.UP, Vector3(1000, 1000, 1000))):
        _fail("A collected block could not be placed.")
        return
    var placed_cell := Vector3i((hit_position + Vector3.UP * 0.02).floor())
    blocks = world.get("blocks")
    if int(blocks.get(placed_cell, 0)) != 1 or int(world.call("get_inventory_count", 1)) != 0:
        _fail("Placing a block did not consume exactly one item.")
        return

    var placed_top := Vector3(placed_cell.x + 0.5, placed_cell.y + 1.0, placed_cell.z + 0.5)
    if int(world.call("break_block", placed_top, Vector3.UP)) != 1:
        _fail("Could not collect the placed block for inventory persistence test.")
        return

    if not bool(world.call("save_world")):
        _fail("World save failed.")
        return

    world.set("blocks", {})
    world.set("inventory", {})
    if not bool(world.call("load_world")):
        _fail("World load failed.")
        return

    blocks = world.get("blocks")
    if blocks.size() != initial_count - 1 or int(world.call("get_inventory_count", 1)) != 1:
        _fail("World blocks or inventory did not persist correctly.")
        return

    if str(session.world_name) != "Integration Test" or int(session.world_seed) != 2009:
        _fail("World metadata did not persist correctly.")
        return

    if not bool(world.call("place_block", placed_top, Vector3.UP, Vector3(1000, 1000, 1000))):
        _fail("Saved inventory item could not be placed after loading.")
        return
    if int(world.call("get_inventory_count", 1)) != 0:
        _fail("Inventory count was not decremented after placement.")
        return

    world.set("blocks", {})
    world.set("inventory", {})
    if not bool(world.call("save_world")):
        _fail("Saving an intentionally empty world failed.")
        return
    world.set("blocks", {Vector3i(1, 1, 1): 1})
    world.set("inventory", {1: 5})
    if not bool(world.call("load_world")) or not world.get("blocks").is_empty() or not world.get("inventory").is_empty():
        _fail("An intentionally empty world was not restored correctly.")
        return

    print("CLASSICCRAFT_SMOKE_TEST: PASS")
    quit(0)

func _fail(message: String) -> void:
    push_error("CLASSICCRAFT_SMOKE_TEST: " + message)
    quit(1)
