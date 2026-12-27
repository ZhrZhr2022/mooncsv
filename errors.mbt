///|
/// Errors reported by mooncsv's public API.
///
/// The CLI maps every variant to a short message on stderr and exit code 2.
#derive(Eq, Debug)
pub suberror MooncsvError {
  /// The input contained no rows at all.
  EmptyInput
  /// The CSV text could not be parsed; the payload describes where.
  MalformedCsv(String)
  /// A column name or 1-based index did not match any header.
  UnknownColumn(String)
  /// A command/function was called without any column specification.
  EmptyColumnList
  /// Dropping columns would leave nothing behind.
  NoColumnsLeft
  /// `filter_rows` was called without any condition.
  NoConditions
}

///|
/// Human-readable message for an error.
pub fn MooncsvError::message(self : MooncsvError) -> String {
  match self {
    EmptyInput => "input is empty"
    MalformedCsv(detail) => "malformed CSV: " + detail
    UnknownColumn(name) => "unknown column: " + name
    EmptyColumnList => "no columns selected"
    NoColumnsLeft => "no columns left after dropping"
    NoConditions => "no filter conditions given"
  }
}

///|
pub impl Show for MooncsvError with fn output(
  self : MooncsvError,
  logger : &Logger,
) -> Unit {
  logger.write_string(self.message())
}
