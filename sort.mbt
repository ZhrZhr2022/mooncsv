///|
/// Row sorting.
///
/// Sorting is stable (ties keep their input order) and works on any number of
/// key columns, compared left to right. Each key's comparison mode is picked
/// automatically from the column kind:
///
/// - `Integer` / `Float` columns compare numerically (`2` sorts before `10`);
/// - every other column compares lexicographically (UTF-16 code units);
/// - empty cells always go last, also when sorting in descending order.

///|

///|
fn is_numeric_kind(kind : ColumnKind) -> Bool {
  match kind {
    ColumnKind::Integer | ColumnKind::Float => true
    _ => false
  }
}

///|
/// Return a table with the same columns and rows in sorted order.
///
/// `keys` are column specs as accepted by `resolve_column` (name or 1-based
/// index), most significant first. `descending=true` reverses the comparison
/// for every key, but keeps empty cells at the end.
///
/// Raises `EmptyColumnList` when `keys` is empty and `UnknownColumn` when a
/// key does not resolve.
pub fn sort_rows(
  table : Table,
  keys : Array[String],
  descending~ : Bool = false,
) -> Table raise MooncsvError {
  if keys.length() == 0 {
    raise EmptyColumnList
  }
  let columns = Array(capacity=keys.length())
  let numeric = Array(capacity=keys.length())
  for spec in keys {
    let index = resolve_column(table, spec)
    columns.push(index)
    numeric.push(is_numeric_kind(infer_kind(table.column(index))))
  }
  let order = Array::makei(table.rows.length(), fn(i) { i })
  order.sort_by(fn(a, b) {
    compare_rows(table, columns, numeric, descending, a, b)
  })
  let rows = Array(capacity=order.length())
  for i in order {
    rows.push(table.rows[i])
  }
  { headers: table.headers.copy(), rows, }
}

///|
/// Compare two data rows (by index) across all sort keys.
///
/// Returns a negative number when row `a` comes first, positive when row `b`
/// comes first, and 0 only for the very same row.
fn compare_rows(
  table : Table,
  columns : Array[Int32],
  numeric : Array[Bool],
  descending : Bool,
  a : Int32,
  b : Int32,
) -> Int32 {
  for k in 0..<columns.length() {
    let col = columns[k]
    let left = table.rows[a][col].trim().to_owned()
    let right = table.rows[b][col].trim().to_owned()
    let left_empty = left.is_empty()
    let right_empty = right.is_empty()
    if left_empty && right_empty {
      continue
    }
    if left_empty {
      return 1
    }
    if right_empty {
      return -1
    }
    let order = if numeric[k] {
      match (parse_double(left), parse_double(right)) {
        (Some(x), Some(y)) => if x < y { -1 } else if x > y { 1 } else { 0 }
        _ => String::lexical_compare(left, right)
      }
    } else {
      String::lexical_compare(left, right)
    }
    if order != 0 {
      return if descending { -order } else { order }
    }
  }
  a - b
}
