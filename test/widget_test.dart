// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mcgee/main.dart';
import 'package:mcgee/narrative_memory_store.dart';
import 'package:mcgee/user_profile_store.dart';
import 'package:mcgee/narration_engine.dart';

void main() {
  testWidgets('builds the app shell with an injected home', (tester) async {
    await tester.pumpWidget(const MainApp(home: Scaffold(body: Text('MCGEE'))));

    expect(find.text('MCGEE'), findsOneWidget);
  });

  testWidgets('opening speech failure is visible on the consent screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      MainApp(
        home: CameraCapturePage(
          ioApiKeyOverride: 'sk-or-test',
          ioFishAudioKeyOverride: 'test-fish-key',
          userProfileStore: _MemoryUserProfileStore('Ari'),
          narrativeMemoryStore: _MemoryNarrativeMemoryStore(),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(() async {
      tester
          .widget<FilledButton>(
            find.byKey(const ValueKey('continue-setup-button')),
          )
          .onPressed!();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    for (
      var attempt = 0;
      attempt < 20 &&
          find
              .byKey(const ValueKey('narration-audio-error'))
              .evaluate()
              .isEmpty;
      attempt++
    ) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byKey(const ValueKey('narration-audio-error')), findsOneWidget);
    expect(
      find.text(
        'Opening narration could not be prepared. Return to narration selection and try again.',
      ),
      findsOneWidget,
    );
    final details = tester
        .widget<SelectableText>(
          find.byKey(const ValueKey('narration-error-details')),
        )
        .data!;
    expect(details, contains('Stage: Opening preparation'));
    expect(details, contains('Narrator: Morgan Freeman'));
    expect(details, contains('Error:'));
    expect(details, isNot(contains('sk-or-test')));
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });
    await tester.tap(find.byKey(const ValueKey('copy-narration-error')));
    await tester.pump();
    expect(copied, contains(details));
    expect(find.text('Copied'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('return-to-narration-selection')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('continue-setup-button')), findsOneWidget);
    expect(find.byKey(const ValueKey('narration-audio-error')), findsNothing);
    // Returning to setup must fully detach the old runtime. Choosing another
    // actor here used to start an opening on that old runtime; when Continue
    // replaced it, its aborted request surfaced as an opening failure.
    await tester.tap(find.byKey(const ValueKey('setup-actor-Eve')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const ValueKey('narration-audio-error')), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('starts with narrator setup and advances without an API key', (
    tester,
  ) async {
    await tester.pumpWidget(
      MainApp(
        home: CameraCapturePage(
          ioApiKeyOverride: 'sk-or-test',
          ioFishAudioKeyOverride: 'test-fish-key',
          userProfileStore: _MemoryUserProfileStore('Ari'),
          narrativeMemoryStore: _MemoryNarrativeMemoryStore(),
        ),
      ),
    );
    await tester.pump();

    expect(
      find.text(
        'Morgan Freeman is ready. A different voice may audition below.',
      ),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('enable-camera-button')), findsNothing);
    expect(find.byKey(const ValueKey('not-you-button')), findsOneWidget);
    expect(find.text('Welcome back, Ari.'), findsOneWidget);
    expect(find.byKey(const ValueKey('user-name-field')), findsNothing);
    final morganAvatar = find.byKey(
      const ValueKey('setup-actor-Morgan Freeman'),
    );
    expect(find.byKey(const ValueKey('setup-actor-Eve')), findsOneWidget);
    expect(morganAvatar, findsOneWidget);
    expect(
      find.byKey(const ValueKey('setup-actor-David Attenborough')),
      findsOneWidget,
    );
    expect(tester.widget<Semantics>(morganAvatar).properties.selected, isTrue);
    final languageSelector = find.byKey(
      const ValueKey('narration-language-selector'),
    );
    expect(languageSelector, findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    final avatarAssets = tester
        .widgetList<Image>(find.byType(Image))
        .map((widget) => (widget.image as AssetImage).assetName);
    expect(
      avatarAssets,
      containsAll(<String>[
        'lib/assets/morgan-avatar.webp',
        'lib/assets/david-avatar.webp',
        'lib/assets/eve-avatar.webp',
      ]),
    );

    expect(find.byKey(const ValueKey('openrouter-key-field')), findsNothing);
    final continueButton = find.byKey(const ValueKey('continue-setup-button'));
    await tester.runAsync(() async {
      tester.widget<FilledButton>(continueButton).onPressed!();
      // The IO host checks for optional local credential files before it
      // builds the runtime; allow those real filesystem futures to finish.
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    final consentHeading = find.text('Allow camera access');
    for (
      var attempt = 0;
      attempt < 20 && consentHeading.evaluate().isEmpty;
      attempt++
    ) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(tester.takeException(), isNull);
    expect(find.text('Allow camera access'), findsOneWidget);
    expect(find.byKey(const ValueKey('enable-camera-button')), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('submitting a name with Enter morphs the onboarding card', (
    tester,
  ) async {
    final profile = _MemoryUserProfileStore(null);
    await tester.pumpWidget(
      MainApp(
        home: CameraCapturePage(
          ioApiKeyOverride: 'sk-or-test',
          ioFishAudioKeyOverride: 'test-fish-key',
          userProfileStore: profile,
          narrativeMemoryStore: _MemoryNarrativeMemoryStore(),
        ),
      ),
    );
    await tester.pump();

    final field = find.byKey(const ValueKey('user-name-field'));
    expect(field, findsOneWidget);
    tester
        .widget<FilledButton>(
          find.byKey(const ValueKey('continue-setup-button')),
        )
        .onPressed!();
    await tester.pump();
    expect(
      find.text('Enter the name the narrator should use.'),
      findsOneWidget,
    );

    await tester.enterText(field, '  Sam  ');
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    final consentHeading = find.text('Allow camera access');
    for (
      var attempt = 0;
      attempt < 40 &&
          (profile.name != 'Sam' || consentHeading.evaluate().isEmpty);
      attempt++
    ) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(profile.name, 'Sam');
    expect(consentHeading, findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
    expect(find.byType(CallbackShortcuts), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('does not attach old story memory when clearing a rename fails', (
    tester,
  ) async {
    final profile = _MemoryUserProfileStore('Ari');
    await tester.pumpWidget(
      MainApp(
        home: CameraCapturePage(
          ioApiKeyOverride: 'sk-or-test',
          ioFishAudioKeyOverride: 'test-fish-key',
          userProfileStore: profile,
          narrativeMemoryStore: _MemoryNarrativeMemoryStore(throwOnClear: true),
        ),
      ),
    );
    for (
      var attempt = 0;
      attempt < 20 &&
          find.byKey(const ValueKey('not-you-button')).evaluate().isEmpty;
      attempt++
    ) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    await tester.tap(find.byKey(const ValueKey('not-you-button')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('user-name-field')),
      'Sam',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('continue-setup-button')),
    );
    tester
        .widget<FilledButton>(
          find.byKey(const ValueKey('continue-setup-button')),
        )
        .onPressed!();
    await tester.pump();

    expect(profile.name, 'Ari');
    expect(
      find.text('Your profile could not be prepared. Please try again.'),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

final class _MemoryUserProfileStore implements UserProfileStore {
  _MemoryUserProfileStore(this.name);

  String? name;

  @override
  Future<String?> loadName() async => name;

  @override
  Future<void> saveName(String name) async {
    this.name = name;
  }
}

final class _MemoryNarrativeMemoryStore implements NarrativeMemoryStore {
  _MemoryNarrativeMemoryStore({this.throwOnClear = false});

  final bool throwOnClear;
  NarrativeMemory memory = NarrativeMemory();

  @override
  Future<void> clear() async {
    if (throwOnClear) throw StateError('Simulated clear failure.');
    memory.clear();
  }

  @override
  Future<NarrativeMemory> load({required String characterName}) async => memory;

  @override
  Future<void> save({
    required String characterName,
    required NarrativeMemorySnapshot snapshot,
  }) async {
    memory = NarrativeMemory.fromSnapshot(snapshot);
  }
}
