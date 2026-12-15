import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/plant_data_service.dart';
import '../theme/plant_colors.dart';
import '../theme/plant_typography.dart';
import '../widgets/plant_background.dart';
import '../widgets/plant_button.dart';
import '../widgets/plant_glass.dart';
import '../widgets/plant_input.dart';
import 'channel_screen.dart';

/// Экран создания нового канала (стеклянная форма).
class CreateChannelScreen extends StatefulWidget {
  const CreateChannelScreen({super.key});

  @override
  State<CreateChannelScreen> createState() => _CreateChannelScreenState();
}

class _CreateChannelScreenState extends State<CreateChannelScreen> {
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  bool _creating = false;

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: GoogleFonts.nunito()),
        backgroundColor: Colors.red,
      ),
    );
  }

  Future<void> _create() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      _showError('Введите название канала');
      return;
    }
    if (_creating) return;
    setState(() => _creating = true);

    try {
      // Предварительная проверка: канал с таким названием уже существует
      final existing = await PlantDataService.instance.searchChannels(name);
      final duplicate = existing.any(
        (c) => c.name.trim().toLowerCase() == name.toLowerCase(),
      );
      if (duplicate) {
        _showError('Канал с таким названием уже существует');
        return;
      }

      final channel = await PlantDataService.instance.createChannel(
        name: name,
        description: _descController.text.trim(),
      );

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ChannelScreen(channelId: channel.id),
        ),
      );
    } catch (e) {
      _showError('$e');
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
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
        title: Text('Новый канал', style: PlantText.header(size: 17)),
      ),
      body: PlantBackground(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            kToolbarHeight + MediaQuery.paddingOf(context).top + 24,
            24,
            24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PlantLabeledInput(
                label: 'Название канала',
                hint: 'Например, Plant Daily',
                icon: Icons.campaign_outlined,
                controller: _nameController,
              ),
              const SizedBox(height: 18),
              PlantLabeledInput(
                label: 'Описание',
                hint: 'О чём ваш канал?',
                icon: Icons.notes_rounded,
                maxLines: 3,
                controller: _descController,
              ),
              const Spacer(),
              PlantButton(
                label: 'СОЗДАТЬ КАНАЛ',
                icon: Icons.add_rounded,
                loading: _creating,
                onPressed: _create,
              ),
            ],
          ),
        ),
      ),
    );
  }
}