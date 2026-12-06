extends Node
## D28: adaptador portable. Emite la entrada de raton/teclado de las escenas;
## no modifica comandos, memoria ni reglas del motor.
const DEADZONE := 0.2
const CURSOR_SPEED := 480.0
const NativeInput := preload("res://core/duel_input.gd")
const BUTTON_KEYS := {JOY_BUTTON_DPAD_UP: KEY_UP, JOY_BUTTON_DPAD_DOWN: KEY_DOWN,
	JOY_BUTTON_DPAD_LEFT: KEY_LEFT, JOY_BUTTON_DPAD_RIGHT: KEY_RIGHT,
	JOY_BUTTON_X: KEY_ENTER, JOY_BUTTON_Y: KEY_TAB, JOY_BUTTON_START: KEY_ESCAPE}

class Pointer:
	extends Node2D
	var progress := 0.0
	func _draw() -> void:
		draw_circle(Vector2.ZERO, 7, Color(0, 0, 0, 0.8))
		draw_arc(Vector2.ZERO, 6, 0, TAU, 24, Color.WHITE, 2, true)
		draw_line(Vector2(-10, 0), Vector2(10, 0), Color.WHITE)
		draw_line(Vector2(0, -10), Vector2(0, 10), Color.WHITE)
		if progress > 0.0:
			draw_arc(Vector2.ZERO, 13, -PI / 2, -PI / 2 + TAU * progress, 24,
				Color(1, 0.85, 0.3), 3, true)

var cursor := Vector2(400, 300)
var _axis := Vector2.ZERO
var _buttons := 0
var _primary_touch := -1
var _secondary_touch := -1
## Mantener el dedo quieto es el boton derecho (convencion movil): el clic izquierdo
## no se emite al bajar el dedo sino al levantarlo pronto o al arrastrar; si no, a los
## LONG_PRESS segundos se convierte en derecho. Sin esto el tactil no podia colocar
## cartas boca abajo ni abrir los menus que el original asigna al boton derecho.
const LONG_PRESS := 0.45
const TOUCH_DRAG := 14.0
var _touch_state := 0      # 0 libre, 1 decidiendo, 2 izquierdo, 3 derecho (largo)
var _touch_start := Vector2.ZERO
var _touch_clock := 0.0
## Soltado diferido del toque corto: bajar y subir en el mismo instante dejaba el
## boton pulsado menos de un fotograma y las escenas que sondean el estado (no el
## evento) nunca llegaban a verlo. Se suelta tras un pequeno margen.
var _tap_release := 0.0
var _right_release := 0.0
var _flick_t := 0.0
var _flick_dest := Vector2.ZERO
var _flick_moved := false
var _pointer := Pointer.new()
var _layer := CanvasLayer.new()
var _controller := -1
var _keys := {}
var _dispatching_touch := false


func mouse_pressed(button: MouseButton) -> bool:
	return bool(_buttons & (1 << (button - 1))) or Input.is_mouse_button_pressed(button)


func key_pressed(code: Key) -> bool:
	return _keys.has(code) or Input.is_key_pressed(code)


func _ready() -> void:
	_layer.layer = 100
	add_child(_layer)
	_layer.add_child(_pointer)
	_pointer.hide()
	Input.joy_connection_changed.connect(_joy_connection_changed)


func _joy_connection_changed(device: int, connected: bool) -> void:
	if not connected and device == _controller:
		_axis = Vector2.ZERO
		for button in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			if _buttons & (1 << (button - 1)):
				_mouse_button(button, false)
		for key in _keys.keys():
			var event := InputEventKey.new()
			event.keycode = key
			event.pressed = false
			_dispatch(event)
		_keys.clear()
		_pointer.hide()
		_controller = -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_inside_tree():
		_primary_touch = -1
		_secondary_touch = -1
		_touch_state = 0
		_pointer.progress = 0.0
		_joy_connection_changed(_controller, false)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		_pointer.hide()
		cursor = _touch_position(event.position)
	if event is InputEventScreenTouch or event is InputEventScreenDrag \
			or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
		consume(event)


## Separado de _input para comprobar eventos sinteticos sin hardware fisico.
func consume(event: InputEvent) -> void:
	_dispatching_touch = event is InputEventScreenTouch or event is InputEventScreenDrag
	if event is InputEventScreenTouch:
		if event.pressed and _flick_t > 0.0:
			# un nuevo toque no debe redirigir el soltado pendiente del gesto anterior:
			# se completa el recorrido antes de procesar el nuevo dedo
			_flick_t = 0.0
			cursor = _flick_dest
			_motion()
			_mouse_button(MOUSE_BUTTON_LEFT, false)
		if event.pressed:
			if _primary_touch < 0:
				_primary_touch = event.index
				_touch_state = 1
				_touch_start = event.position
				_touch_clock = 0.0
				cursor = _touch_position(event.position)
				_motion()
			elif _secondary_touch < 0:
				_secondary_touch = event.index
				if _touch_state == 2: _mouse_button(MOUSE_BUTTON_LEFT, false)
				_touch_state = 0
				_mouse_button(MOUSE_BUTTON_RIGHT, true)
		elif event.index == _primary_touch:
			cursor = _touch_position(event.position)
			_motion()
			match _touch_state:
				1:
					if event.position.distance_to(_touch_start) > TOUCH_DRAG:
						# deslizamiento rapido sin eventos de arrastre intermedios: se
						# reconstruye la trayectoria repartida en el tiempo o las escenas
						# que sondean estados verian presion y soltado en el mismo tic,
						# con el puntero ya en el destino, y no levantarian la carta
						_flick_dest = cursor
						cursor = _touch_position(_touch_start)
						_mouse_button(MOUSE_BUTTON_LEFT, true)
						_flick_t = 0.09
						_flick_moved = false
					else:
						# toque corto: clic izquierdo; el soltado llega unos fotogramas
						# despues para que las escenas que sondean el estado lo vean
						_mouse_button(MOUSE_BUTTON_LEFT, true)
						_tap_release = 0.06
				2:
					_mouse_button(MOUSE_BUTTON_LEFT, false)
				3:
					if _buttons & (1 << (MOUSE_BUTTON_RIGHT - 1)):
						_mouse_button(MOUSE_BUTTON_RIGHT, false)
			_touch_state = 0
			_pointer.progress = 0.0
			if _controller < 0: _pointer.hide()
			_primary_touch = -1
		elif event.index == _secondary_touch:
			_mouse_button(MOUSE_BUTTON_RIGHT, false)
			_secondary_touch = -1
	elif event is InputEventScreenDrag and event.index == _primary_touch:
		cursor = _touch_position(event.position)
		_motion()
		if _touch_state == 1 and event.position.distance_to(_touch_start) > TOUCH_DRAG:
			_touch_state = 2
			_pointer.progress = 0.0
			if _controller < 0: _pointer.hide()
			# La presion nace donde bajo el dedo: si sale en la posicion ya arrastrada,
			# el editor de mazos no levanta la carta que estaba bajo el toque inicial.
			var dragged := cursor
			cursor = _touch_position(_touch_start)
			_mouse_button(MOUSE_BUTTON_LEFT, true)
			cursor = dragged
	elif event is InputEventJoypadMotion:
		_controller = event.device
		if event.axis == JOY_AXIS_LEFT_X: _axis.x = event.axis_value
		if event.axis == JOY_AXIS_LEFT_Y: _axis.y = event.axis_value
	elif event is InputEventJoypadButton:
		_controller = event.device
		_pointer.show()
		if event.button_index in BUTTON_KEYS:
			_key(BUTTON_KEYS[event.button_index], event.pressed)
		elif event.button_index in [JOY_BUTTON_A, JOY_BUTTON_B]:
			_motion()
			_mouse_button(MOUSE_BUTTON_LEFT if event.button_index == JOY_BUTTON_A else MOUSE_BUTTON_RIGHT, event.pressed)
		elif event.pressed and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
			var wheel := MOUSE_BUTTON_WHEEL_UP if event.button_index == JOY_BUTTON_LEFT_SHOULDER else MOUSE_BUTTON_WHEEL_DOWN
			_mouse_button(wheel, true)
			_mouse_button(wheel, false)
	_dispatching_touch = false


func _target() -> Viewport:
	if is_instance_valid(Game._screen) and Game._screen.is_inside_tree():
		return Game._screen.get_viewport()
	return get_viewport()


func _touch_position(position: Vector2) -> Vector2:
	if is_instance_valid(Game._screen_host) and Game._screen_host.has_method("duel_transform"):
		var container: Transform2D = Game._screen_host.duel_transform()
		return container.affine_inverse() * position
	return position


func _process(delta: float) -> void:
	if _right_release > 0.0:
		_right_release -= delta
		if _right_release <= 0.0:
			_right_release = 0.0
			_mouse_button(MOUSE_BUTTON_RIGHT, false)
	if _tap_release > 0.0:
		_tap_release -= delta
		if _tap_release <= 0.0:
			_tap_release = 0.0
			_mouse_button(MOUSE_BUTTON_LEFT, false)
	if _flick_t > 0.0:
		var prev := _flick_t
		_flick_t -= delta
		if not _flick_moved and prev > 0.05 and _flick_t <= 0.05:
			_flick_moved = true
			cursor = _flick_dest
			_motion()
		if _flick_t <= 0.0:
			_flick_t = 0.0
			_mouse_button(MOUSE_BUTTON_LEFT, false)
	if _touch_state == 1:
		_touch_clock += delta
		if _touch_clock >= LONG_PRESS:
			_touch_state = 3
			_pointer.progress = 0.0
			if _controller < 0: _pointer.hide()
			_mouse_button(MOUSE_BUTTON_RIGHT, true)
			# Clic corto, no boton sostenido: el constructor del cuadro original consume
			# un clic derecho aun pulsado como cancelacion inmediata, y el dedo sigue
			# en la pantalla mucho despues de la conversion.
			_right_release = 0.05
		elif _touch_clock > 0.12:
			_pointer.progress = _touch_clock / LONG_PRESS
			_pointer.show()
			_pointer.queue_redraw()
	if _axis.length() > DEADZONE:
		var speed := (_axis.length() - DEADZONE) / (1.0 - DEADZONE)
		cursor += _axis.normalized() * minf(speed, 1.0) * CURSOR_SPEED * delta
		var area := _target().get_visible_rect()
		cursor = cursor.clamp(area.position, area.end - Vector2.ONE)
		_motion()
		_pointer.show()
	_pointer.position = cursor
	if is_instance_valid(Game._screen_host) and Game._screen_host.has_method("duel_transform"):
		var container: Transform2D = Game._screen_host.duel_transform()
		_pointer.position = container * cursor


func _dispatch(event: InputEvent) -> void:
	if _dispatching_touch: event.set_meta("platform_touch", true)
	if event is InputEventMouse: event.device = InputEvent.DEVICE_ID_EMULATION
	var viewport := _target()
	if viewport != get_viewport(): Game._input(event)
	viewport.push_input(event, true)


func _motion() -> void:
	var event := InputEventMouseMotion.new()
	event.position = cursor
	event.global_position = cursor
	event.button_mask = _buttons
	_dispatch(event)


func _mouse_button(button: MouseButton, pressed: bool) -> void:
	var mask := 1 << (button - 1)
	if button in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if pressed: _buttons |= mask
		else: _buttons &= ~mask
	var event := InputEventMouseButton.new()
	event.position = cursor
	event.global_position = cursor
	event.button_index = button
	event.button_mask = _buttons
	event.pressed = pressed
	_dispatch(event)


func _normal_duel_active() -> bool:
	if not is_instance_valid(Game._screen): return false
	var scene_script: Script = Game._screen.get_script()
	while scene_script != null:
		if scene_script.resource_path.ends_with("normal_duel.gd"): return true
		scene_script = scene_script.get_base_script()
	return false


func _key(code: Key, pressed: bool) -> void:
	# Respeta reasignaciones del duelo; el resto de menus conserva sus ui_*.
	if _normal_duel_active():
		var slot: int = {KEY_UP: 1, KEY_DOWN: 2, KEY_LEFT: 3, KEY_RIGHT: 4, KEY_ENTER: 6,
			KEY_TAB: 19 if Game.current_game == "joey" else 11,
			KEY_ESCAPE: NativeInput.cancel_slot(Game.current_game)}.get(code, -1)
		var keys: Array = NativeInput.options(Game.current_game).get("keys", {}).get(str(slot), [code])
		if keys.is_empty(): return
		code = int(keys[0]) as Key
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	if pressed: _keys[code] = true
	else: _keys.erase(code)
	_dispatch(event)
