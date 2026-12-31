import '../../core/design_system/light.dart';
import '../../core/design_system/scenes.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../config/theme.dart';
import '../../config/app_config.dart';
import '../../models/user_model.dart';
import '../../widgets/notification_icon.dart';
import '../exchange/find_matches_screen.dart';
import '../portfolio/leaderboard_screen.dart';
import '../batch/browse_batches_screen.dart';
import '../learning_request/browse_requests_screen.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Explore skills'),
        actions: const [NotificationIcon()],
        toolbarHeight: 70,
      ),
      body: AmbientLight(
        child: RefreshIndicator(
          onRefresh: () async {
            await authProvider.loadCurrentUser();
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // User Stats Card
                if (user != null) _buildStatsCard(user),
                const SizedBox(height: 24),

                // Quick Actions
                _buildQuickActions(context),
                const SizedBox(height: 24),

                // Popular skills
                _buildSectionHeader(
                  'Popular skills',
                  onViewAll: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const FindMatchesScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                _buildTrendingSkills(),
                const SizedBox(height: 24),

                FilledButton.icon(
                  icon: const Icon(Icons.swap_horiz),
                  label: const Text('Find a skill to teach'),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const BrowseLearningRequestsScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatsCard(UserModel user) {
    return FeaturePanel(
      Scene.awards,
      'Level ${user.level} · ${user.xpPoints} XP',
      '${user.badges.length} badges · ${user.averageRating.toStringAsFixed(1)} rating',
    );
  }

  Widget _buildQuickActions(BuildContext context) {
    void open(Widget child) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => child));
    return StudioGrid([
      (
        'Find Match',
        Icons.people_alt,
        mint,
        () => open(const FindMatchesScreen()),
      ),
      (
        'Leaderboard',
        Icons.emoji_events,
        sun,
        () => open(const LeaderboardScreen()),
      ),
      (
        'Mini Group Activities',
        Icons.groups,
        lilac,
        () => open(const BrowseBatchesScreen()),
      ),
      (
        'Learning Board',
        Icons.forum,
        sky,
        () => open(const BrowseLearningRequestsScreen()),
      ),
    ]);
  }

  Widget _buildSectionHeader(String title, {VoidCallback? onViewAll}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        if (onViewAll != null)
          TextButton(onPressed: onViewAll, child: const Text('View All')),
      ],
    );
  }

  Widget _buildTrendingSkills() {
    final topSkills = AppConfig.popularSkills.take(10).toList();

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: topSkills
          .map(
            (skill) => ActionChip(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => FindMatchesScreen(initialSkill: skill),
                ),
              ),
              label: Text(skill),
              backgroundColor: AppTheme.primaryColor.withOpacity(0.1),
              labelStyle: const TextStyle(
                color: AppTheme.primaryColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          )
          .toList(),
    );
  }
}
