import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/state/gymflow_state.dart';
import '../../core/theme/obsidian_theme.dart';

/// Mandatory onboarding gate shown after Google Sign-In if the user has 0 gyms.
/// Prevents a new user from entering /members with an empty activeGymId.
class GymSetupScreen extends ConsumerStatefulWidget {
  const GymSetupScreen({super.key});

  @override
  ConsumerState<GymSetupScreen> createState() => _GymSetupScreenState();
}

class _GymSetupScreenState extends ConsumerState<GymSetupScreen> {
  final _nameCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _inviteCtrl = TextEditingController();
  bool _joinMode = false;
  bool _busy = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _cityCtrl.dispose();
    _inviteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gymFlowProvider);
    final notifier = ref.read(gymFlowProvider.notifier);

    return Scaffold(
      backgroundColor: ObsidianColors.surfaceBase,
      appBar: AppBar(
        backgroundColor: ObsidianColors.surfaceBase,
        title: const Text('Complete Gym Setup'),
        actions: [
          TextButton.icon(
            onPressed: () => notifier.signOut(),
            icon: const Icon(Icons.logout, size: 16),
            label: const Text('Sign Out'),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('WELCOME, ${(state.trainer?.fullName ?? 'TRAINER').toUpperCase()}',
                        style: monoStyle(size: 11, color: ObsidianColors.textMuted)),
                    const SizedBox(height: 6),
                    const Text(
                      'Add or Join a Gym to Continue',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Every GymFlow account needs at least one gym branch before accessing members and payments.',
                      style: TextStyle(color: ObsidianColors.textMuted, fontSize: 13),
                    ),
                    if (state.authError != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: ObsidianColors.error.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: ObsidianColors.error.withValues(alpha: 0.4)),
                        ),
                        child: Text(state.authError!, style: const TextStyle(color: ObsidianColors.error, fontSize: 12)),
                      ),
                    ],
                    const SizedBox(height: 16),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: false, label: Text('Add Owned Gym')),
                        ButtonSegment(value: true, label: Text('Join by Invite')),
                      ],
                      selected: {_joinMode},
                      onSelectionChanged: (s) => setState(() => _joinMode = s.first),
                    ),
                    const SizedBox(height: 16),
                    if (_joinMode) ...[
                      TextField(
                        controller: _inviteCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Gym Invite Code *',
                          hintText: 'e.g. GYM-9482-INV',
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: ObsidianColors.primary,
                          foregroundColor: ObsidianColors.surface,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: _busy
                            ? null
                            : () async {
                                if (_inviteCtrl.text.trim().isEmpty) return;
                                setState(() => _busy = true);
                                try {
                                  await notifier.joinGymByCode(_inviteCtrl.text);
                                } catch (e) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Invalid invite code: $e')),
                                    );
                                  }
                                } finally {
                                  if (mounted) setState(() => _busy = false);
                                }
                              },
                        child: Text(_busy ? 'JOINING...' : 'JOIN GYM & CONTINUE'),
                      ),
                    ] else ...[
                      TextField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Gym Name *',
                          hintText: 'e.g., Downtown Iron Club',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _cityCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Location / City',
                          hintText: 'e.g., Bengaluru',
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: ObsidianColors.primary,
                          foregroundColor: ObsidianColors.surface,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: _busy
                            ? null
                            : () async {
                                if (_nameCtrl.text.trim().isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Please enter your gym name.')),
                                  );
                                  return;
                                }
                                setState(() => _busy = true);
                                try {
                                  await notifier.addGym(_nameCtrl.text, _cityCtrl.text);
                                } finally {
                                  if (mounted) setState(() => _busy = false);
                                }
                              },
                        child: Text(_busy ? 'SAVING...' : 'CREATE GYM & CONTINUE'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
