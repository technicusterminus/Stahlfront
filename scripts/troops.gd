extends Node3D
## Rechnet Einheiten und Gebäude großer Gefechte in einem Zug (native/run.h). Sonst wechselt die Engine für
## jede einzeln nach GDScript und zurück. Reihenfolge und Zeitpunkt bleiben die der Engine: Es zählen die
## Kinder vom Beginn des Takts in Baumreihenfolge, wer erst im Takt dazukommt, ist im nächsten dran.
## Nach der Übernahme ruht der eigene _physics_process der Kinder bis zum Ende der Partie.
const MIN_UNITS := 80
var _order: Array = []
var _mine := {}
var _stale := true
var _count := 0
var _active := false

## Läuft vor allen anderen Knoten des Takts.
class Opener extends Node:
	func _physics_process(_delta: float) -> void:
		get_parent().open_tick()

func _ready() -> void:
	child_order_changed.connect(_order_changed)
	var opener := Opener.new()
	opener.process_physics_priority = -2000
	add_child(opener,false,Node.INTERNAL_MODE_FRONT)

## Stellt eine Einheit im Baum um, wirksam ab dem nächsten Takt. move_child allein genügt nicht: Die Engine
## rechnet in alter Reihenfolge weiter, bis irgendwo ein neuer Knoten dazukommt. Das kann ein Effekt sein, den
## nur ein Rechner zeigt, und dann laufen Mehrspielerpartien auseinander. Neu anmelden erzwingt das Sortieren.
static func reorder(node: Node, index := -1) -> void:
	node.get_parent().move_child(node,index)
	if node.is_physics_processing():
		node.set_physics_process(false)
		node.set_physics_process(true)

## Wer die Szene verlässt, wird beim Rechnen übersprungen. Nur neue oder umsortierte Kinder erfordern
## eine neue Momentaufnahme.
func _order_changed() -> void:
	var count := get_child_count()
	if count >= _count:
		_stale = true
	_count = count

func open_tick() -> void:
	if not _active:
		if not Game.native_run.is_valid() or Game.units.size() < MIN_UNITS:
			return
		_active = true
	if not _stale:
		return
	_stale = false
	var kept := {}
	_order = []
	for child in get_children():
		if _mine.has(child) or child.is_physics_processing():
			kept[child] = true
			_order.append(child)
			child.set_physics_process(false)
	_mine = kept

func _physics_process(delta: float) -> void:
	if not _active:
		return
	if Game.tick_ready and not Game.profile_steps:
		Game.unit_ticks += Game.native_run.call(_order,delta,Engine.get_process_frames(),Game)
		return
	for child in _order:
		if is_instance_valid(child) and child.is_inside_tree() and child.can_process() and not child.is_physics_processing():
			child._physics_process(delta)
