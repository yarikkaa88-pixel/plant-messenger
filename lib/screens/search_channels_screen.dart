import 'package:flutter/material.dart';

import '../models/plant_channel.dart';
import '../services/plant_data_service.dart';
import '../theme/plant_colors.dart';
import '../theme/plant_typography.dart';
import '../widgets/plant_avatar.dart';
import '../widgets/plant_background.dart';
import '../widgets/plant_button.dart';
import '../widgets/plant_glass.dart';
import '../widgets/plant_search_field.dart';
import 'channel_screen.dart';

/// Экран поиска каналов (стеклянный стиль).
class SearchChannelsScreen extends StatefulWidget {
  const SearchChannelsScreen({super.key});

  @override
  State<SearchChannelsScreen> createState() => _SearchChannelsScreenState();
}

class _SearchChannelsScreenState extends State<SearchChannelsScreen> {
  final _queryController = TextEditingController();
  List<PlantChannel> _results = [];
  bool _loading = false;

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _search(String query) async {
    if (query.trim().isEmpty) {
      setState(() => _results = []);
      return;
    }
    setState(() => _loading = true);
    try {
      final results = await PlantDataService.instance.searchChannels(query);
      setState(() => _results = results);
    } catch (_) {
      setState(() => _results = []);
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = PlantDataService.instance;
    final currentId = data.currentUserId;

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: PlantColors.darkGreen,
        elevation: 0,
        scrolledUnderElevation: 0,
        flexibleSpace: const PlantGlassBar(),
        title: Text('Поиск каналов', style: PlantText.header(size: 18)),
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
                hint: 'Введите название канала...',
                onChanged: _search,
              ),
            ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(color: PlantColors.accent),
              )
            else if (_results.isEmpty && _queryController.text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Каналы не найдены',
                  style: PlantText.body(
                    color: PlantColors.muted,
                    weight: FontWeight.w700,
                  ),
                ),
              )
            else
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: _results.length,
                  itemBuilder: (context, index) {
                    final channel = _results[index];
                    final isSubscribed = currentId != null &&
                        channel.isSubscribed(currentId);
                    final isOwner =
                        currentId != null && channel.isOwner(currentId);

                    return Column(
                      children: [
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      ChannelScreen(channelId: channel.id),
                                ),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              child: Row(
                                children: [
                                  PlantAvatar.forChannel(channel, radius: 24),
                                  const SizedBox(width: 13),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                channel.name,
                                                maxLines: 1,
                                                overflow:
                                                    TextOverflow.ellipsis,
                                                style: PlantText.title(
                                                    size: 16),
                                              ),
                                            ),
                                            if (isOwner) ...[
                                              const SizedBox(width: 8),
                                              Container(
                                                padding: const EdgeInsets
                                                    .symmetric(
                                                    horizontal: 8,
                                                    vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: PlantColors.accent
                                                      .withValues(alpha: 0.16),
                                                  borderRadius:
                                                      BorderRadius.circular(9),
                                                ),
                                                child: Text(
                                                  'владелец',
                                                  style: PlantText.micro(
                                                    size: 10.5,
                                                    color: PlantColors
                                                        .accentDeep,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        if (channel.description.isNotEmpty) ...[
                                          const SizedBox(height: 3),
                                          Text(
                                            channel.description,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: PlantText.caption(
                                                size: 13.5),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  if (isOwner)
                                    const SizedBox.shrink()
                                  else if (isSubscribed)
                                    const Icon(
                                      Icons.check_circle_rounded,
                                      color: PlantColors.accent,
                                      size: 22,
                                    )
                                  else
                                    PlantPillButton(
                                      label: 'Подписаться',
                                      icon: Icons.add_rounded,
                                      onPressed: () async {
                                        await data
                                            .subscribeToChannel(channel.id);
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Подписан на канал',
                                                style: PlantText.body(
                                                    color: Colors.white),
                                              ),
                                              backgroundColor:
                                                  PlantColors.accent,
                                            ),
                                          );
                                        }
                                        _search(_queryController.text);
                                      },
                                    ),
                                                                  ],
                                                              ),
                                                            ),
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