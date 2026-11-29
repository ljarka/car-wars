# Validates game/translations/strings.csv: header keys,en,pl; every row has a unique key and
# non-empty en + pl. Prints "KEY<TAB><key>" for every valid key; problems as "ERR<TAB><msg>".
function parse(line,    i, ch, q, field, n) {
  n = 0; field = ""; q = 0
  for (i = 1; i <= length(line); i++) {
    ch = substr(line, i, 1)
    if (q) {
      if (ch == "\"") { if (substr(line, i + 1, 1) == "\"") { field = field "\""; i++ } else q = 0 }
      else field = field ch
    } else if (ch == "\"") q = 1
    else if (ch == ",") { F[++n] = field; field = "" }
    else field = field ch
  }
  F[++n] = field
  if (q) n = -1
  return n
}
{ sub(/\r$/, "") }
FNR == 1 { if ($0 != "keys,en,pl") print "ERR\theader must be 'keys,en,pl'"; next }
/^[[:space:]]*$/ { next }
{
  n = parse($0)
  if (n != 3) { printf "ERR\tline %d: expected 3 fields (got %d)\n", FNR, n; next }
  if (F[1] == "" || F[2] == "" || F[3] == "") { printf "ERR\tline %d: empty key/en/pl\n", FNR; next }
  if (F[1] in seen) { printf "ERR\tline %d: duplicate key %s\n", FNR, F[1]; next }
  seen[F[1]] = 1
  printf "KEY\t%s\n", F[1]
}
