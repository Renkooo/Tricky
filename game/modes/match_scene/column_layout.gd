class_name ColumnLayout
extends RefCounted
## Pure screen layout of the match columns (no nodes, unit-tested). Column 0 is the local one when `has_local`
## (camera.local_share of the width), the others share the rest. With few players they stand in ONE row; from
## `rows_from` players on the opponents go into up to `max_rows` rows inside the right part (first rows get
## the extra column), each row column `1/rows` of the height, and its camera shows `opponent_cells / rows` rows.

## Returns {"rects": Array[Rect2], "cells": Array[float]} (one entry per column, same order as the input).
## `y0`/`h` = top and height of the column area; `stride_px` = world distance between tower origins (a column
## never shows its neighbour); `cells` = visible cell rows of the camera of that column (before width wins).
static func compute(n: int, has_local: bool, vp: Vector2, y0: float, h: float, stride_px: float,
		gap: float, local_cells: float, opp_cells: float, share: float, rows_from: int, max_rows: int) -> Dictionary:
	var rects: Array[Rect2] = []
	var cells: Array[float] = []
	if n <= 0:
		return {"rects": rects, "cells": cells}
	var opp: int = n - (1 if has_local else 0)
	var rows: int = 1
	if has_local and n >= rows_from and max_rows > 1:
		rows = clampi(max_rows, 1, maxi(opp, 1))
	var per_row: int = ceili(float(opp) / rows) if has_local else n
	var row_h: float = (h - gap * (rows - 1)) / rows
	var cols: int = (1 if has_local else 0) + (per_row if has_local else n)
	var avail: float = vp.x - (cols + 1) * gap
	var local_share: float = share if (has_local and opp > 0) else 1.0 / maxi(n, 1)
	var opp_w: float = 0.0
	if has_local:
		opp_w = avail * (1.0 - local_share) / maxi(per_row, 1) if opp > 0 else 0.0
	else:
		opp_w = avail / n
	var opp_cells_row: float = opp_cells / rows
	var widths: Array[float] = []
	var row_cells: Array[float] = []
	var row_of: Array[int] = []
	for i in n:
		var local: bool = has_local and i == 0
		var row: int = 0
		if not local and rows > 1:
			# the first rows take the extra columns: 9 opponents -> 5 + 4
			var idx: int = i - (1 if has_local else 0)
			while row < rows - 1 and idx >= _row_count(opp, rows, row):
				idx -= _row_count(opp, rows, row)
				row += 1
		var c: float = local_cells if local else opp_cells_row
		var hh: float = h if local else row_h
		var w: float = avail * local_share if local else opp_w
		widths.append(minf(w, stride_px * hh / (c * Grid.CELL)))
		row_cells.append(c)
		row_of.append(row)
	# block width = widest row (local column belongs to every row's extent)
	var local_w: float = widths[0] if has_local else 0.0
	var block: float = 0.0
	for r in rows:
		var rw: float = 0.0
		var cnt: int = 0
		for i in n:
			if not (has_local and i == 0) and row_of[i] == r:
				rw += widths[i]
				cnt += 1
		block = maxf(block, rw + maxf(cnt - 1, 0) * gap)
	var total: float = block + ((local_w + gap) if has_local else 0.0)
	var x0: float = (vp.x - total) * 0.5
	for i in n:
		var local: bool = has_local and i == 0
		if local:
			rects.append(Rect2(x0, y0, widths[i], h))
		else:
			var x: float = x0 + ((local_w + gap) if has_local else 0.0)
			for j in i:  # previous columns of the same row
				if not (has_local and j == 0) and row_of[j] == row_of[i]:
					x += widths[j] + gap
			rects.append(Rect2(x, y0 + row_of[i] * (row_h + gap), widths[i], row_h))
		cells.append(row_cells[i])
	return {"rects": rects, "cells": cells}


## Opponent columns in row `row` when `opp` are spread over `rows` rows (earlier rows get the remainder).
static func _row_count(opp: int, rows: int, row: int) -> int:
	return floori(float(opp) / rows) + (1 if row < opp % rows else 0)
