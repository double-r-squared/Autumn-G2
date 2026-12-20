import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../models/saved_task.dart';
import '../services/autumn/autumn_attachments.dart';
import '../services/autumn/autumn_model_tiers.dart';
import '../services/autumn/autumn_models.dart';
import '../services/autumn/autumn_schema.dart';
import '../services/autumn/company_schema.dart';
import '../services/autumn/entry_scaffold.dart';
import '../services/autumn/profile_schema.dart';
import '../theme/autumn_theme.dart';
import '../widgets/autumn_widgets.dart';
import '../widgets/markdown_text.dart';
import '../widgets/model_picker.dart';
import '../widgets/profile_headshot.dart';

const int _collapseAllThreshold = 4;

class TaskView extends StatefulWidget {
  final AppState state;

  const TaskView({super.key, required this.state});

  @override
  State<TaskView> createState() => _TaskViewState();
}

class _TaskViewState extends State<TaskView> {
  final TextEditingController _draft = TextEditingController();
  final FocusNode _draftFocus = FocusNode();
  final List<AutumnPendingFile> _attachments = <AutumnPendingFile>[];
  final Set<int> _expandedEntries = <int>{0};
  String? _attachmentError;
  bool _pickingFiles = false;
  bool _artifactOpen = false;

  bool get _composerExpanded =>
      _draftFocus.hasFocus ||
      _draft.text.trim().isNotEmpty ||
      _attachments.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _draftFocus.addListener(_onDraftFocusChanged);
  }

  @override
  void dispose() {
    _draftFocus.removeListener(_onDraftFocusChanged);
    _draftFocus.dispose();
    _draft.dispose();
    super.dispose();
  }

  void _onDraftFocusChanged() {
    if (mounted) setState(() {});
  }

  void _send() {
    final text = _draft.text.trim();
    if (text.isEmpty || widget.state.busy) return;
    final files = List<AutumnPendingFile>.from(_attachments);
    _draft.clear();
    _draftFocus.unfocus();
    setState(() {
      _attachments.clear();
      _attachmentError = null;
    });
    unawaited(widget.state.run(text, attachments: files));
  }

  Future<void> _pickFiles() async {
    if (widget.state.busy || _pickingFiles) return;
    setState(() {
      _pickingFiles = true;
      _attachmentError = null;
    });
    try {
      final picked = await openFiles(
        acceptedTypeGroups: const <XTypeGroup>[
          XTypeGroup(
            label: 'Autumn input files',
            extensions: <String>['csv', 'txt', 'md', 'markdown'],
          ),
        ],
      );
      if (!mounted) return;
      final next = List<AutumnPendingFile>.from(_attachments);
      String? error;
      for (final file in picked) {
        final name = file.name.trim();
        final nameError = validateAutumnUpload(name);
        if (nameError != null) {
          error = nameError;
          continue;
        }
        final length = await file.length();
        final sizeError = validateAutumnUpload(name, size: length);
        if (sizeError != null) {
          error = sizeError;
          continue;
        }
        if (next.any((item) => item.name == name)) continue;
        final bytes = await file.readAsBytes();
        next.add(AutumnPendingFile(name: name, bytes: bytes));
      }
      if (!mounted) return;
      setState(() {
        _attachments
          ..clear()
          ..addAll(next);
        _attachmentError = error;
        _pickingFiles = false;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _attachmentError = 'Could not open files: $e';
        _pickingFiles = false;
      });
    }
  }

  void _removeAttachment(int index) {
    if (index < 0 || index >= _attachments.length) return;
    setState(() {
      _attachments.removeAt(index);
      _attachmentError = null;
    });
  }

  void _toggleEntry(int index) {
    setState(() {
      if (!_expandedEntries.remove(index)) _expandedEntries.add(index);
    });
  }

  void _toggleAllEntries(int count) {
    setState(() {
      final hasExpanded = _expandedEntries.any((index) => index < count);
      if (hasExpanded) {
        _expandedEntries.clear();
      } else {
        _expandedEntries.addAll(List<int>.generate(count, (index) => index));
      }
    });
  }

  int _glassesRowIndex(int rowCount) {
    if (rowCount == 0) return 0;
    final open = _expandedEntries.where((index) => index < rowCount).toList()
      ..sort();
    return open.isEmpty ? 0 : open.first;
  }

  Future<void> _toggleGlasses() async {
    final state = widget.state;
    if (state.hudOpen) {
      await state.closeHud();
      return;
    }
    final rowCount = state.activeTask?.rows.length ?? 0;
    if (rowCount == 0) {
      await state.openHud();
    } else {
      await state.showOnGlasses(_glassesRowIndex(rowCount));
    }
  }

  Future<void> _rename(BuildContext context, SavedTask item) async {
    final controller = TextEditingController(text: item.title);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        final p = AutumnPalette.of(dialogContext);
        return Dialog(
          backgroundColor: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Text(
                  'Rename task',
                  style: autumnText(p, size: 17, letterSpacing: -0.17),
                ),
                AutumnTextField(
                  controller: controller,
                  hint: 'Task name',
                  onSubmit: (value) => Navigator.of(dialogContext).pop(value),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      child: Text(
                        'Cancel',
                        style: autumnText(
                          p,
                          size: 15,
                          letterSpacing: -0.15,
                          color: p.textDim,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    AutumnYellowButton(
                      label: 'Save',
                      onTap: () =>
                          Navigator.of(dialogContext).pop(controller.text),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    unawaited(
      Future<void>.delayed(
        const Duration(milliseconds: 400),
        controller.dispose,
      ),
    );
    if (result != null) widget.state.renameTask(result);
  }

  void _openArtifact() {
    _draftFocus.unfocus();
    setState(() => _artifactOpen = true);
  }

  void _closeArtifact() {
    setState(() => _artifactOpen = false);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final item = state.activeTask;
    if (item == null) return const SizedBox.shrink();
    final p = AutumnPalette.of(context);

    return Column(
      children: [
        _buildHeader(context, item, p),
        Expanded(
          child: _artifactOpen
              ? _buildArtifactView(context, state, item, p)
              : _buildChatView(context, state, item, p),
        ),
      ],
    );
  }

  Widget _buildHeader(BuildContext context, SavedTask item, AutumnPalette p) {
    final inner = _artifactOpen;
    final countLabel = '${item.resultCount}';
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: p.border, width: 1),
        ),
      ),
      child: Row(
        children: [
          AutumnIconButton(
            iconPath: AutumnIcons.chevronLeft,
            label: inner ? 'Back to chat' : 'Tasks',
            iconSize: 18,
            onTap: inner ? _closeArtifact : widget.state.closeTask,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: autumnText(p, size: 17, letterSpacing: -0.17),
                ),
                if (inner)
                  Text(
                    'Results · $countLabel',
                    style: autumnText(
                      p,
                      size: 11,
                      letterSpacing: -0.11,
                      color: p.textDim,
                    ),
                  ),
              ],
            ),
          ),
          AutumnIconButton(
            iconPath: AutumnIcons.edit,
            label: 'Rename task',
            size: 32,
            iconSize: 18,
            color: p.textDim,
            onTap: () => _rename(context, item),
          ),
        ],
      ),
    );
  }

  Widget _buildChatView(
    BuildContext context,
    AppState state,
    SavedTask item,
    AutumnPalette p,
  ) {
    final bottomInset = !_composerExpanded
        ? 88.0
        : (_attachments.isEmpty ? 190.0 : 280.0);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: _ArtifactStubCard(
            rows: item.rows,
            count: item.resultCount,
            loading: state.activeTaskLoading,
            outputKind: item.outputKind,
            schema: item.schema,
            onTap: _openArtifact,
          ),
        ),
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: _buildChatBody(
                  context,
                  state,
                  item,
                  p,
                  bottomInset,
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: _composerExpanded ? 280 : 200,
                child: IgnorePointer(child: _ComposerFade(palette: p)),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: state.useFixture || state.hasSavedApiKey
                    ? _buildComposer(context, state, p)
                    : _buildKeyRequiredNotice(p),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildKeyRequiredNotice(AutumnPalette p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: p.surface.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.border),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Text(
          'Add an Autumn API key in Settings to run live tasks.',
          textAlign: TextAlign.center,
          style: autumnText(
            p,
            size: 13,
            letterSpacing: -0.13,
            color: p.textDim,
          ),
        ),
      ),
    );
  }

  Widget _buildChatBody(
    BuildContext context,
    AppState state,
    SavedTask item,
    AutumnPalette p,
    double bottomInset,
  ) {
    final children = <Widget>[];
    var hasPrompt = false;
    for (final raw in item.prompts) {
      final prompt = raw.trim();
      if (prompt.isEmpty) continue;
      hasPrompt = true;
      children.add(_UserMessageBubble(text: prompt));
      children.add(const SizedBox(height: 8));
    }
    if (hasPrompt) children.add(const SizedBox(height: 4));

    if (item.activityGroups.isNotEmpty) {
      children.add(_ActivityGroupList(groups: item.activityGroups));
      children.add(const SizedBox(height: 8));
    }

    final busy = state.busy;
    final liveTask = busy ? state.task : null;
    final liveAnswer = liveTask?.answer?.trim();
    final liveMessage = liveTask?.message?.trim();
    final liveText = (liveAnswer != null && liveAnswer.isNotEmpty)
        ? liveAnswer
        : (liveMessage != null && liveMessage.isNotEmpty ? liveMessage : null);
    if (busy) {
      children.add(
        _TaskActivityCard(
          busy: true,
          status: state.statusLine,
          task: liveTask,
          message: liveText,
          onOpenLink: (url) => unawaited(_openExternalLink(context, url)),
        ),
      );
      children.add(const SizedBox(height: 12));
    } else if (state.activeTaskLoading) {
      children.add(
        const _TaskActivityCard(
          busy: true,
          status: 'Loading results...',
          task: null,
          message: null,
        ),
      );
      children.add(const SizedBox(height: 12));
    } else if (item.error == null) {
      final responses = <String>[
        for (final response in item.responses)
          if (response.trim().isNotEmpty) response.trim(),
      ];
      if (responses.isEmpty) {
        final savedAnswer = item.answer?.trim();
        final savedMessage = item.lastMessage?.trim();
        if (savedAnswer != null && savedAnswer.isNotEmpty) {
          responses.add(savedAnswer);
        } else if (savedMessage != null && savedMessage.isNotEmpty) {
          responses.add(savedMessage);
        }
      }
      for (var i = 0; i < responses.length; i++) {
        final last = i == responses.length - 1;
        children.add(
          _AssistantMessageBubble(
            text: responses[i],
            meta: last ? _taskMetaLine(item) : null,
          ),
        );
        children.add(const SizedBox(height: 12));
      }
    }
    if (item.error != null) {
      children.add(
        AutumnCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AutumnIcon(AutumnIcons.alert, size: 20, color: p.negative),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Could not run the task',
                      style: autumnText(p, size: 15, letterSpacing: -0.15),
                    ),
                    const SizedBox(height: 4),
                    SelectableText(
                      item.error!,
                      style: autumnText(
                        p,
                        size: 13,
                        letterSpacing: -0.13,
                        color: p.textDim,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, bottomInset),
      children: children,
    );
  }

  Widget _buildArtifactView(
    BuildContext context,
    AppState state,
    SavedTask item,
    AutumnPalette p,
  ) {
    final rows = item.rows;
    if (rows.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: const <Widget>[
          AutumnCard(
            child: AutumnEmptyState(
              iconPath: AutumnIcons.search,
              title: 'No entries yet',
              description: 'Ask a question in the chat to generate results.',
            ),
          ),
        ],
      );
    }

    final showCollapseAll = rows.length > _collapseAllThreshold;
    final hasExpanded = _expandedEntries.any((index) => index < rows.length);
    return Stack(
      children: [
        Positioned.fill(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 72),
            children: [
              AutumnCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < rows.length; i++) ...[
                      _EntryAccordion(
                        row: rows[i],
                        outputKind: item.outputKind,
                        schema: item.schema,
                        expanded: _expandedEntries.contains(i),
                        onToggle: () => _toggleEntry(i),
                      ),
                      if (i < rows.length - 1) const AutumnDivider(),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (showCollapseAll)
          Positioned(
            left: 16,
            bottom: 16,
            child: _CollapseAllButton(
              label: hasExpanded ? 'Collapse all' : 'Expand all',
              expanded: hasExpanded,
              onTap: () => _toggleAllEntries(rows.length),
            ),
          ),
        Positioned(
          right: 16,
          bottom: 14,
          child: _GlassesConnectButton(
            active: state.hudOpen,
            onTap: () => unawaited(_toggleGlasses()),
          ),
        ),
      ],
    );
  }

  Widget _buildComposer(
    BuildContext context,
    AppState state,
    AutumnPalette p,
  ) {
    final loading = state.activeTaskLoading;
    final canSend =
        !state.busy && !loading && _draft.text.trim().isNotEmpty;
    final canAttach = !state.busy && !loading && !_pickingFiles;
    final editing = _composerExpanded;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2, right: 2, bottom: 6),
            child: Row(
              children: [
                const Spacer(),
                _GlassesConnectButton(
                  active: state.hudOpen,
                  onTap: () => unawaited(_toggleGlasses()),
                ),
              ],
            ),
          ),
          if (state.busy)
            Padding(
              padding: const EdgeInsets.only(left: 6, bottom: 6),
              child: Text(
                state.statusLine,
                style: autumnText(
                  p,
                  size: 11,
                  letterSpacing: -0.11,
                  color: p.textDim,
                ),
              ),
            ),
          Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: p.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: p.brightness == Brightness.dark ? 0.25 : 0.05,
                  ),
                  blurRadius: 12,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            padding: const EdgeInsets.all(6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_attachments.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(2, 2, 2, 8),
                    child: _AttachmentList(
                      files: _attachments,
                      onRemove: _removeAttachment,
                    ),
                  ),
                Row(
                  crossAxisAlignment: editing
                      ? CrossAxisAlignment.start
                      : CrossAxisAlignment.center,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: AutumnIconButton(
                        iconPath: AutumnIcons.plus,
                        label: 'Attach file (.csv, .txt, .md, .markdown)',
                        size: 36,
                        iconSize: 18,
                        color: canAttach ? p.text : p.textMuted,
                        onTap: canAttach ? _pickFiles : null,
                      ),
                    ),
                    Expanded(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: 36,
                          maxHeight: 142,
                        ),
                        child: TextField(
                          key: const ValueKey<String>('task-composer-input'),
                          controller: _draft,
                          focusNode: _draftFocus,
                          minLines: 1,
                          maxLines: 6,
                          keyboardType: TextInputType.multiline,
                          textInputAction: TextInputAction.newline,
                          cursorColor: p.accent,
                          style: autumnText(p, size: 15, letterSpacing: -0.15),
                          decoration: InputDecoration(
                            hintText: 'Message Autumn...',
                            hintStyle: autumnText(
                              p,
                              size: 15,
                              letterSpacing: -0.15,
                              color: p.textDim,
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            isDense: true,
                            contentPadding: const EdgeInsets.fromLTRB(4, 9, 8, 9),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ),
                  ],
                ),
                if (editing)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(
                      children: [
                        const Spacer(),
                        AutumnModelPicker(
                          tiers: autumnModelTiers,
                          selectedId: state.version,
                          enabled: !state.busy,
                          onSelected: state.setVersion,
                        ),
                        const SizedBox(width: 4),
                        _SendButton(
                          enabled: canSend,
                          onTap: canSend ? _send : null,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (_attachmentError != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
              child: Text(
                _attachmentError!,
                style: autumnText(
                  p,
                  size: 12,
                  letterSpacing: -0.12,
                  color: p.negative,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AttachmentList extends StatelessWidget {
  final List<AutumnPendingFile> files;
  final ValueChanged<int> onRemove;

  const _AttachmentList({required this.files, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < files.length; i++)
          Container(
            width: 156,
            padding: const EdgeInsets.fromLTRB(6, 6, 2, 6),
            decoration: BoxDecoration(
              color: p.surfaceLight,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: p.border),
                  ),
                  child: Text(
                    _fileExtension(files[i].name),
                    style: autumnText(
                      p,
                      size: 10,
                      weight: FontWeight.w600,
                      letterSpacing: 0.2,
                      color: p.textDim,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        files[i].name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: autumnText(p, size: 12, letterSpacing: -0.12),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _formatFileSize(files[i].size),
                        style: autumnText(
                          p,
                          size: 10,
                          letterSpacing: -0.1,
                          color: p.textDim,
                        ),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  onTap: () => onRemove(i),
                  customBorder: const CircleBorder(),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: AutumnIcon(
                      AutumnIcons.close,
                      size: 12,
                      color: p.textDim,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

String _fileExtension(String name) {
  final dot = name.lastIndexOf('.');
  if (dot < 0 || dot == name.length - 1) return 'FILE';
  return name.substring(dot + 1).toUpperCase();
}

String _formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

class _SendButton extends StatelessWidget {
  final bool enabled;
  final VoidCallback? onTap;

  const _SendButton({required this.enabled, this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final background = enabled ? p.accentWarning : p.surfaceLight;
    final foreground = enabled ? const Color(0xFF1A1A1A) : p.textDim;

    return Tooltip(
      message: 'Send',
      child: Material(
        color: background,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: enabled ? onTap : null,
          customBorder: const CircleBorder(),
          hoverColor: enabled
              ? Color.lerp(p.accentWarning, Colors.black, 0.08)
              : null,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Center(
              child: AutumnIcon(
                AutumnIcons.arrowUp,
                size: 18,
                color: foreground,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TaskActivityCard extends StatelessWidget {
  final bool busy;
  final String status;
  final AutumnTask? task;
  final String? message;
  final void Function(String url)? onOpenLink;

  const _TaskActivityCard({
    required this.busy,
    required this.status,
    required this.task,
    required this.message,
    this.onOpenLink,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final meta = <String>[];
    final live = task;
    final text = message;
    if (busy && live != null) {
      if (live.rowCount > 0 || live.progressTarget != null) {
        final target = live.progressTarget;
        meta.add(
          target == null ? '${live.rowCount} rows' : '${live.rowCount}/$target rows',
        );
      }
      if (live.toolCalls != null) {
        final count = live.toolCalls!;
        meta.add('$count ${count == 1 ? 'tool call' : 'tool calls'}');
      }
      if (live.creditsUsed != null) {
        meta.add('${live.creditsUsed} credits');
      }
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: AutumnStatusDot(
            connected: true,
            color: busy ? p.accent : p.positive,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      busy ? status : 'Autumn',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: autumnText(p, size: 15, letterSpacing: -0.15),
                    ),
                  ),
                  if (busy) const _BusyDots(),
                ],
              ),
              if (meta.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    meta.join(' · '),
                    style: autumnText(
                      p,
                      size: 12,
                      letterSpacing: -0.12,
                      color: p.textDim,
                    ),
                  ),
                ),
              if (text != null && text.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: MarkdownText(
                    data: text,
                    onOpenLink: onOpenLink,
                    style: autumnText(
                      p,
                      size: 13,
                      letterSpacing: -0.13,
                      height: 1.35,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ArtifactStubCard extends StatelessWidget {
  static const double stubHeight = 196;
  static const double _headerHeight = 46;
  static const double _bottomFadeHeight = 46;

  final List<AutumnRow> rows;
  final int count;
  final bool loading;
  final String? outputKind;
  final AutumnSchema? schema;
  final VoidCallback onTap;

  const _ArtifactStubCard({
    required this.rows,
    required this.count,
    required this.loading,
    required this.outputKind,
    this.schema,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return Container(
      height: stubHeight,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: p.brightness == Brightness.dark ? 0.30 : 0.08,
            ),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            hoverColor: p.surfaceLight,
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (rows.isEmpty)
                  Center(
                    child: Text(
                      loading ? 'Loading results...' : 'No results yet',
                      style: autumnText(
                        p,
                        size: 13,
                        letterSpacing: -0.13,
                        color: p.textDim,
                      ),
                    ),
                  )
                else
                  ListView.separated(
                    padding: const EdgeInsets.only(
                      top: _headerHeight,
                      bottom: _bottomFadeHeight,
                    ),
                    physics: const ClampingScrollPhysics(),
                    itemCount: rows.length,
                    separatorBuilder: (_, _) => const AutumnDivider(),
                    itemBuilder: (context, index) {
                      final row = rows[index];
                      final profile = AutumnProfileSchema.tryParse(
                        row,
                        outputKind: outputKind,
                      );
                      return profile != null
                          ? _ProfileEntryHeader(
                              profile: profile,
                              expanded: false,
                              showChevron: false,
                            )
                          : _GenericEntryHeader(
                              company: AutumnCompanySchema.parse(
                                row,
                                outputKind: outputKind,
                                schema: schema,
                              ),
                              expanded: false,
                              showChevron: false,
                            );
                    },
                  ),
                if (rows.isNotEmpty) ...[
                  const Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: _headerHeight,
                    child: IgnorePointer(child: _StubHeaderFade()),
                  ),
                  const Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: _bottomFadeHeight,
                    child: IgnorePointer(child: _ArtifactPeekFade()),
                  ),
                ],
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                    child: Row(
                      children: [
                        Text(
                          'Results',
                          style: autumnText(
                            p,
                            size: 15,
                            letterSpacing: -0.15,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          '$count',
                          style: autumnText(
                            p,
                            size: 12,
                            letterSpacing: -0.12,
                            color: p.textDim,
                          ),
                        ),
                        const Spacer(),
                        AutumnIcon(
                          AutumnIcons.chevronRight,
                          size: 14,
                          color: p.textDim,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StubHeaderFade extends StatelessWidget {
  const _StubHeaderFade();

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Color(0xFFFFFFFF),
              Color(0x00FFFFFF),
            ],
          ).createShader(bounds),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
            child: const ColoredBox(color: Colors.transparent),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                p.surface,
                p.surface.withValues(alpha: 0.92),
                p.surface.withValues(alpha: 0),
              ],
              stops: const <double>[0.0, 0.62, 1.0],
            ),
          ),
        ),
      ],
    );
  }
}

class _ArtifactPeekFade extends StatelessWidget {
  const _ArtifactPeekFade();

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Color(0x00FFFFFF),
              Color(0xFFFFFFFF),
            ],
            stops: <double>[0.0, 0.85],
          ).createShader(bounds),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
            child: const ColoredBox(color: Colors.transparent),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                p.surface.withValues(alpha: 0),
                p.surface.withValues(alpha: 0.78),
                p.surface,
              ],
              stops: const <double>[0.0, 0.6, 1.0],
            ),
          ),
        ),
      ],
    );
  }
}

class _UserMessageBubble extends StatelessWidget {
  final String text;

  const _UserMessageBubble({required this.text});

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.82,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: p.surface,
            border: Border.all(color: p.border),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
              bottomLeft: Radius.circular(16),
              bottomRight: Radius.circular(4),
            ),
          ),
          child: SelectableText(
            text,
            style: autumnText(
              p,
              size: 14,
              letterSpacing: -0.14,
              color: p.text,
              height: 1.35,
            ),
          ),
        ),
      ),
    );
  }
}

class _AssistantMessageBubble extends StatelessWidget {
  final String text;
  final String? meta;

  const _AssistantMessageBubble({required this.text, this.meta});

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final metaText = meta;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        MarkdownText(
          data: text,
          onOpenLink: (url) => unawaited(_openExternalLink(context, url)),
          style: autumnText(
            p,
            size: 14,
            letterSpacing: -0.14,
            height: 1.4,
          ),
        ),
        if (metaText != null && metaText.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            metaText,
            style: autumnText(
              p,
              size: 11,
              letterSpacing: -0.11,
              color: p.textDim,
            ),
          ),
        ],
      ],
    );
  }
}

String _taskMetaLine(SavedTask item) {
  final parts = <String>[];
  if (item.toolCalls != null) {
    final count = item.toolCalls!;
    parts.add('$count ${count == 1 ? 'tool call' : 'tool calls'}');
  }
  if (item.creditsUsed != null) {
    parts.add('${item.creditsUsed} credits');
  }
  if (item.elapsedSeconds != null) {
    parts.add(_formatElapsed(item.elapsedSeconds!));
  }
  return parts.join(' · ');
}

String _formatElapsed(int seconds) {
  if (seconds < 60) return '${seconds}s';
  final minutes = seconds ~/ 60;
  final remaining = seconds % 60;
  return remaining == 0 ? '${minutes}m' : '${minutes}m ${remaining}s';
}

class _ActivityGroupList extends StatelessWidget {
  final List<AutumnActivityGroup> groups;

  const _ActivityGroupList({required this.groups});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final group in groups) _ActivityGroupTile(group: group),
      ],
    );
  }
}

class _ActivityGroupTile extends StatefulWidget {
  final AutumnActivityGroup group;

  const _ActivityGroupTile({required this.group});

  @override
  State<_ActivityGroupTile> createState() => _ActivityGroupTileState();
}

class _ActivityGroupTileState extends State<_ActivityGroupTile> {
  bool _expanded = false;
  final Set<int> _expandedEntries = <int>{};

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final group = widget.group;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          hoverColor: p.surfaceLight,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
            child: Row(
              children: [
                AutumnIcon(
                  AutumnIcons.newNote,
                  size: 16,
                  color: p.textDim,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    group.summary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: autumnText(
                      p,
                      size: 14,
                      letterSpacing: -0.14,
                      color: p.textDim,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                AutumnIcon(
                  _expanded
                      ? AutumnIcons.chevronDown
                      : AutumnIcons.chevronRight,
                  size: 14,
                  color: p.textDim,
                ),
              ],
            ),
          ),
        ),
        if (_expanded)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < group.entries.length; i++)
                  _ActivityEntryRow(
                    entry: group.entries[i],
                    expanded: _expandedEntries.contains(i),
                    onTap: () => setState(() {
                      if (!_expandedEntries.remove(i)) _expandedEntries.add(i);
                    }),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ActivityEntryRow extends StatelessWidget {
  final AutumnActivityEntry entry;
  final bool expanded;
  final VoidCallback onTap;

  const _ActivityEntryRow({
    required this.entry,
    required this.expanded,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final details = entry.details.trim();
    return InkWell(
      onTap: details.isEmpty ? null : onTap,
      hoverColor: p.surfaceLight,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 20,
                  height: 18,
                  child: Center(child: _activityIcon(context, entry.kind)),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    entry.text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: autumnText(
                      p,
                      size: 13,
                      letterSpacing: -0.13,
                      color: p.textDim,
                    ),
                  ),
                ),
              ],
            ),
            if (expanded && details.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(26, 6, 0, 4),
                child: SelectableText(
                  details,
                  style: autumnText(
                    p,
                    size: 11,
                    letterSpacing: -0.11,
                    color: p.textDim,
                    height: 1.3,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _activityIcon(BuildContext context, String kind) {
    final p = AutumnPalette.of(context);
    if (kind == 'command') {
      return Text(
        '>_',
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: p.textDim,
        ),
      );
    }
    if (kind == 'thought') {
      return AutumnIcon(AutumnIcons.edit, size: 15, color: p.textDim);
    }
    if (kind == 'tool') {
      return AutumnIcon(AutumnIcons.search, size: 15, color: p.textDim);
    }
    return AutumnIcon(AutumnIcons.newNote, size: 15, color: p.textDim);
  }
}

class _BusyDots extends StatefulWidget {
  const _BusyDots();

  @override
  State<_BusyDots> createState() => _BusyDotsState();
}

class _BusyDotsState extends State<_BusyDots> {
  Timer? _timer;
  int _tick = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 400), (_) {
      if (mounted) setState(() => _tick = (_tick + 1) % 3);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return SizedBox(
      width: 20,
      child: Text(
        '.' * (_tick + 1),
        style: autumnText(p, size: 15, color: p.textDim),
      ),
    );
  }
}

class _ComposerFade extends StatelessWidget {
  final AutumnPalette palette;

  const _ComposerFade({required this.palette});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Color(0x00FFFFFF),
              Color(0xB3FFFFFF),
              Color(0xFFFFFFFF),
            ],
            stops: <double>[0.0, 0.65, 1.0],
          ).createShader(bounds),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: const ColoredBox(color: Colors.transparent),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                palette.bg.withValues(alpha: 0),
                palette.bg.withValues(alpha: 0.55),
                palette.bg.withValues(alpha: 0.96),
              ],
              stops: const <double>[0.0, 0.68, 1.0],
            ),
          ),
        ),
      ],
    );
  }
}

class _GlassesConnectButton extends StatelessWidget {
  final bool active;
  final VoidCallback onTap;

  const _GlassesConnectButton({
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return Tooltip(
      message: active ? 'Hide glasses UI' : 'Show on glasses',
      child: Opacity(
        opacity: active ? 0.94 : 0.84,
        child: Material(
          color: active ? p.accent : p.surface,
          shape: const CircleBorder(),
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            hoverColor: active
                ? p.accent.withValues(alpha: 0.9)
                : p.surfaceLight,
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: active ? p.accent : p.border),
              ),
              alignment: Alignment.center,
              child: AutumnIcon(
                AutumnIcons.glasses,
                size: 16,
                color: active ? p.textHighlight : p.textDim,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CollapseAllButton extends StatelessWidget {
  final String label;
  final bool expanded;
  final VoidCallback onTap;

  const _CollapseAllButton({
    required this.label,
    required this.expanded,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        hoverColor: p.surfaceLight,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: p.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: autumnText(
                  p,
                  size: 12,
                  letterSpacing: -0.12,
                  color: p.text,
                ),
              ),
              const SizedBox(width: 3),
              AutumnIcon(
                expanded ? AutumnIcons.chevronUp : AutumnIcons.chevronDown,
                size: 12,
                color: p.textDim,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EntryAccordion extends StatelessWidget {
  final AutumnRow row;
  final String? outputKind;
  final AutumnSchema? schema;
  final bool expanded;
  final VoidCallback onToggle;

  const _EntryAccordion({
    required this.row,
    required this.outputKind,
    this.schema,
    required this.expanded,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final profile = AutumnProfileSchema.tryParse(row, outputKind: outputKind);
    final company = profile == null
        ? AutumnCompanySchema.parse(
            row,
            outputKind: outputKind,
            schema: schema,
          )
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onToggle,
            hoverColor: p.surfaceLight,
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            child: profile != null
                ? _ProfileEntryHeader(profile: profile, expanded: expanded)
                : _GenericEntryHeader(
                    company: company!,
                    expanded: expanded,
                  ),
          ),
        ),
        if (expanded) ...[
          const AutumnDivider(),
          _EntryExpandedDetails(
            row: row,
            profile: profile,
            company: company,
            schema: schema,
          ),
        ],
      ],
    );
  }
}

class _ProfileEntryHeader extends StatelessWidget {
  final AutumnProfile profile;
  final bool expanded;
  final bool showChevron;

  const _ProfileEntryHeader({
    required this.profile,
    required this.expanded,
    this.showChevron = true,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final subtitle = _profileSubtitle(profile);
    Widget actions() {
      if (!showChevron) return const SizedBox.shrink();
      return Padding(
        padding: EdgeInsets.only(top: expanded ? 4 : 0),
        child: AutumnIcon(
          expanded ? AutumnIcons.chevronUp : AutumnIcons.chevronDown,
          size: 16,
          color: p.textDim,
        ),
      );
    }

    if (!expanded) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ProfileHeadshot(
              imageUrl: profile.imageUrl,
              initials: profile.initials,
              size: 32,
              radius: 6,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profile.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: autumnText(p, size: 15, letterSpacing: -0.15),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: autumnText(
                        p,
                        size: 13,
                        letterSpacing: -0.13,
                        color: p.textDim,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 4),
            actions(),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProfileHeadshot(
            imageUrl: profile.imageUrl,
            initials: profile.initials,
            size: 64,
            radius: 6,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: autumnText(p, size: 20, letterSpacing: -0.6),
                ),
                if (profile.headline != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    profile.headline!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: autumnText(
                      p,
                      size: 13,
                      letterSpacing: -0.13,
                      color: p.textDim,
                      height: 1.3,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 4),
          actions(),
        ],
      ),
    );
  }
}

class _GenericEntryHeader extends StatelessWidget {
  final AutumnCompany company;
  final bool expanded;
  final bool showChevron;

  const _GenericEntryHeader({
    required this.company,
    required this.expanded,
    this.showChevron = true,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final subtitle = company.subtitle ?? '';
    return Padding(
      padding: EdgeInsets.fromLTRB(16, expanded ? 12 : 8, 12, expanded ? 12 : 8),
      child: Row(
        crossAxisAlignment:
            expanded ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          ProfileHeadshot(
            imageUrl: company.logoUrl,
            initials: company.initials,
            size: expanded ? 64 : 32,
            radius: 6,
            fit: BoxFit.contain,
            contained: true,
          ),
          SizedBox(width: expanded ? 12 : 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  company.name,
                  maxLines: expanded ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: autumnText(
                    p,
                    size: expanded ? 20 : 15,
                    letterSpacing: expanded ? -0.6 : -0.15,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  SizedBox(height: expanded ? 3 : 1),
                  Text(
                    subtitle,
                    maxLines: expanded ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: autumnText(
                      p,
                      size: 13,
                      letterSpacing: -0.13,
                      color: p.textDim,
                      height: expanded ? 1.3 : 1.25,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (showChevron) ...[
            const SizedBox(width: 4),
            Padding(
              padding: EdgeInsets.only(top: expanded ? 4 : 0),
              child: AutumnIcon(
                expanded ? AutumnIcons.chevronUp : AutumnIcons.chevronDown,
                size: 16,
                color: p.textDim,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EntryExpandedDetails extends StatelessWidget {
  final AutumnRow row;
  final AutumnProfile? profile;
  final AutumnCompany? company;
  final AutumnSchema? schema;

  const _EntryExpandedDetails({
    required this.row,
    required this.profile,
    this.company,
    this.schema,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final children = <Widget>[];
    final profile = this.profile;
    if (profile != null) {
      if (profile.location != null) {
        children.add(
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'LOCATION: ',
                  style: autumnText(
                    p,
                    size: 11,
                    letterSpacing: -0.11,
                    color: p.textDim,
                  ),
                ),
                TextSpan(
                  text: profile.location!,
                  style: autumnText(p, size: 15, letterSpacing: -0.15),
                ),
              ],
            ),
          ),
        );
      }
      if (profile.about != null) {
        children.add(
          _LinkifiedText(
            text: profile.about!,
            style: autumnText(
              p,
              size: 15,
              letterSpacing: -0.15,
              height: 1.35,
            ),
          ),
        );
      }
      if (profile.experience.isNotEmpty) {
        children.add(
          _ExpandedProfileSection(
            title: 'Experience',
            items: profile.experience,
          ),
        );
      }
      if (profile.education.isNotEmpty) {
        children.add(
          _ExpandedProfileSection(
            title: 'Education',
            items: profile.education,
          ),
        );
      }
      if (profile.highlights.isNotEmpty) {
        children.add(
          _ExpandedProfileSection(title: 'Notes', items: profile.highlights),
        );
      }
      if (profile.links.isNotEmpty) {
        children.add(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Text(
                'Links',
                style: autumnText(p, size: 15, letterSpacing: -0.15),
              ),
              for (final link in profile.links)
                InkWell(
                  onTap: () => unawaited(_openExternalLink(context, link)),
                  borderRadius: BorderRadius.circular(4),
                  hoverColor: p.surfaceLight,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            link,
                            style: autumnText(
                              p,
                              size: 13,
                              letterSpacing: -0.13,
                            ).copyWith(
                              decoration: TextDecoration.underline,
                              decorationColor: p.textDim,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: AutumnIcon(
                            AutumnIcons.chevronRight,
                            size: 12,
                            color: p.textDim,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      }
      if (profile.extras.isNotEmpty) {
        children.add(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              for (final extra in profile.extras)
                _ExpandedFieldRow(
                  field: AutumnScaffoldField(
                    key: extra.label,
                    label: extra.label,
                    value: extra.value,
                  ),
                ),
            ],
          ),
        );
      }
    } else {
      final scaffold = AutumnEntryScaffold.fromRow(row, schema: schema);
      final headerKey = company?.subtitleKey;
      final fields = scaffold.fields
          .where((field) => field.key != headerKey)
          .toList();
      final regularFields = fields.where((field) => !field.isRule).toList();
      final ruleFields = fields.where((field) => field.isRule).toList();
      if (fields.isNotEmpty) {
        children.add(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              for (final field in regularFields)
                _ExpandedFieldRow(
                  field: field,
                  source: field.source,
                ),
              if (regularFields.isNotEmpty && ruleFields.isNotEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 2),
                  child: AutumnDivider(),
                ),
              for (final field in ruleFields)
                _ExpandedFieldRow(
                  field: field,
                  source: field.source,
                ),
            ],
          ),
        );
      }
      if (row.sources.isNotEmpty) {
        children.add(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Text(
                'Sources',
                style: autumnText(p, size: 15, letterSpacing: -0.15),
              ),
              for (final source in row.sources.entries)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 32,
                      child: Text(
                        source.key,
                        style: autumnText(
                          p,
                          size: 11,
                          letterSpacing: -0.11,
                          color: p.textDim,
                        ),
                      ),
                    ),
                    Expanded(
                      child: _LinkifiedText(
                        text: source.value,
                        style: autumnText(
                          p,
                          size: 13,
                          letterSpacing: -0.13,
                          color: p.textDim,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        );
      }
    }

    if (children.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: children,
      ),
    );
  }
}

class _ExpandedProfileSection extends StatelessWidget {
  final String title;
  final List<String> items;

  const _ExpandedProfileSection({
    required this.title,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text(
          title,
          style: autumnText(p, size: 15, letterSpacing: -0.15),
        ),
        for (final item in items)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Container(
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.textDim,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _LinkifiedText(
                  text: item,
                  style: autumnText(
                    p,
                    size: 15,
                    letterSpacing: -0.15,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _ExpandedFieldRow extends StatefulWidget {
  final AutumnScaffoldField field;
  final String? source;

  const _ExpandedFieldRow({required this.field, this.source});

  @override
  State<_ExpandedFieldRow> createState() => _ExpandedFieldRowState();
}

class _ExpandedFieldRowState extends State<_ExpandedFieldRow> {
  final List<TapGestureRecognizer> _recognizers = <TapGestureRecognizer>[];

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final p = AutumnPalette.of(context);
    final field = widget.field;
    final source = widget.source;
    final labelStyle = autumnText(
      p,
      size: 13,
      letterSpacing: -0.13,
      color: p.textDim,
      height: 1.35,
    );
    final valueStyle = autumnText(
      p,
      size: 15,
      letterSpacing: -0.15,
      height: 1.35,
    );
    final value = field.value.isEmpty ? '(empty)' : field.value;

    Widget content;
    if (field.isRuleMatch || field.isRuleNotMatch || field.isRuleUnclear) {
      final matched = field.isRuleMatch;
      final Widget signifier;
      if (matched) {
        signifier = AutumnIcon(
          AutumnIcons.check,
          size: 15,
          color: p.positive,
        );
      } else if (field.isRuleNotMatch) {
        signifier = AutumnIcon(
          AutumnIcons.close,
          size: 15,
          color: p.negative,
        );
      } else {
        signifier = SizedBox(
          width: 15,
          height: 15,
          child: Center(
            child: Text(
              '?',
              style: autumnText(
                p,
                size: 16,
                weight: FontWeight.w600,
                color: p.warning,
                height: 1,
              ),
            ),
          ),
        );
      }
      content = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SelectableText(
              field.label,
              style: autumnText(p, size: 15, letterSpacing: -0.15, height: 1.3),
            ),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: signifier,
          ),
        ],
      );
    } else {
      content = LayoutBuilder(
        builder: (context, constraints) {
          final fitsInline = !value.contains('\n') &&
              _fitsOnOneLine(
                context,
                label: '${field.label}: ',
                value: value,
                labelStyle: labelStyle,
                valueStyle: valueStyle,
                maxWidth: constraints.maxWidth,
              );
          final linkStyle = _linkStyle(p, valueStyle);
          final valueSpans = _buildLinkSpans(
            value,
            style: valueStyle,
            linkStyle: linkStyle,
            onOpen: (url) => unawaited(_openExternalLink(context, url)),
            track: _recognizers.add,
          );
          if (fitsInline) {
            return SelectableText.rich(
              TextSpan(
                children: [
                  TextSpan(text: '${field.label}: ', style: labelStyle),
                  ...valueSpans,
                ],
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(field.label, style: labelStyle),
              const SizedBox(height: 2),
              SelectableText.rich(TextSpan(children: valueSpans)),
            ],
          );
        },
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        content,
        if (source != null) ...[
          const SizedBox(height: 3),
          _LinkifiedText(
            text: 'Source: $source',
            style: autumnText(
              p,
              size: 11,
              letterSpacing: -0.11,
              color: p.textDim,
              height: 1.3,
            ),
          ),
        ],
      ],
    );
  }
}

bool _fitsOnOneLine(
  BuildContext context, {
  required String label,
  required String value,
  required TextStyle labelStyle,
  required TextStyle valueStyle,
  required double maxWidth,
}) {
  final painter = TextPainter(
    text: TextSpan(
      children: [
        TextSpan(text: label, style: labelStyle),
        TextSpan(text: value, style: valueStyle),
      ],
    ),
    maxLines: 1,
    textDirection: Directionality.of(context),
  )..layout(maxWidth: maxWidth);
  final fits = !painter.didExceedMaxLines && painter.width <= maxWidth;
  painter.dispose();
  return fits;
}

TextStyle _linkStyle(AutumnPalette p, TextStyle base) => base.copyWith(
      decoration: TextDecoration.underline,
      decorationColor: p.textDim,
      decorationThickness: 1.2,
    );

class _LinkedTextSegment {
  final String text;
  final String? url;

  const _LinkedTextSegment(this.text, {this.url});
}

final RegExp _urlPattern = RegExp(
  r'(?:https?://|www\.)[^\s<>"]+|mailto:[^\s<>"]+',
  caseSensitive: false,
);

String _trimLinkTail(String raw) {
  var end = raw.length;
  while (end > 0 && '.,;:!?)]}'.contains(raw[end - 1])) {
    end--;
  }
  if (end <= 0) return raw;
  return raw.substring(0, end);
}

List<_LinkedTextSegment> _splitLinkSegments(String text) {
  final segments = <_LinkedTextSegment>[];
  var cursor = 0;
  for (final match in _urlPattern.allMatches(text)) {
    if (match.start > cursor) {
      segments.add(
        _LinkedTextSegment(text.substring(cursor, match.start)),
      );
    }
    final raw = match.group(0)!;
    final link = _trimLinkTail(raw);
    segments.add(_LinkedTextSegment(link, url: link));
    if (link.length < raw.length) {
      segments.add(_LinkedTextSegment(raw.substring(link.length)));
    }
    cursor = match.end;
  }
  if (cursor < text.length) {
    segments.add(_LinkedTextSegment(text.substring(cursor)));
  }
  return segments;
}

List<InlineSpan> _buildLinkSpans(
  String text, {
  required TextStyle style,
  required TextStyle linkStyle,
  required void Function(String url) onOpen,
  required void Function(TapGestureRecognizer recognizer) track,
}) {
  final spans = <InlineSpan>[];
  for (final segment in _splitLinkSegments(text)) {
    final url = segment.url;
    if (url == null) {
      spans.add(TextSpan(text: segment.text, style: style));
      continue;
    }
    final recognizer = TapGestureRecognizer()
      ..onTap = () => onOpen(url);
    track(recognizer);
    spans.add(
      TextSpan(
        text: segment.text,
        style: linkStyle,
        recognizer: recognizer,
      ),
    );
  }
  return spans;
}

class _LinkifiedText extends StatefulWidget {
  final String text;
  final TextStyle style;

  const _LinkifiedText({required this.text, required this.style});

  @override
  State<_LinkifiedText> createState() => _LinkifiedTextState();
}

class _LinkifiedTextState extends State<_LinkifiedText> {
  final List<TapGestureRecognizer> _recognizers = <TapGestureRecognizer>[];

  @override
  void dispose() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
    final p = AutumnPalette.of(context);
    final spans = _buildLinkSpans(
      widget.text,
      style: widget.style,
      linkStyle: _linkStyle(p, widget.style),
      onOpen: (url) => unawaited(_openExternalLink(context, url)),
      track: _recognizers.add,
    );
    return SelectableText.rich(TextSpan(children: spans));
  }
}

Future<void> _openExternalLink(BuildContext context, String raw) async {
  final text = raw.trim();
  if (text.isEmpty) return;
  final parsed = Uri.tryParse(text);
  final uri = parsed == null
      ? null
      : parsed.hasScheme
          ? parsed
          : Uri.tryParse('https://$text');
  if (uri == null) return;
  var launched = false;
  try {
    launched = await launchUrl(uri, mode: LaunchMode.platformDefault);
    if (!launched) {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  } on Object {
    launched = false;
  }
  if (!launched && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Could not open $raw')),
    );
  }
}

String _profileSubtitle(AutumnProfile profile) =>
    profile.headline ?? profile.location ?? '';

