import 'package:flutter/widgets.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() => runApp(const ReleaseDemo());

class ReleaseDemo extends StatelessWidget {
  const ReleaseDemo({super.key});

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'Release settings',
    debugShowCheckedModeBanner: false,
    color: const Color(0xff315653),
    textStyle: const TextStyle(color: Color(0xff20332f), fontSize: 16),
    onGenerateRoute: (_) => PageRouteBuilder<void>(
      pageBuilder: (_, __, ___) => ColoredBox(
        color: Color(0xfffafbf9),
        child: SdkConfirmHost(
          frame: (_, panel) => DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xfffafbf9),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(padding: const EdgeInsets.all(24), child: panel),
          ),
          child: const ReleaseSettings(),
        ),
      ),
    ),
  );
}

class ReleaseSettings extends StatefulWidget {
  const ReleaseSettings({super.key});
  @override
  State<ReleaseSettings> createState() => _ReleaseSettingsState();
}

class _ReleaseSettingsState extends State<ReleaseSettings> {
  final status = SelectController(const [
    SelectOption('draft', 'Draft'),
    SelectOption('review', 'In review'),
    SelectOption('ready', 'Ready'),
  ], initial: 'draft');
  final toaster = Toaster();
  bool notify = true;

  @override
  void dispose() {
    status.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final label = status.options
        .firstWhere((o) => o.value == status.selected)
        .label;
    final confirmed = await sdkConfirm(
      context,
      ConfirmOptions(
        'Save release settings?',
        description:
            'Status: $label. Reviewer notifications are ${notify ? 'on' : 'off'}.',
        confirmLabel: 'Save changes',
      ),
    );
    if (mounted && confirmed) toaster.show('Saved as $label');
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Release settings',
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 28),
              const Text('Release status'),
              const SizedBox(height: 6),
              SdkSelect(
                controller: status,
                label: 'Release status',
                searchLabel: 'Filter statuses',
                triggerBuilder: (option, open, focused) => DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: focused
                          ? const Color(0xff315653)
                          : const Color(0xff9da9a4),
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(option!.label),
                  ),
                ),
                optionBuilder: (option, active, selected) => ColoredBox(
                  color: active
                      ? const Color(0xffd5e8db)
                      : const Color(0xfff2f5f1),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: DefaultTextStyle.merge(
                      style: TextStyle(
                        fontWeight: selected
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                      child: SdkMatchedText(option.label, query: status.query),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SdkSwitch(
                checked: notify,
                onChanged: (value) => setState(() => notify = value),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text('Notify reviewers · ${notify ? 'On' : 'Off'}'),
                ),
              ),
              const SizedBox(height: 16),
              SdkButton(
                action: save,
                builder: (_) => const ColoredBox(
                  color: Color(0xff315653),
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: Center(
                      child: Text(
                        'Review changes',
                        style: TextStyle(color: Color(0xffffffff)),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SdkToastRegion(toaster: toaster),
            ],
          ),
        ),
      ),
    );
  }
}
