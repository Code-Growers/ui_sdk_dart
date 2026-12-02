// Bundled with the two upstream modules by verify_calendar_headings.dart.
import { formatDate, formatDateRange } from "./format";

const { availableLocales } = JSON.parse(read(scriptArgs[0] + "/availableLocales.json"));
const locales = Intl.DateTimeFormat.supportedLocalesOf(availableLocales.full);
const extensions = ["", "-u-ca-japanese", "-u-ca-roc", "-u-ca-buddhist", "-u-nu-arab"];
const months = Array.from({ length: 12 }, (_, i) => String(i + 1).padStart(2, "0"));
const single = [
  "0001-01", "0643-06", "0645-03", "1000-02", "1868-11", "1911-12",
  "1912-01", "1989-01", "1989-02", "2019-04", "2019-05",
  ...months.map(month => "2026-" + month), "9999-12",
];
const intervals = [
  ["0001-01", "0001-05"], ["0643-06", "0645-03"], ["1450-01", "1451-01"],
  ["1868-08", "1868-11"], ["1911-12", "1912-01"], ["1989-01", "1989-02"],
  ["2019-04", "2019-05"], ["2019-05", "2019-07"], ["2026-03", "2027-03"],
  ["2026-10", "2026-12"], ["2026-12", "2027-01"], ["9999-02", "9999-12"],
  ...months.map((month, i) => ["2026-" + month, "2027-" + months[11 - i]]),
];
for (const base of locales) {
  for (const extension of extensions) {
    const locale = base + extension;
    for (const month of ["narrow", "short", "long"]) {
      const options = { month, year: "numeric" };
      const cases = [];
      for (const from of single) {
        const start = from + "-01";
        cases.push([start, null, formatDate(start, locale, options)]);
      }
      for (const [from, to] of intervals) {
        const start = from + "-01", end = to + "-01";
        cases.push([start, end, formatDateRange(start, end, locale, options)]);
      }
      print(JSON.stringify([locale, month, cases]));
    }
  }
}
