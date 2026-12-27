///|
/// CSV reading and writing.
///
/// Parsing is delegated to `moonbitlang/core/encoding/csv`, which follows
/// RFC 4180 for quoting (`"` doubles inside quoted fields, quoted fields may
/// contain delimiters and line breaks). On top of it this module adds:
///
/// - UTF-8 BOM stripping and blank-input detection;
/// - rectangular normalisation (short rows are padded, long rows extend the
///   header with `columnN` names);
/// - optional headerless input (`has_header=false` gives `column1`, ...).
///
/// Writing is implemented here so the output format is fully under our
/// control: fields are quoted only when necessary.

///|

///|
/// Remove a leading UTF-8 BOM (U+FEFF) if present.
fn strip_bom(text : String) -> StringView {
  text.trim_start(chars="\u{FEFF}")
}

///|
/// Parse CSV `text` into a `Table`.
///
/// - `delimiter` defaults to a comma; pass `'\t'` for TSV.
/// - `has_header=false` treats every row as data and synthesises column
///   names `column1`, `column2`, ...
///
/// An empty (or whitespace-only) input raises `EmptyInput`.
pub fn parse_csv(
  text : String,
  delimiter~ : Char = ',',
  has_header~ : Bool = true,
) -> Table raise MooncsvError {
  let cleaned = strip_bom(text)
  if cleaned.trim().is_empty() {
    raise EmptyInput
  }
  let decoded : Array[Array[String]] = @csv.decode(
    cleaned,
    delimiter~,
    fields_per_record=@csv.FieldsPerRecord::Variable,
  ) catch {
    e => raise MalformedCsv(e.to_string())
  }
  if decoded.length() == 0 {
    raise EmptyInput
  }
  let mut width = 0
  for row in decoded {
    if row.length() > width {
      width = row.length()
    }
  }
  let headers = Array(capacity=width)
  let first_data_row = if has_header {
    let head = decoded[0]
    for i in 0..<width {
      let raw = if i < head.length() { head[i] } else { "" }
      let name = raw.trim().to_owned()
      headers.push(if name.is_empty() { auto_column_name(i) } else { name })
    }
    1
  } else {
    for i in 0..<width {
      headers.push(auto_column_name(i))
    }
    0
  }
  let rows = Array(capacity=decoded.length() - first_data_row)
  for r in first_data_row..<decoded.length() {
    let source = decoded[r]
    let row = Array(capacity=width)
    for i in 0..<width {
      row.push(if i < source.length() { source[i] } else { "" })
    }
    rows.push(row)
  }
  { headers, rows, }
}

///|
/// Generated header name for column `index` (0-based): `column1`, ...
fn auto_column_name(index : Int32) -> String {
  "column" + (index + 1).to_string()
}

///|
/// True when `cell` must be quoted in CSV output.
///
/// A field is quoted when it contains the delimiter, a double quote, CR or
/// LF, or when it begins or ends with a space. Quotes inside are doubled.
fn needs_quotes(cell : String, delimiter : Char) -> Bool {
  if cell.is_empty() {
    return false
  }
  let chars = cell.to_array()
  if chars[0] == ' ' || chars[chars.length() - 1] == ' ' {
    return true
  }
  for c in chars {
    if c == delimiter || c == '"' || c == '\n' || c == '\r' {
      return true
    }
  }
  false
}

///|
/// Encode one field, quoting it only when required.
fn encode_cell(cell : String, delimiter : Char, out : StringBuilder) -> Unit {
  if !needs_quotes(cell, delimiter) {
    out.write_string(cell)
    return
  }
  out.write_char('"')
  for c in cell {
    if c == '"' {
      out.write_string("\"\"")
    } else {
      out.write_char(c)
    }
  }
  out.write_char('"')
}

///|
/// Write `table` as CSV text.
///
/// Every row (header first) is terminated by `\n`, or `\r\n` when
/// `crlf=true`.
pub fn to_csv(
  table : Table,
  delimiter~ : Char = ',',
  crlf~ : Bool = false,
) -> String {
  let eol = if crlf { "\r\n" } else { "\n" }
  let out = StringBuilder()
  write_row(table.headers, delimiter, eol, out)
  for row in table.rows {
    write_row(row, delimiter, eol, out)
  }
  out.to_string()
}

///|
fn write_row(
  cells : Array[String],
  delimiter : Char,
  eol : String,
  out : StringBuilder,
) -> Unit {
  for i in 0..<cells.length() {
    if i > 0 {
      out.write_char(delimiter)
    }
    encode_cell(cells[i], delimiter, out)
  }
  out.write_string(eol)
}
