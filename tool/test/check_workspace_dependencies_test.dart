import 'dart:io';

import '../check_workspace_dependencies.dart';

Map<String, dynamic> _package(
  String name,
  List<String> dependencies, {
  bool workspace = true,
  String? source,
}) => {
  'name': name,
  'kind': workspace ? 'root' : 'transitive',
  'source': source ?? (workspace ? 'root' : 'hosted'),
  'dependencies': dependencies,
  'directDependencies': dependencies,
};

List<String> _graph({
  List<String> core = const [],
  List<String> ui = const ['flutter', 'material_ui'],
  List<String> showcase = const ['milesoft_core', 'milesoft_ui'],
  List<Map<String, dynamic>> extra = const [],
  bool includeAuth = true,
  List<String> auth = const [
    'milesoft_core',
    'bloc',
    'flutter',
    'material_ui',
    'milesoft_ui',
  ],
  List<String> profile = const [
    'milesoft_core',
    'bloc',
    'flutter',
    'material_ui',
    'milesoft_ui',
  ],
  List<String> firebase = const [
    'milesoft_profile',
    'cloud_firestore',
    'cloud_functions',
    'milesoft_core',
    'milesoft_auth',
    'firebase_auth',
    'firebase_core',
    'google_sign_in',
  ],
}) => checkWorkspaceDependencies({
  'root': 'milesoft_starter_kit',
  'packages': [
    _package('milesoft_starter_kit', []),
    _package('milesoft_core', core),
    _package('milesoft_ui', ui),
    _package('showcase', showcase),
    if (includeAuth) _package('milesoft_auth', auth),
    _package('milesoft_firebase', firebase),
    _package('milesoft_profile', profile),
    _package('flutter', [], workspace: false, source: 'sdk'),
    _package('bloc', [], workspace: false),
    _package('firebase_auth', ['firebase_core'], workspace: false),
    _package('firebase_core', ['flutter'], workspace: false),
    _package('google_sign_in', ['flutter'], workspace: false),
    _package('cloud_firestore', ['firebase_core'], workspace: false),
    _package('cloud_functions', ['firebase_core'], workspace: false),
    _package('material_ui', ['flutter'], workspace: false),
    ...extra,
  ],
});

void _expectContains(List<String> problems, String fragment) {
  if (!problems.any((problem) => problem.contains(fragment))) {
    throw StateError('Expected "$fragment". Found: $problems');
  }
}

void main() {
  final cases = <String, void Function()>{
    'approved graph and public import': () {
      final issues = [
        ..._graph(),
        ...checkWorkspaceImports({
          'apps/showcase/lib/main.dart':
              "import 'package:milesoft_ui/milesoft_ui.dart';",
        }),
      ];
      if (issues.isNotEmpty) throw StateError(issues.toString());
    },
    'showcase needs both direct shared dependencies': () {
      final issues = _graph(showcase: []);
      _expectContains(issues, 'declare milesoft_core');
      _expectContains(issues, 'declare milesoft_ui');
    },
    'authentication is a required workspace member': () {
      _expectContains(_graph(includeAuth: false), 'milesoft_auth');
    },
    'auth presentation can depend on shared UI without provider SDKs': () {
      final issues = _graph();
      if (issues.isNotEmpty) throw StateError(issues.toString());
      _expectContains(
        _graph(auth: ['milesoft_core', 'firebase_auth']),
        'milesoft_auth directly depends on unapproved package firebase_auth',
      );
    },
    'consumers can use only the public auth entry point': () {
      final publicIssues = checkWorkspaceImports({
        'apps/showcase/lib/main.dart':
            "import 'package:milesoft_auth/milesoft_auth.dart';\n"
            "import 'package:milesoft_auth/milesoft_auth_presentation.dart';",
      });
      if (publicIssues.isNotEmpty) throw StateError(publicIssues.toString());
      _expectContains(
        checkWorkspaceImports({
          'apps/showcase/lib/main.dart':
              "import 'package:milesoft_auth/src/identity.dart';",
        }),
        'package:milesoft_auth/src/identity.dart',
      );
    },
    'auth domain cannot import UI, provider SDKs or presentation': () {
      final issues = checkWorkspaceImports({
        'packages/milesoft_auth/lib/src/domain/identity.dart': """
import 'package:milesoft_ui/milesoft_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:bloc/bloc.dart';
import 'dart:ui';
export '../presentation/session.dart';
""",
      });
      for (final reference in [
        'package:milesoft_ui/',
        'package:firebase_auth/',
        'package:flutter/',
        'package:bloc/',
        'dart:ui',
        '../presentation/session.dart',
      ]) {
        _expectContains(issues, reference);
      }
    },
    'profile domain depends on core and rejects SDK and private imports': () {
      _expectContains(
        _graph(profile: ['milesoft_core', 'firebase_auth']),
        'milesoft_profile directly depends on unapproved package firebase_auth',
      );
      final issues = checkWorkspaceImports({
        'packages/milesoft_profile/lib/src/domain/profile.dart': """
import 'package:milesoft_core/milesoft_core.dart';
import 'package:milesoft_auth/milesoft_auth.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:ui';
""",
        'apps/showcase/lib/main.dart': """
import 'package:milesoft_profile/milesoft_profile.dart';
import 'package:milesoft_profile/src/domain/profile.dart';
""",
      });
      for (final reference in [
        'package:milesoft_auth/',
        'package:firebase_auth/',
        'dart:ui',
        'package:milesoft_profile/src/',
      ]) {
        _expectContains(issues, reference);
      }
      if (issues.length != 4) throw StateError(issues.toString());
    },
    'Firebase depends inward without importing auth presentation': () {
      _expectContains(
        _graph(firebase: ['milesoft_ui']),
        'milesoft_firebase directly depends on unapproved package milesoft_ui',
      );
      final issues = checkWorkspaceImports({
        'packages/milesoft_firebase/lib/src/adapter.dart': """
import 'package:milesoft_auth/milesoft_auth.dart';
import 'package:milesoft_auth/milesoft_auth_presentation.dart';
""",
      });
      _expectContains(issues, 'milesoft_auth_presentation.dart');
      if (issues.length != 1) throw StateError(issues.toString());
    },
    'core stays pure Dart through adapters': () {
      _expectContains(
        _graph(
          core: ['adapter'],
          extra: [
            _package('adapter', ['material_ui'], workspace: false),
          ],
        ),
        'milesoft_core reaches prohibited dependency flutter',
      );
    },
    'UI cannot directly depend on core': () {
      _expectContains(
        _graph(ui: ['flutter', 'material_ui', 'milesoft_core']),
        'milesoft_ui directly depends on unapproved package milesoft_core',
      );
    },
    'UI cannot reach Firebase through an allowed dependency': () {
      _expectContains(
        _graph(
          extra: [
            _package('material_ui', ['firebase_auth'], workspace: false),
            _package('firebase_auth', [], workspace: false),
          ],
        ),
        'milesoft_ui reaches prohibited dependency firebase_auth',
      );
    },
    'workspace cycles and product coupling': () {
      final issues = _graph(core: ['showcase']);
      _expectContains(issues, 'depends on showcase');
      _expectContains(issues, 'Dependency cycle');
    },
    'consumer package and relative private imports are rejected': () {
      final issues = checkWorkspaceImports({
        'apps/showcase/lib/main.dart': """
import 'package:milesoft_core/src/result.dart';
export '../../../packages/milesoft_ui/lib/src/tokens.dart';
""",
      });
      _expectContains(issues, 'package:milesoft_core/src/result.dart');
      _expectContains(
        issues,
        '../../../packages/milesoft_ui/lib/src/tokens.dart',
      );
    },
    'conditional forbidden import is rejected': () {
      _expectContains(
        checkWorkspaceImports({
          'packages/milesoft_core/lib/src/example.dart':
              "import 'stub.dart' if (dart.library.ui) 'dart:ui';",
        }),
        'dart:ui',
      );
    },
  };
  var failures = 0;
  for (final entry in cases.entries) {
    try {
      entry.value();
      stdout.writeln('PASS ${entry.key}');
    } catch (error) {
      failures++;
      stderr.writeln('FAIL ${entry.key}: $error');
    }
  }
  if (failures != 0) exitCode = 1;
}
