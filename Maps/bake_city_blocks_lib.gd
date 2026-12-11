extends RefCounted

## Shared baker used by the EditorScript and the headless CLI runner.

const MASK_PATH := "res://Maps/collision_mask.png"
const OUTPUT_PATH := "res://Maps/city_blocks.bin"
const PREVIEW_PATH := "res://Maps/collision_mask_cleaned.png"

const GRID := 16
const RED_THRESHOLD := 0.45
const CELL_SOLID_FRACTION := 0.45
## Keep close light so streets don't seal shut.
const CLOSE_ITERS := 1
const OPEN_ITERS := 1
const MIN_RUN_CELLS := 1

## Must match CollisionMaskGuide in main.tscn (mask is aligned to the visible map,
## not raw City 1:1 pixels).
const GUIDE_OFFSET := Vector2(23.0, 166.0)
const GUIDE_SCALE := Vector2(0.9402455, 0.9442307)


func run() -> int:
	var image := Image.new()
	var err := image.load(MASK_PATH)
	if err != OK:
		push_error("bake_city_blocks: could not load %s (error %s)" % [MASK_PATH, err])
		return 1

	image.convert(Image.FORMAT_RGBA8)
	var width := image.get_width()
	var height := image.get_height()
	var cols := int(ceil(float(width) / float(GRID)))
	var rows := int(ceil(float(height) / float(GRID)))
	print("bake_city_blocks: loaded %s (%dx%d) → grid %dx%d" % [MASK_PATH, width, height, cols, rows])

	var grid := _threshold_to_grid(image, cols, rows)
	print("bake_city_blocks: threshold done")
	grid = _morph_close(grid, cols, rows, CLOSE_ITERS)
	grid = _morph_open(grid, cols, rows, OPEN_ITERS)
	print("bake_city_blocks: morph done")

	_write_preview(grid, cols, rows, width, height)
	var boxes := _encode_boxes(grid, cols, rows, width, height)
	if not _write_bin(boxes):
		return 1
	print("bake_city_blocks: wrote %d boxes → %s" % [boxes.size(), OUTPUT_PATH])
	return 0


func _redness_bytes(r: int, g: int, b: int) -> float:
	var rg := maxi(r - g, 0)
	var rb := maxi(r - b, 0)
	return float(mini(rg, rb)) / 255.0


func _threshold_to_grid(image: Image, cols: int, rows: int) -> PackedByteArray:
	var width := image.get_width()
	var height := image.get_height()
	var data := image.get_data()
	var grid := PackedByteArray()
	grid.resize(cols * rows)
	grid.fill(0)

	for gy in rows:
		for gx in cols:
			var x0 := gx * GRID
			var y0 := gy * GRID
			var x1 := mini(x0 + GRID, width)
			var y1 := mini(y0 + GRID, height)
			var solid := 0
			var total := 0
			for y in range(y0, y1):
				var row := y * width * 4
				for x in range(x0, x1):
					total += 1
					var i := row + x * 4
					var r: int = data[i]
					var g: int = data[i + 1]
					var b: int = data[i + 2]
					var a: int = data[i + 3]
					if a < 16:
						continue
					if _redness_bytes(r, g, b) >= RED_THRESHOLD:
						solid += 1
			if total > 0 and float(solid) / float(total) >= CELL_SOLID_FRACTION:
				grid[gy * cols + gx] = 1
	return grid


func _idx(gx: int, gy: int, cols: int) -> int:
	return gy * cols + gx


func _morph_dilate(src: PackedByteArray, cols: int, rows: int) -> PackedByteArray:
	var dst := PackedByteArray()
	dst.resize(src.size())
	dst.fill(0)
	for gy in rows:
		for gx in cols:
			var solid := false
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					var x := gx + ox
					var y := gy + oy
					if x < 0 or y < 0 or x >= cols or y >= rows:
						continue
					if src[_idx(x, y, cols)] != 0:
						solid = true
						break
				if solid:
					break
			dst[_idx(gx, gy, cols)] = 1 if solid else 0
	return dst


func _morph_erode(src: PackedByteArray, cols: int, rows: int) -> PackedByteArray:
	var dst := PackedByteArray()
	dst.resize(src.size())
	dst.fill(0)
	for gy in rows:
		for gx in cols:
			var solid := true
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					var x := gx + ox
					var y := gy + oy
					if x < 0 or y < 0 or x >= cols or y >= rows:
						solid = false
						break
					if src[_idx(x, y, cols)] == 0:
						solid = false
						break
				if not solid:
					break
			dst[_idx(gx, gy, cols)] = 1 if solid else 0
	return dst


func _morph_close(src: PackedByteArray, cols: int, rows: int, iterations: int) -> PackedByteArray:
	var out := src
	for _i in iterations:
		out = _morph_dilate(out, cols, rows)
		out = _morph_erode(out, cols, rows)
	return out


func _morph_open(src: PackedByteArray, cols: int, rows: int, iterations: int) -> PackedByteArray:
	var out := src
	for _i in iterations:
		out = _morph_erode(out, cols, rows)
		out = _morph_dilate(out, cols, rows)
	return out


func _mask_to_world_rect(x: int, y: int, w: int, h: int) -> Vector4i:
	var pos := GUIDE_OFFSET + Vector2(float(x), float(y)) * GUIDE_SCALE
	var size := Vector2(float(w), float(h)) * GUIDE_SCALE
	return Vector4i(int(round(pos.x)), int(round(pos.y)), maxi(int(round(size.x)), 1), maxi(int(round(size.y)), 1))


func _encode_boxes(grid: PackedByteArray, cols: int, rows: int, width: int, height: int) -> Array[Vector4i]:
	var boxes: Array[Vector4i] = []
	for gy in rows:
		var gx := 0
		while gx < cols:
			if grid[_idx(gx, gy, cols)] == 0:
				gx += 1
				continue
			var start := gx
			gx += 1
			while gx < cols and grid[_idx(gx, gy, cols)] != 0:
				gx += 1
			var run := gx - start
			if run < MIN_RUN_CELLS:
				continue
			var x := start * GRID
			var y := gy * GRID
			var w := mini(run * GRID, width - x)
			var h := mini(GRID, height - y)
			if w > 0 and h > 0:
				boxes.append(_mask_to_world_rect(x, y, w, h))
	return boxes


func _write_preview(grid: PackedByteArray, cols: int, rows: int, width: int, height: int) -> void:
	var preview := Image.create(width, height, false, Image.FORMAT_RGB8)
	preview.fill(Color.WHITE)
	for gy in rows:
		for gx in cols:
			if grid[_idx(gx, gy, cols)] == 0:
				continue
			var x0 := gx * GRID
			var y0 := gy * GRID
			var w := mini(GRID, width - x0)
			var h := mini(GRID, height - y0)
			preview.fill_rect(Rect2i(x0, y0, w, h), Color.RED)
	var err := preview.save_png(PREVIEW_PATH)
	if err != OK:
		push_warning("bake_city_blocks: could not save preview (%s)" % err)
	else:
		print("bake_city_blocks: preview → %s" % PREVIEW_PATH)


func _write_bin(boxes: Array[Vector4i]) -> bool:
	if boxes.size() > 0xFFFF:
		push_error("bake_city_blocks: too many boxes for uint16 count")
		return false
	var file := FileAccess.open(OUTPUT_PATH, FileAccess.WRITE)
	if file == null:
		push_error("bake_city_blocks: could not write %s" % OUTPUT_PATH)
		return false
	file.store_16(boxes.size())
	for box in boxes:
		file.store_16(box.x)
		file.store_16(box.y)
		file.store_16(box.z)
		file.store_16(box.w)
	file.close()
	return true
