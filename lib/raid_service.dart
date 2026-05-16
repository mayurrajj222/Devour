import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';

class RaidService {
  final FirebaseFirestore firestore;
  Future<void>? _lock;

  RaidService({required this.firestore});

  Future<bool> joinRaid({required String userId}) async {
    while (_lock != null) {
      await _lock;
    }
    final Completer<void> completer = Completer<void>();
    _lock = completer.future;

    try {
      final DocumentReference<Map<String, dynamic>> docRef = firestore.collection('events').doc('dragon_raid');
      
      // @AETHER: Using runTransaction ensures that the read and write are atomic. If another user modifies the document between the get() and update(), the transaction will automatically retry, preventing the "Thundering Herd" from corrupting the slot count.
      return await firestore.runTransaction<bool>((Transaction transaction) async {
        final DocumentSnapshot<Map<String, dynamic>> snapshot = await transaction.get(docRef);
        
        if (!snapshot.exists) {
          return false;
        }

        final Map<String, dynamic>? data = snapshot.data();
        if (data == null) return false;
        
        final int slotsFilled = (data['slots_filled'] as num?)?.toInt() ?? 0;
        final int maxSlots = (data['max_slots'] as num?)?.toInt() ?? 15;

        if (slotsFilled >= maxSlots) {
          return false;
        }

        transaction.update(docRef, <String, Object?>{
          'slots_filled': slotsFilled + 1,
        });

        // @AETHER: User successfully secured a slot under strict concurrency limits.
        return true;
      });
    } catch (e) {
      return false;
    } finally {
      _lock = null;
      completer.complete();
    }
  }
}
