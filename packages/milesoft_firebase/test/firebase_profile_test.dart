import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart' hide Result;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:milesoft_core/milesoft_core.dart';
import 'package:milesoft_firebase/milesoft_firebase.dart';
import 'package:milesoft_profile/milesoft_profile.dart';

void main() {
  test(
    'deletion rejects stale scope results and status needs only the receipt',
    () async {
      final functions = _Functions();
      final scope = ProfileSessionScope(uid: 'owner', generation: 1);
      ProfileSessionScope? current = scope;
      final repository = FirebaseDeletionRepository(functions, () => current);
      final receipt = List.filled(43, 'a').join();
      functions.callable.response = {'receipt': receipt, 'status': 'pending'};
      final accepted =
          await repository.request(scope) as Success<DeletionReceipt>;
      expect(functions.name, 'requestAccountDeletion');
      expect(functions.callable.data, isEmpty);
      final wait = Completer<void>();
      functions.callable.pending = wait.future;
      final late = repository.request(scope);
      current = null;
      wait.complete();
      expect(await late, isA<Failed<DeletionReceipt>>());
      functions.callable.response = {'status': 'complete'};
      final status =
          await repository.status(accepted.value) as Success<DeletionStatus>;
      expect(status.value, DeletionStatus.complete);
      expect(functions.name, 'deletionStatus');
      expect(functions.callable.data, {'receipt': receipt});
    },
  );

  final scope = ProfileSessionScope(uid: 'owner', generation: 1);
  late ProfileSessionScope? active;
  late _Firestore firestore;
  late _Functions functions;
  late FirebaseProfileRepository repository;

  setUp(() {
    active = scope;
    firestore = _Firestore();
    functions = _Functions();
    repository = FirebaseProfileRepository(
      firestore: firestore,
      functions: functions,
      currentScope: () => active,
    );
  });

  test(
    'Spark transactions provision once and reject stale revisions',
    () async {
      repository = FirebaseProfileRepository.firestoreOnly(
        firestore: firestore,
        currentScope: () => active,
      );
      final transaction = firestore.transaction;
      transaction.revision = null;
      expect(await repository.ensure(scope), isA<Success<Profile>>());
      expect(transaction.creates, 1);
      expect(transaction.lastWrite?['createdAt'], isA<FieldValue>());
      expect(firestore.document.options?.source, Source.server);

      expect(await repository.ensure(scope), isA<Success<Profile>>());
      expect(transaction.creates, 1);

      final patch = ProfilePatch(expectedRevision: 0, theme: ProfileTheme.dark);
      final saved = await repository.save(scope, patch) as Success<Profile>;
      expect(saved.value.revision, 1);
      expect(transaction.lastWrite, {
        'theme': 'dark',
        'revision': 1,
        'updatedAt': isA<FieldValue>(),
      });
      final stale = await repository.save(scope, patch) as Failed<Profile>;
      expect(
        ProfileFailureReason.fromFailure(stale.failure),
        ProfileFailureReason.conflict,
      );
      expect(transaction.updates, 1);
    },
  );

  test('binds both local endpoints only after validating configuration', () {
    void connect(int? functionsPort) => connectFirebaseProfileEmulators(
      firestore: firestore,
      functions: functions,
      projectId: 'demo-milesoft-app-kit',
      platform: FirebaseAuthEmulatorPlatform.loopback,
      host: '127.0.0.1',
      firestorePort: 8080,
      functionsPort: functionsPort,
    );
    expect(() => connect(null), throwsArgumentError);
    expect(firestore.emulator, isNull);
    expect(functions.emulator, isNull);
    connect(5001);
    expect(firestore.emulator, ('127.0.0.1', 8080, false));
    expect(functions.emulator, ('127.0.0.1', 5001, false));
  });

  test('refuses Firestore and Functions from different projects', () {
    functions.app = _App('demo-other-project');
    expect(
      () => FirebaseProfileRepository(
        firestore: firestore,
        functions: functions,
        currentScope: () => active,
      ),
      throwsArgumentError,
    );
  });

  test(
    'get reads the owner document from the server and converts timestamps',
    () async {
      final result = await repository.get(scope) as Success<Profile?>;
      expect(result.value?.uid, 'owner');
      expect(result.value?.createdAt, DateTime.utc(2026));
      expect(firestore.path, 'profiles/owner');
      expect(firestore.document.options?.source, Source.server);
    },
  );

  test(
    'callables send only approved fields and map conflicts for refresh',
    () async {
      expect(await repository.ensure(scope), isA<Success<Profile>>());
      expect(functions.name, 'ensureProfile');
      expect(functions.callable.data, <String, Object>{});
      final patch = ProfilePatch(expectedRevision: 0, theme: ProfileTheme.dark);
      expect(await repository.save(scope, patch), isA<Success<Profile>>());
      expect(functions.name, 'updateProfile');
      expect(functions.callable.data, {'expectedRevision': 0, 'theme': 'dark'});
      functions.callable.error = FirebaseFunctionsException(
        code: 'aborted',
        message: 'test conflict',
        details: const {'reason': 'conflict'},
      );
      final failed = await repository.save(scope, patch) as Failed<Profile>;
      expect(
        ProfileFailureReason.fromFailure(failed.failure),
        ProfileFailureReason.conflict,
      );
    },
  );

  test(
    'stale sessions cannot dispatch or surface an in-flight result',
    () async {
      final pending = Completer<void>();
      functions.callable.pending = pending.future;
      final ensure = repository.ensure(scope);
      active = ProfileSessionScope(uid: 'owner', generation: 2);
      expect(await repository.get(scope), isA<Failed<Profile?>>());
      expect(firestore.path, isNull);
      pending.complete();
      final result = await ensure as Failed<Profile>;
      expect(
        ProfileFailureReason.fromFailure(result.failure),
        ProfileFailureReason.staleSession,
      );
    },
  );

  test(
    'cached observations are recoverable failures and live data is decoded',
    () async {
      firestore.document.snapshotsToEmit.addAll([
        _Snapshot(cached: true),
        _Snapshot(cached: false),
      ]);
      final events = await repository.watch(scope).toList();
      expect(events.first, isA<Failed<Profile?>>());
      expect((events.last as Success<Profile?>).value?.uid, 'owner');
      expect(firestore.document.withMetadata, isTrue);
    },
  );
}

Map<String, Object?> _json() => {
  'uid': 'owner',
  'schemaVersion': 1,
  'displayName': '',
  'theme': 'system',
  'createdAt': '2026-01-01T00:00:00Z',
  'updatedAt': '2026-01-01T00:00:00Z',
  'revision': 0,
};

final class _App implements FirebaseApp {
  _App(String projectId)
    : options = FirebaseOptions(
        apiKey: 'test-key',
        appId: 'test-app',
        messagingSenderId: '0',
        projectId: projectId,
      );

  @override
  final FirebaseOptions options;

  @override
  String get name => 'test-app';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _Firestore implements FirebaseFirestore {
  @override
  final FirebaseApp app = _App('demo-milesoft-app-kit');
  late final document = _Document(() => transaction.revision);
  late final transaction = _Transaction();

  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> transactionHandler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) => transactionHandler(transaction);
  (String, int, bool)? emulator;

  @override
  void useFirestoreEmulator(
    String host,
    int port, {
    bool sslEnabled = false,
    bool automaticHostMapping = true,
  }) {
    emulator = (host, port, automaticHostMapping);
  }

  String? path;

  @override
  DocumentReference<Map<String, dynamic>> doc(String documentPath) {
    path = documentPath;
    return document;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// SDK document test double scoped to this adapter test.
// ignore: subtype_of_sealed_class
final class _Document implements DocumentReference<Map<String, dynamic>> {
  _Document(this.readRevision);
  final int? Function() readRevision;
  final _options = <GetOptions?>[];
  final _metadataRequests = <bool>[];
  final snapshotsToEmit = <DocumentSnapshot<Map<String, dynamic>>>[];
  GetOptions? get options => _options.lastOrNull;
  bool? get withMetadata => _metadataRequests.lastOrNull;

  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([
    GetOptions? options,
  ]) async {
    _options.add(options);
    return _Snapshot(cached: false, revision: readRevision());
  }

  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) {
    _metadataRequests.add(includeMetadataChanges);
    return Stream.fromIterable(snapshotsToEmit);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// SDK snapshot test double scoped to this adapter test.
// ignore: subtype_of_sealed_class
final class _Snapshot implements DocumentSnapshot<Map<String, dynamic>> {
  _Snapshot({required bool cached, this.revision = 0})
    : metadata = _Metadata(cached);
  final int? revision;

  @override
  final SnapshotMetadata metadata;

  @override
  Map<String, dynamic>? data() => revision == null
      ? null
      : {
          ..._json(),
          'revision': revision,
          'createdAt': Timestamp.fromDate(DateTime.utc(2026)),
          'updatedAt': Timestamp.fromDate(DateTime.utc(2026)),
        };

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// SDK transaction double scoped to this adapter test.
// ignore: subtype_of_sealed_class
final class _Transaction implements Transaction {
  int? revision = 0;
  int creates = 0;
  int updates = 0;
  Map<String, dynamic>? lastWrite;

  @override
  Future<DocumentSnapshot<T>> get<T extends Object?>(
    DocumentReference<T> reference,
  ) async =>
      _Snapshot(cached: false, revision: revision) as DocumentSnapshot<T>;

  @override
  Transaction set<T>(
    DocumentReference<T> reference,
    T data, [
    SetOptions? options,
  ]) {
    creates++;
    lastWrite = data as Map<String, dynamic>;
    revision = lastWrite!['revision'] as int;
    return this;
  }

  @override
  Transaction update(
    DocumentReference documentReference,
    Map<Object, Object?> data,
  ) {
    updates++;
    lastWrite = Map<String, dynamic>.from(data);
    revision = lastWrite!['revision'] as int;
    return this;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _Metadata implements SnapshotMetadata {
  _Metadata(this.isFromCache);
  @override
  final bool isFromCache;
  @override
  bool get hasPendingWrites => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _Functions implements FirebaseFunctions {
  @override
  FirebaseApp app = _App('demo-milesoft-app-kit');
  final callable = _Callable();
  (String, int, bool)? emulator;

  @override
  void useFunctionsEmulator(
    String host,
    int port, {
    bool automaticHostMapping = true,
  }) {
    emulator = (host, port, automaticHostMapping);
  }

  String? name;

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) {
    this.name = name;
    return callable;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _Callable implements HttpsCallable {
  Object? data;
  Object? response;
  FirebaseFunctionsException? error;
  Future<void>? pending;

  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async {
    data = parameters;
    await pending;
    if (error case final failure?) throw failure;
    return _CallableResult<T>((response ?? _json()) as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _CallableResult<T> implements HttpsCallableResult<T> {
  _CallableResult(this.data);
  @override
  final T data;
}
