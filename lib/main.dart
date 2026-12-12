import 'dart:isolate';

import 'package:material_ui/material_ui.dart';
//import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/theme/app_theme.dart';
import 'core/routing/app_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'presentation/providers/import_progress_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Detects when Flutter attempts a hot restart
  final binding = WidgetsBinding.instance;
  binding.addObserver(_LifecycleLogger());

  await initializeDateFormatting();

  // Intercepts the isolate shutdown
  Isolate.current.addOnExitListener(
    RawReceivePort((msg) => debugPrint('🔴 Isolate exiting')).sendPort,
  );
  debugPrint('🔴 main: antes de runApp');
  runApp(const ProviderScope(child: MyApp()));
}

class _LifecycleLogger extends WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    debugPrint('🔴 AppLifecycle: $state');
  }
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      //locale: const Locale('es'),
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      // App strings plus Material, Cupertino and Widgets delegates from material_ui.
      localizationsDelegates: [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      // Material, Cupertino and base widget strings for each supported locale.

      debugShowCheckedModeBanner: false,
      routerConfig: appRouter,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      builder: (context, child) {
        return _ImportProgressListener(
          child:
              child ??
              const SizedBox.expand(), // o Center(child: Text('Fallback'))
        );
      },
    );
  }
}

/// Internal widget that listens to [importProgressProvider] and shows a SnackBar.
class _ImportProgressListener extends ConsumerWidget {
  final Widget child;
  const _ImportProgressListener({required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<ImportProgressState>(importProgressProvider, (previous, next) {
      // While loading, the SnackBar stays up and refreshes its own text.
      if (previous?.status == ImportStatus.loading &&
          next.status == ImportStatus.loading) {
        return;
      }
      _handleImportProgress(context, ref, next);
    });

    return child;
  }

  void _handleImportProgress(
    BuildContext context,
    WidgetRef ref,
    ImportProgressState state,
  ) {
    debugPrint(
      '📢 _handleImportProgress called: status=${state.status}, msg=${state.statusMessage}',
    );
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    debugPrint('📬 ScaffoldMessenger found: $messenger');

    switch (state.status) {
      case ImportStatus.loading:
        debugPrint('🔄 Showing loading SnackBar...');

        messenger.clearSnackBars();
        messenger.showSnackBar(
          SnackBar(
            content: Consumer(
              builder: (context, ref, _) {
                final message = ref.watch(importProgressProvider).statusMessage;
                return Text(
                  message ?? l10n.importProcessing,
                  style: const TextStyle(fontSize: 14, height: 1.2),
                );
              },
            ),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(days: 1),

            margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            action: SnackBarAction(
              label: l10n.actionHide,
              onPressed: () {
                messenger.hideCurrentSnackBar();
              },
            ),
          ),
        );
        break;

      case ImportStatus.completed:
        debugPrint('🔄 Showing completed SnackBar...');
        messenger.clearSnackBars();

        messenger.showSnackBar(
          SnackBar(
            content: Text(state.statusMessage ?? l10n.importFinished),

            duration: const Duration(seconds: 8),
            action: SnackBarAction(
              label: l10n.actionClose,
              onPressed: () {
                messenger.hideCurrentSnackBar();
                ref.read(importProgressProvider.notifier).reset();
              },
            ),
          ),
        );
        break;

      case ImportStatus.error:
        debugPrint('🔄 Showing error SnackBar...');

        messenger.clearSnackBars();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              state.errorMessage == null
                  ? l10n.errorUnknown
                  : l10n.errorWithDetail(state.errorMessage!),
            ),
            backgroundColor: Theme.of(context).colorScheme.error,
            duration: const Duration(seconds: 8),
            action: SnackBarAction(
              label: l10n.actionClose,
              textColor: Theme.of(context).colorScheme.onError,
              onPressed: () {
                messenger.hideCurrentSnackBar();
                ref.read(importProgressProvider.notifier).reset();
              },
            ),
          ),
        );
        break;

      case ImportStatus.idle:
        debugPrint('🔄  idle...');

        // Do nothing.
        break;
    }
  }
}
