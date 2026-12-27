///|
test "infer_kind recognises integers" {
  assert_eq(@mooncsv.infer_kind(["1", "-2", " 3 ", ""]).label(), "int")
  assert_eq(@mooncsv.infer_kind(["0012", "7"]).label(), "int")
}

///|
test "infer_kind recognises floats" {
  assert_eq(@mooncsv.infer_kind(["1.5", "2", "-3e2"]).label(), "float")
  assert_eq(@mooncsv.infer_kind(["0.1", " 0.2 "]).label(), "float")
}

///|
test "infer_kind recognises booleans case-insensitively" {
  assert_eq(@mooncsv.infer_kind(["true", "FALSE", "True"]).label(), "bool")
}

///|
test "infer_kind recognises text and empty columns" {
  assert_eq(@mooncsv.infer_kind(["Alice", "Bob"]).label(), "text")
  assert_eq(@mooncsv.infer_kind(["1", "two"]).label(), "text")
  assert_eq(@mooncsv.infer_kind(["", "  "]).label(), "empty")
  assert_eq(@mooncsv.infer_kind([]).label(), "empty")
}

///|
test "stats_for_column summarises an integer column with a missing cell" {
  let table = @mooncsv.parse_csv("name,score\na,10\nb,\nc,30\nd,20\n")
  let stats = @mooncsv.stats_for_column(table, 1)
  assert_eq(stats.name, "score")
  assert_eq(stats.kind.label(), "int")
  assert_eq(stats.total, 4)
  assert_eq(stats.empty, 1)
  assert_eq(stats.unique, 3)
  assert_eq(stats.min_value, Some("10"))
  assert_eq(stats.max_value, Some("30"))
  assert_eq(stats.mean, Some(20.0))
  assert_eq(stats.median, Some(20.0))
}

///|
test "stats_for_column computes mean and median for floats and text columns" {
  let table = @mooncsv.parse_csv(
    "region,amount\nEast,10\nWest,30\nEast,20\nNorth,5\nWest,40\nWest,15\n",
  )
  let region = @mooncsv.stats_for_column(table, 0)
  assert_eq(region.kind.label(), "text")
  assert_eq(region.empty, 0)
  assert_eq(region.unique, 3)
  assert_eq(region.min_value, Some("East"))
  assert_eq(region.max_value, Some("West"))
  assert_eq(region.mean, None)
  assert_eq(region.median, None)
  assert_eq(region.top[0], ("West", 3))
  assert_eq(region.top[1], ("East", 2))
  assert_eq(region.top[2], ("North", 1))
  let amount = @mooncsv.stats_for_column(table, 1)
  assert_eq(amount.kind.label(), "int")
  assert_eq(amount.mean, Some(20.0))
  assert_eq(amount.median, Some(17.5))
  assert_eq(amount.min_value, Some("5"))
  assert_eq(amount.max_value, Some("40"))
}

///|
test "stats_for_column keeps only the five most frequent values" {
  let csv = "v\na\nb\nc\nd\ne\nf\nf\nc\n"
  let table = @mooncsv.parse_csv(csv)
  let stats = @mooncsv.stats_for_column(table, 0)
  assert_eq(stats.unique, 6)
  assert_eq(stats.top.length(), 5)
  assert_eq(stats.top[0], ("c", 2))
  assert_eq(stats.top[1], ("f", 2))
  assert_eq(stats.top[2], ("a", 1))
  assert_eq(stats.top[4], ("d", 1))
}

///|
test "stats_for_column summarises boolean and empty columns" {
  let table = @mooncsv.parse_csv("flag,blank\ntrue,\nfalse,\n")
  let flag = @mooncsv.stats_for_column(table, 0)
  assert_eq(flag.kind.label(), "bool")
  assert_eq(flag.min_value, Some("false"))
  assert_eq(flag.max_value, Some("true"))
  assert_eq(flag.unique, 2)
  assert_eq(flag.top[0], ("false", 1))
  let blank = @mooncsv.stats_for_column(table, 1)
  assert_eq(blank.kind.label(), "empty")
  assert_eq(blank.empty, 2)
  assert_eq(blank.unique, 0)
  assert_eq(blank.min_value, None)
  assert_eq(blank.max_value, None)
  assert_eq(blank.mean, None)
  assert_eq(blank.median, None)
  assert_eq(blank.top.length(), 0)
}

///|
test "stats_for_column formats float sentinels and trims whitespace" {
  let table = @mooncsv.parse_csv("x\n 1.50 \n\n2.25\n10.0\n")
  let stats = @mooncsv.stats_for_column(table, 0)
  assert_eq(stats.kind.label(), "float")
  assert_eq(stats.total, 3)
  assert_eq(stats.min_value, Some("1.5"))
  assert_eq(stats.max_value, Some("10"))
  assert_eq(stats.unique, 3)
}

///|
test "column_stats looks a column up by name" {
  let table = @mooncsv.parse_csv("a,b\n1,2\n")
  assert_eq(@mooncsv.column_stats(table, "b").name, "b")
  let message = try {
    ignore(@mooncsv.column_stats(table, "nope"))
    ""
  } catch {
    e => e.message()
  }
  assert_eq(message, "unknown column: nope")
}

///|
test "format_number rounds and drops trailing zeros" {
  assert_eq(@mooncsv.format_number(2.5), "2.5")
  assert_eq(@mooncsv.format_number(2.0), "2")
  assert_eq(@mooncsv.format_number(1.23456, digits=2), "1.23")
  assert_eq(@mooncsv.format_number(1.235, digits=2), "1.24")
  assert_eq(@mooncsv.format_number(-0.00001, digits=2), "0")
  assert_eq(@mooncsv.format_number(120.0, digits=4), "120")
}
