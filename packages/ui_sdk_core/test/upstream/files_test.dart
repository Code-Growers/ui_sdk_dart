import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream files.test.ts cases. Upstream's pure helpers
/// (parseAccept, acceptsFile, acceptsType, validateFiles, dragStatus) are
/// exercised through [FileInputController], which holds the same rules.
/// Reading dropped folders is Jaspr renderer work.
void main() {
  SdkFile<String> file(String name, [String type = '', int size = 10]) =>
      SdkFile(handle: name, name: name, type: type, size: size);

  ({List<String> accepted, List<List<String>> rejected}) validate(
    List<SdkFile<String>> files, {
    String accept = '',
    bool multiple = true,
    int? maxFiles,
    int? maxSize,
    int? minSize,
    String? Function(SdkFile<String>, List<SdkFile<String>>)? check,
  }) {
    final rejected = <List<String>>[];
    final c = FileInputController<String>(
      accept: accept,
      multiple: multiple,
      maxFiles: maxFiles,
      maxSize: maxSize,
      minSize: minSize,
      validate: check,
      onReject: (r, _) => rejected.addAll(r.map((e) => e.reasons)),
    );
    c.receive(files);
    return (accepted: [for (final f in c.value) f.name], rejected: rejected);
  }

  bool accepts(SdkFile<String> f, String accept) =>
      FileInputController<String>(accept: accept).accepts(f);

  group('accept', () {
    test(
      'parses a comma-separated string or a list, trimmed and lowercased',
      () {
        expect(
          FileInputController<String>(accept: ' image/*, .PDF ,,').accept,
          ['image/*', '.pdf'],
        );
        expect(FileInputController<String>().accept, isEmpty);
      },
    );

    test('matches MIME types, wildcards and extensions', () {
      const tokens = 'image/*,application/pdf,.csv';
      expect(accepts(file('a.png', 'image/png'), tokens), isTrue);
      expect(accepts(file('a.pdf', 'application/pdf'), tokens), isTrue);
      expect(accepts(file('a.txt', 'text/plain'), tokens), isFalse);
      expect(accepts(file('a.txt', 'text/plain'), '*/*'), isTrue);
      expect(accepts(file('a.txt', 'text/plain'), ''), isTrue);
    });

    test(
      'extensions match the name, whatever MIME type the platform reports',
      () {
        expect(
          accepts(file('data.CSV', 'application/vnd.ms-excel'), '.csv'),
          isTrue,
        );
        expect(accepts(file('photo.heic'), '.heic'), isTrue);
        expect(accepts(file('photo.heic'), 'image/*'), isFalse);
      },
    );

    test('ignores MIME parameters and case', () {
      expect(
        accepts(file('a.csv', 'Text/CSV; charset=utf-8'), 'text/csv'),
        isTrue,
      );
    });

    test(
      'during a drag, extensions match the types they usually arrive with, and anything else is undecided',
      () {
        // Dart's drag check is two-valued: an undecided type is let through.
        bool drag(String type, String accept) => FileInputController<String>(
          accept: accept,
          multiple: true,
        ).acceptsDrag([type]);
        expect(drag('image/png', 'image/*'), isTrue);
        expect(drag('application/pdf', 'image/*'), isFalse);
        expect(drag('', 'image/*'), isTrue);
        expect(drag('application/pdf', 'image/*,.pdf'), isTrue);
        expect(drag('text/plain', 'image/*,.pdf'), isFalse);
        expect(drag('application/vnd.ms-excel', '.csv'), isTrue);
        expect(drag('application/x-sketch', '.sketch'), isTrue);
      },
    );
  });

  group('validateFiles', () {
    test('rejects with every reason, in order', () {
      final result = validate(
        [
          file('a.png', 'image/png', 5),
          file('b.txt', 'text/plain', 500),
          file('c.png', 'image/png', 1),
        ],
        accept: 'image/*',
        maxSize: 100,
        minSize: 2,
      );
      expect(result.accepted, ['a.png']);
      expect(result.rejected, [
        ['file-type', 'file-too-large'],
        ['file-too-small'],
      ]);
    });

    test('accepts the first files up to maxFiles and rejects the rest', () {
      final result = validate([
        for (final name in ['a', 'b', 'c', 'd']) file('$name.png', 'image/png'),
      ], maxFiles: 2);
      expect(result.accepted, ['a.png', 'b.png']);
      expect(result.rejected, [
        ['too-many-files'],
        ['too-many-files'],
      ]);
    });

    test("files rejected for other reasons don't use up maxFiles", () {
      final result = validate(
        [
          file('a.txt', 'text/plain'),
          file('b.png', 'image/png'),
          file('c.png', 'image/png'),
        ],
        accept: 'image/*',
        maxFiles: 2,
      );
      expect(result.accepted, ['b.png', 'c.png']);
    });

    test('without multiple, only the first file is accepted', () {
      final result = validate([file('a'), file('b')], multiple: false);
      expect(result.accepted, ['a']);
      expect(result.rejected.first, ['too-many-files']);
    });

    test(
      'validate sees the files of the same batch accepted before, so it catches a duplicate',
      () {
        final result = validate(
          [file('a.txt'), file('a.txt'), file('b.txt')].indexed
              .map(
                (e) => SdkFile(
                  handle: '${e.$1}',
                  name: e.$2.name,
                  size: e.$2.size,
                ),
              )
              .toList(),
          check: (candidate, accepted) =>
              accepted.any((other) => other.name == candidate.name)
              ? 'duplicate'
              : null,
        );
        expect(result.accepted, ['a.txt', 'b.txt']);
        expect(result.rejected, [
          ['duplicate'],
        ]);
      },
    );

    test(
      'runs validate only on files that passed, and its reason rejects them',
      () {
        var calls = 0;
        final result = validate(
          [
            file('dup.png', 'image/png'),
            file('new.png', 'image/png'),
            file('x.txt', 'text/plain'),
          ],
          accept: 'image/*',
          check: (f, _) {
            calls++;
            return f.name == 'dup.png' ? 'duplicate' : null;
          },
        );
        expect(calls, 2);
        expect(result.accepted, ['new.png']);
        expect(result.rejected, [
          ['duplicate'],
          ['file-type'],
        ]);
      },
    );

    test("maxFiles of 0 rejects every file, for a list that's full", () {
      expect(validate([file('a')], maxFiles: 0).rejected.single, [
        'too-many-files',
      ]);
    });

    test('maxFiles of 0 rejects every file without multiple too', () {
      final result = validate([file('a')], multiple: false, maxFiles: 0);
      expect(result.accepted, isEmpty);
      expect(result.rejected.single, ['too-many-files']);
      expect(
        FileInputController<String>(maxFiles: 0).acceptsDrag(['image/png']),
        isFalse,
      );
    });
  });

  group('drag status', () {
    test('rejects a type accept rules out, or too many items', () {
      expect(
        FileInputController<String>(
          accept: 'image/*',
          multiple: true,
        ).acceptsDrag(['image/png']),
        isTrue,
      );
      expect(
        FileInputController<String>(
          accept: 'image/*',
          multiple: true,
        ).acceptsDrag(['image/png', 'application/pdf']),
        isFalse,
      );
      expect(
        FileInputController<String>().acceptsDrag(['image/png', 'image/png']),
        isFalse,
      );
      expect(
        FileInputController<String>(
          accept: '.pdf',
          multiple: true,
          maxFiles: 3,
        ).acceptsDrag(['', '']),
        isTrue,
      );
    });
  });

  test('formats file sizes in the locale', () {
    expect(formatFileSize(512, locale: 'en_US'), '512 bytes');
    expect(formatFileSize(1, locale: 'en_US'), '1 byte');
    expect(formatFileSize(1536, locale: 'en_US'), '1.5 kB');
    expect(formatFileSize(25000000, locale: 'en_US'), '25 MB');
    expect(formatFileSize(1536, locale: 'de_DE'), '1,5 kB');
  });

  test('a size that rounds up to 1000 of a unit reads as the next unit', () {
    expect(formatFileSize(999999, locale: 'en_US'), '1 MB');
    expect(formatFileSize(999600000, locale: 'en_US'), '1 GB');
    expect(formatFileSize(999400, locale: 'en_US'), '999 kB');
  });
}
