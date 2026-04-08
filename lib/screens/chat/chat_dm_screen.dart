import 'package:flutter/material.dart';
import '../../services/api_service.dart';
import 'chat_widgets.dart';

class ChatDmScreen extends StatefulWidget {
  final int userId;
  final String namaUser;

  const ChatDmScreen({super.key, required this.userId, required this.namaUser});

  @override
  State<ChatDmScreen> createState() => _ChatDmScreenState();
}

class _ChatDmScreenState extends State<ChatDmScreen> {
  List<dynamic> _messages = [];
  bool _isLoading = true;
  bool _isSending = false;
  int _lastId = 0;
  Map<String, dynamic>? _replyingTo;
  Map<String, dynamic>? _editingMsg;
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
      final response = await ApiService.get('/chat/dm/${widget.userId}');
      final msgs = response['messages'] as List<dynamic>? ?? [];
      setState(() {
        _messages = msgs;
        if (msgs.isNotEmpty) _lastId = msgs.last['id'] ?? 0;
      });
      _scrollToBottom();
    } catch (e) {
      debugPrint('Error: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _startPolling() {
    Future.doWhile(() async {
      await Future.delayed(const Duration(seconds: 3));
      if (!mounted) return false;
      if (_editingMsg != null) return mounted;
      try {
        final response = await ApiService.get(
          '/chat/dm/${widget.userId}/poll?last_id=$_lastId',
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
      if (_editingMsg != null) {
        await ApiService.put('/chat/pesan/${_editingMsg!['id']}', {
          'pesan': pesan,
        });
        setState(() => _editingMsg = null);
      } else if (_replyingTo != null) {
        await ApiService.post('/chat/dm/${widget.userId}/balas', {
          'pesan': pesan,
          'reply_to': _replyingTo!['id'],
        }, auth: true);
        setState(() => _replyingTo = null);
      } else {
        await ApiService.post('/chat/dm/${widget.userId}', {
          'pesan': pesan,
        }, auth: true);
      }
      await _loadMessages();
    } catch (e) {
      debugPrint('Error: $e');
    } finally {
      setState(() => _isSending = false);
    }
  }

  Future<void> _deleteMessage(Map<String, dynamic> msg) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Hapus Pesan',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        content: const Text('Yakin ingin menghapus pesan ini?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Batal',
              style: TextStyle(color: Color(0xFF6B7280)),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      try {
        await ApiService.delete('/chat/pesan/${msg['id']}');
        await _loadMessages();
      } catch (e) {
        debugPrint('Error delete: $e');
      }
    }
  }

  void _cancelAction() {
    setState(() {
      _replyingTo = null;
      _editingMsg = null;
      _pesanController.clear();
    });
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
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(
                child: Text(
                  widget.namaUser.isNotEmpty
                      ? widget.namaUser[0].toUpperCase()
                      : '?',
                  style: const TextStyle(
                    color: Color(0xFF2563EB),
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.namaUser,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: Color(0xFF111827),
                  ),
                ),
                const Text(
                  'Pesan Langsung',
                  style: TextStyle(fontSize: 11, color: Color(0xFF9CA3AF)),
                ),
              ],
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
                ? EmptyChat(nama: widget.namaUser)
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
                      return ChatBubble(
                        msg: msg,
                        isMe: isMe,
                        showName: false,
                        onReply: (m) => setState(() {
                          _replyingTo = m;
                          _editingMsg = null;
                        }),
                        onEdit: (m) => setState(() {
                          _editingMsg = m;
                          _replyingTo = null;
                          _pesanController.text = m['pesan'] ?? '';
                        }),
                        onDelete: _deleteMessage,
                      );
                    },
                  ),
          ),
          ChatInput(
            controller: _pesanController,
            isSending: _isSending,
            onSend: _sendMessage,
            replyingTo: _replyingTo,
            editingMsg: _editingMsg,
            onCancelReply: _cancelAction,
          ),
        ],
      ),
    );
  }
}
