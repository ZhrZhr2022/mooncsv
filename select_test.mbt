///|
test "select_columns reorders columns by name" {
  let table = @mooncsv.parse_csv("a,b,c\n1,2,3\n4,5,6\n")
  let picked = @mooncsv.select_columns(table, ["c", "a"])
  assert_eq(picked.headers, ["c", "a"])
  assert_eq(picked.rows[0], ["3", "1"])
  assert_eq(picked.rows[1], ["6", "4"])
}

///|
test "select_columns accepts 1-based indexes and mixed specs" {
  let table = @mooncsv.parse_csv("a,b,c\n1,2,3\n")
  let picked = @mooncsv.select_columns(table, ["2", "a"])
  assert_eq(picked.headers, ["b", "a"])
  assert_eq(picked.rows[0], ["2", "1"])
}

///|
test "select_columns lets a header name win over an index" {
  let table = @mooncsv.parse_csv("2,x\na,b\n")
  let picked = @mooncsv.select_columns(table, ["2"])
  assert_eq(picked.headers, ["2"])
  assert_eq(picked.rows[0], ["a"])
}

///|
test "select_columns allows repeated columns" {
  let table = @mooncsv.parse_csv("a,b\n1,2\n")
  let picked = @mooncsv.select_columns(table, ["a", "a"])
  assert_eq(picked.headers, ["a", "a"])
  assert_eq(picked.rows[0], ["1", "1"])
}

///|
test "select_columns reports unknown columns and empty selections" {
  let table = @mooncsv.parse_csv("a,b\n1,2\n")
  let missing = try {
    ignore(@mooncsv.select_columns(table, ["nope"]))
    ""
  } catch {
    e => e.message()
  }
  assert_eq(missing, "unknown column: nope")
  let out_of_range = try {
    ignore(@mooncsv.select_columns(table, ["3"]))
    ""
  } catch {
    e => e.message()
  }
  assert_eq(out_of_range, "unknown column: 3")
  let empty = try {
    ignore(@mooncsv.select_columns(table, []))
    ""
  } catch {
    e => e.message()
  }
  assert_eq(empty, "no columns selected")
}

///|
test "drop_columns keeps the remaining columns in order" {
  let table = @mooncsv.parse_csv("a,b,c\n1,2,3\n")
  let kept = @mooncsv.drop_columns(table, ["b"])
  assert_eq(kept.headers, ["a", "c"])
  assert_eq(kept.rows[0], ["1", "3"])
  let indexed = @mooncsv.drop_columns(table, ["1", "3"])
  assert_eq(indexed.headers, ["b"])
  assert_eq(indexed.rows[0], ["2"])
}

///|
test "drop_columns refuses to drop everything" {
  let table = @mooncsv.parse_csv("a,b\n1,2\n")
  let message = try {
    ignore(@mooncsv.drop_columns(table, ["a", "b"]))
    ""
  } catch {
    e => e.message()
  }
  assert_eq(message, "no columns left after dropping")
}

///|
test "select_columns output round-trips through to_csv" {
  let table = @mooncsv.parse_csv("name,note,city\nAlice,\"a, b\",Paris\n")
  let picked = @mooncsv.select_columns(table, ["city", "note"])
  assert_eq(@mooncsv.to_csv(picked), "city,note\nParis,\"a, b\"\n")
}
