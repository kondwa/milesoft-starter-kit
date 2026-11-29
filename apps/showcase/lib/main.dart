import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:milesoft_core/milesoft_core.dart';
import 'package:milesoft_ui/milesoft_ui.dart';
import 'package:showcase/catalogue.dart';
import 'package:showcase/identity/identity_environment.dart';
import 'package:showcase/identity/identity_page.dart';
import 'package:showcase/identity/identity_services.dart';
import 'package:showcase/l10n/app_localizations.dart';

void main() => runApp(
  const ShowcaseApp(loadIdentityEnvironment: IdentityEnvironment.load),
);

class ShowcaseApp extends StatefulWidget {
  const ShowcaseApp({
    super.key,
    this.initialRoute,
    this.loadIdentityEnvironment,
  });

  final String? initialRoute;
  final Future<IdentityEnvironment> Function()? loadIdentityEnvironment;

  @override
  State<ShowcaseApp> createState() => _ShowcaseAppState();
}

class _ShowcaseAppState extends State<ShowcaseApp> {
  final _light = MileSoftTheme.build();
  final _dark = MileSoftTheme.build(brightness: Brightness.dark);
  ThemeMode _catalogueTheme = ThemeMode.system;
  ThemeMode? _profileTheme;
  ThemeMode get _themeMode => _profileTheme ?? _catalogueTheme;
  Future<IdentityServices>? _identity;

  late final _router = GoRouter(
    initialLocation: widget.initialRoute,
    overridePlatformDefaultLocation: widget.initialRoute != null,
    redirect: (_, state) =>
        identityRoutes.safeReturn(state.uri.toString()) == null ? '/' : null,
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => _home(context),
        routes: [
          GoRoute(
            path: 'identity',
            builder: (context, state) => _identityPage(),
          ),
          GoRoute(
            path: 'identity/profile',
            builder: (context, state) => _identityPage(),
          ),
        ],
      ),
    ],
  );

  @override
  void dispose() {
    _router.dispose();
    final identity = _identity;
    if (identity != null) unawaited(_closeIdentity(identity));
    super.dispose();
  }

  Future<void> _closeIdentity(Future<IdentityServices> loading) async {
    IdentityServices services;
    try {
      services = await loading;
    } catch (_) {
      return;
    }
    await services.close();
  }

  Widget _identityPage() => FutureBuilder<IdentityServices>(
    future: _identity ??= Future.sync(() async {
      final environment =
          await widget.loadIdentityEnvironment?.call() ??
          IdentityEnvironment.parse();
      return IdentityServices.open(environment);
    }),
    builder: (context, snapshot) {
      final services = snapshot.data;
      if (services != null) {
        return IdentityPage(
          services: services,
          onProfileTheme: (mode) {
            if (_profileTheme != mode) setState(() => _profileTheme = mode);
          },
        );
      }
      final copy = AppLocalizations.of(context)!;
      return Scaffold(
        appBar: AppBar(title: Text(copy.identityTitle)),
        body: Center(
          child: Text(
            snapshot.hasError ? copy.identityUnavailable : copy.identityLoading,
            textAlign: TextAlign.center,
          ),
        ),
      );
    },
  );

  Widget _home(BuildContext context) {
    final copy = AppLocalizations.of(context)!;
    final label = normalizeLabel('  ${copy.showcaseLabel}  ');
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(MileSoftTokens.spacing.large),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: MileSoftTokens.spacing.medium,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.headlineMedium,
                  textAlign: TextAlign.center,
                ),
                MileSoftButton(
                  label: copy.browseCatalogue,
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (context) => ShowcaseCatalogue(
                        themeMode: _themeMode,
                        onThemeChanged: (mode) => setState(() {
                          if (_profileTheme != null) {
                            _profileTheme = mode;
                          } else {
                            _catalogueTheme = mode;
                          }
                        }),
                      ),
                    ),
                  ),
                ),
                MileSoftButton(
                  label: copy.identityTitle,
                  onPressed: () => context.push('/identity'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    onGenerateTitle: (context) => AppLocalizations.of(context)!.showcaseLabel,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    theme: _light,
    darkTheme: _dark,
    themeMode: _themeMode,
    routerConfig: _router,
  );
}
