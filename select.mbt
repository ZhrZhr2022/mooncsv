///|
/// Column selection: keep, reorder or drop columns.
///
/// A column spec is either an exact header name or a 1-based index
/// (`"1"` is the first column), matching the convention of command line
/// tools such as csvcut. Names win when a header literally looks like a
/// number.

///|

///|
/// Resolve one column spec (name or 1-based index) to a 0-based index.
pub fn resolve_column(table : Table, spec : String) -> Int32 raise MooncsvError {
  let wanted = spec.trim().to_owned()
  for i in 0..<table.headers.length() {
    if table.headers[i] == wanted {
      return i
    }
  }
  match parse_index(wanted) {
    Some(index) =>
      if index >= 0 && index < table.headers.length() {
        index
      } else {
        raise UnknownColumn(spec)
      }
    None => raise UnknownColumn(spec)
  }
}

///|
fn parse_index(text : String) -> Int32? {
  let chars = text.to_array()
  if chars.length() == 0 {
    return None
  }
  for c in chars {
    if !c.is_ascii_digit() {
      return None
    }
  }
  let value = @string.parse_int(text[:]) catch { _ => return None }
  if value >= 1 {
    Some(value - 1)
  } else {
    None
  }
}

///|
/// Build a new table with `columns` in the given order.
///
/// Specs may repeat (the same column appears twice in the output).
/// Raises `EmptyColumnList` for an empty selection and `UnknownColumn` when a
/// spec does not resolve.
pub fn select_columns(
  table : Table,
  columns : Array[String],
) -> Table raise MooncsvError {
  if columns.length() == 0 {
    raise EmptyColumnList
  }
  let indices = Array(capacity=columns.length())
  for spec in columns {
    indices.push(resolve_column(table, spec))
  }
  let headers = Array::makei(columns.length(), fn(i) {
    table.headers[indices[i]]
  })
  let rows = Array(capacity=table.rows.length())
  for row in table.rows {
    let projected = Array::makei(columns.length(), fn(i) { row[indices[i]] })
    rows.push(projected)
  }
  { headers, rows, }
}

///|
/// Build a new table without the listed columns, keeping the original order.
///
/// Raises `UnknownColumn` when a spec does not resolve and `NoColumnsLeft`
/// when nothing would remain.
pub fn drop_columns(
  table : Table,
  columns : Array[String],
) -> Table raise MooncsvError {
  let dropped = Array(capacity=columns.length())
  for spec in columns {
    dropped.push(resolve_column(table, spec))
  }
  let keep : Array[String] = []
  for i in 0..<table.headers.length() {
    let mut is_dropped = false
    for d in dropped {
      if d == i {
        is_dropped = true
      }
    }
    if !is_dropped {
      keep.push(table.headers[i])
    }
  }
  if keep.length() == 0 {
    raise NoColumnsLeft
  }
  select_columns(table, keep)
}
