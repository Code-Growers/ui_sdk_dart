import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  const items = [
    NavigationItem(
      'learn',
      'Learn',
      links: [NavigationLink('docs', 'Docs', '/docs')],
    ),
    NavigationItem('blog', 'Blog', href: '/blog'),
    NavigationItem('shop', 'Shop', disabled: true),
  ];

  test('a navigation menu opens panels from triggers and closes on links', () {
    final changes = <(String?, NavigationReason)>[];
    final instance = navigationMenuPrimitive.create(
      SdkNavigationMenuOptions.declarative(
        id: 'nav',
        items: items,
        onValueChange: (change) => changes.add((change.value, change.reason)),
      ),
    );
    addTearDown(instance.dispose);
    final parts = instance.parts;
    expect(parts.trigger.resolve('learn').id, 'nav-trigger-learn');
    expect(parts.trigger.resolve('blog').panel, isFalse);

    parts.trigger.resolve('learn').press();
    expect(changes.last, ('learn', NavigationReason.press));
    expect(instance.context.state, 'learn');
    expect(parts.content.resolve('learn').open, isTrue);
    parts.trigger.resolve('shop').press();
    expect(instance.context.state, 'learn');

    expect(parts.link.resolve('docs').href, '/docs');
    parts.link.resolve('docs').select();
    expect(changes.last, (null, NavigationReason.link));
    expect(instance.context.state, isNull);

    final agent = navigationMenuPrimitive.agentActions!(
      instance.context.options,
      instance.api,
    );
    expect(agent['setValue']!(['Learn']), isTrue);
    expect(agent['setValue']!(['Blog']), isFalse);
    expect(agent['setValue']!([null]), isTrue);
  });
}
