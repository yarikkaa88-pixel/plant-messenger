import 'dart:convert';
import 'dart:io';
import 'dart:ui';


import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/plant_channel.dart';
import '../models/plant_message.dart';
import '../services/plant_data_service.dart';
import '../theme/plant_colors.dart';
import '../theme/plant_typography.dart';
import '../widgets/message_bubble.dart';
import '../widgets/plant_avatar.dart';
import '../widgets/plant_background.dart';
import '../widgets/plant_button.dart';
import '../widgets/plant_glass.dart';
import '../widgets/plant_search_field.dart';
import 'channel_profile_screen.dart';

class ChannelScreen extends StatefulWidget {
  const ChannelScreen({super.key, required this.channelId});

  final String channelId;

  @override
  State<ChannelScreen> createState() => _ChannelScreenState();
}

class _ChannelScreenState extends State<ChannelScreen> {
  final _postController = TextEditingController();
  final _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    PlantDataService.instance.addListener(_refresh);
    _load();
  }

  Future<void> _load() async {
    await PlantDataService.instance.refreshChannel(widget.channelId);
  }

  @override
  void dispose() {
    PlantDataService.instance.removeListener(_refresh);
    _postController.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  PlantDataService get _data => PlantDataService.instance;

  PlantChannel? get _channel => _data.getChannelById(widget.channelId);

  bool get _isOwner {
    final channel = _channel;
    if (channel == null) return false;
    return channel.isOwner(_data.currentUserId!);
  }

  bool get _canModerate {
    final channel = _channel;
    final userId = _data.currentUserId;
    return channel != null && userId != null && channel.canModerate(userId);
  }

  bool get _isSubscribed {
    final channel = _channel;
    if (channel == null) return false;
    return channel.isSubscribed(_data.currentUserId!);
  }

  Future<void> _postText() async {
    final text = _postController.text.trim();
    if (text.isEmpty) return;
    _postController.clear();
    await _data.addChannelPost(
      channelId: widget.channelId,
      type: MessageType.text,
      content: text,
    );
  }

  Future<void> _postPhoto() async {
    final file = await _picker.pickImage(source: ImageSource.gallery);
    if (file == null) return;
    await _data.addChannelPost(
      channelId: widget.channelId,
      type: MessageType.photo,
      content: file.path,
      file: File(file.path),
    );
  }

  Future<void> _postVideoCircle() async {
    final file = await _picker.pickVideo(source: ImageSource.gallery);
    if (file == null) return;
    await _data.addChannelPost(
      channelId: widget.channelId,
      type: MessageType.videoCircle,
      content: file.path,
      file: File(file.path),
    );
  }

  Future<void> _showError(Object e) {
    if (!mounted) return Future.value();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Ошибка: $e', style: GoogleFonts.nunito()),
        backgroundColor: Colors.red,
      ),
    );
    return Future.value();
  }

  Future<void> _subscribe() async {
    try {
      await _data.subscribeToChannel(widget.channelId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Вы подписались на канал', style: GoogleFonts.nunito()),
          backgroundColor: PlantColors.header,
        ),
      );
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _changeAvatar() async {
    String? path;
    try {
      try {
        final image = await _picker.pickImage(source: ImageSource.gallery);
        path = image?.path;
      } catch (_) {
        // image_picker может не работать на некоторых платформах —
        // используем file_picker как запасной вариант
        final result = await FilePicker.platform.pickFiles(type: FileType.image);
        path = result?.files.single.path;
      }
      if (path == null) return;
      await _data.updateChannelAvatar(widget.channelId, File(path));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Аватар канала обновлён', style: GoogleFonts.nunito()),
          backgroundColor: PlantColors.header,
        ),
      );
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _addAdmin() async {
    final queryController = TextEditingController();
    var users = <dynamic>[];
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Добавить администратора'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: queryController,
                  autofocus: true,
                  decoration: const InputDecoration(hintText: 'Имя пользователя'),
                  onChanged: (value) async {
                    final found = await _data.searchUsers(value);
                    if (context.mounted) setDialogState(() => users = found);
                  },
                ),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: users.length,
                    itemBuilder: (_, index) {
                      final user = users[index];
                      return ListTile(
                        title: Text('${user.nickname} @${user.tag}'),
                        onTap: () async {
                          await _data.addChannelAdmin(widget.channelId, user.id);
                          if (dialogContext.mounted) Navigator.pop(dialogContext);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Отмена'))],
        ),
      ),
    );
    queryController.dispose();
  }

  Future<void> _openProfile() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ChannelProfileScreen(channelId: widget.channelId),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _leaveChannel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Выйти из канала?'),
        content: const Text('Вы отпишетесь от обновлений канала.'),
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
    try {
      await _data.leaveChannel(widget.channelId);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _deleteChannel() async {
    // Подтверждение удаления канала
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Удалить канал?'),
        content: const Text('Канал, его посты и подписчики будут удалены безвозвратно.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _data.deleteChannel(widget.channelId);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _showChannelSettings() async {
    await showPlantSheet<void>(
      context,
      isScrollControlled: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_isOwner)
            PlantSheetAction(
              icon: Icons.image_outlined,
              label: 'Изменить аватар канала',
              subtitle: 'Загрузить новое фото',
              onTap: () async {
                Navigator.pop(context);
                await _changeAvatar();
              },
            ),
          if (!_isOwner)
            PlantSheetAction(
              icon: Icons.logout_rounded,
              label: 'Выйти из канала',
              subtitle: 'Отписаться от обновлений',
              onTap: () async {
                Navigator.pop(context);
                await _leaveChannel();
              },
            ),
          if (_canModerate)
            PlantSheetAction(
              icon: Icons.delete_outline_rounded,
              label: 'Удалить канал',
              subtitle: 'Безвозвратно удалить канал',
              danger: true,
              onTap: () async {
                Navigator.pop(context);
                await _deleteChannel();
              },
            ),
          if (_isOwner)
            PlantSheetAction(
              icon: Icons.admin_panel_settings_outlined,
              label: 'Добавить администратора',
              subtitle: 'Выдать права модератора',
              onTap: () async {
                Navigator.pop(context);
                await _addAdmin();
              },
            ),
        ],
      ),
    );
  }

  Future<void> _moderateComment(ChannelPost post, ChannelComment comment, String action) async {
    if (action == 'delete') {
      await _data.deleteChannelComment(widget.channelId, post.id, comment.id);
    } else {
      await _data.banChannelUser(widget.channelId, comment.userId);
    }
    if (mounted) setState(() {});
  }

  Future<void> _showComments(ChannelPost post) async {
    final commentController = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: PlantColors.darkGreen.withValues(alpha: 0.22),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final channel = _data.getChannelById(widget.channelId);
            final currentPost = channel?.posts.firstWhere((p) => p.id == post.id);
            if (currentPost == null) return const SizedBox.shrink();

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: DraggableScrollableSheet(
                expand: false,
                initialChildSize: 0.6,
                minChildSize: 0.4,
                maxChildSize: 0.9,
                builder: (_, scrollController) {
                  return Container(
                    decoration: const BoxDecoration(
                      color: PlantColors.lime,
                      borderRadius:
                          BorderRadius.vertical(top: Radius.circular(14)),
                    ),
                    child: Column(
                      children: [
                        const SizedBox(height: 10),
                        const GlassSheetHandle(),
                        Text('Комментарии', style: PlantText.title(size: 17)),
                        const SizedBox(height: 4),
                        Expanded(
                          child: currentPost.comments.isEmpty
                              ? Center(
                                  child: Text(
                                    'Пока нет комментариев',
                                    style: PlantText.body(
                                      color: PlantColors.muted,
                                      weight: FontWeight.w700,
                                    ),
                                  ),
                                )
                              : ListView.builder(
                                  controller: scrollController,
                                  padding: const EdgeInsets.all(16),
                                  itemCount: currentPost.comments.length,
                                  itemBuilder: (_, i) {
                                    final c = currentPost.comments[i];
                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: PlantColors.limeLight,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  c.userName,
                                                  style: PlantText.title(
                                                    size: 14.5,
                                                    color: PlantColors.accentDeep,
                                                  ),
                                                ),
                                              ),
                                              if (_canModerate && c.userId != _data.currentUserId)
                                                PopupMenuButton<String>(
                                                  icon: const Icon(Icons.more_vert_rounded,
                                                      size: 18, color: PlantColors.muted),
                                                  onSelected: (action) async {
                                                    await _moderateComment(currentPost, c, action);
                                                    setModalState(() {});
                                                  },
                                                  itemBuilder: (_) => const [
                                                    PopupMenuItem(value: 'delete', child: Text('Удалить комментарий')),
                                                    PopupMenuItem(value: 'ban', child: Text('Заблокировать в канале')),
                                                  ],
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            c.text,
                                            style: PlantText.body(size: 14.5),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                        ),
                        if (_isSubscribed)
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14),
                                    decoration: BoxDecoration(
                                      color: PlantColors.limeLight,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: TextField(
                                      controller: commentController,
                                      cursorColor: PlantColors.accentDeep,
                                      style: PlantText.body(size: 15, weight: FontWeight.w400),
                                      decoration: InputDecoration(
                                        hintText: 'Комментарий...',
                                        hintStyle: PlantText.body(
                                          size: 15,
                                          color: PlantColors.muted,
                                        ),
                                        isDense: true,
                                        contentPadding: const EdgeInsets.symmetric(vertical: 13),
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _SendButton(
                                  onTap: () async {
                                    if (commentController.text.trim().isEmpty) return;
                                    await _data.addComment(
                                      channelId: widget.channelId,
                                      postId: post.id,
                                      text: commentController.text,
                                    );
                                    commentController.clear();
                                    setModalState(() {});
                                  },
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
    commentController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final channel = _channel;
    if (channel == null) {
      return const Scaffold(body: Center(child: Text('Канал не найден')));
    }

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
        titleSpacing: 0,
        title: InkWell(
          onTap: _openProfile,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PlantAvatar.forChannel(channel, radius: 18),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(channel.name, style: PlantText.header(size: 16)),
                      Text(
                        '${channel.subscriberIds.length} подписчиков',
                        style: PlantText.caption(
                            size: 12, color: PlantColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          if (_isSubscribed && !_isOwner)
            IconButton(
              icon: const Icon(Icons.logout_rounded),
              color: PlantColors.accent,
              tooltip: 'Выйти из канала',
              onPressed: _leaveChannel,
            ),
          if (!_isSubscribed)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: PlantPillButton(
                label: 'Подписаться',
                icon: Icons.add_rounded,
                onPressed: _subscribe,
              ),
            ),
          const SizedBox(width: 6),
        ],
      ),
      body: PlantBackground(
        gradient: PlantColors.chatAurora,
        child: Column(
          children: [
            if (channel.description.isNotEmpty)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  12,
                  kToolbarHeight + MediaQuery.paddingOf(context).top + 12,
                  12,
                  0,
                ),
                child: PlantGlass(
                  width: double.infinity,
                  radius: 12,
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      PlantAvatar.forChannel(channel, radius: 22),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          channel.description,
                          style: PlantText.body(size: 14.5, height: 1.35),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              SizedBox(
                height: kToolbarHeight + MediaQuery.paddingOf(context).top + 6,
              ),
            Expanded(
              child: channel.posts.isEmpty
                  ? Center(
                      child: Text(
                        _isOwner ? 'Опубликуйте первый пост' : 'Пока нет постов',
                        style: PlantText.body(
                          color: PlantColors.muted,
                          weight: FontWeight.w700,
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                      itemCount: channel.posts.length,
                      itemBuilder: (context, index) {
                        final post = channel.posts[index];
                        return _ChannelPostCard(
                          post: post,
                          currentUserId: _data.currentUserId!,
                          onReact: (emoji) => _data.toggleReaction(
                            channelId: widget.channelId,
                            postId: post.id,
                            emoji: emoji,
                          ),
                          onComments: () => _showComments(post),
                        );
                      },
                    ),
            ),
            if (_isOwner)
              _OwnerPostBar(
                controller: _postController,
                onPostText: _postText,
                onPostPhoto: _postPhoto,
                onPostVideo: _postVideoCircle,
              ),
          ],
        ),
      ),
    );
  }
}

class _ChannelPostCard extends StatelessWidget {
  const _ChannelPostCard({
    required this.post,
    required this.currentUserId,
    required this.onReact,
    required this.onComments,
  });

  final ChannelPost post;
  final String currentUserId;
  final ValueChanged<String> onReact;
  final VoidCallback onComments;

  @override
  Widget build(BuildContext context) {
    return PlantGlass(
      margin: const EdgeInsets.only(bottom: 10),
      radius: 12,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PostContent(post: post),
          const SizedBox(height: 12),
          ReactionBar(
            reactions: post.reactions,
            currentUserId: currentUserId,
            onReact: onReact,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: onComments,
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        const Icon(Icons.chat_bubble_outline_rounded,
                            size: 18, color: PlantColors.accentDeep),
                        const SizedBox(width: 6),
                        Text(
                          '${post.comments.length} комментариев',
                          style: PlantText.caption(
                            size: 13.5,
                            color: PlantColors.accentDeep,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Text(
                PlantDataService.formatTime(post.sentAt),
                style: PlantText.micro(size: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Круглая кнопка отправки (градиент + тень).
class _SendButton extends StatelessWidget {
  const _SendButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PlantColors.accent,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: const SizedBox(
          width: 46,
          height: 46,
          child: Icon(Icons.send_rounded, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}

class _PostContent extends StatelessWidget {
  const _PostContent({required this.post});

  final ChannelPost post;

  @override
  Widget build(BuildContext context) {
    return switch (post.type) {
      MessageType.text => Text(
          post.content,
          style: GoogleFonts.nunito(
            fontSize: 15,
            color: PlantColors.darkGreen,
            height: 1.35,
          ),
        ),
      MessageType.photo => _ChannelPhoto(path: post.content),
      MessageType.videoCircle => VideoCircleBubble(path: post.content),
      MessageType.file => _ChannelFile(fileName: post.fileName ?? 'Файл', fileUrl: post.content),
    };
  }
}

class _ChannelPhoto extends StatelessWidget {
  const _ChannelPhoto({required this.path});

  final String path;

  bool get _isNetwork =>
      path.startsWith('http://') || path.startsWith('https://');
  bool get _isDataUrl => path.startsWith('data:');

  void _openImage(BuildContext context) {
    final provider = _makeProvider();
    if (provider == null) return;
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.black,
        child: InteractiveViewer(
          child: Image(image: provider, fit: BoxFit.contain),
        ),
      ),
    );
  }

  ImageProvider? _makeProvider() {
    if (_isDataUrl) {
      final comma = path.indexOf(',');
      if (comma == -1) return null;
      final bytes = base64Decode(path.substring(comma + 1));
      return MemoryImage(bytes);
    }
    if (_isNetwork) return NetworkImage(path);
    final file = File(path);
    if (file.existsSync()) return FileImage(file);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final provider = _makeProvider();
    if (provider == null) {
      return const Text('📷 Фото');
    }
    return GestureDetector(
      onTap: () => _openImage(context),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image(image: provider, width: double.infinity, fit: BoxFit.cover),
      ),
    );
  }
}

class _ChannelFile extends StatelessWidget {
  const _ChannelFile({required this.fileName, required this.fileUrl});

  final String fileName;
  final String fileUrl;

  Future<void> _openFile() async {
    final uri = Uri.parse(fileUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _openFile,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: PlantColors.listTile,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.insert_drive_file_rounded, color: PlantColors.forest),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                fileName,
                style: GoogleFonts.nunito(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: PlantColors.darkGreen,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.open_in_new, size: 16, color: PlantColors.forest),
          ],
        ),
      ),
    );
  }
}

class _OwnerPostBar extends StatelessWidget {
  const _OwnerPostBar({
    required this.controller,
    required this.onPostText,
    required this.onPostPhoto,
    required this.onPostVideo,
  });

  final TextEditingController controller;
  final VoidCallback onPostText;
  final VoidCallback onPostPhoto;
  final VoidCallback onPostVideo;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(12, 8, 12, 8 + bottomInset),
      decoration: const BoxDecoration(
        color: PlantColors.lime,
        border: Border(top: BorderSide(color: PlantColors.divider, width: 1)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.add_circle_outline_rounded,
                color: PlantColors.accent),
            color: PlantColors.lime,
            onSelected: (v) {
              switch (v) {
                case 'photo':
                  onPostPhoto();
                case 'video':
                  onPostVideo();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'photo', child: Text('📷 Фото')),
              PopupMenuItem(value: 'video', child: Text('⭕ Видеокружок')),
            ],
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: PlantColors.limeLight,
                borderRadius: BorderRadius.circular(20),
              ),
              child: TextField(
                controller: controller,
                cursorColor: PlantColors.accentDeep,
                style: PlantText.body(size: 15, weight: FontWeight.w400),
                decoration: InputDecoration(
                  hintText: 'Новый пост...',
                  hintStyle: PlantText.body(
                    size: 15,
                    color: PlantColors.muted,
                    weight: FontWeight.w400,
                  ),
                  isDense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(vertical: 12),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
                onSubmitted: (_) => onPostText(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _SendButton(onTap: onPostText),
        ],
      ),
    );
  }
}
