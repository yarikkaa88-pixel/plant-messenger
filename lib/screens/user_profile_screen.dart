import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/plant_user.dart';
import '../services/plant_data_service.dart';
import '../theme/plant_colors.dart';
import '../theme/plant_typography.dart';
import '../widgets/plant_avatar.dart';
import '../widgets/plant_background.dart';
import '../widgets/plant_button.dart';
import '../widgets/plant_glass.dart';

/// Профиль собеседника: информация о пользователе и блокировка.
class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({super.key, required this.user});

  final PlantUser user;

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  late PlantUser _user;
  bool _blocked = false;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _user = widget.user;
    _load();
  }

  Future<void> _load() async {
    // Подтягиваем свежие данные и статус блокировки.
    final fresh = await PlantDataService.instance.fetchUserById(_user.id);
    final blocked = await PlantDataService.instance.isUserBlocked(_user.id);
    if (!mounted) return;
    setState(() {
      if (fresh != null) _user = fresh;
      _blocked = blocked;
      _loading = false;
    });
  }

  Future<void> _toggleBlock() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (_blocked) {
        await PlantDataService.instance.unblockUser(_user.id);
      } else {
        final confirmed = await _confirmBlock();
        if (!confirmed) {
          if (mounted) setState(() => _busy = false);
          return;
        }
        await PlantDataService.instance.blockUser(_user.id);
      }
      if (!mounted) return;
      setState(() {
        _blocked = !_blocked;
        _busy = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _blocked ? 'Пользователь заблокирован' : 'Пользователь разблокирован',
            style: GoogleFonts.nunito(),
          ),
          backgroundColor: PlantColors.header,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Ошибка: $e', style: GoogleFonts.nunito()),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<bool> _confirmBlock() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Заблокировать пользователя?'),
        content: Text(
          '${_user.nickname} не сможет отправлять вам сообщения.',
          style: GoogleFonts.nunito(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: PlantColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Заблокировать'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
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
        title: Text('Профиль', style: PlantText.header(size: 17)),
      ),
      body: PlantBackground(
        child: SafeArea(
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: PlantColors.accent),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  child: Column(
                    children: [
                      PlantGlass(
                        width: double.infinity,
                        radius: 12,
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PlantAvatar.forUser(_user, radius: 46),
                            const SizedBox(height: 16),
                            Text(
                              _user.nickname,
                              style: PlantText.title(size: 22),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '@${_user.tag}',
                              style: PlantText.caption(size: 14),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _user.online ? 'в сети' : 'не в сети',
                              style: PlantText.body(
                                size: 14,
                                color: _user.online
                                    ? PlantColors.accentDeep
                                    : PlantColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      PlantGlass(
                        width: double.infinity,
                        radius: 12,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          children: [
                            _InfoRow(
                              icon: Icons.alternate_email_rounded,
                              label: 'Тег',
                              value: '@${_user.tag}',
                            ),
                            const _Hairline(),
                            _InfoRow(
                              icon: Icons.phone_rounded,
                              label: 'Телефон',
                              value: _user.displayPhone,
                            ),
                            const _Hairline(),
                            _InfoRow(
                              icon: Icons.monetization_on_rounded,
                              iconColor: PlantColors.gold,
                              label: 'PlantCoin',
                              value: '${_user.coins}',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      PlantButton(
                        label: _blocked ? 'РАЗБЛОКИРОВАТЬ' : 'ЗАБЛОКИРОВАТЬ',
                        icon: _blocked
                            ? Icons.lock_open_rounded
                            : Icons.block_rounded,
                        variant: _blocked
                            ? PlantButtonVariant.glass
                            : PlantButtonVariant.primary,
                        loading: _busy,
                        onPressed: _toggleBlock,
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.iconColor = PlantColors.accentDeep,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: iconColor.withValues(alpha: 0.14),
            ),
            child: Icon(icon, size: 18, color: iconColor),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(label, style: PlantText.caption(size: 14)),
          ),
          Text(value, style: PlantText.title(size: 15.5)),
        ],
      ),
    );
  }
}

class _Hairline extends StatelessWidget {
  const _Hairline();

  @override
  Widget build(BuildContext context) => const Divider(
        height: 1,
        indent: 58,
        endIndent: 16,
        color: PlantColors.divider,
      );
}