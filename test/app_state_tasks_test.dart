import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:autumn_g2/app_state.dart';
import 'package:autumn_g2/services/autumn/autumn_api.dart';
import 'package:autumn_g2/services/autumn/autumn_attachments.dart';
import 'package:autumn_g2/services/autumn/autumn_credits.dart';
import 'package:autumn_g2/services/autumn/autumn_models.dart';
import 'package:autumn_g2/services/autumn/autumn_schema.dart';
import 'package:autumn_g2/services/glasses/glasses_service.dart';
import 'package:autumn_g2/services/storage/settings_store.dart';
import 'package:autumn_g2/services/storage/settings_store_stub.dart';
import 'package:autumn_g2/theme/autumn_theme.dart';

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
  AutumnSchema? outputSchema;
  List<AutumnTask> remoteTasks = <AutumnTask>[];
  Map<String, AutumnTask> taskDetails = <String, AutumnTask>{};
  List<String> rowsRequests = <String>[];
  String? draftName;
  String? startedVersion;
  String? startedTaskId;
  List<String> startedInputFiles = const <String>[];
  final List<(String, String)> uploads = <(String, String)>[];

  _FakeAutumnApi(this.result, {this.kind});

  @override
  Future<List<AutumnTask>> listTasks({int limit = 50}) async =>
      List<AutumnTask>.from(remoteTasks);

  @override
  Future<AutumnTask> getTask(String taskId) async =>
      taskDetails[taskId] ??
      AutumnTask(id: taskId, state: 'completed', done: true);

  @override
  Future<AutumnTask> start(
    String prompt, {
    String version = 'ranger',
    String? taskId,
    List<String> inputFiles = const <String>[],
  }) async {
    startedVersion = version;
    startedTaskId = taskId;
    startedInputFiles = inputFiles;
    return const AutumnTask(id: 't1', state: 'working', done: false);
  }

  @override
  Future<String> createDraft({String? name}) async {
    draftName = name;
    return 'draft-1';
  }

  @override
  Future<AutumnUpload> upload(
    String taskId,
    String filename,
    List<int> bytes,
  ) async {
    uploads.add((taskId, filename));
    return AutumnUpload(filename: 'uploaded_$filename');
  }

  @override
  Future<AutumnTask> wait(
    String taskId, {
    void Function(AutumnTask task)? onUpdate,
  }) async {
    final task = AutumnTask(id: taskId, state: 'completed', done: true);
    onUpdate?.call(task);
    return task;
  }

  @override
  Future<AutumnOutput> rows(String taskId) async {
    rowsRequests.add(taskId);
    return AutumnOutput(result, kind: kind, schema: outputSchema);
  }

  @override
  void dispose() {}
}

class _FakeCreditsApi implements AutumnCreditsApi {
  final AutumnCredits credits;
  int fetches = 0;
  String? lastKey;

  _FakeCreditsApi(this.credits);

  @override
  Future<AutumnCredits> fetch(String apiKey) async {
    fetches++;
    lastKey = apiKey;
    return credits;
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

  test('tasks persist, first prompt names task, and early rename sticks', () async {
    final store = MemorySettingsStore();
    final glasses = _FakeGlasses();
    final api = _FakeAutumnApi(<AutumnRow>[sampleRow('Modal Labs')], kind: 'research');
    final state = AppState(
      settingsStore: store,
      glassesService: glasses,
      api: api,
    );

    final first = state.createTask(notify: false);
    expect(first.title, startsWith('task-1 ('));
    expect(state.activeTaskId, first.id);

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

    final second = state.createTask(notify: false);
    expect(second.title, startsWith('task-2 ('));
    state.renameTask('Renamed early');
    expect(second.title, 'Renamed early');
    await state.run('Should not override');
    expect(second.title, 'Renamed early');
    expect(second.prompts, <String>['Should not override']);
    expect(second.rows, hasLength(1));

    state.closeTask();
    expect(state.activeTask, isNull);
    state.openTask(first.id);
    expect(state.activeTask?.id, first.id);

    state.dispose();

    final reloaded = AppState(
      settingsStore: store,
      glassesService: _FakeGlasses(),
      api: _FakeAutumnApi(const <AutumnRow>[]),
    );
    expect(reloaded.tasks, hasLength(2));
    expect(
      reloaded.tasks.map((item) => item.title),
      containsAll(<String>['Find AI infrastructure startups', 'Renamed early']),
    );
    final restoredFirst = reloaded.tasks.firstWhere(
      (item) => item.title == 'Find AI infrastructure startups',
    );
    expect(restoredFirst.rows, hasLength(1));
    expect(restoredFirst.prompts, hasLength(2));
    final restoredSecond = reloaded.tasks.firstWhere(
      (item) => item.title == 'Renamed early',
    );
    expect(restoredSecond.rows, hasLength(1));
    expect(restoredSecond.prompts, hasLength(1));
    reloaded.dispose();
  });

  test('saving an API key fetches credits for the usage bar', () async {
    final credits = _FakeCreditsApi(
      const AutumnCredits(
        plan: 'pro',
        unlimited: false,
        creditsRemaining: 4000,
        creditsUsed: 1000,
        creditsTotal: 5000,
        userId: 'u1',
      ),
    );
    final state = AppState(
      settingsStore: MemorySettingsStore(),
      glassesService: _FakeGlasses(),
      creditsApi: credits,
      autoSeedFixtures: false,
    );

    state.saveApiKey('autumn_live_key');
    await Future<void>.delayed(Duration.zero);
    expect(credits.fetches, 1);
    expect(credits.lastKey, 'autumn_live_key');
    expect(state.credits?.resolvedRemaining, 4000);
    expect(state.credits?.remainingFraction, closeTo(0.8, 0.0001));

    state.removeApiKey();
    expect(state.credits, isNull);
    state.dispose();
  });

  test('theme defaults to dark and cycles light, dark, and system', () {
    final state = AppState(
      settingsStore: MemorySettingsStore(),
      glassesService: _FakeGlasses(),
      autoSeedFixtures: false,
    );
    expect(state.themePreference, AutumnThemePreference.dark);
    state.cycleTheme();
    expect(state.themePreference, AutumnThemePreference.system);
    state.cycleTheme();
    expect(state.themePreference, AutumnThemePreference.light);
    state.cycleTheme();
    expect(state.themePreference, AutumnThemePreference.dark);
    state.dispose();
  });

  test('model tier changes persist from the task composer', () {
    final store = MemorySettingsStore();
    final state = AppState(
      settingsStore: store,
      glassesService: _FakeGlasses(),
      autoSeedFixtures: false,
    );
    expect(state.version, 'ranger');
    state.setVersion('scout');
    expect(state.version, 'scout');
    state.setVersion('unknown-tier');
    expect(state.version, 'scout');
    state.dispose();

    final reloaded = AppState(
      settingsStore: store,
      glassesService: _FakeGlasses(),
      autoSeedFixtures: false,
    );
    expect(reloaded.version, 'scout');
    reloaded.dispose();
  });

  test('live attachments create a draft, upload, then start with input_files', () async {
    final api = _FakeAutumnApi(const <AutumnRow>[]);
    final state = AppState(
      settingsStore: MemorySettingsStore(),
      glassesService: _FakeGlasses(),
      api: api,
    );
    state.useFixture = false;
    final item = state.createTask(notify: false);
    final file = AutumnPendingFile(
      name: 'leads.csv',
      bytes: Uint8List.fromList(<int>[1, 2, 3]),
    );

    await state.run('Enrich the uploaded leads', attachments: <AutumnPendingFile>[file]);

    expect(item.title, 'Enrich the uploaded leads');
    expect(api.draftName, 'Enrich the uploaded leads');
    expect(api.uploads, <(String, String)>[('draft-1', 'leads.csv')]);
    expect(api.startedTaskId, 'draft-1');
    expect(api.startedInputFiles, <String>['uploaded_leads.csv']);
    expect(api.startedVersion, 'ranger');
    expect(item.error, isNull);
    state.dispose();
  });

  test('canned mode rejects attachments without calling the API', () async {
    final api = _FakeAutumnApi(const <AutumnRow>[]);
    final state = AppState(
      settingsStore: MemorySettingsStore(),
      glassesService: _FakeGlasses(),
      api: api,
    );
    final item = state.createTask(notify: false);
    final file = AutumnPendingFile(
      name: 'leads.csv',
      bytes: Uint8List.fromList(<int>[1, 2, 3]),
    );

    await state.run('Enrich leads', attachments: <AutumnPendingFile>[file]);

    expect(api.uploads, isEmpty);
    expect(item.error, contains('File uploads need the live API'));
    state.dispose();
  });

  test('live mode syncs server tasks and loads output rows lazily', () async {
    final store = MemorySettingsStore();
    store.setString(apiKeyStorageKey, 'live_key');
    final api = _FakeAutumnApi(<AutumnRow>[sampleRow('Modal Labs')], kind: 'research');
    api.outputSchema = AutumnSchema.fromJson(
      <String, dynamic>{
        'name': <String, dynamic>{'type': 'name'},
      },
      <String>['name'],
    );
    api.remoteTasks = <AutumnTask>[
      AutumnTask(
        id: 'srv1',
        name: 'Cascadia Graph Theory Researchers',
        state: 'submitted',
        done: false,
        rowCount: 16,
        createdAt: DateTime.utc(2026, 11, 17, 13, 53),
        updatedAt: DateTime.utc(2026, 11, 17, 14, 16),
      ),
    ];
    api.taskDetails['srv1'] = AutumnTask(
      id: 'srv1',
      name: 'Cascadia Graph Theory Researchers',
      state: 'completed',
      done: true,
      message: '12 of 16 sample rows are fully supported.',
      prompts: const <String>['Build a sample graph theory table', 'Make it 16 people'],
      toolCalls: 14,
      toolNames: const <String>['search', 'enrich'],
      responses: const <String>['12 of 16 sample rows are fully supported.'],
      activityGroups: const <AutumnActivityGroup>[
        AutumnActivityGroup(
          id: 'turn-19',
          summary: 'Thought, ran commands',
          entries: <AutumnActivityEntry>[
            AutumnActivityEntry(kind: 'thought', text: 'Checking rows'),
          ],
        ),
      ],
      creditsUsed: 303,
      elapsedSeconds: 488,
    );
    final state = AppState(
      settingsStore: store,
      glassesService: _FakeGlasses(),
      creditsApi: _FakeCreditsApi(
        const AutumnCredits(unlimited: false, userId: 'u1'),
      ),
      api: api,
    );
    state.useFixture = false;
    await state.refreshTasks();

    expect(state.tasks, hasLength(1));
    final remote = state.tasks.single;
    expect(remote.id, 'srv1');
    expect(remote.title, 'Cascadia Graph Theory Researchers');
    expect(remote.resultCount, 16);
    expect(remote.rows, isEmpty);
    expect(state.tasksLoading, isFalse);

    state.openTask('srv1');
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(api.rowsRequests, <String>['srv1']);
    expect(remote.rows, hasLength(1));
    expect(remote.outputKind, 'research');
    expect(remote.resultCount, 1);
    expect(remote.schema?.fields['name']?.type, 'name');
    expect(remote.prompts, <String>[
      'Build a sample graph theory table',
      'Make it 16 people',
    ]);
    expect(remote.lastMessage, '12 of 16 sample rows are fully supported.');
    expect(remote.toolCalls, 14);
    expect(remote.toolNames, <String>['search', 'enrich']);
    expect(remote.responses, <String>['12 of 16 sample rows are fully supported.']);
    expect(remote.activityGroups, hasLength(1));
    expect(remote.activityGroups.single.summary, 'Thought, ran commands');
    expect(remote.creditsUsed, 303);
    expect(remote.elapsedSeconds, 488);
    state.dispose();
  });

  test('live task start adopts server id and follows up with task_id', () async {
    final api = _FakeAutumnApi(<AutumnRow>[sampleRow('Modal Labs')]);
    final state = AppState(
      settingsStore: MemorySettingsStore(),
      glassesService: _FakeGlasses(),
      api: api,
    );
    state.useFixture = false;
    final item = state.createTask(notify: false);
    await state.run('First prompt');
    expect(item.id, 't1');
    expect(state.activeTaskId, 't1');
    expect(api.startedTaskId, isNull);

    await state.run('Follow up');
    expect(api.startedTaskId, 't1');
    state.dispose();
  });
}
