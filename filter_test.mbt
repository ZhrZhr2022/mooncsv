///|
fn filter_ids(table : @mooncsv.Table) -> Array[String] {
  table.rows.map(fn(row) { row[0] })
}

///|
let sales_fixture : String =
  #|id,region,units,price,paid,note
  #|1,East,12,19.99,true,"gift wrap"
  #|2,West,3,49.50,false,
  #|3,East,20,18.75,true,"bulk order"
  #|4,North,1,120.00,false,"backordered, urgent"
  #|5,West,8,19.99,true,"gift wrap, blue"
  #|6,South,,118.00,false,

///|
test "filter_rows matches text equality and inequality" {
  let table = @mooncsv.parse_csv(sales_fixture)
  let east = @mooncsv.filter_rows(table, [
    @mooncsv.FilterCond::new("region", @mooncsv.FilterOp::Eq, value="East"),
  ])
  assert_eq(filter_ids(east), ["1", "3"])
  let not_east = @mooncsv.filter_rows(table, [
    @mooncsv.FilterCond::new("region", @mooncsv.FilterOp::Ne, value="East"),
  ])
  assert_eq(filter_ids(not_east), ["2", "4", "5", "6"])
}

///|
test "filter_rows compares integer columns numerically and skips empties" {
  let table = @mooncsv.parse_csv(sales_fixture)
  let gt = @mooncsv.filter_rows(table, [
    @mooncsv.FilterCond::new("units", @mooncsv.FilterOp::Gt, value="5"),
  ])
  assert_eq(filter_ids(gt), ["1", "3", "5"])
  let ge = @mooncsv.filter_rows(table, [
    @mooncsv.FilterCond::new("units", @mooncsv.FilterOp::Ge, value="12"),
  ])
  assert_eq(filter_ids(ge), ["1", "3"])
  let lt = @mooncsv.filter_rows(table, [
    @mooncsv.FilterCond::new("units", @mooncsv.FilterOp::Lt, value="3"),
  ])
  assert_eq(filter_ids(lt), ["4"])
  let le = @mooncsv.filter_rows(table, [
    @mooncsv.FilterCond::new("units", @mooncsv.FilterOp::Le, value="3"),
  ])
  assert_eq(filter_ids(le), ["2", "4"])
}

///|
test "filter_rows compares float columns numerically, including equality" {
  let table = @mooncsv.parse_csv(sales_fixture)
  let cheap = @mooncsv.filter_rows(table, [
    @mooncsv.FilterCond::new("price", @mooncsv.FilterOp::Eq, value="19.990"),
  ])
  assert_eq(filter_ids(cheap), ["1", "5"])
  let pricey = @mooncsv.filter_rows(table, [
    @mooncsv.FilterCond::new("price", @mooncsv.FilterOp::Gt, value="100"),
  ])
  assert_eq(filter_ids(pricey), ["4", "6"])
}

///|
test "filter_rows compares boolean columns case-insensitively" {
  let table = @mooncsv.parse_csv(sales_fixture)
  let paid = @mooncsv.filter_rows(table, [
    @mooncsv.FilterCond::new("paid", @mooncsv.FilterOp::Eq, value="TRUE"),
  ])
  assert_eq(filter_ids(paid), ["1", "3", "5"])
  let unpaid = @mooncsv.filter_rows(table, [
    @mooncsv.FilterCond::new("paid", @mooncsv.FilterOp::Ne, value="true"),
  ])
  assert_eq(filter_ids(unpaid), ["2", "4", "6"])
}

///|
test "filter_rows does substring tests on trimmed cell text" {
  let table = @mooncsv.parse_csv(sales_fixture)
  let gift = @mooncsv.filter_rows(table, [
    @mooncsv.FilterCond::new("note", @mooncsv.FilterOp::Contains, value="gift"),
  ])
  assert_eq(filter_ids(gift), ["1", "5"])
  let bulk = @mooncsv.filter_rows(table, [
    @mooncsv.FilterCond::new(
      "note",
      @mooncsv.FilterOp::StartsWith,
      value="bulk",
    ),
  ])
  assert_eq(filter_ids(bulk), ["3"])
  let blue = @mooncsv.filter_rows(table, [
    @mooncsv.FilterCond::new("note", @mooncsv.FilterOp::EndsWith, value="blue"),
  ])
  assert_eq(filter_ids(blue), ["5"])
}

///|
test "filter_rows supports is-empty and not-empty" {
  let table = @mooncsv.parse_csv(sales_fixture)
  let missing = @mooncsv.filter_rows(table, [
    @mooncsv.FilterCond::new("units", @mooncsv.FilterOp::IsEmpty),
  ])
  assert_eq(filter_ids(missing), ["6"])
  let present = @mooncsv.filter_rows(table, [
    @mooncsv.FilterCond::new("note", @mooncsv.FilterOp::NotEmpty),
  ])
  assert_eq(filter_ids(present), ["1", "3", "4", "5"])
  let all_notes = @mooncsv.filter_rows(table, [
    @mooncsv.FilterCond::new("note", @mooncsv.FilterOp::IsEmpty),
  ])
  assert_eq(filter_ids(all_notes), ["2", "6"])
}

///|
test "filter_rows combines conditions with AND" {
  let table = @mooncsv.parse_csv(sales_fixture)
  let east_big = @mooncsv.filter_rows(table, [
    @mooncsv.FilterCond::new("region", @mooncsv.FilterOp::Eq, value="East"),
    @mooncsv.FilterCond::new("units", @mooncsv.FilterOp::Gt, value="15"),
  ])
  assert_eq(filter_ids(east_big), ["3"])
  let none = @mooncsv.filter_rows(table, [
    @mooncsv.FilterCond::new("region", @mooncsv.FilterOp::Eq, value="East"),
    @mooncsv.FilterCond::new("paid", @mooncsv.FilterOp::Eq, value="false"),
  ])
  assert_eq(filter_ids(none), [])
}

///|
test "filter_rows orders non-numeric columns as text" {
  let table = @mooncsv.parse_csv(
    "id,date\n1,2026-11-02\n2,2026-12-03\n3,2026-12-20\n",
  )
  let since = @mooncsv.filter_rows(table, [
    @mooncsv.FilterCond::new("date", @mooncsv.FilterOp::Ge, value="2026-12-01"),
  ])
  assert_eq(filter_ids(since), ["2", "3"])
}

///|
test "filter_rows trims both the cell and the condition value" {
  let table = @mooncsv.parse_csv("city\n\" East \"\nWest\n")
  let hit = @mooncsv.filter_rows(table, [
    @mooncsv.FilterCond::new("city", @mooncsv.FilterOp::Eq, value="  East  "),
  ])
  assert_eq(hit.nrows(), 1)
  assert_eq(hit.rows[0][0], " East ")
}

///|
test "filter_rows with no matches keeps the header and drops all rows" {
  let table = @mooncsv.parse_csv("id,region\n1,East\n2,West\n")
  let empty = @mooncsv.filter_rows(table, [
    @mooncsv.FilterCond::new("region", @mooncsv.FilterOp::Eq, value="Nowhere"),
  ])
  assert_eq(empty.headers, ["id", "region"])
  assert_eq(empty.nrows(), 0)
  assert_eq(@mooncsv.to_csv(empty), "id,region\n")
}

///|
test "filter_rows reports unknown columns and empty condition lists" {
  let table = @mooncsv.parse_csv("a,b\n1,2\n")
  let missing = try {
    ignore(
      @mooncsv.filter_rows(table, [
        @mooncsv.FilterCond::new("nope", @mooncsv.FilterOp::Eq, value="x"),
      ]),
    )
    ""
  } catch {
    e => e.message()
  }
  assert_eq(missing, "unknown column: nope")
  let empty = try {
    ignore(@mooncsv.filter_rows(table, []))
    ""
  } catch {
    e => e.message()
  }
  assert_eq(empty, "no filter conditions given")
}
