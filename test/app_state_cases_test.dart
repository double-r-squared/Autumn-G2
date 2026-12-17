import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:autumn_g2/app_state.dart';
import 'package:autumn_g2/services/autumn/autumn_api.dart';
import 'package:autumn_g2/services/autumn/autumn_models.dart';
import 'package:autumn_g2/services/glasses/glasses_service.dart';
import 'package:autumn_g2/services/storage/settings_store_stub.dart';

class _FakeGlasses implements GlassesService {
  final _states = StreamController<GlassesConnectionState>.broadcast();
  final _inputs = StreamController<GlassesInputEvent>.broadcast();

  @override
  bool get requiresManualPairing => false;

  @override
  Stream<GlassesConnectionState> get connectionState => _states.stream;

  @override
  Stream<GlassesInputEvent> get inputEvents => _inputs.stream;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> createStartupPage({
    required int containerId,
    required String containerName,
    required String content,
  }) async {}

  @override
  Future<void> updateText({
    required int containerId,
    required String containerName,
    required String content,
  }) async {}

  @override
  Future<void> shutdownPage() async {}

  @override
  Future<void> dispose() async {
    await _states.close();
    await _inputs.close();
  }
}

class _FakeAutumnApi implements AutumnApi {
  final List<AutumnRow> result;
  final String? kind;

  _FakeAutumnApi(this.result, {this.kind});

  @override
  Future<AutumnTask> start(String prompt, {String version = 'ranger'}) async {
    return const AutumnTask(id: 't1', state: 'working', done: false);
  }

  @override
  Future<AutumnTask> wait(String taskId) async {
    return AutumnTask(id: taskId, state: 'completed', done: true);
  }

  @override
  Future<AutumnOutput> rows(String taskId) async {
    return AutumnOutput(result, kind: kind);
  }

  @override
  void dispose() {}
}

void main() {
  AutumnRow sampleRow(String name) {
    return AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': name},
      'location': <String, dynamic>{'value': 'San Francisco, CA'},
    });
  }

  test('cases persist, first prompt names case, and early rename sticks', () async {
    final store = MemorySettingsStore();
    final glasses = _FakeGlasses();
    final api = _FakeAutumnApi(<AutumnRow>[sampleRow('Modal Labs')], kind: 'research');
    final state = AppState(
      settingsStore: store,
      glassesService: glasses,
      api: api,
    );

    final first = state.createCase(notify: false);
    expect(first.title, startsWith('case-1 ('));
    expect(state.activeCaseId, first.id);

    await state.run('Find AI infrastructure startups');
    expect(first.title, 'Find AI infrastructure startups');
    expect(first.hasPrompted, isTrue);
    expect(first.prompts, <String>['Find AI infrastructure startups']);
    expect(first.rows, hasLength(1));
    expect(state.rows, hasLength(1));
    expect(state.outputKind, 'research');

    await state.run('Add founding engineers');
    expect(first.title, 'Find AI infrastructure startups');
    expect(first.prompts, hasLength(2));

    final second = state.createCase(notify: false);
    expect(second.title, startsWith('case-2 ('));
    state.renameCase('Renamed early');
    expect(second.title, 'Renamed early');
    await state.run('Should not override');
    expect(second.title, 'Renamed early');
    expect(second.prompts, <String>['Should not override']);
    expect(second.rows, hasLength(1));

    state.closeCase();
    expect(state.activeCase, isNull);
    state.openCase(first.id);
    expect(state.activeCase?.id, first.id);

    state.dispose();

    final reloaded = AppState(
      settingsStore: store,
      glassesService: _FakeGlasses(),
      api: _FakeAutumnApi(const <AutumnRow>[]),
    );
    expect(reloaded.cases, hasLength(2));
    expect(
      reloaded.cases.map((item) => item.title),
      containsAll(<String>['Find AI infrastructure startups', 'Renamed early']),
    );
    final restoredFirst = reloaded.cases.firstWhere(
      (item) => item.title == 'Find AI infrastructure startups',
    );
    expect(restoredFirst.rows, hasLength(1));
    expect(restoredFirst.prompts, hasLength(2));
    final restoredSecond = reloaded.cases.firstWhere(
      (item) => item.title == 'Renamed early',
    );
    expect(restoredSecond.rows, hasLength(1));
    expect(restoredSecond.prompts, hasLength(1));
    reloaded.dispose();
  });
}
