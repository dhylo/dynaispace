import 'package:dynaispace/ui/dynai_sidebar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('resolveSidebarExpanded', () {
    test('tanpa preferensi mengikuti lebar jendela', () {
      expect(resolveSidebarExpanded(null, true), isFalse);
      expect(resolveSidebarExpanded(null, false), isTrue);
    });

    test('preferensi collapse menang walau jendela lebar', () {
      expect(resolveSidebarExpanded(true, false), isFalse);
    });

    test('preferensi expand menang walau jendela sempit', () {
      expect(resolveSidebarExpanded(false, true), isTrue);
    });
  });
}
