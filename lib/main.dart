import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/config/supabase_config.dart';
import 'core/state/gymflow_state.dart';
import 'core/theme/obsidian_theme.dart';
import 'core/widgets/adaptive_shell.dart';
import 'features/account/account_screen.dart';
import 'features/account/subscription_renewal_screen.dart';
import 'features/analytics/analytics_screen.dart';
import 'features/auth/gym_setup_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/import_members/import_screen.dart';
import 'features/members/member_details_screen.dart';
import 'features/members/members_screen.dart';
import 'features/members/status_history_screen.dart';
import 'features/payments/payment_history_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (SupabaseConfig.isConfigured) {
    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey: SupabaseConfig.publishableKey,
    );
  }
  runApp(const ProviderScope(child: GymFlowApp()));
}

final _routerProvider = Provider<GoRouter>((ref) {
  final isSignedIn = ref.watch(gymFlowProvider.select((s) => s.isSignedIn));
  final needsGymSetup = ref.watch(
    gymFlowProvider.select((s) => s.needsGymSetup),
  );

  return GoRouter(
    initialLocation: isSignedIn
        ? (needsGymSetup ? '/setup-gym' : '/members')
        : '/login',
    redirect: (context, state) {
      final loggingIn = state.matchedLocation == '/login';
      final settingUp = state.matchedLocation == '/setup-gym';
      if (!isSignedIn && !loggingIn) return '/login';
      if (isSignedIn && needsGymSetup && !settingUp) return '/setup-gym';
      if (isSignedIn && !needsGymSetup && (loggingIn || settingUp)) {
        return '/members';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/setup-gym', builder: (_, _) => const GymSetupScreen()),
      ShellRoute(
        builder: (context, state, child) => AdaptiveShell(
          currentPath: state.matchedLocation,
          child: child,
        ),
        routes: [
          GoRoute(path: '/members', builder: (_, _) => const MembersScreen()),
          GoRoute(path: '/analytics', builder: (_, _) => const AnalyticsScreen()),
          GoRoute(path: '/import', builder: (_, _) => const ImportScreen()),
          GoRoute(path: '/account', builder: (_, _) => const AccountScreen()),
        ],
      ),
      GoRoute(
        path: '/member/:id',
        builder: (_, state) => MemberDetailsScreen(memberId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/member/:id/payments',
        builder: (_, state) => PaymentHistoryScreen(memberId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/member/:id/status',
        builder: (_, state) => StatusHistoryScreen(memberId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/subscription',
        builder: (_, _) => const SubscriptionRenewalScreen(),
      ),
    ],
  );
});

class GymFlowApp extends ConsumerWidget {
  const GymFlowApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'GYMFLOW',
      debugShowCheckedModeBanner: false,
      theme: buildObsidianTheme(),
      routerConfig: ref.watch(_routerProvider),
    );
  }
}
