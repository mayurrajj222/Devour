import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'raid_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  
  // @AETHER: Using FakeFirebaseFirestore so the app can be run and evaluated locally without requiring Firebase project configuration.
  final FakeFirebaseFirestore firestore = FakeFirebaseFirestore();
  
  // Initialize the raid data
  firestore.collection('events').doc('dragon_raid').set(<String, dynamic>{
    'slots_filled': 0,
    'max_slots': 15,
  });

  runApp(AetherApp(firestore: firestore));
}

class AetherApp extends StatelessWidget {
  final FirebaseFirestore firestore;

  const AetherApp({super.key, required this.firestore});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Project Aether',
      theme: ThemeData.dark().copyWith(
        primaryColor: Colors.deepPurple,
        scaffoldBackgroundColor: const Color(0xFF121212),
      ),
      home: AetherScreen(firestore: firestore),
    );
  }
}

class AetherScreen extends StatefulWidget {
  final FirebaseFirestore firestore;

  const AetherScreen({super.key, required this.firestore});

  @override
  State<AetherScreen> createState() => _AetherScreenState();
}

class _AetherScreenState extends State<AetherScreen> {
  late final RaidService _raidService;
  
  // @AETHER: ValueNotifier ensures only the timer text widget rebuilds every 100ms, saving massive UI overhead compared to setState.
  final ValueNotifier<int> _pulseNotifier = ValueNotifier<int>(10000); 
  Timer? _pulseTimer;

  final TextEditingController _chatController = TextEditingController();
  final String _userId = 'user_${DateTime.now().millisecondsSinceEpoch}';

  int _slotsFilled = 0;
  bool _joined = false;
  String? _joinMessage;

  @override
  void initState() {
    super.initState();
    _raidService = RaidService(firestore: widget.firestore);

    _pulseTimer = Timer.periodic(const Duration(milliseconds: 100), (Timer timer) {
      if (_pulseNotifier.value > 0) {
        _pulseNotifier.value -= 100;
      }
    });

    widget.firestore.collection('events').doc('dragon_raid').snapshots().listen((DocumentSnapshot<Map<String, dynamic>> snapshot) {
      if (snapshot.exists && mounted) {
        final Map<String, dynamic>? data = snapshot.data();
        if (data != null) {
          setState(() {
            _slotsFilled = (data['slots_filled'] as num?)?.toInt() ?? 0;
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _pulseTimer?.cancel();
    _pulseNotifier.dispose();
    _chatController.dispose();
    super.dispose();
  }

  Future<void> _handleJoinRaid() async {
    final bool success = await _raidService.joinRaid(userId: _userId);
    if (!mounted) return;
    
    setState(() {
      _joined = success;
      _joinMessage = success ? 'You successfully joined the raid!' : 'Raid is full or failed to join.';
    });
  }

  Future<void> _sendMessage() async {
    final String text = _chatController.text.trim();
    if (text.isEmpty) return;

    await widget.firestore.collection('chat').add(<String, dynamic>{
      'userId': _userId,
      'text': text,
      'timestamp': FieldValue.serverTimestamp(),
    });

    _chatController.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Aether: World Boss Event'),
        backgroundColor: Colors.deepPurple,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // The Global Pulse
            Card(
              color: Colors.black87,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: <Widget>[
                    const Text('WORLD BOSS SPAWNS IN:', style: TextStyle(fontSize: 18, color: Colors.white70)),
                    const SizedBox(height: 8),
                    ValueListenableBuilder<int>(
                      valueListenable: _pulseNotifier,
                      builder: (BuildContext context, int value, Widget? child) {
                        final double seconds = value / 1000.0;
                        return Text(
                          '${seconds.toStringAsFixed(1)}s',
                          style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: Colors.redAccent),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // The Geo-Raid
            Card(
              color: Colors.black87,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: <Widget>[
                    const Text('GEO-RAID: DRAGON\'S LAIR', style: TextStyle(fontSize: 18, color: Colors.white70)),
                    const SizedBox(height: 8),
                    Text('Slots Filled: $_slotsFilled / 15', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: (_joined || _slotsFilled >= 15) ? null : _handleJoinRaid,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.deepPurpleAccent,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: Text(_joined ? 'JOINED' : 'JOIN RAID', style: const TextStyle(fontSize: 18)),
                    ),
                    if (_joinMessage != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        _joinMessage!,
                        style: TextStyle(color: _joined ? Colors.greenAccent : Colors.redAccent, fontWeight: FontWeight.bold),
                      ),
                    ]
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // The Engagement Chat
            const Text('Engagement Chat', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white24),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  // @AETHER: Using limit(50) prevents the UI from trying to load thousands of chat messages.
                  stream: widget.firestore
                      .collection('chat')
                      .orderBy('timestamp', descending: true)
                      .limit(50)
                      .snapshots(),
                  builder: (BuildContext context, AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>> snapshot) {
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs = snapshot.data!.docs;
                    return ListView.builder(
                      reverse: true,
                      itemCount: docs.length,
                      itemBuilder: (BuildContext context, int index) {
                        final Map<String, dynamic> msg = docs[index].data();
                        return ListTile(
                          title: Text(msg['userId'] as String? ?? 'Unknown', style: const TextStyle(fontSize: 12, color: Colors.white54)),
                          subtitle: Text(msg['text'] as String? ?? '', style: const TextStyle(fontSize: 16)),
                        );
                      },
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _chatController,
                    decoration: const InputDecoration(
                      hintText: 'Type a message...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.send, color: Colors.deepPurpleAccent),
                  onPressed: _sendMessage,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
