extends Node3D

const FIELD_W := 30.0
const FIELD_D := 18.0
const PLAYER_SPEED := 7.0
const KICK_POWER := 12.0

var player: CharacterBody3D
var opponent: CharacterBody3D
var ball: RigidBody3D
var joystick_vector := Vector2.ZERO
var shoot_pressed := false
var pass_pressed := false
var score_home := 0
var score_away := 0
var score_label: Label
var message_label: Label

func _ready() -> void:
    _build_world()
    _build_pitch()
    _build_players()
    _build_ball()
    _build_camera()
    _build_ui()

func _physics_process(delta: float) -> void:
    var move := Vector3(joystick_vector.x, 0.0, joystick_vector.y)
    if move.length() > 1.0:
        move = move.normalized()
    player.velocity.x = move.x * PLAYER_SPEED
    player.velocity.z = move.z * PLAYER_SPEED
    player.move_and_slide()

    # A simple opponent movement makes the prototype feel like a match.
    var to_player := player.global_position - opponent.global_position
    to_player.y = 0.0
    if to_player.length() > 2.2:
        var chase := to_player.normalized()
        opponent.velocity.x = chase.x * 3.0
        opponent.velocity.z = chase.z * 3.0
    else:
        opponent.velocity.x = 0.0
        opponent.velocity.z = 0.0
    opponent.move_and_slide()

    if shoot_pressed:
        _kick_ball(KICK_POWER)
        shoot_pressed = false
    elif pass_pressed:
        _kick_ball(7.0)
        pass_pressed = false

    # Keep the ball on the pitch in this early prototype.
    if abs(ball.global_position.x) > FIELD_W * 0.58 or abs(ball.global_position.z) > FIELD_D * 0.58:
        ball.linear_velocity *= Vector3(0.55, 1.0, 0.55)
    if ball.global_position.y < -3.0:
        ball.global_position = Vector3(0, 0.45, 0)
        ball.linear_velocity = Vector3.ZERO

func _build_world() -> void:
    var env := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_COLOR
    environment.background_color = Color(0.035, 0.045, 0.075)
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.72, 0.78, 0.9)
    environment.ambient_light_energy = 0.8
    env.environment = environment
    add_child(env)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-55, -25, 0)
    sun.light_energy = 1.25
    add_child(sun)

func _mat(color: Color, roughness := 0.85) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = roughness
    return m

func _box(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
    var mesh := BoxMesh.new()
    mesh.size = size
    var node := MeshInstance3D.new()
    node.mesh = mesh
    node.position = pos
    node.material_override = material
    parent.add_child(node)
    return node

func _build_pitch() -> void:
    var grass := _mat(Color(0.08, 0.38, 0.19))
    var stripe := _mat(Color(0.11, 0.44, 0.22))
    var white := _mat(Color(0.92, 0.94, 0.9))
    _box(self, Vector3(FIELD_W, 0.25, FIELD_D), Vector3(0, -0.18, 0), grass)

    # Alternating mowing bands.
    for i in range(6):
        _box(self, Vector3(FIELD_W, 0.012, FIELD_D / 6.0),
            Vector3(0, -0.045, -FIELD_D / 2.0 + (i + 0.5) * FIELD_D / 6.0),
            stripe if i % 2 == 0 else grass)

    _box(self, Vector3(FIELD_W - 0.4, 0.025, 0.07), Vector3(0, -0.025, -FIELD_D / 2.0 + 0.2), white)
    _box(self, Vector3(FIELD_W - 0.4, 0.025, 0.07), Vector3(0, -0.025, FIELD_D / 2.0 - 0.2), white)
    _box(self, Vector3(0.07, 0.025, FIELD_D - 0.4), Vector3(-FIELD_W / 2.0 + 0.2, -0.025, 0), white)
    _box(self, Vector3(0.07, 0.025, FIELD_D - 0.4), Vector3(FIELD_W / 2.0 - 0.2, -0.025, 0), white)
    _box(self, Vector3(0.06, 0.025, FIELD_D - 0.4), Vector3(0, -0.02, 0), white)
    _box(self, Vector3(0.06, 0.025, 0.06), Vector3(0, -0.015, 0), white)

    # Penalty-area outlines (simple rectangular markings).
    for side in [-1.0, 1.0]:
        var z := side * (FIELD_D / 2.0 - 2.5)
        _box(self, Vector3(8.0, 0.025, 0.06), Vector3(0, -0.015, z), white)
        _box(self, Vector3(0.06, 0.025, 5.0), Vector3(-4.0, -0.015, side * (FIELD_D / 2.0 - 5.0)), white)
        _box(self, Vector3(0.06, 0.025, 5.0), Vector3(4.0, -0.015, side * (FIELD_D / 2.0 - 5.0)), white)

    # Goals.
    var goal_mat := _mat(Color(0.86, 0.9, 0.95))
    for side in [-1.0, 1.0]:
        var z_goal := side * (FIELD_D / 2.0 + 0.25)
        _box(self, Vector3(4.0, 0.12, 0.12), Vector3(0, 1.4, z_goal), goal_mat)
        _box(self, Vector3(0.12, 2.8, 0.12), Vector3(-2.0, 0.7, z_goal), goal_mat)
        _box(self, Vector3(0.12, 2.8, 0.12), Vector3(2.0, 0.7, z_goal), goal_mat)

func _make_player(color: Color, pos: Vector3) -> CharacterBody3D:
    var body := CharacterBody3D.new()
    body.position = pos
    var collision := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.42
    capsule.height = 1.65
    collision.shape = capsule
    collision.position.y = 0.85
    body.add_child(collision)

    var visual := MeshInstance3D.new()
    var mesh := CapsuleMesh.new()
    mesh.radius = 0.42
    mesh.height = 1.65
    visual.mesh = mesh
    visual.position.y = 0.85
    visual.material_override = _mat(color, 0.55)
    body.add_child(visual)
    add_child(body)
    return body

func _build_players() -> void:
    player = _make_player(Color(0.42, 0.12, 0.78), Vector3(0, 0, 4))
    opponent = _make_player(Color(0.88, 0.12, 0.13), Vector3(0, 0, -3))

func _build_ball() -> void:
    ball = RigidBody3D.new()
    ball.position = Vector3(0, 0.48, 1.4)
    ball.mass = 0.45
    ball.linear_damp = 1.2
    ball.angular_damp = 1.0
    var shape_node := CollisionShape3D.new()
    var sphere_shape := SphereShape3D.new()
    sphere_shape.radius = 0.32
    shape_node.shape = sphere_shape
    ball.add_child(shape_node)
    var visual := MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = 0.32
    sphere.height = 0.64
    visual.mesh = sphere
    visual.material_override = _mat(Color(0.95, 0.95, 0.9), 0.35)
    ball.add_child(visual)
    add_child(ball)

func _build_camera() -> void:
    var camera := Camera3D.new()
    camera.position = Vector3(0, 20, 23)
    camera.rotation_degrees = Vector3(-42, 0, 0)
    camera.current = true
    camera.fov = 55
    add_child(camera)

func _build_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)

    var panel := PanelContainer.new()
    panel.position = Vector2(20, 16)
    panel.custom_minimum_size = Vector2(260, 58)
    layer.add_child(panel)

    score_label = Label.new()
    score_label.text = "EL SAKR  |  0 - 0"
    score_label.add_theme_font_size_override("font_size", 26)
    score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    panel.add_child(score_label)

    message_label = Label.new()
    message_label.text = "نموذج أولي - تحريك اللاعب وتسديد الكرة"
    message_label.position = Vector2(20, 82)
    message_label.add_theme_font_size_override("font_size", 18)
    layer.add_child(message_label)

    var joystick := TouchJoystick.new()
    joystick.position = Vector2(45, 475)
    joystick.size = Vector2(170, 170)
    joystick.vector_changed.connect(func(v: Vector2): joystick_vector = v)
    layer.add_child(joystick)

    var shoot := _make_action_button("تسديد", Vector2(1080, 535), Vector2(125, 85))
    shoot.pressed.connect(func(): shoot_pressed = true)
    layer.add_child(shoot)

    var pass_btn := _make_action_button("تمرير", Vector2(950, 585), Vector2(110, 72))
    pass_btn.pressed.connect(func(): pass_pressed = true)
    layer.add_child(pass_btn)

    var sprint := _make_action_button("جري", Vector2(1085, 430), Vector2(105, 65))
    sprint.pressed.connect(func(): PLAYER_SPEED) # Reserved for sprint control in next build.
    layer.add_child(sprint)

func _make_action_button(caption: String, pos: Vector2, dimensions: Vector2) -> Button:
    var button := Button.new()
    button.text = caption
    button.position = pos
    button.size = dimensions
    button.add_theme_font_size_override("font_size", 23)
    return button

func _kick_ball(power: float) -> void:
    var direction := -player.global_transform.basis.z
    direction.y = 0.12
    if direction.length() < 0.1:
        direction = Vector3(0, 0.12, -1)
    direction = direction.normalized()
    var distance := player.global_position.distance_to(ball.global_position)
    if distance < 4.0:
        ball.apply_central_impulse(direction * power + Vector3.UP * 1.8)
        message_label.text = "تم تنفيذ الحركة!"
    else:
        message_label.text = "اقترب من الكرة أولاً."

class TouchJoystick:
    extends Control
    signal vector_changed(value: Vector2)
    var knob := Vector2.ZERO
    var active := false
    const CENTER := Vector2(85, 85)
    const RADIUS := 66.0

    func _gui_input(event: InputEvent) -> void:
        if event is InputEventScreenTouch:
            active = event.pressed
            if active:
                _update_knob(event.position)
            else:
                knob = Vector2.ZERO
                vector_changed.emit(Vector2.ZERO)
                queue_redraw()
        elif event is InputEventScreenDrag and active:
            _update_knob(event.position)

    func _update_knob(point: Vector2) -> void:
        var offset := point - CENTER
        if offset.length() > RADIUS:
            offset = offset.normalized() * RADIUS
        knob = offset
        vector_changed.emit(Vector2(knob.x / RADIUS, knob.y / RADIUS))
        queue_redraw()

    func _draw() -> void:
        draw_circle(CENTER, RADIUS, Color(0.04, 0.04, 0.07, 0.45))
        draw_arc(CENTER, RADIUS, 0, TAU, 64, Color(0.8, 0.8, 0.9, 0.8), 4.0)
        draw_circle(CENTER + knob, 29, Color(0.48, 0.22, 0.85, 0.9))
