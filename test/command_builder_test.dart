import 'dart:async';

import 'package:command_it_flutter/command_it_flutter.dart';
import 'package:dartnative/dartnative.dart';
import 'package:dartnative/testing.dart';
import 'package:test/test.dart';

class _CustomException implements Exception {
  final String message;

  _CustomException(this.message);

  @override
  String toString() => message;
}

void main() {
  group('CommandBuilder', () {
    test('renders initial value, whileRunning, and final data', () {
      return WidgetTester.run((tester) async {
        final testCommand = Command.createAsyncNoParam<String>(() async {
          await Future<void>.delayed(const Duration(seconds: 2));
          return 'New Value';
        }, initialValue: 'Initial Value');
        addTearDown(testCommand.dispose);

        await tester.pumpWidget(
          App(
            home: Scaffold(
              body: Center(
                child: CommandBuilder<void, String>(
                  command: testCommand,
                  onData: (context, value, _) => Text(value),
                  whileRunning: (_, _, _) => const Text('Is Executing'),
                ),
              ),
            ),
          ),
        );

        expect(find.byType(Text).evaluate(), hasLength(1));
        expect(
          find.widgetWithText(Center, 'Initial Value').evaluate(),
          hasLength(1),
        );
        testCommand();
        await tester.pump(const Duration(milliseconds: 500));
        expect(
          find.widgetWithText(Center, 'Initial Value').evaluate(),
          isEmpty,
        );
        expect(
          find.widgetWithText(Center, 'Is Executing').evaluate(),
          hasLength(1),
        );
        await tester.pump(const Duration(milliseconds: 1500));
        expect(find.widgetWithText(Center, 'Is Executing').evaluate(), isEmpty);
        expect(
          find.widgetWithText(Center, 'New Value').evaluate(),
          hasLength(1),
        );
      });
    });

    test('renders onError when command throws', () {
      return WidgetTester.run((tester) async {
        final testCommand = Command.createAsyncNoParam<String>(() async {
          await Future<void>.delayed(const Duration(seconds: 2));
          throw _CustomException('Exception From Command');
        }, initialValue: 'Initial Value')..errors.listen((error, _) {});
        addTearDown(testCommand.dispose);

        await tester.pumpWidget(
          App(
            home: Scaffold(
              body: Center(
                child: CommandBuilder<void, String>(
                  command: testCommand,
                  onData: (context, value, _) => Text(value),
                  whileRunning: (_, _, _) => const Text('Is Executing'),
                  onError: (_, error, _, _) {
                    if (error is _CustomException) {
                      return Text(error.message);
                    }
                    return const Text('Unknown Exception Occurred');
                  },
                ),
              ),
            ),
          ),
        );

        expect(find.byType(Text).evaluate(), hasLength(1));
        expect(
          find.widgetWithText(Center, 'Initial Value').evaluate(),
          hasLength(1),
        );
        testCommand();
        await tester.pump(const Duration(milliseconds: 500));
        expect(
          find.widgetWithText(Center, 'Initial Value').evaluate(),
          isEmpty,
        );
        expect(
          find.widgetWithText(Center, 'Is Executing').evaluate(),
          hasLength(1),
        );
        await tester.pump(const Duration(milliseconds: 1500));
        expect(find.widgetWithText(Center, 'Is Executing').evaluate(), isEmpty);
        expect(
          find.widgetWithText(Center, 'Exception From Command').evaluate(),
          hasLength(1),
        );
      });
    });

    test('renders onSuccess for void commands', () {
      return WidgetTester.run((tester) async {
        final testCommand = Command.createAsyncNoParamNoResult(() async {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        addTearDown(testCommand.dispose);

        await tester.pumpWidget(
          App(
            home: Scaffold(
              body: CommandBuilder<void, void>(
                command: testCommand,
                onSuccess: (context, _) => const Text('Success!'),
              ),
            ),
          ),
        );

        testCommand.run();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Success!').evaluate(), hasLength(1));
      });
    });

    test('renders onNullData when result is null', () {
      return WidgetTester.run((tester) async {
        Completer<String?>? nextCompleter;
        final testCommand = Command.createAsyncNoParam<String?>(() {
          final completer = Completer<String?>();
          nextCompleter = completer;
          return completer.future;
        }, initialValue: null);
        addTearDown(testCommand.dispose);

        await tester.pumpWidget(
          App(
            home: Scaffold(
              body: CommandBuilder<void, String?>(
                command: testCommand,
                onData: (context, value, _) => Text('Data: $value'),
                onNullData: (context, _) => const Text('No Data'),
                whileRunning: (_, _, _) => const Text('Loading'),
              ),
            ),
          ),
        );

        expect(find.text('No Data').evaluate(), hasLength(1));

        testCommand();
        await tester.pump();
        expect(find.text('Loading').evaluate(), hasLength(1));

        nextCompleter!.complete('Present');
        await tester.pump();
        expect(find.text('Data: Present').evaluate(), hasLength(1));

        testCommand();
        await tester.pump();
        expect(find.text('Loading').evaluate(), hasLength(1));

        nextCompleter!.complete(null);
        await tester.pump();
        expect(find.text('No Data').evaluate(), hasLength(1));
      });
    });

    test('does not execute when runCommandOnFirstBuild is false', () {
      return WidgetTester.run((tester) async {
        var executionCount = 0;
        final testCommand = Command.createAsyncNoParamNoResult(() async {
          executionCount++;
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        addTearDown(testCommand.dispose);

        await tester.pumpWidget(
          App(
            home: Scaffold(
              body: CommandBuilder<void, void>(
                command: testCommand,
                runCommandOnFirstBuild: false,
                onSuccess: (context, _) => const Text('Success!'),
                whileRunning: (context, _, _) => const Text('Loading'),
              ),
            ),
          ),
        );

        await tester.pump();

        expect(executionCount, 0);
        expect(find.text('Loading').evaluate(), isEmpty);
      });
    });

    test('executes once when runCommandOnFirstBuild is true (no param)', () {
      return WidgetTester.run((tester) async {
        var executionCount = 0;
        final testCommand = Command.createAsyncNoParamNoResult(() async {
          executionCount++;
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        addTearDown(testCommand.dispose);

        await tester.pumpWidget(
          App(
            home: Scaffold(
              body: CommandBuilder<void, void>(
                command: testCommand,
                runCommandOnFirstBuild: true,
                onSuccess: (context, _) => const Text('Success!'),
                whileRunning: (context, _, _) => const Text('Loading'),
              ),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 10));
        expect(executionCount, 1);
        expect(find.text('Loading').evaluate(), hasLength(1));

        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Success!').evaluate(), hasLength(1));
        expect(executionCount, 1);
      });
    });

    test(
      'executes once with initialParam when runCommandOnFirstBuild is true',
      () {
        return WidgetTester.run((tester) async {
          String? receivedParam;
          final testCommand = Command.createAsync<String, String>((
            param,
          ) async {
            receivedParam = param;
            await Future<void>.delayed(const Duration(milliseconds: 100));
            return 'Result: $param';
          }, initialValue: '');
          addTearDown(testCommand.dispose);

          await tester.pumpWidget(
            App(
              home: Scaffold(
                body: CommandBuilder<String, String>(
                  command: testCommand,
                  runCommandOnFirstBuild: true,
                  initialParam: 'test-param',
                  onData: (context, data, _) => Text(data),
                  whileRunning: (context, _, _) => const Text('Loading'),
                ),
              ),
            ),
          );

          await tester.pump(const Duration(milliseconds: 10));
          expect(receivedParam, 'test-param');
          expect(find.text('Loading').evaluate(), hasLength(1));

          await tester.pump(const Duration(milliseconds: 200));
          expect(find.text('Result: test-param').evaluate(), hasLength(1));
        });
      },
    );
  });

  group('CommandResult.toWidget', () {
    test('renders data, whileRunning, and error states', () {
      return WidgetTester.run((tester) async {
        var shouldThrow = false;
        final testCommand = Command.createAsyncNoParam<String>(() async {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          if (shouldThrow) {
            throw _CustomException('Boom');
          }
          return 'Loaded';
        }, initialValue: 'Initial')..errors.listen((_, _) {});
        addTearDown(testCommand.dispose);

        await tester.pumpWidget(
          App(
            home: Scaffold(
              body: ValueListenableBuilder<CommandResult<void, String>>(
                valueListenable: testCommand.results,
                builder: (context, result, _) {
                  return result.toWidget(
                    onData: (value, _) => Text(value),
                    whileRunning: (_, _) => const Text('Running'),
                    onError: (error, _, _) => Text('$error'),
                  );
                },
              ),
            ),
          ),
        );

        expect(find.text('Initial').evaluate(), hasLength(1));

        testCommand.run();
        await tester.pump(const Duration(milliseconds: 10));
        expect(find.text('Running').evaluate(), hasLength(1));

        await tester.pump(const Duration(milliseconds: 150));
        expect(find.text('Loaded').evaluate(), hasLength(1));

        shouldThrow = true;
        testCommand.run();
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.text('Boom').evaluate(), hasLength(1));
      });
    });

    test('renders onNullData and onSuccess', () {
      return WidgetTester.run((tester) async {
        const nullResult = CommandResult<String?, String?>(
          'p1',
          null,
          null,
          false,
        );
        const dataResult = CommandResult<String?, String?>(
          'p2',
          'value',
          null,
          false,
        );

        await tester.pumpWidget(
          App(
            home: Scaffold(
              body: Column(
                children: [
                  nullResult.toWidget(
                    onData: (value, param) => Text('data:$value:$param'),
                    onNullData: (param) => Text('null:$param'),
                  ),
                  dataResult.toWidget(
                    onData: (value, param) => Text('data:$value:$param'),
                    onSuccess: (param) => Text('success:$param'),
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.text('null:p1').evaluate(), hasLength(1));
        expect(find.text('success:p2').evaluate(), hasLength(1));
      });
    });
  });

  group('DartNative widget callback patterns', () {
    test('works with FloatingActionButton, TextButton, ElevatedButton', () {
      return WidgetTester.run((tester) async {
        var pressCount = 0;
        final command = Command.createSyncNoParamNoResult(() {
          pressCount++;
        });

        await tester.pumpWidget(
          App(
            home: Scaffold(
              body: Column(
                children: [
                  FloatingActionButton(
                    onPressed: command.run,
                    child: const Icon(Icons.add),
                  ),
                  TextButton(
                    onPressed: () => command(),
                    child: const Text('Press'),
                  ),
                  ElevatedButton(
                    onPressed: () => command.run(),
                    child: const Text('Run'),
                  ),
                ],
              ),
            ),
          ),
        );

        await tester.tap(find.byType(FloatingActionButton));
        await tester.pump();
        expect(pressCount, 1);

        await tester.tap(find.byType(TextButton));
        await tester.pump();
        expect(pressCount, 2);

        await tester.tap(find.byType(ElevatedButton));
        await tester.pump();
        expect(pressCount, 3);

        command.dispose();
        await tester.pumpAndSettle();
      });
    });

    test('executes async command on button tap and updates CommandBuilder', () {
      return WidgetTester.run((tester) async {
        final completer = Completer<String>();
        final command = Command.createAsyncNoParam<String>(
          () => completer.future,
          initialValue: 'Idle',
        );
        addTearDown(command.dispose);

        await tester.pumpWidget(
          App(
            home: Scaffold(
              body: Column(
                children: [
                  ElevatedButton(
                    onPressed: command.run,
                    child: const Text('Trigger'),
                  ),
                  CommandBuilder<void, String>(
                    command: command,
                    onData: (context, data, _) => Text(data),
                    whileRunning: (context, _, _) => const Text('Running'),
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.text('Idle').evaluate(), hasLength(1));

        await tester.tap(find.byType(ElevatedButton));
        await tester.pump();
        expect(find.text('Running').evaluate(), hasLength(1));
        expect(find.text('Idle').evaluate(), isEmpty);

        completer.complete('Done');
        await tester.pump();
        expect(find.text('Done').evaluate(), hasLength(1));
        expect(find.text('Running').evaluate(), isEmpty);
      });
    });
  });
}
