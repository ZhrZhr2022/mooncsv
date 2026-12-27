///|
test "parse_csv reads header and rows" {
  let table = @mooncsv.parse_csv("name,age\nAlice,30\nBob,25\n")
  assert_eq(table.nrows(), 2)
  assert_eq(table.ncols(), 2)
  assert_eq(table.headers, ["name", "age"])
  assert_eq(table.rows[0], ["Alice", "30"])
  assert_eq(table.rows[1], ["Bob", "25"])
}

///|
test "parse_csv handles quoted commas, escaped quotes and embedded newlines" {
  let csv = "id,note\n1,\"hello, world\"\n2,\"say \"\"hi\"\"\"\n3,\"line one\nline two\"\n"
  let table = @mooncsv.parse_csv(csv)
  assert_eq(table.nrows(), 3)
  assert_eq(table.rows[0][1], "hello, world")
  assert_eq(table.rows[1][1], "say \"hi\"")
  assert_eq(table.rows[2][1], "line one\nline two")
}

///|
test "parse_csv strips a UTF-8 BOM and accepts CRLF line endings" {
  let table = @mooncsv.parse_csv("\u{FEFF}a,b\r\n1,2\r\n3,4\r\n")
  assert_eq(table.headers, ["a", "b"])
  assert_eq(table.rows[0], ["1", "2"])
  assert_eq(table.rows[1], ["3", "4"])
}

///|
test "parse_csv with has_header=false synthesises column names" {
  let table = @mooncsv.parse_csv("1,2\n3,4\n", has_header=false)
  assert_eq(table.headers, ["column1", "column2"])
  assert_eq(table.nrows(), 2)
  assert_eq(table.rows[0], ["1", "2"])
}

///|
test "parse_csv pads short rows and extends the header for long rows" {
  let table = @mooncsv.parse_csv("a,b\n1\n2,3,4\n")
  assert_eq(table.headers, ["a", "b", "column3"])
  assert_eq(table.rows[0], ["1", "", ""])
  assert_eq(table.rows[1], ["2", "3", "4"])
}

///|
test "parse_csv trims header cells and fills empty header names" {
  let table = @mooncsv.parse_csv(" name , ,city\nx,y,z\n")
  assert_eq(table.headers, ["name", "column2", "city"])
  assert_eq(table.rows[0], ["x", "y", "z"])
}

///|
test "parse_csv keeps cell text untouched" {
  let table = @mooncsv.parse_csv("a,b\n  padded  ,x\n")
  assert_eq(table.rows[0][0], "  padded  ")
}

///|
test "parse_csv supports a custom delimiter" {
  let table = @mooncsv.parse_csv("a\tb\n1\t2\n", delimiter='\t')
  assert_eq(table.headers, ["a", "b"])
  assert_eq(table.rows[0], ["1", "2"])
}

///|
test "parse_csv reports empty input" {
  let message = try {
    ignore(@mooncsv.parse_csv("  \n\n"))
    ""
  } catch {
    e => e.message()
  }
  assert_eq(message, "input is empty")
}

///|
test "parse_csv reports malformed CSV" {
  let message = try {
    ignore(@mooncsv.parse_csv("a,b\n1,\"unterminated\n"))
    ""
  } catch {
    e => e.message()
  }
  assert_true(message.has_prefix("malformed CSV"))
}

///|
test "to_csv quotes only fields that need it" {
  let table = @mooncsv.parse_csv(
    "a,b\n\"x,y\",\"he said \"\"hi\"\"\"\nplain,\n",
  )
  assert_eq(
    @mooncsv.to_csv(table),
    "a,b\n\"x,y\",\"he said \"\"hi\"\"\"\nplain,\n",
  )
}

///|
test "to_csv quotes fields that contain newlines or edge spaces" {
  let table = @mooncsv.parse_csv("a\n\"line one\nline two\"\n\" padded \"\n")
  assert_eq(@mooncsv.to_csv(table), "a\n\"line one\nline two\"\n\" padded \"\n")
}

///|
test "to_csv supports CRLF and a custom delimiter" {
  let table = @mooncsv.parse_csv("a,b\n1,2\n")
  assert_eq(@mooncsv.to_csv(table, delimiter='\t'), "a\tb\n1\t2\n")
  assert_eq(@mooncsv.to_csv(table, crlf=true), "a,b\r\n1,2\r\n")
}

///|
test "to_csv round-trips through parse_csv" {
  let source = "id,note\n1,\"hello, world\"\n2,\"say \"\"hi\"\"\"\n3,\"a\nb\"\n"
  let table = @mooncsv.parse_csv(source)
  let again = @mooncsv.parse_csv(@mooncsv.to_csv(table))
  assert_eq(again.headers, table.headers)
  assert_eq(again.rows, table.rows)
}
