/// One ordered part of a number label, using the type names from Intl.NumberFormat.
typedef NumberFormatPart = ({String type, String value});

abstract interface class PlatformNumberFormat {
  String format(num value);
  List<NumberFormatPart> parts(num value);
  String? range(num start, num end);
}
