/// Formats integer minor currency units without floating-point rounding.
abstract final class MinorCurrencyFormat {
  static String format(int minor) {
    final negative = minor < 0;
    final absolute = minor.abs();
    final major = absolute ~/ 100;
    final fraction = (absolute % 100).toString().padLeft(2, '0');
    return '${negative ? '-' : ''}$major.$fraction';
  }
}
