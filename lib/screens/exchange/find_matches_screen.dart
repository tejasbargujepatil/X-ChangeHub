import '../../core/design_system/light.dart';
import '../../core/design_system/scenes.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/user_model.dart';
import '../../services/user_service.dart';
import '../../services/skill_exchange_service.dart';
import '../../providers/auth_provider.dart';
import '../../config/app_config.dart';
import '../../config/theme.dart';
import '../../widgets/exchange_dialogs.dart';

List<String> mutualSkills(UserModel me, UserModel peer) {
  final wants = peer.skillsToLearn.map((s) => s.trim().toLowerCase()).toSet();
  final shared = <String, String>{};
  for (final skill in me.skillsToTeach) {
    final key = skill.trim().toLowerCase();
    if (key.isNotEmpty && wants.contains(key))
      shared.putIfAbsent(key, () => skill.trim());
  }
  return shared.values.toList();
}

List<UserModel> rankPeers(UserModel me, List<UserModel> peers) {
  final seen = <String>{me.uid, ''};
  final ranks = [
    for (final (index, peer) in peers.indexed)
      if (seen.add(peer.uid))
        (
          peer: peer,
          score: mutualSkills(me, peer).length,
          interests: mutualSkills(peer, me).length,
          experience: peer.completedExchanges.clamp(0, 10),
          index: index,
        ),
  ];
  ranks.sort((a, b) {
    final comparisons = [
      b.score.compareTo(a.score),
      b.interests.compareTo(a.interests),
      b.experience.compareTo(a.experience),
      b.peer.lastActive.compareTo(a.peer.lastActive),
    ];
    return comparisons.firstWhere(
      (n) => n != 0,
      orElse: () => a.index.compareTo(b.index),
    );
  });
  return ranks.map((item) => item.peer).toList();
}

class FindMatchesScreen extends StatefulWidget {
  final String? initialSkill;
  final Future<List<UserModel>> Function(String)? search;
  final Future<PeerPage> Function(String, String?)? fetchPage;
  final ValueChanged<UserModel>? onRequest;
  const FindMatchesScreen({
    super.key,
    this.initialSkill,
    this.search,
    this.fetchPage,
    this.onRequest,
  });

  @override
  State<FindMatchesScreen> createState() => _FindMatchesScreenState();
}

class _FindMatchesScreenState extends State<FindMatchesScreen> {
  late String? _selectedSkill = widget.initialSkill;
  List<UserModel> _matches = [];
  bool searched = false;
  bool _isLoading = false;

  String? cursor;
  final cache = <String, ({DateTime time, PeerPage page})>{};
  String? owner;

  Future<void> _searchMatches({bool more = false, bool refresh = false}) async {
    if (_isLoading) return;
    if (_selectedSkill == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final skill = _selectedSkill!;
      final me = context.read<AuthProvider?>()?.currentUser;
      final saved = cache[skill];
      final PeerPage page;
      if (!more &&
          !refresh &&
          saved != null &&
          DateTime.now().difference(saved.time) < const Duration(seconds: 60)) {
        page = saved.page;
      } else {
        page = widget.search != null
            ? (users: await widget.search!(skill), next: null)
            : await (widget.fetchPage ?? UserService().peerPage)(
                skill,
                more ? cursor : null,
              );
      }
      if (!mounted ||
          context.read<AuthProvider?>()?.currentUser?.uid != me?.uid) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }
      if (!more) {
        if (cache.length >= 6) cache.remove(cache.keys.first);
        cache[skill] = (time: DateTime.now(), page: page);
      }
      final users = [if (more) ..._matches, ...page.users];
      setState(() {
        cursor = page.next;
        searched = true;
        _matches = me == null
            ? {for (final u in users) u.uid: u}.values.toList()
            : rankPeers(me, users);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not find partners. Please retry.'),
          ),
        );
      }
    }
  }

  Future<void> _requestExchange(UserModel teacher) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final currentUser = authProvider.currentUser;

    if (currentUser == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please login first')));
      return;
    }

    // For first 3 exchanges, skills to teach is not required
    // After 3 exchanges, user must have skills to teach
    if (currentUser.completedExchanges >= 3 &&
        currentUser.skillsToTeach.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Please add skills you can teach in your profile. All free exchanges used (${currentUser.completedExchanges}/3)!',
          ),
        ),
      );
      return;
    }

    // Show request dialog
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => RequestExchangeDialog(
        teacher: teacher,
        skillRequested: _selectedSkill!,
        mySkills: currentUser.skillsToTeach,
        completedExchanges: currentUser.completedExchanges,
      ),
    );

    if (result == null) return;

    // Create exchange request
    try {
      final exchangeService = SkillExchangeService();
      final skillOffered = result['skillOffered'];

      await exchangeService.createExchangeRequest(
        teacherId: teacher.uid,
        skillOffered:
            skillOffered ??
            'Free Exchange', // Use placeholder for free exchanges
        skillRequested: _selectedSkill!,
        message: result['message'].isEmpty ? null : result['message'],
      );

      if (!mounted) return;

      // Calculate remaining free exchanges
      final remainingAfter = 3 - currentUser.completedExchanges - 1;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            skillOffered == null
                ? 'Free exchange request sent! You have $remainingAfter free ${remainingAfter == 1 ? "exchange" : "exchanges"} left after this.'
                : 'Exchange request sent to ${teacher.fullName}!',
          ),
          backgroundColor: AppTheme.successColor,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to send request: $e'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<AuthProvider?>()?.currentUser;
    if (owner != me?.uid) {
      owner = me?.uid;
      cache.clear();
      _matches = [];
      cursor = null;
      searched = false;
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Find Learning Partners'),
        actions: [
          if (searched)
            IconButton(
              tooltip: 'Refresh partners',
              onPressed: _isLoading
                  ? null
                  : () => _searchMatches(refresh: true),
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body: AmbientLight(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'What do you want to learn?',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _selectedSkill,
                decoration: const InputDecoration(
                  labelText: 'Select a skill',
                  prefixIcon: Icon(Icons.school),
                ),
                items:
                    {
                      if (widget.initialSkill != null) widget.initialSkill!,
                      ...?(me?.skillsToLearn),
                      ...AppConfig.popularSkills,
                    }.map((skill) {
                      return DropdownMenuItem(value: skill, child: Text(skill));
                    }).toList(),
                onChanged: _isLoading
                    ? null
                    : (value) {
                        setState(() {
                          searched = false;
                          cursor = null;
                          _matches = [];
                          _selectedSkill = value;
                        });
                      },
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _isLoading || _selectedSkill == null
                    ? null
                    : _searchMatches,
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Find Matches'),
              ),
              const SizedBox(height: 24),
              Expanded(
                child: _matches.isEmpty && cursor == null
                    ? SingleChildScrollView(
                        child: FeaturePanel(
                          Scene.peers,
                          searched ? 'No matches yet' : 'Meet a peer',
                          searched
                              ? 'Try another skill or post on the Learning Board.'
                              : 'Choose a skill above to find someone who can teach it.',
                        ),
                      )
                    : ListView.builder(
                        itemCount: _matches.length + (cursor == null ? 0 : 1),
                        itemBuilder: (context, index) {
                          if (index == _matches.length)
                            return OutlinedButton(
                              onPressed: _isLoading
                                  ? null
                                  : () => _searchMatches(more: true),
                              child: const Text('Show more partners'),
                            );
                          final user = _matches[index];
                          final shared = me == null
                              ? <String>[]
                              : mutualSkills(me, user);
                          return Card(
                            color: [mint, sky, lilac, peach][index % 4],
                            margin: const EdgeInsets.only(bottom: 12),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundImage: user.profileImageUrl != null
                                    ? NetworkImage(user.profileImageUrl!)
                                    : null,
                                child: user.profileImageUrl == null
                                    ? Text(
                                        user.fullName.isEmpty
                                            ? '?'
                                            : user.fullName.characters.first,
                                      )
                                    : null,
                              ),
                              title: Text(user.fullName),
                              subtitle: Text(
                                shared.isNotEmpty
                                    ? 'You can teach ${shared.take(2).join(', ')} in return'
                                    : '⭐ ${user.averageRating.toStringAsFixed(1)} • Level ${user.level}',
                              ),
                              trailing: ElevatedButton(
                                onPressed: () async {
                                  if (widget.onRequest != null) {
                                    widget.onRequest!(user);
                                  } else {
                                    await _requestExchange(user);
                                  }
                                },
                                child: const Text('Connect'),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
