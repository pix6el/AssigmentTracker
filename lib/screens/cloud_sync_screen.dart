import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/cloud_sync_service.dart';

class CloudSyncScreen extends StatefulWidget {
  final int? lastSyncMillis;
  final VoidCallback? onSyncCompleted;
  final bool? isSignedInOverride;
  final String? userEmailOverride;
  final Future<CloudAuthResult> Function(String email, String password)?
      onSignIn;
  final Future<CloudAuthResult> Function(String email, String password)?
      onSignUp;
  final Future<void> Function()? onSignOut;
  final Future<CloudSyncResult> Function()? onSyncNow;

  const CloudSyncScreen({
    super.key,
    this.lastSyncMillis,
    this.onSyncCompleted,
    this.isSignedInOverride,
    this.userEmailOverride,
    this.onSignIn,
    this.onSignUp,
    this.onSignOut,
    this.onSyncNow,
  });

  @override
  State<CloudSyncScreen> createState() => _CloudSyncScreenState();
}

class _CloudSyncScreenState extends State<CloudSyncScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  late bool _signedIn;
  String? _userEmail;
  int? _lastSyncMillis;
  bool _isCreateAccount = false;
  bool _obscurePassword = true;
  bool _isBusy = false;
  String? _infoBanner;
  String? _errorBanner;

  @override
  void initState() {
    super.initState();
    _signedIn =
        widget.isSignedInOverride ?? CloudSyncService.instance.isSignedIn;
    _userEmail =
        widget.userEmailOverride ?? CloudSyncService.instance.currentUserEmail;
    _lastSyncMillis = widget.lastSyncMillis;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<CloudSyncResult> _runSync() {
    final fn = widget.onSyncNow ?? CloudSyncService.instance.syncNow;
    return fn();
  }

  Future<void> _submitAuth() async {
    if (_isBusy || !_formKey.currentState!.validate()) return;

    setState(() {
      _isBusy = true;
      _infoBanner = null;
      _errorBanner = null;
    });

    final email = _emailController.text.trim();
    final password = _passwordController.text;

    final authResult = _isCreateAccount
        ? await (widget.onSignUp ??
            ((e, p) => CloudSyncService.instance.signUp(
                  email: e,
                  password: p,
                )))(email, password)
        : await (widget.onSignIn ??
            ((e, p) => CloudSyncService.instance.signIn(
                  email: e,
                  password: p,
                )))(email, password);

    if (!mounted) return;

    if (!authResult.success) {
      setState(() {
        _isBusy = false;
        _errorBanner = authResult.message ?? 'Authentication failed.';
      });
      return;
    }

    if (authResult.needsEmailConfirmation) {
      setState(() {
        _isBusy = false;
        _isCreateAccount = false;
        _infoBanner = authResult.message ??
            'Account created! Check your email to confirm, then sign in.';
      });
      return;
    }

    final syncResult = await _runSync();
    if (!mounted) return;

    setState(() {
      _signedIn = true;
      _userEmail = widget.userEmailOverride ??
          CloudSyncService.instance.currentUserEmail ??
          email;
      _lastSyncMillis = DateTime.now().millisecondsSinceEpoch;
      _isBusy = false;
    });
    widget.onSyncCompleted?.call();

    if (syncResult.success) {
      _showSnack(
        'Signed in & synced (${syncResult.syncedAssignments} assignment${syncResult.syncedAssignments == 1 ? '' : 's'})',
      );
    } else {
      _showSnack(
        syncResult.message ?? 'Signed in, but initial sync had an issue.',
      );
    }
  }

  Future<void> _handleSyncNow() async {
    if (_isBusy) return;
    setState(() {
      _isBusy = true;
      _errorBanner = null;
    });

    final result = await _runSync();
    if (!mounted) return;

    setState(() {
      _isBusy = false;
      if (result.success) {
        _lastSyncMillis = DateTime.now().millisecondsSinceEpoch;
      }
    });

    if (result.success) {
      widget.onSyncCompleted?.call();
      _showSnack(
        'Synced ${result.syncedAssignments} assignment${result.syncedAssignments == 1 ? '' : 's'} & ${result.syncedTags} subject${result.syncedTags == 1 ? '' : 's'}',
      );
    } else {
      _showSnack(result.message ?? 'Could not sync right now.');
    }
  }

  Future<void> _handleSignOut() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);

    final fn = widget.onSignOut ?? CloudSyncService.instance.signOut;
    await fn();
    if (!mounted) return;

    setState(() {
      _signedIn = false;
      _userEmail = null;
      _lastSyncMillis = null;
      _isBusy = false;
    });
    widget.onSyncCompleted?.call();
    _showSnack('Signed out — local data stays saved on this device.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Cloud Sync (Phone & PC)',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
            children: [
              // ---- Info Header Card ----
              Card(
                margin: EdgeInsets.zero,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(color: colorScheme.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        backgroundColor: colorScheme.primaryContainer,
                        child: Icon(
                          Icons.cloud_sync_outlined,
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Sync Phone & PC Browser',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Keep your assignments, subtasks, subjects, and theme synced in real time between your Android phone and PC browser. Signing in is completely optional.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              if (_signedIn) ...[
                // ---- Connected Account Card ----
                Card(
                  margin: EdgeInsets.zero,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(color: colorScheme.outlineVariant),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor:
                                  Colors.green.withValues(alpha: 0.14),
                              child: Icon(
                                Icons.cloud_done_outlined,
                                color: Colors.green.shade700,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _userEmail?.isNotEmpty == true
                                        ? _userEmail!
                                        : 'Signed-in Account',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _lastSyncMillis != null
                                        ? 'Last synced: ${DateFormat('MMM d, y • h:mm a').format(DateTime.fromMillisecondsSinceEpoch(_lastSyncMillis!))}'
                                        : 'Connected to Supabase Cloud',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.green.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                'Connected',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: Colors.green.shade700,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _isBusy ? null : _handleSyncNow,
                            icon: _isBusy
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.sync_rounded),
                            label: Text(_isBusy ? 'Syncing...' : 'Sync Now'),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _isBusy ? null : _handleSignOut,
                            icon: const Icon(Icons.logout_rounded),
                            label: const Text('Sign Out'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                Card(
                  margin: EdgeInsets.zero,
                  elevation: 0,
                  color: colorScheme.surfaceContainerLow,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(color: colorScheme.outlineVariant),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.computer_outlined,
                              size: 20,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Using on Your PC',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Open the Assignment Tracker Web app in your PC browser and sign in with the same email & password. Any changes you make on Phone or PC will sync automatically.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ] else ...[
                // ---- Sign In / Create Account Form ----
                Card(
                  margin: EdgeInsets.zero,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(color: colorScheme.outlineVariant),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: SegmentedButton<bool>(
                              showSelectedIcon: false,
                              segments: const [
                                ButtonSegment<bool>(
                                  value: false,
                                  label: Text('Sign In'),
                                ),
                                ButtonSegment<bool>(
                                  value: true,
                                  label: Text('Create Account'),
                                ),
                              ],
                              selected: {_isCreateAccount},
                              onSelectionChanged: (sel) {
                                if (sel.isNotEmpty) {
                                  setState(() {
                                    _isCreateAccount = sel.first;
                                    _errorBanner = null;
                                    _infoBanner = null;
                                  });
                                }
                              },
                            ),
                          ),
                          const SizedBox(height: 16),
                          if (_infoBanner != null) ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: colorScheme.primaryContainer
                                    .withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _infoBanner!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onPrimaryContainer,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          if (_errorBanner != null) ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: colorScheme.errorContainer
                                    .withValues(alpha: 0.7),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _errorBanner!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onErrorContainer,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          TextFormField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            decoration: const InputDecoration(
                              labelText: 'Email',
                              prefixIcon: Icon(Icons.email_outlined),
                              border: OutlineInputBorder(),
                            ),
                            validator: (value) {
                              final trimmed = value?.trim() ?? '';
                              if (trimmed.isEmpty || !trimmed.contains('@')) {
                                return 'Enter a valid email address';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            autofillHints: const [AutofillHints.password],
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(Icons.lock_outline),
                              border: const OutlineInputBorder(),
                              suffixIcon: IconButton(
                                tooltip: _obscurePassword
                                    ? 'Show password'
                                    : 'Hide password',
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                            validator: (value) {
                              if ((value ?? '').length < 6) {
                                return 'Password must be at least 6 characters';
                              }
                              return null;
                            },
                            onFieldSubmitted: (_) => _submitAuth(),
                          ),
                          const SizedBox(height: 18),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: _isBusy ? null : _submitAuth,
                              icon: _isBusy
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Icon(
                                      _isCreateAccount
                                          ? Icons.person_add_alt_1_outlined
                                          : Icons.login_rounded,
                                    ),
                              label: Text(
                                _isBusy
                                    ? 'Please wait...'
                                    : (_isCreateAccount
                                        ? 'Create Account'
                                        : 'Sign In & Sync'),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
