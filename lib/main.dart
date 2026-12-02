import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/local_repository.dart';
import 'data/repository.dart';
import 'data/store.dart';
import 'design.dart';
import 'i18n.dart';
import 'screens/home.dart';
import 'screens/login_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(ApprisalApp(repository: LocalRepository()));
}

class ApprisalApp extends StatefulWidget {
  const ApprisalApp({super.key, required this.repository});

  final Repository repository;

  @override
  State<ApprisalApp> createState() => _ApprisalAppState();
}

class _ApprisalAppState extends State<ApprisalApp> {
  late final Store _store = Store(widget.repository);
  late final Future<void> _ready = _store.load().then((_) {
    _loaded = true;
    if (mounted) setState(() {});
  });
  bool _loaded = false;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) => _app(),
    );
  }

  Widget _app() {
    final lang = _loaded && _store.lang == 'en' ? Lang.en : Lang.ar;
    return MaterialApp(
      title: 'Apprisal',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      locale: Locale(lang.name),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => AppLocale(
        lang: lang,
        child: Directionality(
          textDirection: lang == Lang.ar ? TextDirection.rtl : TextDirection.ltr,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
      home: FutureBuilder<void>(
        future: _ready,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }
          if (snap.hasError) {
            return Scaffold(
              body: EmptyState(
                icon: Icons.error_outline,
                title: 'مش قادر أفتح ملف البيانات / Cannot open the data file',
                body: '${snap.error}\nجرّب تقفل التطبيق وتفتحه تاني. / Close the app and open it again.',
              ),
            );
          }
          return ListenableBuilder(
            listenable: _store,
            builder: (context, _) => _store.signedIn ? HomeScreen(store: _store) : LoginScreen(store: _store),
          );
        },
      ),
    );
  }
}
