/// Formats integer minor currency units without floating-point rounding.
///
/// String-based formatting also handles the minimum signed integer, whose
/// absolute value cannot be represented by a signed 64-bit integer.
abstract final class MinorCurrencyFormat {
  static String format(int minor) {
    final raw = minor.toString();
    final negative = raw.startsWith('-');
    final digits = (negative ? raw.substring(1) : raw).padLeft(3, '0');
    final split = digits.length - 2;
    final major = digits.substring(0, split);
    final fraction = digits.substring(split);
    return '${negative ? '-' : ''}$major.$fraction';
  }
}
