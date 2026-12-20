# Deterministic source interface and full record layout; not a compiler ABI hash.
function compact(s) {
  gsub(/[[:space:]]+/, " ", s); sub(/^ /, "", s); sub(/ $/, "", s); return s
}
function finish_record(s, name, body) {
  name = s; sub(/^[[:space:]]*/, "", name); sub(/\*.*/, "", name)
  body = s; sub(/^.*RECORD[[:space:]]*/, "", body); sub(/[[:space:]]*END[[:space:]]*;.*$/, "", body)
  print "record " name " " compact(body)
  if (module == "JSON" && (name == "Event" || name == "Reader")) records++
  else if (module == "JSON.Writer" && name == "Writer") records++
  else bad = 1
}
function finish_proc(s, name, body, result, end) {
  name = s; sub(/^PROCEDURE[[:space:]]+/, "", name); sub(/\*.*/, "", name)
  body = s; sub(/^PROCEDURE[[:space:]]+[A-Za-z0-9_]+\*[[:space:]]*\(/, "", body)
  if (!match(body, /\)[[:space:]]*:[[:space:]]*(INTEGER|BOOLEAN)[[:space:]]*;/)) { bad = 1; return }
  end = substr(body, RSTART, RLENGTH); body = substr(body, 1, RSTART-1)
  result = end; sub(/^.*:[[:space:]]*/, "", result); sub(/[[:space:]]*;.*/, "", result)
  print "proc " name "(" compact(body) "):" result
  if (module == "JSON" && name ~ /^(Reset|ResetWithStack|ErrorAt|Next|NextWithStack|Finish|FinishWithStack)$/) procedures++
  else if (module == "JSON.Writer" && name ~ /^(Init|InitWithStack|BeginObject|BeginObjectWithStack|BeginArray|BeginArrayWithStack|EndObject|EndObjectWithStack|EndArray|EndArrayWithStack|Key|KeyWithStack|StringValue|StringValueWithStack|Number|NumberWithStack|BooleanValue|BooleanValueWithStack|NullValue|NullValueWithStack|Pull|Finish)$/) procedures++
  else bad = 1
}
BEGIN { print "oberon-json-source-interface-v1" }
FNR == 1 {
  if (modules == 1 && (records != 2 || procedures != 7)) bad = 1
  records = 0; procedures = 0; modules++; module = $0
  sub(/^MODULE[[:space:]]+/, "", module); sub(/;.*/, "", module)
  if ((modules == 1 && module != "JSON") || (modules == 2 && module != "JSON.Writer") || modules > 2) bad = 1
  print "module " module
  in_constants = 0
  next
}
/^CONST[[:space:]]*$/ { in_constants = 1; next }
/^TYPE([[:space:]]|$)/ { in_constants = 0 }
in_constants {
  s = $0
  while (match(s, /[A-Za-z][A-Za-z0-9_]*\*[[:space:]]*=[[:space:]]*[0-9]+[[:space:]]*;/)) {
    c = substr(s, RSTART, RLENGTH); gsub(/[[:space:]*;]/, "", c); print "const " c
    s = substr(s, RSTART + RLENGTH)
  }
}
recording {
  record = record " " $0
  if ($0 ~ /END[[:space:]]*;/) { finish_record(record); recording = 0 }
  next
}
/[A-Za-z][A-Za-z0-9_]*\*[[:space:]]*=[[:space:]]*RECORD/ {
  record = $0; sub(/^[[:space:]]*TYPE[[:space:]]+/, "", record)
  if ($0 ~ /END[[:space:]]*;/) finish_record(record)
  else recording = 1
  next
}
proc_recording {
  procedure = procedure " " $0
  if ($0 ~ /\)[[:space:]]*:[[:space:]]*(INTEGER|BOOLEAN)[[:space:]]*;/) { finish_proc(procedure); proc_recording = 0 }
  next
}
/^PROCEDURE[[:space:]]+[A-Za-z][A-Za-z0-9_]*\*/ {
  procedure = $0
  if ($0 ~ /\)[[:space:]]*:[[:space:]]*(INTEGER|BOOLEAN)[[:space:]]*;/) finish_proc(procedure)
  else proc_recording = 1
}
END {
  if (modules != 2 || records != 1 || procedures != 22 || recording || proc_recording || bad) exit 1
}
