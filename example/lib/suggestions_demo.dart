import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class SuggestionsDemo extends StatefulComponent {
  const SuggestionsDemo({super.key});
  @override
  State<SuggestionsDemo> createState() => _DemoState();
}

class _DemoState extends State<SuggestionsDemo> {
  static const teams = [
    SelectOption('design', 'Design'),
    SelectOption('dev', 'Development'),
    SelectOption('qa', 'Quality assurance'),
  ];
  final teamsBox = ComboboxController(
    teams,
    multiple: true,
    autoHighlight: true,
  );
  late final source = AsyncOptions<SelectOption>(
    (query, _) => OptionsPage(
      teams.where((o) => foldText(o.label).contains(foldText(query))),
    ),
  );
  late final search = AutocompleteController(
    teams,
    inlineComplete: true,
    filter: SuggestionFilter.none,
  );
  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      // The static page starts with the local catalogue. Attach the loader
      // after hydration so an async result cannot dirty the server render.
      context.binding.addPostFrameCallback(() {
        if (!mounted) return;
        search.bindSource(source);
        source.reload();
      });
    }
  }

  @override
  void dispose() {
    search.dispose();
    source.cancel();
    super.dispose();
  }

  @override
  Component build(BuildContext context) => div([
    h2([.text('Combobox')]),
    SdkCombobox(
      id: 'team-select',
      label: 'Teams',
      name: 'team',
      controller: teamsBox,
      placeholder: 'Choose teams',
    ),
    h2([.text('Autocomplete')]),
    SdkAutocomplete(
      id: 'team-search',
      label: 'Search teams',
      controller: search,
      placeholder: 'Search teams',
    ),
  ]);
}
