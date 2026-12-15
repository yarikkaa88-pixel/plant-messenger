import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../models/plant_message.dart';
import '../models/plant_chat.dart';
import '../models/plant_user.dart';
import '../services/plant_data_service.dart';
import '../services/realtime_service.dart';
import '../theme/plant_colors.dart';
import '../theme/plant_typography.dart';
import '../widgets/message_bubble.dart';
import '../widgets/plant_avatar.dart';
import '../widgets/plant_background.dart';
import '../widgets/plant_glass.dart';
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
  StreamSubscription<Map<String, dynamic>>? _messageSub;

  @override
  void initState() {
    super.initState();
    PlantDataService.instance.addListener(_refresh);
    RealtimeService.instance.joinChat(widget.chatId);
    _messageSub = RealtimeService.instance.messages.listen((payload) {
      if (!mounted) return;
      final chatId = payload['chatId'];
      if (chatId == widget.chatId) {
        PlantDataService.instance.loadChatMessages(widget.chatId);
      }
    });
    _load();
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
    PlantDataService.instance.removeListener(_refresh);
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  PlantDataService get _data => PlantDataService.instance;

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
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
      await _data.sendMessage(
        chatId: widget.chatId,
        type: MessageType.text,
        content: text,
      );
      _scrollToBottom();
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _sendPhoto() async {
    String? path;
    try {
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
      await _data.sendMessage(
        chatId: widget.chatId,
        type: MessageType.photo,
        content: path,
        file: File(path),
      );
      _scrollToBottom();
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _sendVideoCircle() async {
    String? path;
    try {
      try {
        final picked = await _picker.pickVideo(source: ImageSource.gallery);
        path = picked?.path;
      } catch (_) {
        final result = await FilePicker.platform.pickFiles(type: FileType.video);
        path = result?.files.single.path;
      }
      if (path == null) return;
      await _data.sendMessage(
        chatId: widget.chatId,
        type: MessageType.videoCircle,
        content: path,
        file: File(path),
      );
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
          decoration: const InputDecoration(
            hintText: 'Введите новый текст...',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Сохранить'),
          ),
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
      final result = await FilePicker.platform.pickFiles();
      if (result == null || result.files.isEmpty) return;
      final picked = result.files.first;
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

  Future<void> _renameGroup(PlantChat chat) async {
    final controller = TextEditingController(text: chat.name ?? 'Групповой чат');
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Название группы'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Название'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Сохранить')),
        ],
      ),
    );
    controller.dispose();
    if (newName == null || newName.isEmpty) return;
    try {
      await _data.updateGroupChat(widget.chatId, name: newName);
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _changeGroupAvatar() async {
    String? path;
    try {
      try {
        final picked = await _picker.pickImage(source: ImageSource.gallery);
        path = picked?.path;
      } catch (_) {
        final result = await FilePicker.platform.pickFiles(type: FileType.image);
        path = result?.files.single.path;
      }
      if (path == null) return;
      await _data.updateGroupChat(widget.chatId, avatarFile: File(path));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Аватар группы обновлён', style: GoogleFonts.nunito()),
            backgroundColor: PlantColors.header,
          ),
        );
      }
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _addGroupAdmin(PlantChat chat) async {
    final currentUserId = _data.currentUserId!;
    final candidates = chat.participantIds
        .where((id) => id != chat.ownerId && id != currentUserId && !chat.adminIds.contains(id))
        .toList();
    if (candidates.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Нет участников, которых можно назначить администратором')),
      );
      return;
    }
    final users = <PlantUser?>[
      for (final id in candidates) await _data.fetchUserById(id),
    ];
    if (!mounted) return;
    final selectedId = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Назначить администратора'),
        children: [
          for (final user in users)
            if (user != null)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, user.id),
                child: Text('${user.nickname} (@${user.tag})'),
              ),
        ],
      ),
    );
    if (selectedId == null) return;
    try {
      await _data.addGroupAdmin(widget.chatId, selectedId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Администратор назначен', style: GoogleFonts.nunito()),
            backgroundColor: PlantColors.header,
          ),
        );
      }
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _openGroupProfile(PlantChat chat) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ChannelProfileScreen(chatId: chat.id),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openUserProfile(PlantUser user) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => UserProfileScreen(user: user),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _leaveGroup(PlantChat chat) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Выйти из группы?'),
        content: const Text('Вы покинете групповой чат.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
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

  Future<void> _configureGroup(PlantChat chat) async {
    if (chat.participantIds.length < 3) return;
    final currentUserId = _data.currentUserId!;
    final isOwner = chat.ownerId == currentUserId;
    await showPlantSheet<void>(
      context,
      isScrollControlled: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PlantSheetAction(
            icon: Icons.edit_outlined,
            label: 'Переименовать группу',
            subtitle: 'Новое название чата',
            onTap: () {
              Navigator.pop(context);
              _renameGroup(chat);
            },
          ),
          PlantSheetAction(
            icon: Icons.image_outlined,
            label: 'Изменить аватар группы',
            subtitle: 'Загрузить новое фото',
            onTap: () {
              Navigator.pop(context);
              _changeGroupAvatar();
            },
          ),
          if (isOwner)
            PlantSheetAction(
              icon: Icons.admin_panel_settings_outlined,
              label: 'Назначить администратора',
              subtitle: 'Выдать права участнику',
              onTap: () {
                Navigator.pop(context);
                _addGroupAdmin(chat);
              },
            ),
          if (chat.adminIds.isNotEmpty)
            PlantSheetAction(
              icon: Icons.info_outline,
              label: 'Администраторы',
              subtitle: chat.adminIds.length.toString(),
              color: PlantColors.forest,
              onTap: () => Navigator.pop(context),
            ),
        ],
      ),
    );
  }

  Future<List<String>> _adminNames(PlantChat chat) async {
    final names = <String>[];
    for (final id in chat.adminIds) {
      final user = await _data.fetchUserById(id);
      names.add(user?.nickname ?? 'Участник');
    }
    return names;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: PlantBackground(
          gradient: PlantColors.chatAurora,
          child: const Center(
            child: CircularProgressIndicator(color: PlantColors.accent),
          ),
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
        backgroundColor: PlantColors.lime,
        foregroundColor: PlantColors.darkGreen,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: const Border(
          bottom: BorderSide(color: PlantColors.divider, width: 1),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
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
                PlantAvatar.forGroup(
                  isGroup ? chat.name : user?.nickname,
                  isGroup ? chat.avatarProvider() : user?.avatarProvider(),
                  radius: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isGroup ? (chat.name ?? 'Групповой чат') : (user?.nickname ?? 'Чат'),
                        style: PlantText.header(size: 16),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        isGroup
                            ? '${chat.participantIds.length} участников'
                            : (user == null ? '' : '@${user.tag}'),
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
                      child: Text(
                        'Напишите первое сообщение',
                        style: PlantText.body(
                          color: PlantColors.muted,
                          weight: FontWeight.w700,
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      padding: EdgeInsets.fromLTRB(
                        10,
                        kToolbarHeight +
                            MediaQuery.paddingOf(context).top +
                            10,
                        10,
                        10,
                      ),
                      reverse: true,
                      itemCount: chat.messages.length,
                      itemBuilder: (context, index) {
                        final msg = chat.messages.reversed.toList()[index];
                        final isMine = msg.isMine(_data.currentUserId!);
                        return MessageBubble(
                          message: msg,
                          isMine: isMine,
                          onDelete: isMine ? () => _deleteMessage(msg.id) : null,
                          onEdit: (isMine && msg.type == MessageType.text)
                              ? (text) => _editMessage(msg.id, text)
                              : null,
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
