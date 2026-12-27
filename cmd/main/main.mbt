///|
/// mooncsv command line entry point.
///
/// Every subcommand is a small argument loop followed by one library call;
/// all logic that can be tested lives in the root package.

///|
/// Print an error on stderr and terminate with exit code 2.
fn[T] fail_cmd(message : String) -> T {
  eprintln("mooncsv: " + message)
  @env.exit(2)
}

///|
/// `-d` values: a single character, or `\t` / `tab` for a tab.
fn parse_delimiter(value : String) -> Char? {
  if value == "\\t" || value == "tab" || value == "TAB" {
    return Some('\t')
  }
  let chars = value.to_array()
  if chars.length() == 1 {
    Some(chars[0])
  } else {
    None
  }
}

///|
/// Split `-c a,b,c` into a list of trimmed, non-empty column specs.
fn split_specs(text : String) -> Array[String] {
  let out : Array[String] = []
  for part in text.split(",") {
    let trimmed = part.trim().to_owned()
    if !trimmed.is_empty() {
      out.push(trimmed)
    }
  }
  out
}

///|
/// Read and parse `path`, turning I/O and CSV errors into CLI failures.
fn read_table(
  path : String,
  delimiter : Char,
  has_header : Bool,
) -> @mooncsv.Table {
  let text = @fs.read_file_to_string(path) catch {
    IOError(msg) => fail_cmd("cannot read " + path + ": " + msg)
  }
  @mooncsv.parse_csv(text, delimiter~, has_header~) catch {
    e => fail_cmd(e.message())
  }
}

///|
fn main {
  let args = @env.args()
  if args.length() < 2 {
    print_help()
    @env.exit(1)
  }
  let command = args[1]
  if command == "stats" {
    run_stats(args, 2)
  } else if command == "select" {
    run_select(args, 2)
  } else if command == "help" || command == "-h" || command == "--help" {
    print_help()
  } else if command == "--version" || command == "-V" {
    println(@mooncsv.version)
  } else {
    fail_cmd("unknown command '" + command + "' (try `mooncsv help`)")
  }
}

///|
fn run_stats(args : Array[String], start : Int32) -> Unit {
  let mut delimiter = ','
  let mut has_header = true
  let mut file : String? = None
  let mut i = start
  while i < args.length() {
    let arg = args[i]
    if arg == "-d" || arg == "--delimiter" {
      if i + 1 >= args.length() {
        fail_cmd("option " + arg + " requires a value")
      }
      let value = args[i + 1]
      match parse_delimiter(value) {
        Some(c) => delimiter = c
        None => fail_cmd("invalid delimiter: " + value)
      }
      i += 2
    } else if arg == "-h" || arg == "--help" {
      print_stats_help()
      return
    } else if arg == "--no-header" {
      has_header = false
      i += 1
    } else if arg.has_prefix("-") && arg != "-" {
      fail_cmd("unknown option: " + arg)
    } else {
      file = Some(arg)
      i += 1
    }
  }
  let path = match file {
    Some(p) => p
    None => fail_cmd("missing input file (try `mooncsv stats --help`)")
  }
  let table = read_table(path, delimiter, has_header)
  for col in 0..<table.ncols() {
    if col > 0 {
      println("")
    }
    print_column_stats(@mooncsv.stats_for_column(table, col), col)
  }
}

///|
fn print_column_stats(s : @mooncsv.ColumnStats, index : Int32) -> Unit {
  println("#" + (index + 1).to_string() + "  " + s.name)
  println(
    "    type: " +
    s.kind.label() +
    "   rows: " +
    s.total.to_string() +
    "   empty: " +
    s.empty.to_string() +
    "   unique: " +
    s.unique.to_string(),
  )
  match (s.min_value, s.max_value) {
    (Some(lo), Some(hi)) => println("    min: " + lo + "   max: " + hi)
    _ => ()
  }
  match (s.mean, s.median) {
    (Some(mean), Some(median)) =>
      println(
        "    mean: " +
        @mooncsv.format_number(mean, digits=4) +
        "   median: " +
        @mooncsv.format_number(median, digits=4),
      )
    _ => ()
  }
  if s.top.length() > 0 {
    let out = StringBuilder()
    out.write_string("    top: ")
    for j in 0..<s.top.length() {
      if j > 0 {
        out.write_string(", ")
      }
      out.write_string(s.top[j].0)
      out.write_string(" (")
      out.write_string(s.top[j].1.to_string())
      out.write_string(")")
    }
    println(out.to_string())
  }
}

///|
fn run_select(args : Array[String], start : Int32) -> Unit {
  let mut delimiter = ','
  let mut columns : String? = None
  let mut file : String? = None
  let mut i = start
  while i < args.length() {
    let arg = args[i]
    if arg == "-d" || arg == "--delimiter" {
      if i + 1 >= args.length() {
        fail_cmd("option " + arg + " requires a value")
      }
      let value = args[i + 1]
      match parse_delimiter(value) {
        Some(c) => delimiter = c
        None => fail_cmd("invalid delimiter: " + value)
      }
      i += 2
    } else if arg == "-c" || arg == "--columns" {
      if i + 1 >= args.length() {
        fail_cmd("option " + arg + " requires a value")
      }
      columns = Some(args[i + 1])
      i += 2
    } else if arg == "-h" || arg == "--help" {
      print_select_help()
      return
    } else if arg.has_prefix("-") && arg != "-" {
      fail_cmd("unknown option: " + arg)
    } else {
      file = Some(arg)
      i += 1
    }
  }
  let spec_text = match columns {
    Some(c) => c
    None => fail_cmd("missing required option -c/--columns")
  }
  let path = match file {
    Some(p) => p
    None => fail_cmd("missing input file (try `mooncsv select --help`)")
  }
  let table = read_table(path, delimiter, true)
  let specs = split_specs(spec_text)
  let projected = @mooncsv.select_columns(table, specs) catch {
    e => fail_cmd(e.message())
  }
  let text = @mooncsv.to_csv(projected, delimiter~)
  println(text.trim_end(chars="\n").to_owned())
}

///|
fn print_stats_help() -> Unit {
  println("mooncsv stats — summarise every column of a CSV file")
  println("")
  println("USAGE")
  println("  mooncsv stats [options] <file.csv>")
  println("")
  println("OPTIONS")
  println(
    "  -d, --delimiter <char>   Field delimiter (default: ,; use \\t for tab)",
  )
  println("  --no-header              Treat the first row as data")
  println("  -h, --help               Show this message")
  println("")
  println(
    "For every column it prints the inferred type, row/empty/unique counts,",
  )
  println("min/max, mean/median (numeric columns) and up to five top values.")
}

///|
fn print_select_help() -> Unit {
  println("mooncsv select — keep and reorder columns of a CSV file")
  println("")
  println("USAGE")
  println("  mooncsv select -c <specs> [options] <file.csv>")
  println("")
  println("OPTIONS")
  println(
    "  -c, --columns <specs>    Comma-separated column names or 1-based indexes",
  )
  println(
    "  -d, --delimiter <char>   Field delimiter (default: ,; use \\t for tab)",
  )
  println("  -h, --help               Show this message")
  println("")
  println("EXAMPLES")
  println("  mooncsv select -c region,amount sales.csv")
  println("  mooncsv select -c 1,3 sales.csv")
}

///|
fn print_help() -> Unit {
  println("mooncsv — a small CSV toolkit written in MoonBit")
  println("")
  println("USAGE")
  println("  mooncsv <command> [options] <file.csv>")
  println("")
  println("COMMANDS")
  println(
    "  stats    Summarise columns: type, counts, min/max, mean/median, top values",
  )
  println("  select   Keep and reorder columns by name or 1-based index")
  println("  help     Show this message")
  println("")
  println("COMMON OPTIONS")
  println(
    "  -d, --delimiter <char>   Field delimiter (default: ,; use \\t for tab)",
  )
  println("  -h, --help               Show help for a command")
  println("  -V, --version            Print the version")
  println("")
  println("EXAMPLES")
  println("  moon run cmd/main -- stats examples/sales.csv")
  println("  moon run cmd/main -- select -c region,product examples/sales.csv")
  println("")
  println("PLANNED (not implemented yet)")
  println("  filter, sort, convert, format")
}
