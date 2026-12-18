import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/plant_channel.dart';
import '../models/plant_chat.dart';
import '../models/plant_message.dart';
import '../models/plant_user.dart';
import '../services/app_config_service.dart';
import '../services/notification_service.dart';
import '../services/plant_data_service.dart';
import '../services/picked_media.dart';
import '../services/web_push_service.dart';
import '../theme/plant_colors.dart';
import '../theme/plant_motion.dart';
import '../theme/plant_typography.dart';
import '../widgets/plant_announcement.dart';
import '../widgets/plant_avatar.dart';
import '../widgets/plant_background.dart';
import '../widgets/plant_button.dart';
import '../widgets/forced_update_dialog.dart';
import '../widgets/plant_glass.dart';
import '../widgets/delete_account_dialog.dart';
import '../widgets/plant_rank_chip.dart';
import '../widgets/plant_search_field.dart';
import 'channel_screen.dart';
import 'chat_screen.dart';
import 'create_channel_screen.dart';
import 'user_profile_screen.dart';

import 'welcome_screen.dart';
import 'search_people_screen.dart';
import 'search_channels_screen.dart';

/// Главный экран PLANT в стиле Telegram: шапка, поиск, списки, навигация.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.initialTab = 2});

  /// Вкладка при открытии: 0 — контакты, 1 — звонки, 2 — чаты, 3 — профиль.
  final int initialTab;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late int _tab = widget.initialTab;
  int _chatSubTab = 0;

  final _searchController = TextEditingController();
  String _search = '';
  StreamSubscription<String>? _notificationSub;

  /// Текст уведомления, которое пользователь закрыл крестиком. Если админ
  /// напишет новое, баннер появится снова.
  String? _dismissedAnnouncement;

  @override
  void initState() {
    super.initState();
    PlantDataService.instance.addListener(_onDataChanged);
    PlantDataService.instance.refreshAll();
    _searchController.addListener(_onSearchChanged);
    _notificationSub = NotificationService.instance.onOpenChat.listen(_openFromNotification);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkForcedUpdate());
    WidgetsBinding.instance.addPostFrameCallback((_) => _openFromWebLink());
  }

  /// Переход из уведомления: service worker открывает `/app/?chat=<id>`.
  Future<void> _openFromWebLink() async {
    if (!kIsWeb) return;
    final chatId = Uri.base.queryParameters['chat'];
    if (chatId == null || chatId.isEmpty) return;
    await _openFromNotification(chatId);
  }

  /// Обязательное обновление: блокирующее окно со ссылкой на страницу загрузки.
  Future<void> _checkForcedUpdate() async {
    if (!mounted) return;
    if (!AppConfigService.instance.config.updateRequired) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => ForcedUpdateDialog(
        version:
            AppConfigService.instance.config.latestVersion ??
            AppConfigService.instance.config.minVersion,
        onRetry: () async {
          await AppConfigService.instance.load();
          if (!dialogContext.mounted) return;
          if (!AppConfigService.instance.config.updateRequired) {
            Navigator.of(dialogContext).pop();
          }
        },
        onDownload: () => launchUrl(Uri.parse(AppConfigService.instance.downloadUrl)),
      ),
    );
  }

  @override
  void dispose() {
    PlantDataService.instance.removeListener(_onDataChanged);
    _searchController.dispose();
    _notificationSub?.cancel();
    super.dispose();
  }

  /// Открыть чат или канал, на уведомление о котором нажал пользователь.
  Future<void> _openFromNotification(String targetId) async {
    if (!mounted) return;
    final data = PlantDataService.instance;

    if (data.getChatById(targetId) != null) {
      setState(() => _tab = 2);
      await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ChatScreen(chatId: targetId)));
      return;
    }

    if (data.getChannelById(targetId) != null) {
      setState(() => _tab = 2);
      await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ChannelScreen(channelId: targetId)));
      return;
    }

    // Уведомление пришло раньше, чем загрузились данные — обновимся и попробуем снова.
    try {
      await data.refreshAll();
    } catch (_) {}
    if (!mounted) return;
    if (data.getChatById(targetId) != null) {
      await _openFromNotification(targetId);
    }
  }

  void _onDataChanged() {
    setState(() {});
  }

  bool get _showAnnouncement {
    final config = AppConfigService.instance.config;
    return config.hasAnnouncement && config.announcement != _dismissedAnnouncement;
  }

  void _onSearchChanged() {
    setState(() {
      _search = _searchController.text;
    });
  }

  Widget _showCreateChannel() {
    return const CreateChannelScreen();
  }

  @override
  Widget build(BuildContext context) {
    final data = PlantDataService.instance;
    final chats = data.myChats.where((chat) {
      if (_search.isEmpty) return true;
      final q = _search.toLowerCase();
      // Групповые чаты ищем по названию
      if (chat.name?.toLowerCase().contains(q) == true) return true;
      final otherId = chat.otherUserId(data.currentUserId!);
      final user = otherId == null ? null : data.getUserById(otherId);
      if (user == null) return false;
      return user.tag.toLowerCase().contains(q) || user.phone.contains(q);
    }).toList();

    final channels = data.myChannels;
    final contacts = _extractContacts(chats, data);
    final title = switch (_tab) {
      0 => 'Контакты',
      1 => 'Звонки',
      2 => 'Чаты',
      _ => 'Профиль',
    };

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      body: PlantBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 8, 6),
                child: Row(
                  children: [
                    Expanded(child: Text(title, style: PlantText.display(size: 27))),
                    if (_tab == 0 || _tab == 2)
                      _HeaderAction(
                        icon: Icons.person_add_alt_1_rounded,
                        onPressed: () {
                          Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SearchPeopleScreen()));
                        },
                      ),
                    if (_tab == 2 && _chatSubTab == 1) ...[
                      _HeaderAction(
                        icon: Icons.search_rounded,
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute<void>(builder: (_) => const SearchChannelsScreen()),
                          );
                        },
                      ),
                      _HeaderAction(
                        icon: Icons.add_rounded,
                        onPressed: () {
                          Navigator.push(context, MaterialPageRoute<void>(builder: (_) => _showCreateChannel()));
                        },
                      ),
                    ],
                    if (_tab == 2 && _chatSubTab == 0)
                      _HeaderAction(icon: Icons.group_add_rounded, onPressed: () => _showCreateGroupDialog(context)),
                  ],
                ),
              ),
              if (_showAnnouncement)
                PlantAnnouncement(
                  text: AppConfigService.instance.config.announcement,
                  onClose: () => setState(
                    () => _dismissedAnnouncement = AppConfigService.instance.config.announcement,
                  ),
                ),
              if (_tab != 3)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
                  child: PlantSearchField(
                    controller: _searchController,
                    hint: _tab == 0
                        ? 'Поиск по нику или номеру'
                        : (_tab == 2 && _chatSubTab == 0 ? 'Поиск по чатам и участникам' : 'Поиск по каналам'),
                    onChanged: (v) => setState(() => _search = v.trim()),
                  ),
                ),
              if (_tab == 2)
                Padding(
                  padding: const EdgeInsets.fromLTRB(0, 0, 0, 4),
                  child: _SubTabSwitch(index: _chatSubTab, onChanged: (value) => setState(() => _chatSubTab = value)),
                ),
              if (_tab == 2 && _chatSubTab == 0 && _search.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                  child: Row(
                    children: [
                      const Icon(Icons.search_rounded, color: PlantColors.forest, size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text('Поиск: "$_search"', style: PlantText.caption(size: 13.5))),
                      TextButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _search = '');
                        },
                        child: Text('Сбросить', style: PlantText.caption(size: 13, color: PlantColors.accentDeep)),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: switch (_tab) {
                  0 => _ContactsList(contacts: contacts),
                  1 => const _CallsComingSoon(),
                  2 => _chatSubTab == 0 ? _ChatsList(chats: chats) : _ChannelsList(channels: channels),
                  _ => _ProfileTab(user: data.currentUser),
                },
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: PlantNavBar(
        index: _tab,
        onChanged: (i) {
          setState(() => _tab = i);
          // Монеты и звание могли измениться, пока профиль был закрыт.
          if (i == 3) PlantDataService.instance.refreshCurrentUser();
        },
        items: const [
          PlantNavItem(icon: Icons.contacts_outlined, selectedIcon: Icons.contacts, label: 'Контакты'),
          PlantNavItem(icon: Icons.call_outlined, selectedIcon: Icons.call, label: 'Звонки'),
          PlantNavItem(icon: Icons.chat_bubble_outline, selectedIcon: Icons.chat_bubble, label: 'Чаты'),
          PlantNavItem(icon: Icons.person_outline, selectedIcon: Icons.person, label: 'Профиль'),
        ],
      ),
    );
  }

  List<_ContactItem> _extractContacts(List<PlantChat> chats, PlantDataService data) {
    final ids = <String>{};
    final contacts = <_ContactItem>[];
    for (final chat in chats) {
      if (chat.participantIds.length > 2) continue;
      final otherId = chat.otherUserId(data.currentUserId!);
      if (otherId == null || ids.contains(otherId)) continue;
      final user = data.getUserById(otherId);
      if (user == null) continue;
      ids.add(otherId);
      contacts.add(_ContactItem(user: user, chatId: chat.id));
    }
    return contacts;
  }

  Future<void> _showCreateGroupDialog(BuildContext context) async {
    final name = TextEditingController();
    final query = TextEditingController();
    final selected = <String>{};

    // В группу, как и в канал, добавляются только собеседники: список
    // кандидатов приходит с сервера, дальше фильтруем его на месте.
    List<PlantUser> candidates;
    try {
      candidates = await PlantDataService.instance.fetchContactCandidates();
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка: $e', style: GoogleFonts.nunito()), backgroundColor: Colors.red),
      );
      return;
    }
    if (!context.mounted) return;

    var users = candidates;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Новая группа'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Название группы'),
                ),
                TextField(
                  controller: query,
                  decoration: const InputDecoration(
                    labelText: 'Добавить участников',
                    helperText: 'Только те, с кем уже есть переписка',
                  ),
                  onChanged: (v) {
                    final q = v.trim().toLowerCase();
                    setState(
                      () => users = q.isEmpty
                          ? candidates
                          : candidates
                                .where((u) => u.nickname.toLowerCase().contains(q) || u.tag.toLowerCase().contains(q))
                                .toList(),
                    );
                  },
                ),
                SizedBox(
                  height: 180,
                  child: users.isEmpty
                      ? Center(
                          child: Text(
                            candidates.isEmpty
                                ? 'Сначала напишите кому-нибудь —\nдобавлять в группу можно только собеседников'
                                : 'Никого не найдено',
                            textAlign: TextAlign.center,
                            style: PlantText.caption(size: 13),
                          ),
                        )
                      : ListView(
                          children: users
                              .map(
                                (u) => CheckboxListTile(
                                  value: selected.contains(u.id),
                                  title: Text(u.nickname),
                                  subtitle: Text('@${u.tag}'),
                                  onChanged: (v) {
                                    setState(() {
                                      if (v == true) {
                                        selected.add(u.id);
                                      } else {
                                        selected.remove(u.id);
                                      }
                                    });
                                  },
                                ),
                              )
                              .toList(),
                        ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
            FilledButton(
              onPressed: () async {
                if (name.text.trim().isEmpty || selected.length < 2) return;
                try {
                  final chat = await PlantDataService.instance.createGroupChat(
                    name: name.text,
                    userIds: selected.toList(),
                  );
                  if (ctx.mounted) {
                    Navigator.pop(ctx);
                    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ChatScreen(chatId: chat.id)));
                  }
                } catch (e) {
                  if (ctx.mounted) {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Ошибка: $e', style: GoogleFonts.nunito()),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              },
              child: const Text('Создать'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    query.dispose();
  }
}

class _ContactItem {
  const _ContactItem({required this.user, required this.chatId});

  final PlantUser user;
  final String chatId;
}

class _ContactsList extends StatelessWidget {
  const _ContactsList({required this.contacts});

  final List<_ContactItem> contacts;

  @override
  Widget build(BuildContext context) {
    if (contacts.isEmpty) {
      return Center(
        child: Text(
          'Контакты появятся после переписки',
          style: PlantText.body(color: PlantColors.forest, weight: FontWeight.w700),
        ),
      );
    }

    return ScrollAwareAnimate(
      builder: (context, animate) => ListView.separated(
        padding: const EdgeInsets.only(bottom: 90),
        itemCount: contacts.length,
        separatorBuilder: (_, __) => const _ListDivider(indent: 72),
        itemBuilder: (context, index) {
          final item = contacts[index];
          final user = item.user;
          return FadeSlideIn(
            index: index,
            animate: animate,
            child: _GlassListTile(
              avatar: PlantAvatar.forUser(user, radius: 25),
              title: user.nickname,
              subtitle: '@${user.tag}',
              badge: user.rank,
              trailing: PlantPillButton(
                label: 'Чат',
                icon: Icons.chat_bubble_rounded,
                onPressed: () {
                  Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ChatScreen(chatId: item.chatId)));
                },
              ),
              onTap: () {
                Navigator.push(context, MaterialPageRoute<void>(builder: (_) => UserProfileScreen(user: user)));
              },
            ),
          );
        },
      ),
    );
  }
}

class _CallsComingSoon extends StatelessWidget {
  const _CallsComingSoon();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: PlantColors.brandWash,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.call_rounded, size: 38, color: PlantColors.brand),
            ),
            const SizedBox(height: 18),
            Text('Звонки в разработке', style: PlantText.title(size: 19), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              'Скоро здесь появятся аудио- и видеозвонки.',
              style: PlantText.body(size: 14.5, color: PlantColors.muted),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileTab extends StatefulWidget {
  const _ProfileTab({required this.user});

  final PlantUser? user;

  @override
  State<_ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<_ProfileTab> {
  late bool _hidePhone;
  bool _webPushEnabled = false;

  @override
  void initState() {
    super.initState();
    _hidePhone = PlantDataService.instance.currentUser?.hidePhone ?? false;
    // Профиль мог открыться сразу после входа — тянем актуальные монеты.
    PlantDataService.instance.refreshCurrentUser();
    _loadWebPushState();
  }

  Future<void> _loadWebPushState() async {
    if (!kIsWeb || !WebPushService.isSupported) return;
    final enabled = await WebPushService.hasSubscription();
    if (mounted && enabled != _webPushEnabled) setState(() => _webPushEnabled = enabled);
  }

  /// Подписка на push в браузере. Разрешение спрашивает сам браузер, поэтому
  /// действие возможно только по нажатию — тумблер в профиле.
  Future<void> _toggleWebPush(bool value) async {
    final token = PlantDataService.instance.api.token;
    if (token == null) return;
    final ok = value ? await WebPushService.subscribe(token: token) : await WebPushService.unsubscribe(token: token);
    if (!mounted) return;
    setState(() => _webPushEnabled = value ? ok : false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          value
              ? (ok ? 'Уведомления включены' : 'Браузер не дал разрешение на уведомления')
              : 'Уведомления выключены',
        ),
      ),
    );
  }

  @override
  void didUpdateWidget(covariant _ProfileTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user != widget.user) {
      _hidePhone = PlantDataService.instance.currentUser?.hidePhone ?? false;
      setState(() {});
    }
  }

  Future<void> _pickAvatar() async {
    File? tempFile;
    try {
      XFile? xfile;
      try {
        final picker = ImagePicker();
        xfile = await picker.pickImage(source: ImageSource.gallery);
      } catch (_) {
        // image_picker может не работать на некоторых платформах —
        // используем file_picker как запасной вариант
        final result = await FilePicker.platform.pickFiles(type: FileType.image);
        final path = result?.files.single.path;
        xfile = path == null ? null : XFile(path);
      }
      if (xfile == null) return;
      final bytes = await xfile.readAsBytes();
      if (kIsWeb) {
        await PlantDataService.instance.updateProfile(
          avatarMedia: PickedMedia(name: xfile.name, bytes: bytes),
        );
      } else {
        final tempDir = Directory.systemTemp;
        tempFile = File('${tempDir.path}/avatar_${DateTime.now().millisecondsSinceEpoch}.jpg');
        await tempFile.writeAsBytes(bytes);
        await PlantDataService.instance.updateProfile(avatarFile: tempFile);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Аватар обновлён', style: GoogleFonts.nunito()),
            backgroundColor: PlantColors.header,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Не удалось обновить аватар: $e', style: GoogleFonts.nunito()),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      try {
        if (tempFile != null && await tempFile.exists()) {
          await tempFile.delete();
        }
      } catch (_) {}
    }
  }

  /*
  Future<void> _showBuyMenu() async {
    final amount = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Купить PlantCoin'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: const [
            ListTile(title: Text('50 PlantCoin — 50 руб'), leading: Icon(Icons.monetization_on, color: Color(0xFFFFD700))),
            ListTile(title: Text('100 PlantCoin — 100 руб'), leading: Icon(Icons.monetization_on, color: Color(0xFFFFD700))),
            ListTile(title: Text('500 PlantCoin — 500 руб'), leading: Icon(Icons.monetization_on, color: Color(0xFFFFD700))),
            ListTile(title: Text('1000 PlantCoin — 1000 руб'), leading: Icon(Icons.monetization_on, color: Color(0xFFFFD700))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 50), child: const Text('50')),
          TextButton(onPressed: () => Navigator.pop(ctx, 100), child: const Text('100')),
          TextButton(onPressed: () => Navigator.pop(ctx, 500), child: const Text('500')),
          FilledButton(onPressed: () => Navigator.pop(ctx, 1000), child: const Text('1000')),
        ],
      ),
    );
    if (amount != null && mounted) {
      await PlantDataService.instance.buyCoins(amount);
      setState(() {});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Куплено $amount PlantCoin'), backgroundColor: const Color(0xFFFFD700)),
        );
      }
    }
  }
  */

  Future<void> _showSendCoinsDialog() async {
    final data = PlantDataService.instance;
    final user = data.currentUser;
    if (user == null || user.coins <= 0) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('У вас нет монет для отправки'), backgroundColor: Colors.orange));
      }
      return;
    }

    final nicknameController = TextEditingController();
    final amountController = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Отправить PlantCoin'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nicknameController,
              decoration: const InputDecoration(labelText: 'Ник получателя', hintText: 'Введите ник пользователя'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: amountController,
              decoration: const InputDecoration(labelText: 'Количество', hintText: 'Сколько монет отправить'),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Отправить')),
        ],
      ),
    );

    if (result == true && mounted) {
      final nickname = nicknameController.text.trim();
      final amountText = amountController.text.trim();
      if (nickname.isEmpty || amountText.isEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Заполните все поля'), backgroundColor: Colors.red));
        return;
      }
      final amount = int.tryParse(amountText);
      if (amount == null || amount <= 0) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Введите корректное количество'), backgroundColor: Colors.red));
        return;
      }
      if (amount > (user.coins)) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Недостаточно монет'), backgroundColor: Colors.red));
        return;
      }

      try {
        // Ищем пользователя по нику
        final users = await data.searchUsers(nickname);
        final found = users.where((u) => u.tag.toLowerCase() == nickname.toLowerCase()).toList();
        if (found.isEmpty) {
          if (mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('Пользователь не найден'), backgroundColor: Colors.red));
          }
          return;
        }
        await data.transferCoins(found.first.id, amount);
        setState(() {});
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Отправлено $amount PlantCoin пользователю ${found.first.nickname}'),
              backgroundColor: const Color(0xFFFFD700),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Ошибка: $e'), backgroundColor: Colors.red));
        }
      }
    }
  }

  Future<void> _toggleHidePhone() async {
    await PlantDataService.instance.updateProfile(hidePhone: !_hidePhone);
    setState(() => _hidePhone = !_hidePhone);
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user ?? PlantDataService.instance.currentUser;
    final data = PlantDataService.instance;

    final current = PlantDataService.instance.currentUser;

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 100),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: _pickAvatar,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      PlantAvatar.forUser(user, radius: 46),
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
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(child: Text(current?.nickname ?? 'Пользователь', style: PlantText.title(size: 22))),
                    if (current?.rank != null) ...[
                      const SizedBox(width: 8),
                      PlantRankChip(current!.rank!),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text('@${current?.tag ?? ''}', style: PlantText.caption(size: 14)),
                const SizedBox(height: 8),
                Text(
                  _hidePhone ? current?.displayPhone ?? '' : (current?.phone ?? ''),
                  style: PlantText.body(size: 15.5),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(color: PlantColors.brandWash, borderRadius: BorderRadius.circular(20)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.monetization_on_rounded, color: PlantColors.brand, size: 18),
                      const SizedBox(width: 7),
                      Text(
                        '${current?.coins ?? 0} PlantCoin',
                        style: PlantText.button(size: 15, color: PlantColors.brand),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: PlantColors.divider),
          _ProfileRow(
            icon: Icons.send_rounded,
            iconColor: PlantColors.brand,
            label: 'Отправить PlantCoin',
            onTap: _showSendCoinsDialog,
          ),
          const Divider(height: 1, indent: 64, color: PlantColors.divider),
          _ProfileSwitchRow(
            icon: Icons.visibility_off_rounded,
            label: 'Скрыть номер телефона',
            subtitle: _hidePhone ? 'Номер скрыт' : 'Номер виден всем',
            value: _hidePhone,
            onChanged: (_) => _toggleHidePhone(),
          ),
          if (kIsWeb && WebPushService.isSupported) ...[
            const Divider(height: 1, indent: 64, color: PlantColors.divider),
            _ProfileSwitchRow(
              icon: Icons.notifications_active_rounded,
              label: 'Уведомления в браузере',
              subtitle: WebPushService.permission == 'denied'
                  ? 'Разрешение заблокировано в настройках браузера'
                  : (_webPushEnabled ? 'Приходят, даже когда вкладка закрыта' : 'Выключены'),
              value: _webPushEnabled,
              onChanged: _toggleWebPush,
            ),
          ],
          const Divider(height: 1, indent: 64, color: PlantColors.divider),
          _ProfileRow(
            icon: Icons.person_remove_rounded,
            iconColor: PlantColors.danger,
            label: 'Удалить аккаунт',
            labelColor: PlantColors.danger,
            onTap: () async {
              final confirmed = await confirmDeleteAccount(context);
              if (!confirmed || !context.mounted) return;
              final deleted = await data.deleteAccount();
              if (!context.mounted) return;
              if (!deleted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Не удалось удалить аккаунт, попробуйте ещё раз')),
                );
                return;
              }
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute<void>(builder: (_) => const WelcomeScreen()),
                (route) => false,
              );
            },
          ),
          const Divider(height: 1, indent: 64, color: PlantColors.divider),
          _ProfileRow(
            icon: Icons.logout_rounded,
            iconColor: PlantColors.danger,
            label: 'Выйти',
            labelColor: PlantColors.danger,
            onTap: () async {
              await data.clearSession();
              if (context.mounted) {
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const WelcomeScreen()),
                  (route) => false,
                );
              }
            },
          ),
          const Divider(height: 1, color: PlantColors.divider),
        ],
      ),
    );
  }
}

class _ChatsList extends StatelessWidget {
  const _ChatsList({required this.chats});

  final List<PlantChat> chats;

  @override
  Widget build(BuildContext context) {
    final data = PlantDataService.instance;

    if (chats.isEmpty) {
      final failed = data.lastError != null;
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              alignment: Alignment.center,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: PlantColors.brandWash),
              child: Icon(
                failed ? Icons.cloud_off_rounded : Icons.chat_bubble_outline_rounded,
                size: 34,
                color: PlantColors.brand,
              ),
            ),
            const SizedBox(height: 16),
            Text(failed ? 'Не удалось загрузить чаты' : 'Нет чатов', style: PlantText.title(size: 18)),
            const SizedBox(height: 8),
            Text(
              failed ? 'Сервер не ответил. Попробуйте ещё раз.' : 'Найдите человека по нику\nили номеру телефона',
              textAlign: TextAlign.center,
              style: PlantText.caption(size: 14),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: 220,
              child: PlantButton(
                label: failed ? 'Повторить' : 'Найти человека',
                icon: failed ? Icons.refresh_rounded : Icons.search_rounded,
                height: 50,
                onPressed: () {
                  if (failed) {
                    data.refreshAll();
                  } else {
                    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SearchPeopleScreen()));
                  }
                },
              ),
            ),
          ],
        ),
      );
    }

    return ScrollAwareAnimate(
      builder: (context, animate) => RefreshIndicator(
        onRefresh: data.refreshAll,
        color: PlantColors.brand,
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 90),
          itemCount: chats.length,
          separatorBuilder: (_, __) => const _ListDivider(indent: 72),
          itemBuilder: (context, index) {
            final chat = chats[index];
            final isGroup = chat.participantIds.length > 2;
            final otherId = isGroup ? null : chat.otherUserId(data.currentUserId ?? '');
            final user = otherId == null ? null : data.getUserById(otherId);
            final last = chat.lastMessage;
            return FadeSlideIn(
              index: index,
              animate: animate,
              child: _GlassListTile(
                avatar: isGroup
                    ? PlantAvatar.forGroup(chat.name, chat.avatarProvider(), radius: 27)
                    : PlantAvatar.forUser(user, radius: 27),
                title: isGroup ? (chat.name ?? 'Групповой чат') : (user?.nickname ?? 'Пользователь'),
                subtitle: last?.preview ?? (isGroup ? 'Групповой чат' : 'Начните переписку'),
                badge: isGroup ? null : user?.rank,
                trailing: last == null
                    ? null
                    : Text(PlantDataService.formatTime(last.sentAt), style: PlantText.micro(size: 12)),
                onTap: () {
                  Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ChatScreen(chatId: chat.id)));
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ChannelsList extends StatelessWidget {
  const _ChannelsList({required this.channels});

  Widget _showCreateChannel() {
    return const CreateChannelScreen();
  }

  final List<PlantChannel> channels;

  @override
  Widget build(BuildContext context) {
    final data = PlantDataService.instance;

    if (channels.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.campaign_outlined, size: 64, color: PlantColors.accent.withValues(alpha: 0.35)),
            const SizedBox(height: 14),
            Text('Нет каналов', style: PlantText.title(size: 18)),
            const SizedBox(height: 8),
            Text(
              'Создайте свою ленту или подпишитесь\nна интересный канал',
              textAlign: TextAlign.center,
              style: PlantText.caption(size: 14),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: 220,
              child: PlantButton(
                label: 'СОЗДАТЬ КАНАЛ',
                icon: Icons.add_rounded,
                height: 50,
                onPressed: () {
                  Navigator.push(context, MaterialPageRoute<void>(builder: (_) => _showCreateChannel()));
                },
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: 220,
              child: PlantButton(
                label: 'НАЙТИ КАНАЛ',
                icon: Icons.search_rounded,
                variant: PlantButtonVariant.glass,
                height: 50,
                onPressed: () {
                  Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SearchChannelsScreen()));
                },
              ),
            ),
          ],
        ),
      );
    }

    return ScrollAwareAnimate(
      builder: (context, animate) => ListView.separated(
        padding: const EdgeInsets.only(bottom: 90),
        itemCount: channels.length,
        separatorBuilder: (_, __) => const _ListDivider(indent: 72),
        itemBuilder: (context, index) {
          final channel = channels[index];
          final isOwner = channel.isOwner(data.currentUserId!);
          final last = channel.lastPost;

          return FadeSlideIn(
            index: index,
            animate: animate,
            child: _GlassListTile(
              avatar: PlantAvatar.forChannel(channel, radius: 27),
              title: channel.name,
              badge: isOwner ? 'владелец' : null,
              subtitle: last?.content.isNotEmpty == true && last!.type == MessageType.text
                  ? last.content
                  : last?.type == MessageType.photo
                  ? '📷 Фото'
                  : last?.type == MessageType.videoCircle
                  ? '⭕ Видеокружок'
                  : channel.description,
              trailing: Text('${channel.subscriberIds.length} 👥', style: PlantText.micro(size: 12)),
              onTap: () {
                Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ChannelScreen(channelId: channel.id)));
              },
            ),
          );
        },
      ),
    );
  }
}

/// Сегментированный переключатель «Чаты / Каналы» в стиле Telegram.
class _SubTabSwitch extends StatelessWidget {
  const _SubTabSwitch({required this.index, required this.onChanged});

  final int index;
  final ValueChanged<int> onChanged;

  static const _labels = ['Чаты', 'Каналы'];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: PlantColors.hairline)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < _labels.length; i++)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onChanged(i),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedDefaultTextStyle(
                      duration: PlantMotion.base,
                      curve: PlantMotion.curve,
                      style: PlantText.title(
                        size: 14.5,
                        color: i == index ? PlantColors.brand : PlantColors.inkMuted,
                        weight: i == index ? FontWeight.w700 : FontWeight.w600,
                      ),
                      child: Text(_labels[i]),
                    ),
                    const SizedBox(height: 7),
                    AnimatedContainer(
                      duration: PlantMotion.base,
                      curve: PlantMotion.curve,
                      height: 2,
                      width: i == index ? 26 : 0,
                      decoration: BoxDecoration(color: PlantColors.brand, borderRadius: BorderRadius.circular(2)),
                    ),
                  ],
                ),
              ),
            ),
          const Spacer(),
        ],
      ),
    );
  }
}

/// Строка списка в стиле Telegram (чаты, каналы, контакты).
///
/// Аватар, имя, подпись и разделитель-хэйрлайн — без отдельной карточки.
class _GlassListTile extends StatelessWidget {
  const _GlassListTile({
    required this.title,
    required this.subtitle,
    required this.avatar,
    this.trailing,
    this.badge,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final Widget avatar;
  final Widget? trailing;
  final String? badge;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      splashColor: PlantColors.brandWash.withValues(alpha: 0.5),
      highlightColor: Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
        child: Row(
          children: [
            avatar,
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PlantText.title(size: 16),
                        ),
                      ),
                      if (badge != null) ...[
                        const SizedBox(width: 7),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: PlantColors.brandWash,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(badge!, style: PlantText.micro(size: 10.5, color: PlantColors.brandDeep)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PlantText.caption(size: 13.5, color: PlantColors.inkSoft),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 10), trailing!],
          ],
        ),
      ),
    );
  }
}

/// Разделитель-хэйрлайн между строками списка (как в Telegram).
class _ListDivider extends StatelessWidget {
  const _ListDivider({this.indent = 0});

  final double indent;

  @override
  Widget build(BuildContext context) => Divider(height: 1, thickness: 1, indent: indent, color: PlantColors.divider);
}

/// Строка-действие в карточке профиля.
class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor = PlantColors.accentDeep,
    this.labelColor = PlantColors.darkGreen,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color iconColor;
  final Color labelColor;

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
                decoration: BoxDecoration(shape: BoxShape.circle, color: iconColor.withValues(alpha: 0.14)),
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(label, style: PlantText.title(size: 15.5, color: labelColor)),
              ),
              const Icon(Icons.chevron_right_rounded, size: 20, color: PlantColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Строка-переключатель в карточке профиля.
class _ProfileSwitchRow extends StatelessWidget {
  const _ProfileSwitchRow({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: PlantColors.accent.withValues(alpha: 0.14)),
            child: Icon(icon, size: 18, color: PlantColors.accentDeep),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: PlantText.title(size: 15.5)),
                const SizedBox(height: 2),
                Text(subtitle, style: PlantText.caption(size: 12.5)),
              ],
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: Colors.white,
            activeTrackColor: PlantColors.accent,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

/// Кнопка действия в шапке: иконка без плашки.
class _HeaderAction extends StatelessWidget {
  const _HeaderAction({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onPressed,
      scale: 0.88,
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        child: Icon(icon, size: 22, color: PlantColors.ink),
      ),
    );
  }
}
