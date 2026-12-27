///|
/// A parsed CSV document: one header row plus rectangular data rows.
///
/// Invariants kept by every constructor in this library:
///
/// - `headers.length()` equals the number of cells in every row.
/// - Cell strings are never trimmed or otherwise rewritten, so a value keeps
///   exactly the text that appeared in the file.
#derive(Eq, Debug)
pub(all) struct Table {
  headers : Array[String]
  rows : Array[Array[String]]
}

///|
/// Number of data rows (the header row is not counted).
pub fn Table::nrows(self : Table) -> Int32 {
  self.rows.length()
}

///|
/// Number of columns.
pub fn Table::ncols(self : Table) -> Int32 {
  self.headers.length()
}

///|
/// Position of the first column called `name`, or `None`.
///
/// Column names are matched exactly (after header trimming done by
/// `parse_csv`).
pub fn Table::column_index(self : Table, name : String) -> Int32? {
  for i in 0..<self.headers.length() {
    if self.headers[i] == name {
      return Some(i)
    }
  }
  None
}

///|
/// All cells of column `index`, top to bottom.
///
/// Panics when `index` is out of range; callers normally get the index from
/// `column_index` or loop over `0..<ncols()`.
pub fn Table::column(self : Table, index : Int32) -> Array[String] {
  let out = Array(capacity=self.rows.length())
  for row in self.rows {
    out.push(row[index])
  }
  out
}
