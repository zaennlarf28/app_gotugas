import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/api_service.dart';
import 'chat_widgets.dart';

class ChatKelasScreen extends StatefulWidget {
  final int kelasId;
  final String namaKelas;

  const ChatKelasScreen({
    super.key,
    required this.kelasId,
    required this.namaKelas,
  });

  @override
  State<ChatKelasScreen> createState() => _ChatKelasScreenState();
}

class _ChatKelasScreenState extends State<ChatKelasScreen> {
  List<dynamic> _messages = [];
  bool _isLoading = true;
  bool _isSending = false;
  int _lastId = 0;
  final _pesanController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _loadMessages();
    _startPolling();
  }

  @override
  void dispose() {
    _pesanController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadMessages() async {
    setState(() => _isLoading = true);
    try {
      final response = await ApiService.get('/chat/kelas/${widget.kelasId}');
      final msgs = response['messages'] as List<dynamic>? ?? [];
      setState(() {
        _messages = msgs;
        if (msgs.isNotEmpty) _lastId = msgs.last['id'] ?? 0;
      });
      _scrollToBottom();
    } catch (e) {
      debugPrint('Error load: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _startPolling() {
    Future.doWhile(() async {
      await Future.delayed(const Duration(seconds: 3));
      if (!mounted) return false;
      try {
        final response = await ApiService.get(
          '/chat/kelas/${widget.kelasId}/poll?last_id=$_lastId',
        );
        final newMsgs = response['messages'] as List<dynamic>? ?? [];
        if (newMsgs.isNotEmpty && mounted) {
          setState(() {
            _messages.addAll(newMsgs);
            _lastId = newMsgs.last['id'] ?? _lastId;
          });
          _scrollToBottom();
        }
      } catch (_) {}
      return mounted;
    });
  }

  Future<void> _sendMessage() async {
    final pesan = _pesanController.text.trim();
    if (pesan.isEmpty || _isSending) return;
    setState(() => _isSending = true);
    _pesanController.clear();
    try {
      await ApiService.post('/chat/kelas/${widget.kelasId}', {
        'pesan': pesan,
      }, auth: true);
      await _loadMessages();
    } catch (e) {
      debugPrint('Error send: $e');
    } finally {
      setState(() => _isSending = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAF8),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.white,
        leading: IconButton(
          icon: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 15,
              color: Color(0xFF374151),
            ),
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.groups_rounded,
                color: Color(0xFF16A34A),
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.namaKelas,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: Color(0xFF111827),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const Text(
                    'Diskusi Kelas',
                    style: TextStyle(fontSize: 11, color: Color(0xFF9CA3AF)),
                  ),
                ],
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: const Color(0xFFE5E7EB)),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: Color(0xFF16A34A),
                      strokeWidth: 2.5,
                    ),
                  )
                : _messages.isEmpty
                ? const EmptyChat()
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final msg = _messages[index];
                      final isMe = msg['is_me'] == true;
                      final showName =
                          !isMe &&
                          (index == 0 ||
                              _messages[index - 1]['sender_id'] !=
                                  msg['sender_id']);
                      return ChatBubble(
                        msg: msg,
                        isMe: isMe,
                        showName: showName,
                      );
                    },
                  ),
          ),
          ChatInput(
            controller: _pesanController,
            isSending: _isSending,
            onSend: _sendMessage,
          ),
        ],
      ),
    );
  }
}
