# Prints "file:line" for every GDScript line that joins statements with ';' (strings and
# comments ignored). Used by check-boundaries.sh: one statement per line keeps diffs readable
# and stops files from being squeezed under the 300-line cap instead of being split.
{
  s = $0
  gsub(/\\./, "", s)                 # drop escapes so \" does not end a string
  gsub(/"[^"]*"/, "\"\"", s)         # blank double-quoted strings
  gsub(/'[^']*'/, "''", s)           # blank single-quoted strings
  sub(/#.*/, "", s)                  # drop comments
  if (s ~ /;[[:space:]]*[^[:space:]]/) print FILENAME ":" FNR
}
