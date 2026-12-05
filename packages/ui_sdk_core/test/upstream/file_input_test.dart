import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream file-input.test.ts cases. Upstream's
/// `addFiles` is [FileInputController.receive] with the imperative reason,
/// and its parts are the typed [fileInputPrimitive] slots. Drag state and
/// native attributes are renderer work.
void main() {
  const png = SdkFile<String>(
    handle: 'png',
    name: 'a.png',
    type: 'image/png',
    size: 1,
  );
  const pdf = SdkFile<String>(
    handle: 'pdf',
    name: 'b.pdf',
    type: 'application/pdf',
    size: 1,
  );
  const txt = SdkFile<String>(
    handle: 'txt',
    name: 'c.txt',
    type: 'text/plain',
    size: 1,
  );
  String? quiet(FileInputChange<String> _) => null;
  List<String> names(Iterable<SdkFile<Object?>> files) => [
    for (final f in files) f.name,
  ];
  bool add(FileInputController<String> c, List<SdkFile<String>> files) =>
      c.receive(files, reason: FileInputReason.imperative);

  PrimitiveInstance<
    SdkFileInputOptions<Object?>,
    List<String>,
    FileInputApi,
    FileInputParts
  >
  mount(SdkFileInputOptions<Object?> options) {
    final instance = fileInputPrimitive.create(options);
    addTearDown(instance.dispose);
    return instance;
  }

  group('value', () {
    test('starts empty, with no drag state', () {
      final i = mount(const SdkFileInputOptions.declarative(id: 'f'));
      expect(i.api.controller.value, isEmpty);
      expect(i.parts.dropzone.resolve(null).disabled, isFalse);
    });

    test('addFiles checks files and reports what it added and rejected', () {
      final changes = <FileInputChange<String>>[];
      final c = FileInputController<String>(
        accept: 'image/*,.pdf',
        multiple: true,
        onChange: changes.add,
        announcement: quiet,
      );
      expect(add(c, [png, txt]), isTrue);
      final change = changes.single;
      expect(names(change.value), ['a.png']);
      expect(change.reason, FileInputReason.imperative);
      expect(names(change.added), ['a.png']);
      expect(change.removed, isEmpty);
      expect(change.rejected.single.file, txt);
      expect(change.rejected.single.reasons, ['file-type']);
    });

    test('with multiple, new files join the value', () {
      final c = FileInputController<String>(multiple: true);
      add(c, [png]);
      add(c, [pdf]);
      expect(names(c.value), ['a.png', 'b.pdf']);
    });

    test('without multiple, a new file replaces the value', () {
      final changes = <FileInputChange<String>>[];
      final c = FileInputController<String>(onChange: changes.add);
      add(c, [png]);
      add(c, [pdf, txt]);
      expect(names(c.value), ['b.pdf']);
      expect(names(changes[1].added), ['b.pdf']);
      expect(names(changes[1].removed), ['a.png']);
      expect(changes[1].rejected.single.file, txt);
      expect(changes[1].rejected.single.reasons, ['too-many-files']);
    });

    test('maxFiles counts the files it already holds', () {
      final rejected = <FileRejection<String>>[];
      final c = FileInputController<String>(
        multiple: true,
        maxFiles: 2,
        onReject: (r, _) => rejected.addAll(r),
      );
      add(c, [png]);
      add(c, [pdf, txt]);
      expect(names(c.value), ['a.png', 'b.pdf']);
      expect(rejected.single.file, txt);
      expect(rejected.single.reasons, ['too-many-files']);
    });

    test('without multiple, a rejected file keeps the one it has', () {
      var changes = 0;
      final rejected = <FileRejection<String>>[];
      final c = FileInputController<String>(
        accept: '.pdf',
        onChange: (_) => changes++,
        onReject: (r, _) => rejected.addAll(r),
      );
      add(c, [pdf]);
      expect(add(c, [png]), isFalse);
      expect(names(c.value), ['b.pdf']);
      expect(changes, 1);
      expect(rejected.single.reasons, ['file-type']);
    });

    test("a full list's rules leave no room, so its drags are rejected", () {
      final c = FileInputController<String>(multiple: true, maxFiles: 2);
      expect(c.acceptsDrag(['image/png']), isTrue);
      add(c, [png, pdf]);
      expect(c.acceptsDrag(['image/png']), isFalse);
    });

    test(
      "a batch that's all rejected reaches onReject and changes nothing",
      () {
        var changes = 0;
        final reasons = <FileInputReason>[];
        final c = FileInputController<String>(
          accept: 'image/*',
          onChange: (_) => changes++,
          onReject: (_, reason) => reasons.add(reason),
        );
        expect(add(c, [txt]), isFalse);
        expect(changes, 0);
        expect(reasons, [FileInputReason.imperative]);
      },
    );

    test('a controlled value follows its prop', () {
      final changes = <FileInputChange<Object?>>[];
      final i = mount(
        SdkFileInputOptions.declarative(
          id: 'f',
          value: const [png],
          onValueChange: changes.add,
        ),
      );
      final c = i.api.controller;
      expect(c.remove(c.value.single), isTrue);
      expect(changes.single.value, isEmpty);
      expect(names(c.value), ['a.png']);
      i.updateOptions(
        SdkFileInputOptions.declarative(
          id: 'f',
          value: const [],
          onValueChange: changes.add,
        ),
      );
      expect(i.api.controller.value, isEmpty);
    });

    test('removeFile, clear and reset', () {
      final changes = <FileInputChange<String>>[];
      final c = FileInputController<String>(
        multiple: true,
        initial: [png],
        onChange: changes.add,
      );
      add(c, [pdf]);
      expect(c.remove(png), isTrue);
      expect(changes[1].reason, FileInputReason.remove);
      expect(names(changes[1].removed), ['a.png']);
      expect(changes[1].added, isEmpty);
      expect(c.remove(png), isFalse);
      c.reset();
      expect(names(c.value), ['a.png']);
      expect(changes[2].reason, FileInputReason.reset);
      expect(names(changes[2].added), ['a.png']);
      expect(names(changes[2].removed), ['b.pdf']);
      c.clear();
      expect(c.value, isEmpty);
    });

    test("a disabled file input takes nothing and can't open", () {
      final i = mount(
        const SdkFileInputOptions.declarative(id: 'f', disabled: true),
      );
      expect(i.parts.dropzone.resolve(null).drop([png]), isFalse);
      final before = i.parts.input.resolve(null).pickerRequest;
      i.parts.trigger.resolve(null).press();
      expect(i.parts.input.resolve(null).pickerRequest, before);
      expect(i.parts.trigger.resolve(null).disabled, isTrue);
    });
  });

  group('parts', () {
    test(
      'the input carries the rules, and a folder picker allows several files',
      () {
        final input = mount(
          const SdkFileInputOptions.declarative(
            id: 'f',
            name: 'files',
            accept: 'image/*, .pdf',
            capture: 'environment',
          ),
        ).parts.input.resolve(null);
        expect(
          (input.accept, input.name, input.capture, input.multiple),
          ('image/*,.pdf', 'files', 'environment', false),
        );
        final folder = mount(
          const SdkFileInputOptions.declarative(id: 'f', directory: true),
        ).parts.input.resolve(null);
        expect((folder.directory, folder.multiple), (true, true));
      },
    );

    test(
      'one item takes Tab into the list: the first, until another is focused',
      () {
        final i = mount(
          const SdkFileInputOptions.declarative(
            id: 'f',
            multiple: true,
            defaultValue: [png, pdf],
          ),
        );
        expect(i.parts.item.resolve('a.png').active, isTrue);
        expect(i.parts.item.resolve('b.pdf').active, isFalse);
        i.parts.item.resolve('b.pdf').focus();
        expect(i.parts.item.resolve('a.png').active, isFalse);
        final pdfItem = i.parts.item.resolve('b.pdf');
        expect((pdfItem.active, pdfItem.index), (true, 1));
      },
    );

    test('a remove button is named after its file', () {
      final i = mount(
        const SdkFileInputOptions.declarative(id: 'f', defaultValue: [png]),
      );
      expect(i.parts.itemRemove.resolve('a.png').label, 'Remove a.png');
    });
  });

  test('describes what changed', () {
    String? described({
      List<SdkFile<String>> added = const [],
      List<SdkFile<String>> removed = const [],
    }) {
      final c = FileInputController<String>(multiple: true, initial: removed);
      if (removed.isNotEmpty) {
        c.replace([], reason: FileInputReason.drop);
      } else {
        c.receive(added, reason: FileInputReason.drop);
      }
      return c.message;
    }

    final c = FileInputController<String>(
      accept: 'image/*,.pdf',
      multiple: true,
    )..receive([png, pdf, txt], reason: FileInputReason.drop);
    expect(c.message, '2 files accepted. 1 file rejected.');
    expect(described(added: [png]), '1 file accepted.');
    expect(described(removed: [png]), 'a.png removed.');
    expect(described(removed: [png, pdf]), '2 files removed.');
    final reset = FileInputController<String>(initial: [png])
      ..receive([pdf])
      ..reset();
    expect(reset.message, isNull);
  });

  group('trigger', () {
    test(
      'a disabled fieldset disables the trigger, wherever the trigger sits',
      () {
        final i = mount(const SdkFileInputOptions.declarative(id: 'f'));
        i.context.setFormDisabled(true);
        expect(i.parts.trigger.resolve(null).disabled, isTrue);
        i.context.setFormDisabled(false);
        expect(i.parts.trigger.resolve(null).disabled, isFalse);
      },
    );
  });
}
