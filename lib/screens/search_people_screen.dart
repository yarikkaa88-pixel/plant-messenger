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
import '../widgets/plant_search_field.dart';
import 'chat_screen.dart';
import 'user_profile_screen.dart';

class SearchPeopleScreen extends StatefulWidget {
  const SearchPeopleScreen({super.key});

  @override
  State<SearchPeopleScreen> createState() => _SearchPeopleScreenState();
}

class _SearchPeopleScreenState extends State<SearchPeopleScreen> {
  final _controller = TextEditingController();
  List<PlantUser> _results = [];
  bool _searching = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _search(String query) async {
    if (query.trim().isEmpty) {
      setState(() {
        _results = [];
        _error = null;
      });
      return;
    }

    setState(() {
      _searching = true;
      _error = null;
    });

    try {
      final results = await PlantDataService.instance.searchUsers(query);
      if (mounted) {
        setState(() {
          _results = results;
          _searching = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _searching = false;
          _error = 'Ошибка поиска. Проверьте сервер.';
        });
      }
    }
  }

  Future<void> _startChat(PlantUser user) async {
    try {
      final chat = await PlantDataService.instance.getOrCreateChat(user.id);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ChatScreen(chatId: chat.id),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Не удалось создать чат', style: GoogleFonts.nunito()),
            backgroundColor: PlantColors.header,
          ),
        );
      }
    }
  }

  Future<void> _openProfile(PlantUser user) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => UserProfileScreen(user: user),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: PlantColors.darkGreen,
        elevation: 0,
        scrolledUnderElevation: 0,
        flexibleSpace: const PlantGlassBar(),
        title: Text('Поиск людей', style: PlantText.header(size: 18)),
      ),
      body: PlantBackground(
        child: Column(
          children: [
            SizedBox(
              height: kToolbarHeight + MediaQuery.paddingOf(context).top,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: PlantSearchField(
                controller: _controller,
                hint: 'Никнейм или номер телефона',
                onChanged: _search,
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(_error!,
                    style: PlantText.body(color: PlantColors.danger)),
              ),
            if (_searching) const SizedBox(height: 2),
            if (_searching)
              const LinearProgressIndicator(
                color: PlantColors.accent,
                backgroundColor: PlantColors.accentSoft,
              ),
            Expanded(
              child: _results.isEmpty
                  ? Center(
                      child: Text(
                        _controller.text.isEmpty
                            ? 'Введите ник или номер'
                            : 'Никого не найдено',
                        style: PlantText.body(
                          color: PlantColors.muted,
                          weight: FontWeight.w700,
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 24),
                      itemCount: _results.length,
                      itemBuilder: (context, index) {
                        final user = _results[index];
                        return Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 9),
                              child: Row(
                              children: [
                                PlantAvatar.forUser(user, radius: 24),
                                const SizedBox(width: 13),
                                Expanded(
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => _openProfile(user),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(user.nickname,
                                            style: PlantText.title(size: 16)),
                                        const SizedBox(height: 2),
                                        Text('@${user.tag}',
                                            style:
                                                PlantText.caption(size: 14)),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                PlantPillButton(
                                  label: 'Чат',
                                  icon: Icons.chat_bubble_rounded,
                                  onPressed: () => _startChat(user),
                                ),
                              ],
                              ),
                            ),
                            const Divider(
                                height: 1,
                                indent: 66,
                                color: PlantColors.divider),
                          ],
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
