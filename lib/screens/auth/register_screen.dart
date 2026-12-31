import '../../core/design_system/light.dart';
import 'story_header.dart';
import '../../services/supabase_profile.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:email_validator/email_validator.dart';
import '../../providers/auth_provider.dart';
import '../../config/theme.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  int page = 0;
  final learns = <String>[], teaches = <String>[];
  final custom = TextEditingController(), bio = TextEditingController();
  String? warning;
  String generated = '';
  bool submitting = false, created = false;
  List<String> get selected => page == 1 ? learns : teaches;
  void change(int next) {
    FocusScope.of(context).unfocus();
    custom.clear();
    setState(() {
      warning = null;
      page = next;
    });
  }

  void add(String text) {
    final skill = text.trim();
    if (skill.isEmpty) return;
    if (selected.any((s) => s.toLowerCase() == skill.toLowerCase())) {
      custom.clear();
      return;
    }
    if (selected.length >= 3) {
      setState(() => warning = 'Choose up to three skills.');
      return;
    }
    setState(() {
      selected.add(skill);
      custom.clear();
      warning = null;
    });
  }

  void next() {
    if (!_formKey.currentState!.validate()) return;
    if (page == 0 && _usernameController.text.isEmpty) {
      final name = _fullNameController.text.trim().toLowerCase().replaceAll(
        RegExp('[^a-z0-9]+'),
        '_',
      );
      _usernameController.text = name.length > 20
          ? name.substring(0, 20)
          : name;
    }
    if (page == 1 || page == 2) {
      if (custom.text.trim().isNotEmpty) {
        add(custom.text);
        if (custom.text.trim().isNotEmpty) return;
      }
      if (page == 1 && learns.isEmpty) {
        setState(() => warning = 'Pick a skill or add your own.');
        return;
      }
      if (page == 2) {
        final intro =
            'I’m learning ${learns.join(", ")}. ' +
            (teaches.isEmpty
                ? 'I’d love a practice partner.'
                : 'I can help you with ${teaches.join(", ")}.');
        if (bio.text == generated) bio.text = intro;
        generated = intro;
      }
    }
    change(page + 1);
  }

  Widget skills() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        page == 1
            ? 'Choose one to three skills'
            : 'Choose up to three or continue as a learner',
      ),
      Wrap(
        spacing: 8,
        children: [
          for (final skill in {
            ...selected,
            'Python',
            'English',
            'Guitar',
            'Photography',
            'Cooking',
            'Design',
            'Dance',
            'DevOps',
            'Flutter',
          })
            FilterChip(
              label: Text(skill),
              selected: selected.contains(skill),
              onSelected: (v) {
                if (v) {
                  add(skill);
                } else {
                  setState(() {
                    selected.remove(skill);
                    warning = null;
                  });
                }
              },
            ),
        ],
      ),
      TextField(
        controller: custom,
        maxLength: 40,
        onSubmitted: add,
        decoration: InputDecoration(
          labelText: 'Another skill',
          suffixIcon: IconButton(
            tooltip: 'Add skill',
            onPressed: () => add(custom.text),
            icon: const Icon(Icons.add_circle_outline),
          ),
        ),
      ),
    ],
  );
  @override
  void dispose() {
    custom.dispose();
    bio.dispose();
    _fullNameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    if (submitting || !_formKey.currentState!.validate()) return;
    final authProvider = context.read<AuthProvider>();
    setState(() => submitting = true);
    try {
      if (!created) {
        created = await authProvider.signUp(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          fullName: _fullNameController.text.trim(),
          username: _usernameController.text.trim(),
          learns: List.of(learns),
          teaches: List.of(teaches),
          bio: bio.text.trim(),
        );
      }
      if (!mounted) return;
      if (!created) {
        final message = authProvider.error ?? 'Registration failed';
        if (message.toLowerCase().contains('username')) change(3);
        setState(() => warning = message);
        return;
      }
      await SupabaseProfile.resolve(authProvider.currentUser!, save: true);
      if (mounted) Navigator.pushReplacementNamed(context, '/home');
    } catch (_) {
      if (mounted)
        setState(
          () => warning = created
              ? 'Account created. Retry syncing your profile without registering again.'
              : 'Could not register. Please try again.',
        );
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: page == 0 && !submitting,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && page > 0 && !submitting && !created) change(page - 1);
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: page > 0 && !submitting && !created
              ? BackButton(onPressed: () => change(page - 1))
              : null,
          title: const Text('Join XChangeHub'),
        ),
        body: AmbientLight(child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 550),
              child: SingleChildScrollView(
                key: ValueKey(page),
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      StoryHeader(
                        page,
                        _fullNameController.text.trim().split(' ').first,
                        learns.join(', '),
                      ),
                      const SizedBox(height: 20),
                      if (page == 0)
                        TextFormField(
                          controller: _fullNameController,
                          maxLength: 80,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Full Name',
                            hintText: 'Enter your full name',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Full name is required';
                            }
                            if (value.trim().length < 3) {
                              return 'Name must be at least 3 characters';
                            }
                            return null;
                          },
                        ),
                      const SizedBox(height: 16),

                      if (page == 1 || page == 2) skills(),
                      if (page == 3) ...[
                        Text(
                          _fullNameController.text.trim(),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text('Learning · ${learns.join(", ")}'),
                        if (teaches.isNotEmpty)
                          Text('Teaching · ${teaches.join(", ")}'),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: bio,
                          maxLength: 400,
                          minLines: 2,
                          maxLines: 6,
                          decoration: const InputDecoration(
                            labelText: 'Public introduction',
                          ),
                        ),
                        TextFormField(
                          controller: _usernameController,
                          maxLength: 20,
                          decoration: const InputDecoration(
                            labelText: 'Username',
                            hintText: 'Choose a unique username',
                            prefixIcon: Icon(Icons.alternate_email),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Username is required';
                            }
                            if (value.trim().length < 3) {
                              return 'Username must be at least 3 characters';
                            }
                            if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(value)) {
                              return 'Username can only contain letters, numbers, and underscores';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (page == 4 && !created) ...[
                        // Email Field
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Email',
                            hintText: 'Enter your email',
                            prefixIcon: Icon(Icons.email_outlined),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Email is required';
                            }
                            if (!EmailValidator.validate(value)) {
                              return 'Enter a valid email';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),

                        // Password Field
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          decoration: InputDecoration(
                            labelText: 'Password',
                            hintText: 'Create a password',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility
                                    : Icons.visibility_off,
                              ),
                              onPressed: () {
                                setState(() {
                                  _obscurePassword = !_obscurePassword;
                                });
                              },
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Password is required';
                            }
                            if (value.length < 6) {
                              return 'Password must be at least 6 characters';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),

                        // Confirm Password Field
                        TextFormField(
                          controller: _confirmPasswordController,
                          obscureText: _obscureConfirmPassword,
                          decoration: InputDecoration(
                            labelText: 'Confirm Password',
                            hintText: 'Re-enter your password',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscureConfirmPassword
                                    ? Icons.visibility
                                    : Icons.visibility_off,
                              ),
                              onPressed: () {
                                setState(() {
                                  _obscureConfirmPassword =
                                      !_obscureConfirmPassword;
                                });
                              },
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please confirm your password';
                            }
                            if (value != _passwordController.text) {
                              return 'Passwords do not match';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 24),
                      ],
                      if (warning != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            warning!,
                            style: const TextStyle(color: AppTheme.errorColor),
                          ),
                        ),
                      FilledButton(
                        onPressed: submitting
                            ? null
                            : page == 4
                            ? _handleRegister
                            : next,
                        child: Text(
                          submitting
                              ? 'Saving…'
                              : created
                              ? 'Retry profile sync'
                              : [
                                  'Start my story',
                                  'Choose my next step',
                                  'Preview my profile',
                                  'Looks good',
                                  'Create Account',
                                ][page],
                        ),
                      ),
                      if (!submitting)
                        // Login Link
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Already have an account? ',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            TextButton(
                              onPressed: () {
                                Navigator.pushReplacementNamed(
                                  context,
                                  '/login',
                                );
                              },
                              child: const Text(
                                'Sign In',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        )),
      ),
    );
  }
}
