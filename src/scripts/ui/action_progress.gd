class_name ActionProgress
extends Control
## Shows a progress bar for timed actions with cancellation.

var _bar: ProgressBar
var _label: Label
var _box: VBoxContainer

var _timer: float = 0.0
var _duration: float = 1.0
var _active: bool = false
var _on_complete: Callable = Callable()
var _on_cancel: Callable = Callable()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box = VBoxContainer.new()
	_box.name = "ActionBox"
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_constant_override("separation", 4)
	add_child(_box)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_label)
	_bar = ProgressBar.new()
	_bar.max_value = 100.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(220, 18)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_bar)
	visible = false


func start(duration: float, label_text: String, on_complete: Callable, on_cancel: Callable = Callable()) -> void:
	_duration = maxf(0.01, duration)
	_timer = 0.0
	_active = true
	visible = true
	_label.text = label_text
	_on_complete = on_complete
	_on_cancel = on_cancel
	_bar.value = 0.0


func cancel() -> void:
	if not _active:
		return
	_active = false
	visible = false
	if _on_cancel.is_valid():
		_on_cancel.call()


func _process(delta: float) -> void:
	if not _active:
		return
	_timer += delta
	var progress: float = clampf(_timer / _duration, 0.0, 1.0)
	_bar.value = progress * 100.0
	if _timer >= _duration:
		_active = false
		visible = false
		if _on_complete.is_valid():
			_on_complete.call()