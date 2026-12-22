## A proposal for the guard of slice 325 (S-93): one pass over the bytes gives an upper bound of the work of `Md.parse` 0.0.7 and of `Readme.of_blocks`.
## One unit of `work` is 10 ns of the native probe (nightly 12-16, --opt=size). The weights come from cal.mjs. Each count is at least what the parser counts.
## A run: the lines between two blank lines. A paragraph, a table, a heading of the parser is always inside one run.
Guard :: [].{

	max_bytes : U64
	max_bytes = 128 * 1024

	## 10 ns each: 0.5 s.
	max_work : U64
	max_work = 50_000_000

	## Containers inside each other: the parser is recursive, and a line reads each open container.
	max_depth : U64
	max_depth = 100

	## The parser makes `columns x rows` cells, also for a row of one letter.
	max_cells : U64
	max_cells = 100_000

	fits : Str -> Bool
	fits = |text|
		text.count_utf8_bytes() <= Guard.max_bytes and {
			m = Guard.measure(text)
			m.work <= Guard.max_work and m.depth <= Guard.max_depth and m.cells <= Guard.max_cells
		}

	measure : Str -> { work : U64, depth : U64, cells : U64, lines : U64, starts : U64 }
	measure = |text| {
		bytes = text.to_utf8()
		var $work = 0
		var $cells = 0
		var $lines = 1
		var $starts = 0
		var $deepest = 0
		# In the file: `<`, `&`, `|`.
		var $angles = 0
		var $amps = 0
		var $pipes = 0
		var $run = no_run
		# In the line: only white space until now, the last byte of it is a carriage return, still in the container markers, the byte before, half the columns of white space and the markers.
		var $blank = Bool.True
		var $cr = Bool.False
		var $prefix = Bool.True
		var $before = 0
		var $half = 0
		var $bars = 0
		# The byte before is a backslash.
		var $slash = Bool.False
		for c in bytes {
			if $prefix {
				if c == ' ' {
					$half = $half + if (marker($before)) 3 else 1
				} else if c == '\t' {
					$half = $half + if (marker($before)) 6 else 4
				} else if c == '>' {
					$half = $half + 2
				} else if c == '\n' or c == '\r' {
					$half = $half + if (marker($before)) 2 else 0
				} else if !(marker(c) or digit(c)) {
					$prefix = Bool.False
					if c == '[' {
						$run = { ..$run, def: Bool.True }
					}
				} else if marker($before) {
					# Two marker bytes with no space between them: no container starts here.
					$prefix = Bool.False
				}
				$deepest = $deepest.max($half)
				$before = c
			}
			if c == '\n' {
				$lines = $lines + 1
				if $blank {
					$work = $work + cost($run)
					$cells = $cells + $run.lines * ($run.bars + 1)
					$run = no_run
				} else {
					$run = { ..$run, lines: $run.lines + 1, bytes: $run.bytes + 1, tokens: $run.tokens + 1, bars: $run.bars.max($bars) }
				}
				$blank = Bool.True
				$cr = Bool.False
				$prefix = Bool.True
				$before = 0
				$half = 0
				$bars = 0
			} else {
				if $blank {
					if $cr {
						$blank = Bool.False
					} else if c == '\r' {
						$cr = Bool.True
					} else if c != ' ' and c != '\t' {
						$blank = Bool.False
						if starts_block(c) {
							$starts = $starts + 1
						}
					}
				}
				if c == '|' {
					$pipes = $pipes + 1
					$bars = $bars + 1
					$run = { ..$run, bytes: $run.bytes + 1 }
				} else if c == '[' {
					$run = { ..$run, bytes: $run.bytes + 1, tokens: $run.tokens + 1, open: $run.open.min($run.bytes) }
				} else if c == ']' {
					# The text back to its `[`, at the most back to the first one of the run.
					label = if ($run.open < $run.bytes) $run.bytes - $run.open else 0
					$run = { ..$run, bytes: $run.bytes + 1, tokens: $run.tokens + 1, scans: $run.scans + 1, labels: $run.labels + label }
				} else if c == '<' {
					$angles = $angles + 1
					$run = { ..$run, bytes: $run.bytes + 1, tokens: $run.tokens + 1, scans: $run.scans + 3 }
				} else if c == '`' {
					escaped = if ($slash) 1 else 0
					$run = { ..$run, bytes: $run.bytes + 1, tokens: $run.tokens + 1, scans: $run.scans + escaped, ticks: $run.ticks + 1 }
				} else if c == '&' {
					$amps = $amps + 1
					$run = { ..$run, bytes: $run.bytes + 1, tokens: $run.tokens + 1, amps: $run.amps + 1 }
				} else if c == '*' or c == '_' or c == '!' or c == '\\' {
					$run = { ..$run, bytes: $run.bytes + 1, tokens: $run.tokens + 1 }
				} else {
					$run = { ..$run, bytes: $run.bytes + 1 }
				}
			}
			$slash = c == '\\'
		}
		$run = { ..$run, lines: $run.lines + 1, bars: $run.bars.max($bars) }
		cells = $cells + $run.lines * ($run.bars + 1)
		file = 6 * $lines * $lines + 22 * $starts * $starts + $angles * $angles // 2 + 1600 * $amps + 500 * $pipes + 50 * cells + 130 * bytes.len()
		{ work: $work + cost($run) + file, depth: $deepest // 2, cells, lines: $lines, starts: $starts }
	}
}

## `tokens`: the bytes that can make a token of the inline parser. `scans`: the bytes from which it can read to the end of the paragraph, with their weights.
## `labels`: the sum of the lengths of the texts that a `]` can close. `open`: the place of the first `[`. `ticks`: a run of backticks reads to the end
## only when no later run has its length, so with n backticks there are at most sqrt(2 n) such runs, and one more for each escaped backtick.
## `def`: a line starts with `[`, so the parser can read link definitions again at each line.
Run : { lines : U64, bytes : U64, tokens : U64, scans : U64, amps : U64, bars : U64, ticks : U64, labels : U64, open : U64, def : Bool }

no_run : Run
no_run = { lines: 0, bytes: 0, tokens: 0, scans: 0, amps: 0, bars: 0, ticks: 0, labels: 0, open: U64.highest, def: Bool.False }

cost : Run -> U64
cost = |r| 5 * r.tokens * r.tokens + (r.scans + r.ticks.min(80)) * r.bytes + 20 * r.labels + if (r.def) 12 * r.lines * (r.bytes + 300 * r.amps) else 0

starts_block : U8 -> Bool
starts_block = |c| c == '-' or c == '+' or c == '*' or c == '#' or c == '>' or c == '|' or c == '_' or c == '=' or digit(c)

## The last byte of a list marker.
marker : U8 -> Bool
marker = |c| c == '-' or c == '+' or c == '*' or c == '.' or c == ')'

digit : U8 -> Bool
digit = |c| c >= '0' and c <= '9'
