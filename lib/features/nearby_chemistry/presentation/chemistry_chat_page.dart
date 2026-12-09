import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/nearby_chemistry_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';
import '../../../core/widgets/venn_avatar.dart';
import 'chemistry_tools_sheet.dart';

class ChemistryChatPage extends StatefulWidget {
  final String chatId;
  final String otherUid;

  const ChemistryChatPage({
    super.key,
    required this.chatId,
    required this.otherUid,
  });

  @override
  State<ChemistryChatPage> createState() => _ChemistryChatPageState();
}

class _ChemistryChatPageState extends State<ChemistryChatPage> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final _myUid = FirebaseAuth.instance.currentUser?.uid ?? '';
  Map<String, dynamic>? _otherProfile;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(widget.otherUid)
        .get();
    if (mounted && doc.exists) {
      setState(() => _otherProfile = doc.data());
    }
  }

  Future<void> _send([String? text]) async {
    final msg = (text ?? _messageController.text).trim();
    if (msg.isEmpty) return;

    _messageController.clear();

    await FirebaseFirestore.instance
        .collection('chemistry_chats')
        .doc(widget.chatId)
        .collection('messages')
        .add({
      'senderId': _myUid,
      'text': msg,
      'createdAt': FieldValue.serverTimestamp(),
      'type': 'text',
    });

    await FirebaseFirestore.instance
        .collection('chemistry_chats')
        .doc(widget.chatId)
        .update({
      'lastMessage': msg,
      'lastMessageAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final name = _otherProfile?['name'] ?? widget.otherUid;
    final photoUrl = _otherProfile?['photoUrl'] as String? ?? '';

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.fromLTRB(8, 12, 16, 12),
              decoration: BoxDecoration(
                color: VennColors.surface,
                border: Border(
                  bottom: BorderSide(color: VennColors.border, width: 0.5),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.arrow_back_ios_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [VennColors.greenDeep, VennColors.green],
                      ),
                    ),
                    child: VennAvatar(
                      name: name,
                      photoUrl: photoUrl.isNotEmpty ? photoUrl : null,
                      size: 40,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Text(
                        '✨ Venn Nearby match',
                        style: TextStyle(
                          color: VennColors.green,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: () {
                      ChemistryToolsSheet.show(
                        context,
                        chemService: NearbyChemistryService(),
                        onSendMessage: _send,
                        otherName: name,
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: VennColors.green.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: VennColors.green.withOpacity(0.3),
                        ),
                      ),
                      child: const Text('🎮',
                          style: TextStyle(fontSize: 16)),
                    ),
                  ),
                ],
              ),
            ),

            // Messages
            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collection('chemistry_chats')
                    .doc(widget.chatId)
                    .collection('messages')
                    .orderBy('createdAt')
                    .snapshots(),
                builder: (context, snap) {
                  final messages = snap.data?.docs ?? [];

                  if (messages.isEmpty) {
                    return _ChatEmpty(name: name);
                  }

                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (_scrollController.hasClients) {
                      _scrollController.animateTo(
                        _scrollController.position.maxScrollExtent,
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOut,
                      );
                    }
                  });

                  return ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final data = messages[index].data();
                      final isMe = data['senderId'] == _myUid;
                      final text = data['text'] as String? ?? '';
                      final type = data['type'] as String? ?? 'text';

                      return _MessageBubble(
                        text: text,
                        isMe: isMe,
                        type: type,
                      );
                    },
                  );
                },
              ),
            ),

            // Input
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              decoration: BoxDecoration(
                color: VennColors.surface,
                border: Border(
                  top: BorderSide(color: VennColors.border, width: 0.5),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: VennColors.surfaceUp,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: VennColors.border),
                      ),
                      child: Row(
                        children: [
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextField(
                              controller: _messageController,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                              ),
                              decoration: const InputDecoration(
                                hintText: 'Say something...',
                                hintStyle: TextStyle(
                                  color: AppTheme.textMuted,
                                  fontSize: 14,
                                ),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding:
                                    EdgeInsets.symmetric(vertical: 12),
                              ),
                              onSubmitted: (_) => _send(),
                              textInputAction: TextInputAction.send,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _send,
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [VennColors.greenDeep, VennColors.green],
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: VennColors.green.withOpacity(0.3),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Empty chat state ──────────────────────────────────────────────────────────

class _ChatEmpty extends StatelessWidget {
  final String name;
  const _ChatEmpty({required this.name});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('💚', style: TextStyle(fontSize: 48)),
          const SizedBox(height: 16),
          Text(
            'You matched with $name nearby',
            style: GoogleFonts.cormorantGaramond(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          const Text(
            'Say something — or tap 🎮 for\ngames, dares and pickup lines',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Message bubble ────────────────────────────────────────────────────────────

class _MessageBubble extends StatelessWidget {
  final String text;
  final bool isMe;
  final String type;

  const _MessageBubble({
    required this.text,
    required this.isMe,
    required this.type,
  });

  @override
  Widget build(BuildContext context) {
    final isSystem = type == 'system';

    if (isSystem) {
      return Center(
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: VennColors.green.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: VennColors.green.withOpacity(0.2)),
          ),
          child: Text(
            text,
            style: const TextStyle(
              color: VennColors.green,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment:
            isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.72,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              gradient: isMe
                  ? const LinearGradient(
                      colors: [VennColors.greenDeep, VennColors.green],
                    )
                  : null,
              color: isMe ? null : VennColors.surfaceUp,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(18),
                topRight: const Radius.circular(18),
                bottomLeft: isMe
                    ? const Radius.circular(18)
                    : const Radius.circular(4),
                bottomRight: isMe
                    ? const Radius.circular(4)
                    : const Radius.circular(18),
              ),
              border: isMe
                  ? null
                  : Border.all(color: VennColors.border),
            ),
            child: Text(
              text,
              style: TextStyle(
                color: isMe ? Colors.white : VennColors.textPrimary,
                fontSize: 14,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
