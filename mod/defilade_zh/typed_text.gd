extends RefCounted
## Keeps what people type, and their names, out of the translation: "yes" in a chat must not become "sí".
## The lobby chat draws its lines with the same functions as the game's own texts, so the translator cannot tell
## them apart by where they come from. They carry an invisible mark instead, and only while they are drawn.

const MARK := "\u2060"  # word joiner: no width, and unlike U+200B the game does not cut lines at it
const NO_NAME := "a player"  # what the game writes while it does not know the name: its own text


static var marking := true  # nothing to protect while the translation is off


## Every word is marked, because the game draws a long line in pieces.
static func as_written(text: String) -> String:
	return MARK + text.replace(" ", " " + MARK)


static func is_typed(text: String) -> bool:
	return text.contains(MARK)


## Starts looking after a node if it is a lobby chat. The game takes the same one out and puts it back, so it may be known.
static func watch(node: Node) -> void:
	if node is Control and node.get_script() != null and "empty_line" in node and node.get("lines") is Array:
		var mark := _mark_while_drawn.bind(node)
		if not node.draw.is_connected(mark):
			node.draw.connect(mark)


## The signal comes right before the node draws, and the deferred call right after.
static func _mark_while_drawn(chat: Control) -> void:
	if not marking:
		return
	var said: Array = chat.get("lines")
	var marked := []
	for line in said:
		if not (line is Array and line.size() >= 2 and line[0] is String and line[1] is String):
			return
		var copy: Array = line.duplicate()
		copy[0] = line[0] if line[0] == NO_NAME else as_written(line[0])
		copy[1] = as_written(line[1])
		marked.append(copy)
	chat.set("lines", marked)
	chat.set_deferred("lines", said)
