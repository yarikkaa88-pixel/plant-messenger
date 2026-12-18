import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../models/plant_channel.dart';
import '../models/plant_chat.dart';
import '../models/plant_user.dart';
import '../services/plant_data_service.dart';
import '../services/picked_media.dart';
import '../theme/plant_colors.dart';
import '../theme/plant_typography.dart';
import '../widgets/plant_avatar.dart';
import '../widgets/plant_background.dart';
import '../widgets/plant_button.dart';
import '../widgets/plant_glass.dart';

/// Профиль канала или группового чата.
///
/// Открывается нажатием на название в шапке канала/группы. Позволяет
/// изменить название и описание, управлять администраторами и участниками,
/// а также выйти (или удалить). Для канала передавайте [channelId],
/// для группы — [chatId].
class ChannelProfileScreen extends StatefulWidget {
  const ChannelProfileScreen({super.key, this.channelId, this.chatId}) : assert(channelId != null || chatId != null);

  final String? channelId;
  final String? chatId;

  bool get isGroup => chatId != null;

  @override
  State<ChannelProfileScreen> createState() => _ChannelProfileScreenState();
}

class _ChannelProfileScreenState extends State<ChannelProfileScreen> {
  final _picker = ImagePicker();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    PlantDataService.instance.addListener(_refresh);
    _load();
  }

  @override
  void dispose() {
    PlantDataService.instance.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  PlantDataService get _data => PlantDataService.instance;

  PlantChannel? get _channel => widget.channelId == null ? null : _data.getChannelById(widget.channelId!);

  PlantChat? get _chat => widget.chatId == null ? null : _data.getChatById(widget.chatId!);

  Future<void> _load() async {
    try {
      if (widget.channelId != null) {
        await _data.refreshChannel(widget.channelId!);
      } else {
        await _data.loadChatMessages(widget.chatId!);
      }
    } catch (_) {}
  }

  String get _title {
    if (widget.isGroup) return _chat?.name ?? 'Групповой чат';
    return _channel?.name ?? 'Канал';
  }

  String get _description => widget.isGroup ? '' : (_channel?.description ?? '');

  bool get _isOwner {
    final uid = _data.currentUserId;
    if (uid == null) return false;
    if (widget.isGroup) return _chat?.ownerId == uid;
    return _channel?.isOwner(uid) ?? false;
  }

  bool get _isAdmin {
    final uid = _data.currentUserId;
    if (uid == null) return false;
    if (widget.isGroup) return _chat?.adminIds.contains(uid) ?? false;
    return _channel?.isAdmin(uid) ?? false;
  }

  bool get _isPlatformAdmin => _data.currentUser?.isAdmin ?? false;

  bool get _canModerate => _isOwner || _isAdmin || _isPlatformAdmin;

  /// Удалять канал/группу может владелец, админ объединения и админ платформы.
  bool get _canDelete => _isOwner || _isPlatformAdmin;

  List<String> get _adminIds => widget.isGroup ? (_chat?.adminIds ?? []) : (_channel?.adminIds ?? []);

  List<String> get _memberIds => widget.isGroup ? (_chat?.participantIds ?? []) : (_channel?.subscriberIds ?? []);

  String get _ownerId => widget.isGroup ? (_chat?.ownerId ?? '') : (_channel?.ownerId ?? '');

  void _showError(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Ошибка: $e', style: GoogleFonts.nunito()),
        backgroundColor: Colors.red,
      ),
    );
  }

  void _showInfo(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: GoogleFonts.nunito()),
        backgroundColor: PlantColors.header,
      ),
    );
  }

  Future<void> _save({String? name, String? description}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (widget.isGroup) {
        await _data.updateGroupChat(widget.chatId!, name: name);
      } else {
        await _data.updateChannel(widget.channelId!, name: name, description: description);
      }
      _showInfo('Сохранено');
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editName() async {
    final controller = TextEditingController(text: _title);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(widget.isGroup ? 'Название группы' : 'Название канала'),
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
    if (result == null || result.isEmpty) return;
    await _save(name: result);
  }

  Future<void> _editDescription() async {
    final controller = TextEditingController(text: _description);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Описание канала'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 4,
          decoration: const InputDecoration(hintText: 'О чём ваш канал?'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Сохранить')),
        ],
      ),
    );
    controller.dispose();
    if (result == null) return;
    await _save(description: result);
  }

  Future<void> _changeAvatar() async {
    try {
      if (kIsWeb) {
        final image = await _picker.pickImage(source: ImageSource.gallery);
        if (image == null) return;
        final media = await PickedMedia.fromXFile(image);
        if (widget.isGroup) {
          await _data.updateGroupChat(widget.chatId!, avatarMedia: media);
        } else {
          await _data.updateChannelAvatar(widget.channelId!, avatarMedia: media);
        }
        _showInfo('Аватар обновлён');
        return;
      }
      String? path;
      try {
        final image = await _picker.pickImage(source: ImageSource.gallery);
        path = image?.path;
      } catch (_) {
        final result = await FilePicker.platform.pickFiles(type: FileType.image);
        path = result?.files.single.path;
      }
      if (path == null) return;
      if (widget.isGroup) {
        await _data.updateGroupChat(widget.chatId!, avatarFile: File(path));
      } else {
        await _data.updateChannelAvatar(widget.channelId!, avatarFile: File(path));
      }
      _showInfo('Аватар обновлён');
    } catch (e) {
      _showError(e);
    }
  }

  /// Диалог поиска и выбора пользователя. [excludeIds] исключает уже
  /// добавленных, [title] — заголовок диалога.
  Future<PlantUser?> _pickUser({
    required String title,
    Set<String> excludeIds = const {},
    String? hint,
    Future<List<PlantUser>> Function(String query)? source,
  }) async {
    final controller = TextEditingController();
    final search = source ?? _data.searchUsers;
    List<PlantUser> users = [];
    final result = await showDialog<PlantUser>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: controller,
                  autofocus: true,
                  decoration: InputDecoration(hintText: 'Имя или @тег', helperText: hint),
                  onChanged: (value) async {
                    if (value.trim().isEmpty) {
                      setDialogState(() => users = []);
                      return;
                    }
                    try {
                      final found = await search(value);
                      if (ctx.mounted) {
                        setDialogState(() => users = found.where((u) => !excludeIds.contains(u.id)).toList());
                      }
                    } catch (_) {}
                  },
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: users.length,
                    itemBuilder: (_, index) {
                      final user = users[index];
                      return ListTile(
                        leading: PlantAvatar.forUser(user, radius: 20),
                        title: Text(user.nickname),
                        subtitle: Text('@${user.tag}'),
                        onTap: () => Navigator.pop(ctx, user),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена'))],
        ),
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _addAdmin() async {
    final exclude = {_ownerId, ..._adminIds, _data.currentUserId ?? ''};
    final user = await _pickUser(title: 'Добавить администратора', excludeIds: exclude);
    if (user == null) return;
    try {
      if (widget.isGroup) {
        await _data.addGroupAdmin(widget.chatId!, user.id);
      } else {
        await _data.addChannelAdmin(widget.channelId!, user.id);
      }
      _showInfo('Администратор добавлен');
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _removeAdmin(PlantUser user) async {
    try {
      if (widget.isGroup) {
        await _data.removeGroupAdmin(widget.chatId!, user.id);
      } else {
        await _data.removeChannelAdmin(widget.channelId!, user.id);
      }
      _showInfo('Права администратора сняты');
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _addMember() async {
    // В группу, как и в канал, можно добавить только тех, с кем уже была
    // переписка: список кандидатов приходит с сервера.
    List<PlantUser> candidates = const [];
    if (widget.isGroup) {
      try {
        candidates = await _data.fetchContactCandidates();
      } catch (e) {
        _showError(e);
        return;
      }
    }
    final user = await _pickUser(
      title: widget.isGroup ? 'Добавить участника' : 'Добавить подписчика',
      excludeIds: {..._memberIds, _data.currentUserId ?? ''},
      hint: 'Только те, с кем уже есть переписка',
      source: widget.isGroup
          ? (query) async {
              final q = query.trim().toLowerCase();
              return candidates
                  .where((u) => u.nickname.toLowerCase().contains(q) || u.tag.toLowerCase().contains(q))
                  .toList();
            }
          : (query) async {
              final found = await _data.fetchChannelMemberCandidates(widget.channelId!);
              final q = query.trim().toLowerCase();
              return found
                  .where((u) => u.nickname.toLowerCase().contains(q) || u.tag.toLowerCase().contains(q))
                  .toList();
            },
    );
    if (user == null) return;
    try {
      if (widget.isGroup) {
        await _data.addGroupMember(widget.chatId!, user.id);
      } else {
        await _data.addChannelMember(widget.channelId!, user.id);
      }
      _showInfo('Пользователь добавлен');
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _removeMember(PlantUser user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(widget.isGroup ? 'Удалить участника?' : 'Удалить подписчика?'),
        content: Text(
          '${user.nickname} будет удалён(а) из ${widget.isGroup ? 'группы' : 'канала'}.',
          style: GoogleFonts.nunito(),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: PlantColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      if (widget.isGroup) {
        await _data.removeGroupMember(widget.chatId!, user.id);
      } else {
        await _data.removeChannelMember(widget.channelId!, user.id);
      }
      _showInfo('Пользователь удалён');
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _leave() async {
    try {
      if (widget.isGroup) {
        await _data.leaveGroupChat(widget.chatId!);
        if (mounted) Navigator.pop(context);
      } else {
        await _data.leaveChannel(widget.channelId!);
        if (mounted) Navigator.pop(context);
      }
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _delete() async {
    final isGroup = widget.isGroup;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isGroup ? 'Удалить группу?' : 'Удалить канал?'),
        content: Text(
          isGroup
              ? 'Группа и вся её переписка будут удалены у всех участников безвозвратно.'
              : 'Канал, его посты и подписчики будут удалены безвозвратно.',
          style: GoogleFonts.nunito(),
        ),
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
      if (isGroup) {
        await _data.deleteGroupChat(widget.chatId!);
      } else {
        await _data.deleteChannel(widget.channelId!);
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      _showError(e);
    }
  }

  Future<List<PlantUser>> _resolveUsers(List<String> ids) async {
    final users = <PlantUser>[];
    for (final id in ids) {
      final user = await _data.fetchUserById(id);
      if (user != null) users.add(user);
    }
    return users;
  }

  @override
  Widget build(BuildContext context) {
    final hasData = widget.isGroup ? _chat != null : _channel != null;
    final uid = _data.currentUserId;

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: PlantColors.lime,
        foregroundColor: PlantColors.darkGreen,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: const Border(bottom: BorderSide(color: PlantColors.divider, width: 1)),
        title: Text(widget.isGroup ? 'Профиль группы' : 'Профиль канала', style: PlantText.header(size: 17)),
      ),
      body: PlantBackground(
        child: !hasData
            ? const Center(child: CircularProgressIndicator(color: PlantColors.accent))
            : ListView(
                padding: EdgeInsets.fromLTRB(16, kToolbarHeight + MediaQuery.paddingOf(context).top + 16, 16, 24),
                children: [
                  _headerCard(),
                  const SizedBox(height: 14),
                  if (_isOwner || (!widget.isGroup && _isAdmin)) _settingsCard(),
                  if (_isOwner) ...[const SizedBox(height: 14), _adminsCard()],
                  if (_canModerate) ...[const SizedBox(height: 14), _membersCard()],
                  const SizedBox(height: 14),
                  _actionsCard(uid),
                ],
              ),
      ),
    );
  }

  Widget _headerCard() {
    return PlantGlass(
      width: double.infinity,
      radius: 12,
      padding: const EdgeInsets.all(22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: (_isOwner || (!widget.isGroup && _isAdmin)) ? _changeAvatar : null,
            child: Stack(
              alignment: Alignment.center,
              children: [
                widget.isGroup
                    ? PlantAvatar.forGroup(_chat?.name, _chat?.avatarProvider(), radius: 46)
                    : PlantAvatar.forChannel(_channel, radius: 46),
                if (_isOwner || (!widget.isGroup && _isAdmin))
                  Positioned(
                    bottom: 2,
                    right: 2,
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: const BoxDecoration(color: PlantColors.accent, shape: BoxShape.circle),
                      child: const Icon(Icons.camera_alt_rounded, size: 16, color: Colors.white),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(_title, style: PlantText.title(size: 22), textAlign: TextAlign.center),
          if (!widget.isGroup && _description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(_description, style: PlantText.body(size: 15), textAlign: TextAlign.center),
          ],
          const SizedBox(height: 10),
          Text(
            widget.isGroup ? '${_memberIds.length} участников' : '${_memberIds.length} подписчиков',
            style: PlantText.caption(size: 14),
          ),
        ],
      ),
    );
  }

  Widget _settingsCard() {
    return PlantGlass(
      width: double.infinity,
      radius: 12,
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          _ActionRow(
            icon: Icons.edit_outlined,
            label: widget.isGroup ? 'Переименовать группу' : 'Изменить название',
            onTap: _editName,
          ),
          if (!widget.isGroup) ...[
            const _Hairline(),
            _ActionRow(icon: Icons.notes_rounded, label: 'Изменить описание', onTap: _editDescription),
          ],
          const _Hairline(),
          _ActionRow(icon: Icons.image_outlined, label: 'Изменить аватар', onTap: _changeAvatar),
        ],
      ),
    );
  }

  Widget _adminsCard() {
    return FutureBuilder<List<PlantUser>>(
      future: _resolveUsers(_adminIds),
      builder: (context, snapshot) {
        final admins = snapshot.data ?? [];
        return PlantGlass(
          width: double.infinity,
          radius: 12,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                child: Text('АДМИНИСТРАТОРЫ', style: PlantText.micro(size: 11, color: PlantColors.forest)),
              ),
              _ActionRow(icon: Icons.person_add_alt_1_rounded, label: 'Добавить администратора', onTap: _addAdmin),
              for (final admin in admins) ...[
                const _Hairline(),
                _UserRow(user: admin, onRemove: () => _removeAdmin(admin)),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _membersCard() {
    return FutureBuilder<List<PlantUser>>(
      future: _resolveUsers(_memberIds),
      builder: (context, snapshot) {
        final members = snapshot.data ?? [];
        return PlantGlass(
          width: double.infinity,
          radius: 12,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                child: Text(
                  widget.isGroup ? 'УЧАСТНИКИ' : 'ПОДПИСЧИКИ',
                  style: PlantText.micro(size: 11, color: PlantColors.forest),
                ),
              ),
              _ActionRow(
                icon: Icons.group_add_rounded,
                label: widget.isGroup ? 'Добавить участника' : 'Добавить подписчика',
                onTap: _addMember,
              ),
              for (final member in members) ...[
                const _Hairline(),
                _UserRow(
                  user: member,
                  badge: member.id == _ownerId ? 'владелец' : (_adminIds.contains(member.id) ? 'админ' : null),
                  onRemove: (member.id == _ownerId) ? null : () => _removeMember(member),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _actionsCard(String? uid) {
    final isMember = uid != null && _memberIds.contains(uid);
    return PlantGlass(
      width: double.infinity,
      radius: 12,
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          if (!_isOwner && isMember)
            PlantButton(
              label: 'ВЫЙТИ',
              icon: Icons.logout_rounded,
              variant: PlantButtonVariant.glass,
              onPressed: _leave,
            ),
          if (!widget.isGroup && _canDelete)
            PlantButton(label: 'УДАЛИТЬ КАНАЛ', icon: Icons.delete_outline_rounded, onPressed: _delete),
          if (widget.isGroup && _canDelete)
            PlantButton(label: 'УДАЛИТЬ ГРУППУ', icon: Icons.delete_outline_rounded, onPressed: _delete),
          if (_isOwner && widget.isGroup)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text('Вы владелец группы', style: PlantText.caption(size: 13.5)),
            ),
          if (!isMember && !_isOwner) PlantButton(label: 'ВСТУПИТЬ', icon: Icons.add_rounded, onPressed: _addSelf),
        ],
      ),
    );
  }

  Future<void> _addSelf() async {
    final uid = _data.currentUserId;
    if (uid == null) return;
    try {
      if (widget.isGroup) {
        await _data.addGroupMember(widget.chatId!, uid);
      } else {
        await _data.subscribeToChannel(widget.channelId!);
      }
      _showInfo('Вы присоединились');
    } catch (e) {
      _showError(e);
    }
  }
}

class _UserRow extends StatelessWidget {
  const _UserRow({required this.user, this.badge, this.onRemove});

  final PlantUser user;
  final String? badge;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          PlantAvatar.forUser(user, radius: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(user.nickname, style: PlantText.title(size: 15.5)),
                Text('@${user.tag}', style: PlantText.caption(size: 13)),
              ],
            ),
          ),
          if (badge != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: PlantColors.accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(badge!, style: PlantText.micro(size: 11, color: PlantColors.accentDeep)),
            ),
          if (onRemove != null)
            IconButton(
              icon: const Icon(Icons.person_remove_outlined, size: 20, color: PlantColors.danger),
              tooltip: 'Удалить',
              onPressed: onRemove,
            ),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: PlantColors.accentDeep.withValues(alpha: 0.14),
                ),
                child: Icon(icon, size: 18, color: PlantColors.accentDeep),
              ),
              const SizedBox(width: 14),
              Expanded(child: Text(label, style: PlantText.title(size: 15.5))),
              const Icon(Icons.chevron_right_rounded, size: 20, color: PlantColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _Hairline extends StatelessWidget {
  const _Hairline();

  @override
  Widget build(BuildContext context) => const Divider(height: 1, indent: 58, endIndent: 16, color: PlantColors.divider);
}
