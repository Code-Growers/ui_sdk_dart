import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  SdkFile<String> file(String name, int size, [String type = 'image/png']) =>
      SdkFile(handle: name, name: name, size: size, type: type);

  test('a file input accepts, rejects, lists and removes files', () {
    final changes = <List<String>>[];
    final rejected = <String>[];
    final instance = fileInputPrimitive.create(
      SdkFileInputOptions<String>.declarative(
        id: 'upload',
        name: 'upload',
        accept: 'image/*',
        multiple: true,
        maxSize: 1000,
        onValueChange: (change) =>
            changes.add([for (final f in change.value) f.handle]),
        onReject: (list, _) => rejected.addAll(list.map((r) => r.file.name)),
      ),
    );
    addTearDown(instance.dispose);
    final parts = instance.parts;
    expect(parts.input.resolve(null).accept, 'image/*');
    expect(parts.dropzone.resolve(null).accepts(['image/png']), isTrue);
    expect(
      parts.dropzone.resolve(null).drop([
        file('a.png', 10),
        file('b.txt', 10, 'text/plain'),
        file('c.png', 5000),
      ]),
      isTrue,
    );
    expect(instance.context.state, ['a.png']);
    expect(rejected, ['b.txt', 'c.png']);
    expect(changes, [
      ['a.png'],
    ]);
    final item = parts.item.resolve('a.png');
    expect(item.sizeLabel, '10 bytes');
    expect(item.index, 0);
    final before = parts.input.resolve(null).pickerRequest;
    parts.trigger.resolve(null).press();
    expect(parts.input.resolve(null).pickerRequest, before + 1);
    expect(parts.itemRemove.resolve('a.png').press(), isTrue);
    expect(instance.context.state, isEmpty);

    final agent = fileInputPrimitive.agentActions!(
      instance.context.options,
      instance.api,
    );
    expect(
      agent['addFiles']!([
        [file('d.png', 20)],
      ]),
      isTrue,
    );
    expect(instance.context.state, ['d.png']);
    expect(agent['removeFile']!(['d.png']), isTrue);
    expect(instance.context.state, isEmpty);
  });
}
