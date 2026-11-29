import 'dart:convert';
import 'dart:io';

const _core = 'milesoft_core';
const _ui = 'milesoft_ui';
const _auth = 'milesoft_auth';
const _firebase = 'milesoft_firebase';
const _profile = 'milesoft_profile';
const _showcase = 'showcase';
const _presentationRuntime = {'bloc', 'flutter', 'material_ui', _ui};
const _sourceRoots = {
  _core: 'packages/milesoft_core/lib/',
  _ui: 'packages/milesoft_ui/lib/',
  _auth: 'packages/milesoft_auth/lib/',
  _firebase: 'packages/milesoft_firebase/lib/',
  _profile: 'packages/milesoft_profile/lib/',
  _showcase: 'apps/showcase/lib/',
};

void main() {
  final result = Process.runSync(Platform.resolvedExecutable, [
    'pub',
    'deps',
    '--json',
  ]);
  if (result.exitCode != 0) {
    stderr.writeln('Could not inspect the resolved workspace dependencies.');
    stderr.write(result.stderr);
    exitCode = 1;
    return;
  }

  final graph = jsonDecode(result.stdout as String) as Map<String, dynamic>;
  final problems = [
    ...checkWorkspaceDependencies(graph),
    ...checkWorkspaceImports({
      for (final root in _sourceRoots.values)
        for (final entry in Directory(root).listSync(recursive: true))
          if (entry is File && entry.path.endsWith('.dart'))
            entry.path.replaceAll('\\', '/'): entry.readAsStringSync(),
    }),
  ];
  if (problems.isEmpty) {
    stdout.writeln('Workspace dependency boundaries passed.');
    return;
  }
  for (final problem in problems) {
    stderr.writeln(problem);
  }
  exitCode = 1;
}

List<String> checkWorkspaceDependencies(Map<String, dynamic> graph) {
  final packages = {
    for (final package
        in (graph['packages'] as List).cast<Map<String, dynamic>>())
      package['name'] as String: package,
  };
  final workspace = {
    for (final entry in packages.entries)
      if (entry.value['kind'] == 'root') entry.key,
  };
  if (!workspace.containsAll({
    _core,
    _ui,
    _auth,
    _profile,
    _firebase,
    _showcase,
  })) {
    return [
      'Expected milesoft_core, milesoft_ui, milesoft_auth, milesoft_firebase '
          'milesoft_profile and showcase '
          'in the workspace.',
    ];
  }

  final edges = {
    for (final entry in packages.entries)
      entry.key: (entry.value['dependencies'] as List).cast<String>(),
  };
  final problems = <String>[];
  const firebaseRuntime = {
    _profile,
    'cloud_firestore',
    'cloud_functions',
    _auth,
    _core,
    'firebase_auth',
    'firebase_core',
    'google_sign_in',
  };
  final firebaseDependencies =
      (packages[_firebase]!['directDependencies'] as List)
          .cast<String>()
          .toSet();
  for (final name in firebaseDependencies.difference(firebaseRuntime)) {
    problems.add(
      'milesoft_firebase directly depends on unapproved package $name.',
    );
  }
  for (final name in firebaseRuntime.difference(firebaseDependencies)) {
    problems.add(
      'milesoft_firebase must declare $name as a runtime dependency.',
    );
  }
  for (final name
      in (packages[_auth]!['directDependencies'] as List).cast<String>()) {
    if (name != _core && !_presentationRuntime.contains(name)) {
      problems.add(
        'milesoft_auth directly depends on unapproved package $name.',
      );
    }
  }
  for (final name
      in (packages[_profile]!['directDependencies'] as List).cast<String>()) {
    if (name != _core && !_presentationRuntime.contains(name)) {
      problems.add(
        'milesoft_profile directly depends on unapproved package $name.',
      );
    }
  }
  final showcaseDependencies =
      (packages[_showcase]!['directDependencies'] as List).cast<String>();
  for (final name in {_core, _ui}) {
    if (!showcaseDependencies.contains(name)) {
      problems.add('showcase must declare $name as a runtime dependency.');
    }
  }

  const uiRuntime = {'flutter', 'material_ui'};
  final uiDependencies = (packages[_ui]!['directDependencies'] as List)
      .cast<String>()
      .toSet();
  for (final name in uiDependencies.difference(uiRuntime)) {
    problems.add('milesoft_ui directly depends on unapproved package $name.');
  }
  for (final name in uiRuntime.difference(uiDependencies)) {
    problems.add('milesoft_ui must declare $name as a runtime dependency.');
  }

  for (final name in _reachable(_core, edges)) {
    if (packages[name]?['source'] == 'sdk' ||
        name.startsWith('flutter_') ||
        name == _ui ||
        name == _auth ||
        name == _profile ||
        name == 'material_ui' ||
        name == 'cupertino_ui' ||
        _isServicePackage(name)) {
      problems.add('milesoft_core reaches prohibited dependency $name.');
    }
  }
  for (final name in _reachable(_ui, edges)) {
    if (name == _core ||
        name == _auth ||
        name == _profile ||
        _isServicePackage(name)) {
      problems.add('milesoft_ui reaches prohibited dependency $name.');
    }
  }
  for (final name in _reachable(_auth, edges)) {
    if (_isServicePackage(name)) {
      problems.add('milesoft_auth reaches prohibited dependency $name.');
    }
  }

  for (final name in workspace.difference({_showcase, graph['root']})) {
    if (_reachable(name, edges).contains(_showcase)) {
      problems.add('Shared workspace package $name depends on showcase.');
    }
  }

  for (final name in workspace) {
    if (_reachable(name, edges).contains(name)) {
      problems.add('Dependency cycle involving workspace package $name.');
    }
  }
  return problems;
}

bool _isServicePackage(String name) =>
    name == _firebase ||
    name == 'firebase' ||
    name.startsWith('firebase_') ||
    name == 'cloud_firestore' ||
    name == 'cloud_functions' ||
    name == 'google_sign_in' ||
    name.startsWith('google_sign_in_') ||
    name == 'in_app_purchase' ||
    name.startsWith('in_app_purchase_') ||
    name == 'stripe' ||
    name.startsWith('flutter_stripe');

final _directive = RegExp(r'^\s*(?:import|export)\s+([^;]+);', multiLine: true);
final _uriLiteral = RegExp('''['"]([^'"]+)['"]''');

/// Checks import and export directives in workspace library sources.
List<String> checkWorkspaceImports(Map<String, String> sources) {
  final problems = <String>[];
  for (final entry in sources.entries) {
    final owner = _sourceRoots.entries
        .firstWhere((package) => entry.key.startsWith(package.value))
        .key;
    final authDomain = owner == _auth && !_isPresentation(entry.key);
    final profileDomain = owner == _profile && !_isPresentation(entry.key);
    for (final directive in _directive.allMatches(entry.value)) {
      for (final match in _uriLiteral.allMatches(directive[1]!)) {
        final reference = match[1]!;
        final uri = Uri.parse(reference);
        if (uri.scheme == 'package') {
          final target = uri.pathSegments.first;
          final service = _isServicePackage(target);
          final forbidden = switch (owner) {
            _core =>
              target == _ui ||
                  target == _auth ||
                  target == _profile ||
                  target == 'flutter' ||
                  target.startsWith('flutter_') ||
                  target == 'material_ui' ||
                  target == 'cupertino_ui' ||
                  service,
            _ui =>
              target == _core ||
                  target == _auth ||
                  target == _profile ||
                  service,
            _auth =>
              (target != _auth &&
                      target != _core &&
                      (authDomain || !_presentationRuntime.contains(target))) ||
                  (authDomain && _isPresentation(uri.path)),
            _profile =>
              (target != _profile &&
                      target != _core &&
                      (profileDomain ||
                          !_presentationRuntime.contains(target))) ||
                  (profileDomain && _isPresentation(uri.path)),
            _firebase =>
              ((target == _auth || target == _profile) &&
                      _isPresentation(uri.path)) ||
                  target == _ui,
            _ => false,
          };
          final sharedPrivate =
              (target == _core ||
                  target == _ui ||
                  target == _auth ||
                  target == _profile ||
                  target == _firebase) &&
              target != owner &&
              uri.path != '$target/$target.dart' &&
              !(target == _auth &&
                  uri.path ==
                      'milesoft_auth/milesoft_auth_presentation.dart') &&
              !(owner == _showcase &&
                  uri.path == 'milesoft_auth/testing.dart') &&
              !(target == _profile &&
                  uri.path ==
                      'milesoft_profile/milesoft_profile_presentation.dart');
          if (forbidden ||
              sharedPrivate ||
              (owner != _showcase && target == _showcase)) {
            problems.add('${entry.key} uses prohibited reference $reference.');
          }
        } else if (uri.scheme == 'dart') {
          if ((owner == _core || profileDomain || authDomain) &&
              uri.path == 'ui') {
            problems.add('${entry.key} uses prohibited reference $reference.');
          }
        } else {
          final resolved = Uri.parse('file:///${entry.key}').resolveUri(uri);
          if (!resolved.path.startsWith('/${_sourceRoots[owner]}')) {
            problems.add(
              '${entry.key} uses reference outside its library: $reference.',
            );
          } else if ((authDomain || profileDomain) &&
              _isPresentation(resolved.path)) {
            problems.add('${entry.key} uses prohibited reference $reference.');
          }
        }
      }
    }
  }
  return problems;
}

bool _isPresentation(String path) =>
    path.contains('/src/presentation/') ||
    path.endsWith('/milesoft_auth_presentation.dart') ||
    path.endsWith('/milesoft_profile_presentation.dart');

Set<String> _reachable(String root, Map<String, List<String>> edges) {
  final reached = <String>{};
  final pending = [...?edges[root]];
  while (pending.isNotEmpty) {
    final name = pending.removeLast();
    if (reached.add(name)) {
      pending.addAll(edges[name] ?? const []);
    }
  }
  return reached;
}
