class_name CircuitLogic
extends RefCounted
## Lógica do enigma de circuito: peças giratórias que conduzem energia da fonte (S) ao destino (D).
## Máscaras de conexão: N=1, E=2, S=4, W=8.

const N := 1
const E := 2
const S := 4
const W := 8
const BASE := {"S": 2, "D": 8, "I": 5, "L": 3, "T": 7, "X": 15, "E": 0}


static func rotate_mask(mask: int, r: int) -> int:
	r = posmod(r, 4)
	return ((mask << r) | (mask >> (4 - r))) & 15


static func mask_at(grid: Array, rots: Array, y: int, x: int) -> int:
	return rotate_mask(int(BASE.get(str(grid[y][x]), 0)), int(rots[y][x]))


static func _dir(from: Array, to: Array) -> int:
	var dy := int(to[0]) - int(from[0])
	var dx := int(to[1]) - int(from[1])
	if dy == -1:
		return N
	if dy == 1:
		return S
	if dx == 1:
		return E
	return W


static func path_is_valid(grid: Array, path: Array) -> bool:
	if path.size() < 2:
		return false
	var first: Array = path[0]
	var last: Array = path[path.size() - 1]
	if str(grid[first[0]][first[1]]) != "S" or str(grid[last[0]][last[1]]) != "D":
		return false
	for i in range(1, path.size()):
		var a: Array = path[i - 1]
		var b: Array = path[i]
		if absi(int(a[0]) - int(b[0])) + absi(int(a[1]) - int(b[1])) != 1:
			return false
	return not solution_rotations(grid, path).is_empty()


static func solution_rotations(grid: Array, path: Array) -> Array:
	var rots: Array = []
	for y in grid.size():
		var row: Array = []
		for x in grid[y].size():
			row.append(0)
		rots.append(row)
	for i in path.size():
		var c: Array = path[i]
		var need := 0
		if i > 0:
			need |= _dir(c, path[i - 1])
		if i < path.size() - 1:
			need |= _dir(c, path[i + 1])
		var base := int(BASE.get(str(grid[c[0]][c[1]]), 0))
		var found := -1
		for r in 4:
			if rotate_mask(base, r) & need == need:
				found = r
				break
		if found < 0:
			return []
		rots[c[0]][c[1]] = found
	return rots


static func find(grid: Array, letter: String) -> Vector2i:
	for y in grid.size():
		for x in grid[y].size():
			if str(grid[y][x]) == letter:
				return Vector2i(x, y)
	return Vector2i(-1, -1)


## Retorna o conjunto de células energizadas (Vector2i -> true).
static func powered(grid: Array, rots: Array) -> Dictionary:
	var start := find(grid, "S")
	var out := {}
	if start.x < 0:
		return out
	var queue: Array[Vector2i] = [start]
	out[start] = true
	var dirs := [[N, Vector2i(0, -1), S], [E, Vector2i(1, 0), W], [S, Vector2i(0, 1), N], [W, Vector2i(-1, 0), E]]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		var m := mask_at(grid, rots, c.y, c.x)
		for d in dirs:
			if m & int(d[0]) == 0:
				continue
			var n: Vector2i = c + d[1]
			if n.y < 0 or n.y >= grid.size() or n.x < 0 or n.x >= grid[n.y].size():
				continue
			if out.has(n):
				continue
			if mask_at(grid, rots, n.y, n.x) & int(d[2]) == 0:
				continue
			out[n] = true
			queue.append(n)
	return out


static func is_solved(grid: Array, rots: Array) -> bool:
	return powered(grid, rots).has(find(grid, "D"))


static func scramble(grid: Array, seed_v: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for attempt in 20:
		var rots: Array = []
		for y in grid.size():
			var row: Array = []
			for x in grid[y].size():
				row.append(rng.randi() % 4)
			rots.append(row)
		if not is_solved(grid, rots):
			return rots
	var fallback: Array = []
	for y in grid.size():
		var row2: Array = []
		for x in grid[y].size():
			row2.append(2)
		fallback.append(row2)
	return fallback
