///|
/// Row filtering.
///
/// A filter is a list of conditions that must all hold (logical AND). Each
/// condition names a column (name or 1-based index), an operator and, for most
/// operators, a value. Cell text and the value are compared after trimming
/// surrounding whitespace.
///
/// Comparison rules:
///
/// - `Integer` / `Float` columns compare numerically when both sides parse as
///   numbers, otherwise they fall back to text comparison;
/// - `Boolean` columns compare case-insensitively for `Eq` / `Ne`;
/// - `Gt`, `Ge`, `Lt`, `Le` never match an empty cell;
/// - `Contains`, `StartsWith`, `EndsWith` do substring tests on the trimmed
///   cell text and are case-sensitive.

///|

///|
#derive(Eq, Debug)
pub(all) enum FilterOp {
  Eq
  Ne
  Gt
  Ge
  Lt
  Le
  Contains
  StartsWith
  EndsWith
  IsEmpty
  NotEmpty
}

///|
/// One filter condition. `value` is ignored by `IsEmpty` / `NotEmpty`.
#derive(Eq, Debug)
pub(all) struct FilterCond {
  column : String
  op : FilterOp
  value : String
}

///|
/// Build a condition; `value` defaults to the empty string for the operators
/// that do not need one.
pub fn FilterCond::new(
  column : String,
  op : FilterOp,
  value~ : String = "",
) -> FilterCond {
  { column, op, value, }
}

///|
/// A condition with its column resolved and value trimmed, ready to run on
/// every row.
priv struct CompiledCond {
  index : Int32
  kind : ColumnKind
  op : FilterOp
  value : String
}

///|
/// Return the rows that satisfy every condition, keeping the original order.
///
/// Raises `NoConditions` when `conditions` is empty and `UnknownColumn` when
/// a condition names a column that does not exist. A table where nothing
/// matches is valid output: it keeps its header and has zero rows.
pub fn filter_rows(
  table : Table,
  conditions : Array[FilterCond],
) -> Table raise MooncsvError {
  if conditions.length() == 0 {
    raise NoConditions
  }
  let compiled = Array(capacity=conditions.length())
  for cond in conditions {
    let index = resolve_column(table, cond.column)
    let rule : CompiledCond = {
      index,
      kind: infer_kind(table.column(index)),
      op: cond.op,
      value: cond.value.trim().to_owned(),
    }
    compiled.push(rule)
  }
  let rows = Array(capacity=table.rows.length())
  for row in table.rows {
    let mut keep = true
    for rule in compiled {
      if keep && !matches(rule, row[rule.index]) {
        keep = false
      }
    }
    if keep {
      rows.push(row)
    }
  }
  { headers: table.headers.copy(), rows, }
}

///|
fn matches(rule : CompiledCond, cell : String) -> Bool {
  let text = cell.trim().to_owned()
  let value = rule.value
  match rule.op {
    FilterOp::IsEmpty => text.is_empty()
    FilterOp::NotEmpty => !text.is_empty()
    FilterOp::Contains => text.contains(value)
    FilterOp::StartsWith => text.has_prefix(value)
    FilterOp::EndsWith => text.has_suffix(value)
    FilterOp::Eq => compare_values(rule, text, value) == 0
    FilterOp::Ne => compare_values(rule, text, value) != 0
    FilterOp::Gt =>
      match ordering(rule, text, value) {
        Some(order) => order > 0
        None => false
      }
    FilterOp::Ge =>
      match ordering(rule, text, value) {
        Some(order) => order >= 0
        None => false
      }
    FilterOp::Lt =>
      match ordering(rule, text, value) {
        Some(order) => order < 0
        None => false
      }
    FilterOp::Le =>
      match ordering(rule, text, value) {
        Some(order) => order <= 0
        None => false
      }
  }
}

///|
/// Ordering operators need two non-empty sides; anything else does not match.
fn ordering(rule : CompiledCond, left : String, right : String) -> Int32? {
  if left.is_empty() || right.is_empty() {
    return None
  }
  Some(compare_values(rule, left, right))
}

///|
/// Three-way comparison of two already trimmed cell texts.
fn compare_values(rule : CompiledCond, left : String, right : String) -> Int32 {
  match rule.kind {
    ColumnKind::Integer | ColumnKind::Float =>
      match (parse_double(left), parse_double(right)) {
        (Some(a), Some(b)) => if a < b { -1 } else if a > b { 1 } else { 0 }
        _ => String::lexical_compare(left, right)
      }
    ColumnKind::Boolean =>
      String::lexical_compare(left.to_lower(), right.to_lower())
    _ => String::lexical_compare(left, right)
  }
}
