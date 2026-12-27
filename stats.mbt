///|
/// Per-column summary statistics.
///
/// Everything here is computed in one pass over the column except the median,
/// which needs a sorted copy. Text sentinels (`min_value`/`max_value`) are
/// returned already formatted so callers only have to print them.

///|

///|
#derive(Eq, Debug)
pub(all) struct ColumnStats {
  /// Header name of the column.
  name : String
  /// Inferred kind of the column.
  kind : ColumnKind
  /// Number of data rows.
  total : Int32
  /// Rows whose cell is empty or whitespace-only.
  empty : Int32
  /// Number of distinct non-empty values (compared after trimming).
  unique : Int32
  /// Smallest value, formatted; for `Text` this is the lexicographic minimum.
  min_value : String?
  /// Largest value, formatted; for `Text` this is the lexicographic maximum.
  max_value : String?
  /// Arithmetic mean; only for `Integer` and `Float` columns.
  mean : Double?
  /// Median; only for `Integer` and `Float` columns.
  median : Double?
  /// Up to five most frequent non-empty values, most frequent first.
  top : Array[(String, Int32)]
}

///|
/// How many entries `ColumnStats::top` keeps at most.
pub let top_n : Int32 = 5

///|
/// Round `value` to at most `digits` decimal places and format it without
/// trailing zeros (so `2.5000` becomes `2.5` and `12.0` becomes `12`).
pub fn format_number(value : Double, digits~ : Int32 = 4) -> String {
  if !value.is_finite() {
    return value.to_string()
  }
  let mut scale = 1.0
  for _ in 0..<digits {
    scale = scale * 10.0
  }
  let mut rounded = (value * scale).round() / scale
  if rounded == 0.0 {
    rounded = 0.0
  }
  let chars = rounded.to_string().to_array()
  let mut end = chars.length()
  if chars.contains('.') {
    while end > 1 && chars[end - 1] == '0' {
      end = end - 1
    }
    if end > 1 && chars[end - 1] == '.' {
      end = end - 1
    }
  }
  let out = StringBuilder()
  for i in 0..<end {
    out.write_char(chars[i])
  }
  out.to_string()
}

///|
/// Statistics for the column at `index` (0-based).
///
/// The index is trusted; `stats_for_column` is meant for callers looping over
/// `0..<table.ncols()`.
pub fn stats_for_column(table : Table, index : Int32) -> ColumnStats {
  let name = table.headers[index]
  let values = table.column(index)
  let kind = infer_kind(values)
  let total = values.length()
  let counts : Map[String, Int32] = Map([])
  let mut empty = 0
  for value in values {
    let trimmed = value.trim()
    if trimmed.is_empty() {
      empty += 1
      continue
    }
    let key = trimmed.to_owned()
    let seen = counts.get(key).unwrap_or(0)
    counts.set(key, seen + 1)
  }
  let unique = counts.length()
  let (min_value, max_value, mean, median) = column_sentinels(values, kind)
  let top = counts.to_array()
  top.sort_by(fn(a, b) {
    if a.1 != b.1 {
      return b.1 - a.1
    }
    String::lexical_compare(a.0, b.0)
  })
  if top.length() > top_n {
    top.truncate(top_n)
  }
  { name, kind, total, empty, unique, min_value, max_value, mean, median, top, }
}

///|
/// Statistics for a column looked up by name.
///
/// Raises `UnknownColumn` when no header matches.
pub fn column_stats(
  table : Table,
  name : String,
) -> ColumnStats raise MooncsvError {
  match table.column_index(name) {
    Some(index) => stats_for_column(table, index)
    None => raise UnknownColumn(name)
  }
}

///|
/// Compute (min, max, mean, median) for a column of the given kind.
fn column_sentinels(
  values : Array[String],
  kind : ColumnKind,
) -> (String?, String?, Double?, Double?) {
  match kind {
    ColumnKind::Empty => (None, None, None, None)
    ColumnKind::Text => {
      let mut lo : String? = None
      let mut hi : String? = None
      for value in values {
        let text = value.trim().to_owned()
        if text.is_empty() {
          continue
        }
        match lo {
          None => lo = Some(text)
          Some(current) =>
            if String::lexical_compare(text, current) < 0 {
              lo = Some(text)
            }
        }
        match hi {
          None => hi = Some(text)
          Some(current) =>
            if String::lexical_compare(text, current) > 0 {
              hi = Some(text)
            }
        }
      }
      (lo, hi, None, None)
    }
    ColumnKind::Boolean => {
      let mut seen_true = false
      let mut seen_false = false
      for value in values {
        let text = value.trim().to_lower()
        if text.is_empty() {
          continue
        }
        if text == "true" {
          seen_true = true
        } else if text == "false" {
          seen_false = true
        }
      }
      if seen_false && !seen_true {
        (Some("false"), Some("false"), None, None)
      } else if seen_true && !seen_false {
        (Some("true"), Some("true"), None, None)
      } else {
        (Some("false"), Some("true"), None, None)
      }
    }
    ColumnKind::Integer => numeric_sentinels(values, true)
    ColumnKind::Float => numeric_sentinels(values, false)
  }
}

///|
/// Numeric min/max/mean/median. `as_int` keeps 64-bit integer precision for
/// min/max on integer columns; everything else goes through `Double`.
fn numeric_sentinels(
  values : Array[String],
  as_int : Bool,
) -> (String?, String?, Double?, Double?) {
  let numbers : Array[Double] = []
  let mut int_lo : Int64? = None
  let mut int_hi : Int64? = None
  for value in values {
    let text = value.trim()
    if text.is_empty() {
      continue
    }
    let owned = text.to_owned()
    if as_int {
      match parse_int64(owned) {
        Some(n) => {
          numbers.push(n.to_double())
          match int_lo {
            None => int_lo = Some(n)
            Some(current) => if n < current { int_lo = Some(n) }
          }
          match int_hi {
            None => int_hi = Some(n)
            Some(current) => if n > current { int_hi = Some(n) }
          }
        }
        None => ()
      }
    } else {
      match parse_double(owned) {
        Some(d) => numbers.push(d)
        None => ()
      }
    }
  }
  if numbers.length() == 0 {
    return (None, None, None, None)
  }
  let count = numbers.length()
  let mut sum = 0.0
  for n in numbers {
    sum = sum + n
  }
  let mean = sum / count.to_double()
  let sorted = numbers.copy()
  sorted.sort()
  let mid = count / 2
  let median = if count % 2 == 1 {
    sorted[mid]
  } else {
    (sorted[mid - 1] + sorted[mid]) / 2.0
  }
  let (lo, hi) = if as_int {
    (Some(int_lo.unwrap().to_string()), Some(int_hi.unwrap().to_string()))
  } else {
    let mut lo = numbers[0]
    let mut hi = numbers[0]
    for n in numbers {
      if n < lo {
        lo = n
      }
      if n > hi {
        hi = n
      }
    }
    (Some(format_number(lo, digits=6)), Some(format_number(hi, digits=6)))
  }
  (lo, hi, Some(mean), Some(median))
}

///|
fn parse_int64(text : String) -> Int64? {
  Some(@string.parse_int64(text[:])) catch {
    _ => None
  }
}

///|
fn parse_double(text : String) -> Double? {
  Some(@string.parse_double(text[:])) catch {
    _ => None
  }
}
