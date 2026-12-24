extends SceneTree
## Headless integration test for terrain generation, block edits, and persistence.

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

    var initial_count := blocks.size()
    var target := Vector3i(-1, -1, -1)
    for candidate in blocks.keys():
        var candidate_cell: Vector3i = candidate
        if not blocks.has(candidate_cell + Vector3i.UP):
            target = candidate_cell
            break
    if target.x < 0:
        _fail("Could not find an exposed surface block for the interaction test.")
        return
    var hit_position := Vector3(target.x + 0.5, target.y + 1.0, target.z + 0.5)

    world.call("break_block", hit_position, Vector3.UP)
    blocks = world.get("blocks")
    if blocks.has(target):
        _fail("Block breaking did not remove the targeted block.")
        return

    world.call("set_selected_block", 3)
    world.call("place_block", hit_position, Vector3.UP, Vector3(1000, 1000, 1000))
    var placed_cell := Vector3i((hit_position + Vector3.UP * 0.02).floor())
    blocks = world.get("blocks")
    if int(blocks.get(placed_cell, 0)) != 3:
        _fail("Block placement or selected block type failed.")
        return

    if not bool(world.call("save_world")):
        _fail("World save failed.")
        return

    world.set("blocks", {})
    if not bool(world.call("load_world")):
        _fail("World load failed.")
        return

    blocks = world.get("blocks")
    if int(blocks.get(placed_cell, 0)) != 3 or blocks.size() != initial_count:
        _fail("Loaded world data does not match the edited world.")
        return

    if str(session.world_name) != "Integration Test" or int(session.world_seed) != 2009:
        _fail("World metadata did not persist correctly.")
        return

    world.set("blocks", {})
    if not bool(world.call("save_world")):
        _fail("Saving an intentionally empty world failed.")
        return
    world.set("blocks", {Vector3i(1, 1, 1): 1})
    if not bool(world.call("load_world")) or not world.get("blocks").is_empty():
        _fail("An intentionally empty world was not restored correctly.")
        return

    print("CLASSICCRAFT_SMOKE_TEST: PASS")
    quit(0)

func _fail(message: String) -> void:
    push_error("CLASSICCRAFT_SMOKE_TEST: " + message)
    quit(1)
