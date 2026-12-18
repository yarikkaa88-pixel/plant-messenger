import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../models/plant_message.dart';
import '../models/plant_chat.dart';
import '../models/plant_user.dart';
import '../models/plant_call.dart';
import '../services/call_service.dart';
import '../services/plant_data_service.dart';
import '../services/picked_media.dart';
import '../services/notification_service.dart';
import '../services/realtime_service.dart';
import '../theme/plant_colors.dart';
import '../theme/plant_typography.dart';
import '../widgets/message_bubble.dart';
import '../widgets/plant_avatar.dart';
import '../widgets/plant_rank_chip.dart';
import '../widgets/plant_background.dart';

import '../widgets/plant_search_field.dart';
import 'channel_profile_screen.dart';
import 'user_profile_screen.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.chatId});

  final String chatId;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final _picker = ImagePicker();
  bool _loading = true;
  bool _loadingOlder = false;
  StreamSubscription<Map<String, dynamic>>? _messageSub;

  @override
  void initState() {
    super.initState();
    PlantDataService.instance.addListener(_refresh);
    RealtimeService.instance.joinChat(widget.chatId);
    NotificationService.instance.setActiveChat(widget.chatId);
    _messageSub = RealtimeService.instance.messages.listen((payload) {
      if (!mounted) return;
      final chatId = payload['chatId'];
      if (chatId == widget.chatId) {
        PlantDataService.instance.loadChatMessages(widget.chatId);
      }
    });
    _load();
  }

  /// Догружает историю, когда пользователь докрутил до самого верха.
  void _loadOlder(String chatId) {
    if (_loadingOlder) return;
    _loadingOlder = true;
    PlantDataService.instance
        .loadOlderMessages(chatId)
        .then<void>((_) {}, onError: (_) {})
        .whenComplete(() => _loadingOlder = false);
  }

  Future<void> _load() async {
    try {
      await PlantDataService.instance.loadChatMessages(widget.chatId);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _messageSub?.cancel();
    RealtimeService.instance.leaveChat(widget.chatId);
    NotificationService.instance.setActiveChat(null);
    PlantDataService.instance.removeListener(_refresh);
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  PlantDataService get _data => PlantDataService.instance;

  /// Список сообщений перевёрнут (`reverse: true`), поэтому «низ» чата —
  /// это начало списка, а не его конец.
  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.minScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  void _showError(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Ошибка: $e', style: GoogleFonts.nunito()),
        backgroundColor: Colors.red,
      ),
    );
  }

  Future<void> _sendText() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _controller.clear();
    try {
      await _data.sendMessage(chatId: widget.chatId, type: MessageType.text, content: text);
      _scrollToBottom();
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _sendPhoto() async {
    try {
      if (kIsWeb) {
        final picked = await _picker.pickImage(source: ImageSource.gallery);
        if (picked == null) return;
        await _data.sendMessage(
          chatId: widget.chatId,
          type: MessageType.photo,
          content: picked.name,
          media: await PickedMedia.fromXFile(picked),
        );
        _scrollToBottom();
        return;
      }
      String? path;
      try {
        final picked = await _picker.pickImage(source: ImageSource.gallery);
        path = picked?.path;
      } catch (_) {
        // image_picker может не работать на некоторых платформах —
        // используем file_picker как запасной вариант
        final result = await FilePicker.platform.pickFiles(type: FileType.image);
        path = result?.files.single.path;
      }
      if (path == null) return;
      await _data.sendMessage(chatId: widget.chatId, type: MessageType.photo, content: path, file: File(path));
      _scrollToBottom();
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _sendVideoCircle() async {
    try {
      if (kIsWeb) {
        final picked = await _picker.pickVideo(source: ImageSource.gallery);
        if (picked == null) return;
        await _data.sendMessage(
          chatId: widget.chatId,
          type: MessageType.videoCircle,
          content: picked.name,
          media: await PickedMedia.fromXFile(picked),
        );
        _scrollToBottom();
        return;
      }
      String? path;
      try {
        final picked = await _picker.pickVideo(source: ImageSource.gallery);
        path = picked?.path;
      } catch (_) {
        final result = await FilePicker.platform.pickFiles(type: FileType.video);
        path = result?.files.single.path;
      }
      if (path == null) return;
      await _data.sendMessage(chatId: widget.chatId, type: MessageType.videoCircle, content: path, file: File(path));
      _scrollToBottom();
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _deleteMessage(String messageId) async {
    await _data.deleteMessage(widget.chatId, messageId);
  }

  Future<void> _editMessage(String messageId, String oldText) async {
    final controller = TextEditingController(text: oldText);
    final newText = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Изменить сообщение'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'Введите новый текст...'),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Сохранить')),
        ],
      ),
    );
    controller.dispose();
    if (newText != null && newText.isNotEmpty) {
      await _data.editMessage(widget.chatId, messageId, newText);
    }
  }

  Future<void> _sendFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(withData: kIsWeb);
      if (result == null || result.files.isEmpty) return;
      final picked = result.files.first;
      if (kIsWeb) {
        final media = PickedMedia.fromPlatformFile(picked);
        if (media == null) return;
        await _data.sendMessage(
          chatId: widget.chatId,
          type: MessageType.file,
          content: picked.name,
          fileName: picked.name,
          media: media,
        );
        _scrollToBottom();
        return;
      }
      if (picked.path == null) return;
      await _data.sendMessage(
        chatId: widget.chatId,
        type: MessageType.file,
        content: picked.path!,
        fileName: picked.name,
        file: File(picked.path!),
      );
      _scrollToBottom();
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _openGroupProfile(PlantChat chat) async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ChannelProfileScreen(chatId: chat.id)));
    if (!mounted) return;
    // Группу могли удалить из профиля — тогда и чат открывать больше нечего.
    if (PlantDataService.instance.getChatById(chat.id) == null) {
      Navigator.pop(context);
      return;
    }
    setState(() {});
  }

  /// Звонок из шапки чата: собеседник берётся из профиля, чат — чтобы
  /// после разговора можно было вернуться к переписке.
  void _startCall(PlantUser user, {required bool video}) {
    final started = CallService.instance.startCall(
      peer: CallPeer(
        id: user.id,
        nickname: user.nickname,
        tag: user.tag,
        avatarColor: user.avatarColor,
        avatarPath: user.avatarPath,
      ),
      video: video,
      chatId: widget.chatId,
    );
    if (!started) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Сначала завершите текущий разговор')),
      );
    }
  }

  Future<void> _openUserProfile(PlantUser user) async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => UserProfileScreen(user: user)));
    if (mounted) setState(() {});
  }

  Future<void> _leaveGroup(PlantChat chat) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Выйти из группы?'),
        content: const Text('Вы покинете групповой чат.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: PlantColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Выйти'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final ok = await _data.leaveGroupChat(chat.id);
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      _showError('Не удалось выйти из группы');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: PlantBackground(
          gradient: PlantColors.chatAurora,
          child: const Center(child: CircularProgressIndicator(color: PlantColors.accent)),
        ),
      );
    }

    final chat = _data.getChatById(widget.chatId);
    if (chat == null) {
      return const Scaffold(body: Center(child: Text('Чат не найден')));
    }

    final otherId = chat.otherUserId(_data.currentUserId!);
    final user = otherId == null ? null : _data.getUserById(otherId);
    final isGroup = chat.participantIds.length > 2;

    return Scaffold(
      backgroundColor: PlantColors.chatBg,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: PlantColors.chatBg,
        foregroundColor: PlantColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        leadingWidth: 48,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: SizedBox(height: 1, child: ColoredBox(color: PlantColors.hairline)),
        ),
        titleSpacing: 0,
        title: InkWell(
          onTap: () {
            if (isGroup) {
              _openGroupProfile(chat);
            } else if (user != null) {
              _openUserProfile(user);
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                isGroup
                    ? PlantAvatar.forGroup(chat.name, chat.avatarProvider(), radius: 19)
                    : PlantAvatar.forUser(user, radius: 19),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              isGroup ? (chat.name ?? 'Групповой чат') : (user?.nickname ?? 'Чат'),
                              style: PlantText.header(size: 16.5),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (!isGroup && user?.rank != null) ...[
                            const SizedBox(width: 6),
                            PlantRankChip(user!.rank!, compact: true),
                          ],
                        ],
                      ),
                      Text(
                        isGroup ? '${chat.participantIds.length} участников' : (user == null ? '' : '@${user.tag}'),
                        style: PlantText.caption(size: 12, color: PlantColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          if (!isGroup && user != null) ...[
            IconButton(
              icon: const Icon(Icons.call_rounded, size: 21),
              tooltip: 'Позвонить',
              onPressed: () => _startCall(user, video: false),
            ),
            IconButton(
              icon: const Icon(Icons.videocam_rounded, size: 22),
              tooltip: 'Видеозвонок',
              onPressed: () => _startCall(user, video: true),
            ),
          ],
          if (isGroup && chat.ownerId != _data.currentUserId)
            IconButton(
              icon: const Icon(Icons.logout_rounded),
              color: PlantColors.accent,
              tooltip: 'Выйти из группы',
              onPressed: () => _leaveGroup(chat),
            ),
          const SizedBox(width: 6),
        ],
      ),
      body: PlantBackground(
        gradient: PlantColors.chatAurora,
        child: Column(
          children: [
            Expanded(
              child: chat.messages.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 28,
                            color: PlantColors.inkMuted.withValues(alpha: 0.7),
                          ),
                          const SizedBox(height: 8),
                          Text('Напишите первое сообщение', style: PlantText.caption(size: 14)),
                        ],
                      ),
                    )
                  : Builder(
                      builder: (context) {
                        final messages = chat.messages.reversed.toList();
                        return ListView.builder(
                          controller: _scrollController,
                          padding: EdgeInsets.fromLTRB(
                            12,
                            kToolbarHeight + MediaQuery.paddingOf(context).top + 8,
                            12,
                            8,
                          ),
                          reverse: true,
                          // Список перевёрнут, поэтому его конец — это самое
                          // старое сообщение: там и подгружаем историю.
                          itemCount: messages.length + (chat.hasMoreMessages ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (index >= messages.length) {
                              _loadOlder(chat.id);
                              return const Padding(
                                padding: EdgeInsets.symmetric(vertical: 14),
                                child: Center(
                                  child: SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  ),
                                ),
                              );
                            }
                            final msg = messages[index];
                            final isMine = msg.isMine(_data.currentUserId!);
                            return MessageBubble(
                              key: ValueKey(msg.id),
                              message: msg,
                              isMine: isMine,
                              // В группе подписываем чужие сообщения, иначе
                              // непонятно, кто из участников написал.
                              showAuthor: chat.isGroup,
                              animateIn: index == 0,
                              onDelete: isMine ? () => _deleteMessage(msg.id) : null,
                              onEdit: (isMine && msg.type == MessageType.text)
                                  ? (text) => _editMessage(msg.id, text)
                                  : null,
                            );
                          },
                        );
                      },
                    ),
            ),
            ChatInputBar(
              controller: _controller,
              onSend: _sendText,
              onAttachFile: _sendFile,
              onAttachPhoto: _sendPhoto,
              onAttachVideoCircle: _sendVideoCircle,
            ),
          ],
        ),
      ),
    );
  }
}
