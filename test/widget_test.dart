import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:woodyz/core/errors/error_handler.dart';
import 'package:woodyz/core/utils/date_snippet.dart';
import 'package:woodyz/main.dart';

void main() {
  group('formatDateSnippet', () {
    test('returns fallback for null or empty values', () {
      expect(formatDateSnippet(null, fallback: 'N/A'), 'N/A');
      expect(formatDateSnippet('   ', fallback: 'N/A'), 'N/A');
    });

    test('truncates ISO timestamp to default length', () {
      expect(formatDateSnippet('2026-12-29T14:30:00Z'), '2026-12-29');
    });

    test('returns full string when shorter than length', () {
      expect(formatDateSnippet('2026-12', length: 10), '2026-12');
    });
  });

  group('friendlyErrorMessage', () {
    test('maps SocketException to offline message', () {
      expect(
        friendlyErrorMessage(const SocketException('Failed host lookup')),
        noInternetMessage,
      );
    });

    test('returns fallback for unknown errors', () {
      expect(
        friendlyErrorMessage(Exception('raw internal detail'), fallback: 'Oops'),
        'Oops',
      );
    });
  });

  testWidgets('StartupErrorApp renders friendly message', (tester) async {
    await tester.pumpWidget(const StartupErrorApp());
    expect(find.textContaining('Unable to start Woodyz.'), findsOneWidget);
  });
}
