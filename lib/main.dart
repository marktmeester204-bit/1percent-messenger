import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import 'dart:convert';

// ==================== MODELS ====================
class Message {
  final String id;
  final String text;
  final bool isMe;
  final DateTime timestamp;

  Message({
    required this.id,
    required this.text,
    required this.isMe,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'isMe': isMe,
        'timestamp': timestamp.toIso8601String(),
      };

  factory Message.fromJson(Map<String, dynamic> json) => Message(
        id: json['id'] as String,
        text: json['text'] as String,
        isMe: json['isMe'] as bool,
        timestamp: DateTime.parse(json['timestamp'] as String),
      );
}

class Conversation {
  final String id;
  final String name;
  final bool isChannel;
  List<Message> messages;

  Conversation({
    required this.id,
    required this.name,
    required this.isChannel,
    List<Message>? messages,
  }) : messages = messages ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'isChannel': isChannel,
        'messages': messages.map((m) => m.toJson()).toList(),
      };

  factory Conversation.fromJson(Map<String, dynamic> json) {
    return Conversation(
      id: json['id'] as String,
      name: json['name'] as String,
      isChannel: json['isChannel'] as bool,
      messages: (json['messages'] as List<dynamic>?)
              ?.map((e) => Message.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
}

// ==================== CHAT SERVICE ====================
class ChatService {
  static final ChatService _instance = ChatService._internal();
  factory ChatService() => _instance;
  ChatService._internal();

  final Uuid _uuid = const Uuid();
  List<Conversation> _conversations = [];
  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    await _loadFromPrefs();
  }

  Future<void> _loadFromPrefs() async {
    final jsonString = _prefs?.getString('conversations_v1');
    if (jsonString != null && jsonString.isNotEmpty) {
      try {
        final List<dynamic> list = jsonDecode(jsonString);
        _conversations = list
            .map((e) => Conversation.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {
        _conversations = [];
        await _seedDemoData();
      }
    } else {
      await _seedDemoData();
    }
  }

  Future<void> _seedDemoData() async {
    _conversations.clear();

    // Demo direct chat
    final alice = Conversation(id: 'chat_alice', name: 'Alice', isChannel: false);
    alice.messages.addAll([
      Message(
        id: _uuid.v4(),
        text: 'Hoi! Leuk je te ontmoeten in 1% Messenger 👋',
        isMe: false,
        timestamp: DateTime.now().subtract(const Duration(days: 2, hours: 3)),
      ),
      Message(
        id: _uuid.v4(),
        text: 'Hoi Alice! Ja, super app met die 7-dagen kanalen.',
        isMe: true,
        timestamp: DateTime.now().subtract(const Duration(days: 2, hours: 2)),
      ),
    ]);
    _conversations.add(alice);

    // Demo channel with 7-day history
    final community = Conversation(id: 'channel_community', name: '1% Community', isChannel: true);
    community.messages.addAll([
      Message(
        id: _uuid.v4(),
        text: 'Welkom bij het officiële 1% kanaal! Hier geldt een geschiedenis van 7 dagen.',
        isMe: false,
        timestamp: DateTime.now().subtract(const Duration(days: 5)),
      ),
      Message(
        id: _uuid.v4(),
        text: 'Berichten ouder dan 7 dagen worden automatisch verwijderd voor privacy.',
        isMe: false,
        timestamp: DateTime.now().subtract(const Duration(days: 3)),
      ),
    ]);
    _conversations.add(community);

    await _saveToPrefs();
  }

  Future<void> _saveToPrefs() async {
    final jsonList = _conversations.map((c) => c.toJson()).toList();
    await _prefs?.setString('conversations_v1', jsonEncode(jsonList));
  }

  List<Conversation> get allConversations => List.unmodifiable(_conversations);
  List<Conversation> get directChats =>
      _conversations.where((c) => !c.isChannel).toList();
  List<Conversation> get channels =>
      _conversations.where((c) => c.isChannel).toList();

  Future<Conversation> getOrCreateDirectChat(String contactName) async {
    Conversation? existing;
    for (final c in _conversations) {
      if (!c.isChannel && c.name == contactName) {
        existing = c;
        break;
      }
    }

    if (existing == null) {
      existing = Conversation(
        id: 'chat_${_uuid.v4()}',
        name: contactName,
        isChannel: false,
      );
      _conversations.add(existing);
      await _saveToPrefs();
    }
    return existing;
  }

  Future<void> createChannel(String name) async {
    final newChannel = Conversation(
      id: 'channel_${_uuid.v4()}',
      name: name.trim(),
      isChannel: true,
    );
    _conversations.add(newChannel);
    await _saveToPrefs();
  }

  Future<void> addMessage(String convId, String text, bool isMe) async {
    final convIndex = _conversations.indexWhere((c) => c.id == convId);
    if (convIndex == -1) return;

    final conv = _conversations[convIndex];
    final newMsg = Message(
      id: _uuid.v4(),
      text: text.trim(),
      isMe: isMe,
      timestamp: DateTime.now(),
    );
    conv.messages.add(newMsg);

    if (conv.isChannel) {
      _pruneOldMessages(conv);
    }

    await _saveToPrefs();
  }

  void _pruneOldMessages(Conversation conv) {
    final cutoff = DateTime.now().subtract(const Duration(days: 7));
    conv.messages.removeWhere((msg) => msg.timestamp.isBefore(cutoff));
  }

  Future<void> pruneAllChannels() async {
    bool changed = false;
    for (final conv in _conversations.where((c) => c.isChannel)) {
      final before = conv.messages.length;
      _pruneOldMessages(conv);
      if (conv.messages.length != before) changed = true;
    }
    if (changed) {
      await _saveToPrefs();
    }
  }

  Future<void> clearAllData() async {
    _conversations.clear();
    await _prefs?.remove('conversations_v1');
    await _seedDemoData();
  }
}

// ==================== MAIN APP ====================
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ChatService().init();
  await ChatService().pruneAllChannels();
  runApp(const OnePercentMessengerApp());
}

class OnePercentMessengerApp extends StatelessWidget {
  const OnePercentMessengerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '1% Messenger',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1565C0),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          elevation: 0,
        ),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1565C0),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

// ==================== HOME SCREEN ====================
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  final ChatService _service = ChatService();

  final List<String> _demoContacts = [
    'Alice',
    'Bob',
    'Charlie',
    'Dana',
    'Erik',
    'Fiona',
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  Future<void> _startNewChat() async {
    final selectedContact = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nieuw gesprek starten'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: _demoContacts.length,
            itemBuilder: (context, index) {
              final contact = _demoContacts[index];
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: Colors.blue.shade100,
                  child: Text(contact[0]),
                ),
                title: Text(contact),
                onTap: () => Navigator.pop(context, contact),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuleren'),
          ),
        ],
      ),
    );

    if (selectedContact != null) {
      final conv = await _service.getOrCreateDirectChat(selectedContact);
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ChatScreen(conversation: conv),
          ),
        ).then((_) => setState(() {}));
      }
    }
  }

  Future<void> _createNewChannel() async {
    final nameController = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nieuw kanaal maken'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Dit kanaal heeft een geschiedenis van 7 dagen. '
              'Berichten ouder dan 7 dagen worden automatisch verwijderd.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'Kanaalnaam',
                hintText: 'bijv. 1% Community Updates',
                border: OutlineInputBorder(),
              ),
              autofocus: true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuleren'),
          ),
          FilledButton(
            onPressed: () {
              if (nameController.text.trim().isNotEmpty) {
                Navigator.pop(context, true);
              }
            },
            child: const Text('Maak kanaal'),
          ),
        ],
      ),
    );

    if (result == true && nameController.text.trim().isNotEmpty) {
      await _service.createChannel(nameController.text.trim());
      setState(() {});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kanaal succesvol aangemaakt!')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final directChats = _service.directChats;
    final channels = _service.channels;

    return Scaffold(
      appBar: AppBar(
        title: const Text('1% Messenger'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          // === TAB 1: BERICHTEN ===
          _buildChatsTab(directChats),
          // === TAB 2: KANALEN ===
          _buildChannelsTab(channels),
          // === TAB 3: INSTELLINGEN ===
          _buildSettingsTab(),
        ],
      ),
      floatingActionButton: _selectedIndex == 0
          ? FloatingActionButton.extended(
              onPressed: _startNewChat,
              icon: const Icon(Icons.chat),
              label: const Text('Nieuw gesprek'),
            )
          : _selectedIndex == 1
              ? FloatingActionButton.extended(
                  onPressed: _createNewChannel,
                  icon: const Icon(Icons.campaign),
                  label: const Text('Nieuw kanaal'),
                )
              : null,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.chat_bubble_outline),
            activeIcon: Icon(Icons.chat_bubble),
            label: 'Berichten',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.campaign_outlined),
            activeIcon: Icon(Icons.campaign),
            label: 'Kanalen',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings_outlined),
            activeIcon: Icon(Icons.settings),
            label: 'Instellingen',
          ),
        ],
      ),
    );
  }

  Widget _buildChatsTab(List<Conversation> chats) {
    if (chats.isEmpty) {
      return const Center(
        child: Text('Geen gesprekken.\nStart een nieuw gesprek!', textAlign: TextAlign.center),
      );
    }
    return ListView.separated(
      itemCount: chats.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final conv = chats[index];
        final lastMsg = conv.messages.isNotEmpty ? conv.messages.last : null;
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: Colors.blue.shade100,
            child: Text(conv.name[0]),
          ),
          title: Text(conv.name, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(
            lastMsg != null ? lastMsg.text : 'Geen berichten',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: lastMsg != null
              ? Text(
                  DateFormat('HH:mm').format(lastMsg.timestamp),
                  style: Theme.of(context).textTheme.bodySmall,
                )
              : null,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => ChatScreen(conversation: conv)),
            ).then((_) => setState(() {}));
          },
        );
      },
    );
  }

  Widget _buildChannelsTab(List<Conversation> channels) {
    if (channels.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.campaign, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            const Text('Nog geen kanalen', style: TextStyle(fontSize: 18)),
            const SizedBox(height: 8),
            const Text(
              'Maak een kanaal aan met 7-dagen geschiedenis\nvoor tijdelijke, privacy-vriendelijke chats.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      );
    }
    return ListView.separated(
      itemCount: channels.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final conv = channels[index];
        final lastMsg = conv.messages.isNotEmpty ? conv.messages.last : null;
        return ListTile(
          leading: const CircleAvatar(
            backgroundColor: Color(0xFF1565C0),
            child: Icon(Icons.campaign, color: Colors.white),
          ),
          title: Text(conv.name, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (lastMsg != null)
                Text(
                  lastMsg.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              const SizedBox(height: 2),
              const Text(
                '7 dagen geschiedenis',
                style: TextStyle(fontSize: 11, color: Colors.blue, fontStyle: FontStyle.italic),
              ),
            ],
          ),
          trailing: lastMsg != null
              ? Text(
                  DateFormat('HH:mm').format(lastMsg.timestamp),
                  style: Theme.of(context).textTheme.bodySmall,
                )
              : null,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => ChatScreen(conversation: conv)),
            ).then((_) => setState(() {}));
          },
        );
      },
    );
  }

  Widget _buildSettingsTab() {
    return ListView(
      children: [
        const SizedBox(height: 20),
        Center(
          child: Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              color: const Color(0xFF1565C0),
              borderRadius: BorderRadius.circular(30),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(
              Icons.chat_bubble_rounded,
              size: 70,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Center(
          child: Text(
            '1% Messenger',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
        ),
        const Center(
          child: Text('v1.0.0  •  Molly Messenger Fork', style: TextStyle(color: Colors.grey)),
        ),
        const SizedBox(height: 30),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Privacy & Functies',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.lock_outline),
          title: const Text('Volledig lokaal opgeslagen'),
          subtitle: const Text('Geen servers, geen tracking, geen data mining'),
        ),
        ListTile(
          leading: const Icon(Icons.history),
          title: const Text('7-dagen kanaalgeschiedenis'),
          subtitle: const Text('Automatisch verwijderen van berichten ouder dan 7 dagen in kanalen'),
        ),
        ListTile(
          leading: const Icon(Icons.security),
          title: const Text('Gebaseerd op Molly Messenger'),
          subtitle: const Text('Privacy-first & hardened principes'),
        ),
        const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: FilledButton.icon(
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Alle data wissen?'),
                  content: const Text('Dit verwijdert alle gesprekken en kanalen. Onomkeerbaar.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuleren')),
                    FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Wissen')),
                  ],
                ),
              );
              if (confirm == true) {
                await _service.clearAllData();
                setState(() {});
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Alle data gewist en demo hersteld.')),
                  );
                }
              }
            },
            icon: const Icon(Icons.delete_forever),
            label: const Text('Wis alle lokale data'),
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: OutlinedButton.icon(
            onPressed: () {
              // Demo time travel to test 7-day prune
              showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Demo: Tijd simuleren'),
                  content: const Text(
                    'Dit verschuift alle kanaalberichten 8 dagen terug in de tijd zodat je de 7-dagen prune kunt testen.',
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuleren')),
                    FilledButton(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await _simulateTimeTravel();
                        setState(() {});
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Tijd gesimuleerd. Kanalen zijn bijgewerkt.')),
                          );
                        }
                      },
                      child: const Text('Simuleer 8 dagen later'),
                    ),
                  ],
                ),
              );
            },
            icon: const Icon(Icons.access_time),
            label: const Text('Demo: Simuleer 8 dagen later (test prune)'),
          ),
        ),
        const SizedBox(height: 40),
        const Center(
          child: Text(
            '© 2026 • 1% Messenger • Open source fork',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ),
      ],
    );
  }

  Future<void> _simulateTimeTravel() async {
    // Shift all channel messages 8 days back
    for (final conv in _service.allConversations.where((c) => c.isChannel)) {
      for (final msg in conv.messages) {
        // Hack: create new message with shifted time (since immutable)
        final shifted = Message(
          id: msg.id,
          text: msg.text,
          isMe: msg.isMe,
          timestamp: msg.timestamp.subtract(const Duration(days: 8)),
        );
        final idx = conv.messages.indexOf(msg);
        conv.messages[idx] = shifted;
      }
    }
    await _service.pruneAllChannels();
  }
}

// ==================== CHAT SCREEN ====================
class ChatScreen extends StatefulWidget {
  final Conversation conversation;

  const ChatScreen({super.key, required this.conversation});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late Conversation _conv;
  final ChatService _service = ChatService();

  @override
  void initState() {
    super.initState();
    _conv = widget.conversation;
    if (_conv.isChannel) {
      _service.pruneAllChannels(); // ensure clean
    }
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    await _service.addMessage(_conv.id, text, true);
    _messageController.clear();

    // Refresh local reference
    final updated = _service.allConversations.firstWhere((c) => c.id == _conv.id);
    setState(() {
      _conv = updated;
    });

    // Scroll to bottom
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isChannel = _conv.isChannel;
    final messages = List<Message>.from(_conv.messages)
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp)); // newest first for reverse list

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_conv.name),
            if (isChannel)
              const Text(
                '7-dagen geschiedenis',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.normal),
              ),
          ],
        ),
        actions: [
          if (isChannel)
            IconButton(
              icon: const Icon(Icons.info_outline),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('Over dit kanaal'),
                    content: const Text(
                      'Dit is een 1% kanaal met automatische 7-dagen geschiedenis. '
                      'Berichten die ouder zijn dan 7 dagen worden automatisch verwijderd '
                      'voor maximale privacy. Er is geen server-side opslag.',
                    ),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Begrepen')),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
      body: Column(
        children: [
          if (isChannel)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              color: Colors.blue.shade50,
              child: const Row(
                children: [
                  Icon(Icons.history, size: 18, color: Color(0xFF1565C0)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Berichten ouder dan 7 dagen worden automatisch verwijderd. Privacy first.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF1565C0)),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: messages.isEmpty
                ? Center(
                    child: Text(
                      isChannel
                          ? 'Nog geen berichten in dit kanaal.\nStuur de eerste!'
                          : 'Nog geen berichten.\nStuur een bericht om te beginnen.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    reverse: true,
                    padding: const EdgeInsets.all(12),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final msg = messages[index];
                      return _MessageBubble(message: msg);
                    },
                  ),
          ),
          _buildMessageInput(),
        ],
      ),
    );
  }

  Widget _buildMessageInput() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _messageController,
                decoration: InputDecoration(
                  hintText: 'Typ een bericht...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: Colors.grey.shade100,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                ),
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendMessage(),
              ),
            ),
            const SizedBox(width: 8),
            CircleAvatar(
              backgroundColor: const Color(0xFF1565C0),
              child: IconButton(
                icon: const Icon(Icons.send, color: Colors.white),
                onPressed: _sendMessage,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final Message message;

  const _MessageBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final isMe = message.isMe;
    final time = DateFormat('HH:mm').format(message.timestamp);

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        decoration: BoxDecoration(
          color: isMe ? const Color(0xFF1565C0) : Colors.grey.shade200,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isMe ? 18 : 4),
            bottomRight: Radius.circular(isMe ? 4 : 18),
          ),
        ),
        child: Column(
          crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(
              message.text,
              style: TextStyle(
                color: isMe ? Colors.white : Colors.black87,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              time,
              style: TextStyle(
                color: isMe ? Colors.white70 : Colors.black45,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
