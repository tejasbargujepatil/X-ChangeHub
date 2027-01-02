import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_model.dart';
import '../models/portfolio_item_model.dart';

typedef PeerPage = ({List<UserModel> users, String? next});

class UserService {
  Future<PeerPage> peerPage(String skill, String? after) async {
    const size = 15;
    var query = _firestore.collection('users')
        .where('skillsToTeach', arrayContains: skill)
        .orderBy(FieldPath.documentId);
    if (after != null) query = query.startAfter([after]);
    final docs = (await query.limit(size+1).get()).docs;
    return (users: [for(final d in docs.take(size)) UserModel.fromMap({...d.data(),'uid':d.id})],
      next: docs.length > size ? docs[size-1].id : null);
  }

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Get user by ID
  Future<UserModel?> getUserById(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      if (doc.exists) {
        return UserModel.fromMap(doc.data()!);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get user: $e');
    }
  }

  // Get current user data
  Future<UserModel?> getCurrentUser() async {
    try {
      final uid = _auth.currentUser?.uid;
      if (uid == null) return null;
      final user = await getUserById(uid);
      return user?.copyWith(email: _auth.currentUser?.email ?? '');
    } catch (e) {
      throw Exception('Failed to get current user: $e');
    }
  }

  // Update user profile
  Future<void> updateUserProfile(UserModel user) async {
    try {
      await _firestore.collection('users').doc(user.uid).update(user.toMap()..remove('email'));
    } catch (e) {
      throw Exception('Failed to update profile: $e');
    }
  }

  // Update skills to teach
  Future<void> updateSkillsToTeach(List<String> skills) async {
    try {
      final uid = _auth.currentUser?.uid;
      if (uid == null) throw Exception('Not authenticated');

      await _firestore.collection('users').doc(uid).update({
        'skillsToTeach': skills,
      });
    } catch (e) {
      throw Exception('Failed to update skills: $e');
    }
  }

  // Update skills to learn
  Future<void> updateSkillsToLearn(List<String> skills) async {
    try {
      final uid = _auth.currentUser?.uid;
      if (uid == null) throw Exception('Not authenticated');

      await _firestore.collection('users').doc(uid).update({
        'skillsToLearn': skills,
      });
    } catch (e) {
      throw Exception('Failed to update skills: $e');
    }
  }

  // Search users by skills
  Future<List<UserModel>> searchUsersBySkill(String skill) async {
    try {
      final query = await _firestore
          .collection('users')
          .where('skillsToTeach', arrayContains: skill)
          .limit(50)
          .get();

      return query.docs.map((doc) => UserModel.fromMap(doc.data())).toList();
    } catch (e) {
      throw Exception('Failed to search users: $e');
    }
  }

  // Get leaderboard (top users by XP)
  Future<List<UserModel>> getLeaderboard({int limit = 100}) async {
    try {
      final query = await _firestore
          .collection('users')
          .orderBy('xpPoints', descending: true)
          .limit(limit)
          .get();

      return query.docs.map((doc) => UserModel.fromMap(doc.data())).toList();
    } catch (e) {
      throw Exception('Failed to get leaderboard: $e');
    }
  }

  // Get user's portfolio items
  Future<List<PortfolioItemModel>> getUserPortfolio(String uid) async {
    try {
      final query = await _firestore
          .collection('portfolio')
          .where('userId', isEqualTo: uid)
          .orderBy('completedAt', descending: true)
          .get();

      return query.docs.map((doc) => PortfolioItemModel.fromMap(doc.data())).toList();
    } catch (e) {
      throw Exception('Failed to get portfolio: $e');
    }
  }
}
