import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/supabase_sync_service.dart';
import '../../core/state/gymflow_state.dart';
import '../../core/theme/obsidian_theme.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _gymNameCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  bool _isSignUp = false;
  bool _authInProgress = false;

  @override
  void initState() {
    super.initState();
    _gymNameCtrl.addListener(_onGymInputChanged);
  }

  void _onGymInputChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _gymNameCtrl.removeListener(_onGymInputChanged);
    _gymNameCtrl.dispose();
    _cityCtrl.dispose();
    super.dispose();
  }

  bool _canSubmitSignUp(GymFlowState state) =>
      state.pendingGyms.isNotEmpty || _gymNameCtrl.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 1024;

    return Scaffold(
      backgroundColor: ObsidianColors.surfaceBase,
      body: SafeArea(
        child: isDesktop ? _buildDesktopSplit(context) : _buildCenteredMobileTablet(context),
      ),
    );
  }

  Widget _buildCenteredMobileTablet(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: ObsidianColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: ObsidianColors.surfaceBorder),
                  ),
                  child: const Icon(Icons.fitness_center, color: ObsidianColors.primary, size: 24),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'GymFlow',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text(
                'Trainer & Club Subscription Manager',
                textAlign: TextAlign.center,
                style: TextStyle(color: ObsidianColors.textMuted, fontSize: 14),
              ),
              const SizedBox(height: 22),
              _buildAuthModeTabs(),
              const SizedBox(height: 14),
              if (!_isSignUp) ...[
                _buildAuthCard(context),
                const SizedBox(height: 10),
                _buildSecurityFooter(),
              ] else ...[
                _buildGymsCard(context),
                const SizedBox(height: 16),
                _buildSubmitButton(context),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopSplit(BuildContext context) {
    return Column(
      children: [
        Container(
          height: 60,
          padding: const EdgeInsets.symmetric(horizontal: 28),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: ObsidianColors.surfaceBorderSubtle)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: ObsidianColors.primary,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(Icons.fitness_center, color: ObsidianColors.surface, size: 16),
                  ),
                  const SizedBox(width: 10),
                  const Text('GymFlow', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                ],
              ),
              Text('MULTI-GYM SUBSCRIPTION & WHATSAPP OS', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
            ],
          ),
        ),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 36, top: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('CORE PLATFORM CAPABILITIES', style: monoStyle(size: 11, color: ObsidianColors.textMuted)),
                            const SizedBox(height: 12),
                            const Text(
                              'Centralized Operating\nSystem for Modern Gyms',
                              style: TextStyle(fontSize: 36, fontWeight: FontWeight.w700, height: 1.15),
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Unified member management, automated fee tracking, and multi-branch operations designed for gym owners and trainers.',
                              style: TextStyle(color: ObsidianColors.textMuted, fontSize: 15, height: 1.5),
                            ),
                            const SizedBox(height: 24),
                            const _FeatureTile(
                              icon: Icons.apartment,
                              title: 'Multi-Gym Hub & Google OAuth',
                              subtitle: 'One-click Google Sign-In with seamless switching across multiple registered gym branches.',
                            ),
                            const _FeatureTile(
                              icon: Icons.payments_outlined,
                              title: 'Fee Tracking & Collection Progress',
                              subtitle: 'Real-time billing cycle progress bars, expiry-based sorting, and instant filters for overdue dues.',
                            ),
                            const _FeatureTile(
                              icon: Icons.checklist_rtl,
                              title: 'Batch Status Updates & WhatsApp API',
                              subtitle: 'Long-press or multi-select members for batch Paid/Due updates and automated WhatsApp warnings.',
                            ),
                            const _FeatureTile(
                              icon: Icons.table_chart_outlined,
                              title: 'Flexible Roster Onboarding',
                              subtitle: 'Rapid walk-in registration paired with one-click .xlsx / .csv spreadsheet bulk import.',
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildAuthModeTabs(),
                          const SizedBox(height: 16),
                          if (!_isSignUp) ...[
                            _buildAuthCard(context),
                            const SizedBox(height: 10),
                            _buildSecurityFooter(),
                          ] else ...[
                            _buildGymsCard(context),
                            const SizedBox(height: 18),
                            _buildSubmitButton(context),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAuthModeTabs() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: ObsidianColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: ObsidianColors.surfaceBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ModeTabButton(
              label: 'SIGN IN',
              selected: !_isSignUp,
              onTap: () => setState(() => _isSignUp = false),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _ModeTabButton(
              label: 'SIGN UP',
              selected: _isSignUp,
              onTap: () => setState(() => _isSignUp = true),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAuthCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('RETURNING TRAINER', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: ObsidianColors.primary,
                side: const BorderSide(color: ObsidianColors.surfaceBorder),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: _authInProgress ? null : () => _handleGoogleSignIn(context),
              icon: _authInProgress
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.g_mobiledata_rounded, size: 22),
              label: Text(
                _authInProgress ? 'WAITING FOR GOOGLE...' : 'CONTINUE WITH GOOGLE',
                style: monoStyle(size: 12, weight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Already have an account? Sign in directly with Google to open your registered gyms.',
              textAlign: TextAlign.center,
              style: TextStyle(color: ObsidianColors.textMuted, fontSize: 11, height: 1.35),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGymsCard(BuildContext context) {
    final state = ref.watch(gymFlowProvider);
    final notifier = ref.read(gymFlowProvider.notifier);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                const Text('Your Gym Details', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: ObsidianColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: ObsidianColors.surfaceBorder),
                  ),
                  child: Text(
                    '${state.pendingGyms.length} ${state.pendingGyms.length == 1 ? 'BRANCH' : 'BRANCHES'}',
                    style: monoStyle(size: 10, color: ObsidianColors.textSecondary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Add at least one gym branch before creating your account.',
              style: TextStyle(color: ObsidianColors.textMuted, fontSize: 12),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < state.pendingGyms.length; i++)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: ObsidianColors.surfaceBase,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: ObsidianColors.surfaceBorder),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.fitness_center, size: 16, color: ObsidianColors.textMuted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(state.pendingGyms[i].$1, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                          if (state.pendingGyms[i].$2.isNotEmpty)
                            Text(state.pendingGyms[i].$2, style: const TextStyle(color: ObsidianColors.textMuted, fontSize: 11)),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove branch',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => notifier.removePendingGymAt(i),
                      icon: const Icon(Icons.close, size: 16, color: ObsidianColors.textMuted),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 4),
            Text('GYM NAME *', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
            const SizedBox(height: 4),
            TextField(
              controller: _gymNameCtrl,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.fitness_center, size: 16),
                hintText: 'e.g., Downtown Iron Club',
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            Text('GYM LOCATION', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
            const SizedBox(height: 4),
            TextField(
              controller: _cityCtrl,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.location_on_outlined, size: 16),
                hintText: 'e.g., 142 Main St, Downtown',
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: ObsidianColors.primary,
                side: const BorderSide(color: ObsidianColors.surfaceBorder),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
              onPressed: () {
                if (_gymNameCtrl.text.trim().isNotEmpty) {
                  notifier.queuePendingGym(_gymNameCtrl.text, _cityCtrl.text);
                  _gymNameCtrl.clear();
                  _cityCtrl.clear();
                }
              },
              icon: const Icon(Icons.add, size: 16),
              label: Text('ADD ANOTHER GYM', style: monoStyle(size: 11)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubmitButton(BuildContext context) {
    final state = ref.watch(gymFlowProvider);
    final canSignUp = _canSubmitSignUp(state);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: ObsidianColors.primary,
            foregroundColor: ObsidianColors.surface,
            disabledBackgroundColor: ObsidianColors.surfaceContainer,
            disabledForegroundColor: ObsidianColors.textMuted,
            padding: const EdgeInsets.symmetric(vertical: 15),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          onPressed: (canSignUp && !_authInProgress) ? () => _handleGoogleSignUp(context) : null,
          child: Text(
            _authInProgress ? 'WAITING FOR GOOGLE...' : 'SIGN UP WITH GOOGLE  →',
            style: monoStyle(
              size: 12,
              color: (canSignUp && !_authInProgress) ? ObsidianColors.surface : ObsidianColors.textMuted,
              weight: FontWeight.w700,
            ),
          ),
        ),
        if (!canSignUp) ...[
          const SizedBox(height: 8),
          Text(
            'Enter your gym name above to enable Sign Up.',
            textAlign: TextAlign.center,
            style: monoStyle(size: 10, color: ObsidianColors.textMuted),
          ),
        ],
        const SizedBox(height: 8),
        _buildSecurityFooter(),
      ],
    );
  }

  Widget _buildSecurityFooter() {
    return Text(
      'Secured by Supabase Google Auth & PostgreSQL RLS',
      textAlign: TextAlign.center,
      style: monoStyle(size: 10, color: ObsidianColors.textMuted),
    );
  }

  Future<void> _handleGoogleSignIn(BuildContext context) async {
    if (_authInProgress) return;
    final sync = SupabaseSyncService.tryGet();
    if (sync == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Supabase is not configured. Run with --dart-define-from-file=.env.json',
          ),
        ),
      );
      return;
    }
    setState(() => _authInProgress = true);
    try {
      await sync.signInWithGoogle();
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Google sign-in error: $e')),
      );
    } finally {
      if (mounted) setState(() => _authInProgress = false);
    }
  }

  Future<void> _handleGoogleSignUp(BuildContext context) async {
    final notifier = ref.read(gymFlowProvider.notifier);
    if (!_canSubmitSignUp(ref.read(gymFlowProvider)) || _authInProgress) return;
    if (_gymNameCtrl.text.trim().isNotEmpty) {
      await notifier.queuePendingGym(_gymNameCtrl.text, _cityCtrl.text);
      _gymNameCtrl.clear();
      _cityCtrl.clear();
    }
    final sync = SupabaseSyncService.tryGet();
    if (sync == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Supabase is not configured. Run with --dart-define-from-file=.env.json',
            ),
          ),
        );
      }
      return;
    }
    setState(() => _authInProgress = true);
    try {
      await sync.signInWithGoogle();
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Google sign-up error: $e')),
      );
    } finally {
      if (mounted) setState(() => _authInProgress = false);
    }
  }
}

class _ModeTabButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ModeTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(7),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? ObsidianColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: monoStyle(
            size: 11,
            color: selected ? ObsidianColors.surface : ObsidianColors.textMuted,
            weight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _FeatureTile({required this.icon, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ObsidianColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: ObsidianColors.surfaceBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: ObsidianColors.surfaceContainer,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(icon, size: 18, color: ObsidianColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                const SizedBox(height: 3),
                Text(subtitle, style: const TextStyle(color: ObsidianColors.textMuted, fontSize: 12, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
