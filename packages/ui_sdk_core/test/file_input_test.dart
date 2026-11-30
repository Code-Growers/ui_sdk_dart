import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

SdkFile<String> file(String name, {String type = '', int size = 10}) =>
    SdkFile(handle: name, name: name, type: type, size: size);
void main() {
  test('keeps rejection reasons in order and counts only accepted files', () {
    final rejected = <FileRejection<String>>[];
    final c = FileInputController<String>(
      accept: '.csv,image/*',
      multiple: true,
      maxFiles: 2,
      minSize: 4,
      maxSize: 20,
      validate: (f, batch) => f.name == 'duplicate.csv' ? 'duplicate' : null,
      onReject: (r, _) => rejected.addAll(r),
    );
    c.receive([
      file('unknown', size: 1),
      file('table.CSV'),
      file('duplicate.csv'),
      file('photo', type: 'IMAGE/PNG; charset=UTF-8'),
      file('other.csv'),
    ], reason: FileInputReason.drop);
    expect(c.value.map((f) => f.name), ['table.CSV', 'photo']);
    expect(rejected.map((r) => r.reasons), [
      ['file-type', 'file-too-small'],
      ['duplicate'],
      ['too-many-files'],
    ]);
    expect(c.message, '2 files accepted. 3 files rejected.');
    expect(c.acceptsDrag(['image/jpeg']), isFalse);
  });
  test(
    'single replacement, cancellation, reset and rejected-only batches preserve old selection',
    () {
      final c = FileInputController<String>(
        accept: '.txt',
        initial: [file('first.txt')],
        onChange: (e) {
          if (e.added.any((f) => f.name == 'cancel.txt')) e.cancel();
        },
      );
      expect(c.receive([file('invalid')]), isFalse);
      expect(c.value.single.name, 'first.txt');
      expect(c.receive([file('cancel.txt')]), isFalse);
      expect(c.value.single.name, 'first.txt');
      expect(c.receive([file('ok.txt'), file('extra.txt')]), isTrue);
      expect(c.value.single.name, 'ok.txt');
      c.reset();
      expect(c.value.single.name, 'first.txt');
      expect(c.message, isNull);
    },
  );
  test('controlled values and provisional drag types', () {
    final c = FileInputController<String>(
      controlled: true,
      accept: '.csv',
      required: true,
    );
    expect(c.acceptsDrag(['application/vnd.ms-excel']), isTrue);
    expect(c.acceptsDrag(['image/jpeg']), isFalse);
    final f = file('t.csv');
    c.receive([f]);
    expect(c.missing, isTrue);
    c.syncValue([f]);
    expect(c.missing, isFalse);
    expect(formatFileSize(1536), '1.5 kB');
  });
}
