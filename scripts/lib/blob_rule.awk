# Blob rule for .tscn/.tres (ADR 0008 item 1). Prints "<file>:<line>: <reason>" per violation.
# - any Array(...) / Array[T](...) / Packed*Array(...) literal with > 64 top-level elements
# - inline ArrayMesh surfaces, inline Image data, Concave/ConvexPolygonShape3D with inline points
function check_literals(line,    rest, pos, i, ch, depth, commas, empty, n) {
  rest = line
  while (match(rest, /(Packed[A-Za-z0-9]+Array|Array(\[[^]]*\])?)\(/)) {
    pos = RSTART + RLENGTH
    depth = 1; commas = 0; empty = 1
    n = length(rest)
    for (i = pos; i <= n && depth > 0; i++) {
      ch = substr(rest, i, 1)
      if (ch == "(" || ch == "[" || ch == "{") depth++
      else if (ch == ")" || ch == "]" || ch == "}") depth--
      else if (ch == "," && depth <= 2) commas++
      if (depth > 0 && ch != " " && ch != "[" && ch != "]") empty = 0
    }
    if (!empty && commas + 1 > 64) {
      printf "%s:%d: inline array literal with %d elements (> 64)\n", FILENAME, FNR, commas + 1
    }
    rest = substr(rest, pos)
  }
}
/^\[/ { section = $0 }
{ check_literals($0) }
/^_surfaces[ =]/ { printf "%s:%d: inline ArrayMesh surfaces\n", FILENAME, FNR }
/^data = \{/ && section ~ /type="Image"/ { printf "%s:%d: inline Image data\n", FILENAME, FNR }
/^(points|data) = / && section ~ /type="(Concave|Convex)PolygonShape3D"/ {
  printf "%s:%d: inline collision hull points\n", FILENAME, FNR
}
