import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../chat/chat_attachment.dart';
import '../commerce/chat_text.dart';

class ChatAttachmentButton extends StatelessWidget {
  const ChatAttachmentButton({
    super.key,
    required this.onSelected,
    this.enabled = true,
    this.shareListing = false,
  });

  final ValueChanged<String> onSelected;
  final bool enabled, shareListing;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    key: const ValueKey('chat-attach'),
    enabled: enabled,
    tooltip: ChatText.attach.of(context),
    icon: const Icon(
      Icons.attach_file_rounded,
      color: Color(0xFF535D70),
      size: 25,
    ),
    onSelected: onSelected,
    color: const Color(0xFFF9FAFD),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    itemBuilder: (_) => [
      for (final (type, label, icon, color) in [
        (
          'photo',
          ChatText.photo,
          Icons.image_outlined,
          const Color(0xFF326BC1),
        ),
        (
          'video',
          ChatText.video,
          Icons.videocam_outlined,
          const Color(0xFF8554B4),
        ),
        (
          'audio',
          ChatText.audio,
          Icons.headphones_rounded,
          const Color(0xFFD15D36),
        ),
        (
          'file',
          ChatText.file,
          Icons.insert_drive_file_outlined,
          const Color(0xFF218477),
        ),
        if (shareListing)
          (
            'listing',
            ChatText.share,
            Icons.inventory_2_outlined,
            const Color(0xFF4F596B),
          ),
      ])
        PopupMenuItem(
          value: type,
          child: Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: color.withValues(alpha: .12),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 12),
              Flexible(child: Text(label.of(context))),
            ],
          ),
        ),
    ],
  );
}

Future<ChatAttachment?> pickChatFile(String type) async {
  final files = await FilePicker.pickFiles(
    type: switch (type) {
      'video' => FileType.video,
      'audio' => FileType.audio,
      _ => FileType.custom,
    },
    allowedExtensions: type == 'file'
        ? ChatAttachment.extensions['file']
        : null,
  );
  if (files.isEmpty) return null;
  final file = files.first;
  final name = file.name.trim();
  if (!ChatAttachment.validName(name, type)) throw ChatFileProblem.format;
  if ((await file.length() ?? 0) > ChatAttachment.maxBytes) {
    throw ChatFileProblem.size;
  }
  final bytes = BytesBuilder(copy: false);
  await for (final chunk in file.readAsByteStream()) {
    if (bytes.length + chunk.length > ChatAttachment.maxBytes) {
      throw ChatFileProblem.size;
    }
    bytes.add(chunk);
  }
  return ChatAttachment.local(type, name, bytes.takeBytes());
}

void showChatFileError(BuildContext context, Object error) {
  final label = switch (error) {
    ChatFileProblem.format => ChatText.fileFormat,
    ChatFileProblem.size => ChatText.fileSize,
    _ => ChatText.fileError,
  };
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(label.of(context))));
}

Future<bool> confirmChatFile(BuildContext context, ChatAttachment file) async {
  FocusScope.of(context).unfocus();
  final photo = file.type == 'photo';
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: const Color(0xFFF3F5FA),
    builder: (context) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (photo)
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.memory(
                  file.bytes!,
                  fit: BoxFit.contain,
                  height: MediaQuery.sizeOf(context).height * .38,
                  errorBuilder: (_, _, _) =>
                      const Icon(Icons.broken_image_outlined, size: 56),
                ),
              )
            else
              ChatFileTile(file: file, allowSave: false),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(ChatText.cancel.of(context)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    key: ValueKey(
                      photo ? 'live-photo-confirm' : 'chat-file-confirm',
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF354666),
                    ),
                    onPressed: () => Navigator.pop(context, true),
                    icon: const Icon(Icons.send_rounded, size: 18),
                    label: Text(ChatText.send.of(context)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  return result == true;
}

class ChatFileTile extends StatefulWidget {
  const ChatFileTile({
    super.key,
    required this.file,
    this.loadBytes,
    this.allowSave = true,
  });
  final ChatAttachment file;
  final Future<Uint8List> Function()? loadBytes;
  final bool allowSave;
  @override
  State<ChatFileTile> createState() => _ChatFileTileState();
}

class _ChatFileTileState extends State<ChatFileTile> {
  AudioPlayer? _player;
  bool _busy = false;

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  Future<void> _handle({bool play = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (play && _player?.state == PlayerState.playing) {
        await _player!.pause();
        return;
      }
      if (play && _player?.state == PlayerState.paused) {
        await _player!.resume();
        return;
      }
      final file = widget.file;
      final bytes = file.bytes ?? await widget.loadBytes!();
      if (!mounted) return;
      if (play) {
        final player = _player ??= AudioPlayer();
        final ext = file.name.split('.').last.toLowerCase();
        final mime = switch (ext) {
          'mp3' => 'audio/mpeg',
          'm4a' => 'audio/mp4',
          'opus' => 'audio/ogg',
          _ => 'audio/$ext',
        };
        await player.play(BytesSource(bytes, mimeType: mime));
      } else {
        await FilePicker.saveFile(fileName: file.name, bytes: bytes);
      }
    } catch (error) {
      if (mounted) showChatFileError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final file = widget.file;
    final audio = file.type == 'audio';
    return Row(
      children: [
        if (audio)
          StreamBuilder<PlayerState>(
            stream: _player?.onPlayerStateChanged,
            builder: (context, _) {
              final playing = _player?.state == PlayerState.playing;
              return IconButton.filled(
                tooltip: (playing ? ChatText.pause : ChatText.play).of(context),
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xFF4776B5),
                ),
                onPressed: _busy ? null : () => _handle(play: true),
                icon: Icon(
                  playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                ),
              );
            },
          )
        else
          CircleAvatar(
            backgroundColor: const Color(0xFFD2DFF5),
            foregroundColor: const Color(0xFF395F94),
            child: Icon(
              file.type == 'video'
                  ? Icons.video_file_outlined
                  : Icons.description_outlined,
            ),
          ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                file.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '${file.name.split('.').last.toUpperCase()} · ${file.sizeLabel}',
                style: const TextStyle(fontSize: 12, color: Color(0xFF64718A)),
              ),
            ],
          ),
        ),
        if (_busy)
          const Padding(
            padding: EdgeInsets.all(10),
            child: SizedBox.square(
              dimension: 19,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        else if (widget.allowSave)
          IconButton(
            tooltip: ChatText.download.of(context),
            icon: const Icon(Icons.download_rounded),
            onPressed: () => _handle(),
          ),
      ],
    );
  }
}
