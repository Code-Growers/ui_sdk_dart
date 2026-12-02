// Generate with Mozilla's SpiderMonkey shell (Firefox 145.0 jsshell) and
// an unpacked Unicode cldr-core 48.1.0 package. Run from the repo root:
// js tool/generate_date_locales.js path/to/cldr-core > packages/ui_sdk_core/lib/src/date_locale_data.dart
const cldr = (name) => JSON.parse(read(scriptArgs[0] + "/" + name + ".json"));
const { availableLocales } = cldr("availableLocales");
const locales = Intl.DateTimeFormat.supportedLocalesOf(availableLocales.full);
const sample = new Date(Date.UTC(2026, 9, 16));
const field = { year: "Y", month: "M", day: "D" };
const calendars = ["gregory", "japanese", "buddhist", "roc"];
const clean = (text) => text.replace(/[\u200e\u200f\u061c]/g, "");
const lowerCase = new Map();
const word = /[\p{L}\p{M}]+/gu;
const literal = (s) => JSON.stringify(s).replaceAll("$", "\\$");

function intern(table, value) {
  const key = JSON.stringify(value);
  if (!table.has(key)) table.set(key, table.size);
  return table.get(key);
}
// ICU's Japanese era boundaries, including the transition day in a split year.
function japaneseEras() {
  const f = new Intl.DateTimeFormat("en-u-ca-japanese", {
    era: "long",
    year: "numeric",
    timeZone: "UTC",
  });
  const eraAt = (ms) => f.formatToParts(ms).find((p) => p.type === "era").value;
  const starts = [];
  let previous = Date.UTC(1868, 0, 1);
  for (let year = 1868; year <= 2100; year++) {
    const until = Date.UTC(year, 11, 31);
    if (eraAt(previous) !== eraAt(until)) {
      let lo = previous / 86400000, hi = until / 86400000;
      while (hi - lo > 1) {
        const mid = Math.floor((lo + hi) / 2);
        if (eraAt(mid * 86400000) === eraAt(until)) hi = mid;
        else lo = mid;
      }
      starts.push(new Date(hi * 86400000));
    }
    previous = until;
  }
  return starts;
}
const dayNumber = (d) =>
  d.getUTCFullYear() * 10000 + (d.getUTCMonth() + 1) * 100 + d.getUTCDate();
const starts = {
  japanese: japaneseEras(),
  roc: [new Date("1912-01-01T00:00:00Z")],
  buddhist: [new Date("0001-01-01T00:00:00Z")],
  gregory: [new Date("0001-01-01T00:00:00Z")],
};
const longNames = new Map(), longFormats = new Map(), numberAffixes = new Map();
const lexicons = new Map(),
  formats = new Map(),
  eraSets = new Map(),
  byLocale = new Map();
const yearStrings = new Map(),
  yearIndexes = new Map(),
  yearBands = new Map(),
  yearFormats = new Map();
const years = Array.from(
  { length: 2051 },
  (_, index) => new Date(0).setUTCFullYear(index + 1, 0, 1),
);
function readYears(format, calendar, zero) {
  const formatter = format({ year: "numeric" });
  const rows = [];
  // Japanese eras can start in any year. The other calendars only change
  // era at the ROC epoch; the year then progresses linearly to 9999.
  const indexes = calendar === "japanese"
    ? years.keys()
    : [0, 1, 1909, 1910, 1911, 1912, 2025, 2050];
  for (const index of indexes) {
    const year = index + 1;
    let value = 0, era = "";
    const pattern = formatter.formatToParts(years[index]).map((part) => {
      if (part.type === "era") {
        era = part.value;
        return "{g}";
      }
      if (part.type !== "year") return part.value;
      return part.value.replace(/\p{Nd}+/u, (digits) => {
        value = Number(
          Array.from(
            digits,
            (digit) => digit.codePointAt(0) - zero.codePointAt(0),
          ).join(""),
        );
        return "{y}";
      });
    }).join("");
    const name = intern(yearStrings, pattern),
      caption = intern(yearStrings, era);
    const last = rows.at(-1);
    if (last && name === last[3] && caption === last[4]) {
      const elapsed = year - last[0];
      if (last[2] == null) last[2] = (value - last[1]) / elapsed;
      if (value === last[1] + elapsed * last[2]) continue;
    }
    rows.push([year, value, null, name, caption]);
  }
  for (const row of rows) row[2] ??= 0;
  const indexesOf = (column) => {
    const ids = rows.map((row) => row[column]);
    return intern(
      yearIndexes,
      ids.every((id) => id === ids[0]) ? [ids[0]] : ids,
    );
  };
  return intern(yearFormats, [
    intern(yearBands, rows.map((row) => row.slice(0, 3))),
    indexesOf(3),
    indexesOf(4),
  ]);
}
function readMonthChoices(format, zero) {
  return ["narrow", "short", "long"].map((month) => {
    const formatter = format({ month });
    const alternate = format({
      month,
      numberingSystem: zero === "0" ? "arab" : "latn",
    });
    const names = Array.from({ length: 12 }, (_, i) => {
      const date = Date.UTC(2026, i, 1);
      const other = alternate.formatToParts(date).find((p) =>
        p.type === "month"
      ).value;
      return formatter.formatToParts(date).map((p) =>
        p.type === "month" && /^\p{Nd}+$/u.test(p.value) && p.value !== other
          ? (p.value.startsWith(zero) ? "{mm}" : "{m}")
          : p.value
      ).join("");
    });
    return intern(longNames, names);
  });
}
const headingFormats = new Map(), headingGroups = new Map();
const utcMonth = (year, month) =>
  new Date(0).setUTCFullYear(year, month - 1, 1);
// Month headings refer to the first of each month. Keep one shared set of
// era boundaries across all languages, including the historical Japanese eras.
function monthEras(calendar) {
  const format = new Intl.DateTimeFormat("en", {
    timeZone: "UTC",
    calendar,
    year: "numeric",
    era: "long",
  });
  const eras = [];
  for (let year = 1; year <= 2026; year++) {
    for (let month = 1; month <= 12; month++) {
      const ms = utcMonth(year, month);
      const parts = format.formatToParts(ms);
      const name = parts.find((p) => p.type === "era").value;
      if (eras.at(-1)?.name === name) continue;
      const number = Number(parts.find((p) => p.type === "year").value);
      const step = calendar === "roc" && year < 1912 ? -1 : 1;
      eras.push({
        name,
        ms,
        start: year * 100 + month,
        offset: number - year * step,
        step,
      });
    }
  }
  return eras;
}
const headingEras = calendars.map(monthEras);
const intervalMatrices = new Map(), intervals = new Map();
// Most interval parts are constant or depend on only one endpoint's month.
function intervalMatrix(cells) {
  function collect(indexOf, size) {
    const ids = Array(size).fill(-1);
    for (let i = 0; i < cells.length; i++) {
      if (cells[i] === undefined) continue;
      const j = indexOf(i);
      if (ids[j] !== -1 && ids[j] !== cells[i]) return null;
      ids[j] = cells[i];
    }
    return ids;
  }
  const axes = [[1, () => 0], [12, (i) => Math.floor(i / 12)], [
    12,
    (i) => i % 12,
  ], [144, (i) => i]];
  for (const [axis, [size, index]] of axes.entries()) {
    const ids = collect(index, size);
    if (ids) return intern(intervalMatrices, [axis, intern(yearIndexes, ids)]);
  }
}
function intervalCaptions(f, eras, kind) {
  const values = eras.map((era, i) => {
    const year = Math.floor(era.start / 100), month = era.start % 100;
    let a = era.ms, b, side = "startRange";
    if (kind === "era") {
      if (i === eras.length - 1) {
        b = a;
        a = eras[0].ms;
        side = "endRange";
      } else {
        b = eras.at(-1).ms;
      }
    } else if (kind === "year") {
      b = utcMonth(year + 1, 1);
    } else {
      if (month === 12) a = utcMonth(year + 1, 1);
      const start = new Date(a);
      b = utcMonth(start.getUTCFullYear(), start.getUTCMonth() + 2);
    }
    const label = f.formatRangeToParts(a, b).find((p) =>
      p.type === "era" &&
      (p.source === side || p.source === "shared")
    )?.value ?? "";
    return intern(yearStrings, label);
  });
  return intern(
    yearIndexes,
    values.every((id) => id === values[0]) ? [values[0]] : values,
  );
}
function readInterval(f, alternate, leftYear, rightYear, zero, captions) {
  const pattern = [], left = [], right = [];
  const digits = (y) =>
    Array.from(
      String(y),
      (d) => String.fromCodePoint(zero.codePointAt(0) + Number(d)),
    ).join("");
  const civilYears = [digits(leftYear), digits(rightYear)];
  for (let a = 1; a <= 12; a++) {
    for (let b = 1; b <= 12; b++) {
      if (leftYear === rightYear && a >= b) continue;
      const i = (a - 1) * 12 + b - 1;
      const start = utcMonth(leftYear, a), end = utcMonth(rightYear, b);
      let alternative;
      const text = f.formatRangeToParts(start, end).map((p) => {
        const last = p.source === "endRange";
        const field = last ? "b" : "a";
        if (p.type === "month") {
          let name = p.value;
          if (/^\p{Nd}+$/u.test(name)) {
            alternative ??= alternate.formatRangeToParts(start, end);
            const other = alternative.find((o) =>
              o.type === p.type && o.source === p.source
            );
            if (other && other.value !== name) {
              name = name.startsWith(zero) ? "{mm}" : "{m}";
            }
          }
          (last ? right : left)[i] = intern(yearStrings, name);
          return "{" + field + "m}";
        }
        if (p.type === "year") {
          // A fallback interval can mark an endpoint-specific year as shared.
          if (leftYear !== rightYear && p.value === civilYears[1]) {
            return "{bv}";
          }
          return "{" + field +
            (p.value === civilYears[last ? 1 : 0] ? "v}" : "y}");
        }
        if (p.type === "era") return "{" + field + "g}";
        if (p.type !== "literal" && p.type !== "dayPeriod") {
          throw new Error("Unexpected interval part " + p.type);
        }
        return p.value.replace(/[\u2009\u202f]/g, " ");
      }).join("");
      pattern[i] = intern(yearStrings, text);
    }
  }
  return intern(intervals, [
    intervalMatrix(pattern),
    intervalMatrix(left),
    intervalMatrix(right),
    captions,
  ]);
}
function readHeadings(format, calendar, zero) {
  const eraSet = calendars.indexOf(calendar), eras = headingEras[eraSet];
  const widths = ["narrow", "short", "long"].map((month) => {
    const options = { year: "numeric", month };
    const f = format(options),
      alternate = format({
        ...options,
        numberingSystem: zero === "0" ? "arab" : "latn",
      });
    const names = [];
    const patterns = Array.from({ length: 12 }, (_, i) => {
      const date = utcMonth(2026, i + 1);
      const other = alternate.formatToParts(date).find((p) =>
        p.type === "month"
      ).value;
      return f.formatToParts(date).map((p) => {
        if (
          p.type === "month" && /^\p{Nd}+$/u.test(p.value) && p.value !== other
        ) {
          names.push("");
          return p.value.startsWith(zero) ? "{mm}" : "{m}";
        }
        if (p.type === "month") {
          names.push(p.value);
          return "{n}";
        }
        if (p.type === "year") return "{y}";
        if (p.type === "era") return "{g}";
        return p.value;
      }).join("");
    });
    const captions = eras.map((era) =>
      intern(
        yearStrings,
        f.formatToParts(era.ms).find((p) => p.type === "era")?.value ?? "",
      )
    );
    // Some Japanese year formats render the first year as 元.
    const first = f.formatToParts(utcMonth(2019, 6)).find((p) =>
      p.type === "year"
    ).value;
    const firstYear = calendar === "japanese" && !/\p{Nd}/u.test(first)
      ? first
      : "";
    const year = f.formatToParts(sample).find((p) => p.type === "year").value;
    const civilYear = year === Array.from("2026", (digit) =>
      String.fromCodePoint(zero.codePointAt(0) + Number(digit))).join("");
    const yearPart = (ms) =>
      f.formatToParts(ms).find((p) =>
        p.type === "year"
      ).value;
    const negativePart = calendar === "japanese"
      ? yearPart(utcMonth(640, 6))
      : "";
    const negative =
      negativePart.replace(/\p{Nd}+/u, "{v}") === "{v}" || !negativePart
        ? "-{v}"
        : negativePart.replace(/\p{Nd}+/u, "{v}");
    // A skeleton can request the week-based year. On January 1 it can
    // still be the prior year, depending on the weekday.
    let priorJanuary = 0;
    for (let y = 2010; y <= 2020; y++) {
      const ms = utcMonth(y, 1);
      if (civilYear && yearPart(ms) !== yearPart(utcMonth(y, 7))) {
        priorJanuary |= 1 << (new Date(ms).getUTCDay());
      }
    }
    const compact = (table, values) =>
      intern(
        table,
        values.every((v) =>
            v === values[0]
          )
          ? [values[0]]
          : values,
      );
    const sameYear = readInterval(
      f,
      alternate,
      2026,
      2026,
      zero,
      intervalCaptions(f, eras, "month"),
    );
    const acrossYear = readInterval(
      f,
      alternate,
      2026,
      2027,
      zero,
      intervalCaptions(f, eras, "year"),
    );
    const acrossEra = calendar === "japanese" || calendar === "roc"
      ? readInterval(
        f,
        alternate,
        1909,
        2026,
        zero,
        intervalCaptions(f, eras, "era"),
      )
      : acrossYear;
    return intern(headingFormats, [
      compact(longNames, patterns),
      compact(longNames, names),
      compact(yearIndexes, captions),
      firstYear,
      civilYear,
      negative,
      priorJanuary,
      sameYear,
      acrossYear,
      acrossEra,
    ]);
  });
  return intern(headingGroups, [eraSet, ...widths]);
}
// Keep month and weekday names in their grammatical context. Some locales
// also change the literal before a month (for example Catalan "d’abril").
function readLongFormat(format, calendar, zero, affixes) {
  const options = {
    weekday: "long",
    year: "numeric",
    month: "long",
    day: "numeric",
  };
  const full = format(options);
  const otherDigits = format({
    ...options,
    numberingSystem: zero === "0" ? "arab" : "latn",
  });
  const part = (date, type) =>
    full.formatToParts(date).find((p) => p.type === type)?.value ?? "";
  const monthNames = [], patterns = [];
  for (let month = 0; month < 12; month++) {
    const date = new Date(Date.UTC(2026, month, 1));
    const parts = full.formatToParts(date);
    const monthName = parts.find((p) => p.type === "month").value;
    const numericMonth = /^\p{Nd}+$/u.test(monthName) &&
      otherDigits.formatToParts(date).find((p) => p.type === "month").value !==
        monthName;
    monthNames.push(numericMonth ? "" : monthName);
    patterns.push(
      parts.map((p) => {
        switch (p.type) {
          case "literal":
            return p.value;
          case "day":
            return p.value.startsWith(zero) ? "{dd}" : "{d}";
          case "weekday":
            return "{w}";
          case "month":
            return numericMonth
              ? (monthName.startsWith(zero) ? "{mm}" : "{n}")
              : "{m}";
          case "year":
            return "{y}";
          case "era":
            return "{g}";
          default:
            throw new Error("Unexpected date part " + p.type);
        }
      }).join(""),
    );
  }
  const weekdays = Array.from(
    { length: 7 },
    (_, i) => part(new Date(Date.UTC(2026, 0, 5 + i)), "weekday"),
  );
  const eraLabels = [], firstYears = [];
  for (const start of starts[calendar]) {
    const sample = calendar === "japanese"
      ? start
      : new Date(Date.UTC(2026, 9, 16));
    eraLabels.push(part(sample, "era"));
    firstYears.push(calendar === "japanese" ? part(start, "year") : "");
  }
  const compact = (values) =>
    intern(
      longNames,
      values.every((v) => v === values[0]) ? [values[0]] : values,
    );
  const weekdayNames = ["narrow", "short", "long"].map((weekday) => {
    const formatter = format({ weekday });
    return Array.from(
      { length: 7 },
      (_, i) => formatter.format(new Date(Date.UTC(2026, 0, 4 + i))),
    );
  });
  const dayOnly = format({ day: "numeric" });
  const dayPatterns = Array.from(
    { length: 31 },
    (_, i) =>
      dayOnly.formatToParts(new Date(Date.UTC(2000, 0, i + 1)))
        .map((p) =>
          p.type === "day"
            ? p.value.replace(
              /\p{Nd}+/u,
              (digits) => digits.startsWith(zero) ? "{dd}" : "{d}",
            )
            : p.value
        ).join(""),
  );
  return intern(
    longFormats,
    [
      ...[patterns, monthNames, weekdays, eraLabels, firstYears].map(compact),
      ...weekdayNames.map((names) => intern(longNames, names)),
      compact(dayPatterns),
      ...readMonthChoices(format, zero),
      readYears(format, calendar, zero),
      readHeadings(format, calendar, zero),
      affixes,
      calendar === "japanese"
        ? null
        : calendar === "buddhist"
        ? -543
        : calendar === "roc"
        ? 1911
        : 0,
    ],
  );
}
function readFormat(tag, calendar, affixes) {
  function name(text) {
    for (const ch of text) {
      const upper = ch.toUpperCase();
      if (
        Array.from(upper).length === 1 && upper.codePointAt(0) > 127 &&
        upper !== upper.toLowerCase()
      ) {
        lowerCase.set(upper.codePointAt(0), upper.toLowerCase());
      }
    }
    return clean(text).toLocaleLowerCase(tag).replace(/\.$/, "");
  }
  const format = (options) =>
    new Intl.DateTimeFormat(tag, { timeZone: "UTC", calendar, ...options });
  const numeric = format({ year: "numeric", month: "2-digit", day: "2-digit" });
  const short = format({ dateStyle: "short" });
  const long = format({ year: "numeric", month: "long", day: "numeric" });
  const partsOf = (f) => f.formatToParts(sample);
  const order = (f) => partsOf(f).map((p) => field[p.type] ?? "").join("");
  const separator = (f) => {
    const parts = partsOf(f);
    return clean(
      parts[parts.findIndex((p) => p.type in field) + 1]?.value ?? "",
    ).trim();
  };
  const display = new Intl.DisplayNames(tag, { type: "dateTimeField" });
  const placeholder = partsOf(numeric).map((p) => {
    if (!(p.type in field)) return clean(p.value);
    const first = display.of(p.type)[0].toLocaleUpperCase(tag);
    const letter = first !== first.toLocaleLowerCase(tag)
      ? first
      : field[p.type];
    return letter.repeat(p.type === "year" ? 4 : 2);
  }).join("");
  const monthForms = [short];
  for (const month of ["long", "short"]) {
    monthForms.push(format({ month }), format({ day: "numeric", month }));
  }
  const months = Array.from({ length: 12 }, (_, i) => {
    const date = new Date(Date.UTC(2026, i, 16));
    const forms = monthForms.map((f) =>
      name(f.formatToParts(date).find((p) => p.type === "month").value)
    );
    return [...new Set(forms.filter((s) => /\p{L}/u.test(s)))].sort().join("|");
  });
  const words = new Set();
  for (const style of ["short", "medium", "long", "full"]) {
    for (const p of partsOf(format({ dateStyle: style }))) {
      if (p.type === "literal") {
        for (const token of name(p.value).match(word) ?? []) {
          words.add(token);
        }
      }
    }
  }
  for (const width of ["long", "short"]) {
    const f = format({ weekday: width });
    for (let d = 1; d <= 7; d++) {
      words.add(name(f.format(new Date(Date.UTC(2026, 9, d)))));
    }
  }
  const zero = new Intl.NumberFormat(tag, { useGrouping: false }).format(0);
  const decimal = (text) =>
    Number(
      Array.from(text, (digit) =>
        String.fromCodePoint(digit.codePointAt(0) - zero.codePointAt(0) + 48))
        .join(""),
    );
  const lexicon = intern(lexicons, [...months, [...words].sort().join("|")]);
  const styles = [numeric, short, format({ dateStyle: "long" })];
  const eras = starts[calendar].map((start) => {
    const sample = new Date(
      Date.UTC(
        calendar === "japanese" ? start.getUTCFullYear() + 1 : 2026,
        9,
        16,
      ),
    );
    const aliases = new Set(), first = new Set();
    for (const f of styles) {
      const parts = f.formatToParts(sample);
      const era = parts.find((p) => p.type === "era");
      if (era) aliases.add(name(era.value));
      const firstYear = calendar === "japanese"
        ? f.formatToParts(start).find((p) => p.type === "year")?.value
        : undefined;
      if (firstYear && /\p{L}/u.test(firstYear)) first.add(name(firstYear));
    }
    const parts = numeric.formatToParts(sample);
    const year = decimal(parts.find((p) => p.type === "year").value);
    const offset = sample.getUTCFullYear() - year;
    const label = parts.find((p) => p.type === "era")?.value ?? "";
    return [
      dayNumber(start),
      offset,
      label,
      [...aliases].join("|"),
      [...first].join("|"),
    ];
  });
  const eraIndex = intern(eraSets, eras);
  const pattern = partsOf(numeric).map((p) =>
    field[p.type] ?? (p.type === "era" ? "G" : clean(p.value))
  ).join("");
  return intern(formats, [
    pattern,
    placeholder,
    order(numeric),
    separator(numeric),
    order(short),
    separator(short),
    order(long),
    zero,
    lexicon,
    eraIndex,
    calendar === "japanese" ? 0 : eras[0][1],
    readLongFormat(format, calendar, zero, affixes),
  ]);
}
// A numbering system can supply literal text around its decimal digits.
function decimalAffixes(tag) {
  const affixes = [];
  for (const numberingSystem of Intl.supportedValuesOf("numberingSystem")) {
    const parts = new Intl.NumberFormat(tag, {
      numberingSystem,
      useGrouping: false,
    }).formatToParts(0);
    const i = parts.findIndex((p) => p.type === "integer");
    if (i < 0 || parts.length === 1 || !/^\p{Nd}$/u.test(parts[i].value)) {
      continue;
    }
    affixes.push([
      parts[i].value.codePointAt(0),
      parts.slice(0, i).map((p) => p.value).join(""),
      parts.slice(i + 1).map((p) => p.value).join(""),
    ]);
  }
  return intern(numberAffixes, affixes);
}
for (const tag of locales) {
  const resolved = new Intl.DateTimeFormat(tag).resolvedOptions().calendar;
  const affixes = decimalAffixes(tag);
  const all = calendars.map((calendar) => readFormat(tag, calendar, affixes));
  byLocale.set(tag.toLowerCase(), [
    all[calendars.indexOf(resolved)] ?? all[0],
    ...all,
  ]);
}
// CLDR names some locales by script (zh-Hant), while apps commonly supply
// the equivalent region (zh-TW) or a fully specified locale (en-Latn-US).
for (const tag of locales) {
  const locale = new Intl.Locale(tag);
  const indexes = byLocale.get(tag.toLowerCase());
  for (
    const alias of [locale.minimize().baseName, locale.maximize().baseName]
  ) {
    if (!byLocale.has(alias.toLowerCase())) {
      byLocale.set(alias.toLowerCase(), indexes);
    }
  }
}
const value = (v) => typeof v === "string" ? literal(v) : v;
const output = [
  "// Generated by tool/generate_date_locales.js using Firefox 145.0 and CLDR 48.1.0.",
  "part of 'date_text.dart';",
  "",
  "// Twelve sets of month aliases followed by date literals and weekday names.",
  "const _dateLexicons = <List<String>>[",
  ...[...lexicons.keys()].map((row) =>
    "  [" + JSON.parse(row).map(literal).join(", ") + "],"
  ),
  "];",
  "",
  "const _dateEras = <List<_Era>>[",
  ...[...eraSets.keys()].map((row) =>
    "  [" + JSON.parse(row).map((e) =>
      "_Era(" + e.map(value).join(", ") + ")"
    ).join(", ") + "],"
  ),
  "];",
  "",
  "const _dateNumberAffixes = <Map<int, (String, String)>>[",
  ...[...numberAffixes.keys()].map((row) =>
    "  {" + JSON.parse(row).map(([zero, before, after]) =>
      zero + ": (" + literal(before) + ", " + literal(after) + ")"
    ).join(", ") + "},"
  ),
  "];",
  "",
  "const _dateYearStrings = <String>[",
  ...[...yearStrings.keys()].map((row) =>
    "  " + literal(JSON.parse(row)) + ","
  ),
  "];",
  "",
  "const _dateYearBands = <List<_YearBand>>[",
  ...[...yearBands.keys()].map((row) =>
    "  [" + JSON.parse(row).map((b) =>
      "_YearBand(" + b.join(", ") + ")"
    ).join(", ") + "],"
  ),
  "];",
  "",
  "const _dateYearIndexes = <List<int>>[",
  ...[...yearIndexes.keys()].map((row) => "  " + row + ","),
  "];",
  "",
  "const _dateYearFormats = <_YearFormat>[",
  ...[...yearFormats.keys()].map((row) =>
    "  _YearFormat(" + JSON.parse(row).join(", ") + "),"
  ),
  "];",
  "",
  "const _intervalMatrices = <_MonthMatrix>[",
  ...[...intervalMatrices.keys()].map((row) =>
    "  _MonthMatrix(" + JSON.parse(row).join(", ") + "),"
  ),
  "];",
  "",
  "const _intervals = <_MonthInterval>[",
  ...[...intervals.keys()].map((row) =>
    "  _MonthInterval(" + JSON.parse(row).join(", ") + "),"
  ),
  "];",
  "",
  "const _headingEras = <List<_MonthEra>>[",
  ...headingEras.map((eras) =>
    "  [" + eras.map((e) =>
      "_MonthEra(" + [e.start, e.offset, e.step].join(", ") + ")"
    ).join(", ") + "],"
  ),
  "];",
  "",
  "const _headingFormats = <_HeadingFormat>[",
  ...[...headingFormats.keys()].map((row) =>
    "  _HeadingFormat(" + JSON.parse(row).map(value).join(", ") + "),"
  ),
  "];",
  "",
  "const _headingGroups = <List<int>>[",
  ...[...headingGroups.keys()].map((row) => "  " + row + ","),
  "];",
  "",
  "const _dateLongNames = <List<String>>[",
  ...[...longNames.keys()].map((row) =>
    "  [" + JSON.parse(row).map(literal).join(", ") + "],"
  ),
  "];",
  "",
  "const _dateLongFormats = <_LongDateRules>[",
  ...[...longFormats.keys()].map((row) =>
    "  _LongDateRules(" + JSON.parse(row).map(String).join(", ") + "),"
  ),
  "];",
  "",
  "const _dateFormats = <_DateRules>[",
  ...[...formats.keys()].map((row) =>
    "  _DateRules(" + JSON.parse(row).map(value).join(", ") + "),"
  ),
  "];",
  "",
  "// Indexes for the default calendar, Gregorian, Japanese, Buddhist, and ROC.",
  "const _dateLocaleIndexes = <String, List<int>>{",
];
for (const [tag, indexes] of byLocale) {
  let parent = tag;
  do {
    parent = parent.slice(0, Math.max(0, parent.lastIndexOf("-")));
  } while (parent && !byLocale.has(parent));
  if (String(byLocale.get(parent)) !== String(indexes)) {
    output.push("  " + literal(tag) + ": [" + indexes.join(", ") + "],");
  }
}
output.push("};", "", "const _dateLowerCase = <int, String>{");
for (const [upper, lower] of [...lowerCase].sort(([a], [b]) => a - b)) {
  output.push("  " + upper + ": " + literal(lower) + ",");
}
output.push("};", "", "const _dateZeroDigits = <String, int>{");
for (const system of Intl.supportedValuesOf("numberingSystem")) {
  const digits = new Intl.NumberFormat("en", {
    numberingSystem: system,
    useGrouping: false,
  });
  const zero = digits.format(0).codePointAt(0);
  if (
    digits.format(9876543210) ===
      Array.from({ length: 10 }, (_, i) => String.fromCodePoint(zero + 9 - i))
        .join("")
  ) {
    output.push("  " + literal(system) + ": " + zero + ",");
  }
}
const { firstDay } = cldr("supplemental/weekData").supplemental.weekData;
const days = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"];
const regionDay = (region) => days.indexOf(firstDay[region] ?? firstDay["001"]);
output.push("};", "", "const _regionWeekStarts = <String, int>{");
for (const region of Object.keys(firstDay)) {
  if (/^[A-Z]{2}$/.test(region) && regionDay(region) !== 1) {
    output.push("  " + literal(region) + ": " + regionDay(region) + ",");
  }
}
output.push("};", "", "final _localeWeekStarts = <String, int>{");
const byDay = new Map();
const likely = cldr("supplemental/likelySubtags").supplemental.likelySubtags;
for (const key of Object.keys(likely)) {
  const locale = new Intl.Locale(key);
  if (locale.region) continue;
  const day = regionDay(locale.maximize().region);
  const fallback = locale.script
    ? regionDay(new Intl.Locale(locale.language ?? "und").maximize().region)
    : 1;
  if (day !== fallback) {
    if (!byDay.has(day)) byDay.set(day, []);
    byDay.get(day).push(key);
  }
}
for (const [day, tags] of byDay) {
  output.push("  for (final tag in (");
  for (let i = 0; i < tags.length; i += 24) {
    const end = i + 24 < tags.length ? " " : "";
    output.push("    " + literal(tags.slice(i, i + 24).join(" ") + end));
  }
  output.push("  ).split(' ')) tag: " + day + ",");
}
output.push("};", "");
print(output.join("\n").trimEnd());
