# Project Aether: Nervous System

## The Firebase Bill (Cost & Sharding)

To avoid a massive 'Read' cost bill when 10,000 players are chatting simultaneously, I would avoid attaching global `snapshots()` listeners to an unbounded Firestore collection. Instead, I would shard the chat into localized geo-channels (e.g., max 100 players per room) and apply strict `limit(50)` queries to cap document reads per update. However, for a truly high-frequency "Global Chat" at 10,000 CCU, I would bypass Firestore entirely and use Firebase Realtime Database (which bills on bandwidth rather than per-document reads) or an ephemeral WebSocket/PubSub layer, only persisting necessary logs to Firestore in batches.


# Devour
