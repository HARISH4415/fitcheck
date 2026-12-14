import 'package:flutter/material.dart';
import 'package:fitcheck/core/theme/app_theme.dart';
import 'package:fitcheck/data/seed_data.dart';
import 'package:fitcheck/models/fitcheck_models.dart';
import 'package:fitcheck/state/fitcheck_store.dart';
import 'package:fitcheck/widgets/fit_widgets.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.store});

  final FitcheckStore store;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameCtrl;
  late TextEditingController _ageCtrl;
  late TextEditingController _heightCtrl;
  late TextEditingController _currentWeightCtrl;
  late TextEditingController _targetWeightCtrl;
  late String _fitnessGoal;
  late String _experienceLevel;

  @override
  void initState() {
    super.initState();
    final p = widget.store.profile;
    _nameCtrl = TextEditingController(text: p.name);
    _ageCtrl = TextEditingController(text: p.age?.toString() ?? '');
    _heightCtrl = TextEditingController(text: p.heightCm?.toString() ?? '');
    _currentWeightCtrl =
        TextEditingController(text: p.currentWeightKg?.toString() ?? '');
    _targetWeightCtrl =
        TextEditingController(text: p.targetWeightKg?.toString() ?? '');
    _fitnessGoal = fitnessGoalOptions.contains(p.fitnessGoal)
        ? p.fitnessGoal
        : fitnessGoalOptions.first;
    _experienceLevel = experienceLevelOptions.contains(p.experienceLevel)
        ? p.experienceLevel
        : experienceLevelOptions[1];
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _ageCtrl.dispose();
    _heightCtrl.dispose();
    _currentWeightCtrl.dispose();
    _targetWeightCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    final store = widget.store;
    final age = int.tryParse(_ageCtrl.text.trim());
    final height = double.tryParse(_heightCtrl.text.trim());
    final currentWeight = double.tryParse(_currentWeightCtrl.text.trim());
    final targetWeight = double.tryParse(_targetWeightCtrl.text.trim());

    final updated = store.profile.copyWith(
      name: _nameCtrl.text.trim().isEmpty ? 'Athlete' : _nameCtrl.text.trim(),
      age: age,
      clearAge: age == null,
      heightCm: height,
      clearHeight: height == null,
      currentWeightKg: currentWeight,
      clearCurrentWeight: currentWeight == null,
      targetWeightKg: targetWeight,
      clearTargetWeight: targetWeight == null,
      fitnessGoal: _fitnessGoal,
      experienceLevel: _experienceLevel,
    );

    await store.updateProfile(updated);

    if (currentWeight != null && currentWeight > 0 && store.bodyWeightLogs.isEmpty) {
      await store.logBodyWeight(
        weightKg: currentWeight,
        date: DateTime.now(),
        note: 'Initial profile weight',
      );
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile saved')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final p = store.profile;

    final horizontalPad = MediaQuery.of(context).size.width >= 600 ? 20.0 : 16.0;

    return ListView(
      padding: EdgeInsets.fromLTRB(horizontalPad, 16, horizontalPad, 40),
      children: [
        // Profile Banner
        FitCard(
          highlighted: true,
          child: Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: FitColors.lime,
                child: Text(
                  p.initials,
                  style: const TextStyle(
                    color: Color(0xFF0A0D02),
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.displayName,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${p.fitnessGoal} • ${p.experienceLevel}',
                      style: const TextStyle(
                        color: FitColors.lime,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // User Profile Form
        FitCard(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Athlete Details',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  'Update your profile and body metrics anytime',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Name',
                    prefixIcon: Icon(Icons.person_outline, size: 19),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Please enter your name'
                      : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _ageCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Age',
                          hintText: '25',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _heightCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Height (cm)',
                          hintText: '175',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _currentWeightCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Current Weight (kg)',
                          hintText: '74.0',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _targetWeightCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Target Weight (kg)',
                          hintText: '78.0',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _fitnessGoal,
                  dropdownColor: FitColors.surfaceElevated,
                  decoration: const InputDecoration(labelText: 'Fitness Goal'),
                  items: fitnessGoalOptions
                      .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _fitnessGoal = v);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _experienceLevel,
                  dropdownColor: FitColors.surfaceElevated,
                  decoration:
                      const InputDecoration(labelText: 'Experience Level'),
                  items: experienceLevelOptions
                      .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _experienceLevel = v);
                  },
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _saveProfile,
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Save Profile'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Cloud Sync (Supabase) & Auth Section
        _SupabaseAccountCard(store: store),
      ],
    );
  }
}

class _SupabaseAccountCard extends StatelessWidget {
  const _SupabaseAccountCard({required this.store});

  final FitcheckStore store;

  @override
  Widget build(BuildContext context) {
    final isConnected = store.isSupabaseConnected;
    final isAuthed = store.isAuthenticated;

    return FitCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.cloud_sync_outlined, color: FitColors.lime),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Cloud Sync & Authentication (Supabase)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isAuthed
                      ? FitColors.limeTint
                      : FitColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: isAuthed ? FitColors.lime : FitColors.border,
                  ),
                ),
                child: Text(
                  isAuthed
                      ? 'Synced'
                      : (isConnected ? 'Ready to Sign In' : 'Local Mode'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color:
                        isAuthed ? FitColors.lime : FitColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            isAuthed
                ? 'Signed in as ${store.authenticatedEmail ?? 'user'}. Workout history, sets, body weight, and PRs sync automatically.'
                : 'Your workouts are saved locally on this device. Connect a Supabase project anytime to enable cloud authentication and multi-device sync.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (store.syncError != null) ...[
            const SizedBox(height: 8),
            Text(
              'Last sync notice: ${store.syncError}',
              style: const TextStyle(color: FitColors.coral, fontSize: 12),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              OutlinedButton.icon(
                onPressed: () => _showConfigureSupabaseDialog(context, store),
                icon: const Icon(Icons.settings_outlined, size: 18),
                label: Text(
                  isConnected
                      ? 'Update Supabase Keys'
                      : 'Connect Supabase Project',
                ),
              ),
              if (isConnected && !isAuthed)
                FilledButton.icon(
                  onPressed: () => _showAuthDialog(context, store),
                  icon: const Icon(Icons.login_rounded, size: 18),
                  label: const Text('Sign In / Create Account'),
                ),
              if (isAuthed) ...[
                FilledButton.icon(
                  onPressed: store.isSyncing ? null : store.syncFromSupabase,
                  icon: const Icon(Icons.sync_rounded, size: 18),
                  label: Text(store.isSyncing ? 'Syncing...' : 'Sync Now'),
                ),
                OutlinedButton.icon(
                  onPressed: store.signOut,
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: const Text('Sign Out'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showConfigureSupabaseDialog(
    BuildContext context,
    FitcheckStore store,
  ) async {
    final creds = await showDialog<SupabaseCredentials>(
      context: context,
      builder: (ctx) => _SupabaseConfigDialog(
        initialCredentials: store.supabaseCredentials,
      ),
    );

    if (creds != null) {
      final success = await store.configureSupabase(creds);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              success
                  ? 'Supabase connected! You can now sign in.'
                  : 'Could not initialize Supabase. Check URL & Anon Key.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _showAuthDialog(
    BuildContext context,
    FitcheckStore store,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => _SupabaseAuthDialog(store: store),
    );
  }
}

class _SupabaseConfigDialog extends StatefulWidget {
  const _SupabaseConfigDialog({required this.initialCredentials});

  final SupabaseCredentials initialCredentials;

  @override
  State<_SupabaseConfigDialog> createState() => _SupabaseConfigDialogState();
}

class _SupabaseConfigDialogState extends State<_SupabaseConfigDialog> {
  late final TextEditingController _urlCtrl;
  late final TextEditingController _keyCtrl;

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: widget.initialCredentials.url);
    _keyCtrl = TextEditingController(text: widget.initialCredentials.anonKey);
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _keyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: FitColors.surface,
      title: const Text('Connect Supabase Project'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Run supabase/migrations/001_initial_schema.sql in your Supabase SQL Editor, then paste your Project URL and Anon Key below.',
              style: TextStyle(fontSize: 12.5, color: FitColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _urlCtrl,
              decoration: const InputDecoration(
                labelText: 'Supabase Project URL',
                hintText: 'https://xxxx.supabase.co',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _keyCtrl,
              decoration: const InputDecoration(
                labelText: 'Supabase Anon Key',
                hintText: 'eyJhbGciOi...',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            FocusScope.of(context).unfocus();
            Navigator.pop(context);
          },
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            FocusScope.of(context).unfocus();
            Navigator.pop(
              context,
              SupabaseCredentials(
                url: _urlCtrl.text.trim(),
                anonKey: _keyCtrl.text.trim(),
              ),
            );
          },
          child: const Text('Connect'),
        ),
      ],
    );
  }
}

class _SupabaseAuthDialog extends StatefulWidget {
  const _SupabaseAuthDialog({required this.store});

  final FitcheckStore store;

  @override
  State<_SupabaseAuthDialog> createState() => _SupabaseAuthDialogState();
}

class _SupabaseAuthDialogState extends State<_SupabaseAuthDialog> {
  late final TextEditingController _emailCtrl;
  late final TextEditingController _passCtrl;
  late final TextEditingController _nameCtrl;
  bool _isSignUp = false;
  String? _err;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController();
    _passCtrl = TextEditingController();
    _nameCtrl = TextEditingController(text: widget.store.profile.displayName);
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: FitColors.surface,
      title: Text(_isSignUp ? 'Create Account' : 'Sign In'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_isSignUp) ...[
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _passCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Password'),
            ),
            if (_err != null) ...[
              const SizedBox(height: 10),
              Text(
                _err!,
                style: const TextStyle(color: FitColors.coral, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy
              ? null
              : () => setState(() {
                    _isSignUp = !_isSignUp;
                    _err = null;
                  }),
          child: Text(
            _isSignUp
                ? 'Already have an account? Sign In'
                : 'New here? Create Account',
          ),
        ),
        FilledButton(
          onPressed: _busy
              ? null
              : () async {
                  setState(() {
                    _busy = true;
                    _err = null;
                  });
                  final error = _isSignUp
                      ? await widget.store.signUpWithEmail(
                          email: _emailCtrl.text,
                          password: _passCtrl.text,
                          name: _nameCtrl.text,
                        )
                      : await widget.store.signInWithEmail(
                          _emailCtrl.text,
                          _passCtrl.text,
                        );
                  if (!context.mounted) return;
                  if (error == null) {
                    FocusScope.of(context).unfocus();
                    Navigator.pop(context);
                  } else if (mounted) {
                    setState(() {
                      _busy = false;
                      _err = error;
                    });
                  }
                },
          child: Text(_busy ? 'Please wait...' : (_isSignUp ? 'Sign Up' : 'Sign In')),
        ),
      ],
    );
  }
}
