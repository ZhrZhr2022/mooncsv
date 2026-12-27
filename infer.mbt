///|
/// Column type inference.
///
/// A column's kind is decided from its non-empty cells only; empty cells
/// never force a column to `Text`. The probe order is
/// `Empty -> Integer -> Boolean -> Float -> Text`:
///
/// - `Integer`: every non-empty cell is an optionally signed run of digits
///   that fits in a 64-bit integer;
/// - `Boolean`: every non-empty cell is `true` or `false` (any case);
/// - `Float`: every non-empty cell parses as a finite decimal number
///   (covers integers too, e.g. `1.5`, `-2`, `3e8`);
/// - `Text`: anything else.

///|

///|
#derive(Eq, Debug)
pub(all) enum ColumnKind {
  Empty
  Integer
  Boolean
  Float
  Text
}

///|
/// Short lowercase label used in reports: `empty`, `int`, `bool`, `float`,
/// `text`.
pub fn ColumnKind::label(self : ColumnKind) -> String {
  match self {
    Empty => "empty"
    Integer => "int"
    Boolean => "bool"
    Float => "float"
    Text => "text"
  }
}

///|
/// Seed for type inference: the kind most kinds can widen to.
///
/// Kept private; callers use `infer_kind`.
fn is_bool_literal(text : String) -> Bool {
  let lower = text.to_lower()
  lower == "true" || lower == "false"
}

///|
fn parses_int(text : String) -> Bool {
  let chars = text.to_array()
  if chars.length() == 0 {
    return false
  }
  let mut start = 0
  if chars[0] == '+' || chars[0] == '-' {
    start = 1
  }
  if start >= chars.length() {
    return false
  }
  for i in start..<chars.length() {
    if !chars[i].is_ascii_digit() {
      return false
    }
  }
  try {
    ignore(@string.parse_int64(text[:]))
    true
  } catch {
    _ => false
  }
}

///|
fn parses_float(text : String) -> Bool {
  let chars = text.to_array()
  if chars.length() == 0 {
    return false
  }
  let first = chars[0]
  let looks_numeric = first.is_ascii_digit() ||
    first == '+' ||
    first == '-' ||
    first == '.'
  if !looks_numeric {
    return false
  }
  @string.parse_double(text[:]).is_finite() catch {
    _ => false
  }
}

///|
/// Infer the kind of a column from all of its cell values.
///
/// Cells containing only whitespace are ignored; if every cell is blank the
/// result is `ColumnKind::Empty`.
pub fn infer_kind(values : Array[String]) -> ColumnKind {
  let mut has_value = false
  let mut all_int = true
  let mut all_bool = true
  let mut all_float = true
  for value in values {
    let trimmed = value.trim()
    if trimmed.is_empty() {
      continue
    }
    has_value = true
    let text = trimmed.to_owned()
    if all_int && !parses_int(text) {
      all_int = false
    }
    if all_bool && !is_bool_literal(text) {
      all_bool = false
    }
    if all_float && !(parses_int(text) || parses_float(text)) {
      all_float = false
    }
  }
  if !has_value {
    ColumnKind::Empty
  } else if all_int {
    ColumnKind::Integer
  } else if all_bool {
    ColumnKind::Boolean
  } else if all_float {
    ColumnKind::Float
  } else {
    ColumnKind::Text
  }
}
