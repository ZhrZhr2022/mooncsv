///|
fn sort_column(table : @mooncsv.Table, column : Int32) -> Array[String] {
  table.rows.map(fn(row) { row[column] })
}

///|
test "sort_rows orders numeric columns by value, not by text" {
  let table = @mooncsv.parse_csv("name,score\na,10\nb,2\nc,30\n")
  let sorted = @mooncsv.sort_rows(table, ["score"])
  assert_eq(sort_column(sorted, 0), ["b", "a", "c"])
}

///|
test "sort_rows keeps empty cells last in both directions" {
  let table = @mooncsv.parse_csv("name,score\na,10\nb,\nc,2\n")
  let asc = @mooncsv.sort_rows(table, ["score"])
  assert_eq(sort_column(asc, 0), ["c", "a", "b"])
  let desc = @mooncsv.sort_rows(table, ["score"], descending=true)
  assert_eq(sort_column(desc, 0), ["a", "c", "b"])
}

///|
test "sort_rows compares text columns lexicographically" {
  let table = @mooncsv.parse_csv(
    "region,city\nWest,Rome\nEast,Paris\nNorth,Oslo\n",
  )
  let asc = @mooncsv.sort_rows(table, ["region"])
  assert_eq(sort_column(asc, 0), ["East", "North", "West"])
  let desc = @mooncsv.sort_rows(table, ["region"], descending=true)
  assert_eq(sort_column(desc, 0), ["West", "North", "East"])
}

///|
test "sort_rows orders float columns numerically" {
  let table = @mooncsv.parse_csv("item,price\nx,10.25\ny,2.5\nz,1.75\n")
  let sorted = @mooncsv.sort_rows(table, ["price"])
  assert_eq(sort_column(sorted, 0), ["z", "y", "x"])
}

///|
test "sort_rows sorts by several keys, left to right" {
  let table = @mooncsv.parse_csv(
    "region,amount\nEast,10\nWest,5\nEast,2\nWest,8\nEast,30\n",
  )
  let sorted = @mooncsv.sort_rows(table, ["region", "amount"], descending=true)
  assert_eq(sorted.rows[0], ["West", "8"])
  assert_eq(sorted.rows[1], ["West", "5"])
  assert_eq(sorted.rows[2], ["East", "30"])
  assert_eq(sorted.rows[3], ["East", "10"])
  assert_eq(sorted.rows[4], ["East", "2"])
}

///|
test "sort_rows falls back to text when a column is not numeric" {
  let table = @mooncsv.parse_csv("v\n10\n2\nx\n")
  let sorted = @mooncsv.sort_rows(table, ["v"])
  assert_eq(sort_column(sorted, 0), ["10", "2", "x"])
}

///|
test "sort_rows keeps the input order for ties and accepts indexes" {
  let table = @mooncsv.parse_csv("id,team\n1,b\n2,a\n3,b\n4,a\n")
  let sorted = @mooncsv.sort_rows(table, ["2"])
  assert_eq(sort_column(sorted, 0), ["2", "4", "1", "3"])
}

///|
test "sort_rows trims cells before comparing" {
  let table = @mooncsv.parse_csv("v\n\" 10 \"\n\"2\"\n3\n")
  let sorted = @mooncsv.sort_rows(table, ["v"])
  assert_eq(sort_column(sorted, 0), ["2", "3", " 10 "])
}

///|
test "sort_rows leaves the input table untouched" {
  let table = @mooncsv.parse_csv("v\n3\n1\n2\n")
  ignore(@mooncsv.sort_rows(table, ["v"]))
  assert_eq(sort_column(table, 0), ["3", "1", "2"])
}

///|
test "sort_rows reports unknown keys and empty key lists" {
  let table = @mooncsv.parse_csv("a,b\n1,2\n")
  let missing = try {
    ignore(@mooncsv.sort_rows(table, ["nope"]))
    ""
  } catch {
    e => e.message()
  }
  assert_eq(missing, "unknown column: nope")
  let empty = try {
    ignore(@mooncsv.sort_rows(table, []))
    ""
  } catch {
    e => e.message()
  }
  assert_eq(empty, "no columns selected")
}
